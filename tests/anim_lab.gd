extends Node3D
## LABORATORIO DE ANIMACIONES (herramienta de prueba desde el 24/12/2026: ya no está en el juego; la usan anim_audit y anim_lab_shot). El operador queda en el lugar, con el fusil (o la pistola) en la mano y los brazos apuntando como en el juego,
## y se le puede poner cualquier forma de caminar / correr / agacharse / morir para compararlas. La cámara es LIBRE: arrastrá para girar alrededor, botones de vista
## (arriba, costado, frente, 3/4) y zoom. Sirve para elegir cuáles usar en el juego. Sin class_name (paquete de código).

signal match_over(result: Dictionary)

const ActorS := preload("res://systems/actor/c90_actor.gd")
const Style := preload("res://systems/map/c90_style.gd")
const SET := preload("res://systems/actor/c90_anim_set.gd")
const DoorS := preload("res://systems/interaction/c90_door.gd")

## Lo que el JUEGO usa hoy (registro c90_anim_set) y las demostraciones de lo procedural: aparecen primero en la lista.
## «proc:…» = no es un clip: dispara la acción real del operador (la misma función que usa el juego).
const PROC := [
	["PROCEDURALES DEL OPERADOR (IK; la misma función que usa el juego)", [
		["proc:hombro_izq", "Cambio de hombro → izquierdo"], ["proc:hombro_der", "Cambio de hombro → derecho"],
		["proc:asomarse_izq", "Asomarse a la izquierda (cambia de hombro solo)"],
		["proc:recarga_vacio", "Recarga de emergencia (fusil vacío: tira el cargador)"], ["proc:recarga_tactica", "Recarga táctica (guarda el cargador)"],
		["proc:recarga_pistola", "Recarga de pistola (vacía: corredera)"], ["proc:recarga_escopeta", "Recarga de escopeta (cartucho por cartucho)"],
		["proc:recarga_cerrojo", "Recarga de francotirador (cerrojo)"], ["proc:bombeo", "Bombeo de escopeta"],
		["proc:guardar_fusil", "Guardar fusil en la espalda / sacar pistola"], ["proc:sacar_fusil", "Guardar pistola / sacar fusil de la espalda"],
		["proc:puerta_mano", "Abrir puerta con la mano (fusil apuntando)"], ["proc:patada", "Patear la puerta"],
		["proc:volar", "Volar la puerta (C4)"], ["proc:escopetazo", "Puerta: escopeta a la cerradura"],
		["proc:ventana", "Saltar un antepecho (ventana)"], ["proc:mochila", "Mochila: bajar, revisar, cerrar, colgar"],
		["proc:tendido", "Tenderse (transición) y quedar a tierra"], ["proc:agachado", "Agacharse"], ["proc:de_pie", "Pararse"],
		["proc:culatazo", "Culatazo (procedural: la culata barre por delante del hombro)"], ["proc:golpe_pistola", "Golpe con la pistola"], ["proc:impacto_izq", "Impacto grande desde la izquierda"], ["proc:impacto_chico", "Impacto chico (sacudón, sigue tirando)"],
		["proc:muerte_frente", "Muerte: tiro de frente"], ["proc:muerte_espalda", "Muerte: tiro por la espalda"],
		["proc:muerte_izq", "Muerte: tiro desde la izquierda"], ["proc:muerte_cabeza", "Muerte: tiro a la cabeza"],
		["proc:muerte_rafaga", "Muerte: ráfaga (3 impactos)"], ["proc:muerte_agachado", "Muerte agachado"],
		["proc:arrastre", "Arrastrar a un compañero caído"], ["proc:rcp", "RCP a un compañero caído"]]],
	["ACCIONES · CLIPS NUEVOS (animación libre)", [
		["lab_a_kick_door", "Patada a la puerta (recorte después del giro)"], ["lab_a_kick_door_full", "Girar y patear (completo)"],
		["lab_a_cpr", "RCP: dar"], ["lab_a_cpr_receive", "RCP: recibir (acostado)"], ["lab_a_open_lid", "Abrir la tapa de un baúl"],
		["lab_a_vault", "Saltar por encima (recorte)"], ["lab_a_rifle_butt", "Culatazo"], ["lab_a_pistol_whip", "Golpe con pistola"],
		["lab_a_machete_h", "Machete: tajo horizontal"], ["lab_a_machete_down", "Machete: de arriba"], ["lab_a_machete_back", "Machete: revés"],
		["lab_a_machete_idle", "Machete: guardia"], ["lab_a_sword_draw", "Espada: desenvainar"], ["lab_a_sword_slash", "Espada: tajo a dos manos"],
		["lab_a_sword_sheath", "Espada: envainar"], ["lab_a_choke", "Estrangular por la espalda (sin clip de víctima: no conectado)"],
		["lab_a_react_left", "Reacción grande desde la izquierda"], ["lab_a_react_right", "Reacción grande desde la derecha"],
		["lab_a_react_head", "Reacción: golpe en la cabeza"], ["lab_a_carry", "Cargar a alguien (quieto)"], ["lab_a_carry_walk", "Cargar a alguien caminando"],
		["lab_a_door_in", "Abrir puerta hacia adentro (civil, lento: referencia)"], ["lab_a_door_out", "Abrir puerta hacia afuera (civil: referencia)"],
		["lab_a_search", "Revisarse los bolsillos"], ["lab_a_climb_through", "Pasar una cerca y bajar"], ["lab_a_inspect_rifle", "Mirar el fusil"]]],
]

