"""Comprime un paquete de mapa para la descarga: out/mapa_x.pck → out/mapa_x.pckz. Adentro va en tramos de 16 MB con Zstandard, que el teléfono abre uno por
uno al instalar (systems/core/paquetes.gd): las texturas ETC2 bajan a menos de la mitad y en el teléfono quedan iguales, listas para la placa.
  «EVZ1» · cantidad de tramos (u32) · por tramo: tamaño abierto y tamaño comprimido (u32, u32) · los tramos seguidos
Uso: python3 tools/comprimir_pck.py <archivo.pck> [nivel]      imprime {"size":…, "sha256":…} del .pckz y del .pck abierto, para el manifiesto"""
import hashlib, json, os, struct, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
TRAMO = 16 << 20


def apretar(b, nivel):
    try:
        import zstandard
        return zstandard.ZstdCompressor(level=nivel).compress(b)
    except ImportError:                                        # en GitHub Actions: el programa zstd
        return subprocess.run(["zstd", "-q", "-%d" % nivel, "-c"], input=b, stdout=subprocess.PIPE, check=True).stdout


def huella(f):
    h = hashlib.sha256()
    with open(f, "rb") as a:
        while b := a.read(TRAMO): h.update(b)
    return {"size": os.path.getsize(f), "sha256": h.hexdigest()}


if __name__ == "__main__":
    f = sys.argv[1]; nivel = int(sys.argv[2]) if len(sys.argv) > 2 else 19; d = open(f, "rb").read(); L = [d[i:i + TRAMO] for i in range(0, len(d), TRAMO)]
    with ThreadPoolExecutor(os.cpu_count()) as e: Z = list(e.map(lambda b: apretar(b, nivel), L))
    with open(f + "z", "wb") as o:
        o.write(b"EVZ1" + struct.pack("<I", len(L)) + b"".join(struct.pack("<II", len(a), len(b)) for a, b in zip(L, Z)))
        for b in Z: o.write(b)
    print(json.dumps({"pckz": huella(f + "z"), "pck": huella(f)}))
