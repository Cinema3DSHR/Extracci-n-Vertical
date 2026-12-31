extends "res://systems/map/c90_map.gd"
## TORRE NIGHTFALL: edificio de hasta 30 plantas armado con módulos horneados (systems/torre/modulo.gd) según un plano (plan.gd).
##  · En memoria sólo están los módulos que tenés cerca (los de tu piso y, junto a una escalera, los del piso de al lado); se DIBUJA sólo lo que se ve por las
##    puertas y los huecos (torre_visibles.gd). 30 plantas cuestan lo mismo que 4.
##  · Un módulo puede medir lo que sea y ocupar dos pisos (la galería y el subte de MERIDIANO, mundo_map.gd): la torre de siempre es el caso simple.
##  · Cada ambiente tiene su luz: prendida y apagada son dos horneados; el sombreado lee UNA textura por punto (las dos sólo mientras cambia). Sin luces del motor.
##  · Puertas vivas, ascensores y llaves de luz; el estado de cada una queda anotado en el piso aunque te vayas.
##  · Los caminos de los bots (torre_nav.gd) cubren el edificio entero sin que haya nada cargado.
## Misma interfaz que los demás mapas (build, d, start, set_focus, doors…). Sin class_name (paquete de código).

signal abrio_llave(llave: String, quien)
signal cambio_piso(k: int)
signal sin_ascensor                        ## quisiste usarlo y no anda
signal ascensor_llego(asc, van: Array)     ## llegó a un piso con esos adentro
signal cambio_luz(inst, amb: int, on: bool, quien)
signal suelto_nuevo(nodo: Node3D)        ## apareció algo en el piso: hay que darle el estilo de dibujo

const MOD := preload("res://systems/torre/modulo.gd")
const PLAN := preload("res://systems/torre/plan.gd")
const NAVT := preload("res://systems/torre/torre_nav.gd")
const PUERTA := preload("res://systems/torre/puerta.gd")
const ASC := preload("res://systems/torre/ascensor.gd")
const PASOS := preload("res://systems/audio/c90_pasos.gd")
const SANGRE := preload("res://systems/map/c90_blood.gd")
const ALTO := 3.6                        ## de piso a piso
const NUC := 6.0                         ## medio ancho del núcleo
## Por cuánto se multiplica la imagen «apagada» : sin esto se veía todo y la nocturna no servía para nada (dueño 31/12/2026). No cuesta nada: es el color que ya leía el sombreado.
const APAGADO := Vector4(0.42, 0.43, 0.49, 0.0)
const EMERGENCIA := Vector4(0.54, 0.40, 0.35, 0.0)
const NEGRO := Vector4(0.29, 0.30, 0.35, 0.0)          ## sin corriente y sin luz de emergencia (en la campaña, todo): sin visor sólo se adivinan los bultos. Los tres niveles los eligió el dueño con fotos

## Un módulo puesto en un piso.
class Inst extends RefCounted:
	var i := 0
	var mod
	var piso := 0                         ## el más bajo que ocupa…
	var alto := 1                         ## …y cuántos
	var rect := Rect2()                   ## su lugar en planta
	var tipo := ""                        ## nucleo · ala · base · azotea · sector
	var nom := ""
	var vale := -1.0                      ## qué tan rico es, 0 … 1 (−1: según la altura)
	var giro := false
	var xf := Transform3D.IDENTITY
	var inv := Transform3D.IDENTITY
	var junto := []                       ## por ambiente: los que comparten su luz (el mismo espacio, sin pared en el medio)
	var luz := PackedVector4Array()       ## por ambiente: tinte de lo apagado (rgb) y cuánto está prendida (a)
	var on := PackedByteArray()           ## llave de luz
	var falla := {}                       ## ambiente → fase: tubo que titila
	var vivas: Array = []                 ## puertas: registro que sobrevive a la carga
	var botines: Array = []               ## {t, c (mundo), r, d, i, hecho, items}
	var llaves: Array = []                ## {amb, c (mundo)}
	var esc: Array = []                   ## índices de portal del pie de cada escalera (la llegada arriba es + 2)
	var cab := -1                         ## portal de la puerta del ascensor A (−1: acá no para)
	var nodo: Node3D                      ## lo dibujado
	var choques: Node3D
	var mallas: Array = []                ## [MeshInstance3D, zona, es escalera]
	var mats: Array = []                  ## [ShaderMaterial, zona]
	var puertas: Array = []
	var extras: Array = []                ## [MeshInstance3D, ambiente]: hojas fijas que tapan lo que no está construido
	var hojas: Array = []                 ## la chapa de la salida que se levanta (systems/torre/salida.gd)
	var paso_ := 0                        ## qué falta armar
	func xf_rect(r: Rect2) -> Rect2:      ## un rectángulo del módulo, en el mundo
		var a := xf * Vector3(r.position.x, 0, r.position.y)
		var b := xf * Vector3(r.end.x, 0, r.end.y)
		return Rect2(Vector2(minf(a.x, b.x), minf(a.z, b.z)), Vector2(absf(a.x - b.x), absf(a.z - b.z)))
	func cubre(k: int) -> bool:
		return k >= piso and k < piso + alto
	func lejos(w: Vector3) -> float:      ## m en planta hasta w (0 = adentro)
		return Vector2(maxf(maxf(rect.position.x - w.x, w.x - rect.end.x), 0.0), maxf(maxf(rect.position.y - w.z, w.z - rect.end.y), 0.0)).length()
	func firme() -> bool:                 ## ¿armado, con choques y puertas?
		return choques != null and paso_ >= vivas.size() + 2

var id_mapa := "nightfall"
var variante := ""                       ## "plantas:semilla"
var tam := ""
var alcance := 240.0
var plantas := 4
var semilla := 1
var plano: Array = []
var insts: Array = []
var _pisos: Array = []                   ## piso → [Inst] (uno de dos pisos está en los dos)
var _bloque := PackedInt32Array()        ## piso → bloque: los pisos que se ven entre sí por una doble altura
var _bloques: Array = []                 ## bloque → [Inst]
var cruces: Array = []                   ## por dónde se pasa de un módulo a otro: {w, l: [[Inst, portal], …]}
var enlaces: Array = []                  ## escaleras que llegan a otro módulo: {a: el de abajo, aa: su ambiente, b, ba, p: dónde, k: piso al que llega}
var piso_calle := 1                      ## el primero con ventanas
var piso_entrada := 0                    ## por donde se entra
var nav
var ascensores: Array = []
var piso := 0                            ## el del jugador
var _montados := {}                      ## Inst → a cuántos metros
var _orden: Array = []                   ## los montados, primero los de cerca
var _cola: Array = []                    ## instancias a medio armar
var _foco_ult := Vector3(0, -999, 0)
var ciudad: Node3D
var techos: Node3D                      ## los techos de abajo, vistos desde las ventanas (mundo_map.gd)
const VIDRIOS := preload("res://systems/torre/vidrios.gd")
const VISIBLES := preload("res://systems/torre/torre_visibles.gd")
var por_puertas := true                  ## se dibuja sólo lo que se ve por las puertas y los vidrios (false: el piso entero, como antes; para medir)
var _ver := {}                           ## bloque → torre_visibles.gd
var _corte := {}                         ## bloque → lo que dio la última vez (vacío: se dibuja el bloque entero); si no cambió, no se toca nada
var _rehacer := true
var _mirado := []                        ## los bloques de la última cuenta
var vidrios
var dibujadas := 0

static func instalado() -> bool:
	return FileAccess.file_exists("res://assets/mapas/nightfall/h/indice.json")

func dir_nav() -> String:
	return "res://assets/mapas/nightfall/"

