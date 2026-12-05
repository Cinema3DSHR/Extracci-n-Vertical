class_name Sniper
extends Node3D
## El rifle del jugador en la HISTORIA: cerrojo 7,62 × 51, disparado desde el edificio de enfrente (~300 m, SniperCamera).
##
## BALÍSTICA REAL (la bala es un proyectil que vuela, no un rayo):
##   * Sale a 850 m/s, la frena el aire (arrastre cuadrático) y cae con la gravedad. El rifle está a cero a 100 m: a 300 m
##     pega ~0,5 m más abajo de donde apunta la mira (hay que compensar con las marcas en milésimas o con la torreta de
##     ELEVACIÓN, que se ajusta a la distancia del telémetro).
##   * El viento (cruzado, en x, con ráfagas) la empuja de costado según el tiempo de vuelo.
##   * Tarda ~0,4 s en llegar: a un guardia que camina hay que adelantarle el tiro.
##   * Atraviesa: un cuerpo (si sale, sigue con lo que le queda; si tocó hueso sale deformada y desviada y le pega así al de
##     atrás), madera y vidrio (pierde velocidad y se deforma). En un ángulo rasante sobre una pared rebota. El hormigón y el
##     metal la frenan.
## CÁMARA DE LA BALA: si en el último tramo va a pegar en un cuerpo, el mundo se congela y la cámara la sigue en vuelo
## (onda de choque, anillos de aire, girando sobre su eje) hasta que entra; después BulletTime la muestra por dentro. Si erra,
## no hay cámara lenta.

signal shot(result: Dictionary)
signal impact(result: Dictionary)          ## cada cosa que la bala alcanza (cuerpo, madera, pared, trampa…)
signal flight_done(result: Dictionary)
signal landed(summary: Dictionary)         ## la bala se detuvo: {bodies: cuerpos atravesados, point: dónde terminó}

const V0 := 850.0                    ## m/s en la boca del cañón
const DRAG_K := 0.00068              ## arrastre (1/m): a 300 m queda ~690 m/s, como una 7,62 de 175 gr
const G := 9.81
const ZERO_RANGE := 100.0
const BASE_DAMAGE := 230.0           ## daño a la velocidad de salida (escala con la energía)
const CYCLE := 1.5                   ## cerrojo
const RELOAD := 2.8
const FLIGHT := 2.4                  ## segundos REALES de la toma de la bala en vuelo
const LOOKAHEAD := 0.11              ## s de vuelo antes del impacto que muestra la toma (≈ 75 m)
const STEP := 0.0025                 ## paso de integración (s)
const AREA_MASK := 4 | 256           ## cuerpos y blancos (cadenas de trampas, ruido)
const BODY_MASK := 1 | 8 | 512       ## mundo, destructibles y decorado sólido del exterior (CampaignExterior.SOLID_LAYER)

var camera: SniperCamera
var mag := 5
var mag_cap := 5
var reserve := 15
var shots := 0
var hits := 0
var elevation_mil := 0.0             ## torreta de elevación (milésimas sobre el cero)
var wind_base := 2.6                 ## m/s, + hacia +x
var wind_seed := 0.0
var flying := false                  ## en la toma de la bala
var in_air := false                  ## hay una bala volando
var skip_flight := false             ## (pruebas) sin toma de la bala
var _ready_at := 0.0
var _b := {}                         ## bala en vuelo: pos, vel, t, deformed, dist, exclude, shot_id
var _cine := {}
var _zero := 0.0
var _clock0 := 0.0
var fx: BulletFx

func _ready() -> void:
	process_priority = -10                    # antes que la cámara: la toma va pegada a la bala, sin un cuadro de atraso
	_zero = _solve_zero(ZERO_RANGE)
	fx = BulletFx.new()
	add_child(fx)

func _clock() -> float:
	return TimeFx.now()

# ---------------------------------------------------------------- viento y física

