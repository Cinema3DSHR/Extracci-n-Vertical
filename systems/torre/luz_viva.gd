extends Node
## La luz del ambiente sobre lo VIVO: cada persona (con su arma y su equipo), los brazos de 1.ª persona y lo que quedó en el piso toman el color y la claridad del lugar
## donde están, medidos en la imagen horneada (preparar_torre.py → «tonos»). A oscuras, el que está adentro se ve oscuro: por eso esconderse sirve.
## No hay luces del motor: un multiplicador por instancia en los shaders de siempre (se agrega una sola vez). Sin class_name (paquete de código).

const SHADERS := ["res://assets/lined/s/personaje_textura.gdshader", "res://assets/lined/s/arma_textura.gdshader", "res://assets/lined/s/arma_color.gdshader",
	"res://systems/render/c90_arma_textura_clip.gdshader",
	"res://systems/render/c90_arma_color_clip.gdshader", "res://systems/render/brazo_1p.gdshader", "res://systems/render/arma_1p.gdshader",
	"res://systems/render/arma_1p_clip.gdshader", "res://systems/render/liso_1p.gdshader"]
## Las placas viejas (16 KB por bloque) tienen lugar para la luz de 64 mallas a la vez; la que no entra salía NEGRA. Ahí la llevan los cuerpos y lo de 1.ª persona,
## que son los que se miran; las armas ajenas y los objetos se ven con su luz fija.
const SUELTOS := ["res://systems/render/objeto.gdshader"]
static var corto: bool = load("res://systems/map/c90_options.gd").viejo()
static var _guardados: Array = []  ## si nadie los usa, Godot los suelta y al volver a leerlos vienen sin la luz: las armas de los rivales brillaban a oscuras
static var _listo := false

var torre
var juego
var _de := {}                      ## actor → [mallas, color puesto, s para volver a listar]
var _t := 0.0

static func preparar_shaders() -> void:
	if _listo:
		return
	_listo = true
	for r in SHADERS:
		if not ResourceLoader.exists(r):
			continue
		var sh := load(r) as Shader
		_guardados.append(sh)
		var c := sh.code
		if "luz_sala" in c or (corto and not "1p" in r and not "personaje" in r):
			continue
		var i := c.find(";", c.find("render_mode")) + 1
		var f := c.rfind("}")
		sh.code = c.substr(0, i) + "\n#include \"res://systems/render/luz_sala.gdshaderinc\"" + c.substr(i, f - i) + ("\tALBEDO = mix(alumbrar(ALBEDO, NORMAL, VIEW), ALBEDO, plano);\n}\n" if "uniform float plano" in c else "\tALBEDO = alumbrar(ALBEDO, NORMAL, VIEW);\n}\n")
	for r in SUELTOS:
		var sh := load(r) as Shader
		_guardados.append(sh)
		if corto:
			sh.code = sh.code.replace("#include \"res://systems/render/luz_sala.gdshaderinc\"", "#define alumbrar(c, n, v) (c)")

var _sueltos: Array = []
var vision := 0                    ## 0 a simple vista · 1 mira nocturna · 2 mira térmica (toda la pantalla)
var resalta := 1.0                 ## lentes ámbar: la gente se despega del fondo
var en_lente := 0                  ## lo mismo, sólo adentro de la lente de la mira (1.ª persona)

func _ready() -> void:
	preparar_shaders()
	if torre != null:
		torre.suelto_nuevo.connect(func(n: Node3D):
			_sueltos = _sueltos.filter(func(q): return is_instance_valid(q))
			_sueltos.append(n)
			_pintar_suelto(n))

func _tinte(w: Vector3) -> Color:
	return torre.tinte(w) if torre != null else Color.WHITE

func _pintar_suelto(n: Node3D) -> void:
	var c := _tinte(n.global_position)
	var l := n.find_children("*", "GeometryInstance3D", true, false)
	_poner(l, [Vector3(c.r, c.g, c.b), Vector3(-2, 1.0, 0), Vector3(-1, 0.16, 0)][vision])
	_poner(l, Vector2(en_lente, 1.0 if en_lente == 1 else 0.16), "por_lente")

static func _poner(l: Array, v, cual := "luz_sala") -> void:
	for m in l:
		if is_instance_valid(m):
			(m as GeometryInstance3D).set_instance_shader_parameter(cual, v)

