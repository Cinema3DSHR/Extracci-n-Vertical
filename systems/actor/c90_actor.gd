extends Actor
## Operador (o NPC) del laboratorio, con cámara en 3.ª persona (c90_camera). Hereda TODO de Actor (lesiones, armas, animaciones,
## cadena de IK de los brazos) pero se mueve en el plano del piso (x, z) en vez del plano vertical del 2.5D:
##  * aim_dir sigue siendo (x = este, y = NORTE = −z en el mundo): así los joysticks, el mouse y la IA no cambian.
##  * el cuerpo mira hacia donde apunta; el movimiento y el apuntado son independientes (joystick izquierdo / derecho).
##  * los disparos salen por C90Shots (rayo horizontal a la altura del cañón; puede dar en cabeza, torso o piernas según la zona de impacto).
## Sin class_name (se carga con preload): viaja en el paquete de código, sin APK nueva.

const PZ := preload("res://systems/actor/piezas.gd")
const HERIDAS_ROPA := preload("res://systems/actor/heridas_ropa.gd")
const LENTE := preload("res://systems/actor/lente.gd")
const PROTE := preload("res://systems/actor/proteccion.gd")
const CARG := preload("res://systems/inventory/cargadores.gd")
const SHOTS := preload("res://systems/map/c90_shots.gd")
const Opt := preload("res://systems/map/c90_options.gd")
const HUMO := preload("res://systems/fx/humo.gd")
const GRANADAS := preload("res://systems/fx/granadas.gd")
const IKS := preload("res://systems/actor/c90_arm_ik.gd")
const CUBIERTA := preload("res://systems/actor/cubierta.gd")
const SEGUN := preload("res://systems/actor/segun_distancia.gd")
const CLEAR := preload("res://systems/actor/c90_arm_clear.gd")
const SET := preload("res://systems/actor/c90_anim_set.gd")
const MV := preload("res://systems/actor/c90_moves.gd")
const PASOS := preload("res://systems/audio/c90_pasos.gd")
const ESPACIO := preload("res://systems/audio/espacio.gd")
const SONS := preload("res://systems/audio/c90_sonidos.gd")
const WEAPON_LEN := 1.0                 ## cuánto sobresale el fusil por delante del pecho (m): si hay pared más cerca, el cuerpo «retrocede» visualmente
const STRAFE_SPEED := 1.25              ## m/s a los que corresponde el ciclo de las animaciones de caminar de costado

var lean_in := 0.0                      ## -1 = asomarse a la izquierda, +1 = a la derecha (lo manda el juego: botones / teclas Q y E)
var _lean := 0.0
var lab_anim := ""                     ## LABORATORIO DE ANIMACIONES: fuerza este clip (vacío = juego normal)
var lab_speed := 1.0
var lab_free := false                   ## laboratorio: sin IK de brazos (muertes, clips que traen su propia pose)
var ritmo := -1.0                       ## >= 0: camina a esta velocidad (m/s), no a la que da el joystick (companero.gd)
var ritmo_bajo := false                 ## … y con el paso de sigilo
var gait := "idle"                      ## idle / sneak / walk / run
const SNEAK_MAX := 0.85
var _push := 0.0
var _lean_ray_cd := 0.0
## ---- operador táctico (ver docs/ANIMACIONES_OPERADOR.md: qué hace cada animación y dónde se conecta)
var posture := "stand"                  ## stand (de pie) · crouch (agachado, cadera baja) · prone (cuerpo a tierra)
var prone_in := false                   ## lo manda el juego (botón TENDERSE / tecla Z)
var shoulder_left := false              ## preferencia: tirar desde el hombro izquierdo (botón HOMBRO)
var shoulder_auto := true               ## inclinarse a la izquierda pasa el fusil al hombro izquierdo; a la derecha, al derecho
var melee_style := ""                   ## arma blanca: "" cuchillo · "machete" · "espada"
var with_pack := false                  ## lleva mochila visible (la mochila de la acción MOCHILA)
var xik                                 ## el mismo ik (c90_arm_ik), sin tipo: para usar sus miembros nuevos
var xclear                              ## c90_arm_clear: saca del torso los brazos libres (después del IK)
var _sh := 0.0                          ## 0 = hombro derecho … 1 = izquierdo (animado)
var _sh_left := false
var lado_mira := 0.0                     ## usando la mira de 45°, el hombro que esa mira pide (1 derecho, −1 izquierdo; 0 = libre): inclinarse o andar de costado no lo cambia
var canto := 0.0                         ## apuntando por la mira de 45°: 1 derecha, −1 izquierda (lo pone la partida)
var _proc := {}                         ## acción procedural en curso (ver _start_proc)
var _rl := {}                           ## recarga en curso
var _hits: Array = []                   ## últimos impactos [tiempo, daño] (ráfagas → otra muerte)
var _flinch := Vector3.ZERO             ## sacudón del tronco por un impacto (x adelante/atrás, z costado; rad)
var _yaw_off := 0.0                     ## giro extra del cuerpo durante una acción (la patada viene después de un giro)
var _drag = null                        ## compañero / cuerpo que arrastra
var _drag_prev := "stand"
var _stowed := {}                       ## slot → copia visual del arma guardada (fusil en la espalda, pistola en la funda)
var _props := {}                        ## utilería: cargador / cartucho en la mano, mochila
var filo := 1.0                         ## > 1: JUEGO DE ARMAS, el cuchillo del último escalón (baja de una) y también pega con el botón de tirar
var lastre := 1.0                       ## < 1: lleva algo que pesa (el maletín): no puede correr a fondo
var _melee_keep := false                ## el golpe se da con el arma en la mano (culatazo): no se esconde
var _cycle_t := 0.0                     ## bombeo / cerrojo en curso
var _cycle_len := 0.0

func _ready() -> void:
	super._ready()
	# el motor saca del mundo las zonas de impacto de un cuerpo dormido (lejos del jugador): los tiros lo atravesaban sin hacerle nada (dueño 24/12)
	for h in hitboxes:
		h.disable_mode = CollisionObject3D.DISABLE_MODE_KEEP_ACTIVE
	damaged.connect(_impacto)
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	wall_min_slide_angle = 0.0                    # de fábrica son 15°: chocar casi de frente un canto (marco, columna, contenedor) lo dejaba clavado; así siempre resbala
	collision_mask = 1 | 8 | 2
	floor_snap_length = 0.0
	facing = 1.0
	var cs := _cap.shape as CapsuleShape3D
	cs.radius = 0.32                    # los mapas se validan con 0,36: esos 4 cm de sobra evitan engancharse en las puntas de las barandas y los marcos

## El cuerpo de siempre, pero con el IK de operador (c90_arm_ik: cambio de hombro y modo títere) en lugar del ArmIK base.
func _build_body() -> void:
	super._build_body()
	var old := ik
	var n = IKS.new()
	old.name = "ArmIK_base"
	n.name = "ArmIK"
	var idx := old.get_index()
	skel.add_child(n)
	skel.move_child(n, idx)
	n.setup()
	n.curl_r = old.curl_r
	n.curl_l = old.curl_l
	n.grip_r = old.grip_r
	n.grip_l = old.grip_l
	n.enabled_arms = false
	n.weapon_node = slot
	skel.remove_child(old)
	old.free()
	ik = n
	xik = n
	xclear = CLEAR.new()
	xclear.name = "ArmClear"
	skel.add_child(xclear)
	skel.move_child(xclear, n.get_index() + 1)    # después del IK: corrige la pose ya resuelta
	trapo = TRAPO.new()
	trapo.name = "Trapo"
	trapo.actor = self
	skel.add_child(trapo)                         # muerte de trapo (c90_trapo)
	golpes = GOLPES.new()
	golpes.name = "Golpes"
	skel.add_child(golpes)                        # último: la reacción a los impactos se suma a la pose final

## REACCIÓN A LOS IMPACTOS (vivo, cayendo o en el piso): el hueso golpeado se sacude con física (c90_golpes) y el cuerpo retrocede.
const EQUIPO := preload("res://systems/actor/equipo.gd")
const GOLPES := preload("res://systems/actor/c90_golpes.gd")
const TRAPO := preload("res://systems/actor/c90_trapo.gd")
const CURA := preload("res://systems/actor/curar.gd")
const HAB := preload("res://systems/actor/habilidades.gd")
const ESP := preload("res://systems/actor/especialidades.gd")
var mej := HAB.Efecto.new()             ## lo que le cambian sus habilidades y su especialidad (jugador y bots, las mismas cuentas)
const VIDRIOS := preload("res://systems/torre/vidrios.gd")
var golpes
var trapo
const DECEL := 26.0                   ## m/s² con que se frena solo (caído, haciendo algo)
const AIM_RATE := 119.0               ## °/s con que gira un rival
var _aim_step_prev := 0.0
var _empuje := Vector3.ZERO
var _charco := false
func _impacto(info: Dictionary) -> void:
	var t := str(info.get("type", "bullet"))
	if golpes == null or not (t in ["bullet", "fragment", "knife", "blast"]):
		return
	var dir: Vector3 = info.get("dir", -aim_world())
	var k := clampf(float(info.get("damage", 30.0)) / 30.0, 0.5, 2.2)
	var hueso := str(info.get("bone", ""))
	var punto: Vector3 = info.get("point", global_position + Vector3.UP * 1.2)
	var plano := Vector3(dir.x, 0.0, dir.z).normalized()
	if state == State.DEAD:
		if trapo and trapo.activo:
			trapo.golpe(hueso, punto, dir, k)
			golpes.golpe(hueso, punto, dir, k * 0.45)    # además, el espasmo del hueso
			return
	golpes.golpe(hueso, punto, dir, k)
	if state != State.DEAD and not is_player:
		_empuje = (_empuje + plano * k * 0.5).limit_length(1.0)

func _fisica_golpes(delta: float) -> void:
	if state == State.DEAD:
		_empuje = Vector3.ZERO
		if trapo and trapo.activo:
			golpes.tirado = 1.0 if trapo.fuerza < 0.5 else 0.0
			if not _charco and trapo.en_piso_t > 0.45 and Blood.instance:
				_charco = true
				Blood.instance.charco(trapo.x[TRAPO.PEL])
	elif _empuje.length() > 0.02:
		move_and_collide(_empuje * delta)            # respeta paredes y muebles
		_empuje = _empuje.move_toward(Vector3.ZERO, 4.0 * delta)

## Los demás, según cuánto se los ve (segun_distancia.gd); el jugador, los muñecos del menú y los de laboratorio, siempre enteros.
var _segun
var cub = null                          ## a cubierto contra una pared (cubierta.gd): sólo el jugador, en 3.ª persona
func _process(delta: float) -> void:
	if is_player or lab_free or menu_pose or lab_anim != "" or skel == null or ap == null:
		super(delta)
		return
	if _segun == null:
		_segun = SEGUN.new(self)
	_segun.tic(delta)

func _physics_process(delta: float) -> void:
	_time += delta
	_fisica_golpes(delta)
	if injuries.deaf > 0.0:
		injuries.deaf = maxf(injuries.deaf - delta, 0.0)
		if is_player:
			Sfx.set_deaf(injuries.deaf)
	if injuries.dolor_t > 0.0:
		injuries.dolor_t = maxf(injuries.dolor_t - delta, 0.0)
	ESP.tic(self, delta)
	if injuries.bleeding > 0.0 and state != State.DEAD:
		health -= injuries.bleeding * delta * mej.aguante
		if health <= 0.0:
			_die({"type": "bleed", "zone": "torso", "dir": Vector3.DOWN})
	if fuego_t > 0.0 and state != State.DEAD:
		_arde(delta)
	stunned = maxf(stunned - delta, 0.0)
	_combo_t = maxf(_combo_t - delta, 0.0)
	recoil_angle = move_toward(recoil_angle, 0.0, delta * deg_to_rad(18.0))
	_giro = lerpf(_giro, absf(angle_difference(_aim_prev.angle(), aim_dir.angle())) / maxf(delta, 0.001), clampf(delta * 10.0, 0.0, 1.0))
	_aim_prev = aim_dir
	_peso_arma(delta)
	if state != State.DEAD:
		_update_aim(delta)
		_handle_weapon_input(delta)
	if state != State.DEAD:
		_posture_update()
	if state == State.GROUND or state == State.AIR:
		state = State.GROUND
		_move_top(delta)
		_pasos(delta)
	else:
		_move_stopped(delta)
	if str(_proc.get("id", "")) != "ventana":                      # trepando, la altura la lleva el salto
		_seguir_piso(delta)
	velocity.y = 0.0
	_update_action(delta)
	_seguir_tarea()
	_update_proc(delta)
	_update_drag()
	if state != State.DEAD and is_player:
		_find_interactable()
		if inp.jump and state == State.GROUND and _proc.is_empty():
			vault_window()
	inp.clear_edges()

# ---------------------------------------------------------------- peso y retroceso (dueño 23/12: «sensación de disparo real y de impacto
# real, lentitud táctica y pesadez»). El arma patea de verdad: sube la mira del que dispara, empuja el hombro y mueve la cámara; una ráfaga
# larga se abre; apuntar con la mira frena los pies pero junta los tiros; un fusil pesado se mueve más lento que una pistola.
const PESO := {"pistol": 1.0, "smg": 0.96, "rifle": 0.91, "shotgun": 0.89, "dmr": 0.85, "sniper": 0.79, "launcher": 0.76}
var apunta_mira := 0.0                   ## 0 … 1 = apuntando con la mira (lo pone c90_game; los bots, al pelear quietos)
var supresion := 0.0                     ## 0 … 1: balas que pasan cerca de la cabeza (abre los tiros y sacude la vista)
var calor := 0.0                         ## 0 … 1: ráfaga sostenida
var retro := 0.0                         ## m que el arma se fue para atrás en este momento (resorte)
var _retro_v := 0.0
var _giro := 0.0                         ## rad/s con que se está girando la mira
var _sube := 0.0                         ## rad que el retroceso levantó la mira y todavía no bajó
var _sin_tiro := 9.0
var _sin_tiro_ant := 9.0                 ## s entre este tiro y el anterior
var _por_subir := Vector2.ZERO           ## retroceso que todavía no llegó a la mira (x = rumbo, y = altura; rad)
signal pateo(k: float)                   ## salió un tiro del jugador (la cámara lo siente)

func peso_arma() -> float:
	var w := weapon()
	return float(PESO.get(str(w.stats.get("class", "rifle")), 0.9)) / sqrt(PZ.ef(w, "pz_peso")) if w else 1.0

func _peso_arma(delta: float) -> void:
	PZ.al_dia(weapon())                                          # cambiar de munición (actor.gd) repone las cifras de fábrica
	_sin_tiro += delta
	protegido = maxf(protegido - delta, 0.0)
	if filo > 1.0 and current == "knife" and inp.fire:
		inp.melee = true
	if mej.recarga > 1.0:
		var wr := weapon()
		if wr != null and wr.reloading:
			wr.reload_t = maxf(wr.reload_t - delta * (mej.recarga - 1.0), 0.001)
	calor = maxf(calor - delta * (0.5 if _sin_tiro < 0.15 else 1.9), 0.0)
	supresion = maxf(supresion - delta * 0.7, 0.0)
	_retro_v += (-retro * 330.0 - _retro_v * 20.0) * delta      # hombro: cede, aguanta y vuelve con un rebote chico
	retro = clampf(retro + _retro_v * delta, -0.02, 0.12)
	if _por_subir != Vector2.ZERO:                               # la mira sube en unos 50 ms, no de golpe en un cuadro (era lo que se sentía seco)
		var q := _por_subir * (1.0 - exp(-delta * 38.0))
		_por_subir -= q
		if _por_subir.length() < 0.00002:
			_por_subir = Vector2.ZERO
		pitch = minf(pitch + q.y, deg_to_rad(75.0))
		aim_dir = aim_dir.rotated(q.x)
	if _sube > 0.0 and _sin_tiro > 0.12:                         # al soltar el gatillo la mira vuelve sola la mayor parte
		var b := minf(_sube, delta * deg_to_rad(9.0))
		_sube -= b
		pitch -= b * 0.8

var linterna := false                    ## prendida (sólo alumbra si el arma la lleva puesta)
func lente(w: Firearm) -> Vector3:
	return w.global_transform * (w.get_meta("luz") as Vector3) if w.has_meta("luz") else w.muzzle_world()

## Bípode apoyado: agachado o cuerpo a tierra, quieto.
func apoyado(w: Firearm) -> bool:
	return w.stats.has("pz_bipode") and posture != "stand" and Vector2(velocity.x, velocity.z).length() < 0.35

func _patada(w: Firearm) -> void:
	protegido = 0.0
	var g := float(w.stats.recoil) * (0.42 if posture == "prone" else (0.68 if crouching else 1.0)) * lerpf(1.0, 0.82, apunta_mira) * (float(w.stats.pz_bipode) if apoyado(w) else 1.0) * mej.retro * mej.a_retro
	_sin_tiro_ant = _sin_tiro
	_sin_tiro = 0.0
	_retro_v += 1.15 + 0.30 * minf(g, 7.0)
	calor = minf(calor + (0.055 + 0.03 * minf(g, 4.0)) * PZ.ef(w, "pz_calor") * mej.frio, 1.0)
	if not is_player:
		return
	if vista_persona:
		var s := deg_to_rad(minf(g, 8.0) * 0.30) * (1.0 - 0.75 * clampf(_sube / deg_to_rad(6.0), 0.0, 1.0))
		_sube += s
		_por_subir += Vector2(deg_to_rad(minf(g, 8.0)) * 0.13 * (sin(_time * 7.0) + randf_range(-0.7, 0.7)), s)
	pateo.emit(g)
	if Settings.haptics and _sin_tiro_ant > 0.075:      # seco y corto en los automáticos, largo en los que patean de verdad
		Input.vibrate_handheld(int(lerpf(16.0, 55.0, clampf((g - 1.0) / 5.0, 0.0, 1.0))), clampf(0.45 + g * 0.09, 0.0, 1.0))

