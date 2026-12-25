extends Node
## SONIDOS DE LA PARTIDA (dueño 24/12/2026: «no queremos más sonidos genéricos, usá ElevenLabs», «hago unos disparos y se corta»).
##  * Los archivos nuevos (assets/sonidos, paquete «sonidos») reemplazan a los viejos del mismo nombre adentro de Sfx (que viaja en la APK y no se puede tocar).
##  * DISPAROS: cada arma tiene su voz propia, que nadie le puede robar. Antes todo (tiros, impactos, vainas, pisadas de todos) salía de la misma rueda de 28
##    reproductores: en un tiroteo la rueda daba la vuelta en menos de un segundo y cortaba los disparos por la mitad.
##  * RECARGA por partes (sacar el cargador, clavarlo, cerrojo), en el momento en que lo hace la mano.
## Sin class_name (paquete de código). Procedencia y método: docs/RECURSOS.md, tools/sfx/tomas_eleven.py y procesar_tomas.py; disparos, impactos y balas que pasan: tiros.py.

const ESPACIO := preload("res://systems/audio/espacio.gd")
const DIR := "res://assets/sonidos/"
const ALIAS := {"dry_fire": ["bv_dry_fire"], "bolt": ["bv_bolt_cycle"], "tiro_lejos": ["shot_distant"], "imp_hormigon": ["impact_concrete"], "imp_madera": ["impact_wood"], "imp_chapa": ["impact_metal"],
	"imp_tierra": ["impact_dirt"], "imp_cuerpo": ["impact_flesh"], "pasa_super": ["bullet_whoosh"]}
const LEJOS_M := 32.0                         ## más lejos que esto se oye el eco, no el chasquido
const PROPIO_DB := -3.0

static var yo = null                          ## el de la partida en curso
static var _lista := {}                       ## nombre → [AudioStream]
var _voz := {}                                ## «id del tirador:sonido» → reproductor

## Hay paquete de sonidos (si todavía no bajó, suenan los de antes).
static func hay() -> bool:
	return ResourceLoader.exists(DIR + "tiro_556_0.wav")

static func cargar() -> void:
	if not _lista.is_empty() or not hay():
		return
	for f in ResourceLoader.list_directory(DIR):
		var n := f.get_basename()
		var c := n.rsplit("_", true, 1)
		var k: String = c[0] if c.size() == 2 and c[1].is_valid_int() else n
		if not _lista.has(k):
			_lista[k] = []
		_lista[k].append(load(DIR + f))
		if k.begins_with("paso_"):              # las pisadas se eligen de a una (c90_pasos.pisada)
			Sfx._streams[n] = [_lista[k][-1]]
	for k in _lista:
		for q in [k] + ALIAS.get(k, []):
			Sfx._streams[q] = _lista[k]
	for id in Firearm.all_stats():              # la recarga suena por partes: la grabación larga de antes, no
		Firearm.all_stats()[id]["reload_sound"] = "mudo"

func _ready() -> void:
	yo = self
	cargar()

func _exit_tree() -> void:
	if yo == self:
		yo = null

## Qué disparo le corresponde a cada arma, por su calibre real (data/weapons.json): las que tiran lo mismo comparten las grabaciones, y cada una las suena en su propio tono (tono()).
## Con silenciador puesto (o de fábrica) es otro juego, también por tipo de arma.
static func familia(w: Firearm) -> String:
	var c := str(w.stats.get("caliber", ""))
	var clase := str(w.stats.get("class", "rifle"))
	var sil := bool(w.stats.get("suppressed", false))
	if clase == "shotgun":
		return "sil_escopeta" if sil else "tiro_escopeta"
	if clase == "sniper":
		return "sil_sniper" if sil else ("tiro_50" if c.begins_with(".50") else "tiro_sniper")
	if clase in ["pistol", "smg"]:
		if sil:
			return "sil_pistola" if clase == "pistol" else "sil_9mm"
		if c.begins_with(".45 A"):
			return "tiro_45"
		if c.begins_with("4,6") or c.begins_with("5,7"):
			return "tiro_57"
		if c.begins_with(".357") or c.begins_with(".44") or c.begins_with(".454") or c.begins_with(".50"):
			return "tiro_magnum"
		return "tiro_pistola" if clase == "pistol" else "tiro_9mm"
	if c.begins_with("5,56"):
		return "sil_556" if sil else "tiro_556"
	if sil:
		return "sil_762"
	return "tiro_762" if c.begins_with("7,62×39") else "tiro_dmr"

