extends Node
## ¿Los tiros llegan? El jugador, quieto y con el láser en el pecho, le tira a un rival parado a distintas distancias, dentro de una partida de verdad
## (con el ahorro de cuerpos lejanos andando). Cuenta cuántos tiros le hacen daño, de cadera y apuntando.
##   godot --headless --path . --fixed-fps 60 tests/alcance.tscn [-- arma [3 = en 3.ª persona]]
const GameS := preload("res://systems/core/c90_game.gd")
const MapaS := preload("res://systems/map/mapa_horneado.gd")
const Opt := preload("res://systems/map/c90_options.gd")
var g
var b
var donde := Vector3.ZERO
var pie := Vector3.ZERO
var golpes := 0
var ya := false

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	seed(3)
	g = GameS.new()
	g.map_script = MapaS
	g.map_id = "represa"
	g.map_estilo = "mapa"
	g.modo = "duelo"
	g.modo_n = 6
	add_child(g)
	g.partida.sin_premio = true
	await get_tree().create_timer(1.0).timeout
	Opt.vista = 3 if a.size() > 1 and a[1] == "3" else 1
	var arma: String = a[0] if a.size() > 0 else "m4a1"
	b = g.partida.gente.filter(func(x): return x.eq == 2)[0]
	b.a.damaged.connect(func(i: Dictionary):
		if i.get("shooter") == g.player and not ya:        # una bala puede cruzar el brazo y el pecho: cuenta una vez
			ya = true
			golpes += 1)
	var mal := 0
	pie = Vector3(-36.0, 8.0, _calle())
	for dist in [8.0, 15.0, 25.0, 35.0, 50.0, 65.0]:
		donde = pie + Vector3(dist, 0.0, 0.0)
		var r := []
		for mira in [0.0, 1.0]:
			var p = g.player
			if p.weapon() == null or p.weapon().id != arma:
				p.give_weapon("primary", arma)
				p.equip_now("primary")
			while not b.vivo:
				await get_tree().physics_frame
			var tiros := 0
			for f in 40:
				await get_tree().physics_frame
			var w = p.weapon()
			w.mag = w.mag_cap()
			golpes = 0
			for t in 20:
				p.calor = 0.0
				p.apunta_mira = mira
				_apuntar()
				if OS.has_environment("DETALLE") and t % 5 == 0:
					var o: Vector3 = w.muzzle_world()
					var q := PhysicsRayQueryParameters3D.create(o, o + p.fire_dir() * 100.0, 31)
					q.collide_with_areas = true
					q.exclude = p.hitbox_rids()
					var h: Dictionary = g.get_world_3d().direct_space_state.intersect_ray(q)
					print("   boca ", o.round(), " dir ", p.fire_dir(), " pega en ", (str(h.collider) + " " + str(h.collider.get_meta("zone", "")) + " " + str(h.position)) if not h.is_empty() else "nada", " · rival ", b.a.global_position, " ", b.a.posture, " vivo ", b.vivo, " hueso ", b.a.hitboxes[0].global_position, " dano ", p.injuries.aim_penalty(), " lean ", p._lean)
				w.mag = w.mag_cap()
				ya = false
				p._shoot(w)
				tiros += 1
				for f in 9:
					await get_tree().physics_frame
			r.append(100.0 * golpes / tiros)
		var al: bool = r[1] >= (90.0 if dist <= 35.0 else 60.0)
		mal += 0 if al else 1
		print("a %2.0f m: de cadera %3.0f %% · apuntando %3.0f %% · cuerpo %s · %s" % [dist, r[0], r[1], "despierto" if b.activo else "DORMIDO", "OK" if al else "FALLA"])
	print("ALCANCE en %d.ª persona " % Opt.vista, "OK" if mal == 0 else "FALLA (%d)" % mal)
	get_tree().quit(0 if mal == 0 else 1)

## Un renglón del coronamiento sin nada en el medio.
func _calle() -> float:
	var sp: PhysicsDirectSpaceState3D = g.get_world_3d().direct_space_state
	var mejor := [0.0, -5.0]
	for i in 34:
		var z := -7.6 + i * 0.1
		var h := sp.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(-36, 9.3, z), Vector3(37, 9.3, z), 1))
		var l: float = 73.0 if h.is_empty() else h.position.x + 36.0
		if l > mejor[0]:
			mejor = [l, z]
	print("calle libre de %.0f m en z %.1f" % mejor)
	return mejor[1]

func _apuntar() -> void:
	var p = g.player
	# desde donde sale el tiro: el ojo en 1.ª persona, la boca del arma en 3.ª
	var d: Vector3 = donde + Vector3(0, 1.3, 0) - (g.camera.ojo if p.brazos != null and p.brazos.activo else p.weapon().muzzle_world())
	p.aim_dir = Vector2(d.x, -d.z).normalized()
	p.pitch = atan2(d.y, Vector2(d.x, d.z).length())

func _physics_process(_dt: float) -> void:
	if b == null or g.player == null:
		return
	var p = g.player
	p.global_position = Vector3(pie.x, p.global_position.y if absf(p.global_position.y - pie.y) < 0.3 else pie.y + 0.02, pie.z)
	p.velocity = Vector3.ZERO
	p.health = 100.0
	_apuntar()
	b.a.global_position = donde
	b.a.velocity = Vector3.ZERO
	b.a.max_health = 1e7
	b.a.health = 1e7
	b.a.aim_dir = Vector2(-1, 0)
	for x in g.partida.gente:                   # los demás, ocupados cerca del jugador y sin tirar (gastan el cupo de cuerpos despiertos)
		if x != b and x != g.partida.yo and is_instance_valid(x.a):
			x.a.global_position = pie + Vector3(-1.0, 0.0, 0.0) + Vector3(0, 0, 0.4).rotated(Vector3.UP, x.get_instance_id() % 7)
			x.a.health = 100.0
			x.blanco = null
			if x.a.weapon() != null:
				x.a.weapon().mag = 0
