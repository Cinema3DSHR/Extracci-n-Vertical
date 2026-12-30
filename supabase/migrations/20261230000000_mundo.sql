-- EL MUNDO COMPARTIDO (30/12/2026): catálogo con precios, libro de cuentas (dinero, balas, equipo), rivales de todos, incursiones y ranking mundial.
-- Idempotente. Cómo funciona y cómo agregar un objeto: docs/SERVIDOR.md.
--
-- LA REGLA DEL LIBRO. El teléfono guarda su partida entera; el servidor la compara con la anterior: lo que hay de más tuvo que comprarse (precio del catálogo), traerse de
-- una incursión que el servidor abrió, o venir de algo que él mismo anota (nivel, contrato, encargo, regalo). Si las cuentas no dan, no se guarda y el teléfono vuelve a lo
-- que dice el servidor. Un objeto nuevo entra solo con cargarlo en el catálogo: no hay que tocar estas funciones.

-- ================================================================ el catálogo
create table if not exists public.catalogo (
	id text primary key,                       -- w_ak47 · eq_vest_3 · pz_mira_holo · ammo:556_ap (una bala) · carg:556:m4:a · medkit · tela_nogal · mej_caja_1 …
	tipo text not null,
	nombre text not null default '',
	precio numeric,                            -- lo que sale en la tienda, por unidad (null = no se vende)
	cuesta numeric,                            -- lo menos que puede costar conseguirlo fuera de una incursión, con la mejor oferta (null = no hay forma)
	rinde numeric not null default 0,          -- lo más que se le puede sacar por unidad
	rinde_inc numeric not null default 0,      -- ídem, al volver de una incursión
	nivel int not null default 1,
	rareza int not null default 1 check (rareza between 0 and 6),
	da jsonb not null default '{}',            -- lo que viene con él, gratis ({id: cuántos})
	pide jsonb not null default '[]',          -- otras formas de conseguirlo: [{n: cuántos dan, pide: {id: cuántos}, cr: plata}, …] (trueques, mejoras del refugio)
	dur numeric,                               -- vida útil de fábrica (equipo)
	cae boolean not null default false,        -- puede aparecer en el edificio
	usd numeric,                               -- se vende con dinero real: sólo entra por una compra verificada
	version text not null default '',
	activo boolean not null default true
);
-- Un precio cambiado a mano desde el panel, sin publicar una versión: manda sobre el del catálogo hasta que se borre la fila.
create table if not exists public.precios (
	id text primary key references public.catalogo (id) on delete cascade,
	precio numeric not null check (precio >= 0),
	nota text not null default '',
	desde timestamptz not null default now(),
	hasta timestamptz
);
-- Las reglas del juego que el servidor necesita para sacar cuentas (experiencia, contratos, encargos, incursiones). Las carga la misma herramienta que el catálogo.
create table if not exists public.reglas (clave text primary key, valor jsonb not null, version text not null default '');

create or replace function public._regla(p_clave text) returns jsonb language sql stable security definer set search_path = public, pg_temp as $$
	select valor from public.reglas where clave = p_clave;
$$;

create or replace view public._vivo with (security_invoker = true) as
	select c.id, c.nivel, c.rareza, c.cae, c.da, c.pide, c.usd,
		case when c.usd is not null then null
			when p.precio is not null and coalesce(c.precio, 0) > 0 then least(floor(p.precio * c.cuesta / c.precio), c.cuesta)
			else c.cuesta end as cuesta,
		case when p.precio is not null and coalesce(c.precio, 0) > 0 then ceil(c.rinde * greatest(p.precio / c.precio, 1)) else c.rinde end as rinde,
		case when p.precio is not null and coalesce(c.precio, 0) > 0 then ceil(c.rinde_inc * greatest(p.precio / c.precio, 1)) else c.rinde_inc end as rinde_inc
	from public.catalogo c left join public.precios p on p.id = c.id and p.desde <= now() and (p.hasta is null or p.hasta > now());

-- ================================================================ el libro de cada jugador
create table if not exists public.cuentas (
	user_id uuid primary key references public.profiles (id) on delete cascade,
	cr bigint not null default 0,
	xp int not null default 0,
	libro jsonb not null default '{}',         -- cuánto tiene de cada cosa, contado por el servidor
	ultimo text not null default '',           -- el último guardado que se aceptó (repetirlo no hace nada)
	contratos_dia int not null default 0,      -- de qué día son los contratos cobrados, y cuánto se cobró
	contratos_cr int not null default 0,
	contratos_xp int not null default 0,
	encargos jsonb not null default '[]',      -- los que ya se pagaron
	diario text not null default '',           -- último día que retiró lo de la enfermería
	kit_at timestamptz,
	resto_cr numeric not null default 6000,    -- partidas rápidas: cuánto puede haber ganado desde la última vez (se llena con el tiempo)
	resto_xp numeric not null default 9000,
	resto_at timestamptz not null default now(),
	hoy date, hoy_cr numeric not null default 0,
	pedido_dia date,
	pedido_n int not null default 0,
	estilo numeric not null default 0,         -- −1 callado … 1 buscapleitos
	creada timestamptz not null default now()
);
create table if not exists public.rechazos (
	id bigint generated always as identity primary key,
	user_id uuid not null references auth.users (id) on delete cascade,
	at timestamptz not null default now(),
	por text not null,
	detalle jsonb not null default '{}'
);
create index if not exists rechazos_user on public.rechazos (user_id, at desc);
-- Lo que el dueño acredita o lo que se compró con dinero real: el jugador lo recibe la próxima vez que abre el menú, una sola vez.
create table if not exists public.regalos (
	id bigint generated always as identity primary key,
	user_id uuid not null references public.profiles (id) on delete cascade,
	cr int not null default 0 check (cr >= 0),
	cosas jsonb not null default '{}',
	motivo text not null default '',
	origen text not null default 'dueño',
	creado timestamptz not null default now(),
	cobrado timestamptz
);
create index if not exists regalos_pend on public.regalos (user_id) where cobrado is null;
-- Compras con dinero real: `recibo` es el número de la tienda, no se puede usar dos veces. La fila la escribe sólo el verificador (pendiente: docs/SERVIDOR.md).
create table if not exists public.compras_reales (
	recibo text primary key,
	user_id uuid not null references public.profiles (id) on delete cascade,
	producto text not null,
	usd numeric,
	estado text not null default 'pendiente' check (estado in ('pendiente', 'acreditada', 'devuelta')),
	regalo bigint references public.regalos (id),
	at timestamptz not null default now()
);