## [grupo, [[clip, descripción]...]]
const GROUPS := [
	["DE PIE · PASO TÁCTICO (apuntando)", [
		["idle_aim", "Quieto apuntando"], ["walk_f", "Caminar adelante"], ["walk_b", "Caminar de espaldas"], ["walk_l", "Caminar de costado izquierda"], ["walk_r", "Caminar de costado derecha"],
		["walk_fl", "Diagonal adelante-izquierda"], ["walk_fr", "Diagonal adelante-derecha"], ["walk_bl", "Diagonal atrás-izquierda"], ["walk_br", "Diagonal atrás-derecha"],
		["lab_rifle_walk", "Caminar con el rifle abajo"], ["lab_walk_rifle_1", "Caminar rápido con rifle"], ["lab_walk_rifle_2", "Caminar con rifle a la cintura"],
		["lab_walk_rifle_3", "Caminar con rifle a la cintura (ciclo 3)"], ["lab_rifle_back", "De espaldas con rifle abajo"], ["lab_cautious_back", "De espaldas con cautela"]]],
	["DE PIE · PASO TÁCTICO LENTO (un paso a la vez, silueta baja, apuntando)", [
		["lab_rifle_crouch_1", "Paso táctico lento adelante"], ["lab_rifle_crouch_2", "Paso táctico lento a la derecha (abre la pierna y junta)"],
		["lab_rifle_crouch_2_izq", "Paso táctico lento a la izquierda (espejo de la anterior)"], ["lab_rifle_crouch_back", "Paso táctico lento hacia atrás"],
		["sneak_l", "Paso lateral izquierda con rifle (tras cubierta)"], ["sneak_r", "Paso lateral derecha con rifle (tras cubierta)"]]],
	["DE PIE · PASO Y ESPERA (un paso por vez, apuntando) · NUEVOS", [
		["lab_step_fwd", "Un paso adelante apuntando (paso y espera)"], ["lab_step_back", "Un paso atrás apuntando (paso y espera)"],
		["lab_step_left", "Un paso a la izquierda apuntando (paso y espera)"], ["lab_step_right", "Un paso a la derecha apuntando (paso y espera)"],
		["lab_cautious_steps", "Pasos cautelosos de a pocos (ciclo largo)"], ["lab_corner_11", "Avance corto hacia la esquina (1)"],
		["lab_corner_12", "Paso lateral desde la esquina"], ["lab_one_foot_back", "Atrás, un pie a la vez"]]],
	["DE PIE · SIGILO ENCORVADO (ninja)", [
		["sneak_f", "Sigilo adelante (ninja)"], ["lab_sneak_fwd2", "Sigilo avanzando rápido"], ["lab_sneak_female", "Sigilo (ciclo corto)"],
		["lab_cover_sneak_l", "Sigilo izquierda tras cubierta (sin rifle)"], ["lab_cover_sneak_r", "Sigilo derecha tras cubierta (sin rifle)"]]],
	["CORRER", [
		["run_f", "Correr adelante"], ["run_b", "Correr de espaldas"], ["run_l", "Correr de costado izquierda"], ["run_r", "Correr de costado derecha"],
		["run_fl", "Correr diagonal adelante-izquierda"], ["run_fr", "Correr diagonal adelante-derecha"], ["run_bl", "Correr diagonal atrás-izquierda"], ["run_br", "Correr diagonal atrás-derecha"],
		["sprint_f", "Sprint adelante"], ["sprint_b", "Sprint de espaldas"]]],
	["AGACHADO", [
		["crouch_aim", "Arrodillado fijo apuntando (quieto)"], ["cwalk_f", "Agachado adelante"], ["cwalk_b", "Agachado de espaldas"], ["cwalk_l", "Agachado de costado izquierda"], ["cwalk_r", "Agachado de costado derecha"],
		["cwalk_fl", "Agachado diagonal adelante-izquierda"], ["cwalk_fr", "Agachado diagonal adelante-derecha"], ["cwalk_bl", "Agachado diagonal atrás-izquierda"], ["cwalk_br", "Agachado diagonal atrás-derecha"],
		["lab_crouch_walk_fwd", "Agachado caminar"], ["lab_crouch_walking", "Agachado caminando (otro)"], ["lab_crouch_running", "Agachado corriendo"],
		["lab_crouched_sneak_l", "Agachado a hurtadillas izquierda"], ["lab_crouched_sneak_r", "Agachado a hurtadillas derecha"]]],
	["HERIDO / PISTOLA", [
		["injured_idle", "Herido quieto"], ["injured_walk_f", "Herido caminando"], ["injured_walk_b", "Herido de espaldas"],
		["pistol_idle", "Pistola quieto"], ["pistol_walk_f", "Pistola caminando"], ["pistol_walk_b", "Pistola de espaldas"], ["pistol_run_f", "Pistola corriendo"]]],
	["HERIDO · CAMINANDO / QUIETO (nuevos)", [
		["lab_inj_hurt_idle", "Herido quieto, se agarra la pierna"], ["lab_inj_stumble", "Herido quieto, tambalea"],
		["lab_inj_arm_walk", "Herido en el brazo caminando"], ["lab_inj_jog", "Herido trotando"],
		["lab_inj_run", "Herido corriendo"], ["lab_inj_help", "Herido pide ayuda (quieto)"],
		["lab_inj_walk_back", "Herido caminando de espaldas"]]],
	["HERIDO · ARRASTRÁNDOSE / A RAS DE SUELO", [
		["lab_crawl_low", "Arrastrándose pegado al suelo"], ["lab_crawl", "Gateando con manos y rodillas"],
		["lab_crawl_fwd", "Gateo adelante"], ["lab_crawl_back", "Gateo hacia atrás"],
		["lab_prone_fwd", "Tendido boca abajo avanzando"], ["lab_prone_back", "Tendido boca abajo retrocediendo"],
		["lab_prone_back2", "Tendido retrocediendo (2)"]]],
	["ARMA Y POSTURAS · sacar/guardar, bajar/subir, cubierta, arrodillarse/tenderse (animación libre, sin IK de brazos)", [
		["lab_t_side_l", "Paso lateral izquierda con rifle alzado"], ["lab_t_side_r", "Paso lateral derecha con rifle alzado"],
		["lab_t_pull_out", "Sacar el rifle"], ["lab_t_put_away", "Guardar el rifle"],
		["lab_t_grab_back", "Tomar el rifle de la espalda"], ["lab_t_grab_behind", "Tomar el rifle por detrás del hombro"],
		["lab_t_grab_side", "Tomar el rifle del costado"], ["lab_t_putback_1", "Colgar el rifle atrás (1)"],
		["lab_t_putback_2", "Colgar el rifle atrás (2)"], ["lab_t_putback_shoulder", "Colgar el rifle detrás del hombro"],
		["lab_t_aim_down", "Bajar el rifle (de apuntar a bajo)"], ["lab_t_down_aim", "Subir el rifle (de bajo a apuntar)"],
		["lab_t_aim_kneel", "Apuntando → arrodillarse"], ["lab_t_kneel_aim", "Arrodillado → apuntar"],
		["lab_t_stand_kneel", "De pie → arrodillarse"], ["lab_t_kneel_stand", "Arrodillado → de pie"],
		["lab_t_kneel_prone", "Arrodillado → tenderse"], ["lab_t_prone_kneel", "Tendido → arrodillarse"],
		["lab_t_prone_idle", "Tendido quieto con rifle"], ["lab_t_cover_cover", "De cubierta a cubierta (de pie)"],
		["lab_t_crouch_cover_cover", "De cubierta a cubierta (agachado)"], ["lab_t_cover_look", "Asomarse desde la cubierta"],
		["lab_t_emerging", "Salir de la cubierta avanzando"], ["lab_t_peek", "Asomarse a la esquina (pistola)"],
		["lab_t_turn_1", "Giro con rifle (1)"], ["lab_t_turn_3", "Giro con rifle 180° (3)"],
		["lab_t_walk_stop", "Caminar y frenar con rifle"]]],
	["RECARGA Y ARMAS (animación libre; el juego tiene 71 armas: 25 fusiles, 17 pistolas, 12 subfusiles, 8 escopetas, 6 francotiradores, 3 DMR)", [
		["lab_t_reload_stand", "Recargar fusil de pie"], ["lab_t_reload_walk", "Recargar caminando (1)"],
		["lab_t_reload_crouch", "Recargar fusil agachado"], ["lab_t_reload_run", "Recargar corriendo"],
		["lab_t_reload_walking", "Recargar caminando (2)"], ["lab_t_reload_prone", "Recargar tendido"],
		["lab_t_grab_ammo", "Buscar munición y volver a apuntar"], ["lab_t_draw_gun", "Sacar pistola de la espalda baja"],
		["lab_t_pistol_aim_holster", "Pistola: de apuntar a enfundar"]]],
	["MUERTES DEL JUEGO (se ven una vez; REPETIR para ver de nuevo)", [
		["death_head", "Juego: tiro a la cabeza"], ["death_fall_back", "Juego: cae hacia atrás"], ["death_fall_fwd", "Juego: cae hacia adelante"], ["death_chest", "Juego: pecho, hacia atrás"],
		["death_front", "Juego: de frente (pack rifle)"], ["death_back", "Juego: por la espalda (pack rifle)"]]],
	["MUERTES · CAEN BOCA ARRIBA (de espaldas)", [
		["lab_d_left_01", "De pie hacia la izquierda (1)"], ["lab_d_right_01", "De pie hacia la derecha (1)"],
		["lab_d_rifle", "Muerte con rifle"], ["lab_d_crouch", "Agachado"],
		["lab_d_shoulder", "Tiro al hombro y cae"], ["lab_d_fall_back_2", "Cae hacia atrás (2)"],
		["lab_d_run_dying", "Corriendo y cae"], ["lab_d_death_plain", "Muerte simple hacia atrás"],
		["lab_d_knocked_out2", "Noqueado, boca arriba"], ["lab_d_stunned", "Aturdido y cae de espaldas"],
		["lab_d_sweep", "Barrido, cae de espaldas"], ["lab_d_fall_over", "Se desploma con el rifle (de espaldas)"],
		["lab_d_head_litegun", "Cabeza de frente (pack liviano)"], ["lab_d_back_01", "De pie hacia atrás"]]],
	["MUERTES · CAEN BOCA ABAJO (de frente / de rodillas)", [
		["lab_d_fwd_02", "De pie hacia adelante"], ["lab_d_left_02", "De pie hacia la izquierda (2)"],
		["lab_d_right_02", "De pie hacia la derecha (2)"], ["lab_d_prone", "Boca abajo"],
		["lab_d_crouch_head", "Agachado, tiro a la cabeza"], ["lab_d_back_head", "Tiro a la cabeza por la espalda"],
		["lab_d_dying_1", "Cabeza: cae de rodillas y se desploma"], ["lab_d_dying_2", "Cabeza: de rodillas, cae de frente"],
		["lab_d_dying_3", "Espalda: de rodillas, cae"], ["lab_d_dying_4", "Pecho: de rodillas, cae de frente"],
		["lab_d_dying_5", "Cabeza por la espalda: cae"], ["lab_d_dying_6", "Cabeza: de rodillas, cae"],
		["lab_d_dying_7", "Cabeza: dos rodillas y cae"], ["lab_d_dying_8", "Efecto trasero: de rodillas, cae"],
		["lab_d_dying_10", "Explosión por detrás, cae"], ["lab_d_knocked_out", "Noqueado, boca abajo"]]],
	["MUERTES · CAEN DE COSTADO / MIXTAS", [
		["lab_d_flying_back", "Lanzado hacia atrás"], ["lab_d_walking", "Caminando y cae"],
		["lab_d_right_side", "Impacto lateral derecho"]]],
	["MUERTES · SENTADO", [
		["lab_d_dying_9", "Sentado en el suelo, muere"]]],
	["TENDIDO / DERRIBADO (reacciones; algunos quedan con la cabeza levantada)", [
		["lab_d_liver", "Tiro al hígado, se derrumba"], ["lab_d_knocked_down", "Derribado (queda con la cabeza levantada)"],
		["lab_d_falling_down", "Golpeado, cae y queda sentado"], ["lab_d_rifle_hit_back", "Rifle: golpe y cae al suelo"],
		["lab_d_rifle_kneel_hit", "Rifle arrodillado: golpe, cae de espaldas"], ["lab_d_prone_hit", "Tendido: reacción al impacto"]]],
]

