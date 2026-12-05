class_name Sniper
extends Node3D
## El rifle del jugador en la HISTORIA (se dispara desde el otro edificio por la mira: SniperCamera). Cerrojo (un tiro y
## recargar la recámara), cargador de 5 y reserva limitada. Al disparar, la bala va del centro de la mira al blanco:
##   * Pega en un cuerpo → TOMA DE LA BALA: no se ve salir del cañón; aparece en vuelo, girando, muy rápido, y se frena a
##     medida que llega al cuerpo (el mundo casi quieto). Al tocar la piel aplica el daño real (anatomía) y BulletTime sigue
##     con la bala por dentro (piel, hueso, órganos) en cámara súper lenta. Si el tiro atraviesa y hay otro guardia alineado
##     detrás (pareja), también lo alcanza: «dos de un tiro».
##   * Pega en la cadena de una trampa, un barril, el auto o una pared → sin cámara lenta (efecto, sonido, ruido para la IA).
## La dirección de la bala dentro del cuerpo se toma de frente o de espaldas al blanco (como en el resto del juego, la
## anatomía se recorre en x) con una inclinación hacia el fondo: se ve venir desde la cámara y entrar al cuerpo.

signal shot(result: Dictionary)
signal flight_done(result: Dictionary)

const DAMAGE := 170.0
const CYCLE := 1.4                   ## segundos para recargar la recámara (cerrojo)
const RELOAD := 2.8
const FLIGHT := 1.9                  ## segundos REALES que dura la toma de la bala en vuelo
const PATH := 17.0                   ## metros de vuelo que se ven
var camera: SniperCamera
var mag := 5
var mag_cap := 5
var reserve := 15
var shots := 0
var hits := 0
var _ready_at := 0.0
var flying := false
var skip_flight := false             ## (pruebas) aplica el impacto sin la toma
var _f := {}
var _bullet: MeshInstance3D
var _trail: MeshInstance3D

func _clock() -> float:
	return TimeFx.now()

func can_fire() -> bool:
	return not flying and mag > 0 and _clock() >= _ready_at

func cycle_left() -> float:
	return maxf(_ready_at - _clock(), 0.0)

func reload() -> void:
	if reserve <= 0 or mag == mag_cap or flying:
		return
	var n := mini(mag_cap - mag, reserve)
	mag += n
	reserve -= n
	_ready_at = _clock() + RELOAD
	Sfx.play_ui("bv_bolt_reload", -2.0)

## Dispara por el centro de la mira. Devuelve lo que alcanzó (kind: hit · trap · barrel · car · world · nothing).
func fire() -> Dictionary:
	if not can_fire():
		if mag == 0 and not flying:
			Sfx.play_ui("bv_dry_fire", -4.0)
		return {"kind": "blocked"}
	mag -= 1
	shots += 1
	_ready_at = _clock() + CYCLE
	Sfx.play_ui("bv_sniper_shot", -6.0)
	get_tree().create_timer(0.55, true, false, true).timeout.connect(func(): Sfx.play_ui("bv_bolt_cycle", -6.0))
	TimeFx.shake(0.12)
	var r := trace()
	_apply(r)
	shot.emit(r)
	return r

## Lo que hay en el centro de la mira (sin disparar): sirve para el disparo y para avisos («están alineados»).
func trace() -> Dictionary:
	var from := camera.global_position
	var to := from + (camera.reticle_point() - from).normalized() * 160.0
	var ws := camera.get_world_3d().direct_space_state
	var qa := PhysicsRayQueryParameters3D.create(from, to, 4 | CampaignTrap.TARGET_LAYER)
	qa.collide_with_areas = true
	qa.collide_with_bodies = false
	var ha := ws.intersect_ray(qa)
	var qb := PhysicsRayQueryParameters3D.create(from, to, 1 | 8)
	var hb := ws.intersect_ray(qb)
	var da := from.distance_to(ha.position) if not ha.is_empty() else INF
	var db := from.distance_to(hb.position) if not hb.is_empty() else INF
	if da == INF and db == INF:
		return {"kind": "nothing", "point": to}
	if da <= db + 0.05:
		var ar := ha.collider as Area3D
		if ar.has_meta("trap"):
			return {"kind": "trap", "trap": ar.get_meta("trap"), "point": ha.position}
		if ar.has_meta("car"):
			return {"kind": "car", "point": ha.position}
		if ar.has_meta("actor"):
			return {"kind": "hit", "actor": ar.get_meta("actor"), "zone": str(ar.get_meta("zone", "torso")), "bone": str(ar.get_meta("bone", "")),
				"point": ha.position}
	var col := hb.collider as Node
	if col is Destructible and (col as Destructible).kind == "barrel":
		return {"kind": "barrel", "body": col, "point": hb.position, "normal": hb.normal}
	return {"kind": "world", "body": col, "point": hb.position, "normal": hb.normal}

