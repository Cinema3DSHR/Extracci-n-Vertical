extends RefCounted
## PASOS de los mapas cenitales (LAB-02): el operador y los NPC suenan según el piso que pisan.
## Sonidos (dueño 25/12/2026: «los pasos se escuchan horribles»): assets/sonidos/paso_<piso>_<camina|corre>_0..7 y paso_duro_sigilo, cortados de grabaciones largas
## (tools/sfx/pasos.py): cada piso tiene su bota, con el talón, la punta y la cola del paso. Sin el paquete de sonidos suenan los de antes (assets/sounds/step_*).
## El piso sale de la descripción del mapa (lista «pisos» con su material «m»); el más alto que está debajo del pie gana.
## Sin class_name: viaja en el paquete de código.

static var pisos: Array = []
static var rampas: Array = []       ## [x0, z0, x1, z1, a_coord, a_y, b_coord, b_y, corre_en_x]
static var multinivel := false
static var superficie_base := "concrete"     ## lo que suena si el material no dice nada
static var torre = null                      ## edificio por módulos (systems/torre/torre_map.gd): responde él por cada piso

## Lo llama el juego al armar el mapa.
static func set_mapa(spec: Dictionary) -> void:
	pisos = []
	rampas = []
	torre = null
	multinivel = spec.has("niveles")
	for r in spec.get("rampas", []):
		var q: Array = r.rect
		rampas.append([float(q[0]), float(q[1]), float(q[2]), float(q[3]), float(r.desde[0]), float(r.desde[1]), float(r.hasta[0]), float(r.hasta[1]), str(r.get("eje", "z")) == "x"])
	for f in spec.get("pisos", []):
		if str(f.get("nivel", "")) == "exterior" and spec.has("niveles"):
			continue
		pisos.append([float(f.x), float(f.z), float(f.x) + float(f.w), float(f.z) + float(f.d), float(f.get("y", 0.0)), superficie_de(str(f.get("m", "")))])

## Material del mapa → juego de sonidos.
static func superficie_de(m: String) -> String:
	if m.begins_with("chapa") or m.begins_with("acero") or m == "metal" or m == "piso_tecnico" or m.begins_with("cubierta") or m.begins_with("rejilla") or m.begins_with("cont_") or m.begins_with("peldano"):
		return "metal"
	if m.begins_with("vinil") or m.begins_with("terrazo") or m.begins_with("ceramica") or m.begins_with("baldosa") or m.begins_with("marmol") or m == "piso_marmol" or m.begins_with("piso_epoxi"):
		return "tile"
	if m.begins_with("madera") or m == "parquet" or m == "laminado" or m == "deck" or m == "tablon":
		return "wood"
	if m.begins_with("tierra") or m == "nieve" or m == "grava" or m == "dirt":
		return "dirt"
	if m.begins_with("pasto") or m == "follaje" or m.begins_with("alfombra"):
		return "grass"                   # alfombra: pisada sorda
	if m == "asfalto" or m == "membrana" or m == "adoquin" or m == "vereda":
		return "asphalt"
	return "concrete"

static func superficie(pos: Vector3) -> String:
	if torre != null:
		return torre.superficie(pos)
	var best := "concrete"
	var by := -1e9
	for f in pisos:
		if pos.x >= f[0] and pos.x <= f[2] and pos.z >= f[1] and pos.z <= f[3] and f[4] <= pos.y + 0.4 and f[4] > by:
			by = f[4]
			best = f[5]
	return best

const PISO := {"concrete": "concreto", "tile": "ceramica", "wood": "madera", "metal": "metal", "dirt": "tierra", "grass": "alfombra", "asphalt": "asfalto"}
static var _ult := {}                        ## quién → su última pisada (no se repite la misma dos veces seguidas)
## Una pisada: [sonido, dB]. ritmo = «camina», «corre» o «sigilo».
static func pisada(pos: Vector3, ritmo: String, quien := 0) -> Array:
	var s := superficie(pos)
	var p: String = PISO.get(s, "concreto")
	var db := 0.0
	var n := "paso_%s_%s" % [p, ritmo]
	if ritmo == "sigilo":
		if p in ["concreto", "ceramica", "asfalto"]:
			n = "paso_duro_sigilo"
		else:                                       # chapa, madera, tierra, alfombra: la pisada de caminar, apoyada con cuidado
			n = "paso_%s_camina" % p
			db = -7.0
	if not Sfx._streams.has(n + "_0"):              # sin el paquete de sonidos
		return ["fs_sneak" if ritmo == "sigilo" else ("fs_metal" if s == "metal" else "step_" + s), -3.0]
	var i := randi() % 8
	if i == int(_ult.get(quien, -1)):
		i = (i + 1 + randi() % 7) % 8
	_ult[quien] = i
	return ["%s_%d" % [n, i], db]

## Altura del piso bajo (x, z) para quien está a la altura y_ref: la rampa (escalera) si pisa una, si no el piso más alto que no queda
## más de 0,6 m por encima. Sin mapa multinivel, siempre 0.
static func altura(x: float, z: float, y_ref: float) -> float:
	if not multinivel:
		return 0.0
	if torre != null:
		return torre.altura(x, z, y_ref)
	var best := -1e9
	for r in rampas:
		if x >= r[0] and x <= r[2] and z >= r[1] and z <= r[3] and r[4] != r[6]:
			var t := clampf(((x if r[8] else z) - r[4]) / (r[6] - r[4]), 0.0, 1.0)
			var y: float = lerpf(r[5], r[7], t)
			if absf(y - y_ref) < 0.9 and absf(y - y_ref) < absf(best - y_ref):
				best = y
	if best > -1e8:
		return best
	for f in pisos:
		if x >= f[0] and x <= f[2] and z >= f[1] and z <= f[3] and f[4] <= y_ref + 0.6 and f[4] > best:
			best = f[4]
	return best if best > -1e8 else y_ref

## +1 = subiendo una escalera, −1 = bajándola, 0 = no está en una (según la rampa que pisa y hacia dónde va).
static func escalera(x: float, z: float, y_ref: float, vz: float, vx := 0.0) -> int:
	if not multinivel:
		return 0
	if torre != null:
		return torre.escalera(x, z, y_ref, vz, vx)
	for r in rampas:
		if x >= r[0] and x <= r[2] and z >= r[1] and z <= r[3] and r[6] != r[4]:
			var t := clampf(((x if r[8] else z) - r[4]) / (r[6] - r[4]), 0.0, 1.0)
			if absf(lerpf(r[5], r[7], t) - y_ref) < 0.5:
				var dy: float = (r[7] - r[5]) / (r[6] - r[4]) * (vx if r[8] else vz)
				return 1 if dy > 0.1 else (-1 if dy < -0.1 else 0)
	return 0
