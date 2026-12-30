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
const CALLADO := [
	"Si son dos, apuntale a uno y esperá: Alex se queda con el otro y tira cuando tirás vos.",
	"Alex te avisa cuándo esperar y cuándo tirar. Si le hacés caso, no se entera nadie.",
	"Un cuerpo a la vista delata tanto como un tiro.",
	"Agachado y en lo oscuro tardan mucho más en verte. El círculo sobre su cabeza dice cuánto sospechan.",
	"El láser del equipo es infrarrojo: sólo se ve con el visor puesto.",
	"El que te descubre primero grita. Si cae antes de terminar, los demás no se enteran.",
	"Antes de abrir una puerta, esperá a que el otro la cubra.",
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
	v.add_child(K.texto(str(md.get("n", cfg.get("modo_n", "RECORRIDO LIBRE"))), 24, K.FUERTE, 700))
	v.add_child(K.texto(str(cfg.get("nombre", "")), 76, K.TEXTO, 800))
	if cfg.has("resumen"):                                 # lo elegido: cuántos, a cuánto y cuánto dura
		v.add_child(K.texto(str(cfg.resumen), 21, K.FUERTE, 600))
	for t in [str(md.get("desc", "")), (CALLADO if cfg.get("modo", "") == "campania" else CONSEJOS).pick_random()]:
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

## Con cuenta: qué está pasando esta vez en el edificio (lo decide el servidor al abrir la incursión).
func evento(e) -> void:
	if not e is Dictionary:
		return
	var c := PanelContainer.new()
	c.add_theme_stylebox_override("panel", K.caja_viva(Color(K.NOCHE, 0.92), K.FUERTE, 12))
	c.anchor_left = 1.0
	c.anchor_right = 1.0
	c.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	c.offset_right = -56
	c.offset_top = 48
	_c.add_child(c)
	var v := VBoxContainer.new()
	c.add_child(v)
	v.add_child(K.texto("ESTA VEZ", 16, K.SUAVE, 600))
	v.add_child(K.texto(str(e.get("n", "")), 34, K.FUERTE, 800))
	var t := K.texto(str(e.get("t", "")), 19, K.TEXTO, 500)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.custom_minimum_size.x = 400
	v.add_child(t)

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

## EL DESFILE (28/12/2026): el teléfono recién sube a la placa una malla o una imagen la primera vez que la dibuja, y al aparecer un rival subía de golpe su cuerpo, su ropa,
## su fusil y sus piezas: ahí caían los cuadros. Acá se espera a que esté cosida la ropa de todos y se dibuja una vez, chiquito y detrás de la foto, lo que lleva cada uno en
## todas sus versiones de lejos, más lo que se tira o se usa (granadas, minas, curas).
const EQUIPO := preload("res://systems/actor/equipo.gd")
const QUE_SE_USA := ["g_frag", "g_smoke", "g_stun", "g_incendiary", "mine", "c4", "bandage", "medkit", "surgical_kit", "torniquete", "analgesico", "inj_life", "inj_adrenaline"]
func _desfile(cam: Camera3D, juego: Node) -> void:
	var t0 := Time.get_ticks_msec()
	juego.process_mode = Node.PROCESS_MODE_DISABLED                # nadie se mueve ni tira hasta que se vea
	while EQUIPO.ROPA.trabajando() and Time.get_ticks_msec() - t0 < 9000:
		await get_tree().process_frame
		if not is_instance_valid(juego):                           # se salió antes de que terminara de cargar
			return
	for p in [500, 600, 700, 800]:
		K.letra(p)
	var ya := {}
	var l := []                                                    # [malla, material de encima, materiales por superficie]
	for a in [juego.player] + juego.npcs:
		if not is_instance_valid(a):
			continue
		if a != juego.player:                                      # una vuelta de cada uno: lo que se arma recién la primera vez (cargadores puestos, su versión de lejos) queda hecho
			a._process(0.0)
			await get_tree().process_frame
			if not is_instance_valid(juego):
				return
			if not is_instance_valid(a):
				continue
		for mi: MeshInstance3D in a.find_children("*", "MeshInstance3D", true, false):
			var ms: Array = [mi.mesh]
			var e: Mesh = mi.get_meta("entera") if mi.has_meta("entera") else null
			if e != null:
				EQUIPO.ROPA.forma(mi)
				ms = [e] + e.get_meta("niveles", [])
			for m in ms:
				if m != null and not ya.has(m):
					ya[m] = true
					l.append([m, mi.material_override, range(mi.get_surface_override_material_count()).map(func(i): return mi.get_surface_override_material(i))])
		for m in EQUIPO.cargadores_de(a):
			if not ya.has(m):
				ya[m] = true
				l.append([m, null, []])
	for id in QUE_SE_USA + Inventory.defs().keys().filter(func(i): return Inventory.def(str(i)).has("da")):
		var o := EQUIPO.objeto(id)
		if o != null:
			l.append([o.mesh, o.material_override, []])
			o.free()
	var r := Node3D.new()
	cam.add_child(r)
	r.position = Vector3(0, 0, -2.0)
	for i in l.size():
		var mi := MeshInstance3D.new()
		mi.mesh = l[i][0]
		mi.material_override = l[i][1]
		for s in l[i][2].size():
			mi.set_surface_override_material(s, l[i][2][s])
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.scale = Vector3.ONE * 0.1
		mi.lod_bias = 100.0
		r.add_child(mi)
		if i % 6 == 5:                                             # de a poco: que tampoco se congele la pantalla de carga
			await get_tree().process_frame
			while r.get_child_count() > 6:                         # lo que ya se dibujó se va: en una placa vieja sólo entran 64 mallas con luz propia
				r.get_child(0).free()
			if not is_instance_valid(juego):
				return
	for i in 3:
		await get_tree().process_frame
		if not is_instance_valid(juego):
			return
	r.queue_free()
	juego.process_mode = Node.PROCESS_MODE_INHERIT

## El mapa ya está. Detrás de la foto se dibuja una vez cada efecto (la placa prepara ahí sus shaders y no en el primer tiroteo), se espera
## un momento a que entren las texturas de cerca y se funde.
func listo(juego = null) -> void:
	await get_tree().process_frame
	var cam := get_viewport().get_camera_3d()
	if cam and juego != null:
		await _desfile(cam, juego)
		if not is_instance_valid(juego):                               # salió antes de que terminara: que la foto no tape el menú
			queue_free()
			return
	if cam and is_instance_valid(cam):
		var p := cam.global_position - cam.global_basis.z * 5.0
		Fx.calentar(p, cam.global_basis.z)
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
		Fx.enfriar()
	await get_tree().process_frame
	var tw := create_tween()
	tw.tween_property(_c, "modulate:a", 0.0, 0.35)
	tw.tween_callback(queue_free)
