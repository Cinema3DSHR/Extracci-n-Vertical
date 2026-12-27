extends Node
## LAS SALIDAS de MERIDIANO además del helicóptero (docs/MERIDIANO.md). LOS AUTOS: de uno a tres por partida, en plazas al azar del estacionamiento. En algún mueble de la
## base está la llave de cada uno y dice cuál es; con la llave encima, el botón hace que el auto conteste si está cerca. Arrancarlo tarda y se oye en todo el
## estacionamiento. Los rivales también encuentran llaves, y también se van.
## LAS OTRAS CUATRO (systems/torre/salida.gd): el tren que pasa, el portón de los muelles, la persiana de la entrada y la tirolesa de la terraza. Cada rival se va
## por la que le queda más a mano. Y LA LLAVE GENERAL de la sala de máquinas: corta la luz de todo el edificio. Sin class_name (paquete de código).

const AUTO := preload("res://systems/torre/auto_escape.gd")
const SALIDA := preload("res://systems/torre/salida.gd")
const ESPACIO := preload("res://systems/audio/espacio.gd")
const REJ := preload("res://systems/inventory/rejilla.gd")
const CORTE_S := 150.0                 ## lo que dura cortada la luz si nadie la devuelve
const IDS := ["kaze", "rugido", "patagon", "pampero", "lucero"]
const SENAL := 24.0                    ## m a los que contesta la llave
const FUGA_S := 14.0                   ## tope, por si algo sale mal: lo normal es llegar al portón en 5 a 8 s

var inc                                ## incursion.gd
var torre
var autos: Array = []
var fuga = null                        ## el auto en el que se está yendo el jugador
var puntos: Array = []                 ## salida.gd
var general = null                     ## la llave general de la luz (Vector3) o null
var yendo := {}                        ## quién → [salida, s que lleva]
var viaja = null                       ## la salida en la que se está yendo el jugador (tren o tirolesa)
var marcada := ""                      ## la que se eligió en la lista: queda señalada
var _cam: Camera3D
var _t := 0.0

func armar(rng: RandomNumberGenerator) -> void:
	for s in torre.insts:
		if s.mod.d.has("salida"):
			var e = SALIDA.new()
			e.poner(inc, s)
			e.hora = inc.dura * rng.randf_range(0.30, 0.55)
			torre.add_child(e)
			puntos.append(e)
		if s.mod.d.has("general"):
			general = s.xf * SALIDA._v(s.mod.d.general)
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
		a.alarma = rng.randf() < 0.55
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
	return "Subir al %s" % a.ficha.nombre if auto_de(b) == a else ("Cerrado · %s" if a.forzado else "Forzar · %s") % a.ficha.patente

## Sin la llave: se rompe la ventanilla y se revisa la guantera. Si tenía la alarma puesta, avisa a todo el edificio dónde estás.
const FORZAR_S := 3.4
func forzar(b, a) -> void:
	if a.forzado or b.a.busy():
		return
	b.a.loot(FORZAR_S, func():
		if a.forzado or a.estado != "quieto":
			return
		a.forzado = true
		ESPACIO.sonar("nf_vidrio", a.global_position + Vector3.UP, 0.0, 1.0, 16.0, b.a)
		_saltar(b, a)
		var c := {"t": "valija", "items": null, "inst": a.s, "llave": "", "cerrado": false, "p": a.global_position}
		var l: Array = inc.botin.llenar(c)
		if l.is_empty():
			l = [["cash", 1]]
		inc.botin.soltar(b.pos(), l), "")
func _saltar(b, a) -> void:
	if not a.alarma:
		return
	a.saltar(b)
	inc.aviso.emit("SONÓ LA ALARMA: YA SABEN DÓNDE ESTÁS" if b == inc.yo else "SUENA LA ALARMA DE UN AUTO: HAY ALGUIEN EN EL ESTACIONAMIENTO", Color(1.0, 0.5, 0.3))

## El botón de la llave. Devuelve lo que se lee.
func llave(b) -> String:
	var a = auto_de(b)
	if a == null:
		return ""
	var d: float = a.global_position.distance_to(b.pos())
	if d > SENAL or torre.losas(a.global_position, b.pos()) > 0:
		Sfx.play_ui("nf_tarjeta_no", -8.0)
		return "SIN SEÑAL: %s ESTÁ EN OTRA PARTE" % a.ficha.nombre
	var tenia: bool = a.alarma or a.suena > 0.0
	a.callar()
	a.contestar()
	NoiseBus.emit_noise(a.global_position, 12.0, b.a)
	return "%s CONTESTÓ%s" % [a.ficha.nombre, ": ALARMA APAGADA" if tenia else ""]