func build() -> void:
	var u := Node.new()                                  # va último: si mirara antes que la cámara se mueva, al girar rápido faltaría un pedazo por un cuadro
	u.set_script(load("res://systems/torre/ultimo.gd"))
	u.process_priority = 1000
	u.que = _recortar
	add_child(u)
	var v := variante.split(":")
	plantas = int(v[0]) if v[0] != "" else 4
	semilla = int(v[1]) if v.size() > 1 else 1
	Opt.load_opts()
	await _planear()
	_enlazar()
	nav = NAVT.new(self)
	for c in (2 if range(_pisos.size()).any(func(k): return nucleo(k) != null) else 0):      # una arena puede no tener ninguno
		var a = ASC.new()
		a.torre = self
		a.lado = -1.0 if c == 0 else 1.0
		a.name = "Ascensor_%s" % "AB"[c]
		add_child(a)
		ascensores.append(a)
	baked = instalado()
	has_bake = baked
	doors = []
	_hacer_ciudad()
	await respiro()
	vidrios = VIDRIOS.new()
	vidrios.torre = self
	add_child(vidrios)
	if _shx == null:
		_globales()
	for b in _bloques.size():                                 # los bloques grandes se estudian acá, no jugando
		if _bloques[b].size() > 3:
			_ver[b] = VISIBLES.new()
			_ver[b].armar(_bloques[b])
			await respiro()
	_focus = start
	var k0 := piso_en(start)
	if por_partes:
		enfocar(k0)
		var aca: Array = _orden.filter(func(s): return s.cubre(k0))
		if has_bake:                                           # las imágenes se leen en otro hilo mientras se arman choques, piezas y puertas
			_pedir_cerca(aca)
		while not _cola.is_empty():
			_avanzar()
			await respiro()
		var hasta := Time.get_ticks_msec() + 8000
		while has_bake and aca.any(func(s): return s.mod.leyendo()) and Time.get_ticks_msec() < hasta:
			for s in aca:
				s.mod.recibir()
			await get_tree().process_frame
	enfocar(k0, true)

## Qué va en cada lugar. La torre: un plano por semilla. (mundo_map.gd lo cambia por el de MERIDIANO.)
func _planear() -> void:
	plano = PLAN.planear(plantas, semilla)
	d = {"id": "nightfall", "niveles": {}, "pisos": [], "rampas": [], "partes": [], "sonido": "edificio", "rect": [-34, -18, 68, 36]}
	rect = Rect2(-34, -18, 68, 36)
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla * 7919 + 13
	for k in plano.size():
		_pisos.append([])
	for k in plano.size():
		for m in plano[k].mods:
			_inst(k, m[0], m[1], rng, rect if plano[k].mods.size() == 1 else (Rect2(-NUC, -13, NUC * 2.0, 26) if str(m[0]).begins_with("nucleo") else Rect2(-30.0 if m[1] else NUC, -13, 24, 26)))
			await respiro()
	start = Vector3(0, 0, -5)

## Dónde se puede aparecer al entrar.
func entradas() -> Array:
	var s: Inst = _pisos[0][0]
	var r := []
	for j in [8, 9, 10, 11]:
		if j < s.mod.nav.q.size():
			r.append(s.xf * s.mod.nav.p[s.mod.nav.q[j]])
	return r

## Dónde arranca el jugador y hacia dónde mira.
func lugar_jugador(rng: RandomNumberGenerator) -> Array:
	var l := entradas()
	var p: Vector3 = l[rng.randi() % l.size()] if not l.is_empty() else start
	return [p, Vector3(-p.x, 0, -p.z * 0.4)]

## Junta los portales que caen en el mismo lugar (por ahí se pasa de un módulo a otro), las escaleras que cambian de módulo y los pisos que se ven entre sí.
func _enlazar() -> void:
	var hay := range(_pisos.size()).filter(func(k): return not _pisos[k].is_empty())
	_k0 = hay[0]
	_k1 = hay[-1]
	var celdas := {}
	for s: Inst in insts:
		var ps: Array = s.mod.d.get("portales", [])
		for j in ps.size():
			var w: Vector3 = s.xf * Vector3(float(ps[j][0]), float(ps[j][1]), float(ps[j][2]))
			var c = null
			for dx in [0, -1, 1]:
				for dz in [0, -1, 1]:
					for q in celdas.get(Vector3i(floori(w.x / 2.0) + dx, roundi(w.y / ALTO), floori(w.z / 2.0) + dz), []):
						if c == null and Vector2(q.w.x - w.x, q.w.z - w.z).length() < 1.3 and not q.l.any(func(o): return o[0] == s):
							c = q
			if c == null:
				c = {"w": w, "l": []}
				var k := Vector3i(floori(w.x / 2.0), roundi(w.y / ALTO), floori(w.z / 2.0))
				if not celdas.has(k):
					celdas[k] = []
				celdas[k].append(c)
			c.l.append([s, j])
	for l in celdas.values():
		for c in l:
			if c.l.size() < 2:
				continue
			cruces.append(c)
			for x in c.l:
				for y in c.l:
					if x[0].piso + x[0].alto == y[0].piso and roundi(c.w.y / ALTO) == y[0].piso:
						enlaces.append({"a": x[0], "aa": x[0].mod.ambiente(x[0].inv * (c.w - Vector3(0, 0.3, 0))), "b": y[0], "ba": y[0].mod.ambiente(y[0].inv * (c.w + Vector3(0, 0.1, 0))), "p": c.w, "k": y[0].piso})
	enlaces.sort_custom(func(a, b): return a.k < b.k)
	_bloque.resize(_pisos.size())
	for k in _pisos.size():
		if k == 0 or not _pisos[k].any(func(s): return s.piso < k):
			_bloques.append([])
		_bloque[k] = _bloques.size() - 1
		for s in _pisos[k]:
			if not s in _bloques[-1]:
				_bloques[-1].append(s)