## Viento en este momento (m/s en x): base de la misión con ráfagas lentas.
func wind() -> float:
	var t := _clock() * 1.0 + wind_seed
	return wind_base * (1.0 + 0.28 * sin(t * 0.33) + 0.14 * sin(t * 1.7 + 1.3))

func _accel(vel: Vector3, w: float) -> Vector3:
	var rel := vel - Vector3(w, 0, 0)
	return -DRAG_K * rel.length() * rel + Vector3(0, -G, 0)

## Ángulo de cero: la trayectoria vuelve a cruzar la línea de mira a `range_m` metros (tiro horizontal, sin viento).
func _solve_zero(range_m: float) -> float:
	var lo := 0.0
	var hi := 0.02
	for i in 40:
		var a := (lo + hi) * 0.5
		if _height_at(a, range_m) > 0.0:
			hi = a
		else:
			lo = a
	return (lo + hi) * 0.5

func _height_at(angle: float, range_m: float) -> float:
	var p := Vector2.ZERO
	var v := Vector2(cos(angle), sin(angle)) * V0
	while p.x < range_m:
		var sp := v.length()
		v += (-DRAG_K * sp * v + Vector2(0, -G)) * 0.001
		p += v * 0.001
	return p.y

## Dirección de salida para una línea de mira: el cañón apunta un poco más arriba (cero + torreta).
func launch_dir(sight: Vector3) -> Vector3:
	var d := sight.normalized()
	var ax := d.cross(Vector3.UP).normalized()
	return d.rotated(ax, _zero + elevation_mil * 0.001)

## Milésimas de elevación para que pegue justo en la línea de mira a `range_m` metros (lo que marca la torreta al AJUSTAR).
func dial_for(range_m: float) -> float:
	return (_solve_zero(maxf(range_m, 10.0)) - _zero) * 1000.0

func muzzle() -> Vector3:
	return camera.origin + Vector3(0, -0.06, 0)

# ---------------------------------------------------------------- simulación

## Avanza una bala `secs` segundos con sus choques. state: pos, vel, deformed, exclude (rids), dist.
## Devuelve {hit: {...} o vacío, points: [Vector3]}; detiene en el primer choque. collide = false: sólo la trayectoria.
func simulate(state: Dictionary, secs: float, w: float, collide := true) -> Dictionary:
	var pos: Vector3 = state.pos
	var vel: Vector3 = state.vel
	var pts := [pos]
	var t := 0.0
	var ws := get_world_3d().direct_space_state
	var seg_from := pos
	var seg_t := 0.0
	while t < secs:
		vel += _accel(vel, w) * STEP
		pos += vel * STEP
		t += STEP
		seg_t += STEP
		if seg_t >= 0.004 or t >= secs:
			pts.append(pos)
			if collide:
				var h := _ray(ws, seg_from, pos, state.get("exclude", []))
				if not h.is_empty():
					h["vel"] = vel
					h["t"] = t
					return {"hit": h, "points": pts, "pos": h.point, "vel": vel, "t": t}
			seg_from = pos
			seg_t = 0.0
		if pos.y < -5.0:
			break
	return {"hit": {}, "points": pts, "pos": pos, "vel": vel, "t": t}

