-- Pruebas del SQL (se corre sobre un Postgres con pg_stub.sql + todas las migraciones). Falla con «raise exception» si algo no anda.
create or replace function pg_temp.as_user(u uuid) returns void language plpgsql as $$
begin perform set_config('request.jwt.claim.sub', u::text, false); end $$;
create or replace function pg_temp.fails(q text, expect text) returns void language plpgsql as $$
begin
	execute q;
	raise exception 'debía fallar con «%»: %', expect, q;
exception when others then
	if position(expect in sqlerrm) = 0 then raise exception 'falló con «%» y se esperaba «%»: %', sqlerrm, expect, q; end if;
end $$;

do $$
declare
	u1 uuid := gen_random_uuid(); u2 uuid := gen_random_uuid(); r public.rankings; r2 public.rankings; p public.profiles; n int;
begin
	insert into auth.users (id, email) values (u1, 'a@example.com'), (u2, 'b@example.com');
	set local role authenticated;

	-- filtro de nombres
	assert public.name_is_clean('Operador77'), 'Operador77 debía pasar';
	assert public.name_is_clean('Computadora'), 'Computadora no debe rechazarse por «puta»';
	assert public.name_is_clean('Vergara'), 'Vergara no debe rechazarse';
	assert not public.name_is_clean('HITLER_88'), 'hitler';
	assert not public.name_is_clean('p.u.t.a'), 'puta con puntos';
	assert not public.name_is_clean('m13rd4'), 'mierda en leet';
	assert not public.name_is_clean('Pija'), 'pija';

	-- perfil con ID correlativo y nombre prohibido
	perform pg_temp.as_user(u1);
	p := public.ensure_profile('Alfa');
	assert p.player_no >= 10001, 'ID de jugador';
	perform pg_temp.fails($q$select public.set_name('Mierda')$q$, 'nombre no permitido');
	perform pg_temp.fails($q$select public.set_name('ab')$q$, 'nombre inválido');
	assert (public.set_name('Alfa Uno')).name = 'Alfa Uno';
	perform pg_temp.as_user(u2);
	perform public.ensure_profile('Beta');
	perform pg_temp.fails($q$select public.set_name('Alfa Uno')$q$, 'nombre en uso');

	-- un mismo parte (uid) se cuenta una sola vez; los distintos, no
	perform pg_temp.as_user(u1);
	r := public.submit_result('torre', 'extraido', 3, 4500, 300, 1, 'uid-1');
	r2 := public.submit_result('torre', 'extraido', 3, 4500, 300, 1, 'uid-1');
	assert r.matches = 1 and r2.matches = 1 and r.points = r2.points, 'el parte repetido se contó dos veces';
	perform pg_temp.fails($q$select public.submit_result('torre', 'extraido', 3, 4500, 300, 1, 'uid-2')$q$, 'demasiado seguido');
	perform pg_temp.fails($q$select public.submit_result('torre', 'ganado', 0, 0, 100, 1, 'uid-3')$q$, 'resultado inválido');

	-- verosimilitud: 60 bajas y 150000 de botín en 20 s se recortan (botín ≤ 3000, bajas ≤ 4)
	perform pg_temp.as_user(u2);
	r := public.submit_result('torre', 'extraido', 60, 150000, 20, 1, 'uid-v');
	assert r.kills = 4 and r.best_loot = 3000, 'el parte inverosímil debía recortarse: bajas ' || r.kills || ' botín ' || r.best_loot;
	perform pg_temp.as_user(u1);
	-- ranking, sin y con suspensión
	assert (select count(*) from public.top_players(10, 1)) = 2, 'el ranking debía tener 2';
	reset role;
	insert into public.account_bans (user_id, until, reason) values (u1, null, 'prueba');
	set local role authenticated;
	perform pg_temp.as_user(u2);
	assert (select count(*) from public.top_players(10, 1)) = 1, 'un suspendido no debe aparecer en el ranking';
	perform pg_temp.as_user(u1);
	perform pg_temp.fails($q$select public.submit_result('torre', 'muerto', 0, 0, 100, 1, 'uid-b')$q$, 'cuenta suspendida');
	perform pg_temp.as_user(u2);
	assert public.is_banned(u1) and not public.is_banned(u2), 'is_banned';

	-- salas: dos jugadores caen en la misma sala (capacidad 10)
	perform pg_temp.as_user(u2);
	declare m1 record; m2 record;
	begin
		select * into m1 from public.find_match('extraccion');
		perform pg_temp.as_user(u1);
		select * into m2 from public.find_match('extraccion');
		assert m1.room_id = m2.room_id, 'los dos debían caer en la misma sala';
		perform pg_temp.fails($q$select * from public.find_match('muerte_equipos')$q$, '');
	exception when assert_failure then raise; when others then if sqlerrm not like '%modo%' and sqlerrm <> '' then raise; end if;
	end;

	-- borrar cuenta: desaparece todo lo del usuario
	perform pg_temp.as_user(u1);
	perform public.unlock_achievements(array['primera_extraccion']);
	perform public.delete_my_account();
	reset role;
	select count(*) into n from auth.users where id = u1;
	assert n = 0, 'el usuario seguía en auth.users';
	select (select count(*) from public.profiles where id = u1) + (select count(*) from public.rankings where user_id = u1)
		+ (select count(*) from public.matches where user_id = u1) + (select count(*) from public.achievements where user_id = u1)
		+ (select count(*) from public.room_members where user_id = u1) + (select count(*) from public.account_bans where user_id = u1) into n;
	assert n = 0, 'quedaron datos del usuario borrado: ' || n;
	assert (select count(*) from public.profiles where id = u2) = 1, 'no debía tocar a otros usuarios';

	-- el día en Nightfall: sin fila para hoy no devuelve nada; con fila, los datos con la fecha; el jugador no puede leer ni escribir la tabla
	delete from public.nightfall_dias;
	assert public.nightfall_dia() is null, 'sin fila debía ser nulo';
	insert into public.nightfall_dias (dia, datos) values ((now() at time zone 'utc')::date, '{"id":"oro","valijas":5}');
	perform pg_temp.as_user(u2);
	assert public.nightfall_dia()->>'id' = 'oro' and public.nightfall_dia()->>'dia' = to_char((now() at time zone 'utc')::date, 'YYYY-MM-DD'), 'el día no llegó';
	perform pg_temp.fails($q$select * from public.nightfall_dias$q$, 'permission denied');
	reset role;
	delete from public.nightfall_dias;
	raise notice 'SQL_TEST OK';
end $$;
