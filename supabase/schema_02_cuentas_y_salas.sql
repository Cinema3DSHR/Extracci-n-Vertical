-- Extracción Vertical · parte 2: cuentas con correo, ID de jugador, logros, partida guardada en la nube, jugadores en línea y salas de 10.
-- Idempotente. Se aplica después de schema.sql.

-- ---------------------------------------------------------------- ID público y progreso en la nube
alter table public.profiles add column if not exists player_no bigint generated always as identity (start with 10001);
create unique index if not exists profiles_player_no on public.profiles (player_no);
alter table public.profiles add column if not exists save_rev int not null default 0;

create table if not exists public.achievements (
	user_id uuid not null references public.profiles (id) on delete cascade,
	key text not null check (key ~ '^[a-z0-9_]{3,40}$'),
	unlocked_at timestamptz not null default now(),
	primary key (user_id, key)
);
alter table public.achievements enable row level security;
drop policy if exists achievements_select_own on public.achievements;
create policy achievements_select_own on public.achievements for select to authenticated using (user_id = auth.uid());

create or replace function public.unlock_achievements(p_keys text[])
returns text[] language plpgsql security definer set search_path = public as $$
declare v_new text[] := '{}'; k text;
begin
	if auth.uid() is null or not exists (select 1 from public.profiles where id = auth.uid()) then raise exception 'sin perfil'; end if;
	foreach k in array coalesce(p_keys, '{}') loop
		exit when array_length(v_new, 1) >= 20;
		if k ~ '^[a-z0-9_]{3,40}$' then
			insert into public.achievements (user_id, key) values (auth.uid(), k) on conflict do nothing;
			if found then v_new := v_new || k; end if;
		end if;
	end loop;
	return v_new;
end $$;

-- Partida guardada (progreso). Gana la revisión más nueva: put_save rechaza una revisión vieja (otro dispositivo se adelantó).
create or replace function public.get_save()
returns table (rev int, save jsonb) language sql stable security definer set search_path = public as $$
	select p.save_rev, p.save from public.profiles p where p.id = auth.uid();
$$;
create or replace function public.put_save(p_rev int, p_save jsonb)
returns int language plpgsql security definer set search_path = public as $$
declare v_cur int;
begin
	if auth.uid() is null then raise exception 'sin sesión'; end if;
	select save_rev into v_cur from public.profiles where id = auth.uid() for update;
	if not found then raise exception 'sin perfil'; end if;
	if p_rev <= v_cur then raise exception 'conflicto de revisión'; end if;
	if pg_column_size(p_save) > 15000 then raise exception 'partida demasiado grande'; end if;
	update public.profiles set save = p_save, save_rev = p_rev, updated_at = now() where id = auth.uid();
	return p_rev;
end $$;

-- ---------------------------------------------------------------- configuración interna (sólo el dueño; los jugadores no la leen)
create table if not exists public.app_config (key text primary key, value jsonb not null);
alter table public.app_config enable row level security;      -- sin políticas: nadie con la clave pública la ve; sólo las funciones
insert into public.app_config (key, value) values
	('capacity', '10'), ('room_join_window_secs', '240'), ('bots_enabled', 'true'),
	('fake_online_enabled', 'true'), ('fake_online_target', '180'),
	('modes', '{"extraccion": ["torre", "abismo"]}')
on conflict (key) do nothing;

-- ---------------------------------------------------------------- jugadores en línea
create table if not exists public.online_presence (user_id uuid primary key references auth.users (id) on delete cascade, last_seen timestamptz not null default now());
alter table public.online_presence enable row level security;

create or replace function public.ping_online() returns void language sql security definer set search_path = public as $$
	insert into public.online_presence (user_id, last_seen) values (auth.uid(), now())
	on conflict (user_id) do update set last_seen = now();
$$;