func _ray(ws: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3, exclude: Array) -> Dictionary:
	var qa := PhysicsRayQueryParameters3D.create(a, b, AREA_MASK)
	qa.collide_with_areas = true
	qa.collide_with_bodies = false
	qa.exclude = exclude
	var ha := ws.intersect_ray(qa)
	var skip := exclude.duplicate()
	for i in 6:                                   # áreas de la capa que no son blanco (sensores): se atraviesan
		if ha.is_empty():
			break
		var ar0 := ha.collider as Area3D
		if ar0.has_meta("trap") or ar0.has_meta("noise") or ar0.has_meta("actor"):
			break
		skip.append(ar0.get_rid())
		qa.exclude = skip
		ha = ws.intersect_ray(qa)
	var qb := PhysicsRayQueryParameters3D.create(a, b, BODY_MASK)
	qb.exclude = exclude
	var hb := ws.intersect_ray(qb)
	var da := a.distance_to(ha.position) if not ha.is_empty() else INF
	var db := a.distance_to(hb.position) if not hb.is_empty() else INF
	if da == INF and db == INF:
		return {}
	if da <= db:
		var ar := ha.collider as Area3D
		if ar.has_meta("trap"):
			return {"kind": "trap", "trap": ar.get_meta("trap"), "point": ha.position, "rid": ar.get_rid()}
		if ar.has_meta("noise"):
			return {"kind": "noise", "target": ar, "point": ha.position, "rid": ar.get_rid()}
		if ar.has_meta("actor"):
			return {"kind": "hit", "actor": ar.get_meta("actor"), "zone": str(ar.get_meta("zone", "torso")), "bone": str(ar.get_meta("bone", "")),
				"point": ha.position, "rid": ar.get_rid()}
		return {}
	var col := hb.collider as Node
	if col is Destructible:
		var k := (col as Destructible).kind
		if k == "barrel":
			return {"kind": "barrel", "body": col, "point": hb.position, "normal": hb.normal, "rid": hb.rid}
		if k in ["crate_wood", "glass", "cardboard"]:
			return {"kind": "soft", "body": col, "point": hb.position, "normal": hb.normal, "rid": hb.rid}
	return {"kind": "world", "body": col, "point": hb.position, "normal": hb.normal, "rid": hb.rid}

## Lo que alcanzaría un disparo ahora (mundo quieto): primer choque, punto, distancia y si detrás hay otro cuerpo alineado.
func preview() -> Dictionary:
	var sight := camera.reticle_point() - muzzle()
	var r := simulate({"pos": muzzle(), "vel": launch_dir(sight) * V0}, 1.2, wind())
	var out: Dictionary = r.hit.duplicate() if not r.hit.is_empty() else {"kind": "nothing", "point": r.pos}
	out["points"] = r.points
	if str(out.kind) == "hit":
		out["behind"] = _behind(out.actor, out.point, (r.vel as Vector3).normalized())
	return out

## Otro cuerpo en la línea, hasta 2,5 m detrás del primero (para avisar «están alineados»).
func _behind(a: Actor, p: Vector3, dir: Vector3) -> Actor:
	var q := PhysicsRayQueryParameters3D.create(p + dir * 0.05, p + dir * 2.5, 4)
	q.collide_with_areas = true
	q.collide_with_bodies = false
	q.exclude = a.hitbox_rids()
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	if h.is_empty() or not (h.collider as Area3D).has_meta("actor"):
		return null
	var b := (h.collider as Area3D).get_meta("actor") as Actor
	return b if b != a and not b.is_dead() else null

## Punto donde cruza la bala el plano z = `z` para una mira apuntada a `aim` (sin choques): para ajustar puntería.
func impact_on_plane(aim: Vector3, z := 0.0) -> Vector3:
	var r := simulate({"pos": muzzle(), "vel": launch_dir(aim - muzzle()) * V0}, 1.5, wind(), false)
	var pts: Array = r.points
	for i in range(1, pts.size()):
		var a: Vector3 = pts[i - 1]
		var b: Vector3 = pts[i]
		if (a.z - z) * (b.z - z) <= 0.0:
			return a.lerp(b, (a.z - z) / maxf(a.z - b.z, 0.0001))
	return pts[-1]

## Dónde hay que poner la mira para pegar en `target` (compensa caída y viento). Lo usa la ayuda de NORMAL y las pruebas.
func aim_for(target: Vector3) -> Vector3:
	var aim := target
	for i in 6:
		aim += target - impact_on_plane(aim, target.z)
	return aim

# ---------------------------------------------------------------- disparo

func can_fire() -> bool:
	return not flying and not in_air and mag > 0 and _clock() >= _ready_at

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

