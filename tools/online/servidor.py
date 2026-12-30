#!/usr/bin/env python3
"""EL SERVIDOR DE EXTRACCIÓN VERTICAL: todo lo que el dueño hace sobre él, desde acá (docs/SERVIDOR.md). Management API de Supabase.
En la sesión de desarrollo la credencial la agrega el proxy; en una PC va en SUPABASE_ACCESS_TOKEN. Nunca imprime claves.

  python3 tools/online/servidor.py estado                              cuántas cuentas, partidas, rivales y rechazos hay (sólo lee)
  python3 tools/online/servidor.py migrar                              aplica supabase/migrations/*.sql (se puede repetir)
  python3 tools/online/servidor.py catalogo                            sube precios, reglas y eventos (supabase/catalogo.json, que sale de tests/catalogo.tscn)
  python3 tools/online/servidor.py npc                                 suma la gente del mundo que falte (supabase/npc.json)
  python3 tools/online/servidor.py cuentas                             ajustes del registro: invitados, correo sin confirmar, contraseña de 8
  python3 tools/online/servidor.py acreditar QUIEN CR [id=n …] [--motivo "…"]      dinero y cosas para una cuenta (correo, nick o número)
  python3 tools/online/servidor.py nivel QUIEN N                       pone el nivel de una cuenta directo en su ficha (fuera de una incursión; lo ve al volver a abrir el juego)
  python3 tools/online/servidor.py precio ID CR [--dias N]             cambia un precio ya mismo, sin publicar (0 días = hasta nuevo aviso; «precio ID -» lo saca)
  python3 tools/online/servidor.py evento ID HORAS                     pone un evento para todos durante esas horas (ID de supabase/limites.json; HORAS 0 = cortarlo)
  python3 tools/online/servidor.py conectar REF                        apunta el juego a un proyecto (data/online.json: dirección y clave pública)
  python3 tools/online/servidor.py limpiar                             borra las cuentas de prueba (Prueba######) y, si no queda ninguna otra, pone a los rivales de cero
  python3 tools/online/servidor.py sql                                 imprime el SQL del catálogo y los rivales (para la base local de prueba)
"""
import json, os, pathlib, subprocess, sys, tempfile

RAIZ = pathlib.Path(__file__).resolve().parents[2]
ORG = "elsoqebicghkbzzyavgx"            # la organización «Extracción Vertical». Cualquier otra (BLACK VEIL) no se toca nunca.
ONLINE = RAIZ / "data" / "online.json"


def ref():
    return json.loads(ONLINE.read_text())["url"].split("//")[1].split(".")[0]


def api(metodo, ruta, cuerpo=None):
    cmd = ["curl", "-sS", "-X", metodo, "https://api.supabase.com/v1" + ruta, "-H", "Content-Type: application/json", "-w", "\n%{http_code}", "--max-time", "55"]
    if os.environ.get("SUPABASE_ACCESS_TOKEN"):
        cmd += ["-H", "Authorization: Bearer " + os.environ["SUPABASE_ACCESS_TOKEN"]]
    tmp = None
    if cuerpo is not None:
        tmp = tempfile.NamedTemporaryFile("w", suffix=".json", delete=False)
        json.dump(cuerpo, tmp); tmp.close()
        cmd += ["--data-binary", "@" + tmp.name]
    out = subprocess.run(cmd, capture_output=True, text=True).stdout
    if tmp:
        os.unlink(tmp.name)
    txt, _, code = out.rpartition("\n")
    try:
        d = json.loads(txt) if txt.strip() else None
    except ValueError:
        d = txt[:300]
    if not code.isdigit() or not 200 <= int(code) < 300:
        sys.exit("ERROR %s %s: %s" % (code, ruta.split("/")[-1], json.dumps(d, ensure_ascii=False)[:600]))
    return d


def mio(r):
    p = api("GET", "/projects/" + r)
    if ORG not in (p.get("organization_id"), p.get("organization_slug")):
        sys.exit("Ese proyecto no es de la organización de Extracción Vertical: no se toca.")
    if p.get("status") != "ACTIVE_HEALTHY":
        sys.exit("El proyecto está %s: hay que despertarlo desde el panel." % p.get("status"))
    return p


def correr(q, leer=False):
    return api("POST", "/projects/%s/database/query%s" % (ref(), "/read-only" if leer else ""), {"query": q})


def lit(t):                               # texto → literal de SQL
    return "'" + str(t).replace("'", "''") + "'"


