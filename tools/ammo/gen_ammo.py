#!/usr/bin/env python3
"""Munición por calibre y por tipo (estándar, trazante, punta hueca, perforante, incendiaria, punta de flor). Escribe data/ammo.json (dimensiones reales
del cartucho, multiplicadores por tipo, precio por caja) y actualiza los objetos de botín `ammo_<calibre>_<tipo>` en
data/items.json (qué sale en cada mueble: data/loot_tables.json y systems/torre/botin.gd). Los modelos 3D se hacen con Blender: tools/ammo/make_cartridges.py.
Uso: python3 tools/ammo/gen_ammo.py   (después de tools/weapons/gen_roster.py)

El precio sube con lo que hace: ver la columna «precio ×»."""
import json, os
R = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))

# calibre (clave de gen_roster) → nombre, energía J, largo vaina, diámetro base, diámetro cuello, largo total, diámetro bala (mm), forma, rimmed, cartuchos por caja
CAL = {
 "380":    (".380 ACP",     300, 17.3, 9.5, 9.3, 24.4, 9.0, "straight", False, 24),
 "9x19":   ("9×19 mm",      500, 19.2, 9.9, 9.7, 29.7, 9.0, "straight", False, 30),
 "40sw":   (".40 S&W",      650, 21.6, 10.8, 10.6, 28.8, 10.2, "straight", False, 24),
 "45acp":  (".45 ACP",      520, 22.8, 12.1, 11.9, 32.4, 11.5, "straight", False, 24),
 "38sp":   (".38 Special",  350, 29.3, 9.6, 9.6, 38.9, 9.0, "straight", True, 12),
 "357":    (".357 Magnum",  800, 33.0, 9.6, 9.6, 40.6, 9.1, "straight", True, 12),
 "44mag":  (".44 Magnum",  1600, 32.6, 11.7, 11.7, 41.0, 10.9, "straight", True, 12),
 "454":    (".454 Casull", 2600, 35.6, 12.0, 12.0, 43.2, 11.5, "straight", True, 10),
 "50ae":   (".50 AE",      1900, 32.6, 14.0, 13.5, 40.6, 12.7, "straight", False, 10),
 "46x30":  ("4,6×30 mm",    450, 30.0, 7.9, 6.2, 38.0, 4.65, "bottle", False, 40),
 "57x28":  ("5,7×28 mm",    500, 28.9, 7.9, 6.4, 40.5, 5.7, "bottle", False, 50),
 "556":    ("5,56×45 mm",  1700, 44.5, 9.6, 6.4, 57.4, 5.7, "bottle", False, 30),
 "762x39": ("7,62×39 mm",  2000, 38.7, 11.3, 8.6, 56.0, 7.9, "bottle", False, 30),
 "762x51": ("7,62×51 mm",  3400, 51.2, 11.9, 8.6, 69.9, 7.8, "bottle", False, 20),
 "308":    (".308 Win",    3400, 51.2, 11.9, 8.6, 69.9, 7.8, "bottle", False, 20),
 "300wm":  (".300 Win Mag", 4000, 66.8, 13.0, 8.9, 84.8, 7.8, "bottle", False, 10),
 "338":    (".338 Lapua",  6000, 69.2, 14.9, 9.4, 93.5, 8.6, "bottle", False, 10),
 "50bmg":  (".50 BMG",    17000, 99.1, 20.4, 14.2, 138.8, 12.95, "bottle", False, 5),
 "12ga":   ("12 ga",       2000, 70.0, 21.3, 21.3, 76.0, 18.5, "shell", False, 10),
}
# tipo → nombre, daño, penetración, rebote, velocidad, dispersión, ruido (+m), precio ×, descripción, hueso, herida, sangre, órganos, estalla, {lo que hace de más}
#   hueso = fuerza con que rompe huesos · herida = tamaño del orificio · sangre = cuánta sangre sale · órganos = radio del daño interno
#   de más: muro = atraviesa paredes y muebles según el material y el grosor (c90_shots.gd) · quema [s, vida por s] = prende la ropa ·
#           sólo escopetas: postas = cuántas salen (× las del arma; 0 = una sola) · alcance ×, culata × (retroceso) · fuerza [de cerca, lo que pierde por m] contra
#           la protección (proteccion.gd) · explota [radio m, daño en el centro]
# El texto lo lee el jugador: tiene que ser VERDAD (tests/municion.gd prueba cada promesa).
TYPES = {
 "std": ("Estándar (FMJ)",   1.00, 1.00, 1.00, 1.00, 1.00, 0, 1.0, "Camisa completa: equilibrada y barata.", 1.0, 1.0, 1.0, 1.0, False, {}),
 "tr":  ("Trazante",         1.00, 1.00, 1.20, 1.00, 0.95, 2, 1.6, "Deja un trazo rojo que se ve hasta el blanco: sabés adónde van tus tiros. Agrupa un poco mejor.", 1.0, 1.0, 1.0, 1.0, False, {}),
 "hp":  ("Punta hueca",      1.30, 0.45, 0.50, 0.97, 1.00, 0, 1.3, "Se abre al entrar: más daño y más sangrado. Una placa la frena fácil.", 1.25, 1.5, 1.5, 1.5, False, {}),
 "ap":  ("Perforante",       1.12, 2.60, 0.60, 1.06, 0.90, 2, 4.2, "Núcleo de acero: vence placas y atraviesa puertas, madera, durlock y chapa; con fusil, también paredes finas.", 1.45, 0.8, 0.9, 1.0, False, {"muro": 1}),
 "in":  ("Incendiaria",      1.10, 0.70, 0.40, 0.98, 1.00, 4, 3.0, "Prende la ropa: el herido sigue quemándose 3 segundos. Deja un trazo naranja.", 1.2, 1.5, 1.2, 2.2, True, {"quema": [3.0, 5.0]}),
 "fl":  ("Punta de flor",    1.55, 0.35, 0.20, 0.96, 1.00, 0, 2.0, "Se abre en pétalos: el mayor daño, quiebra huesos y sangra mucho. Contra una placa rinde poco.", 1.9, 2.7, 2.5, 1.8, False, {}),
}
# escopetas: seis cartuchos distintos de verdad (mismas claves que los demás, para no romper lo que cada uno tiene guardado)
SHOTGUN = {
 "std": ("Postas",            1.00, 1.00, 1.00, 1.00, 1.00, 0, 1.0, "Un puñado de bolas de plomo que se abre: demoledora de cerca, poca cosa de lejos o contra una placa.", 1.0, 1.0, 1.0, 1.0, False,
         {"postas": 1.0, "fuerza": [1.20, 0.055]}),
 "hp":  ("Balón",             5.00, 3.00, 0.60, 1.20, 0.25, 0, 1.3, "Un solo plomo de 28 gramos: preciso, el triple de alcance y un golpe que se siente aunque lo frene el chaleco.", 1.5, 1.6, 1.5, 1.2, False,
         {"postas": 0, "alcance": 3.0, "culata": 1.15, "fuerza": [1.75, 0.012]}),
 "tr":  ("Dardos",            0.36, 1.60, 0.70, 1.30, 0.70, 0, 2.2, "Veinte dardos de acero: vuelan más juntos, llegan más lejos y pasan chalecos livianos y cascos. Una placa los frena.", 0.8, 0.6, 0.9, 1.0, False,
         {"postas": 2.5, "alcance": 1.6, "fuerza": [2.15, 0.035]}),
 "in":  ("Aliento de dragón", 0.55, 0.60, 0.40, 0.90, 1.45, 4, 3.0, "Una llamarada de magnesio: pega poco, pero prende la ropa 4 segundos aunque haya chaleco. Sólo de cerca.", 1.0, 1.4, 0.8, 2.2, True,
         {"postas": 1.0, "alcance": 0.7, "culata": 0.85, "fuerza": [0.90, 0.060], "quema": [4.0, 9.0]}),
 "ap":  ("Balón perforante",  3.60, 14.0, 0.50, 1.30, 0.22, 2, 4.2, "Dardo de acero macizo: vence una placa de fusil y atraviesa puertas, muebles, chapa y paredes finas.", 1.4, 0.8, 0.9, 1.0, False,
         {"postas": 0, "alcance": 4.0, "culata": 1.10, "fuerza": [3.60, 0.012], "muro": 1}),
 "fl":  ("Explosiva",         2.60, 1.00, 0.00, 0.95, 0.30, 8, 6.5, "Granada chica que revienta donde pega: alcanza a todo el que esté a menos de 2 metros, vos incluido.", 1.6, 1.8, 1.2, 1.8, False,
         {"postas": 0, "alcance": 3.0, "culata": 1.20, "fuerza": [1.40, 0.010], "explota": [2.2, 62.0]}),
}
def tdict(v):
    return {"name": v[0], "dmg": v[1], "pen": v[2], "ric": v[3], "speed": v[4], "spread": v[5], "noise": v[6], "price": v[7], "text": v[8],
            "bone": v[9], "wound": v[10], "blood": v[11], "organ": v[12], "burst": v[13], **v[14]}

