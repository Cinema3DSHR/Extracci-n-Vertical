#!/usr/bin/env python3
"""Prepara la plantilla de Android para que el APK se instale desde Android 6 (API 23) y también en teléfonos de 32 bits.
El motor oficial (Godot 4.7.2) pide Android 7: su biblioteca nombra la cámara y cinco funciones que en Android 6 no existen. Acá:
  1. se abre la plantilla (android_source.zip) en android/build, como hace el editor;
  2. se baja el mínimo a 23 (config.gradle y el manifiesto de la biblioteca del motor);
  3. se compila antiguos.c para cada procesador y la biblioteca del motor lo pide en lugar de libcamera2ndk.so (el nombre, dentro del archivo).
Uso: python3 tools/android/preparar.py [plantilla.zip]      (ANDROID_NDK_ROOT o ANDROID_HOME/ndk/*)"""
import glob, os, pathlib, re, shutil, subprocess, sys, zipfile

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
    for aar in d.glob("libs/*/godot-lib.*.aar"):
        t = aar.with_suffix(".tmp")
        with zipfile.ZipFile(aar) as a, zipfile.ZipFile(t, "w", zipfile.ZIP_DEFLATED, compresslevel=1) as o:
            for i in a.infolist():
                b = a.read(i)
                if i.filename == "AndroidManifest.xml":
                    x = b.replace(b'minSdkVersion="24"', b'minSdkVersion="%d"' % MIN)
                    assert x != b, "cambió el manifiesto del motor"
                    b = x
                if i.filename.endswith("/libgodot_android.so"):
                    assert b.count(VIEJO) == 1, "cambió la biblioteca del motor"
                    b = b.replace(VIEJO, NUEVO)
                o.writestr(i.filename, b)
            for abi, cpu in CPU.items():
                so = R / "android" / ("antiguos_%s.so" % abi)
                subprocess.run([str(clang), "--target=%s21" % cpu, "-shared", "-fPIC", "-Os", "-s", "-fvisibility=hidden", "-Wl,-soname,libantiguos.so", "-Wl,-z,max-page-size=16384",
                                "-Wl,--hash-style=both", "-o", str(so), str(R / "tools/android/antiguos.c"), "-ldl"], check=True)
                o.write(so, "jni/%s/libantiguos.so" % abi)
        t.replace(aar)
        print(aar.name, "listo: Android %d+, %s" % (MIN, ", ".join(CPU)))


main()
