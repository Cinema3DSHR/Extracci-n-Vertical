#!/usr/bin/env python3
"""Uso real del proyecto de Supabase, SOLO LECTURA (Management API). No imprime correos, IDs de usuario ni IPs.
Uso:  SUPABASE_ACCESS_TOKEN=... python3 tools/online/supabase_usage.py [project_ref]
(En esta sesión de desarrollo el token lo agrega el proxy; en GitHub Actions va en el secreto SUPABASE_ACCESS_TOKEN.)
Muestra: tamaño de la base y de las tablas, usuarios y filas, partidas de las últimas 24 h y 7 días, y el consumo de las llamadas
de los últimos días si el plan guarda registros. Los mensajes de Realtime NO salen de acá: se ven en Supabase → Usage → Realtime Messages.
"""
import json, os, pathlib, subprocess, sys

REF = sys.argv[1] if len(sys.argv) > 1 else json.loads((pathlib.Path(__file__).resolve().parents[2] / "data" / "online.json").read_text())["url"].split("//")[1].split(".")[0]
TOKEN = os.environ.get("SUPABASE_ACCESS_TOKEN", "")

def api(method, path, body=None):
    cmd = ["curl", "-s", "-X", method, "https://api.supabase.com/v1/projects/%s%s" % (REF, path), "-H", "Content-Type: application/json"]
    if TOKEN:
        cmd += ["-H", "Authorization: Bearer " + TOKEN]
    if body is not None:
        cmd += ["-d", json.dumps(body)]
    out = subprocess.run(cmd, capture_output=True, text=True).stdout
    try:
        return json.loads(out)
    except Exception:
        return {"error": out[:200]}

def sql(q):
    r = api("POST", "/database/query", {"query": q})
    return r if isinstance(r, list) else []

def main():
    print("== Base de datos")
    for r in sql("select pg_size_pretty(pg_database_size(current_database())) as tamano"):
        print("  tamaño total:", r["tamano"], "(Free: 500 MB, Pro: 8 GB)")
    for r in sql("select relname as tabla, n_live_tup as filas, pg_size_pretty(pg_total_relation_size(relid)) as tamano from pg_stat_user_tables order by pg_total_relation_size(relid) desc limit 8"):
        print("  %-18s %8s filas %10s" % (r["tabla"], r["filas"], r["tamano"]))
    print("== Jugadores y partidas (sin datos personales)")
    for r in sql("""select (select count(*) from auth.users) as cuentas,
        (select count(*) from auth.users where last_sign_in_at > now() - interval '30 days') as activas_30d,
        (select count(*) from public.matches where created_at > now() - interval '1 day') as partidas_24h,
        (select count(*) from public.matches where created_at > now() - interval '7 days') as partidas_7d,
        (select count(*) from public.matches) as partidas_total,
        (select count(*) from public.account_bans where until is null or until > now()) as suspendidas"""):
        for k, v in r.items():
            print("  %-14s %s" % (k, v))
    print("== Configuración (decide el dueño)")
    for r in sql("select key, value from public.app_config order by key"):
        print("  %-22s %s" % (r["key"], r["value"]))
    print("== Llamadas a la API (registros del plan; en Free duran 1 día)")
    q = "select request.path as ruta, count(*) as n from edge_logs cross join unnest(metadata) as m cross join unnest(m.request) as request group by 1 order by n desc limit 12"
    res = api("GET", "/analytics/endpoints/logs.all?sql=" + q.replace(" ", "%20"))
    rows = res.get("result", []) if isinstance(res, dict) else []
    if rows:
        for r in rows:
            print("  %-45s %s" % (r.get("ruta"), r.get("n")))
    else:
        print("  (sin registros disponibles o el plan no los expone)")

if __name__ == "__main__":
    main()
