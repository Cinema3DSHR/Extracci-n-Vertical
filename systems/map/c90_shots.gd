extends RefCounted
## Disparos (rayo instantáneo en 3D: a la velocidad de una bala de fusil cruza la casa en milésimas) y lo que dejan: el remolino de humo por donde pasó y la bocanada donde pegó
## (systems/fx/humo.gd). Los impactos en cuerpos usan EXACTAMENTE lo mismo que Ballistics: zonas de impacto (Area3D con meta «actor»), `take_damage(info)`
## con el mismo diccionario, efectos de carne y atravesar partes finas del cuerpo. Ballistics no sirve aquí: fuerza z = 0 (plano 2.5D).
##
## LO QUE HACE CADA MUNICIÓN DE MÁS (data/ammo.json; lo prueba tests/municion.gd):
##   `muro` perforante: atraviesa lo que su penetración alcance a pagar, según el material y los centímetros (CUESTA); sale con menos daño. Nunca una puerta blindada.
##   `quema` [s, vida/s]: el que la recibe se prende fuego (c90_actor.arder). · `explota` [radio, daño]: revienta donde pega, en una pared o en alguien.
##   La trazante y la incendiaria dejan además una línea que brilla.
const Blood3 := preload("res://systems/map/c90_blood.gd")
const Opt := preload("res://systems/map/c90_options.gd")
const MASK := 1 | 4 | 8 | 16              ## 16 = pisos y escaleras
const MAX_RANGE := 130.0            ## el mapa más largo de punta a punta
const VIDRIOS := preload("res://systems/torre/vidrios.gd")
const IMP := preload("res://systems/audio/impactos.gd")
const HUMO := preload("res://systems/fx/humo.gd")
## Penetración que se gasta: [de entrada, por centímetro, tope por centímetro contado]. La chapa es hueca (puerta, auto, armario): cuesta entrar y poco cruzarla.
const CUESTA := {"hormigon": [1.0, 1.6], "yeso": [0.4, 0.28], "madera": [0.3, 0.45], "chapa": [3.0, 0.07], "acero": [2.0, 4.0], "piso": [1.0, 1.6], "tierra": [0.5, 0.7], "tela": [0.1, 0.12], "vidrio": [0.4, 0.6]}
const POR_TIRO := 6                 ## de un escopetazo se dibujan hasta seis estelas y bocanadas (con veinte dardos no se distinguen más)
static var fuego_amigo := -1       ## partidas rápidas: 0 = al compañero no le pasa nada, 1 = le hace daño; −1 = la torre y las pruebas, como siempre
static var oyente                   ## el jugador (c90_game): escucha las balas que le pasan cerca
static var baked := false
static var inclinado := false       ## cámara inclinada (mapa horneado): las paredes se ven de costado, impactos y sangre van en su cara real
static var atraveso := 0            ## paredes y muebles cruzados por el último tiro (lo mira tests/municion.gd)
static var tiro := 0                ## número de bala: dos caídos con el mismo son un colateral (systems/modes/medallas.gd)
static var _quien := 0
static var _cuadro := -1
static var _n := 0

static func _cupo(quien: Node) -> bool:
	var id := quien.get_instance_id() if quien != null else 0
	var c := Engine.get_physics_frames()
	if id != _quien or c != _cuadro:
		_quien = id
		_cuadro = c
		_n = 0
	_n += 1
	return _n <= POR_TIRO

static var _cal := {}
static func _calibre(id: String) -> float:
	if not _cal.has(id):
		_cal[id] = float(Ammo.data().calibers.get(Ammo.caliber_key(id), {}).get("d_bullet", 5.7))
	return _cal[id]

