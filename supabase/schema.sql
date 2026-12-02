-- Extracción Vertical · base de datos online (Supabase). Se aplica una vez; es idempotente.
-- Diseño: poco tráfico. Perfil y ranking por REST/RPC (sólo al terminar una partida), tiempo real por canales de Realtime (sin tablas).
-- Los clientes usan la clave pública (anon) + un usuario anónimo de Supabase Auth; las escrituras sensibles pasan por funciones.

-- ---------------------------------------------------------------- perfiles
create table if not exists public.profiles (
	id uuid primary key references auth.users (id) on delete cascade,
	name text not null check (char_length(name) between 3 and 20 and name ~ '^[A-Za-z0-9_ .-]+$'),
	created_at timestamptz not null default now(),
	updated_at timestamptz not null default now(),
	save_version int not null default 1,
	save jsonb not null default '{}'::jsonb check (pg_column_size(save) < 16384)
);
create unique index if not exists profiles_name_ci on public.profiles (lower(name));

-- ---------------------------------------------------------------- ranking por temporada
create table if not exists public.rankings (
	user_id uuid not null references public.profiles (id) on delete cascade,
	season int not null default 1,
	points int not null default 0 check (points >= 0),
	matches int not null default 0,
	extractions int not null default 0,
	deaths int not null default 0,
	kills int not null default 0,
	loot_total bigint not null default 0,
	best_loot int not null default 0,
	updated_at timestamptz not null default now(),
	primary key (user_id, season)
);
create index if not exists rankings_top on public.rankings (season, points desc);

-- ---------------------------------------------------------------- historial de partidas (liviano)
create table if not exists public.matches (
	id bigint generated always as identity primary key,
	user_id uuid not null references public.profiles (id) on delete cascade,
	season int not null,
	map text not null check (char_length(map) <= 24),
	result text not null check (result in ('extraido', 'muerto', 'abandono')),
	kills int not null default 0,
	loot int not null default 0,
	secs int not null default 0,
	points int not null default 0,
	created_at timestamptz not null default now()
);
create index if not exists matches_user_time on public.matches (user_id, created_at desc);

-- ---------------------------------------------------------------- seguridad (RLS)
alter table public.profiles enable row level security;
alter table public.rankings enable row level security;
alter table public.matches enable row level security;

drop policy if exists profiles_select_own on public.profiles;
create policy profiles_select_own on public.profiles for select to authenticated using (id = auth.uid());
drop policy if exists profiles_update_own on public.profiles;
create policy profiles_update_own on public.profiles for update to authenticated using (id = auth.uid()) with check (id = auth.uid());
drop policy if exists rankings_select_own on public.rankings;
create policy rankings_select_own on public.rankings for select to authenticated using (user_id = auth.uid());
drop policy if exists matches_select_own on public.matches;
create policy matches_select_own on public.matches for select to authenticated using (user_id = auth.uid());
-- (no hay políticas de insert/delete: el perfil, el ranking y las partidas sólo se escriben con las funciones de abajo)

-- ---------------------------------------------------------------- funciones
-- Crea el perfil del usuario anónimo la primera vez (si el nombre está tomado le agrega un sufijo).
create or replace function public.ensure_profile(p_name text)
returns public.profiles language plpgsql security definer set search_path = public as $$
declare
	v_uid uuid := auth.uid();
	v_row public.profiles;
	v_name text := left(btrim(coalesce(p_name, '')), 20);
	v_try text;
	i int := 0;
begin
	if v_uid is null then raise exception 'sin sesión'; end if;
	select * into v_row from public.profiles where id = v_uid;
	if found then return v_row; end if;
	if char_length(v_name) < 3 or v_name !~ '^[A-Za-z0-9_ .-]+$' then v_name := 'Operador'; end if;
	v_try := v_name;
	loop
		begin
			insert into public.profiles (id, name) values (v_uid, v_try) returning * into v_row;
			exit;
		exception when unique_violation then
			i := i + 1;
			v_try := left(v_name, 15) || '-' || (floor(random() * 9000) + 1000)::int;
			if i > 6 then raise exception 'no se pudo asignar un nombre'; end if;
		end;
	end loop;
	return v_row;
end $$;

create or replace function public.set_name(p_name text)
returns public.profiles language plpgsql security definer set search_path = public as $$
declare v_row public.profiles; v_name text := left(btrim(coalesce(p_name, '')), 20);
begin
	if auth.uid() is null then raise exception 'sin sesión'; end if;
	if char_length(v_name) < 3 or v_name !~ '^[A-Za-z0-9_ .-]+$' then raise exception 'nombre inválido'; end if;
	update public.profiles set name = v_name, updated_at = now() where id = auth.uid() returning * into v_row;
	return v_row;
exception when unique_violation then raise exception 'nombre en uso';
end $$;