func _inst(k: int, mid: String, giro: bool, rng: RandomNumberGenerator, lugar: Rect2, centro := Vector2.ZERO, alto := 1) -> Inst:
	var s := Inst.new()
	s.i = insts.size()
	insts.append(s)
	s.mod = MOD.de(mid)
	s.piso = k
	s.alto = alto
	s.rect = lugar
	s.giro = giro
	s.nom = str(s.mod.d.nombre)
	s.xf = Transform3D(Basis(Vector3.UP, PI) if giro else Basis.IDENTITY, Vector3(centro.x, k * ALTO, centro.y))
	s.inv = s.xf.affine_inverse()
	var tipo := str(s.mod.d.modulo)
	s.tipo = tipo
	for j in range(k, k + alto):
		if tipo == "nucleo":                                   # el núcleo va primero: nucleo(k)
			_pisos[j].push_front(s)
		else:
			_pisos[j].append(s)
	s.cab = {"nucleo": 8, "base": 4, "azotea": 2}.get(tipo, -1)
	s.luz.resize(MOD.MAX_AMB)
	s.on.resize(MOD.MAX_AMB)
	for a in MOD.MAX_AMB:
		s.luz[a] = Vector4(1, 1, 1, 1)
		s.on[a] = 1
	var conllave := {}
	for q in s.mod.d.llaves:
		var am := -1
		for a in s.mod.ambientes.size():
			if s.mod.ambientes[a][6] == str(q.amb):
				am = a
				break
		if am >= 0:
			conllave[am] = true
			s.llaves.append({"amb": am, "c": s.xf * Vector3(float(q.c[0]), float(q.c[1]), float(q.c[2]))})
	for a in s.mod.ambientes.size():                         # los que son un mismo espacio (barra, pista y escenario) comparten la llave
		s.junto.append([a])
	for q in s.mod.d.get("juntos", []):
		var g: Array = s.junto[int(q[0])]
		if not int(q[1]) in g:
			g.append_array(s.junto[int(q[1])])
			for a in g:
				s.junto[a] = g
	# qué arranca a oscuras: en las alas, cuatro de cada diez; en el núcleo y la base, menos (siempre se ve por dónde ir)
	for a in conllave:
		var nom: String = s.mod.ambientes[a][6]
		var p := 0.4 if tipo == "ala" else (0.0 if nom.begins_with("Ascensor") else 0.22)
		if k == piso_entrada and nom in ["Hall", "Hall sur", "Entrada"] or nom in ["Muelle de carga", "Rampa de ingreso"]:      # por donde se entra: a la vista
			p = 0.0
		if s.junto[a].any(func(o): return float(s.mod.ambientes[o][4]) + float(s.mod.ambientes[o][5]) > 5.0):      # el corazón de un lugar enorme (el patio, el andén): prendido
			p = 0.0
		if s.junto[a].any(func(o): return o < a and conllave.has(o)):
			continue                                          # ya lo decidió otra llave del mismo espacio
		if rng.randf() < p:
			var l0 := EMERGENCIA if tipo != "ala" and rng.randf() < 0.35 else APAGADO
			for o in s.junto[a]:
				s.on[o] = 0
				s.luz[o] = l0
		elif tipo != "azotea" and rng.randf() < 0.06:
			s.falla[a] = rng.randf() * 10.0
	for q in s.mod.d.vivas:
		var r: Dictionary = q.duplicate()
		r.p = s.xf * Vector3(float(q.c[0]), float(q.get("y", 0.0)), float(q.c[1]))
		r.abierta = not r.has("llave") and rng.randf() < 0.14        # alguna quedó abierta: nunca se sabe si pasó alguien
		r.ang = 95.0 * (1.0 if rng.randf() < 0.5 else -1.0)
		r.rota = false
		s.vivas.append(r)
	for j in s.mod.d.botines.size():
		var q: Dictionary = s.mod.d.botines[j]
		s.botines.append({"i": j, "t": str(q.t), "p": s.xf * Vector3(float(q.c[0]), float(q.c[1]) + float(q.d[1]) * 0.5, float(q.c[2])), "yaw": -deg_to_rad(float(q.r)) + (PI if giro else 0.0),
			"d": q.d, "alto": bool(q.get("a", 0)), "llave": str(q.get("llave", "")), "hecho": false, "items": null, "inst": s,
			"k": s.piso + clampi(floori((float(q.c[1]) + 0.6) / ALTO), 0, s.alto - 1)})
	for f in s.mod.fosas:
		var y := s.piso * ALTO
		_fosas.append([s.xf_rect(f[0]), y + float(f[1]), y - 0.02, s.piso])
	return s

# ------------------------------------------------------------------------------------------------ dónde está cada cosa

var _k0 := 0                             ## primer y último piso con algo armado (una arena tiene uno o dos)
var _k1 := 0

func piso_de(y: float) -> int:
	return clampi(floori((y + 0.6) / ALTO), _k0, _k1)

## Lo mismo para un punto: el fondo de una pileta vacía está un metro más abajo que su piso, pero sigue siendo ese piso.
func piso_en(w: Vector3) -> int:
	for f in _fosas:
		if (f[0] as Rect2).has_point(Vector2(w.x, w.z)) and w.y > f[1] - 0.3 and w.y < f[2]:
			return clampi(f[3], _k0, _k1)
	return piso_de(w.y)
var _fosas: Array = []                   ## [Rect2, y del fondo, y del borde, piso]

func planta(k: int) -> Array:
	return _pisos[k]

## El módulo de las escaleras y los ascensores de ese piso (null: ahí no llegan).
func nucleo(k: int) -> Inst:
	var s: Inst = _pisos[k][0] if not _pisos[k].is_empty() else null
	return s if s != null and s.cab >= 0 else null

func _en(k: int, x: float, z: float) -> Inst:
	var l: Array = _pisos[k]
	if l.size() < 2:
		return null if l.is_empty() else l[0]
	var q := Vector2(x, z)
	for s: Inst in l:
		if s.rect.has_point(q):
			return s
	var mejor: Inst = null
	var md := 1e9
	for s: Inst in l:                                       # afuera de todos: el de al lado
		var e := s.lejos(Vector3(x, 0, z))
		if e < md:
			md = e
			mejor = s
	return mejor

func inst_en(w: Vector3) -> Inst:
	return _en(piso_en(w), w.x, w.z)

## ¿Una abertura en c (que mira a lo largo de x o de z) da a la calle? (de un lado no hay ningún módulo)
func da_a_la_calle(c: Vector3, en_x: bool) -> bool:
	var e := Vector2(1.2, 0) if en_x else Vector2(0, 1.2)
	for l in [1.0, -1.0]:
		var q: Vector2 = Vector2(c.x, c.z) + e * l
		if not _pisos[piso_en(c)].any(func(s): return s.rect.has_point(q)):
			return true
	return false

func local(w: Vector3) -> Array:
	var s: Inst = inst_en(w)
	return [s, s.inv * w]

func mundo(s: Inst, q: Vector3) -> Vector3:
	return s.xf * q

## Pie de la escalera e (0 = A al norte, 1 = B al sur) en el piso k. Donde no llegan las del núcleo, la escalera más a mano de ese piso.
func boca(k: int, e: int) -> Vector3:
	if not _bocas.has(k):
		var l := []
		for q in enlaces:                                    # donde llega una de abajo, o de donde sale una para arriba
			if q.k == k:
				l.append(q.p)
		for q in enlaces:
			if q.k == k + 1 and not l.any(func(p): return Vector2(p.x - q.p.x, p.z - q.p.z).length() < 1.5):
				var pie := Vector3(q.p.x, k * ALTO, q.p.z)
				l.append(nav.punto(nav.cerca(pie)) if nav.cerca(pie) >= 0 else pie)
		var pisa := l.filter(func(p): return nav.cerca(p) >= 0)      # una llegada del entrepiso del subte daba al aire: el grupo que entraba por ahí quedaba flotando toda la partida
		if pisa.is_empty():                                    # ninguna sirve: un paso cualquiera de ese piso
			for s in planta(k):
				for c in s.get_meta("cruces", []):
					pisa.append(s.xf * (s.mod.nav.p as PackedVector3Array)[c[1]])
		if not pisa.is_empty():
			l = pisa
		l.sort_custom(func(a, b): return a.z < b.z)
		if l.is_empty():
			l.append(Vector3(-2.4, k * ALTO, -11.0))
		_bocas[k] = l
	return _bocas[k][0 if e == 0 else -1]
var _bocas := {}

## [instancia, ambiente] donde está w (−1 si no hay).
func ambiente(w: Vector3) -> Array:
	var s: Inst = inst_en(w)
	return [s, s.mod.ambiente(s.inv * w)]

func nombre_amb(w: Vector3) -> String:
	var a: Array = ambiente(w)
	return str(a[0].mod.ambientes[a[1]][6]) if a[1] >= 0 else ""

## Cuánta luz hay en w: 0 = a oscuras … 1 = iluminado. (Lo que alumbra una linterna lo suma quien pregunta: luz_viva.gd y bot_humano.gd.)
func claridad(w: Vector3) -> float:
	var a: Array = ambiente(w)
	return 1.0 if a[1] < 0 else lerpf(0.18, 1.0, a[0].luz[a[1]].w)

