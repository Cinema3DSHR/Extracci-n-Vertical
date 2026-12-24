extends Node
## MUERTES en la partida: muchos tiros que matan (de frente, de atrás, de costado, al vientre, a la cabeza, agachado, corriendo, contra una pared, con más
## tiros mientras cae) y cómo queda el cuerpo: cuánto tarda en llegar al piso, cuántos brazos y piernas quedan cruzados uno adentro del otro, qué se
## separó de los huesos y qué quedó metido en una pared.
##   godot --headless --fixed-fps 60 --path . tests/muertes.tscn -- <carpeta de fotos | -> [caso,caso… | lista | lista:1/4] [repeticiones] [paso de las fotos]
const GameS := preload("res://systems/core/c90_game.gd")
const Manchas := preload("res://systems/map/c90_blood.gd")
## <caso>=<clip>: esa muerte y no otra. Con fotos, la última es de arriba.
const CASOS := {"frente": [0, "torso", "Spine2"], "vientre": [0, "torso", "Spine"], "atras": [180, "torso", "Spine2"], "izquierda": [90, "torso", "Spine2"],
	"derecha": [-90, "torso", "Spine2"], "cabeza": [0, "head", "Head"], "cabeza_atras": [180, "head", "Head"], "corre": [180, "torso", "Spine2"], "agachado": [0, "torso", "Spine2"],
	"pared": [0, "torso", "Spine2"], "rafaga": [0, "torso", "Spine2"], "explosion": [0, "torso", "Spine2"], "tendido": [180, "torso", "Spine2"]}
## partes que no pueden quedar una adentro de la otra: [a, b, c, d, juego entre los ejes]
const PARES := [[5, 6, 10, 11], [5, 6, 11, 12], [5, 6, 13, 14], [5, 6, 14, 15], [8, 9, 10, 11], [8, 9, 11, 12], [8, 9, 13, 14], [8, 9, 14, 15], [5, 6, 8, 9], [4, 5, 7, 8],
	[11, 12, 14, 15], [10, 11, 13, 14], [5, 6, 0, 1], [8, 9, 0, 1]]
