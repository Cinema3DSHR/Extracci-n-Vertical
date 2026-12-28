#!/usr/bin/env python3
"""Prepara la plantilla de Android para que el APK se instale desde Android 6 (API 23) y también en teléfonos de 32 bits.
El motor oficial (Godot 4.7.2) pide Android 7: su biblioteca nombra la cámara y cinco funciones que en Android 6 no existen. Acá:
  1. se abre la plantilla (android_source.zip) en android/build, como hace el editor;
  2. se baja el mínimo a 23 (config.gradle y el manifiesto de la biblioteca del motor);
  3. se sacan de sus clases las cuatro llamadas a funciones que Android 6 no tiene (el juego no las usa: Vulkan, el dibujo del cursor del ratón y la lista de discos);
  4. se compila antiguos.c para cada procesador y la biblioteca del motor lo pide en lugar de libcamera2ndk.so (el nombre, dentro del archivo).
Uso: python3 tools/android/preparar.py [plantilla.zip]      (ANDROID_NDK_ROOT o ANDROID_HOME/ndk/*)"""
import glob, io, os, pathlib, re, shutil, struct, subprocess, sys, zipfile

R = pathlib.Path(__file__).resolve().parents[2]
MIN = 23
VIEJO, NUEVO = b"libcamera2ndk.so\0", b"libantiguos.so\0\0\0"
CPU = {"armeabi-v7a": "armv7a-linux-androideabi", "arm64-v8a": "aarch64-linux-android", "x86": "i686-linux-android", "x86_64": "x86_64-linux-android"}


def ndk():
    l = [os.environ.get(k, "") for k in ("ANDROID_NDK_ROOT", "ANDROID_NDK_LATEST_HOME", "ANDROID_NDK_HOME")] + sorted(glob.glob(os.environ.get("ANDROID_HOME", "/usr/local/lib/android/sdk") + "/ndk/*"), reverse=True)
    for d in l:
        b = pathlib.Path(d) / "toolchains/llvm/prebuilt/linux-x86_64/bin"
        if d and (b / "clang").exists():
            return b
    sys.exit("No hay NDK de Android en esta máquina")


# clase → {método y firma: qué queda}. bytes = el cuerpo nuevo entero; (desde, hasta, primer byte) = ese tramo queda en nada
P = "org/godotengine/godot/"
NADA, CERO = b"\xb1", b"\x03\xac"                                                 # return · return 0 (o falso)
CLASES = {P + "Godot.class": {"meetsVulkanRequirements(Landroid/content/pm/PackageManager;)Z": CERO},
          P + "io/directory/FilesystemDirectoryAccess.class": {"getDriveCount()I": CERO}}
for q in ("GL", "Vulkan"):
    CLASES[P + "Godot%sRenderView.class" % q] = {"<init>": (40, 54, 0x2a), "configurePointerIcon(ILjava/lang/String;FF)V": NADA, "setPointerIcon(I)V": NADA}


def clase(b, cambios):
    """Cambia el cuerpo de unos métodos de un .class (formato de la JVM, capítulo 4)."""
    u2 = lambda i: struct.unpack_from(">H", b, i)[0]
    u4 = lambda i: struct.unpack_from(">I", b, i)[0]
    txt, i, k = {}, 10, 1
    while k < u2(8):                                                              # constantes: sólo interesan los textos
        c = b[i]
        if c == 1:
            txt[k] = b[i + 3:i + 3 + u2(i + 1)].decode("utf-8", "replace")
            i += 3 + u2(i + 1)
        else:
            i += {3: 5, 4: 5, 5: 9, 6: 9, 7: 3, 8: 3, 9: 5, 10: 5, 11: 5, 12: 5, 15: 4, 16: 3, 17: 5, 18: 5, 19: 3, 20: 3}[c]
            k += c in (5, 6)
        k += 1
    i += 6
    i += 2 + 2 * u2(i)
    sal, ult, hechos = [], 0, set()
    for tabla in ("campos", "metodos"):
        n = u2(i)
        i += 2
        for _ in range(n):
            nom, fir = txt[u2(i + 2)], txt[u2(i + 4)]
            na = u2(i + 6)
            i += 8
            for _ in range(na):
                lar = u4(i + 2)
                q = next((q for q in cambios if q in (nom, nom + fir)), None) if tabla == "metodos" and txt[u2(i)] == "Code" else None
                if q:
                    hechos.add(q)
                    if isinstance(cambios[q], tuple):
                        a, z, uno = cambios[q]
                        assert b[i + 14 + a] == uno and u4(i + 10) > z, "cambió " + q
                        sal += [b[ult:i + 14 + a], bytes(z - a)]
                        ult = i + 14 + z
                    else:
                        cod = cambios[q]
                        sal += [b[ult:i + 2], struct.pack(">IHHI", 12 + len(cod), 1, u2(i + 8), len(cod)), cod, bytes(4)]
                        ult = i + 6 + lar
                i += 6 + lar
    assert hechos == set(cambios), "cambiaron las clases del motor: falta %s" % (set(cambios) - hechos)
    return b"".join(sal) + b[ult:]


