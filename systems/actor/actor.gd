class_name Actor
extends CharacterBody3D
## Lo común de todo personaje (jugador, rivales y la figura del menú): cuerpo, zonas de impacto, armas en la mano, acciones de una sola vez
## (golpe, granada, usar algo), daño, reacciones y muerte. Lo que se mueve y pelea en la partida es c90_actor.gd; la figura quieta del menú,
## figura.gd. Hasta la 0.99.20 acá vivía también el juego de costado (parkour, escaleras de mano, tiro en un plano, domo): se sacó entero.

signal damaged(info: Dictionary)
signal died(info: Dictionary)
signal shot_fired(projectile: int, weapon: Firearm)
signal weapon_changed
signal noise_made(radius: float)

enum State { GROUND, AIR, ACTION, DOWN, DEAD }

const P := "mixamorig_"
const BOT_DAMAGE_TO_PLAYER := 0.6   ## balance PvE: los bots pegan menos que el jugador (en PvP es 1)
## Cuánto multiplica el daño cada zona.
const ZONE_MULT := {"head": 3.5, "neck": 2.5, "torso": 1.0, "pelvis": 0.9, "arm": 0.55, "leg": 0.6, "hand": 0.4, "foot": 0.4}
## Velocidad propia de cada clip de locomoción (m/s): la reproducción se escala para que los pies no patinen.
const CLIP_SPEED := {"walk_f": 1.4, "walk_b": 1.3, "run_f": 3.3, "run_b": 2.6, "sprint_f": 5.4, "sprint_b": 4.0,
	"cwalk_f": 1.3, "cwalk_b": 1.2, "injured_walk_f": 1.0, "injured_walk_b": 0.9, "pistol_walk_f": 1.4, "pistol_walk_b": 1.3, "pistol_run_f": 3.4, "pistol_run_b": 2.7}

@export var character_id := "oliver"
@export var team := 0
@export var max_health := 100.0
@export var is_player := false

var inp := ActorInput.new()
var injuries := Injuries.new()
var laser: MeshInstance3D           ## láser desde la boca del cañón hasta donde pega
var laser_dot: MeshInstance3D
var menu_pose := false              ## portada: nunca apunta, el arma sigue la animación (el cuerpo mira al edificio)
var laser_enabled := true           ## false en la vitrina de la Armería
var state := State.GROUND
var health := 100.0
var facing := 1.0                   ## +1 mira a +X, -1 a -X
var aim_dir := Vector2(1, 0)        ## PERSISTENTE, en el mundo
var recoil_angle := 0.0             ## patada del arma (se recupera sola; no cambia aim_dir)
var speed_target := 0.0
var crouching := false
var stunned := 0.0
var noise_level := 0.0              ## último ruido de pasos (radio en m), para el HUD
var model: Node3D
var skel: Skeleton3D
var ap: AnimationPlayer
var ik: ArmIK
var slot: Node3D                    ## arma de fuego entre las manos (lo coloca ArmIK)
var knife_node: Node3D
var hand_r: BoneAttachment3D
var hitboxes: Array[Area3D] = []
var reach: Area3D
## inventario de armas
var weapons := {}                   ## "primary" (arma larga) / "back" (segunda arma larga, colgada de la mochila) / "secondary" (pistola) → Firearm
var current := "fists"              ## "primary" | "back" | "secondary" | "knife" | "fists"
var has_knife := true
var boost_t := 0.0                    ## s que le quedan de adrenalina
var spec_cd := 0.0                    ## s hasta poder volver a usar la especialidad
var charge := {}                      ## consumible → puntos que le quedan a la unidad empezada (se conserva si se interrumpe la curación)
var layout := {}                      ## dónde está cada cosa que lleva: contenedor → espacios [{id, n} o null] (ver Carry.sync_layout)
var armor := {}                       ## casco / chaleco puestos: tipo → pieza {id, dur} (la vida útil baja con los golpes)
var grenades := {"frag": 2, "smoke": 1, "stun": 0, "incendiary": 0, "c4": 0}
var grenade_kind := "frag"
var inventory: Inventory
var last_hit_info := {}
var killer: Node = null
## estado interno
var _anim := ""
var _action_anim := ""
var _action_t := 0.0
var _action_cb := Callable()
var _action_events: Array = []      ## [[fracción, Callable, hecho]]
var _combo := 0
var _combo_t := 0.0
var _grenade_hold := false
var _yaw := 0.0
var _ik_w := 0.0
var _cap: CollisionShape3D
var _time := 0.0
var _aim_prev := Vector2.ZERO
var _down_t := 0.0
var interact_target: Node = null    ## lo que se puede USAR ahora (para el botón contextual)
var action_progress := -1.0         ## 0..1 mientras se fuerza una caja, etc. (barra del HUD)