## Una bala ajena pasó a `d` metros de la cabeza (c90_shots).
func rozo(d: float) -> void:
	supresion = minf(supresion + lerpf(0.34, 0.12, clampf(d / 1.4, 0.0, 1.0)) * mej.frio, 1.0)
	if is_player:
		TimeFx.shake(0.07)

## Mapa de varios pisos: los pies siguen el piso y las escaleras. Si el borde quedó atrás (techo de un contenedor, una plataforma), cae con
## gravedad y siente el golpe; antes aparecía abajo de un cuadro al otro.
var _vcae := 0.0
var _alt_en := Vector3(0, -1e6, 0)
var _alt_y := 0.0
var _alt_t := 0.0
func _seguir_piso(delta: float) -> void:
	if not PASOS.multinivel:
		global_position.y = 0.0
		return
	_alt_t -= delta                                              # parado en el mismo lugar, el piso es el mismo: no se busca de nuevo en cada paso
	if _alt_t <= 0.0 or global_position.distance_squared_to(_alt_en) > 0.0001:
		_alt_t = 0.15
		_alt_y = PASOS.altura(global_position.x, global_position.z, global_position.y)
		_alt_en = global_position
	var y := _alt_y
	if state == State.DEAD or (_vcae <= 0.0 and global_position.y - y < 0.45):
		global_position.y = y
		return
	_vcae += 12.0 * delta
	global_position.y -= _vcae * delta
	if global_position.y > y:
		return
	global_position.y = y
	if _vcae > 3.0:
		Sfx.play(PASOS.pisada(global_position, "corre")[0], global_position, 4.0, 0.86, 12.0, self)       # los dos pies juntos, con todo el peso
		ESPACIO.sonar(PASOS.pisada(global_position, "corre")[0], global_position, 1.0, 0.94, 0.0, self)
		stunned = maxf(stunned, clampf((_vcae - 3.0) * 0.07, 0.05, 0.45))
		_flinch += Vector3(0.12, 0.0, 0.0)
		if is_player:
			TimeFx.shake(clampf(_vcae * 0.05, 0.1, 0.4))
		if _vcae > 8.0:                                       # más de ~2,7 m: duele
			take_damage({"type": "fall", "zone": "leg", "damage": (_vcae - 8.0) * 14.0, "dir": Vector3.DOWN, "point": global_position})
	_vcae = 0.0

## Cuándo apoya cada pie en cada clip de caminar o correr: {clip: [fase 0…1, …]} (tools/pisadas/medir.gd).
static var _pisa := {}
var _step_t := 0.0                       ## metros desde la última pisada
var pies := 0.0                          ## pisadas dadas, contando la que está en el aire (entero = un pie recién apoyado): brazos_1p.gd hamaca el arma con esto
var _fase := -1.0
var _fase_c := ""

## ¿Apoyó un pie en este cuadro? El sonido sale con la pisada que se ve. Con las piernas quietas o en otra cosa (rival lejano sin animar, patada), por distancia.
func _apoya(paso: float) -> bool:
	if _pisa.is_empty():
		var d = JSON.parse_string(FileAccess.get_file_as_string("res://data/pisadas.json")) if FileAccess.file_exists("res://data/pisadas.json") else null
		_pisa = d if d is Dictionary else {"-": []}
	var c := str(ap.current_animation) if ap != null else ""
	var fs: Array = _pisa.get(c, [])
	if fs.is_empty() or ap.current_animation_length <= 0.0:
		_fase_c = ""
		pies = floorf(pies) + minf(_step_t / paso, 0.999)
		return _step_t >= paso
	var f: float = fposmod(ap.current_animation_position / ap.current_animation_length, 1.0)
	var antes := _fase if _fase_c == c else f
	_fase = f
	_fase_c = c
	var n := fs.size()
	var i := 0                                               # entre qué pisadas va
	while i < n and f >= float(fs[i]): i += 1
	var a := float(fs[i - 1]) if i > 0 else float(fs[n - 1]) - 1.0
	var b := float(fs[i]) if i < n else float(fs[0]) + 1.0
	pies = floorf(pies) + minf((f - a) / maxf(b - a, 0.05), 0.999)
	for q in fs:
		if fposmod(f - float(q), 1.0) < fposmod(f - antes, 1.0) and fposmod(f - antes, 1.0) < 0.5:
			return _step_t > 0.2
	return _step_t > paso * 1.8

## Pasos según el piso (ver c90_pasos.gd). Correr se oye lejos (la IA lo escucha por NoiseBus); sigilo casi nada.
func _pasos(delta: float) -> void:
	var sp := Vector2(velocity.x, velocity.z).length()
	if sp < 0.3 or posture == "prone":
		noise_level = move_toward(noise_level, 0.0, delta * 10.0)
		return
	noise_level = lerpf(0.8, 16.0, clampf((sp - 0.5) / 4.7, 0.0, 1.0)) * (0.5 if crouching else 1.0) * mej.ruido()
	_step_t += delta * sp                                    # metros desde la última pisada
	if not _apoya(0.72 if gait != "run" else 0.95):
		return
	_step_t = 0.0
	pies = floorf(pies) + 1.0
	sonar_paso(noise_level, clampf(sp / 5.0, 0.0, 1.0), "corre" if gait == "run" else "camina")
	if VIDRIOS.yo != null and VIDRIOS.yo.pisa(global_position):      # pedazos de vidrio: agachado cruje poco, corriendo se oye en todo el piso
		var vr := lerpf(3.0, 13.0, clampf(sp / 4.0, 0.0, 1.0)) * (0.6 if crouching else 1.0)
		ESPACIO.sonar("nf_vidrio_pisa", global_position, lerpf(-14.0, -3.0, clampf(sp / 4.0, 0.0, 1.0)), randf_range(0.92, 1.08), vr, self)
		noise_level = maxf(noise_level, vr)
	NoiseBus.emit_noise(global_position, noise_level, self)
	noise_made.emit(noise_level)

## El golpe del pie, con lugar (systems/audio/espacio.gd). Los de los demás se oyen más que los propios: son los que avisan (dueño 24/12: «escuchar toc, toc, toc»).
## fuerza 0 (agazapado) … 1 (corriendo). También lo usan los bots simulados que andan cerca (systems/modes/incursion.gd).
func sonar_paso(_ruido: float, fuerza: float, ritmo := "") -> void:
	if ritmo == "":
		ritmo = "corre" if fuerza > 0.55 else "camina"
	if is_player and (crouching or gait == "sneak"):
		ritmo = "sigilo"
	var vol := (lerpf(-18.0, -4.0, fuerza) if is_player else lerpf(-8.0, 4.0, fuerza)) + randf_range(-1.2, 0.6)
	if not is_player and EQUIPO.oye > 0:
		vol += 4.5 if EQUIPO.oye == 1 else 7.5
	vol += linear_to_db(mej.ruido())
	if not is_player and SHOTS.oyente != null and is_instance_valid(SHOTS.oyente):
		vol += SHOTS.oyente.mej.oye_db()
	var p: Array = PASOS.pisada(global_position, ritmo, get_instance_id())
	ESPACIO.sonar(p[0], global_position, vol + float(p[1]), 1.0, 0.0, self)
	if not is_player and fuerza > 0.75:                      # corriendo se le mueve el equipo
		ESPACIO.sonar("gear_rattle", global_position + Vector3.UP, vol - 9.0, randf_range(0.9, 1.1), 0.0, self)

# ---------------------------------------------------------------- apuntado (sin el «espejo» del 2.5D)

var cam_yaw := 0.0                       ## rumbo de la cámara (0 = norte arriba); con la cámara que gira los sticks se leen respecto de la pantalla (lo pone c90_camrot.gd)

## Vector de stick (este, norte) respecto de la pantalla → respecto del mundo.
func _stick(v: Vector2) -> Vector2:
	if cam_yaw == 0.0:
		return v
	var c := cos(cam_yaw)
	var sn := sin(cam_yaw)
	return Vector2(v.x * c + v.y * sn, -v.x * sn + v.y * c)

var pitch := 0.0                         ## apuntado VERTICAL (rad, + = arriba): mirar libre
var vista_persona := false               ## el stick derecho / el dedo GIRA la vista (izquierda/derecha) en vez de señalar una dirección
var apunta_ok := false                   ## el arma está arriba, apuntando (clip «apunta» y el IK sosteniéndola): recién ahí la cámara va a la mira

func _update_aim(delta := 1.0 / 60.0) -> void:
	if vista_persona and is_player and not inp.aim_snap:
		var x := inp.aim.x
		var dzp := Settings.aim_deadzone
		if absf(x) > dzp and stunned <= 0.0:
			var tp := pow(clampf((absf(x) - dzp) / maxf(1.0 - dzp, 0.05), 0.0, 1.0), Settings.aim_curve)
			var stp := -signf(x) * deg_to_rad(165.0) * Settings.aim_sens_h * (0.12 + 0.88 * tp) * delta
			stp = lerpf(stp, _aim_step_prev, Settings.aim_smooth)
			_aim_step_prev = stp
			aim_dir = Vector2.from_angle(aim_dir.angle() + stp)
		else:
			_aim_step_prev = lerpf(_aim_step_prev, 0.0, 0.5)
			if absf(_aim_step_prev) > 1e-5:
				aim_dir = Vector2.from_angle(aim_dir.angle() + _aim_step_prev)
		facing = 1.0
		return
	var in_aim := _stick(inp.aim)
	var mag := in_aim.length()
	var dz := Settings.aim_deadzone if is_player else 0.2
	if mag > dz and stunned <= 0.0:
		var tgt := in_aim.normalized()
		if inp.aim_snap:
			aim_dir = tgt
		else:
			var a := aim_dir.angle()
			var diff := angle_difference(a, tgt.angle())
			var t := clampf((mag - dz) / maxf(1.0 - dz, 0.05), 0.0, 1.0)
			t = pow(t, Settings.aim_curve if is_player else 1.0)
			var sens := Settings.aim_sens_h if is_player else 1.0
			var rate := deg_to_rad(Settings.aim_max_speed * 1.5 if is_player else AIM_RATE) * (0.15 + 0.85 * t) * sens
			rate *= clampf(0.3 + 0.7 * absf(diff) / deg_to_rad(12.0), 0.3, 1.0)          # freno de precisión cerca del objetivo
			var step := clampf(diff, -rate * delta, rate * delta)
			step = lerpf(step, _aim_step_prev, Settings.aim_smooth if is_player else 0.0)
			_aim_step_prev = step
			aim_dir = Vector2.from_angle(a + step)
	else:
		_aim_step_prev = 0.0
	facing = 1.0

## Dirección del disparo en el MUNDO (horizontal): aim_dir = (este, norte) → (x, 0, −norte).
func aim_world() -> Vector3:
	return Vector3(aim_dir.x, 0.0, -aim_dir.y).normalized()

func fire_dir() -> Vector3:
	var sway := 0.0
	if injuries.arm > 0.0 or injuries.head > 0.0 or injuries.hand > 0.0:
		sway = (sin(_time * 2.1) * 0.6 + sin(_time * 5.3) * 0.4) * deg_to_rad(2.5) * (injuries.aim_penalty() - 1.0)
	var p := pitch if vista_persona else 0.0
	return (aim_world() * cos(p) + Vector3.UP * sin(p)).rotated(Vector3.UP, sway)

func aim_pitch() -> float:
	return pitch if vista_persona else 0.0

# ---------------------------------------------------------------- movimiento en el plano del piso

## PIQUE (0.99.37, dueño: «si yo lo estiro más, él corre rápido… y se cansa y ahí empieza a correr normal»): el joystick pasado del borde. Dura unos 8 s liviano y 4,5
## cargado; sin aire se sigue corriendo normal, y con un tercio recuperado se puede de nuevo. Correr normal no cansa. La inyección de estamina: 90 s sin gastar aire.
const PIQUE := 1.25
var estira := false                       ## el joystick está pasado del borde (player_controller.gd)
var aire := 1.0
var estamina_t := 0.0
var _sin_aire := false
## Cuánto lo frena lo que lleva puesto (1 = nada).
func _lento() -> float:
	return 1.0 - (1.0 - float(get_meta("paso", 1.0))) * mej.peso * mej.a_peso
func _cansa(spd: float, delta: float, de_frente: bool) -> float:
	estamina_t = maxf(estamina_t - delta, 0.0)
	mej.pique = estira and gait == "run" and spd > 0.1 and posture == "stand" and not _sin_aire and apunta_mira < 0.3 and de_frente and not injuries.renguea()
	if mej.pique:
		if estamina_t <= 0.0:
			aire = maxf(aire - delta / (lerpf(8.0, 4.5, clampf((1.0 - _lento()) / 0.25, 0.0, 1.0)) * mej.aire), 0.0)
		_sin_aire = aire <= 0.0
		ESP.pico(self, delta)
		return spd * PIQUE
	aire = minf(aire + delta * mej.repone / (8.0 if gait == "idle" else 12.0), 1.0)
	_sin_aire = _sin_aire and aire < 0.34 and estamina_t <= 0.0
	return spd

func _move_top(delta: float) -> void:
	var mv_w := _stick(inp.move)
	var raw := mv_w if stunned <= 0.0 and _action_anim == "" else mv_w * 0.3
	if _action_anim in ["punch_jab", "punch_cross", "punch_hook", "kick_front", "kick_side", "stab", "stab_reverse", "throw_grenade"]:
		raw *= 0.25
	if not _proc.is_empty() and bool(_proc.get("lock", true)):
		raw = Vector2.ZERO
	crouching = posture != "stand"
	var tilt := clampf(raw.length(), 0.0, 1.0)
	var dir := Vector3(raw.x, 0.0, -raw.y).normalized() if tilt > 0.01 else Vector3.ZERO
	# Tres marchas según cuánto se inclina el joystick: despacito = SIGILO (paso corto, silueta baja, apuntando), medio = paso táctico, a fondo = corre
	var k := clampf((tilt - 0.12) / 0.88, 0.0, 1.0)
	var spd := 0.0
	if k < 0.38:
		gait = "sneak"
		spd = lerpf(0.25, SNEAK_MAX, k / 0.38)
	elif k < 0.8:
		gait = "walk"
		spd = lerpf(0.9, Opt.vel, (k - 0.38) / 0.42)
	else:
		gait = "run"
		spd = lerpf(Opt.vel * 1.3, Opt.vel * 2.1, (k - 0.8) / 0.2)
	if tilt <= 0.01:
		gait = "idle"
		spd = 0.0
	if ritmo >= 0.0 and tilt > 0.01:                                   # el compañero: la velocidad que le marca el que va adelante
		spd = ritmo
		gait = "run" if spd > Opt.vel * 1.25 and posture == "stand" else ("sneak" if ritmo_bajo else "walk")
	spd *= (1.0 if is_player or ritmo >= 0.0 else 0.8) * (1.5 if boost_t > 0.0 else 1.0) * injuries.speed_mult()
	if gait == "run":
		spd *= mej.corre * mej.a_corre
	spd *= mej.anda if mej.a_peso > 0.0 else 1.0
	if is_player:
		spd = _cansa(spd, delta, dir.dot(aim_world()) > 0.3)
	if posture == "prone":
		# cuerpo a tierra: se avanza o se retrocede en el eje del arma (de costado casi nada)
		var fk := dir.dot(aim_world())
		spd = minf(spd, 0.32 if fk > 0.0 else 0.28) * clampf(absf(fk) * 1.2, 0.2, 1.0)
	elif crouching:
		spd = minf(spd * mej.agachado, mej.agachado) if ritmo < 0.0 else minf(spd, mej.agachado * 1.35)
	elif weapon() != null and dir.length() > 0.0 and gait != "run":
		var fwd_k := dir.dot(aim_world())
		if fwd_k < 0.35:
			spd *= lerpf(0.72, 1.0, clampf((fwd_k + 1.0) / 1.35, 0.0, 1.0))        # de costado y de espaldas: más lento
	if gait == "sneak" and weapon() != null and dir.length() > 0.0 and absf(dir.dot(aim_world())) < 0.5:
		spd *= 0.6                      # paso lateral táctico (abrir y juntar): más corto que el de frente
	spd *= _lento()                          # lo que pesa el equipo (equipo.gd › paso)
	if _drag != null:
		spd = minf(spd, 0.8)
	if stunned > 0.0:
		spd *= 0.4
	if str(_proc.get("id", "")) == "curar":
		spd = minf(spd, float(_proc.get("paso", 0.8)))           # la venda frena; la inyección y las pastillas, no (curar.gd)
	if injuries.renguea():
		spd = minf(spd, 0.9)
	spd *= lastre * peso_arma() * lerpf(1.0, mej.paso_mira, apunta_mira) * (1.0 - 0.18 * supresion)
	speed_target = spd
	var want := dir * spd
	var v := Vector3(velocity.x, 0.0, velocity.z)
	var rate := (6.0 if want.length() > v.length() else 8.0) * (0.55 + 0.45 * peso_arma())      # arranca y frena con inercia
	v = v.move_toward(want, rate * delta)
	velocity = v
	_mover(delta)
	_crouch_shape(crouching)
	noise_level = lerpf(noise_level, v.length() * (0.8 if gait == "sneak" or posture == "prone" else 2.0), 0.1)

