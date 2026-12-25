extends "res://systems/map/c90_map.gd"
## TORRE NIGHTFALL: edificio de hasta 30 plantas armado con módulos horneados (systems/torre/modulo.gd) según un plano (plan.gd).
##  · En memoria sólo están los módulos de tu piso, el de arriba y el de abajo; se DIBUJA sólo tu piso (y la escalera que estés usando). 30 plantas cuestan
##    lo mismo que 4.
##  · Cada ambiente tiene su luz: prendida y apagada son dos horneados; el sombreado lee UNA textura por punto (las dos sólo mientras cambia). Sin luces del motor.
##  · Puertas vivas, ascensores y llaves de luz; el estado de cada una queda anotado en el piso aunque te vayas.
##  · Los caminos de los bots (torre_nav.gd) cubren el edificio entero sin que haya nada cargado.
## Misma interfaz que los demás mapas (build, d, start, set_focus, doors…). Sin class_name (paquete de código).

signal abrio_llave(llave: String, quien)
signal cambio_piso(k: int)
signal sin_ascensor                        ## quisiste usarlo y no anda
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
const APAGADO := Vector4(1.0, 1.0, 1.0, 0.0)
const EMERGENCIA := Vector4(1.30, 0.93, 0.80, 0.0)

## Un módulo puesto en un piso.
class Inst extends RefCounted:
	var i := 0
	var mod
	var piso := 0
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
	var cab := 0                          ## portal de la puerta del ascensor A
	var nodo: Node3D                      ## lo dibujado
	var choques: Node3D
	var mallas: Array = []                ## [MeshInstance3D, zona, es escalera]
	var mats: Array = []                  ## [ShaderMaterial, zona]
	var puertas: Array = []
	var paso_ := 0                        ## qué falta armar
	func paso(ala, h: int) -> int:        ## portal del núcleo que da al ala por z = −6,5 (h 0) o +6,5 (h 1)
		return (0 if ala.giro else 2) + h
	func union_de(h: int) -> int:
		return 1 - h if giro else h

var id_mapa := "nightfall"
var variante := ""                       ## "plantas:semilla"
var tam := ""
var alcance := 240.0
var plantas := 4
var semilla := 1
var plano: Array = []
var insts: Array = []
var _pisos: Array = []                   ## piso → [Inst]
var nav
var ascensores: Array = []
var piso := 0                            ## el del jugador
var _montados := {}
var _cola: Array = []                    ## instancias a medio armar
var _escalera := false
var ciudad: Node3D
const VIDRIOS := preload("res://systems/torre/vidrios.gd")
const VISIBLES := preload("res://systems/torre/torre_visibles.gd")
var por_puertas := true                  ## se dibuja sólo lo que se ve por las puertas y los vidrios (false: el piso entero, como antes; para medir)
var _ver := {}                           ## piso → torre_visibles.gd
var _corte = null                        ## el torre_visibles que está recortando ahora (null: se dibuja el piso entero)
var _corte_ve := PackedByteArray()       ## lo que dio la última vez: si no cambió, no se toca nada
var _rehacer := true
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
	plano = PLAN.planear(plantas, semilla)
	d = {"id": "nightfall", "niveles": {}, "pisos": [], "rampas": [], "partes": [], "sonido": "edificio", "rect": [-34, -18, 68, 36]}
	rect = Rect2(-34, -18, 68, 36)
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla * 7919 + 13
	for k in plano.size():
		var l := []
		for m in plano[k].mods:
			l.append(_inst(k, m[0], m[1], rng))
			await respiro()
		_pisos.append(l)
	nav = NAVT.new(self)
	start = Vector3(0, 0, -5)
	for c in 2:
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
	if por_partes:
		enfocar(0)
		if has_bake:                                           # las imágenes se leen en otro hilo mientras se arman choques, piezas y puertas
			for s in _pisos[0]:
				s.mod.pedir(99)
		while not _cola.is_empty():
			_avanzar()
			await respiro()
		var hasta := Time.get_ticks_msec() + 8000
		while has_bake and _pisos[0].any(func(s): return s.mod.leyendo()) and Time.get_ticks_msec() < hasta:
			for s in _pisos[0]:
				s.mod.recibir()
			await get_tree().process_frame
	enfocar(0, true)

