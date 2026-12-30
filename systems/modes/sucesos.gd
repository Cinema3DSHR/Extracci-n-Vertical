extends RefCounted
## LO QUE PASA en una incursión (dueño 24/12/2026: «la tentación de seguir explorando cuando ya llevás objetos valiosos encima… eventos aleatorios»). Nunca dos iguales:
##  · VALIJA: aparece plata en un piso y lo saben todos (los rivales codiciosos van a buscarla; abrirla lleva unos segundos y hace ruido).
##  · ALARMA: suena donde alguien abrió la bóveda o el búnker, o porque sí en otro piso. Atrae gente. También sirve de distracción.
##  · ASCENSOR fuera de servicio un rato: hay que ir por la escalera.
##  · CORTES de luz (torre_map.cortar_luz).
##  · LA VOZ SE CORRE: cuanto más vale lo que llevás, más seguido alguien sabe por dónde andás. A oscuras, agachado y en silencio, te pierden.
##  · Teléfonos que suenan y crujidos: tensión, y a veces alguien va a ver.
## Qué abunda y cuánto lo decide el día (dia.gd). Lo mueve incursion.gd. Sin class_name (paquete de código).

const ESPACIO := preload("res://systems/audio/espacio.gd")
const EQUIPO := preload("res://systems/actor/equipo.gd")
const VOZ := [2500.0, 6000.0, 12000.0]        ## valor encima (× el contrato) en que sube el riesgo
const SE_OLVIDA := 150.0                      ## s que dura el dato de dónde te vieron o te oyeron por última vez
const CADA := [48.0, 34.0, 24.0]              ## s entre soplos en cada escalón

var m                                         ## incursion.gd
var dia := {}
var rng := RandomNumberGenerator.new()
var agenda: Array = []                        ## [[s, qué], …] ordenada
var valijas: Array = []                       ## contenedores (botin.sueltos)
var alarmas: Array = []                       ## {p, hasta, t, o, quien}
var riesgo := 0                               ## 0 … 3
var _soplo := 0.0
var _tel := {}
var _amb_t := 25.0
var _avisado := 0

func _init(inc, d: Dictionary, semilla: int) -> void:
	m = inc
	dia = d
	rng.seed = semilla
	var s: float = m.dura
	var n: int = maxi(int(dia.valijas), 1 if m.torre.plantas < 6 else 2)
	for i in n:
		agenda.append([s * lerpf(0.13, 0.66, (i + rng.randf_range(0.1, 0.9)) / n), "valija"])
	for i in int(dia.cortes):
		agenda.append([s * lerpf(0.24, 0.70, (i + rng.randf_range(0.1, 0.9)) / maxf(dia.cortes, 1.0)), "corte"])
	if float(dia.ascensor) > 0.0:
		agenda.append([6.0, "ascensor_dia"])
	elif rng.randf() < 0.45:
		agenda.append([s * rng.randf_range(0.25, 0.7), "ascensor"])
	if rng.randf() < 0.45:
		agenda.append([s * rng.randf_range(0.2, 0.75), "alarma"])
	agenda.sort_custom(func(a, b): return a[0] < b[0])
	_tel_en(rng.randf_range(50.0, 120.0))

func tic(dt: float) -> void:
	while not agenda.is_empty() and m.transcurrido > float(agenda[0][0]):
		_pasa(str(agenda.pop_front()[1]))
	_alarmas(dt)
	_la_voz(dt)
	_ambiente(dt)

func _pasa(q: String) -> void:
	match q:
		"valija": valija()
		"corte":
			m.torre.cortar_luz(rng.randf_range(35.0, 60.0))
			Sfx.play_ui("nf_corte", -2.0)
		"ascensor", "ascensor_dia":
			var seg: float = m.dura * float(dia.ascensor) if q == "ascensor_dia" else rng.randf_range(70.0, 130.0)
			for a in m.torre.ascensores:
				a.clausurar(seg)
			m.aviso.emit("ASCENSORES FUERA DE SERVICIO", Color(1.0, 0.75, 0.35))
		"alarma":
			var k := _piso_lejos(1)
			var p := _lugar(k)
			alarma(p, 24.0, null)
			m.aviso.emit("ALARMA EN EL PISO %d" % k, Color(1.0, 0.45, 0.35))

