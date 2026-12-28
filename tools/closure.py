#!/usr/bin/env python3
"""Cierre de dependencias de los autoloads (+ boot): scripts que el motor carga ANTES de montar paquetes de código,
por lo tanto no se pueden actualizar por paquete (si cambian hace falta APK nueva). Uso: tools/closure.py [--list|--sig|--check]"""
import re, sys, pathlib, hashlib
ROOT = pathlib.Path(__file__).resolve().parents[1]
cls = {}   # class_name -> path
for p in ROOT.rglob("*.gd"):
    rel = p.relative_to(ROOT).as_posix()
    if rel.startswith(("tools/", "tests/", ".godot/", "android/")): continue
    m = re.search(r"^class_name\s+(\w+)", p.read_text(errors="ignore"), re.M)
    if m: cls[m.group(1)] = rel
auto = re.findall(r'="\*?res://([^"]+\.gd)"', (ROOT / "project.godot").read_text().split("[autoload]")[1].split("[")[0])
seen = set(); stack = list(auto) + [str(p.relative_to(ROOT)) for p in (ROOT / "boot").glob("*.gd")]
while stack:
    f = stack.pop()
    if f in seen or not (ROOT / f).exists(): continue
    seen.add(f)
    src = (ROOT / f).read_text(errors="ignore")
    src = re.sub(r"#.*", "", src)
    for m in re.finditer(r"res://([\w/\.\-]+\.(?:gd|tscn))", src): 
        if m.group(1).endswith(".gd"): stack.append(m.group(1))
    for name in set(re.findall(r"\b([A-Z]\w+)\b", src)):
        if name in cls: stack.append(cls[name])
if "--list" in sys.argv:
    print("\n".join(sorted(seen)))
elif "--check" in sys.argv:                    # assets/ no va en el APK: un preload de ahí en un script congelado lo rompe en una instalación nueva (los paquetes todavía no bajaron)
    mal = [(f, a) for f in sorted(seen) for a in re.findall(r'preload\("res://(assets/[^"]+)"', re.sub(r"#.*", "", (ROOT / f).read_text(errors="ignore")))]
    for f, a in mal: print("FALLA %s pide %s al arrancar y no está en el APK: usar load()" % (f, a))
    print("scripts del APK: %d, %d fallas" % (len(seen), len(mal))); sys.exit(bool(mal))
elif "--sig" in sys.argv:
    h = hashlib.sha256()
    extra = {"project.godot"} | {q.relative_to(ROOT).as_posix() for q in (ROOT / "boot").iterdir() if q.is_file() and q.name != "local_version.json"}
    for f in sorted(seen | extra): h.update(f.encode()); h.update((ROOT / f).read_bytes())
    # un class_name nuevo (o movido) no existe en el índice de clases de la APK vieja: exige APK nueva
    for k in sorted(cls): h.update(("%s=%s;" % (k, cls[k])).encode())
    print(h.hexdigest()[:16])
else:
    print(len(seen), "scripts congelados en la APK de", len(cls), "con class_name")