## Mirar por la nocturna o la térmica (o dejar de hacerlo).
func mirar_con(v: int, lente := false) -> void:
	var a := [0 if lente else v, v if lente else 0]
	if a == [vision, en_lente]:
		return
	vision = a[0]
	en_lente = a[1]
	_t = 0.0
	for k in _de:
		_de[k][1] = Color(-9, -9, -9)
		_de[k][3] = -1.0
	for n in _sueltos:
		if is_instance_valid(n):
			_pintar_suelto(n)

## Lo que le agrega un haz de linterna a alguien parado en p.
func _haz(p: Vector3) -> float:
	var r := 0.0
	if torre != null:
		for h in torre.haces:
			if h[2] > 0.0:
				var d: Vector3 = p + Vector3.UP * 1.1 - h[0]
				var l := d.length()
				r = maxf(r, smoothstep(0.86, 0.96, d.dot(h[1]) / maxf(l, 0.01)) * clampf(1.25 - l / h[2], 0.0, 1.0))
	return r

func _process(dt: float) -> void:
	_t -= dt
	if _t > 0.0:
		return
	_t = 0.066
	var l: Array = [juego.player]
	for a in juego.npcs:
		if is_instance_valid(a) and a.visible:
			l.append(a)
	for a in l:
		if a != null and is_instance_valid(a):
			_uno(a, a.global_position, a)
	if juego.brazos != null and juego.brazos.visible:
		_uno(juego.brazos, juego.player.global_position, juego.brazos)
	for k in _de.keys():
		if not is_instance_valid(k):
			_de.erase(k)

func _uno(k, donde: Vector3, raiz: Node) -> void:
	if not _de.has(k):
		_de[k] = [[], Color(-1, -1, -1), 0.0, 0.0]
	var e: Array = _de[k]
	e[2] -= 0.066
	var nuevas := false
	if e[2] <= 0.0:                                        # cambió de arma, le pusieron un casco…
		e[2] = 0.7
		var n := raiz.find_children("*", "GeometryInstance3D", true, false)
		nuevas = n.size() != e[0].size()
		e[0] = n
	var frio := 0.0
	if k is Actor and k != juego.player:                      # por la térmica, un cuerpo se enfría en un minuto y medio
		frio = clampf(float(k.get_meta("frio", 0.0)), 0.0, 1.0)
		if k.is_dead() and maxi(vision, en_lente) == 2:
			frio = minf(frio + 0.066 / 90.0, 0.86)
			k.set_meta("frio", frio)
		var g := 0.0 if en_lente == 0 else (1.05 if en_lente == 1 else 1.0 - frio)
		if nuevas or absf(g - float(e[3])) > 0.004:
			e[3] = g
			_poner(e[0], Vector2(en_lente, g), "por_lente")
	if (vision == 1 and raiz == juego.brazos) or (vision > 0 and k is Actor and (vision == 1 or k != juego.player)):      # por la nocturna, también lo propio
		if nuevas or e[1].r != -vision or (vision == 2 and k is Actor and k.is_dead()):
			e[1] = Color(-vision, 0, 0)
			_poner(e[0], Vector3(-2, 1.05, 0) if vision == 1 else Vector3(-1, 1.0 - frio, 0))
		return
	var c := _tinte(donde)
	if raiz == juego.brazos:                                # el arma en las manos siempre se adivina, aunque el lugar esté negro
		c = Color(maxf(c.r, 0.055), maxf(c.g, 0.058), maxf(c.b, 0.070))
	if resalta > 1.0 and k is Actor and k != juego.player:
		c = Color(c.r * resalta + 0.05, c.g * resalta + 0.04, c.b * resalta + 0.02)
	var hz := _haz(donde) if raiz != juego.brazos else 0.0
	if hz > 0.0:
		c = c.lerp(Color(1.08, 1.08, 1.05), hz)
	if e[1].r >= 0.0:
		c = e[1].lerp(c, 0.35)
	if not nuevas and absf(c.r - e[1].r) + absf(c.g - e[1].g) + absf(c.b - e[1].b) < 0.012:
		return
	e[1] = c
	_poner(e[0], Vector3(c.r, c.g, c.b))