func fire() -> Dictionary:
	if not can_fire():
		if mag == 0 and not flying:
			Sfx.play_ui("bv_dry_fire", -4.0)
		return {"kind": "blocked"}
	mag -= 1
	shots += 1
	_ready_at = _clock() + CYCLE
	Sfx.play_ui("bv_sniper_shot", -6.0)
	get_tree().create_timer(0.6, true, false, true).timeout.connect(func(): Sfx.play_ui("bv_bolt_cycle", -6.0))
	var sight := camera.reticle_point() - muzzle()
	camera.kick()
	_b = {"pos": muzzle(), "vel": launch_dir(sight) * V0, "t": 0.0, "deformed": false, "dist": 0.0, "exclude": [], "bodies": 0}
	in_air = true
	var pv := {"kind": "fired", "aim": camera.reticle_point()}
	shot.emit(pv)
	if skip_flight:
		while in_air:
			_advance(1.0 / 60.0)              # pruebas: todo el vuelo en el acto (con su física)
	return pv

func _physics_process(delta: float) -> void:
	if in_air and not flying:
		_advance(delta)

## Vuelo en vivo: avanza la bala; si en el último tramo va a pegar en un cuerpo, arranca la toma.
func _advance(delta: float) -> void:
	var w := wind()
	if not skip_flight and not _b.get("seen", false):
		var look := simulate({"pos": _b.pos, "vel": _b.vel, "exclude": _b.exclude}, LOOKAHEAD, w)
		if not look.hit.is_empty() and str(look.hit.kind) == "hit":
			_b["seen"] = true
			_start_cine(look)
			return
	var r := simulate({"pos": _b.pos, "vel": _b.vel, "exclude": _b.exclude}, delta, w)
	_b.dist = float(_b.dist) + (_b.pos as Vector3).distance_to(r.pos)
	_b.pos = r.pos
	_b.vel = r.vel
	_b.t = float(_b.t) + float(r.t)
	if not r.hit.is_empty():
		_hit(r.hit, r.vel)
	elif float(_b.t) > 3.0 or (_b.pos as Vector3).y < -4.0:
		_stop(_b.pos)

## Qué hace la bala al chocar. Si sigue (atravesó o rebotó), actualiza _b y vuelve a volar.
func _hit(h: Dictionary, vel: Vector3) -> void:
	var sp := vel.length()
	var dir := vel.normalized()
	var res := h.duplicate()
	res["speed"] = sp
	res["dir"] = dir
	res["deformed"] = _b.deformed
	res["distance"] = float(_b.dist)
	if str(h.kind) != "hit":
		impact.emit(res)
	match str(h.kind):
		"hit":
			_body(h, vel)
			return
		"soft":
			(h.body as Destructible).apply_damage(120.0 * sp / V0, h.point, dir, "bullet", null)
			Fx.emit("splinter", h.point, -dir, 0.8)
			Sfx.play("impact_wood", h.point, 0.0, 1.0, 6.0)
			_continue(h.point + dir * 0.05, _scatter(dir, 0.08), sp * 0.72, true, [h.rid])
		"barrel":
			(h.body as Destructible).apply_damage(400.0, h.point, dir, "bullet", null)
			_stop(h.point)
		"trap":
			(h.trap as CampaignTrap).trigger()
			_stop(h.point)
		"noise":
			_stop(h.point)
		_:
			var n: Vector3 = h.get("normal", -dir)
			var graze := absf(dir.dot(n))
			var surf := str((h.body as Node).get_meta("surface", "concrete")) if is_instance_valid(h.get("body")) else "concrete"
			if surf == "wood" and sp > 250.0:
				# madera (tronco, palés, cajas, carretes): la atraviesa, sale deformada, desviada y más lenta
				Fx.emit("splinter", h.point, n, 0.9)
				Sfx.play("impact_wood", h.point, 0.0, 1.0, 6.0)
				_continue(h.point + dir * 0.45, _scatter(dir, 0.12), sp * 0.55, true, [h.rid])
				return
			Fx.emit("spark" if surf in ["metal", "concrete"] else "dust", h.point, n, 0.6)
			Fx.emit("dust", h.point, n, 0.7)
			Sfx.play("impact_metal" if surf == "metal" else "impact_concrete", h.point, 0.0, 1.0, 8.0)
			if graze < 0.22 and sp > 300.0 and surf in ["metal", "concrete"]:
				# rebote: ángulo rasante, sale reflejada, deformada y mucho más lenta
				Sfx.play("ricochet" if Sfx.has("ricochet") else "impact_metal", h.point, -2.0, 1.2, 6.0)
				_continue(h.point + n * 0.02, _scatter(dir.bounce(n).normalized(), 0.1), sp * 0.45, true, [])
			else:
				_stop(h.point)

