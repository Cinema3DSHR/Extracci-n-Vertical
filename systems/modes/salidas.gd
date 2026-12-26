extends Node
## LAS SALIDAS de MERIDIANO además del helicóptero (docs/MERIDIANO.md). LOS AUTOS: de uno a tres por partida, en plazas al azar del estacionamiento. En algún mueble de la
## base está la llave de cada uno y dice cuál es; con la llave encima, el botón hace que el auto conteste si está cerca. Arrancarlo tarda y se oye en todo el
## estacionamiento. Los rivales también encuentran llaves, y también se van. Sin class_name (paquete de código).

const AUTO := preload("res://systems/torre/auto_escape.gd")
const IDS := ["kaze", "rugido", "patagon", "pampero", "lucero"]
const SENAL := 24.0                    ## m a los que contesta la llave
const FUGA_S := 14.0                   ## tope, por si algo sale mal: lo normal es llegar al portón en 5 a 8 s

var inc                                ## incursion.gd
var torre
var autos: Array = []
var fuga = null                        ## el auto en el que se está yendo el jugador
var _cam: Camera3D
var _t := 0.0

func armar(rng: RandomNumberGenerator) -> void:
	var l := []
	for s in torre.insts:
		for p in s.mod.d.get("plazas", []):
			l.append([s, p])
	if l.is_empty():
		return
	var ids := IDS.filter(func(i): return AUTO.MOD.hay("auto_" + i))
	for m in [l, ids]:                                          # sorteados con la semilla de la partida
		for i in range(m.size() - 1, 0, -1):
			var j := rng.randi() % (i + 1)
			var x = m[i]
			m[i] = m[j]
			m[j] = x
	for i in mini(rng.randi_range(1, 3), mini(ids.size(), l.size())):
		var a = AUTO.new()
		a.poner(torre, ids[i], l[i][0], l[i][1])
		torre.add_child(a)
		autos.append(a)
		inc.botin._esconder("llave_" + ids[i], func(s): return s.piso <= 7 and not s.mod.d.has("plazas"))

func auto_de(b):
	for a in autos:
		if a.estado == "quieto" and (b.a.inventory.count("llave_" + a.id) > 0 if b == inc.yo else b.tiene("llave_" + a.id)):
			return a
	return null

## Un lugar caminable junto a la puerta del que maneja.
func al_lado(a) -> Vector3:
	var puerta: Vector3 = a.global_transform * Vector3(0.2, 0, -float(a.ficha.ancho) * 0.5 - 0.6)      # si hay una columna o la pared, desde la trompa
	var P: PackedVector3Array = a.s.mod.nav.p
	var mejor: Vector3 = puerta
	var md := 1e9
	for i in P.size():
		var w: Vector3 = a.s.xf * P[i]
		var d := w.distance_squared_to(puerta)
		if d < md and d < 36.0 and not a.s.mod.nav.a.is_point_disabled(i) and _al_alcance(a, w):
			md = d
			mejor = w
	return mejor

## Por dónde puede venir alguien al estacionamiento (para cuidarse mientras arranca).
func boca() -> Vector3:
	return torre.boca(autos[0].s.piso, int(inc.transcurrido / 3.0) % 2)

## El auto que está al lado, se tenga o no la llave.
func a_mano(w: Vector3):
	for a in autos:
		if a.estado == "quieto" and _al_alcance(a, w):
			return a
	return null

func _al_alcance(a, w: Vector3) -> bool:
	var q: Vector3 = a.global_transform.affine_inverse() * w
	return absf(q.y) < 1.0 and absf(q.x) < float(a.ficha.largo) * 0.5 + 0.8 and absf(q.z) < float(a.ficha.ancho) * 0.5 + 1.0

func texto(a, b) -> String:
	return "Subir al %s" % a.ficha.nombre if auto_de(b) == a else "Cerrado · %s" % a.ficha.patente

## El botón de la llave. Devuelve lo que se lee.
func llave(b) -> String:
	var a = auto_de(b)
	if a == null:
		return ""
	var d: float = a.global_position.distance_to(b.pos())
	if d > SENAL or torre.losas(a.global_position, b.pos()) > 0:
		Sfx.play_ui("nf_tarjeta_no", -8.0)
		return "SIN SEÑAL: %s ESTÁ EN OTRA PARTE" % a.ficha.nombre
	a.contestar()
	NoiseBus.emit_noise(a.global_position, 12.0, b.a)
	return "%s CONTESTÓ" % a.ficha.nombre