func _inst(k: int, mid: String, giro: bool, rng: RandomNumberGenerator) -> Inst:
	var s := Inst.new()
	s.i = insts.size()
	insts.append(s)
	s.mod = MOD.de(mid)
	s.piso = k
	s.giro = giro
	s.xf = Transform3D(Basis(Vector3.UP, PI) if giro else Basis.IDENTITY, Vector3(0, k * ALTO, 0))
	s.inv = s.xf.affine_inverse()
	var tipo := str(s.mod.d.modulo)
	s.esc = [4, 5] if tipo == "nucleo" else [0, 1]
	s.cab = 8 if tipo == "nucleo" else (4 if tipo == "base" else 2)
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
		if k == 0 and nom in ["Hall", "Hall sur"] or nom in ["Muelle de carga", "Rampa de ingreso"]:      # por donde se entra: a la vista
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
		r.p = s.xf * Vector3(float(q.c[0]), 0.0, float(q.c[1]))
		r.abierta = not r.has("llave") and rng.randf() < 0.14        # alguna quedó abierta: nunca se sabe si pasó alguien
		r.ang = 95.0 * (1.0 if rng.randf() < 0.5 else -1.0)
		r.rota = false
		s.vivas.append(r)
	for j in s.mod.d.botines.size():
		var q: Dictionary = s.mod.d.botines[j]
		s.botines.append({"i": j, "t": str(q.t), "p": s.xf * Vector3(float(q.c[0]), float(q.c[1]) + float(q.d[1]) * 0.5, float(q.c[2])), "yaw": -deg_to_rad(float(q.r)) + (PI if giro else 0.0),
			"d": q.d, "alto": bool(q.get("a", 0)), "llave": str(q.get("llave", "")), "hecho": false, "items": null, "inst": s})
	return s

# ------------------------------------------------------------------------------------------------ dónde está cada cosa

func piso_de(y: float) -> int:
	return clampi(floori((y + 0.6) / ALTO), 0, _pisos.size() - 1)

func planta(k: int) -> Array:
	return _pisos[k]

func nucleo(k: int) -> Inst:
	return _pisos[k][0]

func inst_en(w: Vector3) -> Inst:
	var l: Array = _pisos[piso_de(w.y)]
	if l.size() == 1:
		return l[0]
	return l[0] if absf(w.x) <= NUC else (l[1] if w.x < 0.0 else l[2])

func local(w: Vector3) -> Array:
	var s: Inst = inst_en(w)
	return [s, s.inv * w]

func mundo(s: Inst, q: Vector3) -> Vector3:
	return s.xf * q

## Pie de la escalera e (0 = A al norte, 1 = B al sur) en el piso k.
func boca(k: int, e: int) -> Vector3:
	return Vector3(-2.4 if e == 0 else 2.4, k * ALTO, -11.0 if e == 0 else 11.0)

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
	var k := piso_de(y)
	var r := []
	for j in [k, k - 1]:
		if j >= 0 and j < _pisos.size():
			var l: Array = _pisos[j]
			r.append(l[0] if l.size() == 1 or absf(x) <= NUC else (l[1] if x < 0.0 else l[2]))
	return r

func altura(x: float, z: float, y_ref: float) -> float:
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

## Deja listos el piso k y sus vecinos. `ya` = sin repartir en cuadros (al empezar o con las puertas del ascensor cerradas).
func enfocar(k: int, ya := false) -> void:
	piso = k
	for j in range(maxi(k - 1, 0), mini(k + 2, _pisos.size())):
		if not _montados.has(j):
			_montados[j] = true
			for s in _pisos[j]:
				if j == k:
					_cola.push_front(s)
				else:
					_cola.append(s)
	for j in _montados.keys():
		if absi(j - k) > 1:
			_desmontar(j)
	if ya:
		while not _cola.is_empty():
			_avanzar()
		if has_bake:
			for s in _pisos[k]:
				s.mod.pedir(99)
			for s in _pisos[k]:
				s.mod.recibir(true)
				_texturas(s.mod)
	_mostrar()
	cambio_piso.emit(k)