func _apply(r: Dictionary) -> void:
	match str(r.kind):
		"hit":
			hits += 1
			var a := r.actor as Actor
			r["dir"] = _body_dir(a)
			r["partner"] = partner_behind(a, r.dir)
			if skip_flight or not is_inside_tree():
				_impact(r)
			else:
				_start_flight(r)
		"trap":
			(r.trap as CampaignTrap).trigger()
		"barrel":
			(r.body as Destructible).apply_damage(400.0, r.point, Vector3.FORWARD, "bullet", null)
		"car":
			Fx.emit("spark", r.point, Vector3.BACK, 0.6)
			Sfx.play("impact_metal", r.point, 0.0, 1.0, 6.0)
		"world":
			Fx.emit("spark", r.point, r.normal, 0.5)
			Fx.emit("dust", r.point, r.normal, 0.5)
			Sfx.play("impact_concrete", r.point, 0.0, 1.0, 7.0)          # el chasquido de la bala se oye cerca del impacto

## Dirección de la bala dentro del cuerpo: por delante del blanco (o hacia la pareja que está detrás), hacia el fondo.
func _body_dir(a: Actor) -> Vector3:
	var sx := -a.facing
	var b := _partner(a)
	if b:
		sx = signf(b.global_position.x - a.global_position.x)
	return Vector3(sx * 0.86, -0.04, -0.5).normalized()

func _partner(a: Actor) -> Actor:
	for e in get_tree().get_nodes_in_group("enemies"):
		var b := e as Actor
		if b == null or b == a or b.is_dead():
			continue
		if absf(b.global_position.y - a.global_position.y) < 0.5 and absf(b.global_position.x - a.global_position.x) < 1.8:
			return b
	return null

## El otro guardia que la bala alcanza al atravesar (misma altura, a menos de 1,8 m detrás).
func partner_behind(a: Actor, dir: Vector3) -> Actor:
	var b := _partner(a)
	if b and signf(b.global_position.x - a.global_position.x) == signf(dir.x):
		return b
	return null

func _impact(r: Dictionary) -> void:
	var a := r.actor as Actor
	if not is_instance_valid(a):
		return
	var info := {"type": "bullet", "damage": DAMAGE, "zone": r.zone, "bone": r.bone, "point": r.point, "dir": r.dir, "sniper": true,
		"speed": 820.0, "distance": 60.0, "penetration": 1.0, "pellets": 1, "ammo": "std", "kind": "sniper"}
	Sfx.play("impact_flesh", r.point, 2.0, 1.0, 5.0)
	a.take_damage(info)
	r["lethal"] = a.is_dead()
	var b = r.get("partner")
	if b is Actor and is_instance_valid(b) and r.zone in ["head", "neck", "torso"]:
		# atraviesa: el segundo cuerpo recibe la bala cuando termina la toma del primero (cada uno tiene la suya)
		r["double"] = true
		var bt := get_tree().get_first_node_in_group("bullet_time") as BulletTime
		var hit_b := func():
			if not is_instance_valid(b) or (b as Actor).is_dead():
				return
			var p2: Vector3 = (b as Actor).global_position + Vector3.UP * (r.point.y - a.global_position.y)
			(b as Actor).take_damage({"type": "bullet", "damage": DAMAGE, "zone": r.zone, "bone": r.bone, "point": p2, "dir": r.dir,
				"sniper": true, "speed": 600.0, "distance": 61.0, "penetration": 0.7, "pellets": 1, "ammo": "std", "kind": "sniper"})
		flight_done.emit(r)
		if bt and bt.phase != "":
			_after_cinematic(bt, hit_b)
		else:
			hit_b.call()
		return
	flight_done.emit(r)

func _after_cinematic(bt: BulletTime, cb: Callable) -> void:
	while is_instance_valid(bt) and bt.phase != "":
		await get_tree().process_frame
	cb.call()

# ---------------------------------------------------------------- toma de la bala en vuelo

