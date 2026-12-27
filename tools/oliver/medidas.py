"""oper.npz para cabezas.py: el cuerpo del juego (assets/equipo/oliver/cuerpo.res exportado con medidas.gd) en las medidas de Nexus.   python3 medidas.py <carpeta con cuerpo.bin>"""
import sys, numpy as np
D = sys.argv[1]; f = open(D + "/cuerpo.bin", "rb"); nv, ni = np.frombuffer(f.read(8), "<i4"); V = np.frombuffer(f.read(nv * 12), "<f4").reshape(-1, 3) / .95245; F = np.frombuffer(f.read(ni * 4), "<i4").reshape(-1, 3)[:, ::-1]
V = np.stack([V[:, 0], -V[:, 2], V[:, 1]], 1); c = (V[:, 2] > 1.545) & (abs(V[:, 0]) < .13); np.savez(D + "/oper.npz", V=V, F=F, W=np.stack([c, 0 * c], 1).astype(float), n=np.array(["Head", "Neck"]))