func _ready() -> void:
	health = max_health
	collision_layer = 2
	collision_mask = 1 | 8
	floor_max_angle = deg_to_rad(50)
	floor_snap_length = 0.3
	safe_margin = 0.02
	platform_on_leave = CharacterBody3D.PLATFORM_ON_LEAVE_ADD_VELOCITY
	_cap = CollisionShape3D.new()
	var c := CapsuleShape3D.new()
	c.radius = 0.28
	c.height = 1.74
	_cap.shape = c
	_cap.position.y = 0.87
	add_child(_cap)
	_build_body()
	if is_player:
		_build_reach()
	inventory = Inventory.new()
	if is_player:
		add_to_group("player")
	add_to_group("actors")
	_yaw = facing * deg_to_rad(90.0)

# ---------------------------------------------------------------- construcción

func _build_body() -> void:
	model = CharacterModel.instantiate(character_id)
	model.name = "Body"
	add_child(model)
	skel = model.get_node("Skeleton3D")
	ap = AnimationPlayer.new()
	ap.name = "AnimationPlayer"
	model.add_child(ap)
	ap.add_animation_library("", CharacterModel.anim_library(character_id))
	ap.playback_default_blend_time = 0.18
	ik = ArmIK.new()
	ik.name = "ArmIK"
	skel.add_child(ik)
	ik.setup()
	ik.curl_r = -1.0
	ik.curl_l = -1.0
	ik.grip_r = {}
	ik.grip_l = {}
	ik.enabled_arms = false
	slot = Node3D.new()
	slot.name = "WeaponSlot"
	skel.add_child(slot)
	ik.weapon_node = slot
	hand_r = BoneAttachment3D.new()
	hand_r.bone_name = P + "RightHand"
	skel.add_child(hand_r)
	knife_node = _make_knife()
	hand_r.add_child(knife_node)
	knife_node.visible = false
	_build_hitboxes()
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).set_meta("actor_mesh", true)
	_play("idle", 0.0)

## Cuchillo de combate (procedural: hoja + guarda + mango). Se reemplaza por un GLB cuando exista.
func _make_knife() -> Node3D:
	var root := Node3D.new()
	root.name = "Knife"
	var blade := MeshInstance3D.new()
	var bm := PrismMesh.new()
	bm.size = Vector3(0.028, 0.17, 0.006)
	blade.mesh = bm
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.72, 0.74, 0.76)
	steel.metallic = 0.9
	steel.roughness = 0.25
	blade.material_override = steel
	blade.position = Vector3(0, 0.165, 0)
	root.add_child(blade)
	var guard := MeshInstance3D.new()
	var gm := BoxMesh.new()
	gm.size = Vector3(0.05, 0.012, 0.018)
	guard.mesh = gm
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.08, 0.08, 0.08)
	dark.roughness = 0.6
	guard.material_override = dark
	guard.position = Vector3(0, 0.075, 0)
	root.add_child(guard)
	var handle := MeshInstance3D.new()
	var hm := CylinderMesh.new()
	hm.top_radius = 0.014
	hm.bottom_radius = 0.016
	hm.height = 0.11
	handle.mesh = hm
	handle.material_override = dark
	handle.position = Vector3(0, 0.02, 0)
	root.add_child(handle)
	# en el espacio del hueso de la mano Mixamo: Y va hacia los dedos; el cuchillo sale por el lado del pulgar
	root.position = Vector3(0.0, 0.08, 0.03)
	root.rotation = Vector3(deg_to_rad(90), 0, 0)
	return root

