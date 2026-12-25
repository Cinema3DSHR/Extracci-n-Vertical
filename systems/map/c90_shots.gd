extends RefCounted
## Disparos del mapa C90 (vista cenital): rayo de impacto instantáneo en 3D (a la velocidad de una bala de fusil cruza la casa en milésimas de segundo) +
## una estela que se apaga rápido. Los impactos usan EXACTAMENTE lo mismo que Ballistics: zonas de impacto (Area3D con meta «actor»), `take_damage(info)`
## con el mismo diccionario, efectos de carne / hormigón y atravesar partes finas del cuerpo. Ballistics no sirve aquí: fuerza z = 0 (plano 2.5D).
const Blood3 := preload("res://systems/map/c90_blood.gd")
const Opt := preload("res://systems/map/c90_options.gd")
const MASK := 1 | 4 | 8 | 16              ## 16 = pisos y escaleras
const MAX_RANGE := 130.0            ## el mapa más largo de punta a punta
const VIDRIOS := preload("res://systems/torre/vidrios.gd")
const LENTE := preload("res://systems/actor/lente.gd")
const IMP := preload("res://systems/audio/impactos.gd")
static var _mat: StandardMaterial3D
static var oyente                   ## el jugador (c90_game): escucha las balas que le pasan cerca
static var baked := false
static var inclinado := false       ## cámara inclinada (mapa horneado): las paredes se ven de costado, impactos y sangre van en su cara real

static func fire(tree: SceneTree, from: Vector3, dir: Vector3, damage: float, shooter: Node, exclude: Array, opts := {}) -> void:
	dir = dir.normalized()
	inclinado = baked
	var space := (shooter as Node3D).get_world_3d().direct_space_state
	var ex := exclude.duplicate()
	var pen := float(opts.get("penetration", 2.0))
	var rng := float(opts.get("range", 0.0))
	var dmg := damage
	var p := from
	var end := from + dir * MAX_RANGE
	for _i in 6:
		var q := PhysicsRayQueryParameters3D.create(p, from + dir * MAX_RANGE, MASK)
		q.collide_with_areas = true
		q.exclude = ex
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			break
		var col: Object = hit.collider
		var point: Vector3 = hit.position
		var normal: Vector3 = hit.normal
		if rng > 0.0:
			var dd := point.distance_to(from)
			if dd > rng:
				dmg *= lerpf(1.0, 0.5, clampf((dd - rng) / rng, 0.0, 1.0))
				rng = 0.0
		var info := {"distance": point.distance_to(from), "pellets": int(opts.get("pellets", 1)), "point": point, "normal": normal, "dir": dir, "damage": dmg,
			"shooter": shooter, "kind": "bullet", "ammo": str(opts.get("ammo", "std")), "ammo_fx": opts.get("ammo_fx", {}), "speed": float(opts.get("speed", 900.0)), "index": -1}
		if col is Area3D and (col as Area3D).has_meta("actor"):
			var actor: Node = (col as Area3D).get_meta("actor")
			if actor == shooter or (shooter is Actor and actor is Actor and (shooter as Actor).team == (actor as Actor).team and (shooter as Actor).team != 0):
				ex.append(hit.rid)
				p = point + dir * 0.01
				continue
			info["zone"] = (col as Area3D).get_meta("zone", "torso")
			info["bone"] = (col as Area3D).get_meta("bone", "")
			info["type"] = "bullet"
			info["ricochet"] = false
			info["penetration"] = pen
			if is_instance_valid(actor) and actor.has_method("take_damage"):
				if actor.process_mode == Node.PROCESS_MODE_DISABLED:
					actor.process_mode = Node.PROCESS_MODE_INHERIT          # estaba dormido por lejanía: que sienta el tiro (y que caiga si se muere)
				actor.take_damage(info)
			if int(info.get("freno", -1)) == 2:                   # la placa o el casco la frenó: sin sangre y no sigue hacia el que está atrás
				end = point
				break
			Fx.impact(point, -dir, "flesh")
			var root: Node = tree.current_scene if tree.current_scene else tree.root
			Blood3.splat(root, point, dir, dmg)
			if inclinado:
				Blood3.wall_spray(root, space, point, dir, dmg)
			IMP.cuerpo(str(info.zone), point, shooter)
			var thin: bool = str(info.zone) in ["head", "neck", "arm", "leg", "hand", "foot"]
			if thin and pen >= 2.5:
				pen -= 2.5
				dmg *= 0.6
				ex.append(hit.rid)
				p = point + dir * 0.03
				continue
			end = point
			break
		var mat: String = IMP.material(col, int(hit.shape), point)
		if absf(normal.y) < 0.6 and not inclinado:
			# pared: desde arriba sólo se ve su borde. La marca va sobre el borde superior (a ras del plano que dibuja el render), no a 1 m de altura
			var foot := Vector3(point.x, 0.0, point.z)
			Fx.emit("dust", foot + Vector3(0, 0.25, 0), Vector3.UP, 0.6)
			Fx.mark(foot + Vector3(0, 0.02, 0), Vector3.UP)
		else:
			if IMP.efecto(mat) == "suave":                    # tela, tierra: polvo y nada de chispas
				Fx.emit("dust", point, normal)
				Fx.mark(point, normal)
			else:
				Fx.impact(point, normal, IMP.efecto(mat))
		IMP.pega(mat, point, normal, dir, shooter)
		end = point
		break
	if VIDRIOS.yo != null:                                    # las ventanas que cruzó (Nightfall)
		VIDRIOS.yo.tiro(from, end, damage, shooter)
	var boca = opts.get("boca")
	_trace(tree, boca if boca is Vector3 else from, end, boca is Vector3)
	# la que te pasa cerca: silbido y susto (sólo si no te dio y no es de tu equipo)
	if oyente != null and is_instance_valid(oyente) and shooter != oyente and oyente.state != Actor.State.DEAD and not (shooter is Actor and (shooter as Actor).team == oyente.team):
		var cab: Vector3 = oyente.global_position + Vector3(0, 1.55 if oyente.posture == "stand" else 0.95, 0)
		var cerca := Geometry3D.get_closest_point_to_segment(cab, from, end)
		var dc := cerca.distance_to(cab)
		if dc < IMP.PASA_M and dc > 0.18 and cerca.distance_to(from) > 1.5:
			IMP.pasa(cerca, dc, shooter)
			if dc < 1.4:
				oyente.rozo(dc)

static func _trace(tree: SceneTree, a: Vector3, b: Vector3, propia := false) -> void:
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_mat.albedo_color = Color(1.0, 0.85, 0.5, 0.9)
	var l := maxf(a.distance_to(b), 0.01)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.025, 0.025, l)
	mi.mesh = bm
	mi.material_override = _mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("no_tech", true)
	if propia:                                                  # la que sale de tu arma en 1.ª persona no se ve por la lente de la mira: ampliada tapaba el blanco
		mi.layers = LENTE.CAPA
	tree.current_scene.add_child(mi) if tree.current_scene else tree.root.add_child(mi)
	mi.global_transform = Transform3D(Basis.looking_at((b - a) / l, Vector3.UP), (a + b) * 0.5)
	var tw := tree.create_tween()
	tw.tween_property(mi, "scale:x", 0.2, 0.07)
	tw.parallel().tween_property(mi, "scale:y", 0.2, 0.07)
	tw.tween_callback(mi.queue_free)
