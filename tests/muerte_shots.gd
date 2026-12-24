extends Node
## MUERTE en el laboratorio (animación y después c90_trapo): fotos de costado cada 0,3 s de cinco casos y cuánto tarda la cadera en llegar al piso.
##   1. un tiro al pecho que mata;
##   2. igual, y le siguen disparando mientras cae (cada tiro lo afloja antes);
##   3. tiro a la cabeza;
##   4. muere y se le vuelan las dos piernas.
## Mide además: cuánto retrocede, si queda dormido (sin costo), largo de los huesos y si quedó metido en el piso o en un mueble. Comprueba que el juego no entra en cámara lenta (Engine.time_scale vuelve a 1 enseguida) y que el miembro cortado tiene color.
##   5. en la escalera; además tiros al cuerpo caído, la sangre y la muerte del jugador (costo de la física).
##   xvfb-run -a -s "-screen 0 480x360x24" godot --fixed-fps 60 --path . --rendering-driver opengl3 --resolution 480x360 tests/muerte_shots.tscn -- <carpeta> [casos, p. ej. 1,4,5]
## (Las animaciones de muerte una por una: tests/muertes.tscn.)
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

## Cámara de costado, mirando el cuerpo (el juego sigue con la suya para todo lo demás).
func _camara_costado(npc) -> Camera3D:
	var cam := Camera3D.new()
	g.add_child(cam)
	var p: Vector3 = npc.global_position
	var lado := Vector3(1, 0, 0)
	for d in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0.7, 0, 0.7), Vector3(-0.7, 0, 0.7)]:
		var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 1.2, p + Vector3.UP * 1.2 + d * 3.0, 1)
		if g.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			lado = d
			break
	cam.global_position = p + lado * 2.8 + Vector3.UP * 1.7
	cam.look_at(p + Vector3(0, 0.6, -0.4))
	cam.fov = 55.0
	return cam

