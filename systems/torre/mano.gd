extends Interactable
## LO QUE TENÉS A MANO: un solo punto de uso que sigue al jugador y se vuelve el mueble que mira, la llave de luz, el botón del ascensor, el tablero de
## pisos o la radio de la azotea. Así no hace falta un área por cada uno de los cientos de muebles del edificio. Las puertas ya tienen la suya.
## Sin class_name (paquete de código).

const ESPACIO := preload("res://systems/audio/espacio.gd")

var inc                                 ## incursion.gd
var torre
var que := ""                           ## mueble · luz · llamar · pisos · radio
var c = null                            ## mueble
var _llave := {}
var _asc = null
var _auto = null
var _mando := []
var _t := 0.0

func _init() -> void:
	radius = 0.35

func _process(dt: float) -> void:
	_t -= dt
	if _t > 0.0 or inc == null or inc.yo == null or not is_instance_valid(inc.yo.a):
		return
	_t = 0.08
	var a = inc.yo.a
	var w: Vector3 = a.global_position
	var fw: Vector3 = a.aim_world()
	que = ""
	c = null
	var punto := Vector3.ZERO
	var s = torre.inst_en(w)
	# ---- ascensores: adentro, el tablero; afuera, el botón
	for asc in torre.ascensores:
		if asc.adentro(w) and asc.piso == torre.piso_de(w.y):
			if asc.estado != "viaja" and asc.clausurado <= 0.0:
				_poner("pisos", w + fw * 0.4 + Vector3.UP)
				_asc = asc
			return
		var b: Vector3 = asc.puerta_en(torre.piso_de(w.y)) + Vector3(1.0, 1.1, 0)
		var dz: float = (w.z - asc.lado * 2.0) * asc.lado
		if dz > 0.0 and dz < 1.5 and absf(w.x) < 1.7 and Vector3(b.x - w.x, 0, b.z - w.z).normalized().dot(fw) > 0.1 and not (asc.piso == torre.piso_de(w.y) and asc.estado in ["abre", "abierto"]):
			que = "llamar"
			punto = b
			_asc = asc
	# ---- radio de la azotea
	var r: Vector3 = inc.radio()
	if que == "" and w.distance_to(r) < 1.9 and inc.heli.estado == "lejos":
		que = "radio"
		punto = r + Vector3.UP
	# ---- un auto para escapar
	if que == "" and inc.salidas != null:
		_auto = inc.salidas.a_mano(w)
		if _auto != null and Vector3(_auto.global_position.x - w.x, 0, _auto.global_position.z - w.z).normalized().dot(fw) > 0.1:
			que = "auto"
			punto = w + fw * 0.6 + Vector3.UP
	# ---- el mando de una salida o la llave general de la luz
	if que == "" and inc.salidas != null:
		_mando = inc.salidas.mando_a_mano(w)
		if not _mando.is_empty():
			que = "mando"
			punto = w + fw * 0.6 + Vector3.UP
	# ---- mueble
	if que == "":
		c = inc.botin.a_mano(w, fw)
		if c != null:
			que = "mueble"
			punto = Vector3(c.p.x, w.y + 1.0, c.p.z)
	# ---- llave de luz
	var ml := 0.95
	for q in s.llaves:
		var d: Vector3 = q.c - w
		d.y = 0.0
		if d.length() < ml and (d.length() < 0.35 or d.normalized().dot(fw) > 0.35):
			if que != "mueble" or d.length() < Vector2(punto.x - w.x, punto.z - w.z).length():
				ml = d.length()
				que = "luz"
				punto = Vector3(q.c.x, w.y + 1.0, q.c.z)
				_llave = {"s": s, "a": q.amb}
	if que == "":
		if global_position.y > -500.0:
			global_position = Vector3(0, -900, 0)
		return
	_poner(que, punto)

func _poner(k: String, p: Vector3) -> void:
	que = k
	var w: Vector3 = inc.yo.a.global_position + Vector3.UP
	var d := p - w
	global_position = w + d.limit_length(0.95)

func can_use(a: Actor) -> bool:
	return que != "" and a == inc.yo.a and not inc.fin

func prompt_for(_a: Actor) -> String:
	match que:
		"mueble":
			var n: String = c.n if c.has("n") and str(c.n) != "" else str(inc.botin.mueble(c.t).n)
			if c.t == "cuerpo":
				return "Revisar a %s" % c.n
			if c.t == "suelo":
				return "Levantar"
			return ("Abrir %s" if c.hecho else "Revisar %s") % n.to_lower()
		"luz": return "Apagar la luz" if _llave.s.on[_llave.a] == 1 else "Prender la luz"
		"llamar": return "Llamar el ascensor" if _asc.clausurado <= 0.0 else "Ascensor fuera de servicio"
		"pisos": return "Elegir piso"
		"radio": return "Llamar al helicóptero"
		"auto": return inc.salidas.texto(_auto, inc.yo)
		"mando": return inc.salidas.texto_mando(_mando)
	return ""

func use(a: Actor) -> void:
	match que:
		"mueble": inc.revisar(c)
		"luz":
			torre.llave_luz(_llave.s, _llave.a, a)
			ESPACIO.sonar("nf_llave_luz", global_position, -6.0, randf_range(0.95, 1.05), 3.0, a)
		"llamar":
			_asc.pedir(torre.piso_de(a.global_position.y), a)
			ESPACIO.sonar("nf_boton", global_position, -5.0, 1.0, 2.0, a)
		"pisos":
			_asc.preparar_menu()
			inc.menu_pisos(_asc)
		"radio": inc.llamar_heli(inc.yo)
		"auto": inc.salidas.subir(inc.yo, _auto)
		"mando": inc.salidas.usar_mando(_mando, inc.yo)
