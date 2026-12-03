-- Verosimilitud de los partes y cuentas suspendidas: el servidor acota bajas y botín por el tiempo jugado (no es anti-trampa completo:
-- el resultado lo informa el teléfono) y no acepta partes de cuentas suspendidas.

create or replace function public.submit_result(p_map text, p_result text, p_kills int, p_loot int, p_secs int, p_season int default 1, p_uid text default null)
returns public.rankings language plpgsql security definer set search_path = public as $$
declare
	v_uid uuid := auth.uid();
	v_last timestamptz;
	v_secs int := greatest(least(coalesce(p_secs, 0), 7200), 15);
	-- verosimilitud: no más de una baja cada 10 s (+2) y un botín acotado por el tiempo jugado (3000 + 4000 por minuto, tope 200000)
	v_kills int := greatest(least(coalesce(p_kills, 0), 60, v_secs / 10 + 2), 0);
	v_loot int := greatest(least(coalesce(p_loot, 0), 200000, 3000 + 4000 * (v_secs / 60)), 0);
	v_pts int;
	v_row public.rankings;
begin
	if v_uid is null then raise exception 'sin sesión'; end if;
	if public.is_banned(v_uid) then raise exception 'cuenta suspendida'; end if;
	if not exists (select 1 from public.profiles where id = v_uid) then raise exception 'sin perfil'; end if;
	if p_result not in ('extraido', 'muerto', 'abandono') then raise exception 'resultado inválido'; end if;
	if p_uid is not null then
		if length(p_uid) > 64 then raise exception 'uid inválido'; end if;
		if exists (select 1 from public.matches where user_id = v_uid and uid = p_uid) then      -- ya contado: se devuelve la fila actual
			select * into v_row from public.rankings where user_id = v_uid and season = p_season;
			return v_row;
		end if;
	end if;
	select max(created_at) into v_last from public.matches where user_id = v_uid;
	if v_last is not null and v_last > now() - interval '20 seconds' then raise exception 'demasiado seguido'; end if;
	v_pts := case p_result
		when 'extraido' then 100 + v_kills * 5 + v_loot / 100
		when 'muerto' then v_kills * 2 - 10
		else -15 end;
	insert into public.matches (user_id, season, map, result, kills, loot, secs, points, uid)
		values (v_uid, p_season, left(coalesce(p_map, '?'), 24), p_result, v_kills, v_loot, v_secs, v_pts, p_uid);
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
revoke all on function public.submit_result(text, text, int, int, int, int, text) from public, anon;
grant execute on function public.submit_result(text, text, int, int, int, int, text) to authenticated;
