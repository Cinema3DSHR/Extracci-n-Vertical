extends CanvasLayer
## Pantalla de carga de una partida: foto del mapa, modo y un consejo. Se va fundiendo cuando el mapa ya se está viendo.
## Sin class_name (paquete de código).

const K := preload("res://systems/ui/kit_ui.gd")
const MenuS := preload("res://systems/ui/menu_principal.gd")
const HUMO := preload("res://systems/fx/humo.gd")
const CONSEJOS := [
	"Apuntar con MIRA achica la dispersión a la mitad, pero caminás más lento.",
	"Tirar en ráfagas cortas: el arma sube y se calienta si la dejás apretada.",
	"Si las balas te pasan cerca, tu puntería empeora. Hacé lo mismo con ellos.",
	"Agachado o tendido el fusil se mueve menos.",
	"Una bala en la cabeza vale por tres en el cuerpo. En las piernas, casi por la mitad.",
	"INCLINAR asoma sólo el cuerpo: mostrás menos y ves la esquina completa.",
	"Cambiá de HOMBRO según de qué lado tengas la pared.",
	"Los disparos se escuchan: si tirás, saben dónde estás. Movete después de tirar.",
	"Un arma pesada tarda más en apuntar y te frena; a cambio, pega más.",
	"El que recarga detrás de una cobertura vuelve; el que recarga corriendo, no.",
	"CURAR aparece cuando estás herido. Hacelo a cubierto: te deja quieto un momento.",
	"En el mapa chico ves a los rivales que alguno de tu equipo está viendo.",
]
var cfg := {}
var _c: Control
var _barra: ColorRect
var _t := 0.0

func _ready() -> void:
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS
	_c = Control.new()
	_c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_c.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_c)
	var f := MenuS.Fondo.new()
	f.velo = 1
	f.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_c.add_child(f)
	var fs: Array = cfg.get("fotos", [])
	if not fs.is_empty():
		f.pasar([MenuS.foto(cfg.mapa, fs.pick_random())], 0.0)
	var modos: Dictionary = preload("res://systems/modes/partida.gd").modos().modos
	var md: Dictionary = modos.get(cfg.get("modo", ""), {})
	var v := VBoxContainer.new()
	v.anchor_top = 1.0
	v.anchor_bottom = 1.0
	v.offset_left = 56
	v.offset_right = 760
	v.offset_bottom = -52
	v.grow_vertical = Control.GROW_DIRECTION_BEGIN
	v.add_theme_constant_override("separation", 4)
	_c.add_child(v)
	v.add_child(K.texto(str(md.get("n", "RECORRIDO LIBRE")), 24, K.FUERTE, 700))
	v.add_child(K.texto(str(cfg.get("nombre", "")), 76, K.TEXTO, 800))
	if cfg.has("resumen"):                                 # lo elegido: cuántos, a cuánto y cuánto dura
		v.add_child(K.texto(str(cfg.resumen), 21, K.FUERTE, 600))
	for t in [str(md.get("desc", "")), CONSEJOS.pick_random()]:
		var l := K.texto(t, 20, K.TEXTO if t == md.get("desc", "") else K.SUAVE, 500)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 640
		v.add_child(l)
	_barra = ColorRect.new()
	_barra.color = K.FUERTE
	_barra.anchor_top = 1.0
	_barra.anchor_bottom = 1.0
	_barra.offset_top = -4
	_c.add_child(_barra)

func _process(dt: float) -> void:
	_t += dt
	_barra.anchor_right = maxf(_barra.anchor_right, 1.0 - exp(-_t * 1.0))

## Todos los sonidos a memoria (7 MB) detrás de la foto, una sola vez: si no, el primer tiro de la partida se traba un instante.
static func calentar() -> void:
	preload("res://systems/audio/c90_sonidos.gd").cargar()
	var l := {}
	for f in ResourceLoader.list_directory("res://assets/sounds"):
		var n := f.get_basename()
		var c := n.rsplit("_", true, 1)
		l[c[0] if c.size() == 2 and c[1].is_valid_int() else n] = true
	var t0 := Time.get_ticks_msec()
	for n in l:
		Sfx.has(n)
		if Time.get_ticks_msec() - t0 > 24:
			await (Engine.get_main_loop() as SceneTree).process_frame
			t0 = Time.get_ticks_msec()

## El mapa ya está. Detrás de la foto se dibuja una vez cada efecto (la placa prepara ahí sus shaders y no en el primer tiroteo), se espera
## un momento a que entren las texturas de cerca y se funde.
func listo() -> void:
	await get_tree().process_frame
	var cam := get_viewport().get_camera_3d()
	if cam:
		var p := cam.global_position - cam.global_basis.z * 5.0
		var ks := ["spark", "dust", "splinter", "glass", "blood"]        # (el humo usa lo mismo que el polvo, y duraba 6 s: quedaba una mancha negra al empezar)
		for k in ks:
			Fx.emit(k, p, Vector3.UP, 0.3)
		Fx.muzzle(p, Vector3.UP)
		HUMO.pega("hormigon", p, Vector3.UP)
		HUMO.llama(p, Vector3.UP)
		HUMO.sangre(p, Vector3.UP, true)
		HUMO.copo(p, p, 0.4, 4.0, 0.3)
		HUMO.estela(p - cam.global_basis.x, p + cam.global_basis.x, 5.7, 2)
		HUMO.estela(p - cam.global_basis.x, p + cam.global_basis.x, 5.7, 0, true)
		var br = cam.get_parent().get("brazos") if cam.get_parent() else null
		if br != null:
			br.calentar(true)
		for i in 10:
			await get_tree().process_frame
		if br != null and is_instance_valid(br):
			br.calentar(false)
		if HUMO.yo != null:
			HUMO.yo.limpiar()
		for k in ks + ["muzzle"]:                                         # ya se dibujaron: se vacían antes de que la foto se vaya
			for n in Fx._pools[k]:
				if is_instance_valid(n) and n.emitting:
					n.emitting = false
					n.amount += 1                                 # cambiar la cantidad borra las partículas vivas (el próximo uso la vuelve a poner)
	await get_tree().process_frame
	var tw := create_tween()
	tw.tween_property(_c, "modulate:a", 0.0, 0.35)
	tw.tween_callback(queue_free)