## Color con que se tiñe lo vivo (personas, puertas, armas) en w.
func tinte(w: Vector3) -> Color:
	var a: Array = ambiente(w)
	if a[1] < 0:
		return Color.WHITE
	return tinte_de(a[0], a[1])

func tinte_de(s: Inst, a: int) -> Color:
	var l: Vector4 = s.luz[a]
	var t: Array = s.mod.tonos(a)
	var off: Color = t[1]
	return Color(off.r * l.x, off.g * l.y, off.b * l.z).lerp(t[0], l.w)

# ---- lo que preguntan los pasos, la sangre y los cuerpos

func _candidatos(x: float, z: float, y: float) -> Array:
	var k := piso_en(Vector3(x, y, z))
	var r := []
	for j in [k, k - 1]:
		if j >= 0 and j < _pisos.size():
			var s := _en(j, x, z)
			if s != null and not s in r:
				r.append(s)
	return r

## Pisos que van y vienen (el coche del tren parado en el andén): [Rect2 en planta, y].
var tablados: Array = []

func _tablado(x: float, z: float, y_ref: float) -> float:
	for t in tablados:
		if absf(t[1] - y_ref) < 1.0 and (t[0] as Rect2).has_point(Vector2(x, z)):
			return t[1]
	return -1e9

func altura(x: float, z: float, y_ref: float) -> float:
	if not tablados.is_empty() and _tablado(x, z, y_ref) > -1e8:
		return _tablado(x, z, y_ref)
	var c := _candidatos(x, z, y_ref)
	var best := -1e9
	for s in c:
		if s.mod.rampas.is_empty():
			continue
		var q: Vector3 = s.inv * Vector3(x, y_ref, z)
		for r in s.mod.rampas:
			if q.x >= r[0] and q.x <= r[2] and q.z >= r[1] and q.z <= r[3]:
				var y: float = lerpf(r[5], r[7], clampf(((q.x if r[8] else q.z) - r[4]) / (r[6] - r[4]), 0.0, 1.0))
				if absf(y - q.y) < 0.9 and absf(y + s.piso * ALTO - y_ref) < absf(best - y_ref):
					best = y + s.piso * ALTO
	if best > -1e8:
		return best
	for s in c:
		var q: Vector3 = s.inv * Vector3(x, y_ref, z)
		for f in s.mod.pisos:
			if q.x >= f[0] and q.x <= f[2] and q.z >= f[1] and q.z <= f[3] and f[4] <= q.y + 0.6 and f[4] + s.piso * ALTO > best:
				best = f[4] + s.piso * ALTO
		if best > -1e8:
			return best
	return y_ref

func superficie(w: Vector3) -> String:
	if not tablados.is_empty() and _tablado(w.x, w.z, w.y) > -1e8:
		return "metal"
	for s in _candidatos(w.x, w.z, w.y):
		var q: Vector3 = s.inv * w
		var by := -1e9
		var r := ""
		for f in s.mod.pisos:
			if q.x >= f[0] and q.x <= f[2] and q.z >= f[1] and q.z <= f[3] and f[4] <= q.y + 0.4 and f[4] > by:
				by = f[4]
				r = f[5]
		if r != "":
			return r
	return "concrete"

func escalera(x: float, z: float, y_ref: float, vz: float, vx: float) -> int:
	for s in _candidatos(x, z, y_ref):
		var q: Vector3 = s.inv * Vector3(x, y_ref, z)
		for r in s.mod.rampas:
			if q.x >= r[0] and q.x <= r[2] and q.z >= r[1] and q.z <= r[3]:
				if absf(lerpf(r[5], r[7], clampf(((q.x if r[8] else q.z) - r[4]) / (r[6] - r[4]), 0.0, 1.0)) - q.y) < 0.5:
					var dy: float = (r[7] - r[5]) / (r[6] - r[4]) * (vx if r[8] else vz)
					return 1 if dy > 0.1 else (-1 if dy < -0.1 else 0)
	return 0

func piso_bajo(p: Vector3) -> float:
	var s: Inst = inst_en(p)
	var q: Vector3 = s.inv * p
	for r in s.mod.rampas:
		if q.x >= r[0] and q.x <= r[2] and q.z >= r[1] and q.z <= r[3]:
			return NAN
	var best := NAN
	for f in s.mod.pisos:
		if q.x >= f[0] and q.x <= f[2] and q.z >= f[1] and q.z <= f[3] and f[4] <= q.y + 0.1 and (is_nan(best) or f[4] > best):
			best = f[4]
	return NAN if is_nan(best) or q.y - best > 2.6 else best + s.piso * ALTO

# ------------------------------------------------------------------------------------------------ armar y desarmar pisos

const CERCA := 40.0                      ## m: lo del mismo nivel hasta acá está armado (una planta de la torre entra entera: por dos puertas alineadas se ve de punta a punta)
const JUNTO := 13.0                      ## de otro piso, sólo lo que está junto a una escalera (o a una doble altura) que tengas cerca

## Estás en el piso k (con el foco ya puesto): arma lo de alrededor. `ya` = sin repartir en cuadros (al empezar o con las puertas del ascensor cerradas).
func enfocar(k: int, ya := false) -> void:
	piso = k
	if absf(_focus.y - k * ALTO) > ALTO:
		_focus.y = k * ALTO
	_acomodar()
	if ya:
		while not _cola.is_empty():
			_avanzar()
		if has_bake:
			var aca: Array = _orden.filter(func(s): return s.cubre(k))
			_pedir_cerca(aca)
			for s in aca:
				s.mod.recibir(true)
				_texturas(s.mod)
	_mostrar()
	cambio_piso.emit(k)

## Lo que tiene que estar armado para alguien parado en p: Inst → metros (los de otro piso cuentan más lejos).
func _deseados(p: Vector3, k: int) -> Dictionary:
	var r := {}
	var sumar := func(s: Inst, m: float, tope: float, extra: float):
		if m < tope * (1.3 if _montados.has(s) else 1.0):
			r[s] = minf(r.get(s, 1e9), m + extra)
	for s: Inst in _pisos[k]:
		sumar.call(s, s.lejos(p), CERCA, 0.0)
		if s.alto > 1 and s.lejos(p) < 12.0:                 # desde acá se ve el otro piso
			for j in range(s.piso, s.piso + s.alto):
				for o: Inst in _pisos[j]:
					sumar.call(o, o.lejos(p), JUNTO, 6.0)
	for e in enlaces:
		if e.k == k or e.k == k + 1:
			var m := Vector2(e.p.x - p.x, e.p.z - p.z).length()
			if m < (JUNTO * 1.5 if _montados.has(e.a) and _montados.has(e.b) else JUNTO):
				for o: Inst in _pisos[k + 1 if e.k == k + 1 else k - 1]:
					sumar.call(o, o.lejos(e.p), 9.0, 10.0 + m)
	for j in [k - 1, k + 1]:                                  # y lo de arriba y lo de abajo tuyo: se oye y se cruza gente
		if j >= 0 and j < _pisos.size():
			var o := _en(j, p.x, p.z)
			if o != null:
				sumar.call(o, o.lejos(p), 3.0, 14.0)
	return r

## Todo lo que está a menos de 26 m, en alta y ya (al empezar y en el ascensor).
func _pedir_cerca(l: Array) -> void:
	for s in l:
		for zid in s.mod.orden_z:
			if s.mod.lejos_zona(zid, s.inv * _focus) < 26.0:
				s.mod.pedir_zona(zid)

