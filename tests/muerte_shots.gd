extends Node
## MUERTE PESADA en el laboratorio (sin cámara lenta): fotos cada 0,4 s de tres casos y cuánto tarda la cadera en llegar al piso.
##   1. un tiro al pecho que mata;
##   2. igual, y le siguen disparando mientras cae (cada tiro lo frena un instante);
##   3. muere y se le vuelan las dos piernas: tiene que caer al piso, no quedar parado en el aire.
## También comprueba que el juego no entra en cámara lenta (Engine.time_scale vuelve a 1 enseguida) y que el miembro cortado tiene color.
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --fixed-fps 60 --path . --rendering-driver opengl3 tests/muerte_shots.tscn -- <carpeta>
const GameS := preload("res://systems/core/c90_game.gd")
const HMap := preload("res://systems/map/laboratorio_map.gd")
const Opt := preload("res://systems/map/c90_options.gd")
var g

func _shot(out: String, name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, name])

func _tiro(npc, zona: String, hueso := "", dmg := 400.0) -> void:
	var hb: Area3D = null
	for h in npc.hitboxes:
		if (hueso == "" and str(h.get_meta("zone", "")) == zona) or (hueso != "" and str(h.get_meta("bone", "")) == hueso):
			hb = h
	if hb == null:
		print("sin zona ", zona, " ", hueso)
		return
	var p: Vector3 = hb.global_position
	var d: Vector3 = (p - (g.player.global_position + Vector3.UP * 1.4)).normalized()
	npc.take_damage({"point": p - d * 0.15, "normal": -d, "dir": d, "damage": dmg, "shooter": g.player, "kind": "bullet", "type": "bullet",
		"zone": zona, "bone": hb.get_meta("bone", ""), "speed": 900.0, "distance": 5.0, "pellets": 1, "penetration": 1.0, "ammo": "", "ammo_fx": {}, "index": 0})
	var Manchas := preload("res://systems/map/c90_blood.gd")          # la misma sangre que pone C90Shots al disparar
	Manchas.splat(g, p, d, dmg)
	Manchas.wall_spray(g, g.get_world_3d().direct_space_state, p, d, dmg)

func _cadera(npc) -> float:
	var sk: Skeleton3D = npc.skel
	var b := sk.find_bone("mixamorig_Hips")
	return (sk.global_transform * sk.get_bone_global_pose(b).origin).y - npc.global_position.y

func _caso(out: String, nombre: String, npc, extra: Callable) -> void:
	g.player.global_position = npc.global_position + Vector3(0, 0, 5.0)
	g.player.aim_dir = Vector2(0, 1)
	for k in 40:
		await get_tree().process_frame
	var t0: float = npc._time
	var piso := -1.0
	var lento_max := 1.0
	_tiro(npc, "torso")
	var foto := 0.0
	var n := 0
	while true:
		var t: float = npc._time - t0                     # tiempo de JUEGO (en el contenedor se dibuja a pocos cuadros por segundo)
		if t >= foto:
			print("  %s t=%.2f clip=%.2f vel=%.2f juego=%.2f cadera=%.2f" % [nombre, t, npc.ap.current_animation_position, npc.ap.speed_scale, Engine.time_scale, _cadera(npc)])
			await _shot(out, "%s_%02d_%.1fs" % [nombre, n, t])
			foto += 0.4
			n += 1
		extra.call(t)
		var h := _cadera(npc)
		if piso < 0.0 and h < 0.35:
			piso = t
		if t > 0.15:
			lento_max = minf(lento_max, Engine.time_scale)
		if t > 4.0:
			break
		await get_tree().process_frame
	print("%s: cadera en el piso a los %.2f s · clip %s · velocidad del juego mínima después del golpe %.2f · cadera final %.2f m" % [
		nombre, piso, npc.ap.current_animation, lento_max, _cadera(npc)])

func _huesos(npc) -> Array:
	var sk: Skeleton3D = npc.skel
	var out := []
	for n in ["Head", "Spine2", "LeftHand", "RightHand", "LeftFoot", "Hips"]:
		out.append(sk.global_transform * sk.get_bone_global_pose(sk.find_bone("mixamorig_" + n)).origin)
	return out

## Un tiro a un hueso del cuerpo tirado: cuánto se mueve (la parte que más) en el medio segundo siguiente. Las poses con los golpes se leen
## en skeleton_updated (los modificadores se deshacen después de dibujar).
var _pose := []
func _tiro_medido(out: String, npc, hueso: String) -> void:
	var leer := func(): _pose = _huesos(npc)
	npc.skel.skeleton_updated.connect(leer)
	for k in 30:
		await get_tree().process_frame
	var antes: Array = _pose.duplicate()
	_tiro(npc, "torso", hueso, 34.0)
	var mayor := 0.0
	for k in 30:
		await get_tree().process_frame
		for i in antes.size():
			mayor = maxf(mayor, (_pose[i] as Vector3).distance_to(antes[i]))
		if k == 4:
			await _shot(out, "d_en_piso_%s" % hueso.trim_prefix("mixamorig_"))
	npc.skel.skeleton_updated.disconnect(leer)
	print("EN EL PISO, tiro a %s: la parte que más se movió: %.2f m" % [hueso.trim_prefix("mixamorig_"), mayor])

