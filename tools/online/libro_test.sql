-- Repite contra el servidor lo que jugó tests/libro.gd (psql -v archivo=/ruta/libro.jsonl). Lo legítimo tiene que pasar, y sin gastar el margen de las partidas rápidas.
\set ON_ERROR_STOP 1
create temp table pasos (n bigserial, j text);
\set orden '\\copy pasos (j) from ' :archivo ' with (format csv, delimiter E''\\x02'', quote E''\\x01'')'
:orden
create temp table salio (n bigint, u int, op text, que text, ok boolean, por text, gasto numeric, xp numeric, det jsonb);
do $$
declare q record; ids uuid[] := '{}'; v uuid; r jsonb; rev int; inc uuid; c0 public.cuentas; c1 public.cuentas; s jsonb; j jsonb;
begin
	for q in select n, pasos.j::jsonb j from pasos order by n loop
		j := q.j; s := j -> 'save';
		if j ->> 'op' = 'nuevo' then
			v := gen_random_uuid(); inc := null;
			insert into auth.users (id, email) values (v, 'libro' || q.n || '@example.com');
			perform set_config('request.jwt.claim.sub', v::text, false);
			perform public.ensure_profile('Libro ' || q.n);
			insert into public.nightfall_dias (dia, datos) values ((now() at time zone 'utc')::date, j -> 'dia') on conflict (dia) do update set datos = excluded.datos;
		end if;
		select save_rev into rev from public.profiles where id = v;
		if j ->> 'op' = 'siembra' then
			update public.profiles set save = s, save_rev = save_rev + 1 where id = v;
			update public.cuentas set libro = public._libro(s), cr = (s ->> 'credits')::numeric, xp = (s ->> 'xp')::numeric where user_id = v;
			continue;
		end if;
		update public.cuentas set resto_cr = 25000, resto_xp = 40000, resto_at = now(), hoy_cr = 0 where user_id = v;
		select * into c0 from public.cuentas where user_id = v;
		if j ->> 'op' = 'abre' then
			r := public.put_save(rev + 1, s, 'm' || q.n);
			if not (r ->> 'ok')::boolean then raise exception 'no guardó antes de abrir: %', r - 'save'; end if;
			update public.incursiones set abierta = abierta - interval '2 hours' where user_id = v;
			r := public.abrir_incursion(rev + 1, 0, false);
			if not (r ->> 'ok')::boolean then raise exception 'no abrió: %', r - 'save'; end if;
			inc := (r ->> 'id')::uuid;
		elsif j ->> 'op' = 'cierra' then
			update public.incursiones set abierta = now() - make_interval(secs => (j ->> 'secs')::int) where id = inc;
			r := public.cerrar_incursion(inc, rev + 1, s, j -> 'parte', 'm' || q.n);
			inc := null;
		else r := public.put_save(rev + 1, s, 'm' || q.n, inc); end if;
		select * into c1 from public.cuentas where user_id = v;
		insert into salio values (q.n, (j ->> 'u')::int, j ->> 'op', j ->> 'que', (r ->> 'ok')::boolean, r ->> 'por', c1.hoy_cr - c0.hoy_cr, c0.resto_xp - c1.resto_xp,
			(select detalle from public.rechazos where user_id = v order by id desc limit 1));
	end loop;
	delete from public.nightfall_dias;
end $$;
select op, count(*) n, count(*) filter (where not ok) mal, round(max(gasto)) margen_cr, round(max(xp)) margen_xp from salio group by 1 order by 3 desc, 4 desc;
select n, u, op, que, por, det from salio where not ok limit 12;
select n, u, op, que, gasto, xp from salio where ok and op not in ('rápida') and (gasto > case op when 'arma' then 400 when 'cierra' then 300 else 60 end or xp > 5) order by gasto desc limit 15;
do $$ declare m int; begin
	select count(*) into m from salio where not ok or (op <> 'rápida' and (gasto > case op when 'arma' then 400 when 'cierra' then 300 else 60 end or xp > 5));      -- un arma comprada con cargador ampliado trae los de repuesto ampliados
	if m > 0 then raise exception 'LIBRO: % cosas legítimas no cerraron', m; end if;
	raise notice 'LIBRO OK';
end $$;
