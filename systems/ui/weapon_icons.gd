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
	if not _queue.has(id):
		_queue.append(id)
		_pump.call_deferred()
	return null

func _ensure() -> void:
	if _vp:
		return
	_vp = SubViewport.new()
	_vp.size = Vector2i(384, 192)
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
	_cam.size = maxf(maxf(box.size.x * 0.56, box.size.y * 1.15), 0.2)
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
