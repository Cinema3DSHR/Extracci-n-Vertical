extends Node
## SONIDO CON LUGAR: pasos, puertas, cajones y golpes se oyen desde donde están y según lo que haya en el medio. Libre = nítido; detrás de una pared = opaco;
## en el piso de arriba o de abajo = sordo, sólo el golpe. Así se sabe si alguien camina por tu pasillo, por el cuarto de al lado o sobre tu cabeza.
## Cuesta un rayo por sonido. Lo crea c90_game; el resto del juego llama a sonar(). Sin class_name (paquete de código).

const CANALES := {"Libre": 0.0, "Pared": 1500.0, "Piso": 620.0}       ## corte del filtro en Hz (0 = sin filtro)
const N := 20
const G := 14                            ## los impactos tienen los suyos: en un tiroteo no cortan los pasos

static var yo = null                    ## este nodo
var oyente                              ## c90_actor del jugador
var torre = null
var _p: Array = []
var _i := 0
var _g: Array = []
var _ig := 0

func _enter_tree() -> void:
	yo = self

func _exit_tree() -> void:
	if yo == self:
		yo = null

func _ready() -> void:
	name = "Espacio"
	for c in CANALES:
		if AudioServer.get_bus_index(c) < 0:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, c)
			AudioServer.set_bus_send(i, "SFX")
			if CANALES[c] > 0.0:
				var f := AudioEffectLowPassFilter.new()
				f.cutoff_hz = CANALES[c]
				f.resonance = 0.4
				AudioServer.add_bus_effect(i, f)
	for k in N + G:
		var p := AudioStreamPlayer3D.new()
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p.unit_size = 5.0
		p.max_distance = 45.0
		p.panning_strength = 1.6                          # izquierda y derecha bien marcadas: se juega con auriculares
		p.attenuation_filter_cutoff_hz = 20500.0
		p.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
		add_child(p)
		(_p if k < N else _g).append(p)

## [canal, decibeles que se suman] para un sonido en `pos`.
func _por_donde(pos: Vector3, fuente, alza := 0.5) -> Array:
	if oyente == null or not is_instance_valid(oyente) or fuente == oyente:
		return ["Libre", 0.0]
	var o: Vector3 = oyente.global_position + Vector3(0, 1.5, 0)
	if torre != null:
		var dp: int = absi(torre.piso_de(pos.y) - torre.piso_de(o.y - 1.5))
		if dp > 0:
			return ["Piso", 5.0 - 7.0 * (dp - 1)]
	elif absf(pos.y - o.y) > 3.4:
		return ["Piso", 4.0]
	var q := PhysicsRayQueryParameters3D.create(o, pos + Vector3(0, alza, 0), 1 | 16)
	if oyente.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
		return ["Libre", 0.0]
	return ["Pared", 2.0]

## Como Sfx.play, pero con lugar. `ruido` > 0 avisa a los bots (radio en metros).
static func sonar(nombre: String, pos: Vector3, vol := 0.0, tono := 1.0, ruido := 0.0, fuente: Node = null) -> void:
	if yo == null:
		Sfx.play(nombre, pos, vol, tono, ruido, fuente)
		return
	if ruido > 0.0:
		NoiseBus.emit_noise(pos, ruido, fuente)
	yo._tocar(nombre, pos, vol, tono, fuente)

## Igual que sonar(), para impactos y balas que pasan (systems/audio/impactos.gd): reproductores aparte.
static func golpe(nombre: String, pos: Vector3, vol := 0.0, tono := 1.0, ruido := 0.0, fuente: Node = null) -> void:
	if yo == null:
		Sfx.play(nombre, pos, vol, tono, ruido, fuente)
		return
	if ruido > 0.0:
		NoiseBus.emit_noise(pos, ruido, fuente)
	yo._tocar(nombre, pos, vol, tono, null, true)

func _tocar(nombre: String, pos: Vector3, vol: float, tono: float, fuente, impacto := false) -> void:
	if oyente != null and is_instance_valid(oyente) and oyente.global_position.distance_to(pos) > 45.0:
		return
	var s: AudioStream = Sfx._pick(nombre)
	if s == null:
		return
	var c := _por_donde(pos, fuente, 0.0 if impacto else 0.5)
	var p: AudioStreamPlayer3D = _g[_ig] if impacto else _p[_i]
	if impacto:
		_ig = (_ig + 1) % G
	else:
		_i = (_i + 1) % N
	p.stream = s
	p.bus = c[0]
	p.global_position = pos
	p.volume_db = vol + c[1]
	p.pitch_scale = maxf(tono * randf_range(0.96, 1.04), 0.05)
	p.play()