func _revisar_sangre() -> void:
	var Manchas := preload("res://systems/map/c90_blood.gd")
	var total := 0
	var flotan := 0
	for mi in g.find_children("*", "MeshInstance3D", true, false) + get_tree().root.find_children("*", "MeshInstance3D", true, false):
		if Manchas._mat == null or mi.material_override != Manchas._mat or not mi.visible or mi.mesh == null:
			continue
		total += 1
		var p: Vector3 = mi.global_position
		if (mi.mesh as QuadMesh).orientation == PlaneMesh.FACE_Y:
			var y: float = Manchas.piso_bajo(p)
			if is_nan(y) or absf(p.y - y) > 0.05:
				flotan += 1
	print("SANGRE: %d manchas, %d de piso en el aire" % [total, flotan])
	# en el piso de arriba la mancha tiene que quedar arriba (antes iba siempre a altura 0)
	var ok: bool = Manchas.stain(g, Vector3(37, 5.8, 5.5), 0.3)
	print("SANGRE piso de arriba: ", "dibujada a y=%.2f" % (Manchas._ring[(Manchas._i - 1 + Manchas.MAX) % Manchas.MAX] if Manchas._ring.size() >= Manchas.MAX else Manchas._ring[-1]).global_position.y if ok else "no entró")

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	Opt.load_opts()
	g = GameS.new()
	g.map_script = HMap
	g.map_estilo = "laboratorio"
	add_child(g)
	await get_tree().create_timer(1.0).timeout
	g.controller.set_physics_process(false)
	var vivos := []
	for a in g.npcs:
		if is_instance_valid(a):
			vivos.append(a)
	# 1) tiro al pecho
	await _caso(out, "a_pecho", vivos[0], func(_t): pass)
	# 2) le siguen disparando mientras cae (un tiro cada 0,25 s durante 1,5 s)
	var prox := [0.25]
	var n2 = vivos[1]
	await _caso(out, "b_sigue_tirando", n2, func(t):
		if t >= prox[0] and t < 1.5:
			prox[0] += 0.25
			_tiro(n2, "torso", "", 30.0))
	# 3) sin las dos piernas: muslos volados apenas cae
	var n3 = vivos[2]
	var hecho := [false]
	await _caso(out, "c_sin_piernas", n3, func(t):
		if t >= 0.2 and not hecho[0]:
			hecho[0] = true
			Dismember.sever(n3, "mixamorig_LeftUpLeg", {"dir": Vector3.LEFT, "damage": 120.0})
			Dismember.sever(n3, "mixamorig_RightUpLeg", {"dir": Vector3.RIGHT, "damage": 120.0}))
	# 4) tiros con el cuerpo YA en el piso: ¿se mueve con cada impacto?
	var n4 = vivos[0]
	g.player.global_position = n4.global_position + Vector3(0, 0, 3.0)
	g.player.aim_dir = Vector2(0, 1)
	g.player.pitch = deg_to_rad(-18.0)
	for k in 40:
		await get_tree().process_frame
	for hueso in ["mixamorig_Spine2", "mixamorig_Head", "mixamorig_LeftLeg", "mixamorig_RightArm"]:
		await _tiro_medido(out, n4, hueso)
	n4.ap.pause()                                                    # con la animación frenada también tiene que sacudirse
	await _tiro_medido(out, n4, "mixamorig_Hips")
	var vivo = null
	for a in g.npcs:
		if is_instance_valid(a) and a.state != Actor.State.DEAD:
			vivo = a
			break
	if vivo:
		g.player.global_position = vivo.global_position + Vector3(0, 0, 3.0)
		vivo.health = 1000.0
		for k in 30:
			await get_tree().process_frame
		await _tiro_medido(out, vivo, "mixamorig_Spine2")
		print("(el último es con el enemigo VIVO: %s)" % (vivo.state != Actor.State.DEAD))
	g.player.pitch = 0.0
	_revisar_sangre()
	var sl = Blood.instance
	var ch := 0
	for mi in sl._stains:
		if mi.visible and mi.material_override == sl._pool_mat:
			ch += 1
			print("CHARCO en y=%.2f tamaño %.2f" % [mi.global_position.y, mi.global_basis.get_scale().x])
	print("SANGRE script=", sl.get_script().resource_path.get_file(), " charcos=", ch)
	var cam := Camera3D.new()                                        # los cuerpos y su charco, vistos desde arriba
	g.add_child(cam)
	var antes: Camera3D = get_viewport().get_camera_3d()
	var i := 0
	for mi in sl._stains:
		if mi.visible and mi.material_override == sl._pool_mat:
			g.player.global_position = mi.global_position + Vector3(0, 0, 3.0)
			cam.global_position = mi.global_position + Vector3(0, 2.2, 1.2)
			cam.look_at(mi.global_position)
			cam.make_current()
			for k in 60:
				await get_tree().process_frame
			cam.make_current()
			for a in g.npcs:
				if is_instance_valid(a) and a.global_position.distance_to(mi.global_position) < 2.5:
					print("CUERPO junto al charco %d: visible=%s estado muerto=%s" % [i, a.visible, a.state == Actor.State.DEAD])
			await _shot(out, "e_charco_%d" % i)
			i += 1
	antes.make_current()
	cam.queue_free()
	for l in g.get_children():
		if l is Limb:
			var mi: MeshInstance3D = (l as Limb).suit
			var m: Material = mi.mesh.surface_get_material(0)
			print("MIEMBRO shader=", (m as ShaderMaterial).shader.resource_path.get_file() if m is ShaderMaterial else "-")
	get_tree().quit()