func subir(b, a) -> bool:
	if auto_de(b) != a and b == inc.yo and not a.forzado:
		forzar(b, a)
		return true
	if auto_de(b) != a or not a.arrancar(b):
		if b == inc.yo:
			Sfx.play_ui("nf_tarjeta_no", -6.0)
		return false
	if a.alarma and (b == inc.yo or randf() < 0.4):             # apurado, sin apretar antes la llave
		_saltar(b, a)
		return true
	inc.aviso.emit("ARRANCANDO: QUEDATE AL LADO" if b == inc.yo else "ALGUIEN ESTÁ ARRANCANDO UN AUTO", Color(1.0, 0.8, 0.3))
	return true

## Lo que muestra la pantalla: [texto, 0 … 1] o [].
func progreso(b) -> Array:
	if yendo.has(b):
		var e = yendo[b][0]
		return ["ENGANCHÁNDOTE" if e.id == "tirolesa" else "SALIENDO", yendo[b][1] / float(SALIDA.SUBIR[e.id])]
	for e in puntos:
		if e.id == "tren" and e.estado == "abierta" and e.adentro(b.pos()):
			return ["EL TREN SALE EN %d s" % ceili(e.falta()), 1.0 - e.falta() / float(SALIDA.DURA.tren)]
	for a in autos:
		if a.estado == "arranca" and a.quien == b:
			return ["ARRANCANDO", a.t / AUTO.ARRANCA_S]
	return []

func _process(dt: float) -> void:
	if fuga != null:
		_fuga(dt)
		return
	for e in puntos:
		e.tic(dt)
	if viaja != null:
		_viaje(dt)
		return
	_irse(dt)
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

# ------------------------------------------------------------------------------------------------ tren, portón, persiana y tirolesa

func por_id(id: String):
	for e in puntos:
		if e.id == id:
			return e
	return null

## El mando que está al lado (consola del tren, botonera del portón), el arnés de la tirolesa o la llave general. [clase, salida]
func mando_a_mano(w: Vector3) -> Array:
	for e in puntos:
		if e.cerca_mando(w):
			return ["mando", e]
		if e.id == "tirolesa" and e.adentro(w):
			return ["tirolesa", e]
	if general != null and absf(w.y - general.y) < 1.0 and Vector2(w.x - general.x, w.z - general.z).length() < 1.9:
		return ["general", null]
	return []

func texto_mando(m: Array) -> String:
	match str(m[0]):
		"mando": return m[1].texto()
		"tirolesa": return "Irse por la tirolesa" if _liviano(inc.yo) else "Muy cargado para la tirolesa"
		"general": return "Devolver la luz al edificio" if torre.apagon > 0.0 else "Cortar la luz de todo el edificio"
	return ""

func usar_mando(m: Array, b) -> void:
	match str(m[0]):
		"mando": m[1].usar(b)
		"tirolesa":
			if not _liviano(b):
				Sfx.play_ui("nf_tarjeta_no", -6.0)
				inc.aviso.emit("LA TIROLESA NO AGUANTA TANTO: SOLTÁ ALGO", Color(1.0, 0.55, 0.35))
			elif not yendo.has(b):
				yendo[b] = [m[1], 0.0]
				Sfx.play_ui("nf_placa_pone", -4.0)
		"general": cortar(b)

## La llave general: la corta (o la devuelve) cualquiera que llegue a la sala de máquinas.
func cortar(b) -> void:
	SALIDA.ESPACIO.sonar("nf_corte" if torre.apagon <= 0.0 else "nf_llave_luz", general + Vector3.UP, 0.0, 1.0, 14.0, b.a)
	if torre.apagon > 0.0:
		torre._volvio_la_luz()
	else:
		torre.cortar_luz(CORTE_S)

func _liviano(b) -> bool:
	if b == inc.yo:
		var u := REJ.usadas(b.a)
		return float(u[0]) <= float(u[1]) * SALIDA.PESO
	return float(b.ocupados()) <= float(b.lugares) * SALIDA.PESO