## Cómo tira esta arma con lo que tiene cargado (jugador, bots a la vista y bots de lejos: los mismos números).
static func de_arma(w, boca = null) -> Dictionary:
	var st: Dictionary = w.stats
	var o := {"penetration": st.penetration, "range": float(st.get("range", 0.0)), "pellets": int(st.pellets), "ammo": w.ammo_type, "ammo_fx": w.ammo_fx, "speed": float(st.speed),
		"boca": boca, "grueso": 0.55 if int(st.pellets) > 1 else clampf(sqrt(float(st.damage) / 32.0), 0.75, 1.5),
		"cal": 8.0 if int(st.pellets) > 1 else _calibre(w.id)}
	for k in ["muro", "quema", "explota", "fuerza"]:      # lo que la munición hace de más (data/ammo.json)
		if st.has(k):
			o[k] = st[k]
	return o

static func fire(tree: SceneTree, from: Vector3, dir: Vector3, damage: float, shooter: Node, exclude: Array, opts := {}) -> void:
	dir = dir.normalized()
	inclinado = baked
	atraveso = 0
	tiro += 1
	var se_ve := int(opts.get("pellets", 1)) == 1 or _cupo(shooter)
	var esc := float(opts.get("grueso", 1.0))
	var tipo := str(opts.get("ammo", "std"))
	var space := (shooter as Node3D).get_world_3d().direct_space_state
	var ex := exclude.duplicate()
	var pen := float(opts.get("penetration", 2.0))
	var rng := float(opts.get("range", 0.0))
	var dmg := damage
	var p := from
	var end := from + dir * MAX_RANGE
	for _i in 8:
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
			"shooter": shooter, "kind": "bullet", "ammo": str(opts.get("ammo", "std")), "ammo_fx": opts.get("ammo_fx", {}), "speed": float(opts.get("speed", 900.0)), "index": -1, "muros": atraveso, "tiro": tiro}
		if opts.has("fuerza"):
			info["fuerza"] = opts.fuerza
		if col is Area3D and (col as Area3D).has_meta("actor"):
			var actor: Node = (col as Area3D).get_meta("actor")
			if actor == shooter or amigos(shooter, actor):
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
				if opts.has("quema") and actor.has_method("arder") and (int(info.get("freno", -1)) != 2 or int(info.pellets) > 1):      # la llamarada prende aunque haya chaleco
					actor.arder(float(opts.quema[0]), float(opts.quema[1]), shooter)
			if opts.has("explota"):                               # revienta contra él: adentro del chaleco o no, da igual
				end = point
				_explota(tree, point - dir * 0.12, -dir, float(opts.explota[0]), float(opts.explota[1]), shooter)
				break
			if int(info.get("freno", -1)) == 2:                   # la placa o el casco la frenó: sin sangre y no sigue hacia el que está atrás
				end = point
				if bool(info.get("desvia", false)) and se_ve:
					_desvia(space, point, dir, normal, float(opts.get("cal", 5.7)), shooter)
				break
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
		if se_ve:
			_marca(mat, point, normal, esc)
		IMP.pega(mat, point, normal, dir, shooter)
		end = point
		if opts.has("explota"):
			_explota(tree, point + normal * 0.12, normal, float(opts.explota[0]), float(opts.explota[1]), shooter)
			break
		if tipo == "in" and se_ve:
			HUMO.llama(point, normal, 0.7 * esc)
		if not opts.has("muro"):
			break
		var sal := _cruza(space, hit, dir, pen, mat)
		if sal.is_empty():
			break
		atraveso += 1
		dmg *= lerpf(0.92, 0.5, clampf(float(sal.cuesta) / maxf(pen, 0.01), 0.0, 1.0))
		pen -= float(sal.cuesta)
		p = sal.p
		if se_ve:                                              # del otro lado también salta
			_marca(mat, p, dir, esc * 0.85)
		end = p + dir * minf(MAX_RANGE - p.distance_to(from), 60.0)
	if VIDRIOS.yo != null:                                    # las ventanas que cruzó (Nightfall)
		VIDRIOS.yo.tiro(from, end, damage, shooter)
	var boca = opts.get("boca")
	if se_ve:
		HUMO.estela(boca if boca is Vector3 else from, end, float(opts.get("cal", 5.7)), 2 if tipo == "in" else (1 if tipo == "tr" and not opts.has("fuerza") else 0), boca is Vector3)
	# la que te pasa cerca: silbido y susto (sólo si no te dio y no es de tu equipo)
	if oyente != null and is_instance_valid(oyente) and shooter != oyente and oyente.state != Actor.State.DEAD and not (shooter is Actor and (shooter as Actor).team == oyente.team):
		var cab: Vector3 = oyente.global_position + Vector3(0, 1.55 if oyente.posture == "stand" else 0.95, 0)
		var cerca := Geometry3D.get_closest_point_to_segment(cab, from, end)
		var dc := cerca.distance_to(cab)
		if dc < IMP.PASA_M and dc > 0.18 and cerca.distance_to(from) > 1.5:
			IMP.pasa(cerca, dc, shooter)
			if dc < 1.4:
				oyente.rozo(dc)