## Zonas de impacto: cápsulas en los huesos (capa 3). Los proyectiles y los golpes leen "zone" y "bone".
func _build_hitboxes() -> void:
	var defs := [["Head", "head", 0.17, 0.0], ["Neck", "neck", 0.07, 0.0], ["Spine2", "torso", 0.17, 0.0],
		["Spine", "torso", 0.16, 0.0], ["Hips", "pelvis", 0.16, 0.0],
		["LeftArm", "arm", 0.06, 1.0], ["LeftForeArm", "arm", 0.05, 1.0], ["RightArm", "arm", 0.06, 1.0],
		["RightForeArm", "arm", 0.05, 1.0], ["LeftUpLeg", "leg", 0.085, 1.0], ["LeftLeg", "leg", 0.065, 1.0],
		["RightUpLeg", "leg", 0.085, 1.0], ["RightLeg", "leg", 0.065, 1.0],
		["LeftHand", "hand", 0.05, 1.0], ["RightHand", "hand", 0.05, 1.0], ["LeftFoot", "foot", 0.055, 1.0], ["RightFoot", "foot", 0.055, 1.0]]
	for d in defs:
		var b := skel.find_bone(P + str(d[0]))
		if b < 0:
			continue
		var att := BoneAttachment3D.new()
		att.bone_name = P + str(d[0])
		skel.add_child(att)
		var area := Area3D.new()
		area.collision_layer = 4
		area.collision_mask = 0
		area.monitoring = false
		area.monitorable = true
		area.set_meta("actor", self)
		area.set_meta("zone", d[1])
		area.set_meta("bone", P + str(d[0]))
		var cs := CollisionShape3D.new()
		var r: float = d[2]
		var length := 0.25
		var kids := skel.get_bone_children(b)
		if not kids.is_empty():
			length = skel.get_bone_global_rest(kids[0]).origin.distance_to(skel.get_bone_global_rest(b).origin)
		if d[1] == "head":
			var s := SphereShape3D.new()
			s.radius = r
			cs.shape = s
			cs.position = Vector3(0, 0.09, 0.02)
		else:
			var cap := CapsuleShape3D.new()
			cap.radius = r
			cap.height = maxf(length + (r * 2.0 if d[3] > 0.0 else r), r * 2.0 + 0.01)
			cs.shape = cap
			cs.position = Vector3(0, length * 0.5, 0)
		area.add_child(cs)
		att.add_child(area)
		hitboxes.append(area)

func _build_reach() -> void:
	reach = Area3D.new()
	reach.collision_layer = 0
	reach.collision_mask = 32
	reach.monitorable = false
	var cs := CollisionShape3D.new()
	var s := SphereShape3D.new()
	s.radius = 0.9
	cs.shape = s
	cs.position = Vector3(0, 1.0, 0)
	reach.add_child(cs)
	add_child(reach)

func hitbox_rids() -> Array:
	var out := [get_rid()]
	for h in hitboxes:
		out.append(h.get_rid())
	return out

# ---------------------------------------------------------------- armas

func give_weapon(slot_name: String, weapon_id: String) -> Firearm:
	if weapons.has(slot_name):
		(weapons[slot_name] as Firearm).queue_free()
	var f := Firearm.create(weapon_id)
	f.visible = false
	slot.add_child(f)
	weapons[slot_name] = f
	if current == "fists" or current == slot_name:
		equip(slot_name)
	return f

