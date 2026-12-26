"""Pasa las manos de los operadores (exportar_manos.gd) al formato de tools/brazos_1p/resolver_agarre.py, para resolver el agarre con el mismo programa de 1.ª persona.
  python3 preparar_manos.py <carpeta de exportar_manos> <carpeta de crear_brazos>
Salen <cuerpo>_R y <cuerpo>_L con esqueleto.npz y uv_guante.npz. La izquierda va ESPEJADA (x → −x): queda como una mano derecha.
Los huesos se re-ejan como los del guante (Y a lo largo del dedo, X = bisagra) y el descanso se dobla hasta el del guante, así valen los mismos límites y giros.
«MV» = descanso en que viene la piel; «C» = del hueso re-ejado al hueso de verdad."""
import sys, json, os
import numpy as np
OP, GU = sys.argv[1:3]
E = np.load(GU + "/esqueleto.npz"); NOM = [str(x) for x in E["nombres"]]; I = {n: i for i, n in enumerate(NOM)}; MG = E["M"]; PAD = E["padre"]
n_ = lambda a: np.asarray(a, float) / np.linalg.norm(a)
def ejes(O, D, k2, k3, k5):
    F = n_(k3 - O); D = n_(D - F * (D @ F)); L = np.cross(-D, F); L = L if L @ (k2 - k5) > 0 else -L
    return np.stack([F, -D, L], 1)                                 # columnas: dedos, palma, hacia el índice
kg = E["nudillos"]; AG = ejes(MG[I["Mano"]][:3, 3], MG[I["Mano"]][:3, 2], kg[0], kg[1], kg[3]); GR = {n: AG.T @ MG[I[n]][:3, :3] for n in NOM[3:]}      # cada hueso del guante, en los ejes de su mano
HQ = np.array([0.0702, 0.0130, 0.0486]) / np.linalg.norm(kg[1] - MG[I["Mano"]][:3, 3])      # la horqueta del guante, en largos de mano
DE = {"Pulgar": "Thumb", "Indice": "Index", "Mayor": "Middle", "Anular": "Ring", "Menique": "Pinky"}
def giro(a, b):
    v = np.cross(a, b); c = a @ b; K = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]]); return np.eye(3) + K + K @ K / (1 + c)