func _piso_lejos(minimo: int) -> int:
	var yo: int = m.torre.piso_en(m.yo.pos())
	var l := range(1, m.torre.plantas + 1).filter(func(k): return absi(k - yo) >= minimo and absi(k - yo) <= 9)
	if m.director.barrio >= 0 and rng.randf() < 0.6:                # donde hay más gente también cae más plata
		var cal := l.filter(func(k): return m.director.caliente(k))
		l = cal if not cal.is_empty() else l
	return l[rng.randi() % l.size()] if not l.is_empty() else clampi(yo + 1, 1, m.torre.plantas)

## Un lugar caminable frente a un mueble cualquiera de ese piso, fuera de los cuartos con tarjeta.
func _lugar(k: int) -> Vector3:
	var l := []
	for s in m.torre.planta(k):
		for c in s.botines:
			if not m.botin.en_llave(c):
				l.append(c)
	return m.botin.frente(l[rng.randi() % l.size()]) if not l.is_empty() else m.torre.boca(k, 0)

# ------------------------------------------------------------------------------------------------ valija

func valija() -> void:
	var k := _piso_lejos(1)
	var p := _lugar(k)
	var x: float = m.mult * float(dia.mult) * (0.75 + 0.5 * float(k) / m.torre.plantas)
	var it := [["cash", clampi(roundi(rng.randf_range(4.0, 8.0) * x), 3, 20)]]
	var extra := [["oro_monedas", 3], ["oro_lingote", 1], ["joyas", 1], ["reloj", 2], ["documentos", 2], ["PIEZA", 1], ["billetera", 1], ["maletin", 1]]
	extra.shuffle()
	for q in extra.slice(0, 1 + int(rng.randf() < 0.35 * x)):
		if q[0] == "PIEZA":
			m.botin._sumar(it, "PIEZA", 1, 1.0)
		else:
			it.append([q[0], q[1]])
	var c: Dictionary = m.botin.cuerpo(p, "", it)
	c.t = "entrega"
	c.d = [0.5, 0.4, 0.4]
	c.p = p + Vector3(0, 0.15, 0)
	var n := Node3D.new()
	m.torre.add_child(n)
	n.global_position = p
	n.rotation.y = rng.randf() * TAU
	var o = EQUIPO.objeto("maletin")
	if o != null:
		var b: AABB = o.mesh.get_aabb()
		o.position = -Vector3(b.get_center().x, b.position.y, b.get_center().z)
		n.add_child(o)
	c.nodo = n
	n.visible = k == m.torre.piso
	valijas.append(c)
	m.torre.suelto_nuevo.emit(n)
	var am: String = m.torre.nombre_amb(p)
	c.donde = "PISO %d%s" % [k, ("  ·  " + am.to_upper()) if am != "" else ""]
	m.aviso.emit("VALIJA CON DINERO: %s" % c.donde, Color(1.0, 0.8, 0.3))
	m.conocidas["valija %d" % valijas.size()] = str(c.donde).capitalize()
	for b in m.gente:                                            # ¿quién la va a buscar? los codiciosos que están cerca
		if b != m.yo and b.vivo and not b.afuera and rng.randf() < 0.12 + b.q.codicia * 0.5 - absi(b.piso() - k) * 0.06:
			b.set_meta("valija", c)

## La valija que ese rival decidió ir a buscar, o null.
func quiere(b) -> Variant:
	if not b.has_meta("valija"):
		return null
	var c = b.get_meta("valija")
	if c.hecho or (c.get("quien") != null and c.quien != b and c.quien.vivo):
		b.remove_meta("valija")
		return null
	return c

func cerradas(k: int) -> Array:
	return valijas.filter(func(c): return not c.hecho and c.k == k)

# ------------------------------------------------------------------------------------------------ alarma

