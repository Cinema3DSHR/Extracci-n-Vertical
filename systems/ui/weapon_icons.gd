class_name WeaponIcons
extends Node
## Íconos de armas generados al vuelo: se dibuja una vez el modelo en línea (de costado) en un visor chico y se guarda la imagen.
## `get_icon(id)` devuelve la textura si ya está lista (si no, null) y la pone en cola; avisa con `ready_icon` cuando termina una.

signal ready_icon(weapon_id: String)
static var cache := {}                 ## id → ImageTexture (compartido por todas las pantallas)
var _queue: Array = []
var _busy := false
var _vp: SubViewport
var _cam: Camera3D

func get_icon(id: String) -> Texture2D:
	if cache.has(id):
		return cache[id]
	var hecha := UiTheme.K.arma(id)                  # ya viene dibujada (systems/ui/armas): no hace falta cargar el modelo
	if hecha:
		cache[id] = hecha
		return hecha
	if not _queue.has(id):
		_queue.append(id)
		_pump.call_deferred()
	return null

## Ícono de un cartucho (clave «<calibre>_<tipo>», p. ej. «556_hp»): los modelos propios del juego (assets/ammo/cartridges), uno parado y
## otro tumbado con la punta de frente, en línea y con su color (latón, cobre, puntas).
func get_ammo_icon(key: String) -> Texture2D:
	var id := "a:" + key
	if cache.has(id):
		return cache[id]
	if not _queue.has(id):
		_queue.append(id)
		_pump.call_deferred()
	return null

func _ink(n: Node3D) -> void:
	n.set_meta("no_tech", true)
	var sh := load("res://systems/ui/ink_line.gdshader") as Shader
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i) as BaseMaterial3D
			var lum := 0.85
			var tint := Color(0.86, 0.72, 0.38)
			if src:
				var oc := src.albedo_color
				lum = 0.45 + clampf(oc.r * 0.3 + oc.g * 0.59 + oc.b * 0.11, 0.0, 1.0) * 0.5
				var mx := maxf(oc.r, maxf(oc.g, oc.b))
				var mn := minf(oc.r, minf(oc.g, oc.b))
				if mx - mn < 0.12:
					tint = Color(0.62, 0.66, 0.74) if mx > 0.35 else Color(0.40, 0.42, 0.50)
				elif oc.r > oc.g * 1.5:
					tint = Color(0.88, 0.45, 0.26)
			var sm := ShaderMaterial.new()
			sm.shader = sh
			sm.set_shader_parameter("tone", clampf(lum * 1.15, 0.0, 1.0))
			sm.set_shader_parameter("tint", tint)
			mi.set_surface_override_material(i, sm)

func _pump_ammo(key: String) -> void:
	var path := "res://assets/ammo/cartridges/%s.glb" % key
	if not ResourceLoader.exists(path):
		cache["a:" + key] = null
		return
	var cal := key.get_slice("_", 0)
	var oal := float(Ammo.data().calibers.get(cal, {}).get("oal", 30.0))
	var k := 1.0 / (oal * 0.001)
	var root := Node3D.new()
	_vp.add_child(root)
	for lying in [false, true]:
		var n := (load(path) as PackedScene).instantiate() as Node3D
		n.scale = Vector3.ONE * k
		root.add_child(n)
		_ink(n)
		if lying:
			n.rotation_degrees = Vector3(0, 38, 90)
			n.position = Vector3(0.12, 0.2, 0.3)
		else:
			n.position = Vector3(-0.6, 0.0, 0.0)
	_cam.size = 1.5
	_cam.global_position = Vector3(-0.05, 0.5, 3.0)
	_cam.look_at(Vector3(-0.05, 0.5, 0.0), Vector3.UP)
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	cache["a:" + key] = ImageTexture.create_from_image(_vp.get_texture().get_image())
	root.queue_free()

func _ensure() -> void:
	if _vp:
		return
	_vp = SubViewport.new()
	_vp.size = Vector2i(384, 384)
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
	if _busy or _queue.is_empty():
		return
	_busy = true
	_ensure()
	var id: String = _queue.pop_front()
	if id.begins_with("a:"):
		await _pump_ammo(id.substr(2))
		_busy = false
		ready_icon.emit(id)
		_pump()
		return
	var w := Firearm.create(id)
	_vp.add_child(w)
	w.position = Vector3.ZERO
	w.rotation = Vector3(0, PI * 0.5, 0)
	var box := AABB()
	var first := true
	for mi in w.find_children("*", "MeshInstance3D", true, false):
		if (mi as MeshInstance3D).mesh == null or mi.name == "Lineas":
			continue
		var bb: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
		box = bb if first else box.merge(bb)
		first = false
	var c := box.get_center()
	_cam.size = maxf(maxf(box.size.x * 1.1, box.size.y * 1.3), 0.2)
	_cam.global_position = Vector3(c.x, c.y, 3.0)
	_cam.look_at(Vector3(c.x, c.y, 0.0), Vector3.UP)
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := _vp.get_texture().get_image()
	cache[id] = ImageTexture.create_from_image(img)
	w.queue_free()
	_busy = false
	ready_icon.emit(id)
	_pump()