-- ================================================================ los rivales de todos
create table if not exists public.npc (
	id bigint generated always as identity primary key,
	nombre text not null unique,
	sigla text not null default '',
	perso text not null,
	mano numeric not null check (mano between 1 and 10),
	bolsillo numeric not null check (bolsillo between 0 and 4.4),
	bolsillo0 numeric not null,
	z int not null,
	xp int not null default 0, bajas int not null default 0, cabezas int not null default 0, muertes int not null default 0,
	incursiones int not null default 0, extracciones int not null default 0, botin bigint not null default 0,
	puntos int not null default 0 check (puntos >= 0),
	ultimas jsonb not null default '[]',
	estado text not null default 'DISPONIBLE' check (estado in ('DISPONIBLE', 'EN_INCURSION', 'RETIRADO')),
	incursion uuid,                            -- quién lo tiene prestado: sólo ese número puede anotarle algo
	vence timestamptz,                         -- hasta cuándo: después vuelve solo a estar disponible
	jugo_at timestamptz
);
create index if not exists npc_libres on public.npc (estado, vence);
create index if not exists npc_puntos on public.npc (puntos desc) where incursiones > 0;
-- La historia de cada jugador con cada rival.
create table if not exists public.cruces (
	user_id uuid not null references public.profiles (id) on delete cascade,
	npc_id bigint not null references public.npc (id) on delete cascade,
	te int not null default 0, lo int not null default 0,
	primary key (user_id, npc_id)
);
create table if not exists public.incursiones (
	id uuid primary key default gen_random_uuid(),
	user_id uuid not null references public.profiles (id) on delete cascade,
	contrato int not null default 0,
	gente int not null,
	botin jsonb not null default '[]',         -- lo mejor que hay en el edificio esta vez: [[id, cuántos], …]
	debe jsonb not null default '{}',          -- lo que pierde si no sale
	prestado boolean not null default false,
	evento text,
	abierta timestamptz not null default now(),
	vence timestamptz not null,
	cerrada timestamptz,
	res text check (res in ('extraido', 'muerto', 'abandono', 'anulada')),
	llevaba jsonb not null default '{}',       -- lo que salió de su cuenta mientras estaba adentro
	secs int, bajas int, valor int, puntos int
);
create index if not exists incursiones_user on public.incursiones (user_id, abierta desc);
create index if not exists incursiones_abiertas on public.incursiones (vence) where cerrada is null;
-- Lo que puede pasar en una incursión, y lo que el dueño programa por fechas.
create table if not exists public.eventos (
	id text primary key,
	nombre text not null check (char_length(nombre) between 3 and 28),
	texto text not null default '' check (char_length(texto) <= 110),
	datos jsonb not null default '{}',         -- peso, valijas, cortes, mult, oscuro, ascensor, voz, bolsas (como dia.gd) · xp y botin: veces
	peso numeric not null default 1,           -- cada cuánto sale, comparado con los demás
	desde timestamptz, hasta timestamptz,      -- con fechas: mientras dura, toca siempre
	activo boolean not null default true
);

do $$ declare t text; begin
	foreach t in array array['catalogo', 'precios', 'reglas', 'cuentas', 'rechazos', 'regalos', 'compras_reales', 'npc', 'cruces', 'incursiones', 'eventos'] loop
		execute format('alter table public.%I enable row level security', t);          -- sin políticas: sólo por las funciones
		execute format('revoke all on table public.%I from public, anon, authenticated', t);
	end loop;
end $$;
revoke all on public._vivo from public, anon, authenticated;

-- ================================================================ contar lo que tiene una partida guardada
-- Un objeto suelto con todo lo que trae puesto: «w_ak47+@r+mira_holo» = el arma y la mira; «carg:556:m4:ap:a» con 12 = un cargador ampliado y 12 balas.
create or replace function public._abre(p_id text, p_n numeric) returns table (id text, n numeric) language plpgsql immutable set search_path = public, pg_temp as $$
declare q text; i int := 0;
begin
	if p_id is null or p_id = '' then return; end if;
	if p_id like 'carg:%' then
		if split_part(p_id, ':', 3) not in ('e', 'r') then
			id := 'carg:' || split_part(p_id, ':', 2) || ':' || split_part(p_id, ':', 3) || case when split_part(p_id, ':', 5) <> '' then ':' || split_part(p_id, ':', 5) else '' end;
			n := 1; return next;
		end if;
		id := 'ammo:' || split_part(p_id, ':', 2) || '_' || split_part(p_id, ':', 4); n := p_n; return next;
	elsif p_id like 'w\_%' then
		foreach q in array string_to_array(p_id, '+') loop
			i := i + 1;
			if i = 1 then id := q; n := p_n; return next;
			elsif q not like '@%' and q <> '' then id := 'pz_' || q; n := p_n; return next;
			end if;
		end loop;
	elsif p_id like 'eq\_%' then id := split_part(p_id, '@', 1); n := p_n; return next;
	elsif p_id like 'ammo\_%' then id := 'ammo:' || substr(p_id, 6); n := p_n; return next;
	else id := p_id; n := p_n; return next;
	end if;
end $$;