func _desmontar(k: int) -> void:
	_montados.erase(k)
	for s in _pisos[k]:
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
		s.mallas = []
		s.mats = []
		s.paso_ = 0
	var usados := {}
	for j in _montados:
		for s in _pisos[j]:
			usados[s.mod] = true
	for s in _pisos[k]:
		if not usados.has(s.mod):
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
				_ver_puerta(p, s)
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
		if (VIEWPORT_SIZE.x == VIEWPORT_SIZE.y) { c = vista_x.x < 1.5 ? mix(c, on, 0.34) : on; }
	}
	else if (vista_x.x > 0.5) {
		if (vista_x.x < 1.5) { c = mix(vec3(0.010, 0.055, 0.022), vec3(0.46, 1.0, 0.52), clamp(pow(dot(mix(c, on, 0.34), vec3(0.30, 0.59, 0.11)), 0.95) * 0.86, 0.0, 1.0)); }
		else { c = mix(vec3(0.040, 0.050, 0.085), vec3(0.27, 0.31, 0.40), dot(on, vec3(0.30, 0.59, 0.11))); }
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
	vision = v
	_en_lente = lente
	RenderingServer.global_shader_parameter_set("vista_x", Vector4(v, 1.0 if lente and v > 0 else 0.0, 0, 0))
	if lente:
		v = 0                                                          # las puertas y la ciudad las pinta la lente
	if ciudad != null:
		((ciudad as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("tono", [Vector3.ONE, Vector3(0.3, 1.5, 0.45), Vector3(0.22, 0.26, 0.34)][v])
	_elegir_dibujo()
	for s in insts:
		if s.nodo != null:
			for p in s.puertas:
				_tenir_puerta(p)

func _elegir_dibujo() -> void:
	var x: bool = vision > 0 or haces[0][2] > 0.0 or haces[1][2] > 0.0
	if x == _con_x:
		return
	_con_x = x
	for s in insts:
		for q in s.mats:
			q[0].shader = _shx if x else _sh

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
		m.shader = _shx if _con_x else _sh
		_tex_zona(m, z)
		m.set_shader_parameter("luz", s.luz)
		var mi := MeshInstance3D.new()
		mi.mesh = z.malla
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		mi.set_meta("no_tech", true)
		mi.visible = false
		s.nodo.add_child(mi)
		s.mats.append([m, zid])
		s.mallas.append([mi, zid, str(z.n).begins_with("Escalera")])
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
			v.append(Vector3(sin(az) * cos(f[0]), sin(f[0]), -cos(az) * cos(f[0])) * 80.0)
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
	mi.set_meta("no_tech", true)
	mi.extra_cull_margin = 200.0
	add_child(mi)
	ciudad = mi

var _ciudad_v := ""
func _mover_ciudad() -> void:
	if ciudad == null:
		return
	ciudad.visible = piso > 0                                  # en el estacionamiento no hay ventanas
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
	for j in _montados:
		for s in _pisos[j]:
			if s.mod == mod:
				for q in s.mats:
					_tex_zona(q[0], mod.zonas[q[1]])

## Qué se ve: tu piso entero; con vos en la escalera, también las cajas de escalera de al lado y, pasada la mitad, el piso al que llegás.
func _mostrar() -> void:
	dibujadas = 0
	for j in _montados:
		for s in _pisos[j]:
			_mostrar_inst(s)

func _mostrar_inst(s: Inst) -> void:
	_rehacer = true
	var otro: bool = _escalera and (s.piso == piso + 1 and _focus.y - piso * ALTO > 0.9)
	for q in s.mallas:
		q[0].visible = s.piso == piso or otro or (_escalera and q[2])
		if q[0].visible:
			dibujadas += 1
	vidrios.ver(s, s.piso == piso or otro)
	for p in s.puertas:
		_ver_puerta(p, s)

## Último de todos en el cuadro, con la cámara ya en su lugar: deja prendidas sólo las piezas, las hojas y los vidrios que se ven desde ahí.
func _recortar() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or not _montados.has(piso):
		return
	for j in [piso, piso + 1, piso - 1]:                  # los huecos de tu piso y, de a uno por cuadro, los de al lado: al llegar ya están
		if _montados.has(j) and not _ver.has(j):
			_ver[j] = VISIBLES.new()
			_ver[j].armar(_pisos[j])
			break
	var v = _ver[piso]
	var o := cam.global_position
	var caja: bool = absf(o.x) < 3.6 and absf(o.z) > 9.6    # la cámara en la escalera: por el hueco se ve de un piso a otro, no se recorta
	var hay: bool = por_puertas and not _escalera and not caja and v.mirar(cam, get_viewport().get_visible_rect().size)
	if not _rehacer and (_corte == v) == hay and (not hay or v.ve == _corte_ve):
		return
	_rehacer = false
	_corte = v if hay else null
	_corte_ve = v.ve.duplicate()
	for a in get_tree().get_nodes_in_group("enemies") if hay else []:          # el que estaba tapado de cerca (c90_game._update_vision) aparece en este mismo cuadro
		if a.get_meta("tapado", false) and v.punto(a.global_position, 1.0):
			a.visible = true
			a.set_meta("tapado", false)
	dibujadas = 0
	for s: Inst in _pisos[piso]:
		var algo := false
		for q in s.mallas:
			var m: MeshInstance3D = q[0]
			var on: bool = not hay or v.pieza(s, s.mod.zonas[q[1]].ambs)
			algo = algo or on
			dibujadas += int(on)
			if m.visible != on:
				m.visible = on
		vidrios.ver(s, algo)
		for p in s.puertas:
			if not p.destroyed:
				var on: bool = not hay or v.puerta(p.reg)
				if p.hinge.visible != on:
					p.hinge.visible = on

## ¿Puede verse desde la cámara lo que está en p? (falso sólo si está en un ambiente que no se alcanza a ver por ningún vano)
func puede_verse(p: Vector3) -> bool:
	return _corte == null or piso_de(p.y) != piso or _corte.punto(p, 1.0)

func _ver_puerta(p, s: Inst) -> void:
	p.visible = s.piso == piso or _escalera
	p.hinge.visible = p.visible and not p.destroyed

func set_focus(p: Vector3) -> void:
	_focus = p
	var k := piso_de(p.y)
	var e: bool = absf(p.x) < 3.6 and absf(p.z) > 9.6
	if k != piso:
		_escalera = e
		enfocar(k)
	elif e != _escalera or (e and fposmod(p.y, ALTO) > 0.9):
		_escalera = e
		_mostrar()

func loaded_count() -> int:
	return _montados.size()

# ------------------------------------------------------------------------------------------------ luces

## Prende o apaga un ambiente.
func llave_luz(s: Inst, a: int, quien = null) -> void:
	var on := 0 if s.on[a] == 1 else 1
	for o in s.junto[a]:
		s.on[o] = on
		s.falla.erase(o)
		if apagon <= 0.0:                                  # sin corriente la llave se mueve igual, pero no pasa nada hasta que vuelva
			_cambian[[s.i, o]] = 0.0
	cambio_luz.emit(s, a, s.on[a] == 1, quien)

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
	for s in _pisos[piso]:                                 # tubos que fallan: sólo en el piso que se ve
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
	var x := Color(0.30, 1.25, 0.42) if vision == 1 else Color(0.20, 0.23, 0.30)
	var toda := vision > 0 and not _en_lente
	p.tenir(x if toda else _de_puerta(tinte(c + n * 0.5)), x if toda else _de_puerta(tinte(c - n * 0.5)), n)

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
	for j in _montados:
		for s in _pisos[j]:
			if not s.mod.recibir().is_empty():
				_texturas(s.mod)
				return                                         # una textura por cuadro
	if _t > 0.12:
		_t = 0.0
		for j in [piso, piso + 1, piso - 1]:
			if _montados.has(j):
				for s in _pisos[j]:
					if s.mod.pedir(2) > 0:
						return

## ¿Está armado ese piso (con choques)? Sólo ahí pueden moverse cuerpos de verdad.
func listo(k: int) -> bool:
	if not _montados.has(k):
		return false
	for s in _pisos[k]:
		if s.choques == null or s.paso_ < s.vivas.size() + 2:
			return false
	return true

## ¿Hay línea de vista entre dos puntos? Con el piso armado, un rayo; si no hay nada cargado, alcanza con estar en el mismo ambiente.
func linea(a: Vector3, b: Vector3) -> bool:
	var ka := piso_de(a.y - 0.8)
	var kb := piso_de(b.y - 0.8)
	if absi(ka - kb) > 1:
		return false
	if listo(ka) and listo(kb):
		return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1 | 16)).is_empty()
	if ka != kb:
		return false
	var x: Array = ambiente(a - Vector3(0, 0.8, 0))
	var y: Array = ambiente(b - Vector3(0, 0.8, 0))
	return x[0] == y[0] and x[1] == y[1] and x[1] >= 0

## Puerta (registro del piso) cerrada a menos de `r` metros de w, o null. Sirve aunque el piso no esté armado.
func puerta_cerrada(w: Vector3, r := 1.1) -> Variant:
	var k := piso_de(w.y)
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
func cortar_luz(seg: float) -> void:
	apagon = seg
	for s in insts:
		for a in s.mod.ambientes.size():
			if not s.mod.ambientes[a][7]:
				var l: Vector4 = s.luz[a]
				if not s.has_meta("antes"):
					s.set_meta("antes", s.luz.duplicate())
				var e := EMERGENCIA if s.mod.d.modulo != "ala" or (s.i + a) % 3 == 0 else APAGADO
				s.luz[a] = Vector4(e.x, e.y, e.z, 0.0)
		_repintar(s)
	corte.emit(true)

## Media torre a oscuras desde el arranque (el día APAGÓN): son las mismas llaves de siempre, se pueden prender.
func a_media_luz(parte: float, rng: RandomNumberGenerator) -> void:
	for s in insts:
		for q in s.llaves:
			var nom: String = s.mod.ambientes[q.amb][6]
			if s.piso > 0 and s.on[q.amb] == 1 and not nom.begins_with("Ascensor") and not s.junto[q.amb].any(func(o): return o < q.amb) and rng.randf() < parte:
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