const TOPE_MB := 130.0                   ## imágenes en alta que se guardan a la vez: pasado esto se sueltan las que no se ven, de la más lejana a la más cercana
var mb := 0.0                            ## cuánto ocupan ahora (para medir)
## Qué imagen conviene traer y cuáles soltar: primero lo que se está viendo, después lo de alrededor.
func _turno_de_imagenes() -> void:
	var l := {}                                           # [módulo, zona] → cuán lejos (lo que se ve, antes que nada)
	for s: Inst in _montados:
		var q: Vector3 = s.inv * _focus
		var extra: float = 20.0 if s.cubre(piso) else 34.0
		for m in s.mallas:
			var k := [s.mod, m[1]]
			l[k] = minf(l.get(k, 1e9), s.mod.lejos_zona(m[1], q) + (0.0 if m[0].visible else extra))
	var pide := []
	var tiene := []
	mb = 0.0
	for k in l:
		var z: Dictionary = k[0].zonas[k[1]]
		if z.on != null or z.pedido:
			mb += z.mb
			if not z.pedido and l[k] > 20.0:
				tiene.append([l[k], k])
		elif l[k] < 44.0:
			pide.append([l[k], k])
	if mb > TOPE_MB and not tiene.is_empty():
		tiene.sort_custom(func(a, b): return a[0] > b[0])
		for x in tiene:
			if mb < TOPE_MB * 0.92:
				break
			var z: Dictionary = x[1][0].zonas[x[1][1]]
			z.on = null
			z.off = null
			mb -= z.mb
			_texturas(x[1][0])
	pide.sort_custom(func(a, b): return a[0] < b[0])
	for x in pide.slice(0, 2):
		if x[0] < 20.0 or mb < TOPE_MB * 0.85:             # lo que se ve entra siempre
			x[1][0].pedir_zona(x[1][1])

func _acomodar() -> void:
	_foco_ult = _focus
	var q := _deseados(_focus, piso)
	for s in _montados.keys():
		if not q.has(s):
			_desmontar(s)
	for s in q:
		if not _montados.has(s):
			_cola.append(s)
	_montados = q
	_orden = q.keys()
	_orden.sort_custom(func(a, b): return q[a] < q[b])
	_cola.sort_custom(func(a, b): return q[a] < q[b])

func _desmontar(s: Inst) -> void:
	_montados.erase(s)
	_cola.erase(s)
	vidrios.desmontar(s)
	for n in [s.nodo, s.choques]:
		if n != null and is_instance_valid(n):
			n.queue_free()
	for p in s.puertas:
		doors.erase(p)
		p.queue_free()
	s.nodo = null
	s.choques = null
	s.puertas = []
	s.extras = []
	s.hojas = []
	s.mallas = []
	s.mats = []
	s.paso_ = 0
	if not _montados.keys().any(func(o): return o.mod == s.mod):
		s.mod.soltar()

## Un paso de armado de la primera instancia de la cola (choques · piezas · puertas de a una).
func _avanzar() -> void:
	var s: Inst = _cola[0]
	_rehacer = true
	match s.paso_:
		0:
			s.choques = s.mod.cuerpos()
			s.choques.name = "Choques_%d" % s.i
			s.choques.transform = s.xf
			add_child(s.choques)
			_tapar(s)
		1:
			_dibujar(s)
			vidrios.montar(s)
		_:
			var j: int = s.paso_ - 2
			if j < s.vivas.size():
				var r: Dictionary = s.vivas[j]
				var p = PUERTA.new()
				add_child(p)
				p.armar(r, r.p, (0.0 if str(r.ori) == "h" else 90.0) + (180.0 if s.giro else 0.0), self)
				p.set_meta("inst", s)
				s.puertas.append(p)
				doors.append(p)
				_tenir_puerta(p)
				_ver_puerta(p, _bloque[s.piso] == _bloque[piso])
				_rehacer = true
			else:
				_cola.pop_front()
				return
	s.paso_ += 1

const LUZ := """shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D prendida : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D apagada : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 luz[32];
varying flat vec4 l;
void vertex() { l = luz[int(COLOR.r * 255.0 + 0.5) & 31]; }
void fragment() {
	vec3 c;
	if (l.w > 0.996) { c = texture(prendida, UV).rgb; }
	else if (l.w < 0.004) { c = texture(apagada, UV).rgb * l.rgb; }
	else { c = mix(texture(apagada, UV).rgb * l.rgb, texture(prendida, UV).rgb, l.w); }
	ALBEDO = c;
}"""
static var _sh: Shader

## El mismo dibujo con linternas (la imagen prendida asoma adentro del haz) o mirando por la nocturna o la térmica. Se usa sólo mientras hace falta.
const LUZ_X := """shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D prendida : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D apagada : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 luz[32];
global uniform vec4 haz_p0;
global uniform vec4 haz_d0;
global uniform vec4 haz_p1;
global uniform vec4 haz_d1;
global uniform vec4 vista_x;
varying flat vec4 l;
varying vec3 wp;
void vertex() { l = luz[int(COLOR.r * 255.0 + 0.5) & 31]; wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float haz(vec4 p, vec4 d) {
	vec3 v = wp - p.xyz;
	float r = length(v);
	float k = dot(v, d.xyz) / max(r, 0.01);
	return (smoothstep(0.925, 0.972, k) * 0.86 + smoothstep(0.80, 0.94, k) * 0.24) * clamp(1.3 - r / p.w, 0.0, 1.0) * d.w;
}
void fragment() {
	vec3 on = texture(prendida, UV).rgb;
	vec3 c = mix(texture(apagada, UV).rgb * l.rgb, on, l.w);
	float h = min(haz(haz_p0, haz_d0) + haz(haz_p1, haz_d1), 1.15);
	c = mix(c, max(on * vec3(1.16, 1.15, 1.08), c), h);
	if (vista_x.y > 0.5) {                          // sólo adentro de la lente de la mira (la única vista cuadrada): el color lo pone lente_1p.gdshader
		if (VIEWPORT_SIZE.x == VIEWPORT_SIZE.y) { c = vista_x.x < 1.5 ? mix(c, on, 0.42) : on; }
	}
	else if (vista_x.x > 0.5) {
		if (vista_x.x < 1.5) { c = mix(vec3(0.010, 0.055, 0.022), vec3(0.46, 1.0, 0.52), clamp(pow(dot(mix(c, on, 0.42), vec3(0.30, 0.59, 0.11)), 0.95) * 0.86, 0.0, 1.0)); }
		else { c = mix(vec3(0.040, 0.050, 0.085), vec3(0.27, 0.31, 0.40), dot(on, vec3(0.30, 0.59, 0.11))); }
	}
	else if (vista_x.z > 0.5) {                     // lentes de color (data/gear.json › lente): 1 amarillos · 2 ámbar · 3 azules · 4 ahumados
		float g = dot(c, vec3(0.30, 0.59, 0.11));
		if (vista_x.z < 1.5) { c = c * (1.0 + 0.75 * (1.0 - smoothstep(0.02, 0.34, g))) * vec3(1.05, 1.02, 0.84); }
		else if (vista_x.z < 2.5) { c = mix(vec3(g), c, 0.55) * vec3(1.04, 0.93, 0.76); }
		else if (vista_x.z < 3.5) { c = mix(vec3(g), c, 0.70) * vec3(0.80, 0.94, 1.12); }
		else { c *= vec3(0.86, 0.87, 0.88); }
	}
	ALBEDO = c;
}"""
static var _shx: Shader
static var _hechas := false
var vision := 0
var _en_lente := false
## Linternas prendidas: [de dónde, hacia dónde, alcance]. La primera es la del jugador; la otra, la del rival más cercano que la lleve prendida.
var haces := [[Vector3.ZERO, Vector3.FORWARD, 0.0], [Vector3.ZERO, Vector3.FORWARD, 0.0]]
var _con_x := false

