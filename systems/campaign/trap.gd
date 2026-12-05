class_name CampaignTrap
extends Node3D
## Trampa de la HISTORIA: algo pesado colgado de una cadena (reflector del patio, carga del aparejo, lámpara industrial).
## Un disparo a la cadena (el blanco es un Area3D en la capa 256 que sólo ve la mira) la corta: el objeto cae con gravedad
## y aplasta a quien esté debajo (daño de impacto letal, con la toma en cámara lenta). Hace ruido: los cercanos se alertan.

signal fell(victims: Array)

const TARGET_LAYER := 256
var id := ""
var kind := "reflector"
var floor_y := 0.0
var hang_h := 6.0                    ## altura del objeto sobre el piso
var radius := 1.4
var fallen := false
var _obj: Node3D
var _chain: MeshInstance3D
var _vy := 0.0
var _falling := false
var target: Area3D

func _mat(c: Color, emit := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.6
	m.metallic = 0.4
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emit
	return m

func _box(parent: Node3D, size: Vector3, pos: Vector3, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = m
	mi.position = pos
	parent.add_child(mi)
	return mi

func _cyl(parent: Node3D, r0: float, r1: float, h: float, pos: Vector3, m: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r0
	cm.bottom_radius = r1
	cm.height = h
	cm.radial_segments = 12
	mi.mesh = cm
	mi.material_override = m
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi

func setup(d: Dictionary) -> void:
	id = str(d.id)
	kind = str(d.kind)
	floor_y = float(d.y)
	hang_h = float(d.h)
	radius = float(d.r)
	position = Vector3(float(d.x), floor_y, 0.0)
	var steel := _mat(Color(0.32, 0.33, 0.35))
	var top := 0.0                     # altura (sobre el piso) de donde cuelga la cadena
	_obj = Node3D.new()
	add_child(_obj)
	match kind:
		"reflector":
			top = hang_h + 1.6
			# torre de iluminación al fondo, con un brazo que pasa sobre el camino de la patrulla
			_box(self, Vector3(0.3, top + 0.4, 0.3), Vector3(-1.2, (top + 0.4) * 0.5, -1.6), steel)
			_box(self, Vector3(1.6, 0.18, 0.18), Vector3(-0.5, top + 0.2, -1.6), steel)
			_box(self, Vector3(0.18, 0.18, 1.7), Vector3(0.2, top + 0.2, -0.8), steel)
			_box(_obj, Vector3(1.5, 1.0, 0.7), Vector3.ZERO, _mat(Color(0.2, 0.2, 0.22)))
			_box(_obj, Vector3(1.3, 0.8, 0.06), Vector3(0, -0.05, 0.37), _mat(Color(1.0, 0.95, 0.75), 3.0))
			var beam := _cyl(_obj, 0.6, 3.2, 6.0, Vector3(0, -3.4, 0.6), _mat(Color(1.0, 0.95, 0.7, 0.10), 0.6))
			(beam.material_override as StandardMaterial3D).transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			(beam.material_override as StandardMaterial3D).shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		"carga":
			top = 4.1
			_box(self, Vector3(0.5, 0.2, 1.4), Vector3(0, top + 0.05, -0.4), steel)
			_box(_obj, Vector3(1.8, 0.14, 1.2), Vector3(0, -0.45, 0), _mat(Color(0.45, 0.33, 0.2)))
			_box(_obj, Vector3(0.8, 0.8, 0.8), Vector3(-0.45, 0.02, 0), _mat(Color(0.55, 0.42, 0.25)))
			_box(_obj, Vector3(0.8, 0.8, 0.8), Vector3(0.45, 0.02, 0), _mat(Color(0.5, 0.38, 0.22)))
			_box(_obj, Vector3(0.7, 0.6, 0.7), Vector3(0.0, 0.72, 0), _mat(Color(0.6, 0.47, 0.28)))
		_:
			top = 4.1
			_cyl(_obj, 0.12, 0.65, 0.5, Vector3.ZERO, _mat(Color(0.18, 0.35, 0.22)))
			_box(_obj, Vector3(0.7, 0.05, 0.7), Vector3(0, -0.26, 0), _mat(Color(1.0, 0.9, 0.6), 2.5))
	_obj.position = Vector3(0, hang_h, 0)
	var chain_len := top - hang_h - 0.3
	_chain = _cyl(self, 0.035, 0.035, chain_len, Vector3(0, hang_h + 0.3 + chain_len * 0.5, 0), steel)
	# blanco del disparo: la cadena y el enganche (más grande que la cadena para que se pueda acertar con la mira)
	target = Area3D.new()
	target.collision_layer = TARGET_LAYER
	target.collision_mask = 0
	target.monitoring = false
	target.set_meta("trap", self)
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(0.32, chain_len + 0.3, 0.6)
	cs.shape = b
	target.add_child(cs)
	target.position = _chain.position
	add_child(target)

## Actores que quedarían aplastados ahora mismo (para que Lobo avise «es el momento»).
func under(actors: Array) -> Array:
	var out := []
	for a in actors:
		var ac := a as Actor
		if ac and is_instance_valid(ac) and not ac.is_dead() and absf(ac.global_position.y - floor_y) < 1.0 and absf(ac.global_position.x - global_position.x) < radius:
			out.append(ac)
	return out

func trigger() -> void:
	if fallen:
		return
	fallen = true
	_falling = true
	_chain.visible = false
	target.queue_free()
	Sfx.play("chain_snap", global_position + Vector3.UP * hang_h, 2.0, 1.0, 10.0)

func _physics_process(delta: float) -> void:
	if not _falling:
		return
	_vy -= 22.0 * delta
	_obj.position.y += _vy * delta
	_obj.rotation.z += delta * 0.6
	if _obj.position.y <= 0.35:
		_obj.position.y = 0.35
		_falling = false
		_land()

func _land() -> void:
	var gp := global_position + Vector3.UP * 0.3
	Sfx.play("heavy_crash", gp, 4.0, 1.0, 18.0)
	Fx.emit("spark", gp, Vector3.UP, 1.0)
	Fx.emit("dust", gp, Vector3.UP, 1.0)
	TimeFx.shake(0.5)
	var victims := under(get_tree().get_nodes_in_group("enemies"))
	for p in get_tree().get_nodes_in_group("player"):
		victims.append_array(under([p]))
	for a in victims:
		var ac := a as Actor
		var hp := ac.global_position + Vector3.UP * 1.5
		ac.take_damage({"type": "impact", "damage": 600.0, "zone": "head", "bone": "mixamorig_Head", "point": hp, "dir": Vector3.DOWN,
			"speed": 14.0, "sniper": true, "trap": id})
	_obj.rotation.z = 0.25
	fell.emit(victims)