def base_price(energy):
    return max(1.0, energy ** 0.62 / 18.0)

def main():
    ammo = {"_doc": "Municiones. calibres: dimensiones reales en mm; tipos: multiplicadores contra la munición estándar; items: <calibre>_<tipo> con precio por caja. Generado por tools/ammo/gen_ammo.py",
            "types": {k: tdict(v) for k, v in TYPES.items()},
            "shotgun_types": {k: tdict(v) for k, v in SHOTGUN.items()},
            "calibers": {}, "items": {}}
    w = json.load(open(R + "/data/weapons.json"))
    by_name = {}
    for k, v in w.items():
        if not k.startswith("_"):
            by_name.setdefault(v.get("caliber", ""), []).append(k)
    for key, c in CAL.items():
        name, energy, clen, dbase, dneck, oal, dbul, shape, rim, box = c
        wl = by_name.get(name if name != "12 ga" else "12 ga postas", [])
        ammo["calibers"][key] = {"name": name, "energy": energy, "case_len": clen, "d_base": dbase, "d_neck": dneck, "oal": oal, "d_bullet": dbul,
                                 "shape": shape, "rimmed": rim, "box": box, "round_price": round(base_price(energy), 2), "weapons": wl}
        table = SHOTGUN if shape == "shell" else TYPES
        for t, v in table.items():
            ammo["items"]["%s_%s" % (key, t)] = {"caliber": key, "type": t, "name": "%s · %s" % (name, v[0]), "box": box,
                "price": int(round(int(round(base_price(energy) * box / 5.0)) * v[7])) * 5, "weapons": wl}
    json.dump(ammo, open(R + "/data/ammo.json", "w"), indent=1, ensure_ascii=False)
    # --- objetos de botín: una caja por calibre y tipo
    it = json.load(open(R + "/data/items.json"))
    for iid, a in ammo["items"].items():
        c = ammo["calibers"][a["caliber"]]
        it["ammo_" + iid] = {"name": "Munición " + a["name"], "type": "municion", "value": max(3, a["price"] // 4), "amount": a["box"],
                             "ammo_for": a["weapons"], "caliber": a["caliber"], "ammo_type": a["type"], "icon": "ammo/" + iid}
    with open(R + "/data/items.json", "w") as f:            # un objeto por renglón
        f.write("{\n" + ",\n".join(" %s: %s" % (json.dumps(k), json.dumps(v, ensure_ascii=False)) for k, v in it.items()) + "\n}\n")
    print("calibres", len(ammo["calibers"]), "· objetos de munición", len(ammo["items"]))

if __name__ == "__main__":
    main()
