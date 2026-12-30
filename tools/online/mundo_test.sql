-- Las trampas y las reglas del mundo compartido, contra el SQL con el catálogo cargado (tools/online/sql_test.sh). Falla con una excepción si algo no anda.
create or replace function pg_temp.as_user(u uuid) returns void language plpgsql as $$
begin perform set_config('request.jwt.claim.sub', u::text, false); end $$;
create or replace function pg_temp.fails(q text, expect text) returns void language plpgsql as $$
begin
	execute q;
	raise exception 'debía fallar con «%»: %', expect, q;
exception when others then
	if position(expect in sqlerrm) = 0 then raise exception 'falló con «%» y se esperaba «%»: %', sqlerrm, expect, q; end if;
end $$;
-- guarda y dice qué contestó
create or replace function pg_temp.guarda(u uuid, s jsonb) returns text language plpgsql as $$
declare r jsonb; begin
	r := public.put_save((select save_rev from public.profiles where id = u) + 1, s, gen_random_uuid()::text);
	return case when (r ->> 'ok')::boolean then 'ok' else r ->> 'por' end;
end $$;

do $$
declare
	u uuid; v uuid; w uuid; s0 jsonb; s jsonb; r jsonb; r2 jsonb; n int; m int; k int; t text; q record; inc uuid; inc2 uuid; rev int; c public.cuentas; g jsonb; a public.npc; b public.npc;