func _globales() -> void:
	for n in ["haz_p0", "haz_d0", "haz_p1", "haz_d1", "vista_x"]:
		if not _hechas:                                                # una sola vez por sesión: quedan en el servidor de dibujo
			RenderingServer.global_shader_parameter_add(n, RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(0, -900, 0, 0))
	_hechas = true
	_shx = Shader.new()
	_shx.code = LUZ_X

func alumbra(k: int, p: Vector3, d: Vector3, alcance: float) -> void:
	haces[k] = [p, d, alcance]
	if alcance > 0.0 or _con_x:
		RenderingServer.global_shader_parameter_set("haz_p%d" % k, Vector4(p.x, p.y, p.z, maxf(alcance, 0.1)))
		RenderingServer.global_shader_parameter_set("haz_d%d" % k, Vector4(d.x, d.y, d.z, 1.0 if alcance > 0.0 else 0.0))
	_elegir_dibujo()

func mirar_con(v: int, lente := false) -> void:
	if v == vision and lente == _en_lente:
		return
	var antes := 0 if _en_lente else vision
	vision = v
	_en_lente = lente
	RenderingServer.global_shader_parameter_set("vista_x", Vector4(v, 1.0 if lente and v > 0 else 0.0, _lentes, 0))
	if lente:
		v = 0                                                          # las puertas y la ciudad las pinta la lente
	for q in [ciudad, techos]:
		if q == null:
			continue
		((q as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("tono", [Vector3.ONE, Vector3(0.3, 1.5, 0.45), Vector3(0.22, 0.26, 0.34)][v])
	_elegir_dibujo()
	if v != antes:
		_tenir_puertas()
var _lentes := 0
## Los lentes que lleva puestos el jugador cambian un poco cómo se ve el lugar.
func con_lentes(k: int) -> void:
	if k == _lentes:
		return
	_lentes = k
	RenderingServer.global_shader_parameter_set("vista_x", Vector4(vision, 1.0 if _en_lente and vision > 0 else 0.0, k, 0))
	_tenir_puertas()

func _tenir_puertas() -> void:
	for s in insts:
		if s.nodo != null:
			for p in s.puertas:
				_tenir_puerta(p)

## El sombreador de un sector. Las caras hechas con tools/mapas/liviano.py miran todas para afuera: no se dibuja el lado de atrás (medido en el Z2356: suma siempre). Los autos, el
## helicóptero, el tren y las puertas son modelos: se dibujan los dos lados.
static var _una_sh := {}
func _sombra(s: Inst) -> Shader:
	var b: Shader = _shx if _con_x else _sh
	if not s.mod.una_cara:
		return b
	if not _una_sh.has(b):
		var n := Shader.new()
		n.code = b.code.replace("cull_disabled", "cull_back")
		_una_sh[b] = n
	return _una_sh[b]

func _elegir_dibujo() -> void:
	var x: bool = vision > 0 or haces[0][2] > 0.0 or haces[1][2] > 0.0
	if x == _con_x:
		return
	_con_x = x
	for s in insts:
		for q in s.mats:
			q[0].shader = _sombra(s)

func _dibujar(s: Inst) -> void:
	s.nodo = Node3D.new()
	s.nodo.name = "Dibujo_%d" % s.i
	s.nodo.transform = s.xf
	add_child(s.nodo)
	if _sh == null:
		_sh = Shader.new()
		_sh.code = LUZ
	for zid in s.mod.orden_z:
		var z: Dictionary = s.mod.zonas[zid]
		var m := ShaderMaterial.new()
		m.shader = _sombra(s)
		_tex_zona(m, z)
		m.set_shader_parameter("luz", s.luz)
		var mi := MeshInstance3D.new()
		mi.mesh = z.malla
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		mi.visible = false
		s.nodo.add_child(mi)
		s.mats.append([m, zid])
		s.mallas.append([mi, zid, str(z.n).begins_with("Escalera")])
		if z.has("hoja"):
			var h := mi.duplicate() as MeshInstance3D
			h.mesh = z.hoja
			s.nodo.add_child(h)
			s.mallas.append([h, zid, false])
			s.hojas.append(h)
	_mostrar_inst(s)

# ------------------------------------------------------------------------------------------------ la ciudad, de noche, por las ventanas

const CIUDAD := """shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform sampler2D img : source_color, filter_linear, repeat_disable;
uniform vec3 tono = vec3(1.0);
void fragment() { ALBEDO = texture(img, UV).rgb * COLOR.r * tono; }"""

## Una panorámica (±45° de alto) en un cilindro de esfera alrededor de la cámara: un dibujo, sin profundidad. Desde los pisos altos se ve desde arriba.
func _hacer_ciudad() -> void:
	if not ResourceLoader.exists(dir_nav() + "h/ciudad_baja.webp"):
		return
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var co := PackedColorArray()
	var ix := PackedInt32Array()
	var filas := [[-1.45, 1.0, 0.25], [-0.95, 1.0, 0.75], [-PI * 0.25, 0.998, 1.0], [-0.4, 0.5 + 0.4 / PI * 2.0, 1.0], [0.0, 0.5, 1.0], [0.4, 0.5 - 0.4 / PI * 2.0, 1.0], [PI * 0.25, 0.002, 1.0], [1.45, 0.0, 0.8]]
	var nu := 40
	for f in filas:
		for i in nu + 1:
			var az := (float(i) / nu - 0.5) * TAU
			v.append(Vector3(sin(az) * cos(f[0]), sin(f[0]), -cos(az) * cos(f[0])) * 230.0)
			uv.append(Vector2(clampf(float(i) / nu, 0.0002, 0.9998), f[1]))
			co.append(Color(f[2], f[2], f[2]))
	for j in filas.size() - 1:
		for i in nu:
			var k := j * (nu + 1) + i
			ix.append_array(PackedInt32Array([k, k + 1, k + nu + 2, k, k + nu + 2, k + nu + 1]))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_COLOR] = co
	arr[Mesh.ARRAY_INDEX] = ix
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = CIUDAD
	m.render_priority = 100                                    # último de lo opaco: sólo pinta lo que quedó sin tapar
	var mi := MeshInstance3D.new()
	mi.name = "Ciudad"
	mi.mesh = mesh
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	mi.extra_cull_margin = 200.0
	add_child(mi)
	ciudad = mi

var _ciudad_v := ""
func _mover_ciudad() -> void:
	if ciudad == null:
		return
	ciudad.visible = piso >= piso_calle                        # en los subsuelos no hay ventanas
	var cam := get_viewport().get_camera_3d()
	if not ciudad.visible or cam == null:
		return
	ciudad.global_position = cam.global_position
	var n := "baja" if piso < 10 else "alta"
	if n != _ciudad_v:
		_ciudad_v = n
		((ciudad as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("img", load(dir_nav() + "h/ciudad_%s.webp" % n))

func _tex_zona(m: ShaderMaterial, z: Dictionary) -> void:
	m.set_shader_parameter("prendida", z.on if z.on != null else z.on_b)
	m.set_shader_parameter("apagada", z.off if z.off != null else z.off_b)

func _texturas(mod) -> void:
	for s in _montados:
		if s.mod == mod:
			for q in s.mats:
				_tex_zona(q[0], mod.zonas[q[1]])

## Todo lo armado de tu piso, a la vista; enseguida _recortar() deja sólo lo que se ve.
func _mostrar() -> void:
	dibujadas = 0
	for s in _montados:
		_mostrar_inst(s)

func _mostrar_inst(s: Inst) -> void:
	_rehacer = true
	var on: bool = _bloque[s.piso] == _bloque[piso]
	for q in s.mallas:
		q[0].visible = on
		dibujadas += int(on)
	vidrios.ver(s, on)
	for p in s.puertas:
		_ver_puerta(p, on)

## Último de todos en el cuadro, con la cámara ya en su lugar: deja prendidas sólo las piezas, las hojas y los vidrios que se ven desde ahí.
func _recortar() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or _montados.is_empty():
		return
	var cerca_ := [_bloque[piso]]
	for j in [piso + 1, piso - 1]:                        # los huecos de tu piso y, de a uno por cuadro, los de al lado: al llegar ya están
		if j >= 0 and j < _pisos.size() and not _bloque[j] in cerca_:
			cerca_.append(_bloque[j])
	for b in cerca_:
		if not _ver.has(b):
			_ver[b] = VISIBLES.new()
			_ver[b].armar(_bloques[b])
			_mirado = []
			break
	if por_puertas and not _rehacer and _mirado == cerca_ and not cerca_.any(func(b): return _ver.has(b) and _ver[b].cambio(cam)):
		return
	_mirado = cerca_
	var ven := {}                                         # bloque → torre_visibles.gd que tiene algo a la vista
	if por_puertas:
		var tam_ := get_viewport().get_visible_rect().size
		for b in cerca_:
			if _ver.has(b) and _ver[b].mirar(cam, tam_):
				ven[b] = _ver[b]
		for _v in 2 if not ven.is_empty() else 0:         # por el hueco de una escalera se ve el otro piso
			for e in enlaces:
				if absi(e.k - piso) > 2 or not _montados.has(e.a) or not _montados.has(e.b):
					continue
				var a: int = _bloque[e.a.piso]
				var b: int = _bloque[e.b.piso]
				if not _ver.has(a) or not _ver.has(b) or not a in cerca_ or not b in cerca_ or e.aa < 0 or e.ba < 0:
					continue
				var va: bool = ven.has(a) and _ver[a].ambiente(e.a, e.aa)
				if va == (ven.has(b) and _ver[b].ambiente(e.b, e.ba)):
					continue
				if va:
					_ver[b].desde(e.b, e.ba)
					ven[b] = _ver[b]
				else:
					_ver[a].desde(e.a, e.aa)
					ven[a] = _ver[a]
	if not _rehacer and ven.size() == _corte.size() and ven.keys().all(func(b): return _corte.has(b) and _corte[b] == ven[b].ve):
		return
	_rehacer = false
	_corte = {}
	for b in ven:
		_corte[b] = ven[b].ve.duplicate()
	for a in get_tree().get_nodes_in_group("enemies") if not ven.is_empty() else []:          # el que estaba tapado de cerca (c90_game._update_vision) aparece en este mismo cuadro
		if a.get_meta("tapado", false) and puede_verse(a.global_position):
			a.visible = true
			a.set_meta("tapado", false)
	dibujadas = 0
	for s: Inst in _montados:
		var b: int = _bloque[s.piso]
		var v = ven.get(b)
		var todo: bool = b == _bloque[piso] and (ven.is_empty() or s.mod.id == "azotea")      # la azotea es un solo espacio al aire libre (12 piezas): entera
		var algo := false
		for q in s.mallas:
			var m: MeshInstance3D = q[0]
			var on: bool = todo or (v != null and v.pieza(s, q[1], s.mod.zonas[q[1]].ambs))
			algo = algo or on
			dibujadas += int(on)
			if m.visible != on:
				m.visible = on
		vidrios.ver(s, algo)
		for p in s.puertas:
			_ver_puerta(p, todo or (v != null and v.puerta(p.reg)))
		for q in s.extras:
			q[0].visible = todo or (v != null and v.ambiente(s, q[1]))

## ¿Puede verse desde la cámara lo que está en p? (falso sólo si está en un ambiente que no se alcanza a ver por ningún vano)
func puede_verse(p: Vector3) -> bool:
	if _corte.is_empty():
		return true
	var b: int = _bloque[piso_en(p)]
	return _corte.has(b) and _ver[b].punto(p, 1.0)

func _ver_puerta(p, on: bool) -> void:
	on = on and not p.destroyed
	if p.visible != on:
		p.visible = on
	if p.hinge.visible != on:
		p.hinge.visible = on

func set_focus(p: Vector3) -> void:
	_focus = p
	var k := piso_en(p)
	if k != piso:
		enfocar(k)
	elif Vector2(p.x - _foco_ult.x, p.z - _foco_ult.z).length_squared() > 2.0:
		_acomodar()

## Lo que falte construir alrededor se cierra (mundo_map.gd).
func _tapar(_s: Inst) -> void:
	pass


# ------------------------------------------------------------------------------------------------ luces

## Prende o apaga un ambiente.
func llave_luz(s: Inst, a: int, quien = null) -> void:
	var on := 0 if s.on[a] == 1 else 1
	for q in ([s, gemelos[s]] if gemelos.has(s) and s.junto[a].has(0) else [s]):
		for o in (s.junto[a] if q == s else q.junto[0]):
			q.on[o] = on
			q.falla.erase(o)
			if apagon <= 0.0:                              # sin corriente la llave se mueve igual, pero no pasa nada hasta que vuelva
				_cambian[[q.i, o]] = 0.0
	cambio_luz.emit(s, a, s.on[a] == 1, quien)

var gemelos := {}                        ## Inst → la otra mitad del mismo espacio (los dos lados del patio de la galería): el ambiente 0 de las dos comparte la luz
var _cambian := {}                       ## [instancia, ambiente] → segundos desde el cambio
var _t_falla := 0.0

func _luces(dt: float) -> void:
	for k in _cambian.keys():
		var s: Inst = insts[k[0]]
		var t: float = _cambian[k] + dt
		_cambian[k] = t
		var on: bool = s.on[k[1]] == 1
		var w: float
		if on:                                             # tubos: dos amagues y prende
			w = 1.0 if t > 0.42 else (0.75 if t < 0.05 or (t > 0.16 and t < 0.24) else 0.0)
		else:
			w = clampf(1.0 - t / 0.10, 0.0, 1.0)
		_poner_luz(s, k[1], w)
		if t > 0.5:
			_cambian.erase(k)
	if apagon > 0.0:
		apagon -= dt
		if apagon <= 0.0:
			_volvio_la_luz()
		return
	_t_falla += dt
	if _t_falla < 0.05:
		return
	_t_falla = 0.0
	var ahora := Time.get_ticks_msec() * 0.001
	for s in _montados:                                    # tubos que fallan: sólo en lo armado
		for a in s.falla:
			var f: float = fposmod(ahora + s.falla[a], 6.5)
			var w := 0.0 if (f > 0.0 and f < 0.07) or (f > 0.18 and f < 0.30) or (f > 0.42 and f < 0.47) else 1.0
			if s.luz[a].w != w:
				_poner_luz(s, a, w)

func _poner_luz(s: Inst, a: int, w: float) -> void:
	var l: Vector4 = s.luz[a]
	s.luz[a] = Vector4(l.x, l.y, l.z, w)
	_repintar(s)

## Una puerta está entre dos ambientes: cada cara lleva la luz del suyo.
func _tenir_puerta(p) -> void:
	var n := Vector3.BACK if str(p.reg.ori) == "h" else Vector3.RIGHT
	var c: Vector3 = p.reg.p + Vector3.UP
	var x := Color(0.19, 0.50, 0.23) if vision == 1 else Color(0.20, 0.23, 0.30)
	var toda := vision > 0 and not _en_lente
	p.tenir(x if toda else _luz_puerta(c + n * 0.5), x if toda else _luz_puerta(c - n * 0.5), n)

## Con la luz apagada, el tono del ambiente está pensado para que se vea la gente; una hoja blanca con esa claridad parecía iluminada en un cuarto oscuro.
func _luz_puerta(w: Vector3) -> Color:
	var a: Array = ambiente(w)
	if a[1] < 0:
		return Color.WHITE
	var c := _de_puerta(tinte_de(a[0], a[1]))
	var k := lerpf(0.30, 1.0, a[0].luz[a[1]].w)
	return Color(c.r * k, c.g * k, c.b * k)

## El tono de un ambiente trae el color de sus paredes; una hoja blanca en un cuarto rojo recibe luz casi blanca: se le saca la mitad del color.
static func _de_puerta(c: Color) -> Color:
	var g := c.get_luminance()
	return Color(lerpf(c.r, g, 0.55), lerpf(c.g, g, 0.55), lerpf(c.b, g, 0.55))

# ------------------------------------------------------------------------------------------------ cuadro a cuadro

func _process(dt: float) -> void:
	if not _cola.is_empty():                               # armado repartido: como mucho 2 ms por cuadro
		var t0 := Time.get_ticks_usec()
		while not _cola.is_empty() and Time.get_ticks_usec() - t0 < 2000:
			_avanzar()
		if _cola.is_empty():
			_mostrar()
	_luces(dt)
	_mover_ciudad()
	if not has_bake:
		return
	_t += dt
	for s in _orden:
		if not s.mod.recibir().is_empty():
			_texturas(s.mod)
			return                                             # una textura por cuadro
	if _t > 0.12:
		_t = 0.0
		_turno_de_imagenes()

## ¿Está armado ese piso (con choques)? Sólo donde está armado pueden moverse cuerpos de verdad.
func listo(k: int) -> bool:
	return _pisos[k].all(func(s): return _montados.has(s) and s.firme())

func listo_en(w: Vector3) -> bool:
	var s := inst_en(w)
	return s != null and _montados.has(s) and s.firme()

## Pisos (losas) que hay entre dos alturas: por la doble altura de un mismo módulo no hay ninguna.
func losas(a: Vector3, b: Vector3) -> int:
	var ka := piso_en(a)
	var kb := piso_en(b)
	if ka == kb:
		return 0
	var s := _en(ka, a.x, a.z)
	return 0 if s != null and s.alto > 1 and s == _en(kb, b.x, b.z) else absi(ka - kb)

## Cómo se llama donde está w: el piso en la torre, el sector en la base.
func nombre_piso(w: Vector3) -> String:
	return str(plano[piso_en(w)].n)

## Lo mismo, corto, para una pista: «Piso 7».
func etiqueta(_s: Inst, k: int) -> String:
	return "Piso %d" % k

## En qué piso ya anda un grupo cuando arranca la partida.
func piso_al_azar(rng: RandomNumberGenerator) -> int:
	return rng.randi_range(1, maxi(int(plantas * 0.75), 1))

var contrato: Array = []                 ## el del mapa, si no depende de las plantas (como PLAN.CONTRATOS)

## ¿Hay línea de vista entre dos puntos? Con el piso armado, un rayo; si no hay nada cargado, alcanza con estar en el mismo ambiente.
func linea(a: Vector3, b: Vector3) -> bool:
	var ka := piso_de(a.y - 0.8)
	var kb := piso_de(b.y - 0.8)
	if absi(ka - kb) > 1:
		return false
	if listo_en(a - Vector3(0, 0.8, 0)) and listo_en(b - Vector3(0, 0.8, 0)):
		return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1 | 16)).is_empty()
	if ka != kb:
		return false
	var x: Array = ambiente(a - Vector3(0, 0.8, 0))
	var y: Array = ambiente(b - Vector3(0, 0.8, 0))
	return x[0] == y[0] and x[1] == y[1] and x[1] >= 0

## Puerta (registro del piso) cerrada a menos de `r` metros de w, o null. Sirve aunque el piso no esté armado.
func puerta_cerrada(w: Vector3, r := 1.1) -> Variant:
	var k := piso_en(w)
	for s in _pisos[k]:
		for v in s.vivas:
			if not v.abierta and not v.rota and Vector2(v.p.x - w.x, v.p.z - w.z).length() < r:
				return v
	return null

## ¿Ir de `a` a `b` atraviesa el vano de esa puerta? (en planta)
func cruza_puerta(a: Vector3, b: Vector3, v: Dictionary) -> bool:
	var e := 2 if str(v.ori) == "h" else 0                      # el eje que la atraviesa
	var u: float = a[e] - v.p[e]
	var w: float = b[e] - v.p[e]
	if u * w > 0.0 or is_equal_approx(u, w):
		return false
	return absf(lerpf(a[2 - e], b[2 - e], u / (u - w)) - v.p[2 - e]) < float(v.w) * 0.5

## El nodo de esa puerta, si su piso está armado.
func nodo_puerta(reg: Dictionary) -> Node:
	for p in doors:
		if is_instance_valid(p) and is_same(p.reg, reg):
			return p
	return null

## APAGÓN general: todo a luz de emergencia durante `seg` segundos.
var apagon := 0.0
signal corte(on: bool)
func cortar_luz(seg: float, negro := false) -> void:
	apagon = seg
	for s in insts:
		for a in s.mod.ambientes.size():
			if not s.mod.ambientes[a][7]:
				var l: Vector4 = s.luz[a]
				if not s.has_meta("antes"):
					s.set_meta("antes", s.luz.duplicate())
				var e := NEGRO if negro or s.mod.d.modulo == "ala" and (s.i + a) % 3 != 0 else EMERGENCIA
				s.luz[a] = Vector4(e.x, e.y, e.z, 0.0)
		_repintar(s)
	corte.emit(true)

## Media torre a oscuras desde el arranque (el día APAGÓN): son las mismas llaves de siempre, se pueden prender.
func a_media_luz(parte: float, rng: RandomNumberGenerator) -> void:
	for s in insts:
		for q in s.llaves:
			var nom: String = s.mod.ambientes[q.amb][6]
			if s.piso >= piso_calle and s.on[q.amb] == 1 and not nom.begins_with("Ascensor") and not s.junto[q.amb].any(func(o): return o < q.amb) and rng.randf() < parte:
				for a in s.junto[q.amb]:
					s.on[a] = 0
					s.luz[a] = APAGADO
		_repintar(s)

func _volvio_la_luz() -> void:
	apagon = 0.0
	for s in insts:
		if s.has_meta("antes"):
			s.luz = s.get_meta("antes")
			s.remove_meta("antes")
			for a in s.mod.ambientes.size():               # las llaves que se tocaron durante el corte valen
				if s.luz[a].w != float(s.on[a]):
					s.luz[a] = Vector4(s.luz[a].x, s.luz[a].y, s.luz[a].z, float(s.on[a]))
			_repintar(s)
	corte.emit(false)

func _repintar(s: Inst) -> void:
	for q in s.mats:
		q[0].set_shader_parameter("luz", s.luz)
	for p in s.puertas:
		_tenir_puerta(p)
	_tenir_extras(s)

func _tenir_extras(s: Inst) -> void:
	for q in s.extras:
		if q[1] >= 0 and q[0].material_override is ShaderMaterial:
			q[0].material_override.set_shader_parameter("luz", _de_puerta(tinte_de(s, q[1])))

func transparentes() -> Array[RID]:
	return []

## Lo pone el modo de juego: ¿ese actor lleva la tarjeta?
var quien_tiene := Callable()
func tiene_llave(a, llave: String) -> bool:
	return quien_tiene.is_valid() and quien_tiene.call(a, llave)

func _exit_tree() -> void:
	PASOS.torre = null
	SANGRE.torre = null
	MOD.soltar_todos()
