extends Node
## La luz del ambiente sobre lo VIVO: cada persona (con su arma y su equipo), los brazos de 1.ª persona y lo que quedó en el piso toman el color y la claridad del lugar
## donde están, medidos en la imagen horneada (preparar_torre.py → «tonos»). A oscuras, el que está adentro se ve oscuro: por eso esconderse sirve.
## No hay luces del motor: un multiplicador por instancia en los shaders de siempre (se agrega una sola vez). Sin class_name (paquete de código).

const SHADERS := ["res://assets/lined/s/personaje_textura.gdshader", "res://assets/lined/s/arma_textura.gdshader", "res://assets/lined/s/arma_color.gdshader",
	"res://systems/render/tech_color.gdshader", "res://systems/render/tech_color_vc.gdshader", "res://systems/render/c90_arma_textura_clip.gdshader",
	"res://systems/render/c90_arma_color_clip.gdshader", "res://systems/render/brazo_1p.gdshader", "res://systems/render/arma_1p.gdshader",
	"res://systems/render/arma_1p_clip.gdshader", "res://systems/render/liso_1p.gdshader"]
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
		var c := sh.code
		if "luz_sala" in c:
			continue
		var i := c.find(";", c.find("render_mode")) + 1
		var f := c.rfind("}")
		sh.code = c.substr(0, i) + "\ninstance uniform vec3 luz_sala = vec3(1.0);" + c.substr(i, f - i) + "\tALBEDO *= luz_sala;\n}\n"

func _ready() -> void:
	preparar_shaders()
	torre.suelto_nuevo.connect(func(n: Node3D): _pintar_suelto(n))

func _pintar_suelto(n: Node3D) -> void:
	var c: Color = torre.tinte(n.global_position)
	for m in n.find_children("*", "GeometryInstance3D", true, false):
		(m as GeometryInstance3D).set_instance_shader_parameter("luz_sala", Vector3(c.r, c.g, c.b))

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
		_de[k] = [[], Color(-1, -1, -1), 0.0]
	var e: Array = _de[k]
	e[2] -= 0.066
	var nuevas := false
	if e[2] <= 0.0:                                        # cambió de arma, le pusieron un casco…
		e[2] = 0.7
		var n := raiz.find_children("*", "GeometryInstance3D", true, false)
		nuevas = n.size() != e[0].size()
		e[0] = n
	var c: Color = torre.tinte(donde)
	if e[1].r >= 0.0:
		c = e[1].lerp(c, 0.35)
	if not nuevas and absf(c.r - e[1].r) + absf(c.g - e[1].g) + absf(c.b - e[1].b) < 0.012:
		return
	e[1] = c
	for m in e[0]:
		if is_instance_valid(m):
			(m as GeometryInstance3D).set_instance_shader_parameter("luz_sala", Vector3(c.r, c.g, c.b))