var actor
var cam: Camera3D
var yaw := 35.0
var pitch := 28.0
var dist := 4.2
var target := Vector3(0, 0.95, 0)
var spin := false
var _list: ItemList
var _ids: Array = []
var _cur := ""
var _lbl: Label
var _layer: CanvasLayer
var _speed := 1.0

func _ready() -> void:
	PlayerController.setup_input_map()
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.72, 0.74, 0.74)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color.WHITE
	env.environment = e
	add_child(env)
	_floor()
	_make_actor()
	cam = Camera3D.new()
	cam.fov = 45.0
	cam.far = 100.0
	add_child(cam)
	cam.make_current()
	_ui()
	_select("walk_f")

func _exit_tree() -> void:
	Engine.time_scale = 1.0

func _floor() -> void:
	var im := ImmediateMesh.new()
	im.surface_begin(Mesh.PRIMITIVE_LINES)
	for i in range(-6, 7):
		im.surface_add_vertex(Vector3(i, 0.001, -6)); im.surface_add_vertex(Vector3(i, 0.001, 6))
		im.surface_add_vertex(Vector3(-6, 0.001, i)); im.surface_add_vertex(Vector3(6, 0.001, i))
	im.surface_end()
	var mi := MeshInstance3D.new()
	mi.mesh = im
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.45, 0.47, 0.47)
	mi.material_override = m
	mi.set_meta("no_tech", true)
	add_child(mi)
	var pl := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(12, 12)
	q.orientation = PlaneMesh.FACE_Y
	pl.mesh = q
	var pm := StandardMaterial3D.new()
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.albedo_color = Color(0.82, 0.83, 0.82)
	pl.material_override = pm
	pl.position.y = -0.002
	pl.set_meta("no_tech", true)
	add_child(pl)
	# regla de 1,80 m para comparar la altura
	var r := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.03, 1.8, 0.03)
	r.mesh = bm
	var rm := pm.duplicate() as StandardMaterial3D
	rm.albedo_color = Color(0.9, 0.3, 0.2)
	r.material_override = rm
	r.position = Vector3(1.6, 0.9, 0)
	r.set_meta("no_tech", true)
	add_child(r)