## El tono propio de cada arma (±5 %, siempre el mismo): dos fusiles del mismo calibre no suenan calcados.
static func tono(w: Firearm) -> float:
	return 0.95 + 0.0125 * float(absi(w.id.hash()) % 9)

## Un disparo. `quien` = el que tira; el ruido para los rivales sale igual.
static func disparo(quien: Node3D, w: Firearm, desde: Vector3, propio := false) -> void:
	if yo == null or not is_instance_valid(yo) or _lista.is_empty():
		Sfx.play(str(w.stats.sound), desde, -14.0 if w.stats.get("suppressed", false) else 0.0, randf_range(0.97, 1.03), float(w.stats.noise), quien)
		return
	NoiseBus.emit_noise(desde, float(w.stats.noise), quien)
	yo._tirar(quien, familia(w), desde, propio, tono(w))

func _tirar(quien: Node3D, n: String, desde: Vector3, propio: bool, t := 1.0) -> void:
	var cam := get_viewport().get_camera_3d()
	var d := cam.global_position.distance_to(desde) if cam else 0.0
	if not propio:
		if d > (55.0 if n.begins_with("sil_") else 110.0):
			return
		if d > LEJOS_M and not n.begins_with("sil_"):
			n = "tiro_lejos"
	var k := "%d:%s" % [quien.get_instance_id(), n]
	var p = _voz.get(k)
	if p == null:
		p = _nueva(n, propio)
		_voz[k] = p
	p.pitch_scale = t
	if not propio:
		p.global_position = desde
		var ya := Time.get_ticks_msec()
		if ESPACIO.yo != null and ya > int(p.get_meta("por", 0)):       # en otro piso o detrás de una pared, sordo (se mira cuatro veces por segundo)
			p.set_meta("por", ya + 250)
			var q: Array = ESPACIO.yo._por_donde(desde, quien)
			p.bus = q[0]
			p.volume_db = -2.0 + maxf(float(q[1]), -9.0)
	p.play()

func _nueva(n: String, propio: bool):
	var r := AudioStreamRandomizer.new()
	r.playback_mode = AudioStreamRandomizer.PLAYBACK_RANDOM_NO_REPEATS
	r.random_pitch = 1.035
	r.random_volume_offset_db = 0.7
	for s in _lista[n]:
		r.add_stream(-1, s)
	if propio:                                    # el arma propia suena en el centro, no en un punto del mapa
		var a := AudioStreamPlayer.new()
		a.stream = r
		a.bus = "SFX"
		a.max_polyphony = 10
		a.volume_db = PROPIO_DB
		add_child(a)
		return a
	var b := AudioStreamPlayer3D.new()
	b.stream = r
	b.bus = "SFX"
	b.max_polyphony = 4
	b.unit_size = 40.0 if n == "tiro_lejos" else (5.0 if n.begins_with("sil_") else 9.0)
	b.max_distance = 120.0
	b.max_db = 0.0
	b.volume_db = -2.0
	b.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
	b.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(b)
	return b

## RECARGA. Momentos (0 … 1) en que la mano hace cada cosa: los mismos de brazos_1p._recarga y _cartuchos.
const REC := [[0.19, "saca"], [0.655, "mete"], [0.775, "cerrojo"]]
static func recarga(quien: Node3D, w: Firearm, antes: float, k: float, vacia: bool, tiros: int) -> void:
	if _lista.is_empty():
		return
	var pos := quien.global_position + Vector3(0, 1.3, 0)
	var rev := w.id.begins_with("revolver")
	if rev or (str(w.stats.get("class", "")) == "shotgun" and not w.has_meta("mag_box")):
		var n := clampi(tiros, 1, 6)
		for i in n:
			var t := 0.10 + 0.74 * (float(i) + 0.70) / float(n)
			if antes < t and k >= t:
				Sfx.play("shell_in", pos, -3.0, 1.25 if rev else 1.0)
		if rev:
			if antes < 0.06 and k >= 0.06: Sfx.play("rec_p_saca", pos, -3.0, 0.9)
			if antes < 0.90 and k >= 0.90: Sfx.play("rec_p_corredera", pos, -3.0, 0.9)
		elif vacia and antes < 0.93 and k >= 0.93:
			Sfx.play("pump", pos, -2.0)
		return
	var pist: bool = w.is_pistol
	for q in REC:
		if antes < q[0] and k >= q[0] and (q[1] != "cerrojo" or vacia):
			var n: String = ("rec_p_" if pist else "rec_") + ("corredera" if pist and q[1] == "cerrojo" else q[1])
			Sfx.play(n, pos, -2.0)