## Desvío al azar de hasta `ang` rad (lo que hace una bala deformada al atravesar algo).
func _scatter(dir: Vector3, ang: float) -> Vector3:
	var side := dir.cross(Vector3.UP).normalized()
	return dir.rotated(Vector3.UP, randf_range(-ang, ang)).rotated(side, randf_range(-ang * 0.7, ang * 0.7)).normalized()

func _stop(p: Vector3) -> void:
	if not in_air:
		return
	in_air = false
	landed.emit({"bodies": int(_b.get("bodies", 0)), "point": p})

func _continue(p: Vector3, dir: Vector3, speed: float, deformed: bool, exclude: Array) -> void:
	if speed < 120.0:
		_stop(p)
		return
	_b.pos = p
	_b.vel = dir * speed
	_b.deformed = bool(_b.deformed) or deformed
	_b.exclude = (_b.exclude as Array) + exclude
	_b.erase("seen")

## Impacto en un cuerpo: daño según la energía; si sale, sigue (deformada si tocó hueso) hacia lo que haya detrás.
func _body(h: Dictionary, vel: Vector3) -> void:
	var a := h.actor as Actor
	if not is_instance_valid(a):
		_stop(h.point)
		return
	if int(_b.bodies) == 0:
		hits += 1
	_b.bodies = int(_b.bodies) + 1
	var sp := vel.length()
	var k := sp / V0
	var deformed := bool(_b.deformed)
	# daño según la velocidad que le queda (lo grave lo decide la anatomía: órganos, arterias, huesos)
	# (deformada se abre en hongo: entrega su energía más rápido, penetra menos)
	var info := {"type": "bullet", "damage": BASE_DAMAGE * k * (1.2 if deformed else 1.0), "zone": h.zone, "bone": h.bone, "point": h.point,
		"dir": vel.normalized(), "sniper": true, "speed": sp, "distance": float(_b.dist), "penetration": (4.0 if deformed else 15.0) * k,
		"pellets": 1, "ammo": "std", "kind": "sniper", "deformed": deformed, "ricochet": deformed,
		"chain": int(_b.get("chain", 0))}
	Sfx.play("impact_flesh", h.point, 2.0, 1.0, 5.0)
	a.take_damage(info)
	var res := {"kind": "hit", "actor": a, "zone": h.zone, "point": h.point, "speed": sp, "deformed": deformed, "lethal": a.is_dead(),
		"chain": int(_b.get("chain", 0))}
	impact.emit(res)
	flight_done.emit(res)
	var ex: Dictionary = a.last_hit_info.get("bullet_exit", {})
	if ex.is_empty():
		_stop(h.point)                                       # quedó adentro
		return
	# sale: pierde velocidad (más si rompió hueso) y se deforma; sigue desde el orificio de salida
	var out_k := 0.42 if bool(ex.bone) else 0.68
	var bt := get_tree().get_first_node_in_group("bullet_time") as BulletTime
	_b["chain"] = int(_b.get("chain", 0)) + 1
	_continue(ex.point, (ex.dir as Vector3).normalized(), sp * out_k, bool(ex.bone) or int(ex.deflected) > 0, a.hitbox_rids())
	if not in_air:
		return
	_b["seen"] = true                                        # lo que sigue no abre otra toma de vuelo: la toma por dentro del siguiente
	if bt and bt.phase != "" and not skip_flight:
		_resume_after(bt)
	else:
		_advance_until_stop()