## Dos cuerpos en el mismo punto exacto reciben el mismo empujón y salen JUNTOS a 34 m/s, a través de todo (tests/encimados). Un paso más largo que
## el que da la velocidad se recorta a 6 cm con un rumbo distinto para cada uno: se separan en un instante y sin saltos.
## Y contra un canto finito, justo de frente, se corre al costado que esté libre (tests/cantos): sólo si le faltan menos de 38 cm para pasar.
var _lado_canto := 1.0
func _mover(delta: float) -> void:
	var antes := global_position
	var quiere := Vector3(velocity.x, 0.0, velocity.z)
	move_and_slide()
	var paso := global_position - antes
	if quiere.length() > 0.5 and paso.length() < quiere.length() * delta * 0.25:
		var d := quiere.normalized()
		for s: float in [_lado_canto, -_lado_canto]:
			var l := Vector3(-d.z, 0.0, d.x) * s
			if not test_move(global_transform, l * 0.38) and not test_move(global_transform.translated(l * 0.38), d * 0.3):
				_lado_canto = s
				move_and_collide(l * quiere.length() * 0.6 * delta)
				break
		return
	if paso.length() > velocity.length() * delta + 0.15:
		global_position = antes + paso.limit_length(0.06).rotated(Vector3.UP, randf_range(-1.3, 1.3))

func _move_stopped(delta: float) -> void:
	velocity = Vector3(velocity.x, 0.0, velocity.z).move_toward(Vector3.ZERO, DECEL * delta)
	_mover(delta)
	if state == State.DOWN:
		_down_t -= delta
		if _down_t <= 0.0:
			state = State.ACTION
			_action("getting_up", 1.4, func(): state = State.GROUND)

# ---------------------------------------------------------------- disparo desde arriba

func _shoot(w: Firearm) -> void:
	PZ.al_dia(w)
	var st := w.stats
	var dirv := fire_dir()
	var desde_ojos: bool = is_player and brazos != null and brazos.activo
	var from: Vector3 = brazos.camara.ojo if desde_ojos else w.muzzle_world()      # 1.ª persona: el tiro va al centro de la vista
	var boca: Vector3 = brazos.boca() if desde_ojos else w.muzzle_world()
	if not desde_ojos:                                    # ni la cabeza asomada ni el caño pueden quedar del otro lado de una pared o de una hoja: el tiro sale de este lado
		var centro := global_position + Vector3(0, 1.35 if not crouching else 0.95, 0)
		var pecho := centro + _lean_vec()
		var wall := _ray(centro, pecho, 1 | 16)
		if wall.is_empty():
			wall = _ray(pecho, from, 1 | 16)
		if not wall.is_empty():
			from = (wall.position as Vector3) - ((wall.position as Vector3) - centro).normalized() * 0.05
	var exclude := hitbox_rids()
	# qué abre los tiros: correr, girar la mira de golpe, la ráfaga larga y que te estén tirando; qué los junta: la mira, agacharse, el pecho a tierra
	var chaos := clampf(clampf(velocity.length() / 3.6, 0.0, 1.0) * 1.0 + clampf((_giro - 1.2) / 5.0, 0.0, 1.0) * 0.7 + calor * 0.75 + supresion * 0.5, 0.0, 1.8)
	var firme := lerpf(0.7, 0.1, apunta_mira) * (0.55 if posture == "prone" else 1.0)     # quieto y apuntando, el primer tiro va donde marca la mira
	var junta := lerpf(PZ.ef(w, "pz_cadera"), 1.0, apunta_mira) * (0.5 if apoyado(w) else 1.0)     # láser y empuñaduras: sin apuntar, más juntos; bípode apoyado, la mitad
	var o := SHOTS.de_arma(w, boca if desde_ojos else null)
	for n in int(st.pellets):
		var spread := junta * mej.spread * mej.a_spread * deg_to_rad(float(st.spread)) * (0.6 if crouching else 1.0) * injuries.aim_penalty() * ((firme + chaos * lerpf(1.7, 0.75, apunta_mira)) if int(st.pellets) == 1 else 1.0 + chaos * 0.6)
		var d := dirv.rotated(Vector3.UP, randf_range(-spread, spread) * 0.5)
		d = d.rotated(d.cross(Vector3.UP).normalized(), randf_range(-spread, spread) * 0.35)        # un poco de dispersión vertical
		SHOTS.fire(get_tree(), from, d, float(st.damage), self, exclude, o)
	if o.has("quema") and int(st.pellets) > 1:            # aliento de dragón: la llamarada sale del caño
		for k in 4:
			HUMO.llama(boca + dirv * (0.35 + 0.75 * k), dirv, 0.8 + 0.55 * k, 0.20 + 0.05 * k)
	_patada(w)
	if not desde_ojos and PZ.ef(w, "pz_fogonazo") > 0.2:
		Fx.muzzle(w.muzzle_world(), dirv)                    # (en 1.ª persona el fogonazo lo dibuja brazos_1p en su propia arma)
	SONS.disparo(self, w, from, is_player)
	shot_fired.emit(-1, w)
	if is_player:
		if _casquillo_t < _time:                             # una vaina al piso, cuando para de tirar (no una por tiro: en ráfaga era un tintineo de vidrio)
			_casquillo_t = _time + 0.5
			_vaina_al_piso()

func _vaina_al_piso() -> void:
	while is_inside_tree() and _sin_tiro < 0.4:
		await get_tree().create_timer(0.2).timeout
	if is_inside_tree() and state != State.DEAD:
		Sfx.play("casing", global_position + Vector3(0, 0.05, 0) + aim_world().cross(Vector3.UP) * 0.6, -8.0, randf_range(0.92, 1.08))

var _casquillo_t := 0.0
var brazos = null                        ## brazos_1p.gd del jugador (c90_game); null en los demás
## En 1.ª persona el cuerpo propio no se dibuja (los rivales sí lo ven): sigue animado, con sus zonas de impacto.
func ocultar_cuerpo(on: bool) -> void:
	if model:
		model.visible = not on
	for n in _stowed.values() + _props.values():
		if is_instance_valid(n) and on:
			(n as Node3D).visible = false

# ---------------------------------------------------------------- visual

## Sector (0 = adelante, 1 = adelante-derecha, 2 = derecha, 3 = atrás-derecha, 4 = atrás, 5.. = lado izquierdo) del movimiento respecto de hacia dónde mira el cuerpo.
func _sector() -> int:
	var v := Vector3(velocity.x, 0.0, velocity.z)
	var fwd := aim_world()
	var right := fwd.cross(Vector3.UP)
	var ang := atan2(v.dot(right), v.dot(fwd))
	var sec := posmod(roundi(ang / (PI * 0.25)), 8)
	return sec if _esp < 0.5 else (8 - sec) % 8                # en espejo se usa la caminata del otro costado: reflejada, va para donde corresponde

const SUF := ["f", "fr", "r", "br", "b", "bl", "l", "fl"]

func _loco_anim() -> Array:
	if cub != null and cub.on:
		return cub.clip()
	var v := Vector3(velocity.x, 0.0, velocity.z)
	var aspeed := v.length()
	var w := weapon()
	var pistol := w != null and w.is_pistol
	if _drag != null:
		return ["cwalk_b", clampf(aspeed / float(CLIP_SPEED.cwalk_b), 0.4, 1.2)] if aspeed > 0.1 else ["crouch_aim", 1.0]
	if posture == "prone":
		if aspeed < 0.06:
			return ["lab_t_prone_idle", 1.0]
		var fwdp := v.dot(aim_world()) >= 0.0
		return ["lab_prone_fwd" if fwdp else "lab_prone_back", clampf(aspeed / (0.24 if fwdp else 0.29), 0.4, 1.6)]
	if crouching:
		if aspeed < 0.12:
			return ["crouch_aim" if w else "crouch_idle", 1.0]
		var cn: String = "cwalk_" + SUF[_sector()]
		return [cn, clampf(aspeed / float(CLIP_SPEED.get(cn, 1.3)), 0.45, 1.4)]
	if injuries.renguea():
		if aspeed < 0.12:
			return ["injured_idle" if w == null else ("pistol_idle" if pistol else "idle_aim"), 1.0]
		var fwd := _sector() in [0, 1, 7]
		var iw := "injured_walk_f" if fwd else "injured_walk_b"
		return [iw, clampf(aspeed / float(CLIP_SPEED[iw]), 0.5, 1.4)]
	if aspeed < 0.12:
		if w:
			return ["pistol_idle" if pistol else "idle_aim", 1.0]
		return ["knife_idle" if current == "knife" else "idle", 1.0]
	if PASOS.multinivel:                                     # escaleras del laboratorio: clips de subir / bajar escaleras (mixamo-respaldo)
		var esc := PASOS.escalera(global_position.x, global_position.z, global_position.y, velocity.z, velocity.x)
		if esc != 0:
			if esc > 0:
				return ["stairs_run_up" if gait == "run" else "stairs_up", clampf(aspeed / (3.0 if gait == "run" else 1.3), 0.6, 1.5)]
			return ["stairs_down", clampf(aspeed / 2.6, 0.3, 1.0)]
	var sec := _sector()
	var n: String
	if pistol:
		var back := sec in [3, 4, 5]
		if gait == "run":
			n = "pistol_run_b" if back else "pistol_run_f"
		else:
			n = "pistol_walk_b" if back else "pistol_walk_f"
		return [n, clampf(aspeed / float(CLIP_SPEED[n]), 0.45, 1.5)]
	if gait == "sneak" and w != null:
		# PASO TÁCTICO LENTO (un pie por vez, apuntando): adelante / lateral «abrir y juntar» / atrás (docs/CQB_REGLAS.md)
		var role := "tactico_lento_adelante"
		if sec in [2]:
			role = "tactico_lento_derecha"
		elif sec in [6]:
			role = "tactico_lento_izquierda"
		elif sec in [3, 4, 5]:
			role = "tactico_lento_atras"
		var rd: Dictionary = SET.ROLES[role]
		return [str(rd.clip), clampf(aspeed / float(rd.ref), 0.5, 1.7)]
	if gait == "sneak":
		return ["sneak_f" if sec in [0, 1, 7] else "walk_" + SUF[sec], clampf(aspeed / 0.9, 0.5, 1.4)]
	if gait == "run":
		n = "run_" + SUF[sec]
		return [n, clampf(aspeed / float(CLIP_SPEED.get(n, 3.3)), 0.6, 1.4)]
	n = "walk_" + SUF[sec]
	var ref: float = float(CLIP_SPEED.get(n, STRAFE_SPEED))
	return [n, clampf(aspeed / ref, 0.45, 1.5)]

## Desplazamiento lateral (m) de la CABEZA al asomarse hacia un costado, en el mundo (ojo, origen de los tiros, rayo contra la pared).
## El cuerpo NO se corre (dueño 20/12: «que incline el torso, no que se incline el jugador completo»): los pies quedan donde están y el tronco
## gira LEAN_DEG desde la cintura; la cabeza termina ~LEAN_HEAD m al costado. A la izquierda es lo mismo con el cuerpo en espejo
## (c90_arm_ik._espejar): cambia el pie, pasa el fusil al otro hombro y se inclina.
const LEAN_DEG := 32.0
const LEAN_HEAD := 0.3
func _lean_vec() -> Vector3:
	return aim_world().cross(Vector3.UP) * (_lean * LEAN_HEAD)

func _update_visual(delta: float) -> void:
	if model == null:
		return
	var proc_anim := str(_proc.get("anim", ""))
	if is_player:
		if cub == null:
			cub = CUBIERTA.new(self)
		if brazos != null and brazos.activo or state == State.DEAD:      # con los ojos del operador no hay cuerpo que apoyar
			cub.soltar()
			cub.k = 0.0
		else:
			cub.tic(delta)
	var ck: float = cub.k if cub != null else 0.0
	if _action_anim == "" and proc_anim == "" and state in [State.GROUND, State.AIR]:
		var la := _loco_anim()
		if lab_anim != "":
			la = [lab_anim, 0.0 if _needs_stow_first(lab_anim) else lab_speed]   # igual que en el juego: primero el fusil a la espalda
		_play(la[0], 0.2, la[1])
	# el cuerpo mira hacia donde apunta (sin arma: hacia donde camina)
	var look := aim_world()
	var w := weapon()
	if w == null and velocity.length() > 0.5 and _drag == null:
		look = Vector3(velocity.x, 0, velocity.z).normalized()
	if cub != null and cub.on:
		look = cub.frente()
	var target_yaw := atan2(look.x, look.z)
	_yaw = lerp_angle(_yaw, target_yaw, clampf(delta * 14.0, 0.0, 1.0))
	var can_lean := state == State.GROUND and posture != "prone" and _proc.is_empty() and _drag == null
	_lean = move_toward(_lean, clampf(lean_in, -1.0, 1.0) if can_lean else 0.0, delta * 7.0)      # inclinarse del todo en ~0,15 s
	_lean_ray_cd -= delta
	if _lean_ray_cd <= 0.0:                      # fusil contra una pared: el cuerpo se echa hacia atrás para que el cañón no la atraviese
		_lean_ray_cd = 0.05
		var o := global_position + Vector3(0, 1.2 if posture == "stand" else (0.8 if posture == "crouch" else 0.25), 0) + _lean_vec()
		var hit := _ray(o, o + aim_world() * (WEAPON_LEN + 0.15), 1)
		_push = 0.0 if hit.is_empty() else clampf(WEAPON_LEN + 0.1 - (hit.position as Vector3).distance_to(o), 0.0, 0.7)
	if state != State.DEAD:                              # muerto, el modelo no se toca: manda la física
		model.basis = Basis(Vector3.UP, _yaw + _yaw_off)    # el cuerpo y los pies no se mueven: sólo se inclina el TRONCO (ik.spine_roll)
		var want_pos := -aim_world() * _push          # (sin corrimiento lateral al inclinarse: sólo el tronco)
		want_pos = Vector3(want_pos.x, 0.0, want_pos.z)
		if ck > 0.0:
			want_pos = want_pos.lerp(cub.corre(), ck)
		model.position = model.position.lerp(want_pos, clampf(delta * 14.0, 0.0, 1.0))
	_flinch = _flinch * exp(-delta * 7.0)
	# ---- pose procedural (títere): recarga, sacar/guardar, bombeo/cerrojo, puerta, mochila, tarea con las manos, arrastre
	var pose := {}
	if w and state != State.DEAD and not lab_free and not menu_pose:
		pose = _puppet_pose(w, delta)
	# sólo se apunta si el clip lo permite (c90_anim_set.ARMA): en los que traen el arma en las manos o usan las manos para otra cosa, no
	var aiming := w != null and not lab_free and not menu_pose and state in [State.GROUND, State.AIR] and _action_anim == "" and proc_anim == "" \
		and pose.is_empty() and SET.weapon_mode(_anim) == "apunta"
	# al_hombro (c90_anim_set.ARMA): el IK sostiene el fusil en el hombro mientras el clip baja o sube el cuerpo (sin disparar)
	var shoulder_hold := w != null and not lab_free and not menu_pose and state != State.DEAD and pose.is_empty() \
		and (ck > 0.35 or SET.weapon_mode(proc_anim if proc_anim != "" else _anim) == "al_hombro")
	if ck > 0.35:
		aiming = false
	_ik_w = move_toward(_ik_w, 1.0 if (aiming or shoulder_hold or not pose.is_empty()) else 0.0, delta * 6.0)
	apunta_ok = aiming and _ik_w > 0.6
	_update_laser(w, aiming and _ik_w > 0.6)
	if state == State.DEAD:
		_ik_w = 0.0
	_update_shoulder(delta, w, aiming or ck > 0.35)
	_modelo_sin_interp(is_player and state != State.DEAD)
	_agarre(w, delta)
	var mb := model.global_basis.orthonormalized()
	ik.body_fwd = mb.z
	ik.body_right = -mb.x
	ik.body_up = Vector3.UP
	xik.puppet = not pose.is_empty()
	xik.mira = fire_dir() if w != null and w.is_pistol else Vector3.ZERO
	xik.frente = move_toward(xik.frente, 1.0 if w != null and w.is_pistol and state != State.DEAD and posture != "prone" and (_ik_w > 0.001 or xik.puppet) and _back < 0.5 else 0.0, delta * 6.0)
	if xik.puppet:
		xik.puppet_xf = pose.xf
		xik.puppet_r = pose.get("r", {})
		xik.puppet_rw = float(pose.get("rw", 1.0))
		xik.puppet_l = pose.get("l", {})
		xik.puppet_lw = float(pose.get("lw", 1.0))
		xik.puppet_zurdo = bool(pose.get("zurdo", false))
		ik.weapon_target_w = 0.0
		ik.weapon_aim_dir = Vector3.ZERO
	elif w and _ik_w > 0.001:
		var fd := fire_dir()
		if ck > 0.0:
			fd = fd.slerp(cub.baja(), MV.smooth(ck)).normalized()
		if _flinch.length_squared() > 1e-5:
			fd = fd.rotated(Vector3.UP, _flinch.z * 0.6).rotated(fd.cross(Vector3.UP).normalized(), -_flinch.x * 0.5)
		ik.weapon_target = _weapon_target(w)
		if retro > 0.0005:                                   # la patada: el arma vuelve contra el hombro y la boca salta
			fd = fd.rotated(fd.cross(Vector3.UP).normalized(), retro * 0.85)
		ik.weapon_aim_dir = fd
		ik.weapon_butt = w.butt - Vector3(0, 0, retro + float((xik.manopla as Dictionary).get("atras", 0.0)))
		xik.retro = retro
		ik.weapon_aim_facing = 1.0
		ik.weapon_target_w = _ik_w
		ik.left_grip_weight = 1.0
		ik.shoulder_open = deg_to_rad(10.0) * _ik_w
	else:
		ik.weapon_aim_dir = Vector3.ZERO
		ik.weapon_target_w = 0.0
		ik.left_grip_weight = 0.0 if (_melee_keep or proc_anim != "") else 1.0
	ik.spine_pitch = _flinch.x + (drag_bend * MV.smooth((_back - 0.6) / 0.4) if _drag != null else 0.0) + float(pose.get("bend", 0.0))   # arrastrando: se inclina sobre el herido para tomarlo del chaleco, recién con el fusil ya en la espalda
	ik.spine_pitch += retro * 0.9 * _ik_w
	ik.head_pitch = 0.0
	if _ik_w > 0.001 and not xik.puppet:          # apuntar arriba / abajo: el tronco acompaña (la cabeza un poco menos), como en el Actor base
		var ap := clampf(aim_pitch(), deg_to_rad(-70), deg_to_rad(80)) * (1.0 - ck)
		ik.spine_pitch += ap * (0.5 + 0.2 * absf(ap) / deg_to_rad(80.0)) * _ik_w
		ik.head_pitch = ap * 0.25 * _ik_w
	# inclinarse dobla el tronco; a la izquierda, igual que a la derecha pero con el cuerpo en espejo (xik.espejo)
	_ll_fijo = move_toward(_ll_fijo, float(lado_mira > 0.0), delta / 0.2)
	var ll := _lean if _lean > 0.0 else _lean * maxf(clampf(_esp * 1.6 - 0.6, 0.0, 1.0), _ll_fijo)      # a la izquierda: primero cambia el pie, después se inclina (con la mira de 45° no cambia)
	_contra = move_toward(_contra, float(lado_mira * _lean < 0.0), delta / 0.25)
	if _contra > 0.0:                          # para el lado contrario al hombro: la postura ya viene volcada hacia el hombro, hay que vencerla para que se note
		ll *= lerpf(1.0, CONTRA, _contra)
	ik.spine_roll = ll * deg_to_rad(LEAN_DEG) + _flinch.z
	ik.head_roll = ll * deg_to_rad(6.0) - (_sh - _esp) * deg_to_rad(10.0)
	xik.espejo = _esp
	xik.quieto = 1.0 - clampf((Vector2(velocity.x, velocity.z).length() - 0.15) / 0.6, 0.0, 1.0)
	xik.shoulder_l = _sh if (aiming and pose.is_empty()) else 0.0
	xik.canteo = move_toward(xik.canteo, canto if aiming and pose.is_empty() else 0.0, delta / 0.24)
	xik.support_slide = move_toward(xik.support_slide, 0.4 if posture == "prone" else 0.0, delta * 2.0)
	xik.upright = posture != "prone" and state != State.DEAD
	ik.enabled_arms = w != null and state != State.DEAD and not lab_free
	# brazo fuera del torso (c90_arm_clear): sólo los brazos libres; la mano que sostiene el arma la resuelve el IK
	if xik.puppet:
		xclear.hold_r = xik.puppet_rw
		xclear.hold_l = xik.puppet_lw
	elif ik.enabled_arms:
		xclear.hold_r = 1.0
		xclear.hold_l = maxf(_ik_w, ik.left_grip_weight)
	else:
		xclear.hold_r = 0.0
		xclear.hold_l = 0.0
	if w and not ik.enabled_arms and state != State.DEAD:
		_stow_weapon(w)
	_update_stowed()
	_update_props(pose)