create or replace function public._num(j jsonb) returns numeric language sql immutable as $$
	select case when jsonb_typeof(j) = 'number' then (j #>> '{}')::numeric when jsonb_typeof(j) = 'string' and (j #>> '{}') ~ '^-?[0-9]{1,12}$' then (j #>> '{}')::numeric else 0 end;
$$;

create or replace function public._libro(s jsonb) returns jsonb language sql stable security definer set search_path = public, pg_temp as $$
	with sel as (select case when jsonb_typeof(s -> 'selected') = 'object' then s -> 'selected' else '{}'::jsonb end as j),
	armas as (select distinct 'w_' || x as id from jsonb_array_elements_text(case when jsonb_typeof(s -> 'owned') = 'array' then s -> 'owned' else '[]' end) x),
	casillas as (select e from jsonb_each(case when jsonb_typeof(s -> 'contents') = 'object' then s -> 'contents' else '{}' end) k,
		jsonb_array_elements(case when jsonb_typeof(k.value) = 'array' then k.value else '[]' end) e where jsonb_typeof(e) = 'object'),
	crudo as (
		select id, 1::numeric n from armas
		union all select 'eq_' || (e ->> 'id'), 1 from jsonb_array_elements(case when jsonb_typeof(s -> 'gear') = 'array' then s -> 'gear' else '[]' end) e
		union all select 'eq_' || (k.value ->> 'id'), 1 from jsonb_each(case when jsonb_typeof(s -> 'worn') = 'object' then s -> 'worn' else '{}' end) k where jsonb_typeof(k.value) = 'object'
		union all select a.id, a.n from casillas, public._abre(e ->> 'id', public._num(e -> 'n')) a
		union all select a.id, a.n from jsonb_each(case when jsonb_typeof(s -> 'supplies') = 'object' then s -> 'supplies' else '{}' end) k, public._abre(k.key, public._num(k.value)) a
		union all select 'ammo:' || k.key, public._num(k.value) from jsonb_each(case when jsonb_typeof(s -> 'ammo') = 'object' then s -> 'ammo' else '{}' end) k
		union all select a.id, a.n from sel, jsonb_array_elements(case when jsonb_typeof(j -> 'cargs') = 'array' then j -> 'cargs' else '[]' end) e, public._abre(e ->> 'id', public._num(e -> 'n')) a
		-- el cargador puesto; si nunca se tocó, es el de fábrica
		union all select a.id, a.n from armas w, sel, public._abre(j -> ('carg:' || substr(w.id, 3)) ->> 'id', public._num(j -> ('carg:' || substr(w.id, 3)) -> 'n')) a
			where jsonb_typeof(j -> ('carg:' || substr(w.id, 3))) = 'object'
		union all select d.key, public._num(d.value) from armas w join public.catalogo c on c.id = w.id, sel, jsonb_each(coalesce(c.da -> 'puesto', '{}')) d
			where not j ? ('carg:' || substr(w.id, 3))
		-- las piezas de cada arma, puestas y guardadas
		union all select 'pz_' || p.pieza, 1 from sel, lateral (
			select distinct split_part(k.key, ':', 2) arma, x.pieza from jsonb_each(j) k, lateral (
				select v #>> '{}' pieza from jsonb_array_elements(case when jsonb_typeof(k.value) = 'array' then k.value else '[]' end) v where k.key like 'pzt:%'
				union select v.value #>> '{}' from jsonb_each(case when jsonb_typeof(k.value) = 'object' then k.value else '{}' end) v where k.key like 'pz:%' and v.key not in ('rieles', 'carg')) x
			where k.key like 'pz:%' or k.key like 'pzt:%') p
		union all select 'rap|' || k.key, public._num(k.value) from sel, jsonb_each(case when jsonb_typeof(j -> 'rap') = 'object' then j -> 'rap' else '{}' end) k
		union all select k, 1 from sel, jsonb_object_keys(j) k where k like 'tela\_%'
		union all select 'mej_caja_' || g, 1 from sel, generate_series(1, least(public._num(j -> 'caja')::int, 9)) g
		union all select 'mej_' || k.key || '_' || g, 1 from sel, jsonb_each(case when jsonb_typeof(j -> 'refugio') = 'object' then j -> 'refugio' else '{}' end) k,
			generate_series(1, least(public._num(k.value)::int, 9)) g where k.key <> 'dia'
		union all select 'mej_alijo', public._num(s -> 'stash_cap')
	), junto as (select id, sum(n) n from crudo where id is not null group by id)
	select coalesce(jsonb_object_agg(id, n), '{}') from junto where n <> 0;
$$;

create or replace function public._nivel(p_xp int) returns int language plpgsql stable security definer set search_path = public, pg_temp as $$
declare r jsonb := public._regla('xp'); lv int := 1; q int := greatest(p_xp, 0); pide int;
begin
	loop
		pide := (r ->> 'base')::int + (r ->> 'step')::int * (lv - 1);
		exit when lv >= (r ->> 'max_level')::int or q < pide;
		q := q - pide; lv := lv + 1;
	end loop;
	return lv;
end $$;

create or replace function public._mas(a jsonb, b jsonb) returns jsonb language sql immutable set search_path = public, pg_temp as $$
	select coalesce(jsonb_object_agg(k, n), '{}') from (select key k, sum(public._num(value)) n from (select * from jsonb_each(coalesce(a, '{}')) union all select * from jsonb_each(coalesce(b, '{}'))) t group by key) x;
$$;

-- Lo que pierde si no sale: las armas que lleva (menos las de fábrica) y lo que tiene puesto (menos lo de entrada, el cinturón y la mochila básica).
create or replace function public._debe(s jsonb) returns jsonb language sql stable security definer set search_path = public, pg_temp as $$
	select coalesce(jsonb_object_agg(id, n), '{}') from (
		select 'w_' || e.value as id, 1 as n from jsonb_each_text(case when jsonb_typeof(s -> 'equipped') = 'object' then s -> 'equipped' else '{}' end) e
			where e.value <> '' and not (public._regla('basicas') ? ('w_' || e.value)) and (s -> 'owned') ? e.value
		union all select 'eq_' || (k.value ->> 'id'), 1 from jsonb_each(case when jsonb_typeof(s -> 'worn') = 'object' then s -> 'worn' else '{}' end) k
			where jsonb_typeof(k.value) = 'object' and k.key <> 'belt' and not (public._regla('basicas') ? ('eq_' || (k.value ->> 'id')))) t;
$$;

-- La misma partida después de perder lo que llevaba (llevar.gd › caer): para el que cortó en el medio y quiso quedarse con todo.
create or replace function public._perder(s jsonb) returns jsonb language plpgsql stable security definer set search_path = public, pg_temp as $$
declare w text; k text; sel jsonb := coalesce(s -> 'selected', '{}'); own jsonb := coalesce(s -> 'owned', '[]'); puesto jsonb := coalesce(s -> 'worn', '{}'); cont jsonb := coalesce(s -> 'contents', '{}');
begin
	for w in select value from jsonb_each_text(coalesce(s -> 'equipped', '{}')) where value <> '' loop
		sel := sel - ('pz:' || w) - ('carg:' || w) - ('pzt:' || w);
		if not public._regla('basicas') ? ('w_' || w) then own := own - w; end if;
	end loop;
	for k in select jsonb_object_keys(puesto) loop
		if k <> 'belt' and jsonb_typeof(puesto -> k) = 'object' and not (public._regla('basicas') ? ('eq_' || (puesto -> k ->> 'id'))) then puesto := puesto - k; end if;
	end loop;
	foreach k in array array['vest', 'bolsa', 'pack'] loop
		if cont ? k then cont := jsonb_set(cont, array[k], '[]'); end if;
	end loop;
	return s || jsonb_build_object('owned', own, 'worn', puesto, 'contents', cont, 'selected', sel - 'prestado', 'equipped', '{"primary": "m4a1", "secondary": "m1911"}'::jsonb, 'raid', '{}'::jsonb);
end $$;

create or replace function public._rechazo(p_uid uuid, p_por text, p_det jsonb) returns void language sql security definer set search_path = public, pg_temp as $$
	insert into public.rechazos (user_id, por, detalle) values (p_uid, p_por, p_det);
	delete from public.rechazos where user_id = p_uid and at < now() - interval '60 days';
$$;

-- ================================================================ asentar un guardado en el libro
-- p_inc: la incursión en la que está («guardo mientras juego»). p_parte: además la cierra, con lo que hizo. Devuelve {ok, rev, …}; con ok = false, `por` dice qué no cierra
-- y `save` trae la partida que vale.
create or replace function public._asentar(p_uid uuid, p_rev int, p_save jsonb, p_marca text, p_inc uuid, p_parte jsonb) returns jsonb
language plpgsql security definer set search_path = public, pg_temp as $$
#variable_conflict use_variable
declare
	p public.profiles; c public.cuentas; i public.incursiones; lim jsonb := public._regla('limites'); rx jsonb := public._regla('xp');
	l1 jsonb; base jsonb; dif jsonb := '{}'; gratis jsonb := '{}'; q record; e text; x jsonb;
	cr1 numeric; xp1 int; dcr numeric; dxp int; dc0 numeric; lv0 int; lv1 int;
	margen numeric := 0; xpmax numeric := 0; paga numeric := 0; valor_d numeric := 0; vende numeric := 0; falta numeric; fxp numeric; veces numeric;
	cdia int := 0; ccr int := 0; cxp int := 0; nuevos jsonb := '[]'; diario text; kit boolean := false; ped int := 0;
	raros int := 0; por text := null; det jsonb := '{}'; cierra boolean := p_parte is not null; res text; pago jsonb; resto numeric; restox numeric; usado numeric; pasados int; mult numeric := 1; tope numeric := 0;
	secs int; quedan int; bajas int := 0; valor int := 0; fecha date := (now() at time zone 'utc')::date; perdio jsonb; anulada boolean := false; pts int := 0;
begin
	select * into p from public.profiles where id = p_uid for update;
	if not found then raise exception 'sin perfil'; end if;
	if public.is_banned(p_uid) then raise exception 'cuenta suspendida'; end if;
	select * into c from public.cuentas where user_id = p_uid for update;
	if coalesce(p_marca, '') <> '' and p_marca = c.ultimo then
		return jsonb_build_object('ok', true, 'ya', true, 'rev', p.save_rev);              -- se perdió la respuesta: ya estaba
	end if;
	if p_rev is distinct from p.save_rev + 1 then
		return jsonb_build_object('ok', false, 'por', 'conflicto', 'rev', p.save_rev, 'marca', c.ultimo, 'save', p.save);
	end if;
	if jsonb_typeof(p_save) is distinct from 'object' or length(p_save::text) > 90000 then raise exception 'partida inválida'; end if;

	-- la incursión abierta, si hay
	select * into i from public.incursiones where user_id = p_uid and cerrada is null order by abierta desc limit 1 for update;
	if cierra and (i.id is null or i.id is distinct from p_inc) then
		return jsonb_build_object('ok', false, 'por', 'incursion', 'rev', p.save_rev, 'save', p.save);
	end if;
	if i.id is not null and not cierra and p_inc is distinct from i.id then             -- la dejó colgada: cuenta como abandono
		cierra := true; p_parte := '{"res": "abandono"}';
	end if;

	l1 := public._libro(p_save);
	base := case when cierra then public._mas(c.libro, i.llevaba) else c.libro end;
	cr1 := public._num(p_save -> 'credits'); xp1 := public._num(p_save -> 'xp')::int;
	if cr1 < 0 or xp1 < 0 or cr1 > 100000000 or exists (select 1 from jsonb_each(l1) t where public._num(t.value) < 0) then por := 'cifras'; end if;      -- «tener −1000 vendas» era plata gratis
	dcr := cr1 - c.cr; dxp := xp1 - c.xp;

	if cierra then
		res := coalesce(p_parte ->> 'res', 'abandono');
		secs := least(greatest(public._num(p_parte -> 'secs')::int, 0), extract(epoch from now() - i.abierta)::int + 5);
		if res = 'anulada' then                                                        -- se cortó mientras cargaba: vale poco rato y pocas veces por día
			anulada := i.llevaba = '{}' and now() - i.abierta < interval '6 minutes' and (select count(*) from public.incursiones where user_id = p_uid and incursiones.res = 'anulada' and abierta > now() - interval '1 day') < 6;
			if not anulada then res := 'abandono'; end if;
		end if;
		if res not in ('extraido', 'muerto', 'abandono', 'anulada') then raise exception 'resultado inválido'; end if;
		mult := coalesce((public._regla('contratos') -> i.contrato ->> 3)::numeric, 1);
		bajas := case when res in ('extraido', 'muerto') then greatest(least(public._num(p_parte -> 'bajas')::int, (select count(*) from public.npc where incursion = i.id) + 4, secs / 6 + 2), 0) else 0 end;
		tope := case when res in ('extraido', 'muerto') then (lim ->> 'botin_base')::numeric * mult + bajas * (lim ->> 'botin_baja')::numeric else 0 end;
		if res = 'muerto' then tope := tope * (lim ->> 'botin_muerto')::numeric; end if;      -- del que cae sólo quedan el cinturón y la caja
	end if;

	-- qué hay de más y qué falta
	for q in
		select coalesce(a.key, b.key) id, public._num(a.value) - public._num(b.value) d from jsonb_each(l1) a full join jsonb_each(base) b on a.key = b.key
	loop
		if q.d <> 0 then dif := dif || jsonb_build_object(q.id, q.d); end if;
	end loop;
	for q in select d.key id, public._num(d.value) d, v.da from jsonb_each(dif) d join public._vivo v on v.id = d.key where public._num(d.value) > 0 and v.da <> '{}' loop
		gratis := public._mas(gratis, public._mas(q.da -> 'puesto', q.da -> 'mas'));          -- un arma nueva viene con su cargador y los de repuesto
	end loop;

	for q in select d.key id, v.pide from jsonb_each(dif) d join public._vivo v on v.id = d.key where public._num(d.value) > 0 and v.pide <> '[]' and not (cierra and p_parte ->> 'res' = 'extraido') loop
		for x in select * from jsonb_array_elements(q.pide) loop                               -- lo cambió: lo que entregó no se cuenta como vendido
			select least(ceil(public._num(dif -> q.id) / (x ->> 'n')::numeric), coalesce(min(floor(-public._num(dif -> t.key) / public._num(t.value))), 999)) into veces from jsonb_each(x -> 'pide') t;
			continue when veces is null or veces <= 0;
			dif := dif || jsonb_build_object(q.id, greatest(public._num(dif -> q.id) - veces * (x ->> 'n')::numeric, 0))
				|| (select coalesce(jsonb_object_agg(t.key, public._num(dif -> t.key) + veces * public._num(t.value)), '{}') from jsonb_each(x -> 'pide') t);
			paga := paga + veces * coalesce((x ->> 'cr')::numeric, 0);
		end loop;
	end loop;

	-- lo que el servidor sabe que le corresponde
	lv0 := public._nivel(c.xp); lv1 := public._nivel(xp1);
	if lv1 > lv0 then margen := margen + (select sum((rx ->> 'level_cr_base')::numeric + (rx ->> 'level_cr_step')::numeric * g) from generate_series(lv0 + 1, lv1) g); end if;
	cdia := public._num(p_save #> '{contracts,day}')::int;
	if cdia between extract(epoch from now())::bigint / 86400 - 1 and extract(epoch from now())::bigint / 86400 + 1 and cdia >= c.contratos_dia and jsonb_typeof(p_save #> '{contracts,list}') = 'array' then
		select least(coalesce(sum(public._num(k -> 'cr')), 0), (lim ->> 'contratos_cr')::int), least(coalesce(sum(public._num(k -> 'xp')), 0), (lim ->> 'contratos_xp')::int)
			into ccr, cxp from jsonb_array_elements(p_save #> '{contracts,list}') k where k -> 'done' = 'true';
		if cdia = c.contratos_dia then
			margen := margen + greatest(ccr - c.contratos_cr, 0); xpmax := xpmax + greatest(cxp - c.contratos_xp, 0);
			ccr := greatest(ccr, c.contratos_cr); cxp := greatest(cxp, c.contratos_xp);
		else margen := margen + ccr; xpmax := xpmax + cxp; end if;
	else cdia := c.contratos_dia; ccr := c.contratos_cr; cxp := c.contratos_xp; end if;
	if cierra and jsonb_typeof(p_save #> '{selected,encargos,hechos}') = 'array' then
		for e in select distinct z from jsonb_array_elements_text(p_save #> '{selected,encargos,hechos}') z loop
			x := public._regla('encargos') -> e;
			if x is not null and not c.encargos ? e then
				margen := margen + (x ->> 'valor')::numeric; xpmax := xpmax + (x ->> 'xp')::numeric; nuevos := nuevos || to_jsonb(e);
			end if;
		end loop;
	end if;
	diario := coalesce(p_save #>> '{selected,refugio,dia}', '');
	if diario ~ '^\d{4}-\d{2}-\d{2}$' and diario > c.diario and diario <= to_char(fecha + 1, 'YYYY-MM-DD') then
		margen := margen + coalesce((public._regla('diario') ->> least(public._num(p_save #> '{selected,refugio,enfermeria}')::int, 3))::numeric, 0);
	else diario := c.diario; end if;
	if public._num(p_save -> 'kit_t') > public._num(p.save -> 'kit_t') and (c.kit_at is null or c.kit_at < now() - interval '19 hours') then
		margen := margen + (lim ->> 'kit')::numeric; kit := true;
	end if;
	if cierra and res = 'extraido' and public._num(p_parte -> 'pedido') > 0 then              -- el comprador del día
		x := public._dia() -> 'pedido';
		ped := least(public._num(p_parte -> 'pedido')::int, (x ->> 1)::int - case when c.pedido_dia = fecha then c.pedido_n else 0 end);
		if ped > 0 then margen := margen + ped * (x ->> 3)::numeric; else ped := 0; end if;
	end if;

	-- la cuenta
	for q in select d.key id, public._num(d.value) - greatest(public._num(gratis -> d.key), 0) d, public._num(d.value) bruto, v.id vid, v.cuesta, v.rinde, v.rinde_inc, v.nivel, v.rareza, v.cae, v.usd
		from jsonb_each(dif) d left join public._vivo v on v.id = d.key
	loop
		if q.bruto < 0 then                                                            -- falta: lo vendió, lo gastó o lo llevó adentro
			if i.id is null or cierra then vende := vende - q.bruto * coalesce(q.rinde, 0); end if;
			continue;
		end if;
		if q.d <= 0 then continue; end if;
		if q.vid is null then
			if q.id like 'pz\_enc%' or q.id like 'enc\_%' then continue; end if;
			por := coalesce(por, 'desconocido'); det := det || jsonb_build_object(q.id, q.d); continue;
		end if;
		if q.usd is not null then por := coalesce(por, 'sin_compra'); det := det || jsonb_build_object(q.id, q.d); continue; end if;
		if cierra and res in ('extraido', 'muerto') then
			valor_d := valor_d + q.d * greatest(q.rinde_inc, coalesce(q.cuesta, 0) * 0.25);
			if q.rareza >= 5 and q.cae then
				raros := raros + greatest(q.d - coalesce((select sum(public._num(b -> 1)) from jsonb_array_elements(i.botin) b where b ->> 0 = q.id), 0), 0)::int;
			end if;
		elsif q.cuesta is null then por := coalesce(por, 'no_se_vende'); det := det || jsonb_build_object(q.id, q.d);
		elsif q.nivel > lv1 then por := coalesce(por, 'nivel'); det := det || jsonb_build_object(q.id, q.d);
		else paga := paga + q.d * q.cuesta; end if;
	end loop;

	-- partidas rápidas: lo que se pudo haber ganado desde la última vez
	pasados := extract(epoch from now() - c.resto_at)::int;
	resto := least(c.resto_cr + pasados * (lim ->> 'rapida_cr_s')::numeric, (lim ->> 'rapida_cr')::numeric);
	restox := least(c.resto_xp + pasados * (lim ->> 'rapida_xp_s')::numeric, (lim ->> 'rapida_xp')::numeric);
	usado := case when c.hoy = fecha then c.hoy_cr else 0 end;
	falta := dcr + paga - vende - margen;
	if cierra and res in ('extraido', 'muerto') then
		falta := falta + valor_d;
		valor := greatest(least(public._num(p_parte -> 'valor'), greatest(dcr, 0) + valor_d * 1.6 + 2000, tope), 0)::int;
		if raros > bajas * 3 + 2 then por := coalesce(por, 'raros'); det := det || jsonb_build_object('raros', raros); end if;
		if falta > tope then por := coalesce(por, 'botin'); det := det || jsonb_build_object('falta', round(falta), 'tope', round(tope));
		elsif falta > (lim ->> 'botin_aviso')::numeric * mult + bajas * (lim ->> 'botin_baja')::numeric then      -- se puede, pero es muchísimo: se acepta y queda anotado
			perform public._rechazo(p_uid, 'aviso: mucho botín', jsonb_build_object('valor', round(falta), 'bajas', bajas, 'secs', secs, 'inc', i.id));
		end if;
		xpmax := xpmax + ((rx ->> 'extract')::numeric + (rx ->> 'kill')::numeric * bajas + valor / (rx ->> 'loot_div')::numeric) * coalesce((select (datos ->> 'xp')::numeric from public.eventos where id = i.evento), 1) + 60;
	elsif falta > 0 then
		if falta > least(resto, (lim ->> 'rapida_dia')::numeric - usado) then
			por := coalesce(por, 'sin_fondos'); det := det || jsonb_build_object('falta', round(falta), 'habia', round(resto));
		end if;
		resto := greatest(resto - falta, 0); usado := usado + falta;
	end if;
	fxp := dxp - xpmax;
	if fxp > 0 then
		if fxp > restox then por := coalesce(por, 'experiencia'); det := det || jsonb_build_object('xp', round(fxp), 'habia', round(restox)); end if;
		restox := greatest(restox - fxp, 0);
	end if;

	-- no salió: lo que llevaba no puede seguir estando
	if cierra and res in ('muerto', 'abandono') and not i.prestado and por is null then
		quedan := (select coalesce(sum(greatest(public._num(l1 -> d.key) - (public._num(base -> d.key) - public._num(d.value)), 0)), 0) from jsonb_each(i.debe) d)::int;
		if quedan >= 2 then por := 'debia';
		elsif quedan = 1 then perform public._rechazo(p_uid, 'aviso: conservó una', i.debe); end if;      -- puede ser otra igual que guardó en la caja: se anota y nada más
	end if;
	if por is not null then
		perform public._rechazo(p_uid, por, det || jsonb_build_object('rev', p_rev, 'cierra', cierra, 'cr', dcr, 'xp', dxp));
		if coalesce((lim ->> 'estricto')::boolean, true) or por = 'debia' then
			if cierra then                                                             -- la incursión se cierra igual; lo que llevaba, perdido
				perdio := case when i.prestado or anulada then p.save when i.llevaba = '{}' then public._perder(p.save) else p.save end;
				perform public._cerrar_inc(p_uid, i, case when res = 'extraido' then 'abandono' else res end, p_parte, secs, 0, 0);
				update public.profiles set save = perdio, save_rev = save_rev + 1, updated_at = now() where id = p_uid returning * into p;
				update public.cuentas set libro = public._libro(perdio), ultimo = coalesce(p_marca, '') where user_id = p_uid;
				return jsonb_build_object('ok', false, 'por', por, 'rev', p.save_rev, 'save', p.save, 'cerrada', true);
			end if;
			return jsonb_build_object('ok', false, 'por', por, 'rev', p.save_rev, 'save', p.save);
		end if;
	end if;

	update public.profiles set save = p_save, save_rev = p_rev, updated_at = now() where id = p_uid;
	if cierra then
		pts := public._cerrar_inc(p_uid, i, res, p_parte, secs, bajas, valor);
	elsif i.id is not null then
		update public.incursiones set llevaba = (select coalesce(jsonb_object_agg(k, n), '{}') from (select key k, public._num(value) + greatest(-public._num(dif -> key), 0) n from jsonb_each(llevaba)
			union all select key, -public._num(value) from jsonb_each(dif) where public._num(value) < 0 and not i.llevaba ? key) t) where id = i.id;
	end if;
	update public.cuentas set cr = cr1, xp = xp1, libro = l1, ultimo = coalesce(p_marca, ''), contratos_dia = cdia, contratos_cr = ccr, contratos_xp = cxp, encargos = c.encargos || nuevos, diario = diario,
		kit_at = case when kit then now() else c.kit_at end, resto_cr = resto, resto_xp = restox, resto_at = now(), hoy = fecha, hoy_cr = usado,
		pedido_dia = case when ped > 0 then fecha else c.pedido_dia end, pedido_n = case when ped > 0 then ped + case when c.pedido_dia = fecha then c.pedido_n else 0 end else c.pedido_n end
		where user_id = p_uid;
	return jsonb_build_object('ok', true, 'rev', p_rev, 'puntos', pts, 'valor', valor, 'bajas', bajas);
end $$;

-- ================================================================ cerrar una incursión: puntos, rivales y ranking
create or replace function public._puntos(p_res text, p_bajas int, p_valor int) returns int language sql immutable as $$
	select case p_res when 'extraido' then 100 + p_bajas * 5 + least(p_valor, 30000) / 100 when 'muerto' then p_bajas * 2 - 10 when 'abandono' then -15 when 'sigue' then p_bajas * 2 else 0 end;
$$;

create or replace function public._cerrar_inc(p_uid uuid, i public.incursiones, p_res text, p_parte jsonb, p_secs int, p_bajas int, p_valor int) returns int
language plpgsql security definer set search_path = public, pg_temp as $$
declare rx jsonb := public._regla('xp'); q record; h jsonb; v_res text; b int; v int; pts int := public._puntos(p_res, p_bajas, p_valor); caidos int := 0;
begin
	-- los que se prestaron: sólo si todavía son de esta incursión (si se venció el préstamo, ya son de otra)
	for q in select n.id from public.npc n where n.incursion = i.id order by n.id for update loop
		h := case when jsonb_typeof(p_parte -> 'gente') = 'object' then p_parte -> 'gente' -> q.id::text end;
		if h is null or jsonb_typeof(h) <> 'object' or p_res in ('anulada', 'abandono') then
			update public.npc set estado = 'DISPONIBLE', incursion = null, vence = null where id = q.id;
			continue;
		end if;
		v_res := case h ->> 'res' when 'salio' then 'extraido' when 'cayo' then 'muerto' else 'sigue' end;
		b := greatest(least(public._num(h -> 'bajas')::int, i.gente, 12), 0);
		v := case when v_res = 'extraido' then greatest(least(public._num(h -> 'valor')::int, 40000), 0) else 0 end;
		update public.npc set estado = 'DISPONIBLE', incursion = null, vence = null, jugo_at = now(),
			incursiones = incursiones + 1, bajas = npc.bajas + b, cabezas = cabezas + greatest(least(public._num(h -> 'cabezas')::int, b), 0),
			muertes = muertes + (v_res = 'muerto')::int, extracciones = extracciones + (v_res = 'extraido')::int, botin = npc.botin + v,
			xp = npc.xp + (rx ->> 'kill')::int * b + case v_res when 'extraido' then (rx ->> 'extract')::int + v / (rx ->> 'loot_div')::int when 'muerto' then (rx ->> 'death')::int else 0 end,
			puntos = greatest(npc.puntos + public._puntos(v_res, b, v), 0),
			mano = round(least(greatest(mano + least(greatest(public._num(h -> 'mano_c') / 100.0, -0.3), 0.3), 1), 10), 2),
			bolsillo = round(least(greatest((bolsillo + least(greatest(public._num(h -> 'bolsillo_c') / 100.0, -2), 2)) * 0.88 + bolsillo0 * 0.12, 0), 4.4), 2),
			ultimas = (select coalesce(jsonb_agg(z order by o), '[]') from (select z, o from jsonb_array_elements(ultimas || jsonb_build_array(jsonb_build_array(h ->> 'res', b, v, left(coalesce(h ->> 'por', ''), 24)))) with ordinality t(z, o) order by o desc limit 6) u)
			where id = q.id;
		if public._num(h -> 'te_bajo') > 0 or public._num(h -> 'lo_bajaste') > 0 then
			caidos := caidos + (public._num(h -> 'lo_bajaste') > 0)::int;
			insert into public.cruces as k (user_id, npc_id, te, lo) values (p_uid, q.id, (public._num(h -> 'te_bajo') > 0)::int, (public._num(h -> 'lo_bajaste') > 0)::int)
				on conflict (user_id, npc_id) do update set te = k.te + excluded.te, lo = k.lo + excluded.lo;
		end if;
	end loop;
	update public.incursiones set cerrada = now(), res = p_res, secs = p_secs, bajas = p_bajas, valor = p_valor, puntos = pts where id = i.id;
	if p_res = 'anulada' then return 0; end if;
	insert into public.matches (user_id, season, map, result, kills, loot, secs, points, uid) values (p_uid, 1, 'meridiano', p_res, p_bajas, p_valor, p_secs, pts, i.id::text) on conflict do nothing;
	insert into public.rankings as r (user_id, season, points, matches, extractions, deaths, kills, loot_total, best_loot)
		values (p_uid, 1, greatest(pts, 0), 1, (p_res = 'extraido')::int, (p_res = 'muerto')::int, p_bajas, p_valor * (p_res = 'extraido')::int, p_valor * (p_res = 'extraido')::int)
	on conflict (user_id, season) do update set points = greatest(r.points + pts, 0), matches = r.matches + 1, extractions = r.extractions + excluded.extractions, deaths = r.deaths + excluded.deaths,
		kills = r.kills + excluded.kills, loot_total = r.loot_total + excluded.loot_total, best_loot = greatest(r.best_loot, excluded.best_loot), updated_at = now();
	if p_res in ('extraido', 'muerto') then                                             -- cómo juega: buscapleitos o callado
		update public.cuentas set estilo = round(estilo * 0.75 + 0.25 * least(greatest((p_bajas - 2) / 3.0, -1), 1), 3) where user_id = p_uid;
	end if;
	return pts;
end $$;

-- ================================================================ el día y los eventos
create or replace function public._dia() returns jsonb language plpgsql stable security definer set search_path = public, pg_temp as $$
declare f date := (now() at time zone 'utc')::date; d jsonb; r jsonb := public._regla('dias'); k int := abs(hashtext('ev ' || f::text)); x jsonb; v numeric;
begin
	select datos into d from public.nightfall_dias where dia = f;
	d := coalesce(d, jsonb_build_object('id', r -> 'ids' ->> (k % jsonb_array_length(r -> 'ids'))));
	x := coalesce(d -> 'pedido', r -> 'pedidos' -> (k / 97 % jsonb_array_length(r -> 'pedidos')));
	select max(rinde) into v from public.catalogo where id = x ->> 0;                       -- [qué, cuántos, veces que paga, cuánto de más por uno]
	if r ? 'lugares' and not d ? 'lugar' then                                              -- el lugar del día: [qué clase de equipo, en qué sector]
		d := d || jsonb_build_object('lugar', jsonb_build_array(r -> 'lugares' -> (k / 11 % jsonb_array_length(r -> 'lugares')) -> 0, r -> 'donde' -> (k / 1013 % jsonb_array_length(r -> 'donde'))));
	end if;
	return d || jsonb_build_object('dia', to_char(f, 'YYYY-MM-DD'), 'pedido', jsonb_build_array(x -> 0, x -> 1, x -> 2, round(coalesce(v, 0) * least(greatest((x ->> 2)::numeric, 1.1), 3) / 10) * 10 + 10));
end $$;
create or replace function public.nightfall_dia() returns jsonb language sql stable security definer set search_path = public, pg_temp as $$ select public._dia(); $$;

-- El evento que está corriendo por fecha, si hay uno: se muestra en el menú.
create or replace function public._programado() returns public.eventos language sql stable security definer set search_path = public, pg_temp as $$
	select * from public.eventos where activo and hasta is not null and coalesce(desde, now()) <= now() and hasta > now() order by desde desc nulls last limit 1;
$$;

-- ================================================================ abrir una incursión
create or replace function public.abrir_incursion(p_rev int, p_contrato int, p_prestado boolean default false) returns jsonb
language plpgsql security definer set search_path = public, pg_temp as $$
declare v_uid uuid := auth.uid(); p public.profiles; c public.cuentas; v_i public.incursiones; ct jsonb; lim jsonb := public._regla('limites'); n int; lv int; ev public.eventos; bot jsonb := '[]'; q record; g jsonb;
	k int; r record; v_veces numeric; blanco numeric;
begin
	if v_uid is null then raise exception 'sin sesión'; end if;
	if public.is_banned(v_uid) then raise exception 'cuenta suspendida'; end if;
	select * into p from public.profiles where id = v_uid for update;
	if not found then raise exception 'sin perfil'; end if;
	select * into c from public.cuentas where user_id = v_uid for update;
	if p_rev is distinct from p.save_rev then return jsonb_build_object('ok', false, 'por', 'conflicto', 'rev', p.save_rev, 'marca', c.ultimo, 'save', p.save); end if;
	select * into v_i from public.incursiones where user_id = v_uid and cerrada is null order by abierta desc limit 1;
	if found then return jsonb_build_object('ok', false, 'por', 'abierta', 'id', v_i.id); end if;
	if (select count(*) from public.incursiones where user_id = v_uid and abierta > now() - interval '1 hour') >= (lim ->> 'por_hora')::int then return jsonb_build_object('ok', false, 'por', 'seguido'); end if;
	ct := public._regla('contratos') -> p_contrato;                                      -- [nivel, gente, minutos, mult, nombre]
	lv := public._nivel(c.xp);
	if ct is null then raise exception 'contrato inválido'; end if;
	if lv < (ct ->> 0)::int then return jsonb_build_object('ok', false, 'por', 'nivel'); end if;
	if p_prestado and p_contrato <> 0 then raise exception 'el prestado es sólo para reconocimiento'; end if;

	-- cuánta gente: la del contrato, más si salís a pelear, menos si vas callado, y un poco de azar
	n := least(greatest((ct ->> 1)::int + round(c.estilo * 3)::int + floor(random() * 5)::int - 2, (lim ->> 'gente_min')::int), (lim ->> 'gente_max')::int);
	-- el evento: el programado o, a veces, uno al azar
	ev := public._programado();
	if ev.id is null and random() < (lim ->> 'evento')::numeric then
		select * into ev from public.eventos where activo and hasta is null and peso > 0 order by -ln(1 - random()) / peso limit 1;
	end if;
	-- lo mejor que hay en el edificio
	v_veces := coalesce((ev.datos ->> 'botin')::numeric, 1);
	for r in select key::int nv, value v from jsonb_each(public._regla('botin')) loop
		k := floor(((r.v ->> 0)::numeric + ((r.v ->> 1)::numeric - (r.v ->> 0)::numeric) * p_contrato / 5.0) * v_veces + random())::int;
		for q in select id from public.catalogo where cae and activo and usd is null and rareza = r.nv order by random() limit k loop bot := bot || jsonb_build_array(jsonb_build_array(q.id, 1)); end loop;
	end loop;

	-- lo prometido en el lugar del día (de nivel 5 para arriba): marcado con «L» para que el juego lo ponga ahí
	for q in select x.v -> 1 as cuantos, x.v -> 2 as de from jsonb_array_elements(public._regla('dias') -> 'lugares') x(v) where x.v -> 0 = public._dia() -> 'lugar' -> 0 loop
		for r in select e.id from jsonb_array_elements_text(q.de) e(id) join public.catalogo ca on ca.id = e.id and ca.activo order by random() limit (q.cuantos #>> '{}')::int loop
			bot := bot || jsonb_build_array(jsonb_build_array(r.id, 1, 'L'));
		end loop;
	end loop;

	insert into public.incursiones (user_id, contrato, gente, botin, debe, prestado, evento, vence)
		values (v_uid, p_contrato, n, bot, case when p_prestado then '{}' else public._debe(p.save) end, p_prestado, ev.id, now() + make_interval(mins => (ct ->> 2)::int + 25)) returning * into v_i;
	-- los rivales, cerca de tu nivel: nadie más los puede tener mientras tanto
	blanco := least(1 + lv * 0.3 + p_contrato * 0.6, 8);
	with elige as (
		select id from public.npc where estado = 'DISPONIBLE' or (estado = 'EN_INCURSION' and vence < now())
		order by abs(mano - blanco) * 0.35 + random() * 3 - case when exists (select 1 from public.cruces x where x.npc_id = npc.id and x.user_id = v_uid) then 0.5 else 0 end
		limit (lim ->> 'prestamo')::int for update skip locked),
	toma as (update public.npc set estado = 'EN_INCURSION', incursion = v_i.id, vence = v_i.vence where id in (select id from elige) returning *)
	select jsonb_agg(jsonb_build_array(t.id, t.nombre, t.sigla, t.perso, t.mano, t.bolsillo, t.bolsillo0, t.z, t.xp, t.bajas, t.cabezas, t.muertes, t.incursiones, t.extracciones, t.botin, coalesce(x.te, 0), coalesce(x.lo, 0), t.puntos) order by t.id)
		into g from toma t left join public.cruces x on x.npc_id = t.id and x.user_id = v_uid;
	return jsonb_build_object('ok', true, 'id', v_i.id, 'gente', n, 'rivales', coalesce(g, '[]'), 'botin', bot, 'dia', public._dia(),
		'evento', case when ev.id is null then null else ev.datos || jsonb_build_object('id', ev.id, 'n', ev.nombre, 't', ev.texto) end);
end $$;

-- p_parte: {res: extraido | muerto | abandono | anulada, bajas, valor, secs, pedido, gente: {id: {res, bajas, cabezas, valor, mano_c, bolsillo_c, te_bajo, lo_bajaste, por}}}
create or replace function public.cerrar_incursion(p_id uuid, p_rev int, p_save jsonb, p_parte jsonb, p_marca text default '') returns jsonb
language plpgsql security definer set search_path = public, pg_temp as $$
begin
	if auth.uid() is null then raise exception 'sin sesión'; end if;
	if jsonb_typeof(p_parte) is distinct from 'object' or length(p_parte::text) > 20000 then raise exception 'parte inválido'; end if;
	return public._asentar(auth.uid(), p_rev, p_save, p_marca, p_id, p_parte);
end $$;

-- ================================================================ la partida guardada
drop function if exists public.put_save(int, jsonb);
create or replace function public.put_save(p_rev int, p_save jsonb, p_marca text default '', p_inc uuid default null) returns jsonb
language plpgsql security definer set search_path = public, pg_temp as $$
begin
	if auth.uid() is null then raise exception 'sin sesión'; end if;
	return public._asentar(auth.uid(), p_rev, p_save, p_marca, p_inc, null);
end $$;

-- Cada cuenta arranca con lo mismo: el libro del que recién empieza.
create or replace function public._cuenta_nueva() returns trigger language plpgsql security definer set search_path = public, pg_temp as $$
declare x jsonb := public._regla('inicio');
begin
	insert into public.cuentas (user_id, cr, xp, libro) values (new.id, coalesce((x ->> 'cr')::int, 0), coalesce((x ->> 'xp')::int, 0), coalesce(x -> 'libro', '{}')) on conflict do nothing;
	return new;
end $$;
drop trigger if exists cuenta_nueva on public.profiles;
create trigger cuenta_nueva after insert on public.profiles for each row execute function public._cuenta_nueva();

-- El nick: '' = se puede usar; si no, por qué. Se pregunta ANTES de crear la cuenta. Con ñ y acentos; los nombres de los rivales también están tomados.
do $$ declare q text; begin
	for q in select conname from pg_constraint where conrelid = 'public.profiles'::regclass and contype = 'c' and pg_get_constraintdef(oid) like '%name%' loop execute format('alter table public.profiles drop constraint %I', q); end loop;
end $$;
alter table public.profiles add constraint profiles_name_check check (char_length(name) between 3 and 20);
create or replace function public.nick(p_name text) returns text language plpgsql stable security definer set search_path = public, pg_temp as $$
declare v text := btrim(coalesce(p_name, ''));
begin
	if char_length(v) not between 3 and 20 or v !~ '^[A-Za-z0-9ÁÉÍÓÚÜÑáéíóúüñ_ .-]+$' or v ~ '  ' then return 'nombre inválido'; end if;
	if not public.name_is_clean(translate(v, 'ÁÉÍÓÚÜÑáéíóúüñ', 'AEIOUUNaeiouun')) then return 'nombre no permitido'; end if;
	if exists (select 1 from public.profiles where lower(name) = lower(v) and id is distinct from auth.uid()) or exists (select 1 from public.npc where lower(nombre) = lower(v)) then return 'nombre en uso'; end if;
	return '';
end $$;
create or replace function public.ensure_profile(p_name text) returns public.profiles language plpgsql security definer set search_path = public, pg_temp as $$
declare r public.profiles; mal text;
begin
	if auth.uid() is null then raise exception 'sin sesión'; end if;
	select * into r from public.profiles where id = auth.uid();
	if found then return r; end if;
	mal := public.nick(p_name);
	if mal <> '' then raise exception '%', mal; end if;
	insert into public.profiles (id, name) values (auth.uid(), btrim(p_name)) returning * into r;
	return r;
exception when unique_violation then raise exception 'nombre en uso';
end $$;
create or replace function public.set_name(p_name text) returns public.profiles language plpgsql security definer set search_path = public, pg_temp as $$
declare r public.profiles; mal text := public.nick(p_name);
begin
	if auth.uid() is null then raise exception 'sin sesión'; end if;
	if mal <> '' then raise exception '%', mal; end if;
	update public.profiles set name = btrim(p_name), updated_at = now() where id = auth.uid() returning * into r;
	return r;
exception when unique_violation then raise exception 'nombre en uso';
end $$;
revoke all on function public.nick(text), public.ensure_profile(text), public.set_name(text) from public, anon, authenticated;
grant execute on function public.nick(text) to anon, authenticated;
grant execute on function public.ensure_profile(text), public.set_name(text) to authenticated;

-- La partida y el nombre se escriben sólo por las funciones.
drop policy if exists profiles_update_own on public.profiles;
revoke insert, update, delete on public.profiles from anon, authenticated;
alter table public.profiles drop constraint if exists profiles_save_check;
revoke all on function public.submit_result(text, text, int, int, int, int, text) from public, anon, authenticated;       -- los resultados salen de cerrar_incursion

-- ================================================================ regalos (lo que acredita el dueño) y compras
-- Lo aplica el servidor en la partida guardada y en el libro a la vez. El teléfono primero sube lo suyo y después baja esto.
create or replace function public.cobrar_regalos(p_rev int) returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare v_uid uuid := auth.uid(); p public.profiles; r public.regalos; s jsonb; q record; dado jsonb := '[]'; cat public.catalogo; g int;
begin
	if v_uid is null then raise exception 'sin sesión'; end if;
	select * into p from public.profiles where id = v_uid for update;
	if not found then raise exception 'sin perfil'; end if;
	if not exists (select 1 from public.regalos where user_id = v_uid and cobrado is null) then return jsonb_build_object('ok', true, 'nada', true); end if;
	if p_rev is distinct from p.save_rev or p.save = '{}' or exists (select 1 from public.incursiones where user_id = v_uid and cerrada is null) then return jsonb_build_object('ok', false, 'por', 'conflicto', 'rev', p.save_rev); end if;
	perform 1 from public.cuentas where user_id = v_uid for update;
	s := p.save;
	for r in select * from public.regalos where user_id = v_uid and cobrado is null order by id for update loop
		s := jsonb_set(s, '{credits}', to_jsonb(public._num(s -> 'credits') + r.cr));
		for q in select key id, public._num(value)::int n from jsonb_each(r.cosas) loop
			if q.id = 'XP' then s := jsonb_set(s, '{xp}', to_jsonb(greatest(public._num(s -> 'xp') + q.n, 0))); continue; end if;      -- experiencia: sube el nivel, sin el premio en plata de cada nivel
			select * into cat from public.catalogo where id = q.id;
			if not found or q.n <= 0 then continue; end if;
			if cat.tipo = 'arma' then
				if not s -> 'owned' ? substr(q.id, 3) then s := jsonb_set(s, '{owned}', (s -> 'owned') || to_jsonb(substr(q.id, 3))); end if;
			elsif cat.tipo = 'equipo' then
				for g in 1 .. least(q.n, 20) loop s := jsonb_set(s, '{gear}', coalesce(s -> 'gear', '[]') || jsonb_build_object('id', substr(q.id, 4), 'dur', coalesce(cat.dur, 0))); end loop;
			elsif cat.tipo = 'tela' then s := jsonb_set(s, array['selected', q.id], '"1"');
			elsif cat.tipo = 'municion' then s := jsonb_set(s, array['ammo', substr(q.id, 6)], to_jsonb(public._num(s -> 'ammo' -> substr(q.id, 6)) + q.n));
			elsif cat.tipo = 'cargador' then
				for g in 1 .. least(q.n, 40) loop s := jsonb_set(s, '{selected,cargs}', coalesce(s #> '{selected,cargs}', '[]') || jsonb_build_object('id',
					'carg:' || split_part(q.id, ':', 2) || ':' || split_part(q.id, ':', 3) || ':std' || case when split_part(q.id, ':', 4) <> '' then ':' || split_part(q.id, ':', 4) else '' end, 'n', 0)); end loop;
			elsif cat.tipo in ('mejora', 'rapida') then continue;
			else s := jsonb_set(s, array['supplies', q.id], to_jsonb(public._num(s -> 'supplies' -> q.id) + q.n)); end if;
		end loop;
		update public.regalos set cobrado = now() where id = r.id;
		dado := dado || jsonb_build_object('cr', r.cr, 'cosas', r.cosas, 'motivo', r.motivo);
	end loop;
	update public.profiles set save = s, save_rev = save_rev + 1, updated_at = now() where id = v_uid returning * into p;
	update public.cuentas set cr = public._num(s -> 'credits'), xp = public._num(s -> 'xp'), libro = public._libro(s) where user_id = v_uid;
	return jsonb_build_object('ok', true, 'rev', p.save_rev, 'save', s, 'dado', dado);
end $$;

-- Sólo desde el panel o la herramienta del dueño (tools/online/servidor.py acreditar): por correo, nombre o número de jugador.
create or replace function public.acreditar(p_quien text, p_cr int, p_cosas jsonb default '{}', p_motivo text default '') returns text language plpgsql security definer set search_path = public, pg_temp as $$
declare u record; mal text;
begin
	select p.id, p.name, p.player_no into u from public.profiles p join auth.users a on a.id = p.id
		where lower(a.email) = lower(btrim(p_quien)) or lower(p.name) = lower(btrim(p_quien)) or p.player_no::text = btrim(p_quien) limit 1;
	if not found then raise exception 'no hay ninguna cuenta «%»', p_quien; end if;
	select string_agg(k, ', ') into mal from jsonb_object_keys(coalesce(p_cosas, '{}')) k where k <> 'XP' and not exists (select 1 from public.catalogo c where c.id = k);
	if mal is not null then raise exception 'no están en el catálogo: %', mal; end if;
	insert into public.regalos (user_id, cr, cosas, motivo) values (u.id, p_cr, coalesce(p_cosas, '{}'), p_motivo);
	return format('%s (n.º %s): %s CR y %s cosas. Lo recibe la próxima vez que abra el menú.', u.name, u.player_no, p_cr, (select count(*) from jsonb_object_keys(coalesce(p_cosas, '{}'))));
end $$;

-- ================================================================ al entrar: todo lo que el menú necesita, en un solo viaje
create or replace function public.entrada() returns jsonb language plpgsql stable security definer set search_path = public, pg_temp as $$
declare v_uid uuid := auth.uid(); ev public.eventos;
begin
	if v_uid is null then raise exception 'sin sesión'; end if;
	ev := public._programado();
	return jsonb_build_object('dia', public._dia(),
		'evento', case when ev.id is null then null else ev.datos || jsonb_build_object('id', ev.id, 'n', ev.nombre, 't', ev.texto, 'hasta', ev.hasta) end,
		'precios', coalesce((select jsonb_object_agg(id, precio) from public.precios where desde <= now() and (hasta is null or hasta > now())), '{}'),
		'regalos', (select count(*) from public.regalos where user_id = v_uid and cobrado is null),
		'abierta', (select id from public.incursiones where user_id = v_uid and cerrada is null order by abierta desc limit 1));
end $$;

-- ================================================================ el ranking mundial: jugadores y rivales juntos
-- Con los mismos puntos va primero la persona. Los rivales aparecen cuando ya jugaron.
create or replace view public._tabla with (security_invoker = true) as
	select row_number() over (order by puntos desc, persona desc, extracciones desc, bajas desc, desde, id) as puesto, * from (
		select p.name as nombre, r.points as puntos, r.extractions as extracciones, r.kills as bajas, r.matches as partidas, r.deaths as muertes, true as persona, p.created_at as desde, p.id::text as id, r.best_loot as mejor
			from public.rankings r join public.profiles p on p.id = r.user_id where r.season = 1 and not public.is_banned(r.user_id)
		union all
		select left(case when n.sigla = '' then n.nombre else n.sigla || '·' || n.nombre end, 20), n.puntos, n.extracciones, n.bajas, n.incursiones, n.muertes, false, n.jugo_at, n.id::text, 0
			from public.npc n where n.incursiones > 0 and n.estado <> 'RETIRADO') t;
revoke all on public._tabla from public, anon, authenticated;

create or replace function public.ranking(p_limit int default 50) returns jsonb language sql stable security definer set search_path = public, pg_temp as $$
	with t as (select * from public._tabla), yo as (select puesto from t where id = auth.uid()::text),
	fila as (select puesto, jsonb_build_object('puesto', puesto, 'nombre', nombre, 'puntos', puntos, 'extracciones', extracciones, 'bajas', bajas, 'partidas', partidas, 'muertes', muertes, 'persona', persona,
		'yo', id = auth.uid()::text, 'mejor', mejor) f from t)
	select jsonb_build_object('total', (select count(*) from t), 'arriba', coalesce((select jsonb_agg(f order by puesto) from fila where puesto <= least(greatest(p_limit, 1), 100)), '[]'),
		'cerca', coalesce((select jsonb_agg(f order by fila.puesto) from fila, yo where fila.puesto between yo.puesto - 3 and yo.puesto + 3), '[]'),
		'yo', (select f from fila, yo where fila.puesto = yo.puesto));
$$;

-- ================================================================ quién puede llamar a qué
do $$ declare f text; begin
	for f in select p.oid::regprocedure::text from pg_proc p where p.pronamespace = 'public'::regnamespace and p.proname = any (array['_regla', '_abre', '_num', '_libro', '_nivel', '_mas', '_debe', '_perder', '_rechazo',
		'_asentar', '_puntos', '_cerrar_inc', '_dia', '_programado', '_cuenta_nueva', 'acreditar', 'abrir_incursion', 'cerrar_incursion', 'put_save', 'cobrar_regalos', 'entrada', 'ranking', 'nightfall_dia']) loop
		execute 'revoke all on function ' || f || ' from public, anon, authenticated';
		if f !~ '^(public\.)?(_|acreditar)' then execute 'grant execute on function ' || f || ' to authenticated'; end if;
	end loop;
end $$;