func _ui() -> void:
	_layer = CanvasLayer.new()
	add_child(_layer)
	var panel := PanelContainer.new()
	panel.position = Vector2(8, 8)
	panel.custom_minimum_size = Vector2(430, 0)
	_layer.add_child(panel)
	var v := VBoxContainer.new()
	panel.add_child(v)
	var t := Label.new()
	t.text = "LABORATORIO DE ANIMACIONES"
	t.add_theme_font_size_override("font_size", 18)
	v.add_child(t)
	_list = ItemList.new()
	_list.custom_minimum_size = Vector2(414, 330)
	_list.allow_reselect = true
	for g in _all_groups():
		_list.add_item("── " + str(g[0]))
		_list.set_item_disabled(_list.item_count - 1, true)
		_ids.append("")
		for c in g[1]:
			_list.add_item(str(c[1]))
			_ids.append(str(c[0]))
	_list.item_selected.connect(func(i: int): if _ids[i] != "": _select(_ids[i]))
	v.add_child(_list)
	_lbl = Label.new()
	_lbl.add_theme_font_size_override("font_size", 14)
	v.add_child(_lbl)
	var row := HBoxContainer.new()
	v.add_child(row)
	var br := Button.new()
	br.text = "REPETIR"
	br.pressed.connect(func(): _select(_cur))
	row.add_child(br)
	var bw := Button.new()
	bw.text = "FUSIL / PISTOLA"
	bw.pressed.connect(func():
		actor.equip("secondary" if actor.current == "primary" else "primary"))
	row.add_child(bw)
	var bs := Button.new()
	bs.text = "SALIR"
	bs.pressed.connect(func(): match_over.emit({"result": "lab"}))
	row.add_child(bs)
	_slider(v, "Velocidad de la animación", 0.1, 2.0, 0.05, 1.0, func(x): _speed = x; actor.lab_speed = x)
	_slider(v, "Inclinar el tronco (izq −1 … der +1)", -1.0, 1.0, 0.05, 0.0, func(x): actor.lean_in = x)
	var row2 := HBoxContainer.new()
	v.add_child(row2)
	for vw in [["ARRIBA", 0.0, 89.0], ["COSTADO", 90.0, 4.0], ["FRENTE", 0.0, 4.0], ["ESPALDA", 180.0, 4.0], ["3/4", 35.0, 28.0]]:
		var b := Button.new()
		b.text = vw[0]
		b.pressed.connect(func(): yaw = vw[1]; pitch = vw[2])
		row2.add_child(b)
	var row3 := HBoxContainer.new()
	v.add_child(row3)
	var bz1 := Button.new()
	bz1.text = "ZOOM +"
	bz1.pressed.connect(func(): dist = clampf(dist - 0.6, 1.2, 12.0))
	row3.add_child(bz1)
	var bz2 := Button.new()
	bz2.text = "ZOOM −"
	bz2.pressed.connect(func(): dist = clampf(dist + 0.6, 1.2, 12.0))
	row3.add_child(bz2)
	var cs := CheckButton.new()
	cs.text = "GIRAR"
	cs.toggled.connect(func(on): spin = on)
	row3.add_child(cs)
	var cst := CheckButton.new()
	cst.text = "Luz del render"
	cst.button_pressed = true
	cst.toggled.connect(func(on): Style.apply(actor, on))
	row3.add_child(cst)
	var hint := Label.new()
	hint.text = "Arrastrá en el fondo para girar la cámara."
	hint.add_theme_font_size_override("font_size", 12)
	v.add_child(hint)

