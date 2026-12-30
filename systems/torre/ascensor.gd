extends Node3D
## ASCENSOR de la torre. La cabina es idéntica en todos los pisos: el viaje se hace con las puertas cerradas (quien está adentro pasa de un piso al otro
## y afuera, mientras tanto, se arma el piso de destino). Se llama desde el hall, avisa con una campana al llegar y la oyen todos: es rápido pero delata.
## Lo usan el jugador y los bots con la misma cola de pedidos. Sin class_name (paquete de código).

const ESPACIO := preload("res://systems/audio/espacio.gd")
const PUERTA := preload("res://systems/torre/puerta.gd")
const ANCHO := 1.3
const ABRE_S := 0.9
const ESPERA_S := 5.0
const VEL := 2.6                         ## m/s

var torre
var lado := -1.0                         ## −1 = cabina A (puerta al norte), +1 = B (al sur)
var piso := 0
var estado := "quieto"                   ## quieto · abre · abierto · cierra · viaja
var abierto := 0.0                       ## 0 … 1
var destino := -1
var cola: Array = []                     ## pisos pedidos
var _t := 0.0
var _hojas: Array = []                   ## [StaticBody3D izquierda, derecha] de la puerta del piso que se ve
var _mats: Array = []
var _ficha: Node3D                       ## puerta dibujada (sigue al piso del jugador)
var clausurado := 0.0                    ## s que falta para que vuelva a andar (sucesos.gd)
var _quieta := {}                        ## ya se avisó
## lo que lee el menú (hud.show_elevator_menu)
var stops: Array = []
var stop_names: Array = []
var current := 0

func _ready() -> void:
	while torre.nucleo(piso) == null:                    # arranca en el primer piso al que llega
		piso += 1
	_ficha = Node3D.new()
	add_child(_ficha)
	for i in 2:
		var sb := StaticBody3D.new()
		sb.collision_layer = 1
		sb.collision_mask = 0
		sb.set_meta("surface", "metal")
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(ANCHO * 0.5, 2.2, 0.05)
		cs.shape = bs
		cs.position = Vector3(ANCHO * 0.25, 1.1, 0)
		sb.add_child(cs)
		var mi := PUERTA.hoja("ascensor", ANCHO * 0.5, 2.2)
		sb.add_child(mi)
		_mats.append(mi.material_override)
		_ficha.add_child(sb)
		_hojas.append(sb)
	torre.cambio_piso.connect(func(_k): _ubicar())
	_ubicar()

func puerta_en(k: int) -> Vector3:
	return Vector3(0, k * torre.ALTO, lado * 2.0)

func cabina_en(k: int) -> Vector3:
	return Vector3(0, k * torre.ALTO, lado * 1.0)

## ¿w está dentro de la cabina (en el piso donde está)?
func adentro(w: Vector3) -> bool:
	return absf(w.x) < 1.35 and w.z * lado > 0.1 and w.z * lado < 1.92 and absf(w.y - piso * torre.ALTO) < 1.2

func _ubicar() -> void:
	_ficha.position = puerta_en(torre.piso) if torre.nucleo(torre.piso) != null else Vector3(0, -300, 0)      # donde no llega, no hay puerta
	_mover()
	if torre.nucleo(torre.piso) == null:
		return
	var c: Color = torre.tinte(_ficha.position + Vector3(0, 1, lado * 0.5))
	for m in _mats:
		if m is ShaderMaterial:
			m.set_shader_parameter("luz", c)

func _mover() -> void:
	var k: float = smoothstep(0.0, 1.0, abierto) if torre.piso == piso else 0.0
	var x := ANCHO * 0.5 * k * 0.94
	_hojas[0].position = Vector3(-ANCHO * 0.5 - x, 0, 0)
	_hojas[1].position = Vector3(x, 0, 0.004)

## Llamarlo a un piso (o mandarlo, desde adentro).
func pedir(k: int, quien = null) -> void:
	if clausurado > 0.0:
		if quien is Actor and quien.is_player:
			torre.sin_ascensor.emit()
		return
	if k == piso and estado in ["quieto", "abre", "abierto", "cierra"]:
		if estado != "abierto":
			estado = "abre"
		_t = 0.0
		return
	if not k in cola:
		cola.append(k)