## CAMBIO DE LADO: hombro, pies y postura en espejo (c90_arm_ik._espejar). Automático al inclinarse (◀ izquierdo, ▶ derecho; recto = como estaba) y al
## desplazarse de costado (`lado_andar`: se queda en ese lado hasta que se vaya para el otro), o con el botón HOMBRO. Nunca a mitad de una ráfaga, apuntando
## con la mira ni recargando. El fusil tarda SHOULDER_T (se recoge contra el pecho y cruza: con 0,4 s se veía un salto).
## La pistola se tira a dos manos al centro: cambia los pies, no el hombro.
const SHOULDER_T := 0.5
const PIES_T := 0.42                   ## s del cambio de pies
var lado_andar := true                 ## desplazarse a la izquierda también cambia de lado (en 1.ª persona no: marea; lo apaga c90_game)
var _esp := 0.0                        ## 0 = diestro … 1 = en espejo (animado)
var _izq := false                      ## el lado que corresponde ahora
var _costado_t := 0.0                  ## s yendo de costado para el mismo lado (con signo: − izquierda)
func _update_shoulder(delta: float, w: Firearm, aiming: bool) -> void:
	if state == State.DEAD:                  # se cae del lado en que estaba
		return
	var ok := w != null and not w.is_pistol and not w.extended
	var v := Vector2(velocity.x, velocity.z)
	var der := aim_world().cross(Vector3.UP)
	var lat := v.dot(Vector2(der.x, der.z))
	if lado_andar and shoulder_auto and v.length() > 0.5 and absf(lat) > v.length() * 0.8 and gait != "run":
		_costado_t = clampf((_costado_t if signf(lat) == signf(_costado_t) else 0.0) + signf(lat) * delta, -1.0, 1.0)
	else:
		_costado_t = move_toward(_costado_t, 0.0, delta * 2.0)
	var libre: bool = not inp.fire and _sin_tiro > 0.5 and not apunta_mira
	var trabaja := _manos_en_el_arma(w)
	if not lado_andar:                       # 1.ª persona: al enderezarse el arma vuelve al hombro elegido (se quedaba en el izquierdo)
		_hay_lado = false
	if trabaja:                              # recargando o ciclando: termina con las manos como están
		pass
	elif lado_mira != 0.0:                   # dueño 29/12/2026: con la mira de 45° en uso se inclina para cualquier lado sin que se le cambie
		_izq = lado_mira < 0.0
	elif cub != null and cub.lado != 0.0:    # contra una pared: el fusil en el hombro de afuera
		_izq = cub.lado < 0.0
	elif shoulder_auto and _lean < -0.35:
		_izq = true
	elif shoulder_auto and _lean > 0.35:
		_izq = false
	elif absf(_lean) < 0.2:
		if absf(_costado_t) > 0.28 and libre:
			_izq = _costado_t < 0.0
			_lado_mov = _izq
			_hay_lado = true
		elif not _hay_lado:
			_izq = shoulder_left
		elif libre or not lado_andar:
			_izq = _lado_mov
	_sh_left = _izq and ok
	var tgt := 1.0 if (_sh_left and ok and aiming) else 0.0
	if trabaja and ok:
		tgt = roundf(_sh)
	_sh = move_toward(_sh, tgt, delta * mej.hombro / SHOULDER_T)
	# los pies: con el arma apuntada, de pie o agachado. En las acciones con las manos (recarga, cerrojo) se quedan como están
	var pies := _izq and w != null and state == State.GROUND and posture != "prone" and not injuries.renguea()
	if pies and not aiming:
		pies = xik.puppet and _esp > 0.5
		_esp = move_toward(_esp, 1.0 if pies else 0.0, delta / 0.22)
	else:
		_esp = move_toward(_esp, 1.0 if pies else 0.0, delta / PIES_T)
var _ll_fijo := 0.0
var _contra := 0.0
const CONTRA := 1.9
var _lado_mov := false
var _hay_lado := false                 ## eligió lado caminando (hasta que toque HOMBRO)
## Botón HOMBRO: cambia al otro lado y se queda.
func cambiar_hombro() -> void:
	shoulder_left = not _izq
	_hay_lado = false

## Qué pose procedural corresponde ahora (vacío = ninguna: apunta normal o manda la animación).
func _puppet_pose(w: Firearm, delta: float) -> Dictionary:
	var hp := {}                                 # pose de la acción: manos, mochila, inclinación (el arma la decide _back)
	if _proc.has("pose") and (_proc.pose as Callable).is_valid():
		hp = (_proc.pose as Callable).call(clampf(float(_proc.t) / maxf(float(_proc.dur), 0.001), 0.0, 1.0))
	elif _drag != null:
		hp = _drag_pose(w)
	# MANOS OCUPADAS (el clip las usa, arrastre, mochila…): el arma va por encima del hombro a la espalda (pistola: a la funda) y al terminar
	# vuelve por el mismo camino. Nunca queda colgando de una mano que hace otra cosa ni atravesando el cuerpo.
	_back = move_toward(_back, 1.0 if hands_busy() else 0.0, delta / BACK_T)
	if _back > 0.001:
		return _back_pose(w, hp)
	if not hp.is_empty():
		return hp
	if state == State.ACTION:
		return {}                                # el clip trae el arma en las manos (en_mano)
	if w.reloading:
		if _rl.is_empty():
			var cap := w.mag_cap()
			_rl = {"total": maxf(w.reload_t, 0.05), "tactical": w.mag > 0, "empty": w.mag == 0, "shells": mini(cap - w.mag, w.reserve), "dropped": false}
			if not w.has_meta("carg_fisico"):
				w.set_meta("carg_fisico", true)
				w.reloaded.connect(func(): if has_meta("cargadores"): CARG.recargo(self, w))      # un cargador por otro, no balas que se suman
		var k := clampf(1.0 - w.reload_t / float(_rl.total), 0.0, 1.0)
		SONS.recarga(self, w, float(_rl.get("k", 0.0)), k, bool(_rl.empty), int(_rl.shells))
		_rl.k = k
		var rp := MV.reload_pose(self, w, k, bool(_rl.tactical), bool(_rl.empty), int(_rl.shells))
		if _zurdo(w):
			rp = MV.zurda(self, w, rp)
		if float(rp.get("drop", -1.0)) >= 0.0 and k >= float(rp.drop) and not bool(_rl.dropped) and not w.has_meta("sin_carg"):
			_rl.dropped = true
			_drop_mag(w, rp.xf)
		if k > 0.38 and k < 0.6 and has_meta("cargadores"):
			CARG.en_la_mano(self, w)                 # el viejo ya salió: en la mano viene el nuevo, con su tamaño
		return rp
	_rl = {}
	if w.has_meta("carg_antes"):                 # se cortó la recarga: sigue el de antes
		CARG.corta(w)
	if w.cycle_left > 0.0 and posture != "prone":
		var cls := MV.wclass(w)
		if cls in ["shotgun", "sniper"]:
			if _cycle_len <= 0.0:
				_cycle_len = w.cycle_left
			var c := clampf(1.0 - w.cycle_left / _cycle_len, 0.0, 1.0)
			var B2 := MV.body(self)
			var ax := MV.aim_xf(self, w, B2)
			var cp := {"xf": ax, "r": {}, "rw": 1.0, "l": MV.pump_frame(w, ax, c), "lw": 1.0} if cls == "shotgun" \
				else {"xf": ax, "r": MV.bolt_frame(w, ax, c), "rw": 1.0, "l": {}, "lw": 1.0}
			if not _zurdo(w):
				return cp
			cp = MV.zurda(self, w, cp)
			if cls == "sniper":                    # el cerrojo está a la derecha del arma: el zurdo pasa la mano por arriba
				var cb: Basis = (cp.xf as Transform3D).basis.orthonormalized()
				cp.l.wrist = (cp.l.wrist as Vector3) + (cb.x * 0.07 + cb.y * 0.06) * MV.env(c, 0.0, 0.2, 0.8, 1.0)
			return cp
	else:
		_cycle_len = 0.0
	return {}

## ¿Recarga o cicla como zurdo? Vale el hombro en el que estaba el fusil al empezar: hasta terminar no se cambia de lado (_update_shoulder).
func _zurdo(w: Firearm) -> bool:
	return _sh > 0.5 and not w.is_pistol and not w.extended

func _manos_en_el_arma(w: Firearm) -> bool:
	return w != null and (w.reloading or (w.cycle_left > 0.0 and posture != "prone" and MV.wclass(w) in ["shotgun", "sniper"]))

const BACK_T := 0.6                     ## s que tarda el fusil en ir de las manos a la espalda (y volver)
var _back := 0.0                           ## 0 = arma en las manos … 1 = en la espalda / funda

## ¿Las manos están ocupadas en otra cosa? (el clip que suena las usa, arrastre, acción marcada "busy")
func hands_busy() -> bool:
	if _drag != null or bool(_proc.get("busy", false)):
		return true
	return state in [State.GROUND, State.ACTION, State.AIR] and SET.weapon_mode(_anim) == "espalda"

## Arma camino a la espalda (o volviendo) con el recorrido de guardar: al hombro, por encima, a la espalda. Las manos de la acción (si las
## hay) toman el control cuando sueltan el arma; sin manos de acción, quedan las de la animación.
## PRIMERO EL FUSIL A LA ESPALDA, DESPUÉS LA ACCIÓN: si un clip «espalda» (c90_anim_set.ARMA: trabajar de rodillas, abrir una tapa,
## estrangular, levantar algo…) empieza con el arma en las manos, el clip queda en su primer cuadro mientras el fusil viaja a la espalda
## (BACK_T) y recién entonces se mueve. Si el cuerpo se agachara o girara a la vez, el fusil pasaría por el torso.
var _stow_hold := 0.0
var _stow_speed := 1.0

func _needs_stow_first(clip: String) -> bool:
	return weapon() != null and not lab_free and not menu_pose and posture != "prone" and _back < 0.95 \
		and SET.weapon_mode(clip) == "espalda"

func _action(anim_name: String, speed := 1.0, done := Callable(), events := []) -> void:
	super._action(anim_name, speed, done, events)
	_stow_hold = 0.0
	if _action_anim == anim_name and _needs_stow_first(anim_name):
		_stow_hold = BACK_T * (1.0 - _back) + 0.05
		_stow_speed = speed
		ap.speed_scale = 0.0

## Granada: el Actor base escondía el arma durante el lanzamiento; acá el fusil se ve y va primero a la espalda (throw_grenade es
## «espalda» en c90_anim_set.ARMA: el brazo derecho lanza, el izquierdo equilibra; ninguno puede sostener el fusil).
## La granada va en la mano desde que la saca del cinturón y sale en el cuadro en que la mano va más rápido hacia adelante (SUELTA, medido con
## tests/granada.tscn). Antes salía al 42 % del clip, con el brazo todavía atrás (dueño 25/12: «a veces tira la granada antes»).
const SUELTA := 0.578
const SACA := 0.13
func _throw_grenade() -> void:
	protegido = 0.0
	super._throw_grenade()
	if _action_anim != "throw_grenade":
		return
	if weapon():
		weapon().visible = true
	for e in _action_events:
		e[0] = SUELTA
	_objeto_mano("g_" + grenade_kind)

var _mano_obj: BoneAttachment3D = null
var _mano_clip := ""

## Pone un objeto en la mano derecha mientras dure la acción en curso ("" = nada).
func _objeto_mano(id: String) -> void:
	if _mano_obj != null and is_instance_valid(_mano_obj):
		_mano_obj.queue_free()
	_mano_obj = EQUIPO.en_mano(self, EQUIPO.como(id)) if id != "" and skel != null else null
	_mano_clip = _action_anim
	if _mano_obj:
		_mano_obj.visible = false

func _ver_objeto() -> void:
	if _mano_obj == null:
		return
	if state == State.DEAD or (_action_anim != _mano_clip and state != State.ACTION):
		_objeto_mano("")
		return
	var t := ap.current_animation_position / maxf(ap.current_animation_length, 0.01) if ap.current_animation != "" else 0.0
	_mano_obj.visible = not (is_player and brazos != null and brazos.activo) and _stow_hold <= 0.0 and (_mano_clip != "throw_grenade" or t > SACA)

## Vendas, botiquín, inyecciones: se ven en la mano mientras se usan.
## En la incursión, cada cosa cura lo suyo (systems/actor/curar.gd). En las partidas rápidas, sólo la jeringa: +50 de vida, de pie y caminando.
func use_medical(item := "") -> bool:
	if item == "":
		item = _pick_medical()
	return CURA.usar(self, item) if Injuries.real or item == "inj_life" else false

func quick_heal() -> bool:
	return CURA.cortar(self) or use_medical()              # tocarlo otra vez: lo deja

func _pick_medical() -> String:
	if Injuries.real:
		return CURA.mejor(self)
	return "inj_life" if inventory.count("inj_life") > 0 and health < max_health - 4.0 else ""

func heal_suggested() -> bool:
	if not Injuries.real:
		return is_player and health < max_health * 0.5 and _pick_medical() != ""
	return is_player and (injuries.bleeding >= Injuries.FUERTE or health < max_health * 0.4) and _pick_medical() != ""