## Grupo «EN EL JUEGO»: cada papel del registro con su clip (si es un clip solo), para ver exactamente lo que usa el juego.
func _all_groups() -> Array:
	var game := []
	for role in SET.ROLES:
		var r: Dictionary = SET.ROLES[role]
		var c := str(r.clip).split(" ")[0]
		if c.begins_with("(") or (actor and actor.ap and actor.ap.get_animation(c) == null):
			continue
		game.append([c, "%s · %s" % [str(role).replace("_", " "), str(r.que)]])
	var out := [["EN EL JUEGO · CONECTADAS (registro c90_anim_set; detalle en docs/ANIMACIONES_OPERADOR.md)", game]]
	out.append_array(PROC)
	out.append_array(GROUPS)
	return out

func _slider(parent: Node, text: String, lo: float, hi: float, step: float, val: float, on_change: Callable) -> void:
	var l := Label.new()
	l.text = text
	parent.add_child(l)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = val
	s.custom_minimum_size = Vector2(400, 26)
	s.value_changed.connect(func(x: float): on_change.call(x))
	parent.add_child(s)

func _select(id: String) -> void:
	_cur = id
	if id.begins_with("proc:"):
		_demo(id.substr(5))
		return
	actor.lab_anim = id
	actor.lab_speed = _speed
	# como en el juego: el modo de arma del clip decide (c90_anim_set.ARMA); sólo las muertes van sin IK (el arma se suelta)
	actor.lab_free = SET.weapon_mode(id) == "suelta"
	actor._play(id, 0.12, _speed, true)
	var a: Animation = actor.ap.get_animation(id) if actor.ap else null
	_lbl.text = "%s%s" % [id, ("   ·   %.2f s" % a.length) if a else "   (clip no encontrado)"]

