-- Borrar la cuenta (Google Play lo exige), filtro de nombres en el servidor y suspensión de cuentas del tiempo real.
-- Aditiva y repetible.

-- ---------------------------------------------------------------- filtro de nombres
-- Normaliza: minúsculas, sin tildes, «leet» (0→o 1→i 3→e 4→a 5→s 7→t @→a $→s) y sin separadores.
create or replace function public._name_norm(p text)
returns text language sql immutable as $$
	select regexp_replace(translate(lower(coalesce(p, '')), 'áàäâéèëêíìïîóòöôúùüûñ0134578@$', 'aaaaeeeeiiiioooouuuunoieastbtas'), '[^a-z]+', '', 'g');
$$;

-- true si el nombre es aceptable. Palabras fuertes: se buscan dentro del nombre; palabras comunes: sólo si el nombre ES esa palabra
-- (para no rechazar «Computadora» por «puta» ni «Vergara» por «verga»). La lista se edita acá.
create or replace function public.name_is_clean(p text)
returns boolean language plpgsql immutable as $$
declare
	n text := public._name_norm(p);
	t text;
	strong text[] := array['hitler', 'pedofil', 'violador', 'mierda', 'hijodeputa', 'hijueputa', 'conchatumadre', 'chupapija', 'nigger', 'faggot', 'fuckyou', 'cocksucker', 'motherfucker', 'sieg', 'heil'];
	exact text[] := array['puta', 'puto', 'pene', 'verga', 'pija', 'culo', 'concha', 'forro', 'boludo', 'pelotudo', 'cabron', 'zorra', 'perra', 'nazi', 'fuck', 'shit', 'bitch', 'dick', 'cock', 'pussy', 'cunt', 'whore', 'slut', 'rape', 'violo', 'hdp', 'ctm', 'ptm', 'sidoso', 'negro'];
begin
	if n = '' then return false; end if;
	foreach t in array strong loop
		if position(t in n) > 0 then return false; end if;
	end loop;
	if n = any (exact) then return false; end if;
	-- cada palabra suelta del nombre original también (separadas por espacio, _ . -)
	foreach t in array regexp_split_to_array(lower(coalesce(p, '')), '[ _.\-]+') loop
		if public._name_norm(t) = any (exact) then return false; end if;
	end loop;
	return true;
end $$;

create or replace function public.set_name(p_name text)
returns public.profiles language plpgsql security definer set search_path = public as $$
declare v_row public.profiles; v_name text := left(btrim(coalesce(p_name, '')), 20);
begin
	if auth.uid() is null then raise exception 'sin sesión'; end if;
	if char_length(v_name) < 3 or v_name !~ '^[A-Za-z0-9_ .-]+$' then raise exception 'nombre inválido'; end if;
	if not public.name_is_clean(v_name) then raise exception 'nombre no permitido'; end if;
	update public.profiles set name = v_name, updated_at = now() where id = auth.uid() returning * into v_row;
	return v_row;
exception when unique_violation then raise exception 'nombre en uso';
end $$;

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
	if not public.name_is_clean(v_name) then raise exception 'nombre no permitido'; end if;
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

-- ---------------------------------------------------------------- borrar la cuenta
-- Borra al usuario y, por las claves con «on delete cascade», perfil, ranking, partidas, logros, presencia y salas. Sin vuelta atrás.
create or replace function public.delete_my_account()
returns void language plpgsql security definer set search_path = public as $$
begin
	if auth.uid() is null then raise exception 'sin sesión'; end if;
	delete from auth.users where id = auth.uid();
end $$;

-- ---------------------------------------------------------------- suspensión
-- Una fila acá corta el tiempo real de esa cuenta (se evalúa al entrar a un canal) y la saca del ranking.
create table if not exists public.account_bans (
	user_id uuid primary key references auth.users (id) on delete cascade,
	until timestamptz,                  -- null = para siempre
	reason text not null default '',
	created_at timestamptz not null default now()
);
alter table public.account_bans enable row level security;      -- sin políticas: sólo el dueño desde el panel

create or replace function public.is_banned(p_uid uuid)
returns boolean language sql stable security definer set search_path = public as $$
	select exists (select 1 from public.account_bans b where b.user_id = p_uid and (b.until is null or b.until > now()));
$$;

drop policy if exists ev_rt_leer on realtime.messages;
create policy ev_rt_leer on realtime.messages for select to authenticated
	using (realtime.messages.extension = 'broadcast' and not public.is_banned(auth.uid())
		and (realtime.topic() like 'g:%' or realtime.topic() like 'c:%' or realtime.topic() like 'h:%'));
drop policy if exists ev_rt_escribir on realtime.messages;
create policy ev_rt_escribir on realtime.messages for insert to authenticated
	with check (realtime.messages.extension = 'broadcast' and not public.is_banned(auth.uid())
		and (realtime.topic() like 'g:%' or realtime.topic() like 'c:%' or realtime.topic() like 'h:%'));

create or replace function public.top_players(p_limit int default 50, p_season int default 1)
returns table (rank bigint, name text, points int, extractions int, kills int, matches int)
language sql stable security definer set search_path = public as $$
	select row_number() over (order by r.points desc, r.extractions desc, p.created_at) as rank,
		p.name, r.points, r.extractions, r.kills, r.matches
	from public.rankings r join public.profiles p on p.id = r.user_id
	where r.season = p_season and not public.is_banned(r.user_id)
	order by r.points desc, r.extractions desc, p.created_at
	limit least(greatest(p_limit, 1), 100);
$$;

revoke all on function public.delete_my_account(), public.name_is_clean(text), public.is_banned(uuid) from public, anon;
grant execute on function public.delete_my_account(), public.name_is_clean(text) to authenticated;
grant execute on function public.is_banned(uuid) to authenticated;