func _update_action(delta: float) -> void:
	if _stow_hold > 0.0 and _action_anim != "":
		_stow_hold -= delta
		ap.speed_scale = 0.0 if _stow_hold > 0.0 else _stow_speed
		return
	super._update_action(delta)

func _back_pose(w: Firearm, hp: Dictionary) -> Dictionary:
	var sp: Dictionary = MV.stow_pose(self, w, _back)          # lineal: cada tramo de stow_pose ya tiene su propia suavidad
	if hp.is_empty():
		return sp
	var res := sp.duplicate()
	for key in ["pack_xf", "bend", "prop"]:
		if hp.has(key):
			res[key] = hp[key]
	# cada mano pasa del arma a su tarea con un camino continuo (antes saltaba de golpe al cambiar de objetivo: un cuadro con el antebrazo
	# en el pecho, visto por el auditor)
	if float(hp.get("rw", 0.0)) > 0.0 and not (hp.get("r", {}) as Dictionary).is_empty():
		var tr := smoothstep(0.85, 1.0, _back)
		if tr > 0.0:
			var gr: Dictionary = sp.r if not (sp.r as Dictionary).is_empty() else MV.AOP.marco(sp.xf, w, true)
			res.r = MV.keys([[0.0, gr], [1.0, hp.r]], tr)
			res.rw = lerpf(maxf(float(sp.rw), 1.0 - tr), float(hp.rw), tr) if float(sp.rw) > 0.0 else float(hp.rw) * tr
	if float(hp.get("lw", 0.0)) > 0.0 and not (hp.get("l", {}) as Dictionary).is_empty():
		var tl := smoothstep(0.3, 0.6, _back)
		if tl > 0.0:
			var gl: Dictionary = sp.l if not (sp.l as Dictionary).is_empty() else MV.AOP.marco(sp.xf, w, false)
			res.l = MV.keys([[0.0, gl], [1.0, hp.l]], tl)
			res.lw = maxf(float(sp.lw), float(hp.lw) * tl)
	return res

## Láser del fusil: línea roja desde la boca del cañón hasta lo primero que toca, en la dirección REAL del disparo (3D, no en el plano z = 0).
func _update_laser(w: Firearm, on: bool) -> void:
	if not laser_enabled:
		on = false
	if laser == null:
		laser = MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.02, 0.02, 1.0)
		laser.mesh = bm
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.albedo_color = Color(1.0, 0.06, 0.03, 0.8) if is_player else Color(1.0, 0.55, 0.05, 0.5)
		laser.material_override = m
		laser.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		laser.top_level = true
		laser.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(laser)
		laser_dot = MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.05
		sm.height = 0.1
		sm.radial_segments = 8
		sm.rings = 4
		laser_dot.mesh = sm
		var dm := m.duplicate() as StandardMaterial3D
		dm.albedo_color.a = 1.0
		dm.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED      # punto opaco: con suma (ADD) no se veía sobre las paredes blancas del laboratorio
		dm.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
		m.blend_mode = BaseMaterial3D.BLEND_MODE_MIX                 # el haz también en mezcla: se ve sobre fondo claro
		laser_dot.material_override = dm
		laser_dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		laser_dot.top_level = true
		laser_dot.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(laser_dot)
		if is_player:                                         # por la lente de una mira se ve el retículo, no el rayo
			laser.layers = LENTE.CAPA
			laser_dot.layers = LENTE.CAPA
	var show := on and w != null and w.stats.has("pz_laser") and Settings.laser and state != State.DEAD and (laser_ir_ve if laser_ir else is_player)
	_punto_w = w if on and not show and is_player and state != State.DEAD else null
	_laser_w = w if show else null
	if show and is_player and PZ.rayo_verde(w.id, int(w.stats.pz_laser) == 2) != _laser_verde:
		_laser_verde = not _laser_verde
		for q in [laser, laser_dot]:
			(q.material_override as StandardMaterial3D).albedo_color = Color(0.10, 1.0, 0.22, 0.8 if q == laser else 1.0) if _laser_verde else Color(1.0, 0.06, 0.03, 0.8 if q == laser else 1.0)
	if show and not _laser_hook and ik != null and ik.get_skeleton() != null:
		ik.get_skeleton().skeleton_updated.connect(_laser_tarde)
		_laser_hook = true
	_dibujar_laser()

## Jugador: el modelo (cuerpo, manos y arma) sin interpolación propia; el operador sí se sigue interpolando. Su posición y
## giro se ponen en cada cuadro (no en cada paso de física); interpolados se dibujaban atrasados respecto de la cámara: el arma «nadaba» unos cm
## al girar o caminar y el láser se despegaba del cañón. Al morir vuelve a heredar la interpolación (ragdoll).
var _modelo_off := false
func _modelo_sin_interp(on: bool) -> void:
	if on == _modelo_off or model == null:
		return
	_modelo_off = on
	model.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF if on else Node.PHYSICS_INTERPOLATION_MODE_INHERIT
	model.reset_physics_interpolation()

## Se vuelve a dibujar el láser cuando el esqueleto ya ubicó el arma en ESTE cuadro (el IK la mueve después de _process): sin esto el haz
## salía de donde estaba el arma el cuadro anterior y, al girar o caminar, quedaba separado del cañón.
var _laser_w: Firearm = null
var laser_ir := false                    ## campaña: el láser es infrarrojo, sólo lo ve quien tiene el visor puesto (laser_ir_ve lo pone la misión)
var laser_ir_ve := false
var _laser_verde := false
var _laser_hook := false
var _punto_w: Firearm = null
## Sin láser (o apagado), dónde va a pegar el tiro: ahí dibuja el HUD el puntito. Vector3.INF = no se muestra (corriendo, recargando, con la mira levantada…).
func punto_tiro() -> Vector3:
	var w := _punto_w
	if w == null or not is_instance_valid(w) or w.reloading or not w.is_inside_tree():
		return Vector3.INF
	if brazos != null and brazos.activo:
		return brazos.camara.ojo + fire_dir() * 20.0 if brazos.apunta_bien() and brazos.apuntar < 0.35 else Vector3.INF
	var p0 := w.muzzle_world()
	if rad_to_deg((-w.global_basis.z).angle_to(fire_dir())) > 14.0:
		return Vector3.INF
	var q := PhysicsRayQueryParameters3D.create(p0, p0 + fire_dir() * SHOTS.MAX_RANGE, SHOTS.MASK)
	q.collide_with_areas = true
	q.exclude = hitbox_rids()
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	return h.position if not h.is_empty() else q.to

func _laser_tarde() -> void:
	if _laser_w != null and is_instance_valid(_laser_w):
		_dibujar_laser()

func _dibujar_laser() -> void:
	var w := _laser_w
	if w == null or not is_instance_valid(w) or not w.is_inside_tree():
		laser.visible = false
		laser_dot.visible = false
		return
	# destino: donde va el tiro (desde la boca, en la dirección del disparo); es lo que muestra el punto
	var ojos: bool = is_player and brazos != null and brazos.activo
	var p0: Vector3 = brazos.camara.ojo if ojos else w.muzzle_world()
	var to := p0 + fire_dir() * SHOTS.MAX_RANGE
	var q := PhysicsRayQueryParameters3D.create(p0, to, SHOTS.MASK)
	q.collide_with_areas = true
	q.exclude = hitbox_rids()
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		to = hit.position
	# origen: el vidrio del aparato láser (piezas.gd) TAL COMO SE DIBUJA (el operador se dibuja interpolado)
	var vis := get_global_transform_interpolated() * global_transform.affine_inverse()
	var from := vis * (w.global_transform * (w.get_meta("laser") as Vector3) if w.has_meta("laser") else w.muzzle_world())
	var cano := (vis.basis * -w.global_basis.z).normalized()
	to = vis * to if hit.is_empty() and not ojos else to
	if ojos:                                                 # 1.ª persona: el haz nace en el aparato que se ve
		from = brazos.sale_laser()
		cano = (to - from).normalized() if brazos.apunta_bien() else Vector3.DOWN
	var seg := to - from
	var l := maxf(seg.length(), 0.01)
	# el haz sólo se ve si el cañón apunta hacia el punto (arma baja al correr, recarga, transición: no hay láser «torcido» fuera del cañón)
	var ang := rad_to_deg(cano.angle_to(seg / l))
	var k := clampf((14.0 - ang) / 6.0, 0.0, 1.0)
	var grosor := k
	laser.visible = k > 0.01 and not (ojos and brazos.con_telescopio())          # también con la mira puesta (el botón LÁSER lo apaga); por el telescopio, sólo el punto
	if ojos:
		grosor *= lerpf(0.22, 0.12, brazos.apuntar)
	if laser.visible:
		laser.global_transform = Transform3D(Basis.looking_at(seg / l, Vector3.UP).scaled_local(Vector3(grosor, grosor, l)), from + seg * 0.5)
	laser_dot.global_position = to
	var cam := get_viewport().get_camera_3d()
	var dcam := cam.global_position.distance_to(to) if cam else 5.0
	laser_dot.scale = Vector3.ONE * clampf(dcam * 0.06, 0.35, 2.2) * maxf(k, 0.001) * (minf(tan(deg_to_rad(cam.fov) * 0.5) * 1.55, 1.0) if cam else 1.0)       # tamaño en pantalla parejo: de lejos no desaparece
	laser_dot.visible = not hit.is_empty() and k > 0.01 and not (ojos and brazos.con_telescopio())      # la lente ya tiene su punto


# ================================================================ OPERADOR TÁCTICO: posturas, acciones procedurales, muertes y reacciones
# Qué hace cada cosa y dónde se conecta: docs/ANIMACIONES_OPERADOR.md (registro en c90_anim_set.gd). Técnica: docs/CQB_REGLAS.md.

## Acción procedural: dura `dur` segundos; puede tener un clip (anim) y/o una pose títere (pose: Callable(k) → Dictionary);
## events = [[k, Callable], …]; lock = no se camina mientras dura; yaw_off = giro extra del cuerpo.
## Especialidad (botón o tecla): especialidades.gd. La de Actor quedó de cuando el juego era de costado.
func use_specialty() -> String:
	return ESP.usar(self)

func _start_proc(id: String, dur: float, o := {}) -> void:
	_proc = {"id": id, "t": 0.0, "dur": maxf(dur, 0.01), "anim": str(o.get("anim", "")), "pose": o.get("pose", Callable()),
		"done": o.get("done", Callable()), "lock": bool(o.get("lock", true)), "ev": []}
	for e in o.get("events", []):
		(_proc.ev as Array).append([float(e[0]), e[1], false])
	_yaw_off = float(o.get("yaw_off", 0.0))
	if _proc.anim != "":
		_play(_proc.anim, float(o.get("blend", 0.15)), float(o.get("speed", 1.0)), true)
	# "stow_first": primero el fusil a la espalda (el clip queda en su primer cuadro y el reloj del procedimiento no corre)
	if bool(o.get("stow_first", false)) and weapon() != null and not lab_free and posture != "prone" and _back < 0.95:
		_proc.hold = BACK_T * (1.0 - _back) + 0.05
		_proc.speed = float(o.get("speed", 1.0))
		if _proc.anim != "":
			ap.speed_scale = 0.0

func _update_proc(delta: float) -> void:
	if _proc.is_empty():
		return
	if state == State.DEAD:
		_proc = {}
		_yaw_off = 0.0
		return
	if float(_proc.get("hold", 0.0)) > 0.0:
		_proc.hold = float(_proc.hold) - delta
		if _proc.anim != "":
			ap.speed_scale = 0.0 if float(_proc.hold) > 0.0 else float(_proc.speed)
		return
	_proc.t = float(_proc.t) + delta
	var k := float(_proc.t) / float(_proc.dur)
	for e in _proc.ev:
		if not e[2] and k >= float(e[0]):
			e[2] = true
			(e[1] as Callable).call()
	if k >= 1.0 and not _proc.is_empty():
		var cb: Callable = _proc.done
		_proc = {}
		_yaw_off = 0.0
		_anim = ""
		if cb.is_valid():
			cb.call()

func busy() -> bool:
	return super.busy() or not _proc.is_empty()

## Durante una acción procedural (sacar/guardar, puerta, ventana, mochila) no se dispara ni se recarga; arrastrando sí (a una mano).
func _handle_weapon_input(delta: float) -> void:
	if str(_proc.get("id", "")) == "curar" and float(_proc.t) > 0.35:
		var emp := _stick(inp.move).length()
		if emp < 0.3:
			_proc["solto"] = true
		if inp.fire or (not _proc.get("anda", false) and _proc.get("solto", false) and emp > 0.86):
			CURA.cortar(self)                                    # el gatillo; o, en lo largo (de rodillas), soltar el joystick y empujarlo para salir
	if (not _proc.is_empty() and str(_proc.id) != "retomar") or _back > 0.001:
		inp.fire = false
		inp.reload = false
		inp.grenade = _grenade_hold
	if inp.reload or inp.fire:
		_sin_cargadores(delta)
	if inp.reload and has_meta("cargadores") and weapon() != null and weapon().mag > 0 and weapon().reserve > 0 and not CARG.sirve_recargar(self, weapon()):
		inp.reload = false
		if Time.get_ticks_msec() / 1000.0 - _sin_t > 2.5:
			_sin_t = Time.get_ticks_msec() / 1000.0
			get_tree().call_group("hud", "toast", "EL QUE TENÉS PUESTO ES EL MÁS LLENO")
	super._handle_weapon_input(delta)

## EXTRACCIÓN: apretó RECARGAR (o el gatillo en seco) y no le queda ningún cargador a mano. Los de la mochila no entran solos: se le dice.
var _sin_t := -9.0
func _sin_cargadores(_dt: float) -> void:
	var w := weapon()
	if w == null or not has_meta("cargadores") or w.reserve > 0 or w.reloading or w.mag >= w.mag_cap() or (not inp.reload and w.mag > 0) or Time.get_ticks_msec() / 1000.0 - _sin_t < 2.5:
		return
	_sin_t = Time.get_ticks_msec() / 1000.0
	var q: Array = CARG.lejos_de(self, w)
	var t := "SIN CARGADORES A MANO"
	if int(q[0]) > 0:
		t = "TENÉS %d %s EN LA MOCHILA: PASALOS AL CHALECO" % [q[0], "CARGADOR" if int(q[0]) == 1 else "CARGADORES"]
	elif int(q[1]) > 0:
		t = "TENÉS %d BALAS SUELTAS: METELAS EN UN CARGADOR" % q[1]
	elif w.reserves.values().any(func(n): return int(n) > 0):
		t = "SE ACABARON ESAS BALAS: ELEGÍ OTRAS EN LA MOCHILA"
	get_tree().call_group("hud", "toast", t)

## De pie ↔ agachado: inmediato (mezcla de 0,2 s). A tierra y desde tierra: con la transición del fusil (rodilla → cuerpo a tierra).
func _posture_update() -> void:
	if _drag != null:
		return
	var want := "prone" if prone_in else ("crouch" if inp.crouch else "stand")
	if want == posture or state != State.GROUND or not _proc.is_empty() or _action_anim != "":
		crouching = posture != "stand"
		return
	if want == "prone":
		_start_proc("a_tierra", 1.97 / 1.8, {"anim": "lab_t_kneel_prone", "speed": 1.8, "done": func(): posture = "prone"})
		posture = "crouch"
	elif posture == "prone":
		_start_proc("desde_tierra", 1.97 / 1.8, {"anim": "lab_t_prone_kneel", "speed": 1.8, "done": func(): posture = "crouch" if not prone_in else posture})
		posture = "crouch"
	else:
		posture = want
	crouching = posture != "stand"

## Arma guardada: fusil en diagonal sobre la espalda (sigue a la columna), pistola en la funda de la cadera derecha.
func _stow_weapon(w: Firearm) -> void:
	# frente y derecha REALES del cuerpo (por los hombros): algunas animaciones (escalera) vienen giradas
	var gt := skel.global_transform
	var rs := gt * skel.get_bone_global_pose(skel.find_bone(P + "RightArm")).origin
	var ls := gt * skel.get_bone_global_pose(skel.find_bone(P + "LeftArm")).origin
	var right := (rs - ls).normalized()
	var fwd := Vector3.UP.cross(right).normalized()
	var mid := (w.muzzle + w.butt) * 0.5
	if w.is_pistol:
		var hips := skel.global_transform * skel.get_bone_global_pose(skel.find_bone(P + "Hips"))
		var at := hips.origin + right * 0.17 - fwd * 0.02 + Vector3.DOWN * 0.08
		var bp := Basis.looking_at(Vector3.DOWN, fwd)
		slot.global_transform = Transform3D(bp, at - bp * w.grip)
		return
	var sp := skel.global_transform * skel.get_bone_global_pose(skel.find_bone(P + "Spine2"))
	var dir := (sp.basis.y.normalized() * 0.85 + right * 0.5).normalized()      # boca arriba, cruzado
	var b := Basis.looking_at(dir, fwd.cross(dir).normalized())     # de plano contra la espalda (el costado hacia afuera)
	var center := sp.origin - fwd * 0.15 + Vector3.DOWN * 0.05
	slot.global_transform = Transform3D(b, center - b * mid)