## Lo que hizo rebotar el casco o la placa (dueño 28/12/2026: «pega en el casco y se desvía»): sale torcida, silbando, y termina en la pared, el techo o el piso.
## Ya no lastima a nadie: perdió casi toda la fuerza en la pieza.
static func _desvia(space: PhysicsDirectSpaceState3D, p: Vector3, dir: Vector3, normal: Vector3, cal: float, quien: Node) -> void:
	var r := (dir.bounce(normal) + dir * 0.8 + Vector3(randf_range(-0.35, 0.35), randf_range(-0.1, 0.5), randf_range(-0.35, 0.35))).normalized()
	if r.dot(normal) < 0.12:                                    # nunca para adentro
		r = (r + normal * (0.12 - r.dot(normal))).normalized()
	var q := PhysicsRayQueryParameters3D.create(p + normal * 0.03, p + r * 22.0, 1 | 8 | 16)
	var hit := space.intersect_ray(q)
	HUMO.estela(p, hit.position if not hit.is_empty() else p + r * 22.0, cal * 0.8)
	IMP.rebota(p, quien)
	if not hit.is_empty():
		_marca(IMP.material(hit.collider, int(hit.shape), hit.position), hit.position, hit.normal, 0.6)

## Agujero, bocanada de humo del color del material y pedacitos.
static func _marca(mat: String, p: Vector3, normal: Vector3, esc: float) -> void:
	if absf(normal.y) < 0.6 and not inclinado:
		# pared vista desde arriba: sólo se ve su borde. La marca va a ras del plano que dibuja el render, no a 1 m de altura
		var foot := Vector3(p.x, 0.0, p.z)
		HUMO.pega(mat, foot + Vector3(0, 0.25, 0), Vector3.UP, esc)
		Fx.mark(foot + Vector3(0, 0.02, 0), Vector3.UP)
		return
	HUMO.pega(mat, p, normal, esc)
	Fx.mark(p, normal)

## ¿La perforante sale del otro lado? {p, cuesta} o {} si se queda adentro. Mide cuántos centímetros hay de verdad en la dirección del tiro (caja por caja: dos muebles
## pegados se pagan los dos) y cobra según el material.
static func _cruza(space: PhysicsDirectSpaceState3D, hit: Dictionary, dir: Vector3, hay: float, mat: String) -> Dictionary:
	var col: Object = hit.collider
	var rid: RID = hit.rid
	var forma: int = hit.shape
	var p: Vector3 = hit.position
	var gasto := 0.0
	var vistas := []
	for _i in 5:
		if col == null or col.has_meta("blindado") or col.has_meta("piso"):
			return {}
		var l := _grosor(col as CollisionObject3D, rid, forma, p, dir)
		if l < 0.0:
			return {}
		var c: Array = CUESTA.get(mat, CUESTA.hormigon)
		gasto += float(c[0]) + float(c[1]) * l * 100.0
		if gasto > hay:
			return {}
		p += dir * (l + 0.004)
		vistas.append([rid, forma])
		var q := PhysicsPointQueryParameters3D.new()
		q.position = p
		q.collision_mask = 1 | 8 | 16
		var otra := {}
		for h in space.intersect_point(q, 6):
			if not [h.rid, h.shape] in vistas:
				otra = h
				break
		if otra.is_empty():
			return {"p": p, "cuesta": gasto}
		col = otra.collider
		rid = otra.rid
		forma = otra.shape
		mat = IMP.material(col, forma, p)
	return {}