func weapon() -> Firearm:
	return weapons.get(current) as Firearm

func equip(slot_name: String) -> void:
	if slot_name == "knife" and not has_knife:
		return
	if slot_name in ["primary", "back", "secondary"] and not weapons.has(slot_name):
		return
	var w := weapon()
	if w:
		w.cancel_reload()
	current = slot_name
	for k in weapons:
		(weapons[k] as Firearm).visible = k == current
	knife_node.visible = current == "knife"
	var f := weapon()
	if f:
		ik.use_attached_weapon = true
		ik.enabled_arms = true
		# calibrar dónde va el arma respecto de la mano con una pose de apuntado (como en Nexus)
		var anim_name := "pistol_idle" if f.is_pistol else "idle_aim"
		var anim := ap.get_animation(anim_name)
		ik.calibrate_attach(anim, 0.0, f.grip, f.support, f.is_pistol)
		ik.weapon_support_kind = f.support_kind
		ik.weapon_extended = f.extended
		ik.weapon_length = f.length
		ik.grip_r = ArmIK.GRIP_PISTOL_R if f.is_pistol else ArmIK.GRIP_RIFLE_R
		ik.grip_l = ArmIK.GRIP_HANDGUARD_L
		Sfx.play("equip", global_position, -8.0)
	else:
		ik.use_attached_weapon = false
		ik.enabled_arms = false
		ik.grip_r = {}
		ik.grip_l = {}
		ik.weapon_target_w = 0.0
	_anim = ""
	weapon_changed.emit()

func cycle_weapon() -> void:
	var order := ["primary", "back", "secondary", "knife", "fists"]
	var i := order.find(current)
	for n in range(1, 6):
		var cand: String = order[(i + n) % order.size()]
		if cand == "fists" or (cand == "knife" and has_knife) or weapons.has(cand):
			equip(cand)
			return

func _process(delta: float) -> void:
	_update_visual(delta)

func _crouch_shape(c: bool) -> void:
	var cap := _cap.shape as CapsuleShape3D
	var h := 1.2 if c else 1.74
	if not is_equal_approx(cap.height, h):
		cap.height = h
		_cap.position.y = h * 0.5

func _ray(from: Vector3, to: Vector3, mask := 1 | 8) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to, mask)
	q.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(q)

# ---------------------------------------------------------------- acciones (animaciones de una vez)

## Reproduce una animación de una sola vez. events: [[fracción 0..1, Callable]] (golpe, soltar granada…).
func _action(anim_name: String, speed := 1.0, done := Callable(), events := []) -> void:
	if ap.get_animation(anim_name) == null:
		if done.is_valid():
			done.call()
		return
	_action_anim = anim_name
	_action_t = 0.0
	_action_cb = done
	_action_events = []
	for e in events:
		_action_events.append([e[0], e[1], false])
	_play(anim_name, 0.1, speed, true)

func _update_action(delta: float) -> void:
	if _action_anim == "":
		return
	var a := ap.get_animation(_action_anim)
	var len_s := a.length / maxf(absf(ap.speed_scale), 0.01) if a else 0.5
	_action_t += delta
	var k := _action_t / maxf(len_s, 0.01)
	for e in _action_events:
		if not e[2] and k >= e[0]:
			e[2] = true
			(e[1] as Callable).call()
	if k >= 0.97:
		var cb := _action_cb
		_action_anim = ""
		_anim = ""
		_action_cb = Callable()
		if cb.is_valid():
			cb.call()

func busy() -> bool:
	return _action_anim != "" or state in [State.ACTION, State.DOWN, State.DEAD]

# ---------------------------------------------------------------- combate