-- Parte de la partida (la manda el cliente: se limita lo que puede valer y la frecuencia; no es a prueba de tramposos, es a prueba de errores).
create or replace function public.submit_result(p_map text, p_result text, p_kills int, p_loot int, p_secs int, p_season int default 1)
returns public.rankings language plpgsql security definer set search_path = public as $$
declare
	v_uid uuid := auth.uid();
	v_last timestamptz;
	v_kills int := greatest(least(coalesce(p_kills, 0), 60), 0);
	v_loot int := greatest(least(coalesce(p_loot, 0), 200000), 0);
	v_secs int := greatest(least(coalesce(p_secs, 0), 7200), 0);
	v_pts int;
	v_row public.rankings;
begin
	if v_uid is null then raise exception 'sin sesión'; end if;
	if not exists (select 1 from public.profiles where id = v_uid) then raise exception 'sin perfil'; end if;
	if p_result not in ('extraido', 'muerto', 'abandono') then raise exception 'resultado inválido'; end if;
	select max(created_at) into v_last from public.matches where user_id = v_uid;
	if v_last is not null and v_last > now() - interval '20 seconds' then raise exception 'demasiado seguido'; end if;
	if v_secs < 15 then v_secs := 15; end if;
	v_pts := case p_result
		when 'extraido' then 100 + v_kills * 5 + v_loot / 100
		when 'muerto' then v_kills * 2 - 10
		else -15 end;
	insert into public.matches (user_id, season, map, result, kills, loot, secs, points)
		values (v_uid, p_season, left(coalesce(p_map, '?'), 24), p_result, v_kills, v_loot, v_secs, v_pts);
	insert into public.rankings as r (user_id, season, points, matches, extractions, deaths, kills, loot_total, best_loot)
		values (v_uid, p_season, greatest(v_pts, 0), 1, (p_result = 'extraido')::int, (p_result = 'muerto')::int, v_kills,
			case when p_result = 'extraido' then v_loot else 0 end, case when p_result = 'extraido' then v_loot else 0 end)
	on conflict (user_id, season) do update set
		points = greatest(r.points + v_pts, 0),
		matches = r.matches + 1,
		extractions = r.extractions + (p_result = 'extraido')::int,
		deaths = r.deaths + (p_result = 'muerto')::int,
		kills = r.kills + v_kills,
		loot_total = r.loot_total + case when p_result = 'extraido' then v_loot else 0 end,
		best_loot = greatest(r.best_loot, case when p_result = 'extraido' then v_loot else 0 end),
		updated_at = now()
	returning * into v_row;
	return v_row;
end $$;

-- Tabla de posiciones (sin datos privados).
create or replace function public.top_players(p_limit int default 50, p_season int default 1)
returns table (rank bigint, name text, points int, extractions int, kills int, matches int)
language sql stable security definer set search_path = public as $$
	select row_number() over (order by r.points desc, r.extractions desc, p.created_at) as rank,
		p.name, r.points, r.extractions, r.kills, r.matches
	from public.rankings r join public.profiles p on p.id = r.user_id
	where r.season = p_season
	order by r.points desc, r.extractions desc, p.created_at
	limit least(greatest(p_limit, 1), 100);
$$;

-- Mi puesto (cuántos jugadores tienen más puntos + 1) y mis cifras.
create or replace function public.my_rank(p_season int default 1)
returns table (rank bigint, points int, extractions int, deaths int, kills int, matches int, best_loot int)
language sql stable security definer set search_path = public as $$
	select (select count(*) + 1 from public.rankings o where o.season = p_season and o.points > r.points),
		r.points, r.extractions, r.deaths, r.kills, r.matches, r.best_loot
	from public.rankings r where r.user_id = auth.uid() and r.season = p_season;
$$;

revoke all on function public.ensure_profile(text), public.set_name(text), public.submit_result(text, text, int, int, int, int),
	public.top_players(int, int), public.my_rank(int) from public, anon;
grant execute on function public.ensure_profile(text), public.set_name(text), public.submit_result(text, text, int, int, int, int),
	public.top_players(int, int), public.my_rank(int) to authenticated;

-- ---------------------------------------------------------------- Realtime (canales privados: sólo usuarios con sesión)
-- Canales: g:<mapa>:<sala> (hola, latido global lento y ruidos fuertes), h:<mapa>:<sala>:<piso>_<col> (latidos de celda) y c:<mapa>:<sala>:<piso>_<col> (posición rápida).
drop policy if exists ev_rt_leer on realtime.messages;
create policy ev_rt_leer on realtime.messages for select to authenticated
	using (realtime.messages.extension = 'broadcast' and (realtime.topic() like 'g:%' or realtime.topic() like 'c:%' or realtime.topic() like 'h:%'));
drop policy if exists ev_rt_escribir on realtime.messages;
create policy ev_rt_escribir on realtime.messages for insert to authenticated
	with check (realtime.messages.extension = 'broadcast' and (realtime.topic() like 'g:%' or realtime.topic() like 'c:%' or realtime.topic() like 'h:%'));