begin
	insert into auth.users (email) values ('uno@example.com') returning id into u;
	insert into auth.users (email) values ('dos@example.com') returning id into v;
	insert into auth.users (is_anonymous) values (true) returning id into w;
	perform pg_temp.as_user(v); perform public.ensure_profile('Dos');
	perform pg_temp.as_user(w); perform public.ensure_profile('Invitado');
	perform pg_temp.as_user(u); perform public.ensure_profile('Uno');
	assert public.nick('dos') = 'nombre en uso' and public.nick((select nombre from public.npc where char_length(nombre) between 3 and 20 and nombre ~ '^[A-Za-z0-9 ]+$' limit 1)) = 'nombre en uso', 'ni el de otro ni el de un rival';
	select valor -> 'libro' into s0 from public.reglas where clave = 'inicio';
	assert (select libro from public.cuentas where user_id = u) = s0 and s0 ? 'w_m4a1', 'la cuenta nueva arranca con el libro de fábrica';
	s0 := '{"credits": 6000, "xp": 0, "owned": ["m1911", "m4a1"], "equipped": {"primary": "m4a1", "secondary": "m1911"}, "ammo": {"556_std": 180, "45acp_std": 96}, "stash_cap": 130, "gear": [],
		"supplies": {}, "worn": {"vest": {"id": "vest_1", "dur": 40}, "pack": {"id": "pack_1"}, "belt": {"id": "belt_1"}, "bolsa": {"id": "bolsa_1"}}, "contents": {"belt": [{"id": "inj_life", "n": 1}, {"id": "bandage", "n": 3}]},
		"selected": {"carg:m4a1": {"id": "carg:556:m4:std", "n": 30}, "carg:m1911": {"id": "carg:45acp:1911:std", "n": 8}, "cargs": [{"id": "carg:556:m4:std", "n": 0}, {"id": "carg:556:m4:std", "n": 0}],
		"rap": {"g_frag": 20, "g_incendiary": 5, "g_smoke": 10, "g_stun": 10, "inj_life": 100}}}';
	assert pg_temp.guarda(u, s0) = 'ok', 'la partida inicial';

	-- ---------------------------------------------------------------- trampas
	assert pg_temp.guarda(u, s0 || '{"credits": 900000}') = 'sin_fondos', 'plata inventada';
	assert pg_temp.guarda(u, s0 || '{"credits": -5}') = 'cifras', 'plata negativa';
	assert pg_temp.guarda(u, s0 || '{"supplies": {"oro_lingote": -500}, "credits": 900000}') = 'cifras', 'vender lo que no se tiene';
	assert pg_temp.guarda(u, jsonb_set(s0, '{supplies}', '{"no_existe": 3}')) = 'desconocido', 'un objeto que no existe';
	assert pg_temp.guarda(u, jsonb_set(s0, '{supplies}', '{"oro_lingote": 5}')) = 'no_se_vende', 'algo que sólo sale del edificio';
	assert pg_temp.guarda(u, jsonb_set(s0, '{gear}', '[{"id": "vest_6", "dur": 10}]')) = 'nivel', 'un chaleco negro en nivel 1';
	assert pg_temp.guarda(u, jsonb_set(s0, '{supplies}', '{"medkit": 999}')) = 'sin_fondos', 'curación sin pagar';
	assert pg_temp.guarda(u, jsonb_set(s0, '{ammo}', '{"556_std": 99999, "45acp_std": 96}')) = 'sin_fondos', 'balas sin pagar';
	assert pg_temp.guarda(u, s0 || '{"xp": 500000}') in ('experiencia', 'sin_fondos'), 'experiencia inventada';
	assert pg_temp.guarda(u, jsonb_set(s0, '{selected,caja}', '2')) = 'sin_fondos', 'la caja grande gratis';
	assert (select count(*) from public.rechazos where user_id = u) = 10, 'cada trampa queda anotada';
	assert (select save_rev from public.profiles where id = u) = 1 and (select save ->> 'credits' from public.profiles where id = u) = '6000', 'nada de eso se guardó';
	-- comprar pagando sí; y el mismo guardado dos veces no hace nada
	select cuesta into n from public._vivo where id = 'medkit';
	assert pg_temp.guarda(u, jsonb_set(s0, '{supplies}', '{"medkit": 2}') || jsonb_build_object('credits', 6000 - 2 * n)) = 'ok', 'dos botiquines pagados';
	select save_rev into rev from public.profiles where id = u;
	s := (select save from public.profiles where id = u);
	r := public.put_save(rev + 1, s, 'marca-1'); r2 := public.put_save(rev + 1, s, 'marca-1');
	assert (r ->> 'ok')::boolean and (r2 ->> 'ya')::boolean and (select save_rev from public.profiles where id = u) = rev + 1, 'repetir el envío no lo cuenta dos veces';
	r := public.put_save(rev + 1, s, 'otra');
	assert r ->> 'por' = 'conflicto' and r -> 'save' = s and r ->> 'marca' = 'marca-1', 'un teléfono atrasado recibe lo que vale';
	-- el precio cambiado a mano manda
	insert into public.precios (id, precio) values ('medkit', 1);
	assert (select cuesta from public._vivo where id = 'medkit') <= 1 and public.entrada() -> 'precios' ->> 'medkit' = '1', 'precio cambiado desde el panel';
	delete from public.precios;

	-- ---------------------------------------------------------------- la incursión
	assert (public.abrir_incursion(0, 0) ->> 'por') = 'conflicto', 'sin lo último subido no se abre';
	select save_rev into rev from public.profiles where id = u;
	assert (public.abrir_incursion(rev, 3) ->> 'por') = 'nivel', 'un contrato que no se ganó';
	assert jsonb_array_length(public._dia() -> 'lugar') = 2 and public._regla('dias') -> 'donde' ? (public._dia() -> 'lugar' ->> 1), 'el lugar del día';
	insert into public.nightfall_dias (dia, datos) values ((now() at time zone 'utc')::date, '{"id": "oro", "lugar": ["negro", "t04_e"]}') on conflict (dia) do update set datos = excluded.datos;
	r := public.abrir_incursion(rev, 0);
	assert (select count(*) from jsonb_array_elements(r -> 'botin') bb where bb ->> 2 = 'L' and (bb ->> 0) in ('eq_helmet_8', 'eq_vest_6', 'eq_cuello_3', 'eq_cara_7', 'eq_pack_8', 'pz_negra')) = 1, 'lo prometido va marcado: ' || (r -> 'botin')::text;
	delete from public.nightfall_dias;
	inc := (r ->> 'id')::uuid; n := jsonb_array_length(r -> 'rivales');
	assert (r ->> 'ok')::boolean and n = 45 and (r ->> 'gente')::int between 7 and 18, 'abre: ' || (r - 'rivales')::text;
	assert (select count(*) from public.npc where incursion = inc and estado = 'EN_INCURSION') = 45, 'los rivales quedan reservados';
	assert (public.abrir_incursion(rev, 0) ->> 'por') = 'abierta', 'dos a la vez no';
	-- otro jugador a la misma hora recibe a otros
	perform pg_temp.as_user(v);
	assert pg_temp.guarda(v, s0) = 'ok';
	r2 := public.abrir_incursion(1, 0); inc2 := (r2 ->> 'id')::uuid;
	assert not exists (select 1 from jsonb_array_elements(r -> 'rivales') x join jsonb_array_elements(r2 -> 'rivales') y on x -> 0 = y -> 0), 'nadie está en dos incursiones';
	-- no puede cerrar la de otro
	assert (public.cerrar_incursion(inc, 2, s0, '{"res": "extraido"}') ->> 'por') = 'incursion', 'la incursión de otro';
	assert (select cerrada from public.incursiones where id = inc) is null;

	-- cierra la suya, con resultados de los rivales: inflados se recortan
	perform pg_temp.as_user(u);
	update public.incursiones set abierta = now() - interval '12 minutes' where id = inc;
	select * into a from public.npc where incursion = inc order by id limit 1;
	select * into b from public.npc where incursion = inc order by id offset 1 limit 1;
	g := jsonb_build_object(a.id::text, '{"res": "salio", "bajas": 900, "cabezas": 900, "valor": 9000000, "mano_c": 9000, "bolsillo_c": 90, "te_bajo": 0, "lo_bajaste": 0, "por": ""}'::jsonb,
		b.id::text, '{"res": "cayo", "bajas": 1, "cabezas": 0, "valor": 0, "mano_c": -10, "bolsillo_c": -22, "te_bajo": 0, "lo_bajaste": 1, "por": "vos"}'::jsonb,
		(select npc.id::text from public.npc where incursion = inc2 limit 1), '{"res": "salio", "bajas": 5, "valor": 100}'::jsonb);
	s := jsonb_set(s, '{supplies,cobre}', '3') || jsonb_build_object('xp', 260);
	r := public.cerrar_incursion(inc, rev + 1, s, jsonb_build_object('res', 'extraido', 'bajas', 2, 'valor', 1500, 'secs', 700, 'gente', g), 'cierre-1');
	assert (r ->> 'ok')::boolean and (r ->> 'puntos')::int >= 110, 'cierra: ' || (r - 'save')::text;
	assert (public.cerrar_incursion(inc, rev + 1, s, '{"res": "extraido"}', 'cierre-1') ->> 'ya')::boolean, 'mandarlo de nuevo no lo cuenta dos veces';
	assert (select matches from public.rankings where user_id = u) = 1 and (select extractions from public.rankings where user_id = u) = 1, 'una sola partida en el ranking';
	assert (select count(*) from public.npc where incursion = inc) = 0, 'los rivales vuelven a estar libres';
	assert (select bajas <= 12 and mano <= a.mano + 0.31 and puntos <= 700 from public.npc where id = a.id), 'el resultado de un rival tiene techo';
	assert (select muertes = b.muertes + 1 from public.npc where id = b.id) and (select lo = 1 from public.cruces where user_id = u and npc_id = b.id), 'se acuerda de quién lo bajó';
	assert (select count(*) from public.npc where incursion = inc2 and incursiones > 0) = 0, 'a los de otra incursión no se les anota nada';

	-- inventar botín: 40 lingotes en una salida de 12 minutos
	select save_rev into rev from public.profiles where id = u;
	r := public.abrir_incursion(rev, 0); inc := (r ->> 'id')::uuid;
	update public.incursiones set abierta = now() - interval '12 minutes' where id = inc;
	r := public.cerrar_incursion(inc, rev + 1, jsonb_set(s, '{supplies,oro_lingote}', '400'), '{"res": "extraido", "bajas": 1, "valor": 900000, "secs": 700}', 'x1');
	assert r ->> 'por' = 'botin' and (r ->> 'cerrada')::boolean, 'botín imposible: ' || (r - 'save')::text;
	assert not (select save -> 'supplies' ? 'oro_lingote' from public.profiles where id = u), 'los lingotes no quedaron';
	-- cosas negras que el servidor no puso
	s := (select save from public.profiles where id = u);
	select save_rev into rev from public.profiles where id = u;
	r := public.abrir_incursion(rev, 0); inc := (r ->> 'id')::uuid;
	update public.incursiones set abierta = now() - interval '12 minutes', botin = '[["eq_vest_6", 1]]' where id = inc;
	r := public.cerrar_incursion(inc, rev + 1, jsonb_set(s, '{gear}', '[{"id": "helmet_8"}, {"id": "helmet_8"}, {"id": "cara_7"}, {"id": "cuello_3"}]'), '{"res": "extraido", "bajas": 0, "valor": 100, "secs": 700}', 'x2');
	assert r ->> 'por' = 'raros', 'cuatro cosas negras que nadie puso: ' || (r - 'save')::text;
	-- la que sí puso el servidor, sí
	select save_rev into rev from public.profiles where id = u;
	r := public.abrir_incursion(rev, 0); inc := (r ->> 'id')::uuid;
	update public.incursiones set abierta = now() - interval '12 minutes', botin = '[["eq_vest_6", 1]]' where id = inc;
	r := public.cerrar_incursion(inc, rev + 1, jsonb_set(s, '{gear}', '[{"id": "vest_6", "dur": 20}]'), '{"res": "extraido", "bajas": 0, "valor": 100, "secs": 700}', 'x3');
	assert (r ->> 'ok')::boolean, 'el chaleco negro que puso el servidor: ' || (r - 'save')::text;

	-- morir y querer quedarse con todo
	s := (select save from public.profiles where id = u);
	s := jsonb_set(jsonb_set(s, '{owned}', '["m1911", "m4a1", "ak47"]'), '{equipped,primary}', '"ak47"') || '{"worn": {"vest": {"id": "vest_6", "dur": 20}, "pack": {"id": "pack_1"}, "belt": {"id": "belt_1"}, "bolsa": {"id": "bolsa_1"}}, "gear": []}';
	update public.profiles set save = s, save_rev = save_rev + 1 where id = u returning save_rev into rev;
	update public.cuentas set libro = public._libro(s) where user_id = u;
	r := public.abrir_incursion(rev, 0); inc := (r ->> 'id')::uuid;
	assert (select debe from public.incursiones where id = inc) = '{"w_ak47": 1, "eq_vest_6": 1}', 'lo que arriesga: ' || (select debe::text from public.incursiones where id = inc);
	update public.incursiones set abierta = now() - interval '9 minutes' where id = inc;
	r := public.cerrar_incursion(inc, rev + 1, s, '{"res": "muerto", "bajas": 0, "valor": 0, "secs": 500}', 'x4');
	assert r ->> 'por' = 'debia' and not (r -> 'save' -> 'owned') ? 'ak47' and r -> 'save' -> 'worn' -> 'vest' is null, 'cayó: el arma y el chaleco se pierden igual';
	-- cerrar el juego adentro y seguir como si nada
	s := (select save from public.profiles where id = u) || '{"worn": {"vest": {"id": "vest_1"}, "pack": {"id": "pack_1"}, "belt": {"id": "belt_1"}, "bolsa": {"id": "bolsa_1"}}}';
	assert pg_temp.guarda(u, s) = 'ok';
	s := jsonb_set(jsonb_set(s, '{owned}', '["m1911", "m4a1", "ak47"]'), '{equipped,primary}', '"ak47"');
	s := jsonb_set(s, '{gear}', '[{"id": "vest_6", "dur": 20}]');
	update public.profiles set save = jsonb_set(s, '{worn,vest}', '{"id": "vest_6"}') || '{"gear": []}', save_rev = save_rev + 1 where id = u returning save_rev, save into rev, s;
	update public.cuentas set libro = public._libro(s) where user_id = u;
	r := public.abrir_incursion(rev, 0); inc := (r ->> 'id')::uuid;
	r := public.put_save(rev + 1, s, 'x5');
	assert r ->> 'por' = 'debia' and (select res from public.incursiones where id = inc) = 'abandono', 'dejarla colgada cuenta como abandono';

	-- ---------------------------------------------------------------- el préstamo se vence solo
	perform pg_temp.as_user(v);
	update public.incursiones set vence = now() - interval '1 minute' where id = inc2;
	update public.npc set vence = now() - interval '1 minute' where incursion = inc2;
	update public.npc set estado = 'RETIRADO' where incursion is distinct from inc2;      -- sólo quedan ésos
	perform pg_temp.as_user(w);
	assert pg_temp.guarda(w, s0) = 'ok', 'el invitado guarda igual que todos';
	r := public.abrir_incursion(1, 0);
	assert jsonb_array_length(r -> 'rivales') = 45 and (select count(*) from public.npc where incursion = inc2) = 0, 'los que se quedaron sin devolver vuelven a salir';
	-- y el que llega tarde no les puede anotar nada, pero su resultado sí vale
	perform pg_temp.as_user(v);
	update public.incursiones set abierta = now() - interval '50 minutes' where id = inc2;
	r2 := public.cerrar_incursion(inc2, 2, s0, jsonb_build_object('res', 'extraido', 'bajas', 1, 'valor', 0, 'secs', 900, 'gente', jsonb_build_object((r -> 'rivales' -> 0 ->> 0), '{"res": "salio", "bajas": 3, "valor": 100}'::jsonb)), 'tarde');
	assert (r2 ->> 'ok')::boolean and (select incursiones from public.npc where id = (r -> 'rivales' -> 0 ->> 0)::bigint) <= 1 and (select incursion from public.npc where id = (r -> 'rivales' -> 0 ->> 0)::bigint) = (r ->> 'id')::uuid, 'número de incursión vencido';
	update public.npc set estado = 'DISPONIBLE' where estado = 'RETIRADO';

	-- ---------------------------------------------------------------- ranking: con los mismos puntos, primero la persona
	update public.npc set puntos = 0, incursiones = 0;
	update public.npc set puntos = 500, incursiones = 30, extracciones = 30, bajas = 300, jugo_at = now() - interval '1 year' where id in (select npc.id from public.npc order by npc.id limit 60);
	update public.rankings set points = 500 where user_id = u;
	update public.rankings set points = 10 where user_id = v;
	perform pg_temp.as_user(u);
	r := public.ranking(50);
	assert (r -> 'yo' ->> 'puesto')::int = 1 and r -> 'arriba' -> 0 ->> 'nombre' = 'Uno' and (r -> 'arriba' -> 0 ->> 'yo')::boolean, 'empate en el primer puesto: la persona';
	update public.npc set puntos = 501 where id in (select npc.id from public.npc where puntos = 500 order by npc.id limit 49);
	r := public.ranking(50);
	assert (r -> 'yo' ->> 'puesto')::int = 50 and jsonb_array_length(r -> 'arriba') = 50 and (r ->> 'total')::int >= 62, 'empate en el puesto 50: la persona';
	assert jsonb_array_length(r -> 'cerca') = 7, 'los de al lado';

	-- ---------------------------------------------------------------- lo que acredita el dueño
	perform pg_temp.as_user(w);
	perform pg_temp.fails(format('set local role authenticated; select public.acreditar(%L, 5)', 'Uno'), 'permission denied');
	reset role;
	t := public.acreditar('dos@example.com', 50000, '{"w_ak47": 1, "eq_vest_4": 1, "medkit": 5, "ammo:762x39_ap": 90, "pz_mira_holo": 1, "carg:762x39:ak": 2, "XP": 51000}', 'Para probar');
	perform pg_temp.fails($q$select public.acreditar('dos@example.com', 5, '{"inventado": 1}')$q$, 'no están en el catálogo');
	perform pg_temp.fails($q$select public.acreditar('nadie', 5)$q$, 'no hay ninguna cuenta');
	perform pg_temp.as_user(v);
	assert (public.entrada() ->> 'regalos')::int = 1, 'el menú sabe que hay algo';
	select save_rev into rev from public.profiles where id = v;
	r := public.cobrar_regalos(rev);
	assert (r ->> 'ok')::boolean and (r -> 'save' ->> 'credits')::int = 56000 and r -> 'save' -> 'owned' ? 'ak47' and r -> 'save' -> 'supplies' ->> 'medkit' = '5', 'llegó: ' || (r -> 'dado')::text;
	assert (public.cobrar_regalos(rev + 1) ->> 'nada')::boolean, 'una sola vez';
	assert pg_temp.guarda(v, r -> 'save') = 'ok' and (select cr from public.cuentas where user_id = v) = 56000, 'y las cuentas siguen cerrando';

	-- ---------------------------------------------------------------- el jugador no toca nada por afuera
	set local role authenticated;
	foreach t in array array['cuentas', 'npc', 'incursiones', 'catalogo', 'regalos', 'precios', 'reglas', 'eventos', 'rechazos', 'cruces', 'compras_reales', '_tabla', '_vivo'] loop
		perform pg_temp.fails('select * from public.' || t, 'permission denied');
	end loop;
	perform pg_temp.fails($q$update public.profiles set save = '{"credits": 1e9}'$q$, 'permission denied');
	perform pg_temp.fails($q$select public._asentar(gen_random_uuid(), 1, '{}', '', null, null)$q$, 'permission denied');
	reset role;
	-- borrar la cuenta se lleva todo
	perform pg_temp.as_user(v); perform public.delete_my_account();
	assert (select count(*) from public.cuentas where user_id = v) + (select count(*) from public.incursiones where user_id = v) + (select count(*) from public.regalos where user_id = v) = 0, 'quedaron cosas de una cuenta borrada';
	raise notice 'MUNDO_TEST OK';
end $$;