func _caso(out: String, nombre: String, npc, zona: String, extra: Callable) -> void:
	g.player.global_position = npc.global_position + Vector3(0, 0, 4.0)
	g.player.aim_dir = Vector2(0, 1)
	for k in 40:
		await get_tree().process_frame
	var cam := _camara_costado(npc)
	var de_juego: Camera3D = get_viewport().get_camera_3d()
	cam.make_current()
	var t0: float = npc._time
	var piso := -1.0
	var lento_max := 1.0
	var inicio: Vector3 = npc.global_position
	_tiro(npc, zona)
	var foto := 0.0
	var n := 0
	var trapo = npc.trapo
	while true:
		var t: float = npc._time - t0                     # tiempo de JUEGO (en el contenedor se dibuja a pocos cuadros por segundo)
		if t >= foto and n < 9:
			cam.make_current()
			if trapo.activo:
				cam.look_at(trapo.x[0] + Vector3(0, 0.3, 0))
			await _shot(out, "%s_%02d_%.1fs" % [nombre, n, t])
			foto += 0.3
			n += 1
		extra.call(t)
		if trapo.activo and piso < 0.0 and trapo.x[0].y - inicio.y < 0.3:
			piso = t
		if t > 0.15:
			lento_max = minf(lento_max, Engine.time_scale)
		if t > 4.2:
			break
		await get_tree().process_frame
	var x: PackedVector3Array = trapo.x
	var peor := 0.0
	for u in trapo._uniones:
		if float(u[3]) >= 1.0 and not trapo._sin[u[0]] and not trapo._sin[u[1]]:
			peor = maxf(peor, absf(x[u[0]].distance_to(x[u[1]]) - float(u[2])))
	var Manchas := preload("res://systems/map/c90_blood.gd")
	var adentro := 0.0
	for i in x.size():
		if not trapo._sin[i]:
			adentro = maxf(adentro, maxf(Manchas.empujar(x[i], 0.0).distance_to(x[i]), inicio.y - x[i].y))
	print("%s: activo %s · cadera en el piso a los %.2f s · corrió %.2f m · cadera %.2f m, cabeza %.2f m · dormido %s · peor hueso %.3f m · metido %.2f m · juego %.2f" % [
		nombre, trapo.activo, piso, Vector2(x[0].x - inicio.x, x[0].z - inicio.z).length(), x[0].y - inicio.y, x[3].y - inicio.y, trapo.dormido, peor, adentro, lento_max])
	cam.fov = 45.0                                                   # primer plano desde arriba: nada deformado
	cam.global_position = trapo.x[0] + Vector3(0.5, 2.3, 0.9)
	cam.look_at(trapo.x[1])
	cam.make_current()
	await _shot(out, "z_cerca_%s" % nombre)
	de_juego.make_current()
	cam.queue_free()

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
			await _shot(out, "f_en_piso_%s" % hueso.trim_prefix("mixamorig_"))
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
	# ninguna marca de herida se puede ver a través de una pared o un mueble
	var atraviesan := 0
	var heridas := 0
	for a in g.npcs + [g.player]:
		if is_instance_valid(a):
			for att in a.get_meta("wound_holes", []):
				if is_instance_valid(att):
					for mi in (att as Node).get_children():
						heridas += 1
						if (mi as MeshInstance3D).material_override is StandardMaterial3D:
							atraviesan += 1
	print("HERIDAS: %d marcas, %d se ven a través de las paredes" % [heridas, atraviesan])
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
	var casos: PackedStringArray = args[1].split(",") if args.size() > 1 else PackedStringArray(["1", "2", "3", "4", "5"])
	# 1) tiro al pecho
	if casos.has("1"): await _caso(out, "a_pecho", vivos[0], "torso", func(_t): pass)
	# 2) le siguen disparando mientras cae (un tiro cada 0,25 s durante 1,5 s)
	var prox := [0.25]
	var n2 = vivos[1]
	if casos.has("2"): await _caso(out, "b_sigue_tirando", n2, "torso", func(t):
		if t >= prox[0] and t < 1.5:
			prox[0] += 0.25
			_tiro(n2, "torso", "", 30.0))
	# 3) a la cabeza
	if casos.has("3"): await _caso(out, "c_cabeza", vivos[2], "head", func(_t): pass)
	# 4) sin las dos piernas: muslos volados apenas cae
	var n3 = vivos[3 % vivos.size()]
	var hecho := [false]
	if casos.has("4"): await _caso(out, "d_sin_piernas", n3, "torso", func(t):
		if t >= 0.2 and not hecho[0]:
			hecho[0] = true
			Dismember.sever(n3, "mixamorig_LeftUpLeg", {"dir": Vector3.LEFT, "damage": 120.0})
			Dismember.sever(n3, "mixamorig_RightUpLeg", {"dir": Vector3.RIGHT, "damage": 120.0}))
	# 5) en la escalera: a mitad de un tramo, empujado cuesta abajo
	var r: Dictionary = g.map.d.rampas[0]
	var PasosS := preload("res://systems/audio/c90_pasos.gd")
	var rc: Array = r.rect
	var n5 = null
	for a in g.npcs:
		if is_instance_valid(a) and a.state != Actor.State.DEAD:
			n5 = a
			break
	if n5 and casos.has("5"):
		var z_m := (float(rc[1]) + float(rc[3])) * 0.5
		var x_m := (float(rc[0]) + float(rc[2])) * 0.5
		var y_m := 1e9
		var ref: Array = PasosS.rampas[0]
		y_m = lerpf(ref[5], ref[7], clampf((z_m - ref[4]) / (ref[6] - ref[4]), 0.0, 1.0))
		n5.global_position = Vector3(x_m, y_m, z_m)
		for k in 30:
			await get_tree().physics_frame
		print("ESCALERA rampa ", ref, " · operador en y=%.2f" % n5.global_position.y)
		await _caso(out, "e_escalera", n5, "torso", func(_t): pass)
		var x5: PackedVector3Array = n5.trapo.x
		var peor := 0.0
		for i in x5.size():
			var alto := x5[i].y - PasosS.altura(x5[i].x, x5[i].z, x5[i].y - 0.2)
			if alto > 0.45:
				print("  asoma ", preload("res://systems/actor/c90_trapo.gd").PUNTO[i], " en ", x5[i], " (%.2f m sobre lo de abajo) · choca con algo: %s" % [alto, preload("res://systems/map/c90_blood.gd").empujar(x5[i], 0.03) != x5[i]])
			peor = maxf(peor, alto)
		print("ESCALERA: punto más alto sobre su piso %.2f m · cadera y=%.2f" % [peor, x5[0].y])
	if not casos.has("1"):
		get_tree().quit()
		return
	# 4) tiros con el cuerpo YA en el piso: ¿se mueve con cada impacto?
	var n4 = vivos[0]
	g.player.global_position = n4.global_position + Vector3(0, 0, 3.0)
	g.player.aim_dir = Vector2(0, 1)
	g.player.pitch = deg_to_rad(-18.0)
	for k in 40:
		await get_tree().process_frame
	for hueso in ["mixamorig_Spine2", "mixamorig_Head", "mixamorig_LeftLeg", "mixamorig_RightArm"]:
		await _tiro_medido(out, n4, hueso)
	await _tiro_medido(out, n4, "mixamorig_Hips")                     # ya dormido: tiene que despertarse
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
	# 6) muere el jugador, y cuánto cuesta la física por cuadro (3 pasos) mientras el cuerpo está despierto
	var j = g.player
	j.health = 1.0
	j.take_damage({"point": j.global_position + Vector3.UP * 1.3, "dir": Vector3(0, 0, 1), "normal": Vector3(0, 0, -1), "damage": 200.0, "type": "bullet",
		"kind": "bullet", "zone": "torso", "bone": "mixamorig_Spine2", "speed": 900.0, "distance": 5.0, "penetration": 1.0, "ammo": "", "ammo_fx": {}, "index": 0})
	var us := Time.get_ticks_usec()
	for k in 180:
		j.trapo._simular(j.trapo._ref)
	print("JUGADOR muerto=%s trapo=%s · física: %.2f ms por cuadro (en el contenedor)" % [j.state == Actor.State.DEAD, j.trapo.activo, (Time.get_ticks_usec() - us) / 60000.0])
	for k in 90:
		await get_tree().process_frame
	for l in g.get_children():
		if l is Limb:
			var mi: MeshInstance3D = (l as Limb).suit
			var m: Material = mi.mesh.surface_get_material(0)
			print("MIEMBRO shader=", (m as ShaderMaterial).shader.resource_path.get_file() if m is ShaderMaterial else "-")
	get_tree().quit()