func _handle_weapon_input(delta: float) -> void:
	var w := weapon()
	if w:
		w.tick(delta)
	if inp.switch_to != "" and _action_anim == "" and state in [State.GROUND, State.AIR]:
		if inp.switch_to == "next":
			cycle_weapon()
		else:
			equip(inp.switch_to)
	if state in [State.ACTION, State.DOWN] or stunned > 0.0:
		return
	if inp.reload and w:
		w.start_reload()
	if inp.melee and (_action_anim == "" or _combo_t > 0.0):
		_melee()
	# granada: mantener = mostrar el arco, soltar = lanzar
	if inp.grenade and not _grenade_hold and grenades.get(grenade_kind, 0) > 0 and _action_anim == "":
		_grenade_hold = true
	elif not inp.grenade and _grenade_hold:
		_grenade_hold = false
		_throw_grenade()
	if w and _action_anim == "" and inp.fire and not w.reloading:
		if w.trigger(true, _time):
			_shoot(w)
	elif w:
		w.trigger(false, _time)
	if w and w.mag == 0 and w.reserve > 0 and not w.reloading and inp.fire:
		w.start_reload()

## Lo que hace a su manera cada uno (c90_actor.gd).
func _update_visual(_delta: float) -> void:
	pass
func _shoot(_w: Firearm) -> void:
	pass
func _melee_hit(_anim_name: String, _dir: float) -> void:
	pass
func _release_grenade(_kind: String) -> void:
	pass
func _armor_absorb(_zone: String, _amount: float, _info: Dictionary) -> float:
	return 0.0
func fire_dir() -> Vector3:
	return Vector3(aim_dir.x, 0.0, -aim_dir.y).normalized()

const COMBO := ["punch_jab", "punch_cross", "kick_front"]
const MELEE := {
	"punch_jab": {"t": 0.32, "dmg": 9.0, "h": 1.45, "reach": 0.75, "speed": 1.5, "force": 1.5, "sound": "punch"},
	"punch_cross": {"t": 0.38, "dmg": 13.0, "h": 1.45, "reach": 0.8, "speed": 1.4, "force": 2.0, "sound": "punch"},
	"punch_hook": {"t": 0.42, "dmg": 15.0, "h": 1.5, "reach": 0.75, "speed": 1.3, "force": 2.5, "sound": "punch"},
	"kick_front": {"t": 0.42, "dmg": 20.0, "h": 0.95, "reach": 1.0, "speed": 1.35, "force": 4.0, "sound": "kick"},
	"kick_side": {"t": 0.45, "dmg": 24.0, "h": 1.05, "reach": 1.1, "speed": 1.2, "force": 5.0, "sound": "kick"},
	"stab": {"t": 0.42, "dmg": 45.0, "h": 1.3, "reach": 0.85, "speed": 1.6, "force": 1.0, "sound": "knife_stab"},
	"stab_reverse": {"t": 0.45, "dmg": 55.0, "h": 1.35, "reach": 0.85, "speed": 1.5, "force": 1.0, "sound": "knife_stab"},
}

func _melee() -> void:
	var anim_name: String
	if current == "knife":
		anim_name = "stab" if _combo % 2 == 0 else "stab_reverse"
	else:
		anim_name = COMBO[_combo % COMBO.size()]
	_combo += 1
	_combo_t = 0.75
	if _combo >= 3 and current != "knife":
		_combo = 0
	var m: Dictionary = MELEE[anim_name]
	var w := weapon()
	if w:
		w.visible = false       # el arma se guarda un instante para golpear
	var f := facing
	_action(anim_name, m.speed, func():
		if weapon():
			weapon().visible = true
		, [[m.t / ap.get_animation(anim_name).length * m.speed if ap.get_animation(anim_name) else 0.4, func(): _melee_hit(anim_name, f)]])
	Sfx.play("swing", global_position + Vector3.UP * 1.3, -10.0, randf_range(0.9, 1.15), 3.0, self)

