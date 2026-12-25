-- EL DÍA EN NIGHTFALL: qué abunda, cuántas valijas caen y qué compra alguien hoy. El dueño carga filas (una por fecha) desde el panel; si para hoy no hay, el juego usa
-- el día que sale de la fecha (systems/modes/dia.gd, que además recorta cualquier valor fuera de rango). Se puede repetir.
--   insert into public.nightfall_dias (dia, datos) values ('2026-12-31', '{"id":"oro","n":"FIN DE AÑO","t":"El banco quedó sin custodia.","valijas":5,"mult":1.3,"peso":{"oro_lingote":3},"pedido":["whisky",3,3.0]}');
-- Claves de «datos» (todas optativas): id (un día conocido como base) · n (nombre) · t (una línea) · peso {cosa: veces} · valijas · cortes · mult · oscuro 0–0,5 · ascensor 0–0,7 · voz · bolsas · pedido [cosa, cuántos, veces que paga].
create table if not exists public.nightfall_dias (
	dia date primary key,
	datos jsonb not null default '{}'::jsonb check (jsonb_typeof(datos) = 'object' and length(datos::text) < 4000)
);
alter table public.nightfall_dias enable row level security;      -- sin políticas: sólo se lee por la función y se carga desde el panel
revoke all on table public.nightfall_dias from public, anon, authenticated;

create or replace function public.nightfall_dia()
returns jsonb language sql stable security definer set search_path = public as $$
	select datos || jsonb_build_object('dia', to_char(dia, 'YYYY-MM-DD')) from public.nightfall_dias where dia = (now() at time zone 'utc')::date;
$$;
revoke all on function public.nightfall_dia() from public, anon;
grant execute on function public.nightfall_dia() to authenticated;