## Transform (mundo) del arma apuntando en aim_dir: culata en el hombro derecho (fusiles) o brazos estirados (pistola).
func _weapon_target(w: Firearm) -> Transform3D:
	var sr := ik.shoulder_world(true)
	var sl := ik.shoulder_world(false)
	var d := fire_dir()
	var b := Basis.looking_at(d, Vector3.UP if absf(d.y) < 0.97 else Vector3(facing, 0, 0))
	if w.is_pistol:
		var center := (sr + sl) * 0.5 + Vector3(0, -0.05, 0)
		var grip_pos := center + d * 0.48
		return Transform3D(b, grip_pos - b * w.grip)
	var pocket := sr + d * 0.06 + Vector3(0, -0.03, 0)
	return Transform3D(b, pocket - b * w.butt)

# ---------------------------------------------------------------- sacar / guardar

## Cambiar de arma: la que está en la mano se GUARDA (fusil por encima del hombro a la espalda, pistola a la funda) y la nueva se SACA.
func equip(slot_name: String) -> void:
	if model == null or not is_inside_tree() or lab_free or str(_proc.get("id", "")) in ["guardar", "sacar"]:
		super.equip(slot_name)
		return
	if slot_name == current:
		return
	if slot_name == "knife" and not has_knife:
		return
	if slot_name in ["primary", "back", "secondary"] and not weapons.has(slot_name):
		return
	var from := weapon()
	if from == null:
		_sw_in(slot_name)
		return
	from.cancel_reload()
	CARG.corta(from)
	_rl = {}
	_start_proc("guardar", (0.3 if from.is_pistol else 0.42) * mej.cambio, {"lock": false, "pose": func(k: float) -> Dictionary: return MV.stow_pose(self, from, k),
		"done": func(): _sw_in(slot_name)})

## Cambio instantáneo (sin sacar/guardar): laboratorio, reaparición.
func equip_now(slot_name: String) -> void:
	_proc = {}
	super.equip(slot_name)

func _sw_in(slot_name: String) -> void:
	super.equip(slot_name)
	var w := weapon()
	if w and model and is_inside_tree():
		_start_proc("sacar", (0.3 if w.is_pistol else 0.42) * mej.cambio, {"lock": false, "pose": func(k: float) -> Dictionary: return MV.stow_pose(self, w, 1.0 - k)})

## DEDOS POR ARMA: perfiles de data/agarres.json (cada dedo cerrado hasta tocar la malla real del arma, tools/agarre/ajustar_agarre.gd).
## El índice va al gatillo al disparar o al apuntar con la mira (y se queda 0,4 s después del último tiro); si no, estirado sobre el cajón.
static var _agarres := {}
var _gatillo_t := 0.0
static func agarre_de(id: String) -> Dictionary:
	if _agarres.is_empty():
		var d = null
		if FileAccess.file_exists("res://data/agarres.json"):
			d = JSON.parse_string(FileAccess.get_file_as_string("res://data/agarres.json"))
		_agarres = d if d is Dictionary and not (d as Dictionary).is_empty() else {"-": {}}
	return _agarres.get(id, {})

## Arma nueva en la mano: el marcador Grip medido sobre la malla (la mano en la empuñadura de verdad, no 3–9 cm más arriba y adelante) y la
## caja del cargador. models.json queda igual (paquete de personajes sin tocar); el marcador original queda en la meta «grip0».
## `pz` = piezas que trae puestas ({lugar: id}, systems/actor/piezas.gd).
func dar_arma(slot_name: String, weapon_id: String, pz: Dictionary) -> Firearm:
	var f := give_weapon(slot_name, weapon_id)
	PZ.poner(f, pz)
	f.mag = f.mag_cap()
	return f

func give_weapon(slot_name: String, weapon_id: String) -> Firearm:
	if weapons.has(slot_name):
		(weapons[slot_name] as Firearm).queue_free()
	PZ.retener(weapon_id)
	var f := Firearm.create(weapon_id)
	ajustar_arma(f)
	f.visible = false
	slot.add_child(f)
	weapons[slot_name] = f
	if current == "fists" or current == slot_name:
		equip(slot_name)
	return f

static func ajustar_arma(f: Firearm) -> void:
	var a := agarre_de(f.id)
	f.set_meta("grip0", f.grip)
	if a.has("grip"):
		var g: Array = a.grip
		f.grip = Vector3(float(g[0]), float(g[1]), float(g[2]))
	if a.has("mag"):
		f.set_meta("mag_box", a.mag)

func _agarre(w: Firearm, delta: float) -> void:
	if w == null:
		if not (xik.perfil_r as Dictionary).is_empty():
			xik.perfil_r = {}
			xik.perfil_l = {}
			xik.perfil_gatillo = []
			xik.set_meta("agarre", "")
		xik.toma = {}
		xik.manopla = {}
		return
	var tm := PZ.toma_de(w.id, PZ.de(w))
	var ab := str(tm[0])              # poner o sacar una empuñadura cambia de dónde agarra la mano de apoyo
	if str(xik.get_meta("agarre", "")) != w.id + ab or (not (xik.toma as Dictionary).is_empty() and not w.has_meta(&"toma_r")):
		var a := agarre_de(w.id)
		xik.perfil_r = a.get("r", {})
		xik.perfil_l = a.get("l", {})
		xik.perfil_gatillo = a.get("r_gatillo", [])
		xik.tomar(w, MV.AOP.de(character_id, w.id) if w.is_pistol else {})
		xik.apoyar(w, {} if w.is_pistol or ab == "" else MV.AOP.manopla(ab, tm[1], float(PZ.montaje(w.id).get("atras", 0.0))))
		xik.set_meta("agarre", w.id + ab)
	if inp.fire:
		_gatillo_t = 0.4
	_gatillo_t -= delta
	xik.gatillo = move_toward(float(xik.gatillo), 1.0, delta * 9.0)          # el índice va siempre en el gatillo (pistolas, dueño 26/12; todas, 27/12: «¿por qué apunta hacia adelante? No va así»)

## CAMBIO DE CARGADOR VISIBLE. El arma es UNA malla: el cargador se «saca» con un recorte por caja en el shader (systems/render/
## c90_arma_*_clip.gdshader, caja medida por tools/agarre) y en la mano va OTRA instancia de la misma malla que dibuja sólo esa caja: el
## cargador real del arma, con sus texturas. ocultar = el arma sin cargador; en_mano = el cargador suelto que lleva la izquierda.
const CLIP_SH := {"arma_textura": preload("res://systems/render/c90_arma_textura_clip.gdshader"), "arma_color": preload("res://systems/render/c90_arma_color_clip.gdshader")}
func _clip_mats(w: Firearm, modo: float) -> Array:
	var key := "clip_mats_dentro" if modo > 0.0 else "clip_mats_fuera"
	if w.has_meta(key):
		return w.get_meta(key)
	var box: Dictionary = w.get_meta("mag_box", {})
	var c: Array = box.get("c", [0, 0, 0])
	var h: Array = box.get("h", [0, 0, 0])
	var cc := Vector3(float(c[0]), float(c[1]), float(c[2]))
	var hh := Vector3(float(h[0]), float(h[1]), float(h[2]))
	var out := []            # [[MeshInstance3D, [mat por superficie]]]
	for mi in w.model.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var mats := []
		for si in m.mesh.get_surface_count():
			var orig := m.get_active_material(si) as ShaderMaterial
			if orig == null or orig.shader == null:
				mats.append(null)
				continue
			var kind := orig.shader.resource_path.get_file().get_basename()
			if not CLIP_SH.has(kind):
				mats.append(null)
				continue
			var nm := ShaderMaterial.new()
			nm.shader = CLIP_SH[kind]
			for u in orig.shader.get_shader_uniform_list():
				nm.set_shader_parameter(u.name, orig.get_shader_parameter(u.name))
			nm.set_shader_parameter("clip_c", cc)
			nm.set_shader_parameter("clip_h", hh)
			nm.set_shader_parameter("clip_modo", modo)
			if orig.next_pass is ShaderMaterial:
				var np := (orig.next_pass as ShaderMaterial).duplicate() as ShaderMaterial
				np.set_shader_parameter("clip_c", cc)
				np.set_shader_parameter("clip_h", hh)
				np.set_shader_parameter("clip_modo", modo)
				nm.next_pass = np
			mats.append(nm)
		out.append([m, mats])
	w.set_meta(key, out)
	return out

func _cargador_oculto(w: Firearm, on: bool) -> void:
	if not w.has_meta("mag_box") or bool(w.get_meta("mag_fuera", false)) == on:
		return
	w.set_meta("mag_fuera", on)
	if w.has_meta("n_carg") and is_instance_valid(w.get_meta("n_carg")):       # el ampliado o el tambor salen con él
		(w.get_meta("n_carg") as Node3D).visible = not on
	for e in _clip_mats(w, 1.0):
		var m: MeshInstance3D = e[0]
		var mats: Array = e[1]
		for si in mats.size():
			m.set_surface_override_material(si, mats[si] if on else null)

## Cargador suelto de la mano (uno por arma, se reutiliza).
func _cargador_suelto(w: Firearm) -> Node3D:
	var key := "mag_mano"
	var n: Node3D = _props.get(key)
	if n != null and str(n.get_meta("wid", "")) == PZ.clave(w):
		return n
	if n:
		n.queue_free()
	n = _nuevo_cargador(w)
	_props[key] = n
	return n

## Copia de la malla del arma que dibuja sólo la caja del cargador, sin padre de arma (se ubica en el mundo). Su origen es el CENTRO de la
## caja del cargador (así cae y gira sobre sí mismo).
func _nuevo_cargador(w: Firearm) -> Node3D:
	var b: Dictionary = w.get_meta("mag_box", {})
	var c: Array = b.get("c", [0, 0, 0])
	var cc := Vector3(float(c[0]), float(c[1]), float(c[2]))
	var n := Node3D.new()
	n.top_level = true
	n.set_meta("wid", PZ.clave(w))
	if w.has_meta("n_carg") and is_instance_valid(w.get_meta("n_carg")) and (w.get_meta("n_carg") as Node3D).get_child_count() > 0:
		var q := (w.get_meta("n_carg") as Node3D).duplicate() as Node3D
		q.visible = true
		q.position = -cc
		n.add_child(q)
	for e in _clip_mats(w, -1.0) if PZ.de(w).get("carg", "") != "carg_tambor" else []:      # el tambor va en lugar del cargador
		var src: MeshInstance3D = e[0]
		var mi := MeshInstance3D.new()
		mi.mesh = src.mesh
		var rel := (w.model.global_transform.affine_inverse() * src.global_transform) if src.is_inside_tree() else src.transform
		mi.transform = Transform3D(Basis(), -cc) * rel
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mats: Array = e[1]
		for si in mats.size():
			if mats[si] != null:
				mi.set_surface_override_material(si, mats[si])
		n.add_child(mi)
	add_child(n)
	return n

## Ubica un cargador suelto: la base del cargador en «base», el cargador hacia «arriba» (lo que en el arma es +y) y su frente hacia «frente».
static func _poner_cargador(n: Node3D, w: Firearm, base: Vector3, arriba: Vector3, frente: Vector3) -> void:
	var b: Dictionary = w.get_meta("mag_box", {})
	var h: Array = b.get("h", [0, 0.08, 0])
	var bottom := Vector3(0.0, -float(h[1]), 0.0)
	var bs := Basis.looking_at(frente, arriba)
	n.global_transform = Transform3D(bs, base - bs * bottom)

## Lo guardado se VE: el fusil cruzado en la espalda y la pistola en la funda del muslo (copias livianas del modelo).
func _update_stowed() -> void:
	for sl in ["primary", "back", "secondary"]:
		var w = weapons.get(sl)
		var show: bool = w is Firearm and current != sl and state != State.DEAD and posture != "prone" and model.visible      # en 1.ª persona el cuerpo no se dibuja: lo colgado tampoco
		var n: Node3D = _stowed.get(sl)
		if not show:
			if n:
				n.visible = false
			continue
		if n == null or str(n.get_meta("wid", "")) != PZ.clave(w):
			if n:
				n.queue_free()
			n = PZ.copia(w)
			n.top_level = true
			n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
			n.set_meta("wid", PZ.clave(w))
			add_child(n)
			_stowed[sl] = n
		n.visible = true
		var sx: Transform3D = MV.stowed_xf(self, w, MV.body(self))
		n.global_transform = get_global_transform_interpolated() * global_transform.affine_inverse() * sx
		# respecto del hueso que la lleva, en el clip: cuando el esqueleto termina de acomodarse (inclinado, en espejo) se la vuelve a poner ahí
		var h := skel.find_bone(EQUIPO.hueso_funda(self) if (w as Firearm).is_pistol else "mixamorig_Spine2")
		n.set_meta("hueso", h)
		n.set_meta("rel", (skel.global_transform * skel.get_bone_global_pose(h)).affine_inverse() * sx)
	if not _funda_hook:
		_funda_hook = true
		skel.skeleton_updated.connect(_funda_tarde)

var _funda_hook := false
func _funda_tarde() -> void:
	if state == State.DEAD or (_esp < 0.001 and absf(_lean) < 0.01):
		return
	for n in _stowed.values():
		if is_instance_valid(n) and (n as Node3D).visible and n.has_meta("rel"):
			n.global_transform = get_global_transform_interpolated() * global_transform.affine_inverse() * skel.global_transform * skel.get_bone_global_pose(int(n.get_meta("hueso"))) * (n.get_meta("rel") as Transform3D)

# ---------------------------------------------------------------- utilería (cargador, cartucho, mochila)

