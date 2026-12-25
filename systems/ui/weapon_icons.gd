class_name WeaponIcons
extends Node
## Fotos de costado de las armas. Las de fábrica ya vienen hechas (systems/ui/armas); la de un arma con piezas («ak47+mira_holo+silenciador») se saca una vez,
## con el modelo tal como queda, y se guarda en memoria. `get_icon` da la de fábrica mientras tanto y avisa con `ready_icon`.

const PZ := preload("res://systems/actor/piezas.gd")
const TAM := Vector2i(720, 280)
signal ready_icon(weapon_id: String)
static var cache := {}                 ## id → textura (compartido por todas las pantallas)
static var _uno: WeaponIcons
var _queue: Array = []
var _busy := false
var _vp: SubViewport
var _cam: Camera3D

## Uno solo para todo el juego.
static func comun() -> WeaponIcons:
	if _uno == null or not is_instance_valid(_uno):
		_uno = WeaponIcons.new()
		_uno.name = "FotosDeArmas"
		_uno.process_mode = Node.PROCESS_MODE_ALWAYS
		(Engine.get_main_loop() as SceneTree).root.add_child.call_deferred(_uno)
	return _uno

func get_icon(id: String) -> Texture2D:
	if cache.has(id):
		return cache[id]
	var base: Texture2D = UiTheme.K.arma(id.get_slice("+", 0))
	if not "+" in id and base:
		cache[id] = base
		return base
	if not _queue.has(id):
		_queue.append(id)
		_pump.call_deferred()
	return base

func _ensure() -> void:
	if _vp:
		return
	_vp = SubViewport.new()
	_vp.size = TAM
	_vp.own_world_3d = true
	_vp.transparent_bg = true
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_vp)
	_cam = Camera3D.new()
	_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_cam.near = 0.05
	_cam.far = 20.0
	_vp.add_child(_cam)

func _pump() -> void:
	if _busy or _queue.is_empty() or not is_inside_tree():
		if not _busy and not _queue.is_empty():
			_pump.call_deferred()
		return
	_busy = true
	_ensure()
	var id: String = _queue.pop_front()
	var w := PZ.copia_de(id.get_slice("+", 0), PZ.de_id(id))
	_vp.add_child(w)
	w.position = Vector3.ZERO
	w.rotation = Vector3(0, PI * 0.5, 0)
	var box := AABB()
	var first := true
	for mi: MeshInstance3D in w.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or mi.name == "Lineas" or not mi.is_visible_in_tree():
			continue
		var bb: AABB = mi.global_transform * mi.get_aabb()
		box = bb if first else box.merge(bb)
		first = false
	var c := box.get_center()
	_cam.size = maxf(box.size.y * 1.12, box.size.x * 1.06 * TAM.y / TAM.x)
	_cam.look_at_from_position(Vector3(c.x, c.y, 3.0), c, Vector3.UP)
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := _vp.get_texture().get_image()
	if img:
		img.convert(Image.FORMAT_RGBA8)
		img.fix_alpha_edges()
		img.resize(360, 140, Image.INTERPOLATE_LANCZOS)
		var lum := 0.0                             # igual que las de fábrica: las negras se levantan hasta que se lean sobre el fondo oscuro
		var peso := 0.0
		for y in range(0, 140, 4):
			for x in range(0, 360, 4):
				var q := img.get_pixel(x, y)
				lum += q.get_luminance() * q.a
				peso += q.a
		img.adjust_bcs(clampf(0.34 / maxf(lum / maxf(peso, 1.0), 0.05), 1.0, 2.6), 1.0, 1.0)
		cache[id] = ImageTexture.create_from_image(img)
	w.queue_free()
	_busy = false
	ready_icon.emit(id)
	_pump()
