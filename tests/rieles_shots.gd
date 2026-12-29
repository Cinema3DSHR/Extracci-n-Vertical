extends Node3D
## Fotos de los rieles: cada arma con lo que se le puso, de tres cuartos por los dos costados y de arriba. -- <carpeta> [arma,arma…]
const PZ := preload("res://systems/actor/piezas.gd")
const RI := preload("res://systems/actor/rieles.gd")
const CASOS := [["mira_holo:arr", "laser_v:izq", "linterna:der"], ["mira_prisma:arr", "mira_resp:dd", "linterna:aba"], ["mira_lpvo:arr", "laser_s:enc", "resp_solar:di", "linterna:izq"], ["mira_punto:arr", "resp_solar:dd", "grip_v:aba", "linterna:der"]]
func _ready() -> void:
	RenderingServer.set_default_clear_color(Color(0.36, 0.40, 0.46))
	var u := OS.get_cmdline_user_args()
	var c := Camera3D.new()
	add_child(c)
	c.projection = Camera3D.PROJECTION_ORTHOGONAL
	c.near = 0.01
	c.position.z = 3.0
	for a in (u[1].split(",") if u.size() > 1 else ["m4a1", "ak47"]):
		var ns := []
		var i := 0
		var ch := 0.62
		c.size = ch * CASOS.size()
		var st: Dictionary = Firearm.all_stats()[a]
		for q in CASOS:
			var pz := {}
			var dice := []
			for x in q:
				var id: String = x.get_slice(":", 0)
				if id == "laser_v": id = str(PZ.LASER.get(str(st["class"]), id))
				var r: Dictionary = RI.poner(a, pz, id, x.get_slice(":", 1))
				if r.no != "" or r.aviso != "": dice.append("%s: %s" % [x, r.no + r.aviso])
				pz = r.pz
			print(a, " ", pz, " ", dice)
			for k in 3:
				var g := PZ.copia_de(a, pz)
				var h := Node3D.new()
				h.add_child(g)
				add_child(h)
				g.position = Vector3(0, -0.06, 0.10)
				h.rotation = [Vector3(0.45, PI * 0.5 - 0.5, 0), Vector3(0.45, -PI * 0.5 + 0.5, 0), Vector3(0.0, PI - 0.0, 0)][k]
				if k == 2: h.rotation = Vector3(0.12, -0.10, 0)
				h.position = Vector3((k - 1) * ch * 1.75 - (0.12 if k == 2 else 0.0), (1.5 - i) * ch, 0)
				h.scale = Vector3.ONE * (1.0 if k < 2 else 1.7)
				ns.append(h)
			i += 1
		for k in 6: await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png("%s/rieles_%s.png" % [u[0], a])
		for h in ns: h.queue_free()
		await get_tree().process_frame
	get_tree().quit()