-- Número que ve el jugador: nunca menos que el objetivo configurado (los reales lo van superando de a poco) con una oscilación suave.
create or replace function public.online_stats() returns int language plpgsql stable security definer set search_path = public as $$
declare v_real int; v_target numeric; v_on boolean;
begin
	select count(*) into v_real from public.online_presence where last_seen > now() - interval '90 seconds';
	select coalesce((value #>> '{}')::numeric, 0) into v_target from public.app_config where key = 'fake_online_target';
	select coalesce((value #>> '{}')::boolean, false) into v_on from public.app_config where key = 'fake_online_enabled';
	if not coalesce(v_on, false) then return v_real; end if;
	return greatest(v_real, round(v_target * (1 + 0.05 * sin(extract(epoch from now()) / 420.0) + 0.02 * sin(extract(epoch from now()) / 97.0)))::int);
end $$;

-- ---------------------------------------------------------------- salas de partida (10 por sala; las que falten se completan en el cliente)
create table if not exists public.rooms (
	id bigint generated always as identity primary key,
	mode text not null,
	map text not null,
	capacity int not null default 10,
	seed int not null default (floor(random() * 2147483647))::int,
	created_at timestamptz not null default now()
);
create index if not exists rooms_open on public.rooms (mode, created_at desc);
create table if not exists public.room_members (
	room_id bigint not null references public.rooms (id) on delete cascade,
	user_id uuid not null references auth.users (id) on delete cascade,
	joined_at timestamptz not null default now(),
	last_seen timestamptz not null default now(),
	primary key (room_id, user_id)
);
create index if not exists room_members_user on public.room_members (user_id);
alter table public.rooms enable row level security;
alter table public.room_members enable row level security;

create or replace function public._room_humans(p_room bigint) returns int language sql stable set search_path = public as $$
	select count(*)::int from public.room_members where room_id = p_room and last_seen > now() - interval '90 seconds';
$$;

-- Buscar partida: mete al jugador en la sala abierta más llena de ese modo (en el mapa pedido, o cualquiera si no pide) o crea una con un mapa al azar.
create or replace function public.find_match(p_mode text, p_map text default null)
returns table (room_id bigint, mode text, map text, seed int, capacity int, humans int)
language plpgsql security definer set search_path = public as $$
declare
	v_uid uuid := auth.uid();
	v_cap int; v_win int; v_maps text[]; v_room public.rooms; v_map text;
begin
	if v_uid is null or not exists (select 1 from public.profiles where id = v_uid) then raise exception 'sin perfil'; end if;
	select coalesce((value #>> '{}')::int, 10) into v_cap from public.app_config where key = 'capacity';
	select coalesce((value #>> '{}')::int, 240) into v_win from public.app_config where key = 'room_join_window_secs';
	select array(select jsonb_array_elements_text(c.value -> p_mode)) into v_maps from public.app_config c where c.key = 'modes';
	if v_maps is null or array_length(v_maps, 1) is null then raise exception 'modo inválido'; end if;
	if p_map is not null and not (p_map = any (v_maps)) then raise exception 'mapa inválido'; end if;
	delete from public.room_members where user_id = v_uid;
	delete from public.rooms where created_at < now() - interval '3 hours';
	select r.* into v_room from public.rooms r
		where r.mode = p_mode and r.map = any (v_maps) and (p_map is null or r.map = p_map)
			and r.created_at > now() - make_interval(secs => v_win)
			and public._room_humans(r.id) < least(r.capacity, v_cap)
		order by public._room_humans(r.id) desc, random() limit 1 for update of r skip locked;
	if not found then
		v_map := coalesce(p_map, v_maps[1 + floor(random() * array_length(v_maps, 1))::int]);
		insert into public.rooms (mode, map, capacity) values (p_mode, v_map, v_cap) returning * into v_room;
	end if;
	insert into public.room_members (room_id, user_id) values (v_room.id, v_uid);
	return query select v_room.id, v_room.mode, v_room.map, v_room.seed, v_room.capacity, public._room_humans(v_room.id);
end $$;

-- Latido de la sala (cada ~30 s): mantiene al jugador dentro y devuelve cuántos humanos hay.
create or replace function public.room_ping(p_room bigint) returns int language plpgsql security definer set search_path = public as $$
begin
	update public.room_members set last_seen = now() where room_id = p_room and user_id = auth.uid();
	update public.online_presence set last_seen = now() where user_id = auth.uid();
	return public._room_humans(p_room);
end $$;

create or replace function public.leave_room(p_room bigint) returns void language sql security definer set search_path = public as $$
	delete from public.room_members where room_id = p_room and user_id = auth.uid();
$$;

-- Si los bots de relleno están permitidos (por ahora sí).
create or replace function public.bots_enabled() returns boolean language sql stable security definer set search_path = public as $$
	select coalesce((select (value #>> '{}')::boolean from public.app_config where key = 'bots_enabled'), true);
$$;

revoke all on function public.unlock_achievements(text[]), public.get_save(), public.put_save(int, jsonb), public.ping_online(), public.online_stats(),
	public.find_match(text, text), public.room_ping(bigint), public.leave_room(bigint), public.bots_enabled(), public._room_humans(bigint) from public, anon, authenticated;
grant execute on function public.unlock_achievements(text[]), public.get_save(), public.put_save(int, jsonb), public.ping_online(), public.online_stats(),
	public.find_match(text, text), public.room_ping(bigint), public.leave_room(bigint), public.bots_enabled() to authenticated;

-- Políticas de Realtime: las salas ahora usan el número de sala (g:/h:/c:<mapa>:<sala>…): no cambian.