def clases(jar):
    o = io.BytesIO()
    with zipfile.ZipFile(io.BytesIO(jar)) as a, zipfile.ZipFile(o, "w", zipfile.ZIP_DEFLATED) as n:
        assert set(CLASES) <= set(a.namelist()), "cambiaron las clases del motor"
        for i in a.infolist():
            n.writestr(i.filename, clase(a.read(i), CLASES[i.filename]) if i.filename in CLASES else a.read(i))
    return o.getvalue()


def falta(so, propias, cpu):
    """Lo que la biblioteca del motor le pide al sistema y no está ni en Android MIN ni en libantiguos.so. Vale para el procesador de los teléfonos de verdad, que en la nube no se puede prender."""
    nm = str(ndk() / "llvm-nm"); tri = cpu.replace("armv7a", "arm")
    sim = lambda *a: {l.split()[-1].split("@")[0] for l in subprocess.run([nm, "-D", *a], check=True, capture_output=True, text=True).stdout.splitlines() if l.strip() and " w " not in l and " v " not in l}
    hay = set()
    for l in propias + [l for l in (ndk().parent / "sysroot/usr/lib" / tri / str(MIN)).glob("*.so") if l.read_bytes()[:4] == b"\x7fELF"]:      # (libc++.so del kit es un texto para el enlazador)
        hay |= sim("--defined-only", str(l))
    return sorted(sim("--undefined-only", str(so)) - hay)


def main():
    z = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else os.path.expanduser("~/godot/templates/android_source.zip"))
    d = R / "android" / "build"
    shutil.rmtree(R / "android", ignore_errors=True)
    d.mkdir(parents=True)
    zipfile.ZipFile(z).extractall(d)
    ver = os.environ.get("GODOT_VERSION", "4.7.2") + ".stable"
    (R / "android" / ".build_version").write_text(ver)
    (d / ".gdignore").write_text("")
    os.chmod(d / "gradlew", 0o755)
    for s in ("instrumented", "androidTestInstrumented"):                       # las pruebas del propio motor
        shutil.rmtree(d / "src" / s, ignore_errors=True)
    c = (d / "config.gradle").read_text()
    c, n = re.subn(r"minSdk(\s*): 24,", r"minSdk\1: %d," % MIN, c)
    c, m = re.subn(r"ext\.getExportMinSdkVersion = \{ ->.*?\n\}", "ext.getExportMinSdkVersion = { -> return versions.minSdk }", c, flags=re.S)
    assert n == 1 and m == 1, "cambió config.gradle"
    (d / "config.gradle").write_text(c)
    clang = ndk() / "clang"
    mal = 0
    for aar in d.glob("libs/*/godot-lib.*.aar"):
        t = aar.with_suffix(".tmp")
        with zipfile.ZipFile(aar) as a, zipfile.ZipFile(t, "w", zipfile.ZIP_DEFLATED, compresslevel=1) as o:
            for i in a.infolist():
                b = a.read(i)
                if i.filename == "AndroidManifest.xml":
                    x = b.replace(b'minSdkVersion="24"', b'minSdkVersion="%d"' % MIN)
                    assert x != b, "cambió el manifiesto del motor"
                    b = x
                if i.filename == "classes.jar":
                    b = clases(b)
                if i.filename.endswith("/libgodot_android.so"):
                    assert b.count(VIEJO) == 1, "cambió la biblioteca del motor"
                    b = b.replace(VIEJO, NUEVO)
                o.writestr(i.filename, b)
            for abi, cpu in CPU.items():
                so = R / "android" / ("antiguos_%s.so" % abi)
                subprocess.run([str(clang), "--target=%s21" % cpu, "-shared", "-fPIC", "-Os", "-s", "-fvisibility=hidden", "-Wl,-soname,libantiguos.so", "-Wl,-z,max-page-size=16384",
                                "-Wl,--hash-style=both", "-o", str(so), str(R / "tools/android/antiguos.c"), "-ldl", "-llog"], check=True)
                o.write(so, "jni/%s/libantiguos.so" % abi)
                v = R / "android" / "control"
                shutil.rmtree(v, ignore_errors=True)
                v.mkdir()
                for i in a.namelist():
                    if i.startswith("jni/%s/" % abi) and i.endswith(".so"):
                        (v / i.split("/")[-1]).write_bytes(a.read(i))
                for l in sorted(v.glob("*.so")):
                    f = falta(l, [so] + list(v.glob("*.so")), cpu)
                    print(abi, l.name, "pide", len(f), "cosas que Android %d no tiene" % MIN, ", ".join(f)[:900])
                    mal += len(f)
                shutil.rmtree(v)
        t.replace(aar)
        print(aar.name, "listo: Android %d+, %s" % (MIN, ", ".join(CPU)))
    assert mal == 0, "al motor le faltan %d funciones en Android %d: van en tools/android/antiguos.c" % (mal, MIN)


if __name__ == "__main__":
    main()