func subir(b, a) -> bool:
	if auto_de(b) != a or not a.arrancar(b):
		if b == inc.yo:
			Sfx.play_ui("nf_tarjeta_no", -6.0)
		return false
	inc.aviso.emit("ARRANCANDO: QUEDATE AL LADO" if b == inc.yo else "ALGUIEN ESTÁ ARRANCANDO UN AUTO", Color(1.0, 0.8, 0.3))
	return true

## Lo que muestra la pantalla: [texto, 0 … 1] o [].
func progreso(b) -> Array:
	for a in autos:
		if a.estado == "arranca" and a.quien == b:
			return ["ARRANCANDO", a.t / AUTO.ARRANCA_S]
	return []

func _process(dt: float) -> void:
	if fuga != null:
		_fuga(dt)
		return
	for a in autos:
		if a.estado != "arranca":
			continue
		var b = a.quien
		if b == null or not b.vivo or b.afuera or a.global_position.distance_to(b.pos()) > float(a.ficha.largo) * 0.5 + 1.6:
			a.apagar()
			if b == inc.yo:
				inc.aviso.emit("SE APAGÓ: TE ALEJASTE DEL AUTO", Color(1.0, 0.55, 0.35))
			continue
		var antes: float = a.get_meta("ruido", -9.0)
		if a.t - antes > 1.6:                                  # el burro de arranque retumba: van a venir
			a.set_meta("ruido", a.t)
			NoiseBus.emit_noise(a.global_position, 48.0, b.a)
		if a.t >= AUTO.ARRANCA_S:
			_se_va(b, a)

func _se_va(b, a) -> void:
	a.salir()
	if b != inc.yo:
		inc.aviso.emit("SE LLEVARON EL %s" % a.ficha.nombre, Color(1.0, 0.55, 0.35))
		inc._extraer(b)
		return
	fuga = a
	_t = 0.0
	b.a.inp.move = Vector2.ZERO
	b.a.process_mode = Node.PROCESS_MODE_DISABLED              # va adentro: ni se ve, ni choca, ni le pegan
	b.a.collision_layer = 0
	b.a.visible = false
	inc.juego.hud.visible = false                              # en la fuga no hay nada que tocar
	_cam = Camera3D.new()
	_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_cam.near = 0.05
	_cam.far = 400.0
	_cam.fov = 68.0
	torre.add_child(_cam)
	_mirar(1.0)
	_cam.make_current()

## La cámara va atrás y arriba del auto, sin salirse del techo.
func _mirar(k: float) -> void:
	var x: Vector3 = fuga.global_transform.basis.x
	var p: Vector3 = fuga.global_position
	var o := p - Vector3(x.x, 0, x.z).normalized() * 6.4 + Vector3(0, 1.95, 0)
	var de := p + Vector3(0, 1.5, 0)
	var q := PhysicsRayQueryParameters3D.create(de, o, 1)
	var r := _cam.get_world_3d().direct_space_state.intersect_ray(q)
	if not r.is_empty():
		o = de.lerp(r.position, 0.92)
	if k < 1.0:                                                # se acerca de a poco, pero nunca a través de una columna o una pared
		o = _cam.global_position.lerp(o, k)
		q.to = o
		r = _cam.get_world_3d().direct_space_state.intersect_ray(q)
		if not r.is_empty():
			o = de.lerp(r.position, 0.9)
	_cam.global_position = o
	_cam.look_at(p + x * 2.2 + Vector3(0, 0.95, 0))

func _fuga(dt: float) -> void:
	_t += dt
	var b = inc.yo
	b.a.global_position = fuga.global_position + Vector3.UP * 0.2      # el edificio se arma alrededor de donde va
	b.a.visible = false
	if inc.juego.brazos != null:
		inc.juego.brazos.encender(false)
	if not inc.fin:
		_mirar(1.0 - exp(-dt * 7.0))
	if (_t >= FUGA_S or fuga.estado == "fuera") and not inc.fin:
		inc._extraer(b)