func _resume_after(bt: BulletTime) -> void:
	while is_instance_valid(bt) and bt.phase != "":
		await get_tree().process_frame
	_advance_until_stop()

## Lo que queda del vuelo después de atravesar (corto): se resuelve en el acto.
func _advance_until_stop() -> void:
	var n := 0
	while in_air and n < 120:
		_advance(1.0 / 60.0)
		n += 1

# ---------------------------------------------------------------- toma de la bala

func _start_cine(look: Dictionary) -> void:
	flying = true
	var pts: Array = look.points
	var lens := [0.0]
	for i in range(1, pts.size()):
		lens.append(float(lens[-1]) + (pts[i - 1] as Vector3).distance_to(pts[i]))
	_cine = {"t0": _clock(), "pts": pts, "lens": lens, "hit": look.hit, "vel": look.vel, "spin": 0.0, "ring": 0.0}
	TimeFx.slowmo(0.004, FLIGHT + 1.5, "sniper", 0.0)
	camera.snap = true
	camera.near = 0.02
	get_tree().call_group("hud", "set_cinematic", true)
	fx.start(BulletTime.bullet_mesh(bool(_b.deformed)))
	Sfx.play_ui("bullet_whoosh", 0.0, 0.75)

func _process(_d: float) -> void:
	if not flying:
		return
	var u := clampf((_clock() - float(_cine.t0)) / FLIGHT, 0.0, 1.0)
	# muy rápida al principio; se frena al acercarse al cuerpo (la velocidad tiende a cero en u = 1)
	var s := 1.0 - pow(1.0 - u, 2.4)
	var lens: Array = _cine.lens
	var total: float = lens[-1]
	var target := total * s
	var i := 1
	while i < lens.size() - 1 and float(lens[i]) < target:
		i += 1
	var pts: Array = _cine.pts
	var a: Vector3 = pts[i - 1]
	var b: Vector3 = pts[i]
	var seg := maxf(float(lens[i]) - float(lens[i - 1]), 0.0001)
	var pos := a.lerp(b, clampf((target - float(lens[i - 1])) / seg, 0.0, 1.0))
	var dir := (b - a).normalized()
	var speed := pow(1.0 - u, 1.4)                         # 1 → 0: velocidad «en pantalla»
	_cine.spin = float(_cine.spin) + 0.05 + speed * 0.5
	fx.place(pos, dir, float(_cine.spin), speed, (_cine.vel as Vector3).length())
	# cámara: de tres cuartos atrás, cerca; en el final se abre al costado y mira el punto de entrada
	var side := dir.cross(Vector3.UP).normalized()
	var end_p: Vector3 = _cine.hit.point
	var chase := pos - dir * 0.24 + Vector3.UP * 0.06 + side * 0.2         # cerca, pero afuera del cono de la onda de choque
	var flank := end_p + side * 0.9 + Vector3.UP * 0.12 - dir * 0.35
	var k := smoothstep(0.7, 1.0, u)
	camera.override_target(chase.lerp(flank, k), (pos + dir * 0.14).lerp(end_p, k), lerpf(46.0, 32.0, k))
	if u >= 1.0:
		flying = false
		fx.stop()
		camera.snap = false
		TimeFx.end_slowmo()
		get_tree().call_group("hud", "set_cinematic", false)
		_b.pos = _cine.hit.point
		_b.vel = _cine.vel
		_hit(_cine.hit, _cine.vel)
		var bt := get_tree().get_first_node_in_group("bullet_time") as BulletTime
		if bt == null or bt.phase == "":
			camera.release_override()
