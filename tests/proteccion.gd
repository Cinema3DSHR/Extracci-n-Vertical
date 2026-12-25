extends Node
## PROTECCIÓN POR LADO DEL CUERPO: tiros reales (c90_shots) contra un operador con y sin equipo. Cuántos tiros aguanta y qué hizo cada pieza, por arma, distancia y lado.
##   godot --headless --fixed-fps 60 --path . tests/proteccion.tscn [-- arma arma …]
const GameS := preload("res://systems/core/c90_game.gd")
const LabMap := preload("res://systems/map/laboratorio_map.gd")
const ActorS := preload("res://systems/actor/c90_actor.gd")
const PROTE := preload("res://systems/actor/proteccion.gd")
const SHOTS := preload("res://systems/map/c90_shots.gd")
const P := "mixamorig_"
var g
var tira
var fallas := 0
const TODO := ["helmet_2", "vest_3", "lateral_1", "cuello_1", "hombros_1", "ingle_1"]

func _ready() -> void:
	g = GameS.new()
	g.map_script = LabMap
	g.map_estilo = "laboratorio"
	add_child(g)
	await get_tree().create_timer(0.5).timeout
	g.controller.set_physics_process(false)
	for e in get_tree().get_nodes_in_group("enemies"):
		e.queue_free()
	g.npcs.clear()
	tira = g.player
	tira.protegido = 999.0
	var st := StaticBody3D.new()
	var c := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(200, 1, 200)
	c.shape = b
	st.add_child(c)
	add_child(st)
	st.global_position = Vector3(0, 199.5, 0)
	var r := {}
	var solo := OS.get_cmdline_user_args()                       # armas a probar (se puede repartir en varios procesos); sin nada, todas
	for q in [["m4a1", 6.0], ["m4a1", 40.0], ["mp5_1", 6.0], ["mp5_1", 30.0], ["m1911", 8.0], ["ak47", 10.0], ["scarh", 15.0], ["sniper_1", 40.0]]:
		if not solo.is_empty() and not q[0] in solo:
			continue
		if not Firearm.all_stats().has(q[0]):
			print("no está ", q[0])
			continue
		for z in [["pecho", "Spine2", 0.0, 0.05], ["espalda", "Spine2", 180.0, 0.05], ["costado", "Spine1", 90.0, 0.02], ["cabeza", "Head", 0.0, 0.17], ["cara", "Head", 0.0, 0.045], ["nuca", "Neck", 180.0, 0.05], ["ingle", "Hips", 0.0, -0.02]]:
			var n := []
			for pz in [[], ["helmet_2", "vest_2"], TODO]:
				n.append(await _mata(q[0], q[1], z, pz))
			r["%s/%d/%s" % [q[0], q[1], z[0]]] = n
			print("%-8s %3d m  %-8s  sin nada %-24s  casco+chaleco %-34s  todo %s" % [q[0], q[1], z[0], n[0][1], n[1][1], n[2][1]])
	# lo que tiene que cumplirse
	if r.has("m4a1/40/pecho"):
		_que(r["m4a1/40/pecho"][2][0] > r["m4a1/40/pecho"][0][0] + 1.0, "el chaleco táctico aguanta más tiros de 5,56 de lejos que ir sin nada")
		_que(r["m4a1/40/pecho"][2][0] >= r["m4a1/6/pecho"][2][0], "de lejos la placa aguanta igual o más que de cerca")
	if r.has("m1911/8/pecho"):
		_que(r["m1911/8/pecho"][1][0] >= r["m1911/8/pecho"][0][0] + 2.0, "contra pistola el portaplacas salva")
		_que(r["m1911/8/cabeza"][1][0] > r["m1911/8/cabeza"][0][0], "el casco frena una pistola en la copa")
		_que(r["m1911/8/cara"][1][0] < r["m1911/8/cabeza"][1][0], "en la cara el casco no salva")
		_que(r["m1911/8/ingle"][2][0] > r["m1911/8/ingle"][1][0], "el cubre ingle salva la ingle")
	if r.has("mp5_1/6/costado"):
		_que(r["mp5_1/6/costado"][2][0] > r["mp5_1/6/costado"][0][0], "las placas laterales salvan el costado")
	print("PROTECCIÓN: %d FALLAS" % fallas)
	get_tree().quit(1 if fallas else 0)

func _que(ok: bool, t: String) -> void:
	print(("  ok    " if ok else "  FALLA ") + t)
	fallas += 0 if ok else 1

## Tiros hasta caer (promedio de 3 muertes) y qué hizo la protección en cada tiro de la primera: ■ frenó · ▪ pasó frenada · · pasó.
func _mata(arma: String, d: float, z: Array, piezas: Array) -> Array:
	var tot := 0.0
	var dib := ""
	var w = tira.weapons.get("primary")
	if w == null or w.id != arma:
		tira.weapons.clear()
		tira.give_weapon("primary", arma)
		tira.equip_now("primary")
		w = tira.weapon()
	for vez in 3:
		var a = ActorS.new()
		a.team = 9
		a.character_id = "vigia"
		g.add_child(a)
		a.global_position = Vector3(0, 200.02, 0)
		for p in piezas:
			a.armor[str(Gear.def(p).kind)] = Gear.piece(p)
		for k in 4:
			await get_tree().physics_frame
		var n := 0
		var s := ""
		while a.health > 0.0 and n < 12:
			n += 1
			var sk: Skeleton3D = a.skel
			var o: Vector3 = sk.global_transform * sk.get_bone_global_pose(sk.find_bone(P + z[1])).origin + Vector3.UP * z[3]
			var i: Vector3 = sk.global_transform * sk.get_bone_global_pose(sk.find_bone(P + "LeftUpLeg")).origin - sk.global_transform * sk.get_bone_global_pose(sk.find_bone(P + "RightUpLeg")).origin
			var fr := Vector3(i.x, 0, i.z).cross(Vector3.UP).normalized().rotated(Vector3.UP, deg_to_rad(z[2]))
			a.last_hit_info = {}
			var info := {}
			var st: Dictionary = Firearm.all_stats()[arma]
			SHOTS.fire(get_tree(), o + fr * d, -fr, float(st.damage), tira, [], {"penetration": float(st.get("penetration", 2.0)), "range": float(st.get("range", 0.0))})
			info = a.last_hit_info
			if info.is_empty():
				s += "?"
			else:
				s += ["·", "▪", "■"][int(info.get("freno", 0))] + ("*" if info.has("rota") else "") + ("(%s)" % info.zone if n == 1 and vez == 0 else "")
			for k in 2:
				await get_tree().physics_frame
		tot += n
		if vez == 0:
			dib = s
		a.queue_free()
		await get_tree().physics_frame
	return [tot / 3.0, "%.1f %s" % [tot / 3.0, dib]]