## Metros que le quedan a la bala adentro de esa caja (−1 si no es una caja: no se atraviesa).
static func _grosor(col: CollisionObject3D, rid: RID, forma: int, p: Vector3, dir: Vector3) -> float:
	if col == null or forma < 0:
		return -1.0
	var f := PhysicsServer3D.body_get_shape(rid, forma)
	if PhysicsServer3D.shape_get_type(f) != PhysicsServer3D.SHAPE_BOX:
		return -1.0
	var medio: Vector3 = PhysicsServer3D.shape_get_data(f)
	var inv := (col.global_transform * PhysicsServer3D.body_get_shape_transform(rid, forma)).affine_inverse()
	var o := inv * p
	var d := inv.basis * dir
	var l := INF
	for e in 3:
		if absf(d[e]) > 1e-6:
			l = minf(l, ((medio[e] if d[e] > 0.0 else -medio[e]) - o[e]) / d[e])
	return maxf(l, 0.0) if l < 1e6 else -1.0

## ¿El tiro de `a` lo atraviesa a `b` sin hacerle nada? Los del mismo equipo, salvo que se haya elegido FUEGO AMIGO.
static func amigos(a, b) -> bool:
	return fuego_amigo != 1 and a is Actor and b is Actor and (a as Actor).team == (b as Actor).team and (a as Actor).team != 0

## Cartucho explosivo: una granada chica. Daño a todos los que estén a menos de `radio` (el que tiró también; los compañeros no), menos si hay una pared en el medio.
## Sin luces ni nubes a pantalla completa (mapas prerenderizados): una llamarada corta, humo y cascotes de los mismos grupos fijos.
static func _explota(tree: SceneTree, p: Vector3, normal: Vector3, radio: float, dano: float, quien: Node, que := "cartucho") -> void:
	HUMO.llama(p, normal, 3.2, 0.26)
	HUMO.llama(p + normal * 0.15, Vector3.UP, 2.4, 0.34)
	HUMO.pega("hormigon", p, normal, 2.8)
	HUMO.pega("ropa", p + normal * 0.2, Vector3.UP, 3.4)
	Sfx.play("explosion", p, 0.0, randf_range(1.25, 1.4), 45.0, quien)
	if oyente != null and is_instance_valid(oyente):
		TimeFx.shake(0.5 * clampf(1.0 - oyente.global_position.distance_to(p) / 12.0, 0.0, 1.0))
	if VIDRIOS.yo != null:
		VIDRIOS.yo.onda(p, radio + 0.8, quien)
	var space := (quien as Node3D).get_world_3d().direct_space_state
	for a in tree.get_nodes_in_group("actors"):
		if not is_instance_valid(a) or a.is_dead() or (a != quien and amigos(quien, a)):
			continue
		var c: Vector3 = a.global_position + Vector3.UP * (1.1 if not a.crouching else 0.7)
		var cerca: Vector3 = Geometry3D.get_closest_point_to_segment(p, a.global_position + Vector3.UP * 0.2, c + Vector3.UP * 0.4)
		var d := cerca.distance_to(p)
		if d > radio:
			continue
		var q := PhysicsRayQueryParameters3D.create(p, cerca.lerp(p, 0.02), 1 | 16)
		var k := pow(1.0 - 0.8 * d / radio, 1.3) * (1.0 if space.intersect_ray(q).is_empty() else 0.2)
		if a.process_mode == Node.PROCESS_MODE_DISABLED:
			a.process_mode = Node.PROCESS_MODE_INHERIT
		var h := (c - p).normalized()
		a.take_damage({"damage": dano * k, "type": "blast", "zone": "torso", "bone": "mixamorig_Spine1", "point": c - h * 0.2, "dir": h, "shooter": quien, "explosion": que,
			"distance": d, "radius": radio, "closed": false})