## Cuánto tarda ese rival en irse por ahí (1e9: no se puede).
func _cuesta(e, b) -> float:
	var va: float = absi(b.piso() - e.piso()) * 7.5 + Vector2(b.pos().x - e.punto.x, b.pos().z - e.punto.z).length() * 0.35
	match str(e.id):
		"tirolesa":
			return va + 45.0 if _liviano(b) else 1e9          # se ve desde toda la terraza: no es la primera opción
		"entrada":
			if e.estado == "abierta" and e.falta() > va + 8.0 or e.estado == "viene":
				return va + 4.0
			return va + e.falta() if e.veces == 0 and e.falta() < va + 40.0 else 1e9
		"camion":
			if torre.apagon > va:
				return 1e9
			return va + (4.0 if e.estado == "abierta" and e.falta() > va + 6.0 else 26.0 + maxf(e.espera - va, 0.0))
	return va + (4.0 if e.estado == "abierta" and e.falta() > va + 5.0 or e.estado == "viene" and e.falta() + 20.0 > va else 55.0 + maxf(e.espera - va, 0.0))

## La salida que más le conviene a un rival, o null si es la azotea. Cada uno tiene su preferida: no van todos a la misma.
func mejor(b):
	var m = null
	var mc: float = (torre.plantas + 1 - b.piso()) * 7.5 + 45.0
	for e in puntos:
		var c := _cuesta(e, b) * (0.6 + 1.2 * absf(sin(float(hash(b.nombre + e.id) % 1000))))
		if c < mc and c < inc.tiempo - 12.0:
			mc = c
			m = e
	return m

## s que tarda en irse por la más corta (para saber cuándo hay que dejar de juntar).
func tarda(b, azotea: float) -> float:
	for e in puntos:
		azotea = minf(azotea, _cuesta(e, b))
	return azotea

## Por dónde se fue, para los encargos: auto · tren · camion · entrada · tirolesa · heli
func cual() -> String:
	return "auto" if fuga != null else (str(viaja.id) if viaja != null else "heli")

func como() -> String:
	if fuga != null:
		return "EN EL %s" % fuga.ficha.nombre
	return {"tren": "EN EL TREN", "camion": "POR LOS MUELLES", "entrada": "POR LA ENTRADA", "tirolesa": "POR LA TIROLESA"}.get(viaja.id, "") if viaja != null else ""

func perdida(e) -> bool:
	return e.id == "entrada" and (e.estado == "cierra" or e.estado == "cerrada" and e.veces > 0) or e.id == "camion" and torre.apagon > 20.0

func _irse(dt: float) -> void:
	for b in inc.gente:
		if not b.vivo or b.afuera or b.a.is_dead():
			yendo.erase(b)
			continue
		var e = null
		if b == inc.yo:
			for x in puntos:
				if x.id == "tren":
					if x.estado == "cierra" and x.t > 1.0 and x.adentro(b.pos()):      # se cerraron las puertas con vos adentro
						_empezar(x)
						return
				elif x.id == "tirolesa":
					if yendo.has(b) and yendo[b][0] == x and x.adentro(b.pos()):
						e = x
				elif x.estado == "abierta" and x.adentro(b.pos()):
					e = x
		elif str(b.plan.get("t", "")) == "salida" and b.plan.e.sube(b) and (b.plan.e.id != "tirolesa" or _libre(b.plan.e, b)):
			e = b.plan.e
		if e == null:
			yendo.erase(b)
			continue
		if not yendo.has(b) or yendo[b][0] != e:
			yendo[b] = [e, 0.0]
		yendo[b][1] += dt
		if yendo[b][1] >= float(SALIDA.SUBIR[e.id]):
			yendo.erase(b)
			if b == inc.yo and e.id == "tirolesa":
				_empezar(e)
			else:
				if b == inc.yo:
					viaja = e
				inc._extraer(b)
			return

## La tirolesa es de a uno.
func _libre(e, b) -> bool:
	for o in yendo:
		if o != b and yendo[o][0] == e:
			return false
	return true