func _process(delta: float) -> void:
	if spin:
		yaw += delta * 30.0
	var cy := deg_to_rad(yaw)
	var cp := deg_to_rad(pitch)
	var off := Vector3(sin(cy) * cos(cp), sin(cp), cos(cy) * cos(cp)) * dist
	cam.global_position = target + off
	cam.look_at(target, Vector3.UP if pitch < 80.0 else Vector3(0, 0, -1))

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and (e.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
		yaw -= e.relative.x * 0.4
		pitch = clampf(pitch + e.relative.y * 0.4, -10.0, 89.0)
	elif e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP:
			dist = clampf(dist - 0.4, 1.2, 12.0)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			dist = clampf(dist + 0.4, 1.2, 12.0)

# ---------------------------------------------------------------- demostraciones procedurales (las funciones reales del operador)

var _door
var _sill: StaticBody3D
var _buddy

func _fresh(weapon_id := "m4a1") -> void:
	if actor.is_dead() or actor.posture != "stand" or actor._drag != null:
		_make_actor()
	actor.lab_anim = ""
	actor.lab_free = false
	actor.prone_in = false
	actor.inp.crouch = false
	actor.lean_in = 0.0
	actor.shoulder_left = false
	actor._proc = {}
	actor._yaw_off = 0.0
	actor._back = 0.0
	var w = actor.weapons.get("primary")
	if w == null or w.id != weapon_id:
		actor.current = "knife"
		var nw: Firearm = actor.give_weapon("primary", weapon_id)
		nw.mag = nw.mag_cap()
	actor.equip_now("primary")
	actor._proc = {}
	for o in [_door, _sill, _buddy]:
		if o and is_instance_valid(o):
			o.queue_free()
	_door = null
	_sill = null
	_buddy = null

func _make_actor() -> void:
	if actor and is_instance_valid(actor):
		actor.queue_free()
	actor = ActorS.new()
	actor.name = "Operador"
	actor.character_id = Settings.character_id if CharacterModel.find(Settings.character_id).id == Settings.character_id else "alfa"
	actor.is_player = false
	actor.team = 0
	add_child(actor)
	actor.global_position = Vector3.ZERO
	actor.aim_dir = Vector2(0, 1)
	actor._yaw = PI
	for sl in ["primary", "secondary"]:
		var w: Firearm = actor.give_weapon(sl, "m4a1" if sl == "primary" else "m1911")
		w.mag = w.mag_cap()
	actor.grenades["c4"] = 3
	Style.apply(actor, true)

func _new_door() -> void:
	_door = DoorS.new()
	add_child(_door)
	_door.setup(Vector3(0.25, 0.0, -0.8), 0.95, 0.0)

func _demo(n: String) -> void:
	var wid := "m4a1"
	if n in ["recarga_escopeta", "bombeo", "escopetazo"]:
		wid = "shotgun_1"
	elif n == "recarga_cerrojo":
		wid = "sniper_1"
	_fresh(wid)
	var w: Firearm = actor.weapon()
	match n:
		"hombro_izq":
			actor.shoulder_left = true
		"hombro_der":
			actor.shoulder_left = true
			actor._sh = 1.0
			actor._sh_left = true
			get_tree().create_timer(0.3).timeout.connect(func(): actor.shoulder_left = false)
		"asomarse_izq":
			actor.lean_in = -1.0
		"recarga_vacio", "recarga_escopeta", "recarga_cerrojo":
			w.mag = 0
			w.start_reload()
		"recarga_tactica":
			w.mag = 10
			w.start_reload()
		"recarga_pistola":
			actor.equip("secondary")
			get_tree().create_timer(0.9).timeout.connect(func():
				var p: Firearm = actor.weapon()
				if p:
					p.mag = 0
					p.start_reload())
		"bombeo":
			w.cycle_left = w.interval() * 0.8
		"guardar_fusil":
			actor.equip("secondary")
		"sacar_fusil":
			actor.equip("secondary")
			get_tree().create_timer(1.0).timeout.connect(func(): actor.equip("primary"))
		"puerta_mano":
			_new_door()
			actor.door_open(_door)
		"patada":
			_new_door()
			actor.door_kick(_door)
		"volar":
			_new_door()
			actor.door_breach(_door)
		"escopetazo":
			_new_door()
			_door.locked = true
			actor.door_breach(_door)
		"ventana":
			_sill = StaticBody3D.new()
			var cs := CollisionShape3D.new()
			var bs := BoxShape3D.new()
			bs.size = Vector3(1.4, 0.9, 0.25)
			cs.shape = bs
			_sill.add_child(cs)
			var mi := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = bs.size
			mi.mesh = bm
			_sill.add_child(mi)
			add_child(_sill)
			_sill.global_position = Vector3(0, 0.45, -0.6)
			await get_tree().physics_frame
			actor.vault_window()
		"mochila":
			actor.backpack()
		"tendido":
			actor.prone_in = true
		"agachado":
			actor.inp.crouch = true
		"de_pie":
			pass
		"culatazo":
			actor._melee()
		"golpe_pistola":
			actor.give_weapon("secondary", "m1911")
			actor.equip_now("secondary")
			await get_tree().create_timer(0.3).timeout
			actor._melee()
		"impacto_izq":
			actor._react({"dir": Vector3(1, 0, 0), "zone": "torso", "type": "bullet"}, 35.0)
		"impacto_chico":
			actor._react({"dir": Vector3(1, 0, 0.3), "zone": "torso", "type": "bullet"}, 12.0)
		"muerte_frente", "muerte_espalda", "muerte_izq", "muerte_cabeza", "muerte_rafaga", "muerte_agachado":
			var d := Vector3(0, 0, 1) if n != "muerte_espalda" else Vector3(0, 0, -1)
			if n == "muerte_izq":
				d = Vector3(1, 0, 0)
			if n == "muerte_rafaga":
				actor._hits = [[actor._time, 20.0], [actor._time, 20.0], [actor._time, 20.0]]
			if n == "muerte_agachado":
				actor.posture = "crouch"
			actor.health = 0.0
			actor._die({"dir": d, "zone": "head" if n == "muerte_cabeza" else "torso", "type": "bullet"})
		"arrastre", "rcp":
			_buddy = ActorS.new()
			_buddy.character_id = actor.character_id
			add_child(_buddy)
			_buddy.global_position = Vector3(0.3, 0, -0.9)
			await get_tree().physics_frame
			_buddy._knock_down()
			await get_tree().create_timer(0.5).timeout
			if n == "rcp":
				actor.revive(_buddy)
			else:
				actor.drag_start(_buddy)
				actor.inp.move = Vector2(0, -0.5)
				get_tree().create_timer(2.5).timeout.connect(func(): actor.inp.move = Vector2.ZERO)
	_lbl.text = "proc: %s" % n