def entero(x):                            # Godot escribe 400.0 donde va 400
    if isinstance(x, dict):
        return {k: entero(v) for k, v in x.items()}
    if isinstance(x, list):
        return [entero(v) for v in x]
    return int(x) if isinstance(x, float) and x.is_integer() else x


def sql_catalogo():
    d = entero(json.loads((RAIZ / "supabase" / "catalogo.json").read_text()))
    v = lit(d["version"])
    j = lambda x: lit(json.dumps(x, ensure_ascii=False, separators=(",", ":"))) + "::jsonb"
    cols = "id, tipo, nombre, precio, cuesta, rinde, rinde_inc, nivel, rareza, da, pide, dur, cae, usd"
    tipos = "id text, tipo text, nombre text, precio numeric, cuesta numeric, rinde numeric, rinde_inc numeric, nivel int, rareza int, da jsonb, pide jsonb, dur numeric, cae boolean, usd numeric"
    sube = ", ".join("%s = excluded.%s" % (c, c) for c in cols.split(", ")[1:])
    return "begin;\n" + "".join([
        "insert into public.catalogo (%s, version, activo) select %s, %s, true from jsonb_to_recordset(%s) as t(%s) on conflict (id) do update set %s, version = excluded.version, activo = true;\n" % (cols, cols, v, j(d["catalogo"]), tipos, sube),
        # lo que ya no está en el juego no se vende ni aparece, pero el que lo tiene lo conserva
        "update public.catalogo set activo = false, cae = false, precio = null, cuesta = null, pide = '[]' where version <> %s;\n" % v,
        "insert into public.reglas (clave, valor, version) select key, value, %s from jsonb_each(%s) on conflict (clave) do update set valor = excluded.valor, version = excluded.version;\n" % (v, j(d["reglas"])),
        "update public.reglas set valor = (valor - 'save') || jsonb_build_object('libro', public._libro(valor -> 'save')) where clave = 'inicio' and valor ? 'save';\n",
        "insert into public.eventos (id, nombre, texto, datos, peso) select id, nombre, texto, datos, peso from jsonb_to_recordset(%s) as t(id text, nombre text, texto text, datos jsonb, peso numeric) "
        "on conflict (id) do update set nombre = excluded.nombre, texto = excluded.texto, datos = excluded.datos, peso = excluded.peso;\n" % j(d["eventos"]),
        "delete from public.eventos where id <> all (array(select x ->> 'id' from jsonb_array_elements(%s) x));\n" % j(d["eventos"]),
        "commit;\n"])


def sql_npc():
    g = json.loads((RAIZ / "supabase" / "npc.json").read_text())
    return ("insert into public.npc (nombre, sigla, perso, mano, bolsillo, bolsillo0, z) select x ->> 0, x ->> 1, x ->> 2, (x ->> 3)::numeric, (x ->> 4)::numeric, (x ->> 4)::numeric, (x ->> 5)::int "
            "from jsonb_array_elements(%s::jsonb) x on conflict (nombre) do nothing;\n" % lit(json.dumps(g, ensure_ascii=False, separators=(",", ":"))))


def conectar(r):
    p = mio(r)
    clave = ""
    for k in api("GET", "/projects/%s/api-keys" % r):              # sólo la pública: la otra ni se guarda ni se muestra
        if k.get("name") == "anon":
            clave = k["api_key"]
    if not clave:
        sys.exit("No apareció la clave pública.")
    d = json.loads(ONLINE.read_text())
    d["url"], d["anon_key"] = "https://%s.supabase.co" % r, clave
    ONLINE.write_text(json.dumps(d, ensure_ascii=False, indent=1) + "\n")
    print("El juego apunta a «%s» (%s)." % (p["name"], p["region"]))