func _prop_mesh(kind: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	match kind:
		"shell":
			var c := CylinderMesh.new()
			c.top_radius = 0.011
			c.bottom_radius = 0.011
			c.height = 0.07
			c.radial_segments = 8
			mi.mesh = c
			m.albedo_color = PZ.color_bala(weapon())
		_:
			var b2 := BoxMesh.new()
			b2.size = Vector3(0.024, 0.11, 0.032) if kind == "mag_p" else Vector3(0.026, 0.17, 0.065)
			mi.mesh = b2
			m.albedo_color = Color(0.16, 0.16, 0.15)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.top_level = true
	add_child(mi)
	return mi

var _t_dia := 0.0                       ## cada cuánto se repasa lo que se ve en los bolsillos (EQUIPO.al_dia)
var _saca := false                       ## el cargador nuevo ya está en la mano
var _gesto: Node = null                  ## las manos que se curan (systems/actor/gesto.gd)
func _update_props(pose: Dictionary) -> void:
	_ver_objeto()
	var ge: Dictionary = _proc.get("gesto", {})
	if not ge.is_empty() and _gesto == null:
		_gesto = preload("res://systems/actor/gesto.gd").de(self)
	if _gesto != null:
		var esp := float(_proc.get("hold", 0.0)) > 0.0 or state == State.DEAD
		_gesto.pasar({} if esp else ge, float(_proc.get("t", 0.0)) / maxf(float(_proc.get("dur", 1.0)), 0.01), get_physics_process_delta_time())
	_t_dia -= get_physics_process_delta_time()
	var saca := bool(pose.get("saco", false))
	if (_t_dia <= 0.0 or saca != _saca) and model.visible:
		_t_dia = 0.3
		_saca = saca
		EQUIPO.al_dia(self, 1 if saca else 0)
	EQUIPO.mover_guilli(self, get_physics_process_delta_time())
	# lo que tiene la mano izquierda (cargador nuevo / cartucho): en la palma, a lo largo de la palma
	var want := str(pose.get("prop", ""))
	var w := weapon()
	var lleva: Dictionary = pose.get("r" if bool(pose.get("zurdo", false)) else "l", {})
	if w:
		_cargador_oculto(w, bool(pose.get("mag_out", false)) or (w.has_meta("sin_carg") and not (w.reloading and float(_rl.get("k", 0.0)) > 0.5)))
	var real: Node3D = _props.get("mag_mano")
	if want == "mag" and w and w.has_meta("mag_box") and not lleva.is_empty():
		real = _cargador_suelto(w)
		var fl: Dictionary = lleva
		var pd := (fl.palm as Vector3).normalized()
		var fd := (fl.finger as Vector3).normalized()
		# la mano toma el cargador por la base: la base apoyada en la palma y el cargador saliendo hacia afuera de la palma
		_poner_cargador(real, w, (fl.wrist as Vector3) + fd * 0.075 + pd * 0.012, pd, fd)
		real.visible = model.visible
		want = ""
	elif real:
		real.visible = false
	for k in ["mag", "mag_p", "shell"]:
		var n: MeshInstance3D = _props.get(k)
		if k != want:
			if n:
				n.visible = false
			continue
		if n == null:
			n = _prop_mesh(k)
			_props[k] = n
		if k == "shell":
			(n.material_override as StandardMaterial3D).albedo_color = PZ.color_bala(w)
		var f: Dictionary = lleva
		var pd := (f.palm as Vector3).normalized()
		var fd := (f.finger as Vector3).normalized()
		var palm_pos: Vector3 = (f.wrist as Vector3) + fd * 0.07 + pd * 0.03
		var half := 0.07 if k == "mag" else (0.045 if k == "mag_p" else 0.0)
		var b := Basis.looking_at(-fd, pd)
		n.global_transform = Transform3D(b, palm_pos + pd * (half + 0.012))
		n.visible = model.visible
	# mochila
	var pk: MeshInstance3D = _props.get("pack")
	if pose.has("pack_xf") and has_meta("mochila"):                # mientras dura la acción MOCHILA la lleva en las manos y no en la espalda
		var q: Dictionary = get_meta("puesto")
		var que := "%s|%s" % [q.pack.id, q.pack.get("col", "")]
		if pk != null and str(pk.get_meta("que")) != que:
			pk.queue_free()
			pk = null
		if pk == null:
			pk = EQUIPO.pieza(str(q.pack.id), str(q.pack.get("col", "")) if str(q.pack.get("col", "")) != "" else EQUIPO.tela())
			if pk:
				pk.top_level = true
				pk.set_meta("que", que)
				add_child(pk)
			_props["pack"] = pk
		if pk:
			pk.visible = model.visible
			pk.global_transform = (pose.pack_xf as Transform3D) * Transform3D(Basis(), Vector3(0, 0, 0.06))
		EQUIPO.sin_mochila(self, true)
	else:
		if pk:
			pk.visible = false
		EQUIPO.sin_mochila(self, false)

## Recarga de emergencia: el cargador vacío cae al piso (y queda unos segundos).
func _drop_mag(w: Firearm, wxf: Transform3D) -> void:
	var n: Node3D
	var p0 := wxf * MV.magwell(w) - wxf.basis.orthonormalized().y * 0.08
	if w.has_meta("mag_box") and not w.is_pistol:
		n = _nuevo_cargador(w)            # el cargador vacío de verdad (la malla del arma recortada), sale del brocal hacia abajo
		var wb := wxf.basis.orthonormalized()
		_poner_cargador(n, w, wxf * MV.magwell(w) - wb.y * (MV.largo_cargador(w) + 0.03), wb.y, -wb.z)
		p0 = n.global_position
	else:
		n = _prop_mesh("mag_p" if w.is_pistol else "mag")
		n.global_position = p0
		n.global_basis = wxf.basis.orthonormalized()
	var fy := global_position.y                # el piso donde está parado (LAB-02 tiene varios niveles)
	var hit := _ray(p0, p0 + Vector3.DOWN * 3.0, 1 | 16)
	if not hit.is_empty():
		fy = (hit.position as Vector3).y
	var floor_p := Vector3(p0.x, fy + 0.02, p0.z)
	var tw := create_tween()
	tw.tween_property(n, "global_position", floor_p, sqrt(maxf(p0.y - fy, 0.05) * 2.0 / 9.8))
	tw.parallel().tween_property(n, "rotation", Vector3(PI * 0.5, randf_range(-PI, PI), 0.0), 0.35)
	tw.tween_interval(8.0)
	tw.tween_callback(n.queue_free)

# ---------------------------------------------------------------- disparo / granada desde arriba

func grenade_velocity() -> Vector3:
	var e := clampf(pitch, -0.7, 0.9) if vista_persona else 0.0         # adonde mirás: arriba = más lejos o a un piso alto
	return aim_world() * 9.0 * cos(e) + Vector3(velocity.x * 0.5, 3.2 + 9.0 * sin(e), velocity.z * 0.5)

func grenade_origin() -> Vector3:
	var f := aim_world()                                                 # donde está la mano en el momento de soltarla
	return global_position + f * 0.28 + f.cross(Vector3.UP) * 0.2 + Vector3(0, 1.7, 0)

func _release_grenade(kind: String) -> void:
	Sfx.play("grenade_throw", global_position + Vector3.UP * 1.5, -4.0, 1.0, 6.0, self)
	var p := grenade_origin()
	var giro := Basis()
	var luz = null
	if is_player and brazos != null and brazos.activo:
		p = brazos.sale_granada()
	elif _mano_obj != null and is_instance_valid(_mano_obj):
		var o: MeshInstance3D = _mano_obj.get_child(0)
		p = o.global_transform * o.mesh.get_aabb().get_center()
		giro = o.global_basis.orthonormalized()
		luz = o.get_instance_shader_parameter("luz_sala")
	_objeto_mano("")
	var pecho := Vector3(global_position.x, p.y, global_position.z)
	var tapa := _ray(pecho, p + (p - pecho).normalized() * 0.08, 17)       # pegado a una pared: no aparece del otro lado
	if not tapa.is_empty():
		p = (tapa.position as Vector3) - (p - pecho).normalized() * 0.1
	Grenade.spawn(get_parent(), kind, p, grenade_velocity(), self, giro, luz)

# ---------------------------------------------------------------- cuerpo a cuerpo

const MELEE_C90 := {
	"lab_a_rifle_butt": {"t": 0.48, "dmg": 26.0, "h": 1.45, "reach": 0.9, "speed": 1.5, "force": 3.5, "sound": "punch"},
	"lab_a_pistol_whip": {"t": 0.6, "dmg": 18.0, "h": 1.5, "reach": 0.75, "speed": 1.5, "force": 2.0, "sound": "punch"},
	"lab_a_machete_h": {"t": 0.38, "dmg": 55.0, "h": 1.35, "reach": 1.0, "speed": 1.4, "force": 1.5, "sound": "knife_stab"},
	"lab_a_machete_down": {"t": 0.41, "dmg": 60.0, "h": 1.4, "reach": 0.95, "speed": 1.4, "force": 1.5, "sound": "knife_stab"},
	"lab_a_machete_back": {"t": 0.58, "dmg": 50.0, "h": 1.35, "reach": 1.0, "speed": 1.4, "force": 1.5, "sound": "knife_stab"},
	"lab_a_sword_slash": {"t": 0.5, "dmg": 70.0, "h": 1.35, "reach": 1.25, "speed": 1.2, "force": 2.0, "sound": "knife_stab"},
}

## GOLPE: con fusil en la mano = culatazo (el arma NO se guarda); con pistola = golpe con la pistola; arma blanca según melee_style;
## sin nada = puños (combinación de siempre). Cerca de una puerta cerrada = PATADA a la puerta.
func _melee() -> void:
	protegido = 0.0
	var d = _door_near()
	if d != null and d.can_kick():
		door_kick(d)
		return
	var w := weapon()
	var anim_name := ""
	if w:
		# culatazo / golpe con la pistola: el arma la mueven las manos por código (c90_moves.weapon_strike_pose), el clip pone el cuerpo
		if not _proc.is_empty():
			return
		var an := "lab_a_pistol_whip" if w.is_pistol else "lab_a_rifle_butt"
		_start_proc("culatazo", 1.1, {"anim": an, "speed": 1.4 if w.is_pistol else 2.6, "lock": false,
			"pose": func(k: float) -> Dictionary: return MV.weapon_strike_pose(self, w, k),
			"events": [[0.45, func(): _melee_hit(an, 1.0)]]})
		Sfx.play("swing", global_position + Vector3.UP * 1.3, -10.0, randf_range(0.9, 1.15), 3.0, self)
		return
	elif current == "knife" and melee_style == "machete":
		anim_name = ["lab_a_machete_h", "lab_a_machete_down", "lab_a_machete_back"][_combo % 3]
	elif current == "knife" and melee_style == "espada":
		anim_name = "lab_a_sword_slash"
	if anim_name == "" or ap.get_animation(anim_name) == null:
		super._melee()
		return
	_combo += 1
	_combo_t = 0.75
	var m: Dictionary = MELEE_C90[anim_name]
	_melee_keep = w != null
	var a := ap.get_animation(anim_name)
	_action(anim_name, m.speed, func(): _melee_keep = false, [[float(m.t), func(): _melee_hit(anim_name, 1.0)]])
	if a == null:
		_melee_keep = false
	Sfx.play("swing", global_position + Vector3.UP * 1.3, -10.0, randf_range(0.9, 1.15), 3.0, self)

## El golpe busca hacia donde mira (vista cenital), no hacia ±X del 2.5D.
func _melee_hit(anim_name: String, _dir: float) -> void:
	var m: Dictionary = MELEE_C90.get(anim_name, MELEE.get(anim_name, {}))
	if m.is_empty():
		return
	var fw := aim_world()
	if VIDRIOS.yo != null:
		VIDRIOS.yo.golpe(global_position, fw, self)
	var center := global_position + fw * float(m.reach) * 0.7 + Vector3(0, float(m.h) * (1.0 if posture == "stand" else 0.65), 0)
	var shape := SphereShape3D.new()
	shape.radius = 0.38
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = Transform3D(Basis.IDENTITY, center)
	q.collision_mask = 4 | 8
	q.collide_with_areas = true
	q.exclude = hitbox_rids()
	var best: Area3D = null
	var best_rank := 99
	for r in get_world_3d().direct_space_state.intersect_shape(q, 16):
		var c: Object = r.collider
		if c is Area3D and (c as Area3D).has_meta("actor") and (c as Area3D).get_meta("actor") != self \
				and not (SHOTS.fuego_amigo == 0 and SHOTS.amigos(self, (c as Area3D).get_meta("actor"))):
			var rank: int = ["head", "neck", "torso", "pelvis", "arm", "leg"].find(str((c as Area3D).get_meta("zone")))
			if anim_name.begins_with("kick") and rank <= 1:
				rank += 2
			if rank < best_rank:
				best_rank = rank
				best = c
	if best == null:
		return
	var target: Node = best.get_meta("actor")
	var blade := current == "knife"
	var info := {"damage": float(m.dmg) * (filo if blade else 1.0), "type": "knife" if blade else ("kick" if anim_name.begins_with("kick") else "punch"),
		"zone": best.get_meta("zone"), "bone": best.get_meta("bone"), "point": center, "dir": fw, "shooter": self, "force": m.force, "anim": anim_name}
	target.take_damage(info)
	Sfx.play(str(m.sound), center, 0.0, randf_range(0.9, 1.1), 14.0, self)
	if is_player:
		TimeFx.shake(0.15)

# ---------------------------------------------------------------- impactos y muertes

## Hacia dónde EMPUJA un impacto respecto del pecho (grados: 0 adelante, + derecha, ±180 atrás).
func _push_deg(info: Dictionary) -> float:
	var dir: Vector3 = info.get("dir", -aim_world())
	var dh := Vector3(dir.x, 0.0, dir.z)
	if dh.length() < 0.01:
		return 180.0
	var fw := aim_world()
	return rad_to_deg(atan2(dh.dot(fw.cross(Vector3.UP).normalized()), dh.dot(fw)))

## Impacto: los chicos SACUDEN el tronco y desvían el arma un instante (el operador sigue tirando); los grandes tienen su reacción
## según de dónde vino el tiro. Golpes de puño/patada y explosiones: lo de siempre (Actor._react).
func _react(info: Dictionary, amount: float) -> void:
	_hits.append([_time, amount])
	while _hits.size() > 8:
		_hits.pop_front()
	var t := str(info.get("type", "bullet"))
	if t in ["punch", "kick", "blast", "fall"] or state == State.DOWN:
		super._react(info, amount)
		return
	var deg := _push_deg(info)
	var zone := str(info.get("zone", "torso"))
	var k := clampf(amount / 45.0, 0.08, 0.45) * mej.aguante
	_flinch += Vector3(cos(deg_to_rad(deg)) * k, 0.0, -sin(deg_to_rad(deg)) * k)
	if int(info.get("freno", -1)) == 2:                          # no entró, pero el golpe es el mismo: el cuerpo lo acusa igual que si hubiera entrado
		var g := clampf(float(info.get("damage", 20.0)) / 45.0, 0.3, 0.8) * mej.aguante
		_flinch += Vector3(cos(deg_to_rad(deg)) * g, 0.0, -sin(deg_to_rad(deg)) * g) * (0.9 if zone in ["head", "neck"] else 0.6)
		if zone in ["head", "neck"] and weapon() != null and _proc.is_empty() and _action_anim == "":      # en el casco, la cabeza se va para atrás
			_action("lab_d_prone_hit" if posture == "prone" else "hit_small", 1.35)
		return
	var big := amount > 28.0 or (zone in ["head", "neck"] and amount > 12.0)
	if not big or not _proc.is_empty() or _action_anim in ["throw_grenade", "getting_up"]:
		return
	var anim_name := "hit_gut_shot"
	if weapon() != null:
		# con arma de fuego en la mano: sólo reacciones que se hacen CON el fusil (las de hacha / arco / vientre lo dejarían atravesando el
		# cuerpo). Tendido: Rifle_Prone_Hit_Reaction; de pie / agachado: hit_reaction del paquete de fusil + sacudón procedural fuerte.
		_flinch += Vector3(cos(deg_to_rad(deg)) * k, 0.0, -sin(deg_to_rad(deg)) * k) * 1.5
		_action("lab_d_prone_hit" if posture == "prone" else "hit_small", 1.35)
		if stunned <= 0.0 and amount > 20:
			stunned = 0.25
		return
	if posture == "prone":
		anim_name = "lab_d_prone_hit"
	elif zone in ["head", "neck"]:
		anim_name = "lab_a_react_head"
	elif deg > 45.0 and deg < 135.0:
		anim_name = "lab_a_react_left"            # empuja a la derecha = vino de la izquierda
	elif deg < -45.0 and deg > -135.0:
		anim_name = "lab_a_react_right"
	elif absf(deg) < 45.0:
		anim_name = "hit_small"                   # por la espalda
	_action(anim_name, 1.35)
	if stunned <= 0.0 and amount > 20:
		stunned = 0.25

## MUERTE (dueño 24/12/2026): primero la animación que corresponde (de frente cae para atrás, de atrás para adelante, de costado, al vientre se agarra el
## estómago, a la cabeza, agachado, corriendo…) y, cuando el cuerpo se viene abajo, se afloja y sigue la física (c90_trapo). El arma cae al piso.
func _die(info: Dictionary) -> void:
	var w := weapon()
	var wxf := w.global_transform if w else Transform3D()
	var vel := Vector3(velocity.x, 0.0, velocity.z) + _empuje * 0.5
	_proc = {}
	_yaw_off = 0.0
	if xik:
		xik.puppet = false
	drag_stop()
	super._die(info)
	_cap.disabled = false
	velocity = Vector3.ZERO
	_charco = false
	var t := str(info.get("type", "bullet"))
	var dir: Vector3 = info.get("dir", -aim_world())
	var k := clampf(float(info.get("damage", 30.0)) / 30.0, 0.6, 1.8)
	var mu := _elegir_muerte(info, dir, t, vel)
	ap.play(mu[0], 0.0)
	ap.speed_scale = float(mu[3])
	ap.seek(float(mu[4]), true)
	_anim = mu[0]
	if golpes:
		golpes.frenar(0.45)                                          # el tiro que mata: un sacudón corto encima de la animación, sin revolear los brazos
	if trapo and trapo.activar(vel, dir, k, str(info.get("zone", "")), str(info.get("bone", "")), t, mu):
		for m in model.find_children("*", "GeometryInstance3D", true, false):
			(m as GeometryInstance3D).extra_cull_margin = 3.0        # el cuerpo puede caer lejos de donde estaba parado
	if w:                                                             # el arma se suelta un instante después: el cuadro de la caída ya tiene bastante
		var wr: WeakRef = weakref(w)
		get_tree().create_timer(0.03).timeout.connect(func():
			if state == State.DEAD and wr.get_ref() != null:
				_drop_weapon(wr.get_ref(), wxf))

func _elegir_muerte(info: Dictionary, dir: Vector3, tipo: String, vel: Vector3) -> Array:
	var f := model.global_basis.z.normalized()
	var der := -model.global_basis.x.normalized()
	var esp := -1.0 if _esp > 0.5 else 1.0                       # de zurdo el cuerpo entero va en espejo: el clip también
	var grados := rad_to_deg(atan2(dir.dot(der) * esp, dir.dot(f)))
	var pos := "tendido" if posture == "prone" else ("agachado" if crouching or posture == "crouch" else "pie")
	var causa := ""
	var hueso := str(info.get("bone", ""))
	if tipo == "blast":
		causa = "explosion"
	elif str(info.get("zone", "")) in ["head", "neck"]:
		causa = "cabeza"
	elif tipo in ["bleed", "fall"]:
		causa = "vientre"
	elif hueso.ends_with("Spine") or hueso.ends_with("Spine1") or hueso.ends_with("Hips"):
		causa = "vientre" if absf(grados) > 100.0 and randf() < 0.75 else ""       # de frente a la panza: casi siempre se la agarra
	elif absf(grados) > 120.0 and randf() < 0.18:
		causa = "vientre"
	if pos == "pie" and causa == "" and vel.length() > 2.2:
		pos = "corre"
	var libre := func(g: float) -> bool:
		var a := deg_to_rad(g)
		return trapo == null or trapo.libre(f * cos(a) + der * sin(a) * esp)
	return SET.pick_death(grados, pos, causa, libre)

## Vuelve a ponerse de pie en otro lugar (modos de juego): se reutiliza el cuerpo, porque crear un personaje nuevo da un tirón.
## Recién aparecido no recibe daño: PROTEGE_S segundos o hasta que tire, pegue, apunte o lance algo (lo que pase primero).
## En las partidas rápidas dura menos: aparicion.PROTEGE_S.
const PROTEGE_S := 1.8
var protegido := 0.0

func take_damage(info: Dictionary) -> void:
	if protegido > 0.0:
		return
	if str(info.get("type", "")) == "blast":                      # esquirlas y onda: lo que lleve puesto las frena un poco
		var v := 0.0
		for k in PROTE.KINDS:
			if PROTE.frena(armor.get(k)) and float(armor[k].get("dur", 0.0)) > 0.0:
				v += {"vest": 0.16, "helmet": 0.12}.get(k, 0.05)
		info["damage"] = float(info.get("damage", 0.0)) * (1.0 - v)
	super.take_damage(info)
	if Blood.instance:
		Blood.instance.muda = false

## La cuenta de la protección (systems/actor/proteccion.gd) reemplaza al porcentaje fijo de Actor. Si la pieza frenó la bala: sin sangre, chispa o pelusa, golpe seco y quedarse sin aire.
func _armor_absorb(zone: String, amount: float, info: Dictionary) -> float:
	var r: float = PROTE.absorbe(self, zone, amount, info)
	var fr := int(info.get("freno", -1))
	if fr < 0:
		return r
	var p: Vector3 = info.get("point", global_position + Vector3.UP * 1.2)
	var dura: bool = info.dura
	var cabeza: bool = str(info.pieza) in ["helmet", "cara"]
	if fr == 2:
		if Blood.instance:
			Blood.instance.muda = true
		HUMO.pega("placa" if dura else "tela", p, -(info.get("dir", Vector3.FORWARD) as Vector3), 0.9)      # (antes, chispas)
		stunned = maxf(stunned, 0.45 if cabeza else 0.12)
		var q = info.get("shooter")
		if q is Actor and is_instance_valid(q) and not q.is_player:      # el rival que tira se da cuenta de que ahí no le entra (bot_tactico._adonde)
			q.set_meta("frenadas", int(q.get_meta("frenadas", 0)) + 1)
	if not is_player:
		ESPACIO.sonar("casco_frena" if cabeza and dura else ("placa_frena" if dura else "imp_chaleco"), p, -3.0 if fr == 2 else -9.0, 1.0, 6.0, self)
	if info.has("rota"):
		ESPACIO.sonar("placa_rota", p, 0.0, 1.0, 9.0, self)
		HUMO.pega("placa", p, -(info.get("dir", Vector3.FORWARD) as Vector3), 1.8)
		if is_player:
			get_tree().call_group("hud", "toast", "%s ROTA" % PROTE.NOMBRE[info.rota] if str(info.rota) in ["df", "dt", "cara"] else "%s ROTO" % PROTE.NOMBRE[info.rota])
	return r

## Fuego en la ropa (munición incendiaria, aliento de dragón): quema `dps` por segundo durante `seg`. Otro tiro igual lo renueva, no lo suma. Se apaga solo.
var fuego_t := 0.0
var _fuego_dps := 0.0
var _fuego_de = null
var _fuego_pulso := 0.0
func arder(seg: float, dps: float, quien) -> void:
	if state == State.DEAD or protegido > 0.0:
		return
	if fuego_t <= 0.0:
		_fuego_pulso = 0.25
		_fuego_dps = 0.0
		if is_player:
			get_tree().call_group("hud", "toast", "TE ESTÁS QUEMANDO")
	fuego_t = maxf(fuego_t, seg)
	_fuego_dps = maxf(_fuego_dps, dps)
	_fuego_de = quien
func _arde(delta: float) -> void:
	fuego_t -= delta
	_fuego_pulso -= delta
	if _fuego_pulso > 0.0:
		return
	_fuego_pulso += 0.25
	var alto := randf_range(0.35, 1.35) * (0.6 if crouching else 1.0)
	var p := global_position + Vector3(randf_range(-0.2, 0.2), alto, randf_range(-0.2, 0.2))
	if not (is_player and brazos != null and brazos.activo):      # en 1.ª persona taparía la vista: se siente en la vida y en el aviso
		HUMO.llama(p, Vector3.UP, 1.1, 0.34)
		if randf() < 0.5:
			HUMO.pega("ropa", p + Vector3.UP * 0.3, Vector3.UP, 1.6)
	take_damage({"damage": _fuego_dps * 0.25, "type": "fire", "zone": "torso", "point": p, "dir": Vector3.UP, "shooter": _fuego_de if is_instance_valid(_fuego_de) else null})

func revivir(donde: Vector3) -> bool:
	fuego_t = 0.0
	shoulder_left = false                    # vuelve con el arma en el hombro de siempre
	_hay_lado = false
	_lado_mov = false
	if skel == null:
		return false
	process_mode = Node.PROCESS_MODE_INHERIT
	if trapo:
		trapo.activo = false
		trapo.dormido = false
		trapo.olvidar_foto()
	if golpes:
		golpes.tirado = 0.0                  # (quedaba en 1: al volver casi no acusaba los tiros en el torso y daba saltitos)
		golpes.quieto()
	if is_instance_valid(_arma_caida):
		_arma_caida.queue_free()
	_arma_caida = null
	HERIDAS_ROPA.limpiar(self)
	for n in skel.get_children():
		if n is Blood.BleedSource:
			n.queue_free()
	injuries = Injuries.new()
	last_hit_info = {}
	killer = null
	health = max_health
	protegido = PROTEGE_S
	stunned = 0.0
	mej.apaga()
	spec_cd = minf(spec_cd, 6.0)
	boost_t = 0.0
	state = State.GROUND
	collision_layer = 2
	velocity = Vector3.ZERO
	_empuje = Vector3.ZERO
	_flinch = Vector3.ZERO
	_hits = []
	_proc = {}
	_rl = {}
	_yaw_off = 0.0
	_vcae = 0.0
	_action_anim = ""
	_action_cb = Callable()
	_action_events = []
	prone_in = false
	posture = "stand"
	inp.fire = false
	inp.move = Vector2.ZERO
	skel.reset_bone_poses()
	EQUIPO.poner_venda(self, -1)
	_anim = ""
	ap.play("idle_aim", 0.0)                 # de pie de una. (Antes: play() a secas, que volvía a empezar la caída: 2 ms tirados en cada reaparición)
	global_position = donde
	pitch = 0.0
	for k in weapons:
		var w := weapons[k] as Firearm
		if w:
			w.reloading = false
			w.mag = w.mag_cap()
	if weapons.has("primary"):
		current = "primary"
		equip_now("primary")
		if weapon():
			weapon().visible = true
	visible = true
	return true

var _arma_caida: Node3D
func _drop_weapon(w: Firearm, wxf: Transform3D) -> void:
	var n := PZ.copia(w)
	n.top_level = true
	add_child(n)
	_arma_caida = n
	n.global_transform = wxf
	var flat := Basis(Vector3.UP, randf_range(-PI, PI)) * Basis(Vector3(0, 0, 1), PI * 0.5)
	var to := Vector3(wxf.origin.x, PASOS.altura(wxf.origin.x, wxf.origin.z, global_position.y) + 0.04, wxf.origin.z) + aim_world() * randf_range(0.1, 0.4)
	var tw := create_tween()
	tw.tween_property(n, "global_position", to, 0.45).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(n, "global_basis", flat, 0.45)

# ---------------------------------------------------------------- puertas (systems/interaction/c90_door.gd)

func _door_near():
	var best = null
	var bd := 1.6
	for d in get_tree().get_nodes_in_group("c90_doors"):
		var dd: float = (d as Node3D).global_position.distance_to(global_position)
		if dd < bd:
			bd = dd
			best = d
	return best

## ABRIR CON LA MANO: la izquierda deja el guardamanos, toma el picaporte y empuja; el fusil sigue apuntando a la abertura.
func door_open(d) -> void:
	if not _proc.is_empty():
		return
	var w := weapon()
	var hp: Vector3 = d.handle_world()
	var push: Vector3 = d.push_dir_from(global_position)
	var pu: WeakRef = weakref(d)
	var abrir := func(): if pu.get_ref(): pu.get_ref().swing(self, false)          # (el piso de la puerta puede haberse descargado mientras la abría)
	# acercarse: el picaporte tiene que quedar adelante y a la IZQUIERDA del pecho (la mano de apoyo abre; la de tiro no suelta el arma):
	# ~0,32 m adelante y ~0,2 m a la izquierda del centro; la manija está a 1 m y el hombro a ~1,4 m, así el brazo llega sin estirarse.
	var f: Vector3 = push
	f.y = 0.0
	f = f.normalized()
	var r := f.cross(Vector3.UP).normalized()
	var stand_at := Vector3(hp.x, global_position.y, hp.z) - f * 0.32 + r * 0.2
	if stand_at.distance_to(global_position) > 0.03 and stand_at.distance_to(global_position) < 1.2:
		var tw := create_tween()
		tw.tween_property(self, "global_position", stand_at, 0.22)
	if w == null:
		_start_proc("puerta_mano", 0.6, {"anim": "button", "speed": 1.6, "events": [[0.5, abrir]]})
		return
	_start_proc("puerta_mano", 0.75, {"lock": true, "pose": func(k: float) -> Dictionary: return MV.door_hand_pose(self, w, k, hp, push),
		"events": [[0.45, abrir]]})

## PATADA: gira y patea con el fusil en las manos (clip medido: el pie llega a la altura de la cadera a los 0,5 s del recorte).
func door_kick(d) -> void:
	if not _proc.is_empty():
		return
	var a := ap.get_animation("lab_a_kick_door")
	var sp := 1.3
	var dur := (a.length if a else 1.7) / sp
	var pu: WeakRef = weakref(d)
	_start_proc("patada", dur, {"anim": "lab_a_kick_door", "speed": sp, "blend": 0.0, "yaw_off": PI,
		"events": [[0.29, func():
			if pu.get_ref() == null: return
			Sfx.play("kick", pu.get_ref().global_position, 2.0, 0.8, 20.0, self)
			pu.get_ref().swing(self, true)]]})

## VOLAR: rodilla a tierra, pega la carga en la cerradura (gasta una C4) y se aparta; la carga detona sola y la hoja vuela.
## Con ESCOPETA en la mano: entrada balística (dos tiros a la cerradura a quemarropa).
func door_breach(d) -> void:
	if not _proc.is_empty():
		return
	var w := weapon()
	if w and MV.wclass(w) == "shotgun":
		var hp: Vector3 = d.handle_world()
		_start_proc("escopetazo", 0.7, {"lock": true, "events": [[0.3, func():
			Fx.muzzle(w.muzzle_world(), (hp - w.muzzle_world()).normalized())
			SONS.disparo(self, w, hp, is_player)
			w.mag = maxi(w.mag - 1, 0)
			d.blow(self, false)]]})
		return
	if int(grenades.get("c4", 0)) <= 0:
		if is_player:
			get_tree().call_group("hud", "toast", "No tenés C4")
		return
	grenades.c4 = int(grenades.c4) - 1
	begin_task("kneel_work", 1.4, func():
		d.plant_charge(self))

# ---------------------------------------------------------------- ventana / antepecho

## SALTAR (frente a un antepecho a ≤ 0,8 m con la abertura libre arriba): apoya las manos y pasa por encima, fusil a la correa.
func vault_window() -> bool:
	var fw := Vector3(velocity.x, 0.0, velocity.z)
	fw = fw.normalized() if fw.length() > 0.3 else aim_world()
	var o := global_position
	var low := _ray(o + Vector3(0, 0.55, 0), o + Vector3(0, 0.55, 0) + fw * 0.9, 1)
	if low.is_empty():
		return false
	var high := _ray(o + Vector3(0, 1.45, 0), o + Vector3(0, 1.45, 0) + fw * 1.4, 1)
	if not high.is_empty():
		return false
	var hp: Vector3 = low.position
	var land := Vector3(hp.x, o.y, hp.z) + fw * 0.75
	land.y = PASOS.altura(land.x, land.z, o.y + 1.0)               # el piso de verdad del otro lado: el andén visto desde las vías está 1,4 m más arriba
	var sube := land.y - o.y
	if sube < 0.3 and not _ray(land + Vector3(0, 0.55, 0) - fw * 0.5, land + Vector3(0, 0.55, 0), 1).is_empty():
		return false
	if not _entra_parado(land):
		return false
	var a := ap.get_animation("lab_a_vault")
	var sp := 1.5 if sube < 0.9 else 1.2                           # a un piso alto se trepa más despacio
	var dur := (a.length if a else 1.65) / sp
	var from := global_position
	var mask := collision_mask
	collision_mask = 0
	_vcae = 0.0
	_start_proc("ventana", dur, {"anim": "lab_a_vault", "speed": sp, "lock": true, "busy": true,
		"done": func(): collision_mask = mask})
	var tw := create_tween()
	tw.tween_method(func(x: float):
		if state == State.DEAD:
			return
		var p := from.lerp(land, MV.smooth(x if sube < 0.9 else clampf((x - 0.22) / 0.78, 0.0, 1.0)))
		p.y = lerpf(from.y, maxf(land.y, from.y), MV.smooth(minf(x / (0.45 if sube < 0.9 else 0.32), 1.0)))      # primero para arriba y después para adelante: nunca por adentro del borde
		global_position = p, 0.0, 1.0, dur)
	_yaw = atan2(fw.x, fw.z)
	return true

## ¿Entra el cuerpo de pie en ese lugar, sin quedar adentro de un piso, una pared o un mueble?
func _entra_parado(p: Vector3) -> bool:
	var c := CapsuleShape3D.new()
	c.radius = 0.2
	c.height = 1.2
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = c
	q.transform = Transform3D(Basis(), p + Vector3(0, 0.95, 0))
	q.collision_mask = 1
	q.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()

# ---------------------------------------------------------------- mochila, loot, rescate

## MOCHILA: rodilla a tierra, fusil a la correa, se la saca por el hombro derecho, la apoya adelante, revisa, la cierra y se la cuelga.
func backpack(on_open := Callable()) -> void:
	if not _proc.is_empty() or state != State.GROUND:
		return
	with_pack = true
	var w := weapon()
	if w == null:
		begin_task("kneel_work", 4.0, func(): if on_open.is_valid(): on_open.call())
		return
	_start_proc("mochila", 5.0, {"anim": "kneel_work", "speed": 1.0, "lock": true, "busy": true, "stow_first": true,
		"pose": func(k: float) -> Dictionary: return MV.backpack_pose(self, w, k),
		"events": [[0.3, func(): if on_open.is_valid(): on_open.call()]]})

## Revisar algo (cajón, cuerpo, piso): tipo "tapa" (baúl), "piso" (levantar) o "" (rodilla a tierra revisando). El fusil va a la correa.
func loot(seconds: float, on_done: Callable, kind := "") -> void:
	var anim_name := "kneel_work"
	if kind == "tapa":
		anim_name = "lab_a_open_lid"
	elif kind == "piso":
		anim_name = "pickup"
	begin_task(anim_name, seconds * mej.manos, on_done)

## Reanimar a un compañero caído (derribado): RCP de rodillas; él queda boca arriba hasta levantarse.
func revive(other) -> void:
	if other == null or not is_instance_valid(other) or other.state != State.DOWN or not _proc.is_empty():
		return
	other._action_anim = ""
	other._play("lab_a_cpr_receive", 0.3, 1.0, true)
	other._down_t = 99.0
	_start_proc("rcp", 4.0, {"anim": "lab_a_cpr", "lock": true, "stow_first": true, "done": func():
		if is_instance_valid(other) and other.state == State.DOWN:
			other._down_t = 0.0
			other.heal(25.0)})

## Arrastrar a un compañero caído o a un cuerpo (por el cuello del chaleco): la izquierda tira, la derecha apunta con el fusil; retrocede.
func drag_start(other) -> void:
	if other == null or not is_instance_valid(other) or not (other.state in [State.DOWN, State.DEAD]):
		return
	_drag = other
	_drag_prev = posture
	posture = "crouch"
	crouching = true
	if other.state == State.DOWN:
		other._down_t = 99.0
		other._play("lab_a_cpr_receive", 0.3, 1.0, true)

func drag_stop() -> void:
	if _drag == null:
		return
	if is_instance_valid(_drag) and _drag.state == State.DOWN:
		_drag._down_t = 0.6
	_drag = null
	posture = _drag_prev

func _update_drag() -> void:
	if _drag == null:
		return
	if not is_instance_valid(_drag) or state != State.GROUND:
		drag_stop()
		return
	# el herido queda con el cuello ~0,3 m adelante, centrado (lo toman las dos manos de la manija del chaleco)
	var fl := aim_world()
	fl.y = 0.0
	fl = fl.normalized()
	var want: Vector3 = global_position + fl * 0.42
	var off := Vector3.ZERO
	if _drag.skel:
		var nk: Vector3 = _drag.skel.global_transform * _drag.skel.get_bone_global_pose(_drag.skel.find_bone(P + "Neck")).origin
		off = nk - _drag.global_position
		off.y = 0.0
	_drag.global_position = _drag.global_position.lerp(Vector3(want.x, 0.0, want.z) - off, 0.3)

var drag_bend := -0.6                     ## rad: torso hacia adelante al arrastrar (con body_right = -x, pitch negativo = hacia adelante; medido)

## Arrastre: el arma va a la espalda (hands_busy) y LAS DOS MANOS toman la manija del chaleco detrás del cuello (agarre de gancho: dedos hacia
## abajo, palmas hacia el herido). TCCC: con fuego encima, primero sacar al herido de la línea de fuego; el arma se recupera al soltarlo.
func _drag_pose(_w: Firearm) -> Dictionary:
	var B := MV.body(self)
	var f: Vector3 = B.f
	var r: Vector3 = B.r
	var neck: Vector3 = (_drag as Node3D).global_position + Vector3(0, 0.25, 0)
	if _drag.skel:
		neck = _drag.skel.global_transform * _drag.skel.get_bone_global_pose(_drag.skel.find_bone(P + "Neck")).origin
	var handle := neck + Vector3.UP * 0.3 - f * 0.04
	return {"r": MV.hand(handle + r * 0.07, Vector3.DOWN, f), "rw": 1.0, "l": MV.hand(handle - r * 0.07, Vector3.DOWN, f), "lw": 1.0}