func _throw_grenade() -> void:
	if grenades.get(grenade_kind, 0) <= 0 or busy():
		return
	grenades[grenade_kind] -= 1
	var kind := grenade_kind
	var w := weapon()
	if w:
		w.visible = false
	Sfx.play("grenade_pin", global_position + Vector3.UP * 1.4, -6.0, 1.0, 4.0, self)
	_action("throw_grenade", 2.2, func():
		if weapon():
			weapon().visible = true
		, [[0.42, func(): _release_grenade(kind)]])

# ---------------------------------------------------------------- daño

func take_damage(info: Dictionary) -> void:
	var zone := str(info.get("zone", "torso"))
	var t := str(info.get("type", ""))
	var dir: Vector3 = info.get("dir", -fire_dir())
	var punto: Vector3 = info.get("point", global_position + Vector3.UP * 1.2)
	var bala := t in ["bullet", "fragment"]
	var afx: Dictionary = info.get("ammo_fx", {})
	if state == State.DEAD:                                       # al cuerpo caído también le quedan las marcas y se sacude
		if bala and skel:
			info["victim"] = self
			_sangra(info, punto, dir, clampf(float(info.get("damage", 30.0)) / 30.0, 0.5, 3.0) * float(afx.get("blood", 1.0)), true, false)
			damaged.emit(info)
		return
	var amount := float(info.get("damage", 10.0))
	if bala:
		amount *= float(ZONE_MULT.get(zone, 1.0))
		amount -= _armor_absorb(zone, amount, info)
	elif t == "punch" and zone in ["torso", "pelvis"]:
		amount *= 0.6                                              # al cuerpo duele, pero menos que a la cara
	# la mitad del daño de una bala es la herida que deja (Injuries); a veces la protección evita esa mitad
	var evita := info.has("armor_block") and randf() < float(info.armor_block) * 0.8
	var herida := injuries.process(self, info) if skel and not evita else 0.0
	amount = amount * (0.5 if bala or t == "knife" else 1.0) + herida
	var src = info.get("shooter")
	if is_player and src is Actor and is_instance_valid(src) and (src as Actor).team != team:
		amount *= BOT_DAMAGE_TO_PLAYER
	if is_player and Settings.haptics and amount > 3.0:
		Input.vibrate_handheld(clampi(int(amount * 4.0), 30, 220))
	info["final_damage"] = amount
	info["victim"] = self
	health -= amount
	info["lethal"] = health <= 0.0
	last_hit_info = info
	damaged.emit(info)
	if bala or t in ["knife", "blast"] or (t in ["punch", "kick"] and amount > 12.0):
		# cuánta sangre sale depende de la potencia del arma (un .338 o un 7,62 salpican mucho más que una pistola)
		var pasa: bool = t == "bullet" and (zone in ["head", "neck", "arm", "leg", "hand", "foot"] or str(afx.get("type", "")) == "ap")
		_sangra(info, punto, dir, clampf(float(info.get("damage", amount)) / 30.0, 0.5, 3.0) * float(afx.get("blood", 1.0)), pasa or float(afx.get("wound", 1.0)) > 1.6, pasa)
	if health <= 0.0:
		_die(info)
		return
	_react(info, amount)

## La salpicadura y, si fue una bala, el agujero en la ropa. `pasa`: atravesó de lado a lado (deja también el de salida).
func _sangra(info: Dictionary, punto: Vector3, dir: Vector3, fuerza: float, salpica_atras: bool, pasa: bool) -> void:
	if Blood.instance == null:
		return
	Blood.instance.spray(punto, dir, salpica_atras, fuerza)
	if str(info.get("type", "")) in ["bullet", "fragment"]:
		Blood.instance.wound(self, str(info.get("bone", "")), punto, dir, fuerza, pasa, float((info.get("ammo_fx", {}) as Dictionary).get("wound", 1.0)))

