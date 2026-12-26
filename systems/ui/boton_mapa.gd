extends VBoxContainer
## EL BOTÓN GRANDE DE UN MAPA (la extracción y las partidas rápidas): si el mapa está bajado hace lo suyo y emite `listo`; si no, dice cuánto pesa, lo baja y muestra
## el avance. Tocarlo mientras baja lo frena, y después sigue desde donde quedó. Abajo, el último problema. Sin class_name (paquete de código).

signal listo

const K := preload("res://systems/ui/kit_ui.gd")
const PaqS := preload("res://systems/core/paquetes.gd")

var paquetes                                  ## systems/core/paquetes.gd (null en pruebas: sólo se mira si está)
var id := ""
var tambien := ""                             ## otro paquete que hace falta además de `id` (MERIDIANO LIVIANO): se baja después
var texto := "JUGAR"
var icono := "jugar"
var tam := Vector2(400, 60)
var boton: Button
var _error: Label
var _ref := 0.0

func _ready() -> void:
	add_theme_constant_override("separation", 8)
	boton = K.boton(texto, icono, tam, "fuerte", 30)
	boton.pressed.connect(apretar)
	add_child(boton)
	_error = K.texto("", 18, K.ROJO, 500)
	_error.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_error.custom_minimum_size.x = tam.x
	add_child(_error)
	if paquetes:
		paquetes.cambio.connect(_cambio)
	ver()

func _cambio(q: String) -> void:
	if q == PaqS.de(id) or q == tambien:
		ver()

## El que falta: primero el mapa, después el otro.
func cual() -> String:
	return tambien if tambien != "" and estado_de(paquetes, id) == "listo" else id

static func estado_de(paq, q: String) -> String:
	return paq.estado(q) if paq else ("listo" if PaqS.esta(q) else "falta")

static func peso(paq, q: String) -> String:
	var mb: float = paq.mb(q) if paq else 0.0
	return "%d MB" % maxi(roundi(mb), 1) if mb > 0.0 else ""

static func avance(paq) -> String:
	return "  %s %d %%" % ["INSTALANDO" if paq.instalando >= 0.0 else "BAJANDO", int(paq.avance() * 100.0)]

func ver() -> void:
	var q := cual()
	var e := estado_de(paquetes, q)
	var pide := peso(paquetes, q)
	if pide != "":
		pide = " · " + pide
	match e:
		"listo": boton.text = "  " + texto
		"nuevo": boton.text = "  ACTUALIZAR MAPA" + pide
		"falta": boton.text = "  BAJAR MAPA" + pide
		"error": boton.text = "  SEGUIR BAJANDO" + pide
		"espera": boton.text = "  EN ESPERA…"
		"bajando": boton.text = avance(paquetes)
	boton.icon = K.icono(icono if e == "listo" else ("reloj" if e == "espera" else "bajar"))
	boton.add_theme_font_size_override("font_size", 30 if e == "listo" else 25)
	_error.text = str(paquetes.error.get(PaqS.de(q), "")) if e == "error" else ""
	_error.visible = _error.text != ""

func apretar() -> void:
	var q := cual()
	match estado_de(paquetes, q):
		"listo": listo.emit()
		"bajando", "espera": paquetes.cancelar(q)
		_:
			if paquetes:
				paquetes.bajar(q)
	ver()

func _process(dt: float) -> void:
	_ref -= dt
	if _ref <= 0.0:
		_ref = 0.25
		if paquetes and paquetes.actual == PaqS.de(cual()):
			ver()
