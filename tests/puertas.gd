extends Node
## PUERTAS de Nightfall contra los rivales: juega sola una incursión y vigila cada paso y cada tiro. Nadie cruza una hoja que se ve cerrada, nadie tira desde
## el otro lado de una pared o de una hoja, y lo que dice el registro (abierta / cerrada) es lo que se ve.
##   godot --headless --path . --fixed-fps 30 tests/puertas.tscn -- <segundos> [semilla] [plantas]
const GameS := preload("res://systems/core/c90_game.gd")
var g
var p
var cruza := {}
var tiros := 0
var raros := {}
var falsas := {}
var abiertas := {}
var huecas := {}
var hojas := {}

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var seg := float(a[0]) if a.size() > 0 else 90.0
	var sem := int(a[1]) if a.size() > 1 else 3
	seed(sem)
	g = GameS.new()
	g.map_script = load("res://systems/torre/torre_map.gd")
	g.map_estilo = "mapa"
	g.map_id = "nightfall"
	g.map_variante = "%d:%d" % [int(a[2]) if a.size() > 2 else 4, sem]
	g.modo = "incursion"
	g.modo_n = 0
	add_child(g)
	p = g.partida
	p.sin_premio = true
	g.controller.set_physics_process(false)
	for h in g.get_children():
		if h.get_script() != null and str(h.get_script().resource_path).ends_with("c90_camrot.gd"):
			h.queue_free()
	p.yo.lugares = 12
	p.yo.meta = 100000
	p.yo.a.max_health = 1e6
	p.yo.a.health = 1e6
	for b in p.gente:
		b.a.shot_fired.connect(_tiro.bind(b))
	var antes := {}
	var n := 0
	while p.transcurrido < seg and not p.fin:
		p.yo.activo = true
		p.yo.tick(1.0 / 30.0)
		await get_tree().process_frame
		n += 1
		for q in p.torre.doors:
			if is_instance_valid(q) and not q.reg.rota:
				var quieta: bool = q._tw == null or not q._tw.is_running()
				if quieta and bool(q.reg.abierta) != (absf(q.angle) > 20.0):
					falsas["%s %s" % [q.reg.p.snapped(Vector3.ONE * 0.1), q.reg.hoja]] = "anotada %s y se ve a %.0f°" % ["abierta" if q.reg.abierta else "cerrada", q.angle]
				if q.reg.abierta:
					abiertas[q.reg.p] = true
				if n % 30 == 0 and quieta and not is_zero_approx(n) and absf(q.angle) < 1.0:      # cerrada = no pasa un rayo, esté cerca o a sesenta metros
					var z: Vector3 = q.hinge.global_basis.z * 0.25
					var c: Vector3 = q.reg.p + Vector3(0, 1.3, 0) + q.hinge.global_basis.x * 0.2
					if g.get_viewport().world_3d.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(c - z, c + z, 1)).is_empty():
						huecas["%s %s" % [q.reg.p.snapped(Vector3.ONE * 0.1), q.reg.hoja]] = "a %.0f m del jugador" % q.reg.p.distance_to(p.yo.pos())
		for b in p.gente:
			if not b.vivo or b.afuera:
				antes.erase(b)
				continue
			var y: Vector3 = b.pos()
			if antes.has(b) and y.distance_to(antes[b]) < 2.0:
				for q in p.torre.doors:
					if is_instance_valid(q) and absf(q.reg.p.y - y.y) < 1.5 and not q.destroyed and absf(q.angle) < 45.0:
						var inv: Transform3D = q.hinge.global_transform.affine_inverse()
						var u := inv * (antes[b] as Vector3)
						var v := inv * y
						if u.z * v.z < 0.0 and lerpf(u.x, v.x, 0.5) > 0.05 and lerpf(u.x, v.x, 0.5) < float(q.reg.w) - 0.05:
							cruza["%s %.1f s" % [b.nombre, p.transcurrido]] = "%s hoja %s a %.0f° activo %s anotada %s proc %s" % [q.reg.p.snapped(Vector3.ONE * 0.1), q.reg.hoja, q.angle, b.activo, q.reg.abierta, b.a._proc.get("name", b.a._proc.keys())]
			antes[b] = y
	_blindada()
	print("%d cuadros · %d tiros · %d puertas que se abrieron" % [n, tiros, abiertas.size()])
	for d in [["cruzaron una hoja cerrada", cruza], ["tiros desde el otro lado", raros], ["puertas mal anotadas", falsas], ["hojas cerradas sin choque", huecas]]:
		print("  %s %s: %d" % ["bien " if d[1].is_empty() else "FALLA", d[0], d[1].size()])
		for k in d[1].keys().slice(0, 12):
			print("      ", k, " → ", d[1][k])
	print("PUERTAS: %d fallas" % (int(not cruza.is_empty()) + int(not raros.is_empty()) + int(not falsas.is_empty()) + int(not huecas.is_empty())))
	get_tree().quit()

## Un rival lejos del jugador (movido en modo liviano), sin la tarjeta, con el camino marcado a través de cada puerta con llave: no la pasa.
func _blindada() -> void:
	var b = null
	for q in p.gente:
		if q != p.yo and q.vivo and not q.afuera:
			b = q
	if b == null:
		print("  (no queda nadie para probar la puerta con llave)")
		return
	for s in p.torre.insts:
		for v in s.vivas:
			if not v.has("llave") or v.rota:
				continue
			v.abierta = false
			var e := 2 if str(v.ori) == "h" else 0
			for lado in [-1.0, 1.0]:
				var d := Vector3.ZERO
				d[e] = lado * 1.3
				b.a.global_position = v.p + d
				b.activo = false
				b.plan = {}
				b.ruta = PackedVector3Array([v.p - d])
				b.ri = 0
				b._ocup = 0.0
				b.ve = false
				for i in 60:
					b._piensa = 9.0
					b.lejos(1.0 / 30.0)
				var paso: bool = signf(b.pos()[e] - v.p[e]) != lado
				if paso and not b.tiene(str(v.llave)):
					cruza["sin la tarjeta, lado %d" % lado] = "%s %s" % [v.p.snapped(Vector3.ONE * 0.1), v.hoja]
				print("        puerta con llave en %s, lado %d: %s" % [v.p.snapped(Vector3.ONE * 0.1), lado, "la pasó" if paso else "no la pasó"])

## Del centro del cuerpo (los pies, no la cabeza asomada) a la boca del arma no puede haber pared ni hoja.
func _tiro(_n, w, b) -> void:
	tiros += 1
	var c: Vector3 = b.pos() + Vector3(0, 1.3 if b.a.posture == "stand" and not b.a.crouching else 0.9, 0)
	for d: Vector3 in [w.muzzle_world(), b.a.global_position + Vector3(0, c.y - b.pos().y, 0) + b.a._lean_vec()]:
		var h: Dictionary = b.a.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(c, d, 1 | 16))
		if not h.is_empty():
			var de := "hoja a %.0f°" % rad_to_deg(h.collider.rotation.y) if h.collider.get_parent().name == "Bisagra" else str(h.collider.name)
			raros["%s %.1f s" % [b.nombre if b != p.yo else "yo", p.transcurrido]] = "%s capa %d · boca pasada %.2f m · lean %.2f · arma %s" % [de, h.collider.collision_layer, h.position.distance_to(d), b.a._lean, w.id]
