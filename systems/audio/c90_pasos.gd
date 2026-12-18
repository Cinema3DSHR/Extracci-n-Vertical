extends RefCounted
## PASOS de los mapas cenitales (C90, Hacienda, LAB-02): el operador y los NPC suenan según el piso que pisan.
## Sonidos: los de Black Veil (que vienen de Extraction Tactical): assets/sounds/step_<superficie>_0..3.wav; el metal usa fs_metal.
## El piso sale de la descripción del mapa (lista «pisos» con su material «m»); el más alto que está debajo del pie gana.
## Sin class_name: viaja en el paquete de código.

static var pisos: Array = []

## Lo llama el juego al armar el mapa.
static func set_mapa(spec: Dictionary) -> void:
	pisos = []
	for f in spec.get("pisos", []):
		if str(f.get("nivel", "")) == "exterior" and spec.has("niveles"):
			continue
		pisos.append([float(f.x), float(f.z), float(f.x) + float(f.w), float(f.z) + float(f.d), float(f.get("y", 0.0)), superficie_de(str(f.get("m", "")))])

## Material del mapa → juego de sonidos.
static func superficie_de(m: String) -> String:
	if m.begins_with("chapa") or m.begins_with("acero") or m == "metal" or m == "piso_tecnico":
		return "metal"
	if m.begins_with("vinil") or m.begins_with("terrazo") or m.begins_with("ceramica") or m.begins_with("baldosa") or m.begins_with("marmol") or m == "terrazo":
		return "tile"
	if m.begins_with("madera") or m == "parquet" or m == "deck" or m == "tablon":
		return "wood"
	if m.begins_with("tierra") or m == "grava" or m == "dirt":
		return "dirt"
	if m.begins_with("pasto") or m == "follaje" or m.begins_with("alfombra"):
		return "grass"                   # alfombra: pisada sorda
	if m == "asfalto" or m == "adoquin" or m == "vereda":
		return "asphalt"
	return "concrete"

static func superficie(pos: Vector3) -> String:
	var best := "concrete"
	var by := -1e9
	for f in pisos:
		if pos.x >= f[0] and pos.x <= f[2] and pos.z >= f[1] and pos.z <= f[3] and f[4] <= pos.y + 0.4 and f[4] > by:
			by = f[4]
			best = f[5]
	return best

static func sonido(pos: Vector3, agachado: bool) -> String:
	if agachado:
		return "fs_sneak"
	var s := superficie(pos)
	return "fs_metal" if s == "metal" else "step_" + s