func alarma(p: Vector3, seg: float, quien) -> void:
	alarmas.append({"p": p + Vector3(0, 2.2, 0), "hasta": m.transcurrido + seg, "t": 0.0, "o": 0.0, "quien": quien})

func _alarmas(dt: float) -> void:
	for a in alarmas:
		a.t -= dt
		a.o -= dt
		if a.t <= 0.0:
			a.t = 1.0
			if absf(a.p.y - m.yo.pos().y) < 8.0:
				ESPACIO.sonar("nf_alarma", a.p, 1.0)
		if a.o <= 0.0:
			a.o = 5.0
			m._ruido(a.p - Vector3(0, 1.4, 0), 27.0, a.quien)
	alarmas = alarmas.filter(func(a): return m.transcurrido < a.hasta)

# ------------------------------------------------------------------------------------------------ la voz se corre

func _la_voz(dt: float) -> void:
	_soplo -= dt
	if _soplo > 0.0 or not m.yo.vivo:
		return
	var v: float = m.valor_llevado() / (m.mult * float(dia.voz))
	riesgo = 0
	for q in VOZ:
		riesgo += int(v >= q)
	if riesgo > _avisado:
		_avisado = riesgo
		m.aviso.emit(["", "LLEVÁS BASTANTE: YA SE CORRE LA VOZ", "TODOS SABEN LO QUE LLEVÁS", "SOS EL PREMIO DE LA NOCHE"][riesgo], Color(1.0, 0.6, 0.35))
	if riesgo == 0:
		_soplo = 3.0
		return
	_soplo = CADA[riesgo - 1] * rng.randf_range(0.8, 1.3)
	var d: Vector3 = m.director.donde_te_notaron(SE_OLVIDA)
	if d == Vector3.INF:
		return                                                    # hace rato que nadie te ve ni te oye: no saben por dónde andás
	var l := []
	for b in m.gente:
		if b != m.yo and b.vivo and not b.afuera and absi(b.piso() - m.torre.piso_en(d)) <= 1 + riesgo:
			l.append([b.pos().distance_to(d) * (1.6 - b.q.caza), b])
	l.sort_custom(func(x, y): return x[0] < y[0])
	for i in mini(l.size(), 2 if riesgo == 3 else 1):
		var b = l[i][1]
		if rng.randf() < 0.25 + b.q.caza * 0.6 + riesgo * 0.08:
			b.soplo(d + Vector3(rng.randf_range(-6, 6), 0, rng.randf_range(-6, 6)))

# ------------------------------------------------------------------------------------------------ tensión

func _tel_en(s: float) -> void:
	_tel = {"en": s, "veces": 0}

func _ambiente(dt: float) -> void:
	var y: Vector3 = m.yo.pos()
	_tel.en -= dt
	if _tel.en <= 0.0:
		if int(_tel.veces) == 0:
			var l := []
			for s in m.torre.planta(m.torre.piso_en(y)):
				for c in s.botines:
					if c.t in ["escritorio", "computadora", "comoda"] and (c.p as Vector3).distance_to(y) > 6.0 and (c.p as Vector3).distance_to(y) < 22.0:
						l.append(c.p)
			if l.is_empty():
				_tel_en(30.0)
				return
			_tel.p = l[rng.randi() % l.size()] + Vector3(0, 0.4, 0)
		_tel.veces += 1
		ESPACIO.sonar("nf_telefono", _tel.p, -3.0)
		if int(_tel.veces) == 2:
			for b in m.gente:
				if b != m.yo and b.vivo and not b.afuera:
					b.oir_de(_tel.p, 11.0, null)
		_tel.en = 3.2
		if int(_tel.veces) >= 5:
			_tel_en(rng.randf_range(110.0, 260.0))
	_amb_t -= dt
	if _amb_t <= 0.0:
		_amb_t = rng.randf_range(28.0, 75.0)
		ESPACIO.sonar("nf_crujido", y + Vector3(rng.randf_range(-9, 9), 3.0, rng.randf_range(-9, 9)), rng.randf_range(-10.0, -5.0), rng.randf_range(0.85, 1.05))