## Golpes, patadas y explosiones (a las balas reacciona c90_actor.gd).
func _react(info: Dictionary, amount: float) -> void:
	if state == State.DOWN:
		return
	var t := str(info.get("type", "bullet"))
	var force := float(info.get("force", 0.0))
	if t == "blast" or (t in ["punch", "kick"] and force >= 4.0 and randf() < 0.35):
		_knock_down()
		return
	if not t in ["punch", "kick"] or (_action_anim in ["throw_grenade", "getting_up"] and amount < 20.0):      # un golpecito no corta algo importante
		return
	var anim_name := "hit_stomach_big" if amount > 15.0 else "hit_stomach"
	if str(info.get("zone", "torso")) in ["head", "neck"]:
		anim_name = "hit_uppercut" if str(info.get("anim", "")) == "punch_hook" else ("hit_head_big" if amount > 12.0 else "hit_head")
	if weapon():
		weapon().visible = true
	_action(anim_name, 1.3)
	if stunned <= 0.0 and amount > 20.0:
		stunned = 0.25

func _knock_down() -> void:
	state = State.DOWN
	_down_t = 1.6
	_action("knocked_down", 1.2)
	Sfx.play("body_fall", global_position, -2.0, 1.0, 10.0, self)

func stun(seconds: float) -> void:
	stunned = maxf(stunned, seconds)

func heal(amount: float) -> void:
	if state != State.DEAD:
		health = minf(health + amount, max_health)

func _die(info: Dictionary) -> void:
	state = State.DEAD
	killer = info.get("shooter")
	_cap.disabled = false
	_action_anim = ""
	ik.enabled_arms = false
	ik.use_attached_weapon = false
	var w := weapon()
	if w:
		w.visible = false
	injuries.on_death()
	collision_layer = 0
	# las zonas de impacto SIGUEN activas: el cuerpo caído recibe los disparos que siguen
	Sfx.play("body_fall", global_position, 0.0, 1.0, 12.0, self)
	died.emit(info)

func is_dead() -> bool:
	return state == State.DEAD

# ---------------------------------------------------------------- interacción

func _find_interactable() -> void:
	interact_target = null
	if state != State.GROUND or busy():
		action_progress = -1.0 if state != State.ACTION else action_progress
		return
	var best: Node = null
	var bd := 999.0
	for a in reach.get_overlapping_areas():
		if a is Interactable and (a as Interactable).can_use(self):
			var d := (a as Node3D).global_position.distance_to(global_position + Vector3.UP)
			if d < bd:
				bd = d
				best = a
	interact_target = best
	if inp.interact and best:
		(best as Interactable).use(self)

## Acción larga con barra (forzar una caja con el cuchillo, apretar el botón del ascensor…).
func begin_task(anim_name: String, seconds: float, on_done: Callable) -> void:
	state = State.ACTION
	velocity = Vector3.ZERO
	action_progress = 0.0
	_play(anim_name, 0.2, 1.0, true)
	_tarea = [_time, seconds, on_done]

var _tarea := []                       ## [cuándo empezó, cuánto tarda, qué pasa al terminar]
func _seguir_tarea() -> void:
	if _tarea.is_empty():
		return
	var listo := false
	if state != State.ACTION:
		_tarea = []
		return
	if inp.move.length() > 0.6 or inp.jump:                       # caminar la corta
		listo = true
	else:
		action_progress = clampf((_time - float(_tarea[0])) / float(_tarea[1]), 0.0, 1.0)
	if listo or action_progress >= 1.0:
		var cb: Callable = _tarea[2]
		_tarea = []
		state = State.GROUND
		action_progress = -1.0
		_anim = ""
		if not listo:
			cb.call()

# ---------------------------------------------------------------- imagen (animación + pose del arma)

func _play(anim_name: String, blend := 0.18, speed := 1.0, force := false) -> void:
	if ap == null or ap.get_animation(anim_name) == null:
		return
	if anim_name == _anim and not force:
		ap.speed_scale = speed
		return
	_anim = anim_name
	ap.play(anim_name, blend)
	ap.speed_scale = speed
	if force:
		ap.seek(0.0, true)
