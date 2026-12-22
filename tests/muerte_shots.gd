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
	for l in g.get_children():
		if l is Limb:
			var mi: MeshInstance3D = (l as Limb).suit
			var m: Material = mi.mesh.surface_get_material(0)
			print("MIEMBRO shader=", (m as ShaderMaterial).shader.resource_path.get_file() if m is ShaderMaterial else "-")
	get_tree().quit()