func _start_flight(r: Dictionary) -> void:
	flying = true
	var dir: Vector3 = r.dir
	_f = {"r": r, "t0": _clock(), "end": r.point, "start": (r.point as Vector3) - dir * PATH, "dir": dir, "spin": 0.0}
	if _bullet == null:
		_bullet = MeshInstance3D.new()
		_bullet.top_level = true
		_bullet.set_meta("no_tech", true)
		_bullet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_bullet)
		_bullet.mesh = BulletTime.bullet_mesh(false)
		if _bullet.mesh:
			for k in _bullet.mesh.get_surface_count():
				var src := _bullet.mesh.surface_get_material(k)
				var bm: StandardMaterial3D = src.duplicate() if src is StandardMaterial3D else StandardMaterial3D.new()
				bm.emission_enabled = true
				bm.emission = bm.albedo_color * 0.35
				bm.metallic = 0.8
				bm.roughness = 0.25
				_bullet.set_surface_override_material(k, bm)
		_trail = MeshInstance3D.new()
		_trail.top_level = true
		_trail.set_meta("no_tech", true)
		var cm := CylinderMesh.new()
		cm.top_radius = 0.004
		cm.bottom_radius = 0.035
		cm.height = 1.0
		cm.radial_segments = 8
		_trail.mesh = cm
		var tm := StandardMaterial3D.new()
		tm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		tm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		tm.albedo_color = Color(1.0, 0.85, 0.55, 0.55)
		_trail.material_override = tm
		_trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_trail)
	_bullet.visible = true
	_trail.visible = true
	TimeFx.slowmo(0.015, FLIGHT + 1.0, "sniper", 0.0)
	camera.snap = true
	get_tree().call_group("hud", "set_cinematic", true)
	Sfx.play_ui("bullet_whoosh", 0.0, 0.8)

func _process(_d: float) -> void:
	if not flying:
		return
	var u := clampf((_clock() - float(_f.t0)) / FLIGHT, 0.0, 1.0)
	# muy rápida al principio, se frena al acercarse al cuerpo (s' → 0 en u = 1)
	var s := 1.0 - pow(1.0 - u, 2.6)
	var dir: Vector3 = _f.dir
	var pos: Vector3 = (_f.start as Vector3).lerp(_f.end, s)
	var speed := 2.6 * pow(1.0 - u, 1.6) + 0.05
	_f.spin = float(_f.spin) + 0.12 + speed * 0.35          # gira sobre su eje (estrías del cañón)
	var basis := Basis.looking_at(dir, Vector3.UP) * Basis(Vector3.BACK, float(_f.spin))
	var mc := _bullet.mesh.get_aabb().get_center() if _bullet.mesh else Vector3.ZERO
	_bullet.global_transform = Transform3D(basis.scaled(Vector3.ONE * 5.0), pos) * Transform3D(Basis.IDENTITY, -mc)
	var tl := clampf(speed * 1.2, 0.05, 2.6)
	_trail.global_transform = Transform3D(Basis.looking_at(dir, Vector3.UP) * Basis(Vector3.RIGHT, -PI * 0.5), pos - dir * (tl * 0.5 + 0.06))
	_trail.scale = Vector3(1, tl, 1)
	# cámara: detrás de la bala, un poco al costado; al final se abre al costado para ver la entrada en el cuerpo
	var side := dir.cross(Vector3.UP).normalized()
	var chase := pos - dir * 0.3 + Vector3.UP * 0.06 + side * 0.32          # tres cuartos de atrás: se ve el perfil girando
	var end_p: Vector3 = _f.end
	var flank := end_p + Vector3(0, 0.12, 1.5) - dir * 0.55
	var k := smoothstep(0.62, 1.0, u)
	camera.override_target(chase.lerp(flank, k), (pos + dir * 1.2).lerp(end_p, k), lerpf(40.0, 30.0, k))
	if u >= 1.0:
		flying = false
		_bullet.visible = false
		_trail.visible = false
		camera.snap = false
		TimeFx.end_slowmo()
		get_tree().call_group("hud", "set_cinematic", false)
		var r: Dictionary = _f.r
		_impact(r)
		var bt := get_tree().get_first_node_in_group("bullet_time") as BulletTime
		if bt == null or bt.phase == "":
			camera.release_override()           # sin toma de anatomía (p. ej. rayos X apagados): vuelve a la mira