def main():
    a = sys.argv[1:]
    if not a or a[0] in ("-h", "--help"):
        print(__doc__); return
    if a[0] == "sql":
        sys.stdout.write(sql_catalogo() + sql_npc()); return
    if a[0] == "conectar":
        conectar(a[1]); return
    mio(ref())
    if a[0] == "migrar":
        for f in sorted((RAIZ / "supabase" / "migrations").glob("*.sql")):
            correr("begin;\n" + f.read_text() + "\ncommit;")
            print("ok", f.name)
    elif a[0] == "catalogo":
        correr(sql_catalogo())
        print("ok", correr("select count(*) filter (where activo) cosas, max(version) version from public.catalogo", True))
    elif a[0] == "npc":
        correr(sql_npc())
        print("ok", correr("select count(*) gente from public.npc", True))
    elif a[0] == "cuentas":
        c = {"external_anonymous_users_enabled": True, "external_email_enabled": True, "mailer_autoconfirm": True, "password_min_length": 8, "disable_signup": False, "rate_limit_anonymous_users": 60}
        r = api("PATCH", "/projects/%s/config/auth" % ref(), c)
        print("ok", {k: r.get(k) for k in c})
    elif a[0] == "acreditar":
        mot, l = "", a[1:]
        if "--motivo" in l:
            i = l.index("--motivo"); mot = l[i + 1]; l = l[:i] + l[i + 2:]
        cosas = {x.rsplit("=", 1)[0]: int(x.rsplit("=", 1)[1]) for x in l[2:]}
        print(correr("select public.acreditar(%s, %d, %s::jsonb, %s) as listo" % (lit(l[0]), int(l[1]), lit(json.dumps(cosas)), lit(mot))))
    elif a[0] == "nivel":
        r = json.loads((RAIZ / "data" / "economy.json").read_text())["xp"]
        n = max(1, min(int(a[2]), int(r["max_level"])))
        xp = sum(int(r["base"]) + int(r["step"]) * k for k in range(n - 1))
        print(correr("with q as (select id from public.profiles p where lower(name) = lower(%s) and save <> '{}' and not exists (select 1 from public.incursiones i where i.user_id = p.id and i.cerrada is null)), "
            "c as (update public.cuentas set xp = %d where user_id in (select id from q)) "
            "update public.profiles set save = jsonb_set(save, '{xp}', '%d'), save_rev = save_rev + 1, updated_at = now() where id in (select id from q) returning name, public._nivel(%d) nivel, save_rev" % (lit(a[1]), xp, xp, xp))
            or "no se cambió: no existe esa cuenta o está adentro de una incursión")
    elif a[0] == "precio":
        if a[2] == "-":
            print(correr("delete from public.precios where id = %s returning id" % lit(a[1])))
        else:
            dias = float(a[a.index("--dias") + 1]) if "--dias" in a else 0
            print(correr("insert into public.precios (id, precio, hasta) values (%s, %s, %s) on conflict (id) do update set precio = excluded.precio, desde = now(), hasta = excluded.hasta returning id, precio, hasta"
                % (lit(a[1]), float(a[2]), "now() + interval '%s days'" % dias if dias > 0 else "null")))
    elif a[0] == "evento":
        h = float(a[2])
        print(correr("update public.eventos set desde = %s, hasta = %s where id = %s returning id, nombre, desde, hasta" % ((("now()", "now() + interval '%s hours'" % h) if h > 0 else ("null", "null")) + (lit(a[1]),))))
    elif a[0] == "limpiar":
        print(correr("delete from auth.users where id in (select id from public.profiles where name ~ '^Prueba[0-9]{6}$') or (email ~ '^prueba[0-9]{6}@extraccionvertical\\.com$') returning 1 as cuenta"))
        print(correr("update public.npc set xp = 0, bajas = 0, cabezas = 0, muertes = 0, incursiones = 0, extracciones = 0, botin = 0, puntos = 0, ultimas = '[]', estado = 'DISPONIBLE', incursion = null, vence = null, jugo_at = null, "
            "bolsillo = bolsillo0 where not exists (select 1 from public.profiles) and (incursiones > 0 or estado <> 'DISPONIBLE') returning id"))
    elif a[0] == "estado":
        for t, q in [("cuentas", "select count(*) total, count(*) filter (where not is_anonymous) con_correo from auth.users"),
                ("catálogo", "select tipo, count(*) n from public.catalogo where activo group by 1 order by 2 desc"),
                ("incursiones", "select coalesce(res, 'abierta') res, count(*) n, round(avg(bajas), 1) bajas, round(avg(valor)) valor from public.incursiones group by 1"),
                ("rivales", "select estado, count(*) n, count(*) filter (where incursiones > 0) en_ranking, max(puntos) mejor from public.npc group by 1"),
                ("rechazos (7 días)", "select por, count(*) n, count(distinct user_id) cuentas from public.rechazos where at > now() - interval '7 days' group by 1 order by 2 desc"),
                ("regalos sin cobrar", "select count(*) n from public.regalos where cobrado is null")]:
            print("==", t)
            for f in correr(q, True):
                print("  ", "  ".join("%s=%s" % x for x in f.items()))
    else:
        sys.exit(__doc__)


if __name__ == "__main__":
    main()