## Fuera de servicio: termina el viaje que está haciendo, abre y se queda.
func clausurar(seg: float) -> void:
	clausurado = seg
	cola.clear()

func go_to(i: int) -> void:
	if clausurado > 0.0:
		torre.sin_ascensor.emit()
		return
	pedir(int(stops[i]))
	if estado == "abierto":
		_t = ESPERA_S                                    # eligió piso: no espera más
	ESPACIO.sonar("nf_boton", torre.to_global(cabina_en(piso) + Vector3(1.2, 1.2, 0)), -4.0)

## Datos para el menú de pisos.
func preparar_menu() -> void:
	stops = []
	stop_names = []
	for k in torre.plano.size():
		if torre.nucleo(k) != null:
			stops.append(k)
			stop_names.append(str(torre.plano[k].n))
	current = stops.find(piso)

func _gente() -> Array:
	return get_tree().get_nodes_in_group("actors").filter(func(a): return a is Node3D and adentro(a.global_position))

func _en_el_vano() -> bool:
	for a in get_tree().get_nodes_in_group("actors"):
		var w: Vector3 = a.global_position
		if absf(w.x) < 0.9 and absf(w.z * lado - 2.0) < 0.45 and absf(w.y - piso * torre.ALTO) < 1.2:
			return true
	return false

func _process(dt: float) -> void:
	_t += dt
	clausurado = maxf(clausurado - dt, 0.0)
	match estado:
		"quieto":
			if not cola.is_empty():
				_salir()
		"abre":
			if abierto == 0.0:
				ESPACIO.sonar("nf_asc_puerta", torre.to_global(puerta_en(piso) + Vector3.UP), -3.0, 1.0, 9.0)
			abierto = minf(abierto + dt / ABRE_S, 1.0)
			_mover()
			if abierto >= 1.0:
				estado = "abierto"
				_t = 0.0
		"abierto":
			if _t > (ESPERA_S if cola.is_empty() else 2.2) and not _en_el_vano():
				estado = "cierra"
				ESPACIO.sonar("nf_asc_puerta", torre.to_global(puerta_en(piso) + Vector3.UP), -5.0, 0.94, 7.0)
		"cierra":
			if _en_el_vano():
				estado = "abre"
				return
			abierto = maxf(abierto - dt / ABRE_S, 0.0)
			_mover()
			if abierto <= 0.0:
				estado = "quieto"
		"viaja":
			var falta: float = absf(destino - piso) * torre.ALTO / VEL + 1.6
			if _t < falta:
				return
			_llegar()

func _salir() -> void:
	destino = cola.pop_front()
	if destino == piso:
		pedir(piso)
		return
	estado = "viaja"
	_t = 0.0
	ESPACIO.sonar("nf_asc_viaje", torre.to_global(cabina_en(piso) + Vector3.UP), -9.0, 1.0, 5.0)

## La cabina llegó: los que estaban adentro aparecen en el mismo lugar del piso nuevo.
func _llegar() -> void:
	var dy: float = (destino - piso) * torre.ALTO
	var van := _gente()
	piso = destino
	for a in van:
		a.global_position.y += dy
		a.reset_physics_interpolation()                        # es un salto, no un viaje: sin esto se lo dibuja un instante a mitad de camino
		if a.get("is_player"):
			torre._focus = a.global_position
			torre.enfocar(piso, true)
			var cam := get_viewport().get_camera_3d()      # y la cámara llega en este mismo cuadro: si no, mira desde el piso de antes, con el edificio ya guardado
			if cam != null:
				cam.global_position.y += dy
	_ubicar()
	if not van.is_empty():
		torre.ascensor_llego.emit(self, van)
	estado = "abre"
	_t = 0.0
	ESPACIO.sonar("nf_asc_campana", torre.to_global(puerta_en(piso) + Vector3.UP * 2.0), 0.0, 1.0, 14.0)