for f in sorted(os.listdir(OP)):
    if not f.endswith(".json"): continue
    d = json.load(open(OP + "/" + f)); H = {}; nb = []
    for n, p, m in d["huesos"]:
        M = np.eye(4); M[:3, :3] = np.array(m[:9]).reshape(3, 3); M[:3, 3] = m[9:]; H[n] = M; nb.append(n)
    for lado in ("Right", "Left"):                                  # cuerpo sin hueso en la punta del dedo (Oliver): la punta sale de la piel
        for b in DE.values():
            q = "mixamorig_%sHand%s" % (lado, b)
            if q + "4" in H: continue
            u = n_(H[q + "3"][:3, 3] - H[q + "2"][:3, 3]); k3 = str(nb.index(q + "3")); X = np.array([p for p, w in zip(d[lado]["P"], d[lado]["W"]) if w.get(k3, 0) > 0.5])
            H[q + "4"] = H[q + "3"].copy(); H[q + "4"][:3, 3] = H[q + "3"][:3, 3] + u * ((X - H[q + "3"][:3, 3]) @ u).max()
    for lado, L in (("Right", "R"), ("Left", "L")):
        ES = np.diag([1.0 if L == "R" else -1.0, 1, 1, 1]); hb = lambda n: ES @ H["mixamorig_" + n] @ ES
        V = np.array(d[lado]["P"]) @ ES[:3, :3]; F = np.array(d[lado]["F"]); F = F if L == "R" else F[:, [0, 2, 1]]
        real = {"Mano": hb(lado + "Hand"), "Brazo": hb(lado + "Arm"), "Antebrazo1": hb(lado + "ForeArm"), "Antebrazo2": hb(lado + "ForeArm")}
        for a, b in DE.items():
            for k in "1234": real[a + k] = hb("%sHand%s%s" % (lado, b, k))
        O = real["Mano"][:3, 3]; k2, k3, k4, k5 = [real[q + "1"][:3, 3] for q in ("Indice", "Mayor", "Anular", "Menique")]
        # el dorso: perpendicular a los nudillos, del lado contrario al que se doblan los dedos (la piel de la palma tiene al pulgar)
        t = n_(k3 - O); lat = k2 - k5; dor = n_(np.cross(t, lat)); pul = real["Pulgar3"][:3, 3] - O; dor = -dor if dor @ pul > 0 else dor
        A = ejes(O, dor, k2, k3, k5); MV = np.zeros((len(NOM), 4, 4)); MV[:, 3, 3] = 1; M = MV.copy(); C = MV.copy()
        for n in ("Brazo", "Antebrazo1", "Antebrazo2"): MV[I[n]] = real[n]; M[I[n]] = real[n]
        MV[I["Mano"], :3, :3] = A @ GR["Mano"]; MV[I["Mano"], :3, 3] = O; M[I["Mano"]] = MV[I["Mano"]]
        for i in range(I["Mano"] + 1, len(NOM)):
            n = NOM[i]; g = A @ GR[n]; y = n_(real[n[:-1] + str(int(n[-1]) + 1)][:3, 3] - real[n][:3, 3])
            MV[i, :3, :3] = giro(g[:, 1], y) @ g; MV[i, :3, 3] = real[n][:3, 3]
            M[i, :3, :3] = g; M[i, :3, 3] = (M[PAD[i]] @ np.linalg.inv(MV[PAD[i]]) @ MV[i])[:3, 3]
        for i, n in enumerate(NOM): C[i] = np.linalg.inv(MV[i]) @ real[n]
        ix = {"mixamorig_" + lado + "Hand": "Mano", "mixamorig_" + lado + "ForeArm": "Antebrazo2", "mixamorig_" + lado + "Arm": "Brazo"}
        for a, b in DE.items():
            for k in "1234": ix["mixamorig_%sHand%s%s" % (lado, b, k)] = a + str(min(int(k), 3))
        W = np.zeros((len(V), len(NOM)))
        for r, w in zip(W, d[lado]["W"]):
            for b, v in w.items(): r[I[ix.get(nb[int(b)], "Antebrazo2")]] += v
        W /= W.sum(1, keepdims=True); dom = W.argmax(1)
        # normales (con los vértices repetidos por las costuras juntos)
        _, u = np.unique(np.round(V, 5), axis=0, return_inverse=True); u = u.ravel(); fn = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]); N = np.zeros((u.max() + 1, 3))
        for k in range(3): np.add.at(N, u[F[:, k]], fn)
        N = N[u]; N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-12)
        if (N * (V - V.mean(0))).sum() < 0: N = -N; F = F[:, [0, 2, 1]]
        pal = np.stack([MV[i][:3, 2] if i > I["Mano"] else A[:, 1] for i in range(len(NOM))]); DV = -(N * pal[dom]).sum(1); X = (V - O) @ A[:, 0] / np.linalg.norm(k3 - O)
        q = O + A @ (HQ * np.linalg.norm(k3 - O)); hv = V[np.argsort(np.linalg.norm(V - q, axis=1))[:6]].mean(0)
        o = "%s/%s_%s" % (OP, f[:-5], L); os.makedirs(o, exist_ok=True)
        np.savez_compressed(o + "/esqueleto.npz", nombres=np.array(NOM), padre=PAD, M=M, MV=MV, C=C, P=W, nudillos=np.array([k2, k3, k4, k5]), horq=hv)
        np.savez_compressed(o + "/uv_guante.npz", V=V, F=F, N=N, DV=DV, X=X)
        print("%-11s largo de mano %.1f cm  dedo mayor %.1f cm  horqueta a %.1f mm de la piel  palma %d puntos" % (os.path.basename(o), 100 * np.linalg.norm(k3 - O),
            100 * sum(np.linalg.norm(real["Mayor%d" % (k + 1)][:3, 3] - real["Mayor%d" % k][:3, 3]) for k in (1, 2, 3)), 1000 * np.linalg.norm(hv - q), ((dom == 3) & (DV < -0.35) & (X > 0.12) & (X < 1.02)).sum()))