## El jugador se va: la cámara viaja con él (adentro del tren o colgado del cable).
var _rel := Transform3D.IDENTITY
var _de := Vector3.ZERO
func _empezar(e) -> void:
	viaja = e
	_t = 0.0
	var a = inc.yo.a
	var vieja := torre.get_viewport().get_camera_3d() as Camera3D
	a.inp.move = Vector2.ZERO
	a.process_mode = Node.PROCESS_MODE_DISABLED
	a.collision_layer = 0
	inc.juego.hud.visible = false
	_cam = Camera3D.new()
	_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_cam.near = 0.05
	_cam.far = 400.0
	_cam.fov = vieja.fov if vieja != null else 68.0
	torre.add_child(_cam)
	if e.id == "tren":
		_cam.global_transform = vieja.global_transform if vieja != null else Transform3D(Basis(), a.global_position + Vector3(0, 1.6, 0))
		_rel = e.tren.global_transform.affine_inverse() * _cam.global_transform
		_de = e.tren.global_transform.affine_inverse() * a.global_position
	else:
		a.visible = false
		if inc.juego.brazos != null:
			inc.juego.brazos.encender(false)
		_de = e.s.xf * Vector3(0, 2.0, 12.6)
		_rel.basis = e.s.xf.basis
		_cam.global_position = _de
		Sfx.play_ui("nf_asc_viaje", -4.0)
	_cam.make_current()

func _viaje(dt: float) -> void:
	_t += dt
	if inc.fin or _cam == null:
		return
	if viaja.id == "tren":
		_cam.global_transform = viaja.tren.global_transform * _rel
		inc.yo.a.global_position = viaja.tren.global_transform * _de
		if _t >= 4.6:
			inc._extraer(inc.yo)
		return
	var d := 1.2 * _t + 2.6 * _t * _t                       # cae por el cable, cada vez más rápido
	var ade: Vector3 = _rel.basis.z
	_cam.global_position = _de + ade * d + Vector3(0, -d * 0.20 + sin(_t * 5.0) * 0.05, 0)
	_cam.look_at(_cam.global_position + ade * 10.0 + Vector3(sin(_t * 1.7) * 0.5, -2.4, 0), Vector3(sin(_t * 2.3) * 0.05, 1, 0))
	if _t >= 3.4:
		inc._extraer(inc.yo)

# ------------------------------------------------------------------------------------------------ la lista que ve el jugador

## [{id, n, d (qué pide), ico, k (piso), pos, ok (se puede ya)}]
func lista() -> Array:
	var l := []
	for e in puntos:
		var d := ""
		match str(e.id):
			"tren": d = {"cerrada": "Dale paso desde la sala de señales" if e.espera <= 0.0 else "Vuelve en %d s" % ceili(e.espera), "viene": "Llega en %d s" % ceili(e.falta()), "abierta": "En el andén · sale en %d s" % ceili(e.falta())}.get(e.estado, "Se fue")
			"camion": d = {"cerrada": "Abrilo con la botonera: hace mucho ruido" if torre.apagon <= 0.0 else "Sin corriente", "viene": "Abriendo · %d s" % ceili(e.falta()), "abierta": "Abierto · %d s" % ceili(e.falta())}.get(e.estado, "Cerrándose")
			"entrada": d = "Se abre sola, un rato, en %d:%02d" % [int(e.falta()) / 60, int(e.falta()) % 60] if e.veces == 0 else {"viene": "Subiendo", "abierta": "Abierta · %d s" % ceili(e.falta())}.get(e.estado, "Ya no abre más")
			"tirolesa": d = "Siempre lista · con la mochila liviana" if _liviano(inc.yo) else "Estás muy cargado"
		l.append({"id": e.id, "n": e.nombre().capitalize() if e.id != "tren" else "El tren que pasa", "d": d, "ico": SALIDA.ICONOS[e.id], "k": e.piso(), "pos": e.mando if e.estado == "cerrada" and e.mando != null else e.punto, "ok": e.estado == "abierta"})
	if not autos.is_empty():
		var a = auto_de(inc.yo)
		l.append({"id": "auto", "n": "Un auto del estacionamiento", "d": "Tenés la llave: %s" % a.ficha.nombre if a != null else "Buscá una llave: dice cuál es", "ico": "auto", "k": torre.piso_de(autos[0].global_position.y + 0.3), "pos": boca() if a == null else autos[0].global_position, "ok": a != null})
	l.append({"id": "heli", "n": "Helicóptero", "d": {"lejos": "Llamalo por radio desde la azotea", "viene": "Llega en %d s" % ceili(inc.heli.falta()), "posado": "Posado · se va en %d s" % ceili(inc.heli.falta())}.get(inc.heli.estado, "Se fue"), "ico": "volar", "k": torre.plantas + 1, "pos": inc.radio() if inc.heli.estado != "posado" else inc.heli.base(), "ok": inc.heli.estado == "posado"})
	return l