var g
var n
func _tiro(zona: String, hueso: String, d: Vector3, dmg: float, tipo := "bullet") -> void:
	var p: Vector3 = n.skel.global_transform * n.skel.get_bone_global_pose(n.skel.find_bone("mixamorig_" + hueso)).origin
	n.take_damage({"point": p - d * 0.12, "normal": -d, "dir": d, "damage": dmg, "shooter": g.player, "kind": "bullet", "type": tipo, "zone": zona, "bone": "mixamorig_" + hueso,
		"speed": 900.0, "distance": 5.0, "pellets": 1, "penetration": 1.0, "ammo": "", "ammo_fx": {}, "index": 0})
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var fotos: String = "" if a.is_empty() or a[0] == "-" else a[0]
	var casos: Array = Array(a[1].split(",")) if a.size() > 1 and a[1] != "todos" else CASOS.keys()
	var rep := int(a[2]) if a.size() > 2 else 1
	var paso := float(a[3]) if a.size() > 3 else 1.0      # fotos más seguidas: 0.1 = cada 25 ms
	if fotos != "": DirAccess.make_dir_recursive_absolute(fotos)
	seed(7)
	g = GameS.new()
	add_child(g)
	for i in 40: await get_tree().physics_frame
	g.controller.set_physics_process(false)
	for q in g.npcs:
		if is_instance_valid(q) and n == null: n = q
	for q in g.npcs.duplicate():
		if q != n and is_instance_valid(q):
			q.queue_free()
	g.npcs = [n]
	for c in n.died.get_connections(): n.died.disconnect(c.callable)
	g.set_process(false)                              # que no lo releve por otro mientras se mide
	g.set_physics_process(false)
	for c in n.get_children():
		if c.has_method("setup") or str(c.name).to_lower().contains("bot"): c.set_physics_process(false)
	g.player.global_position = Vector3(37, 0, 22)
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 50.0
	var SET := preload("res://systems/actor/c90_anim_set.gd")
	var cruces := 0
	var total := 0
	if a.size() > 1 and a[1].begins_with("lista"):        # cada muerte de la lista una vez: lista o lista:1/4
		casos = []
		var parte := a[1].get_slice(":", 1).split("/") if a[1].contains(":") else PackedStringArray(["1", "1"])
		for i in SET.DEATHS.size():
			var m: Array = SET.DEATHS[i]
			if i % int(parte[1]) != int(parte[0]) - 1: continue
			var tg: Array = m[2]
			casos.append(("agachado" if tg.has("agachado") else ("tendido" if tg.has("tendido") else ("corre" if tg.has("corre") else ("atras" if absf(m[1]) < 50 else ("frente" if absf(m[1]) > 110 else ("izquierda" if m[1] > 0 else "derecha")))))) + "=" + m[0])
	for ca in casos:
		var caso: String = ca.get_slice("=", 0)
		SET.forzada = ca.get_slice("=", 1) if ca.contains("=") else ""
		for r in rep:
			var q: Array = CASOS[caso]
			var lugar := Vector3(37, 0, 15)
			if caso == "pared":                                   # de espaldas a la pared más cercana
				for k in 60:
					if Manchas.empujar(lugar + Vector3(0, 1, 0), 0.3) != lugar + Vector3(0, 1, 0): break
					lugar.x += 0.1
				lugar.x -= 0.35
			if not n.revivir(lugar): print("no revivió ", n.severed)
			n.protegido = 0.0
			n.model.position = Vector3.ZERO
			var mira := Vector3(-1, 0, 0) if caso == "pared" else Vector3(0, 0, 1)
			n.aim_dir = Vector2(mira.x, -mira.z)
			n._yaw = atan2(mira.x, mira.z)
			for k in 45:
				n.inp.move = Vector2(0, 1) if caso == "corre" else Vector2.ZERO
				n.inp.fire = false
				n.aim_dir = Vector2(mira.x, -mira.z)
				n.inp.crouch = caso == "agachado"
				if caso == "tendido": n.posture = "prone"
				await get_tree().physics_frame
			var m: Vector3 = n.model.global_basis.z
			var d := (-m).rotated(Vector3.UP, deg_to_rad(q[0]))
			var ini: Vector3 = n.global_position
			n.health = 20.0
			_tiro(q[1], q[2], d, 130.0, "blast" if caso == "explosion" else "bullet")
			var t := 0.0
			var piso := -1.0
			var foto := 0
			var salto := 0.0
			var ant: PackedVector3Array = []
			while t < 3.6:
				await get_tree().process_frame
				t += 1.0 / 60.0
				var x: PackedVector3Array = n.trapo.x
				if caso == "rafaga" and t < 0.9 and int(t * 60.0) % 7 == 0: _tiro(q[1], q[2], d, 30.0)
				if piso < 0.0 and x[0].y - ini.y < 0.3: piso = t
				if not ant.is_empty():
					for i in x.size(): salto = maxf(salto, x[i].distance_to(ant[i]))
				ant = x.duplicate()
				if fotos != "":
					var c0 := Vector3(x[0].x, ini.y + 0.6, x[0].z)
					var der := m.cross(Vector3.UP)
					cam.global_position = c0 + (der * 2.6 + m * 0.9 + Vector3.UP * 0.9)
					if foto == 8:                                     # la última, de arriba
						c0.y = ini.y
						cam.global_position = c0 + Vector3(0.05, 2.6, 0.7)
					cam.look_at(c0)
					cam.make_current()
					if (t >= 0.05 + foto * 0.25 * paso and foto < 8) or (foto == 8 and t > 3.5):
						await RenderingServer.frame_post_draw
						get_viewport().get_texture().get_image().save_png("%s/%s%d_%d.png" % [fotos, SET.forzada if SET.forzada != "" else caso, r, foto])
						foto += 1
			var x: PackedVector3Array = n.trapo.x
			var cz := 0
			var det := ""
			for p in PARES:
				var pp := Geometry3D.get_closest_points_between_segments(x[p[0]], x[p[1]], x[p[2]], x[p[3]])
				var lim := 0.085 if p[2] != 0 else 0.13
				if pp[0].distance_to(pp[1]) < lim:
					cz += 1
					det += " %s-%s(%.0f)" % [["PEL", "PEC", "CUE", "CAB", "HOI", "COI", "MAI", "HOD", "COD", "MAD", "CAI", "ROI", "PII", "CAD", "ROD", "PID"][p[0]],
						["PEL", "PEC", "CUE", "CAB", "HOI", "COI", "MAI", "HOD", "COD", "MAD", "CAI", "ROI", "PII", "CAD", "ROD", "PID"][p[2]], pp[0].distance_to(pp[1]) * 100.0]
			var adentro := 0.0
			for i in x.size(): adentro = maxf(adentro, Manchas.empujar(x[i], 0.02).distance_to(x[i]))
			var estira := 0.0
			for u in n.trapo._uniones:
				if float(u[3]) >= 1.0: estira = maxf(estira, absf(x[u[0]].distance_to(x[u[1]]) / float(u[2]) - 1.0))
			cruces += cz
			total += 1
			print("M %-13s %-20s piso %.2f s · quieto %s · corrió %.2f · cruzados %d%s · hueso estirado %.0f %% · en pared %.0f cm · salto %.0f cm/cuadro" % [caso, n.ap.assigned_animation, piso, n.trapo.dormido, Vector2(x[0].x - ini.x, x[0].z - ini.z).length(), cz, det,
				estira * 100.0, adentro * 100.0, salto * 100.0])
	for fase in 2:                                      # costo de la física: mientras manda el clip y ya flojo (3 pasos por cuadro)
		n.trapo.dormido = false
		n.trapo._afloja = 1e9 if fase == 0 else 0.0
		n.trapo.fuerza = 1.0
		n.trapo.suelto = false
		n.trapo._t = 0.1
		var us := Time.get_ticks_usec()
		for k in 150:
			n.trapo._leer_clip(n.skel, 1.0 / 60.0)
			for j in 2:
				n.trapo._simular(n.trapo._ref)
		print("COSTO por cuadro %s: %.2f ms (en el contenedor)" % [["con el clip", "ya flojo"][fase], (Time.get_ticks_usec() - us) / 150000.0])
	print("MUERTES: %d · miembros cruzados %d (%.2f por cuerpo)" % [total, cruces, float(cruces) / total])
	get_tree().quit()
