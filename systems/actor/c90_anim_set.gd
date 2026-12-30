extends RefCounted
## REGISTRO ÚNICO DE ANIMACIONES DEL OPERADOR (C90 y lo que venga): para cada PAPEL dice qué clip se usa, a qué velocidad de referencia (m/s que
## recorre el clip a velocidad 1 → el código ajusta la velocidad de reproducción para que los pies no patinen), qué hace, para qué sirve y DÓNDE
## está conectado. Lo leen c90_actor (juego), anim_lab (grupo «EN EL JUEGO») y tools/anim_analisis/doc_animaciones.gd (docs/ANIMACIONES_OPERADOR.md).
## Los clips viven en assets/anims/player_anims.res (tools/anim_builder/anims.json → build.sh). Las velocidades salen de la medición sobre el
## esqueleto (tools/anim_analisis/datos/analisis_clips.json: vel_raiz). Sin class_name (paquete de código).
##
## Campos: clip · ref (m/s; 0 = no se desplaza) · que (qué hace) · para (para qué sirve / cuándo) · donde (función que lo usa) · tipo:
##   «clip» = animación de Mixamo tal cual · «clip+IK» = clip con las manos en el arma por IK · «proc» = movimiento procedural (IK, sin clip)

const ROLES := {
	# ------------------------------------------------------------------ DE PIE
	"de_pie_quieto": {"clip": "idle_aim", "ref": 0.0, "tipo": "clip+IK", "que": "Parado, fusil al hombro apuntando.",
		"para": "Posición de espera del operador con arma larga.", "donde": "c90_actor._loco_anim (quieto, de pie)"},
	"pistola_quieto": {"clip": "pistol_idle", "ref": 0.0, "tipo": "clip+IK", "que": "Parado con la pistola a dos manos.",
		"para": "Espera con arma corta.", "donde": "c90_actor._loco_anim"},
	"sin_arma_quieto": {"clip": "idle", "ref": 0.0, "tipo": "clip", "que": "Parado sin arma.", "para": "Puños.", "donde": "c90_actor._loco_anim"},
	"cuchillo_quieto": {"clip": "knife_idle", "ref": 0.0, "tipo": "clip", "que": "Guardia con cuchillo.", "para": "Cuchillo en mano.", "donde": "c90_actor._loco_anim"},
	"a_cubierto_izquierda": {"clip": "sneak_l", "ref": 0.98, "tipo": "clip+IK", "que": "De espaldas a la pared, camina de costado con el arma baja.",
		"para": "Pegado a una pared, de pie (sólo el jugador, en 3.ª persona).", "donde": "cubierta.clip"},
	"a_cubierto_derecha": {"clip": "sneak_r", "ref": 0.98, "tipo": "clip+IK", "que": "De espaldas a la pared, camina de costado con el arma baja.",
		"para": "Pegado a una pared, de pie (sólo el jugador, en 3.ª persona).", "donde": "cubierta.clip"},
	"a_cubierto_agachado_izquierda": {"clip": "lab_crouched_sneak_l", "ref": 1.07, "tipo": "clip+IK", "que": "Lo mismo, agachado.",
		"para": "Pegado a una pared o a un mueble alto, agachado.", "donde": "cubierta.clip"},
	"a_cubierto_agachado_derecha": {"clip": "lab_crouched_sneak_r", "ref": 1.07, "tipo": "clip+IK", "que": "Lo mismo, agachado.",
		"para": "Pegado a una pared o a un mueble alto, agachado.", "donde": "cubierta.clip"},
	"tactico_lento_adelante": {"clip": "lab_rifle_crouch_1", "ref": 0.59, "tipo": "clip+IK", "que": "Paso táctico lento: un pie por vez, rodillas flexionadas, apuntando.",
		"para": "Joystick poco inclinado (marcha SIGILO): avanzar hacia una puerta o esquina sin perder la puntería.", "donde": "c90_actor._loco_anim (gait sneak, sector adelante)"},
	"tactico_lento_derecha": {"clip": "lab_rifle_crouch_2", "ref": 0.29, "tipo": "clip+IK", "que": "Paso lateral derecho: abre la pierna y junta («paso grande, paso chico»).",
		"para": "Cortar el pastel hacia la derecha (ir abriendo el ángulo de una puerta paso a paso).", "donde": "c90_actor._loco_anim (sneak, sector derecha)"},
	"tactico_lento_izquierda": {"clip": "lab_rifle_crouch_2_izq", "ref": 0.29, "tipo": "clip+IK", "que": "Espejo del anterior hacia la izquierda.",
		"para": "Cortar el pastel hacia la izquierda.", "donde": "c90_actor._loco_anim (sneak, sector izquierda)"},
	"tactico_lento_atras": {"clip": "lab_rifle_crouch_back", "ref": 0.32, "tipo": "clip+IK", "que": "Retroceso táctico lento apuntando (punta del pie primero).",
		"para": "Salir de una habitación o alejarse de una amenaza sin darle la espalda.", "donde": "c90_actor._loco_anim (sneak, sector atrás)"},
	"caminar_8_direcciones": {"clip": "walk_f / walk_fr / walk_r / walk_br / walk_b / walk_bl / walk_l / walk_fl", "ref": 1.4, "tipo": "clip+IK",
		"que": "Caminata táctica apuntando en 8 direcciones.", "para": "Joystick a medias (marcha CAMINAR).", "donde": "c90_actor._loco_anim (gait walk)"},
	"correr_8_direcciones": {"clip": "run_f … run_fl", "ref": 3.3, "tipo": "clip+IK", "que": "Trote apuntando en 8 direcciones.",
		"para": "Joystick a fondo (marcha CORRER): cruzar un espacio abierto.", "donde": "c90_actor._loco_anim (gait run)"},
	"pistola_caminar": {"clip": "pistol_walk_f / pistol_walk_b", "ref": 1.4, "tipo": "clip+IK", "que": "Caminar con pistola.", "para": "Arma corta.", "donde": "c90_actor._loco_anim"},
	"pistola_correr": {"clip": "pistol_run_f / pistol_run_b", "ref": 3.4, "tipo": "clip+IK", "que": "Correr con pistola.", "para": "Arma corta.", "donde": "c90_actor._loco_anim"},
	# ------------------------------------------------------------------ AGACHADO (cadera baja)
	"agachado_quieto": {"clip": "crouch_aim", "ref": 0.0, "tipo": "clip+IK", "que": "Rodilla a tierra apuntando (fijo).",
		"para": "Botón AGACHARSE quieto: tirar apoyado, menos silueta detrás de un mueble bajo.", "donde": "c90_actor._loco_anim (posture crouch)"},
	"agachado_8_direcciones": {"clip": "cwalk_f … cwalk_fl", "ref": 1.3, "tipo": "clip+IK", "que": "Caminar agachado (cadera baja) apuntando en 8 direcciones.",
		"para": "Moverse detrás de cubiertas bajas o bajo ventanas.", "donde": "c90_actor._loco_anim (posture crouch)"},
	# ------------------------------------------------------------------ TENDIDO
	"tendido_quieto": {"clip": "lab_t_prone_idle", "ref": 0.0, "tipo": "clip+IK", "que": "Cuerpo a tierra con el fusil al hombro.",
		"para": "Botón TENDERSE (tecla Z): la silueta más baja, tiro apoyado.", "donde": "c90_actor._loco_anim (posture prone) · c90_game._toggle_prone"},
	"tendido_adelante": {"clip": "lab_prone_fwd", "ref": 0.24, "tipo": "clip", "que": "Arrastrarse cuerpo a tierra hacia adelante.",
		"para": "Avanzar tendido (el arma la llevan los brazos de la animación).", "donde": "c90_actor._loco_anim (prone, adelante)"},
	"tendido_atras": {"clip": "lab_prone_back", "ref": 0.29, "tipo": "clip", "que": "Retroceder cuerpo a tierra.", "para": "Salir de la línea de fuego tendido.",
		"donde": "c90_actor._loco_anim (prone, atrás)"},
	"pasar_a_tendido": {"clip": "lab_t_kneel_prone", "ref": 0.0, "tipo": "clip", "que": "De rodilla a cuerpo a tierra con el fusil.",
		"para": "Transición al tenderse.", "donde": "c90_actor._posture_update"},
	"levantarse_de_tendido": {"clip": "lab_t_prone_kneel", "ref": 0.0, "tipo": "clip", "que": "De cuerpo a tierra a rodilla.",
		"para": "Transición al levantarse.", "donde": "c90_actor._posture_update"},
	# ------------------------------------------------------------------ HERIDO
	"herido_quieto": {"clip": "injured_idle", "ref": 0.0, "tipo": "clip", "que": "Parado herido.", "para": "Pierna rota sin arma.", "donde": "c90_actor._loco_anim"},
	"herido_caminar": {"clip": "injured_walk_f / injured_walk_b", "ref": 1.0, "tipo": "clip", "que": "Rengueando.", "para": "Pierna rota.", "donde": "c90_actor._loco_anim"},
	# ------------------------------------------------------------------ ARMA (procedural, IK)
	"cambio_de_hombro": {"clip": "(procedural)", "ref": 0.0, "tipo": "proc",
		"que": "Transición de hombro: el fusil se recoge contra el pecho, las manos se cruzan y la culata pasa al otro hombro; el torso gira en espejo.",
		"para": "Asomarse por la izquierda de una esquina/puerta exponiendo menos cuerpo. Automático al inclinarse (◀ INCLINAR = hombro izquierdo, INCLINAR ▶ = derecho) o con el botón HOMBRO (tecla X) con el tronco recto.",
		"donde": "c90_arm_ik._process_attached (shoulder_l) · c90_actor._update_shoulder"},
	"recarga_fusil": {"clip": "(procedural)", "ref": 0.0, "tipo": "proc",
		"que": "Fusil al espacio de trabajo, mano izquierda al cargador, lo saca (vacío: lo tira · con balas: lo guarda), toma uno del chaleco, lo inserta, golpe al retén del cerrojo si estaba vacío y vuelve al guardamanos.",
		"para": "Botón RECARGAR con fusil, subfusil o tirador (dura lo que dice data/weapons.json → reload).", "donde": "c90_moves.reload_pose · c90_actor._puppet_pose (Firearm.reloading)"},
	"recarga_pistola": {"clip": "(procedural)", "ref": 0.0, "tipo": "proc",
		"que": "Pistola frente al pecho, cae el cargador, la izquierda toma otro del cinturón, lo inserta en la empuñadura y, si estaba vacía, tira de la corredera por arriba.",
		"para": "RECARGAR con pistola.", "donde": "c90_moves.reload_pose · c90_actor._puppet_pose (Firearm.reloading)"},
	"recarga_escopeta": {"clip": "(procedural)", "ref": 0.0, "tipo": "proc",
		"que": "Escopeta girada con la ventana de carga hacia la mano izquierda; cartucho por cartucho desde el porta-cartuchos y bombeo al final si estaba vacía.",
		"para": "RECARGAR con escopeta (tantos cartuchos como falten).", "donde": "c90_moves.reload_pose · c90_actor._puppet_pose (Firearm.reloading)"},
	"bombeo_cerrojo": {"clip": "(procedural)", "ref": 0.0, "tipo": "proc",
		"que": "Escopeta: la mano izquierda lleva el guardamanos atrás y adelante. Tirador: la derecha levanta, tira, empuja y baja el cerrojo.",
		"para": "Después de cada disparo de escopeta de bombeo o fusil de cerrojo (Firearm.cycle_left).", "donde": "c90_moves.pump_frame / bolt_frame · c90_actor._puppet_pose (Firearm.cycle_left)"},
	"guardar_fusil_espalda": {"clip": "(procedural)", "ref": 0.0, "tipo": "proc",
		"que": "El fusil sube vertical frente al hombro derecho, pasa por encima del hombro y queda colgado en diagonal en la espalda.",
		"para": "Cambiar a pistola, cuchillo o manos libres.", "donde": "c90_moves.stow_xf · c90_actor.equip"},
	"sacar_fusil_espalda": {"clip": "(procedural)", "ref": 0.0, "tipo": "proc", "que": "Lo inverso: de la espalda, por encima del hombro, al hombro de tiro.",
		"para": "Volver al fusil.", "donde": "c90_moves.stow_xf · c90_actor.equip"},
	"enfundar_pistola": {"clip": "(procedural)", "ref": 0.0, "tipo": "proc", "que": "La pistola baja apuntando al suelo y entra en la funda del muslo derecho.",
		"para": "Cambiar de pistola a fusil.", "donde": "c90_moves.stow_xf · c90_actor.equip"},
	"desenfundar_pistola": {"clip": "(procedural)", "ref": 0.0, "tipo": "proc", "que": "De la funda al frente, la izquierda se suma a la empuñadura.",
		"para": "Transición a pistola (fusil vacío en combate).", "donde": "c90_moves.stow_xf · c90_actor.equip"},
	"fusil_colgado_al_pecho": {"clip": "(procedural)", "ref": 0.0, "tipo": "proc", "que": "El fusil cuelga de la correa cruzado sobre el pecho, cañón abajo.",
		"para": "Cuando las dos manos hacen otra cosa (mochila, RCP, saltar una ventana).", "donde": "c90_moves.slung_xf · c90_actor._update_visual"},
	# ------------------------------------------------------------------ ACCIONES
	"abrir_puerta_mano": {"clip": "(procedural)", "ref": 0.0, "tipo": "proc",
		"que": "La mano izquierda suelta el guardamanos, toma el picaporte y empuja; la derecha sigue apuntando el fusil hacia la abertura.",
		"para": "Abrir una puerta sin bajar el arma (USAR junto a una puerta).", "donde": "c90_actor.door_open · c90_door.gd"},
	"patear_puerta": {"clip": "lab_a_kick_door", "ref": 0.0, "tipo": "clip", "que": "Gira y patea la puerta con el fusil en las manos.",
		"para": "Abrir de golpe (puerta trabada); la hoja se abre violenta y aturde a quien esté detrás.", "donde": "c90_actor.door_kick"},
	"volar_puerta": {"clip": "kneel_work + (procedural)", "ref": 0.0, "tipo": "clip+proc",
		"que": "Se agacha, pega la carga en la cerradura, se aparta al costado de la pared y detona: la hoja vuela.",
		"para": "Entrada explosiva (gasta una C4). Botón VOLAR (aparece cerca de una puerta cerrada) o tecla V.", "donde": "c90_actor.door_breach · c90_game._ctx_action"},
	"puerta_escopetazo": {"clip": "(procedural)", "ref": 0.0, "tipo": "proc", "que": "Con escopeta: apunta a la cerradura y dispara a quemarropa.",
		"para": "Entrada balística.", "donde": "c90_actor.door_breach (con escopeta en mano)"},
	"curarse": {"clip": "kneel_work", "ref": 0.0, "tipo": "clip", "que": "Rodilla a tierra trabajando con las manos (venda, torniquete, inyección).",
		"para": "Curaciones (USAR botiquín).", "donde": "Actor.use_medical (base)"},
	"rcp_dar": {"clip": "lab_a_cpr", "ref": 0.0, "tipo": "clip", "que": "Reanimación: de rodillas, compresiones en el pecho.",
		"para": "Levantar a un compañero caído (revivir).", "donde": "c90_actor.revive · c90_game: botón REANIMAR junto a un compañero caído"},
	"rcp_recibir": {"clip": "lab_a_cpr_receive", "ref": 0.0, "tipo": "clip", "que": "Acostado boca arriba recibiendo RCP.",
		"para": "El compañero caído mientras lo reaniman / lo arrastran.", "donde": "c90_actor.revive · c90_actor.drag"},
	"arrastrar_companero": {"clip": "cwalk_b + (procedural)", "ref": 1.2, "tipo": "clip+proc",
		"que": "Arrastre por el cuello del chaleco: agachado, la izquierda tira del herido, la derecha sostiene el arma apuntando, retrocede.",
		"para": "Sacar a un herido de la línea de fuego (cuidado bajo fuego: primero cubrirse).", "donde": "c90_actor.drag_start / drag_stop · c90_game: botón ARRASTRAR / SOLTAR (tecla V) junto a un compañero caído"},
	"buscar_loot": {"clip": "kneel_work", "ref": 0.0, "tipo": "clip", "que": "Rodilla a tierra revisando con las manos.",
		"para": "Revisar un cajón, un cuerpo o una caja (USAR).", "donde": "c90_actor.loot"},
	"abrir_tapa": {"clip": "lab_a_open_lid", "ref": 0.0, "tipo": "clip", "que": "Levanta la tapa de un baúl y mira adentro.", "para": "Cajas con tapa.", "donde": "c90_actor.loot (tapa)"},
	"juntar_del_piso": {"clip": "pickup", "ref": 0.0, "tipo": "clip", "que": "Se agacha y levanta algo del piso.", "para": "Objetos sueltos.", "donde": "c90_actor.loot (suelto)"},
	"saltar_ventana": {"clip": "lab_a_vault", "ref": 0.86, "tipo": "clip", "que": "Apoya las manos en el antepecho y pasa por encima.",
		"para": "Pasar por una ventana rápido (SALTAR frente a un antepecho).", "donde": "c90_actor.vault_window"},
	"mochila": {"clip": "kneel_work + (procedural)", "ref": 0.0, "tipo": "clip+proc",
		"que": "Rodilla a tierra, fusil al pecho, se saca la mochila por el hombro derecho, la apoya adelante, la abre y revisa, la cierra y se la vuelve a colgar.",
		"para": "Revisar o reacomodar el equipo (botón MOCHILA o tecla B).", "donde": "c90_actor.backpack · c90_game (botón MOCHILA)"},
	"culatazo": {"clip": "lab_a_rifle_butt + (procedural)", "ref": 0.0, "tipo": "clip+proc",
		"que": "Culatazo horizontal: la culata sale del hombro y barre por delante del hombro derecho a la altura de la cabeza; la mano izquierda hace de pivote. El clip pone el paso y el giro del cuerpo.",
		"para": "Cuerpo a cuerpo con fusil en mano (GOLPE): no se suelta el arma.", "donde": "c90_actor._melee · c90_moves.weapon_strike_pose"},
	"golpe_pistola": {"clip": "lab_a_pistol_whip + (procedural)", "ref": 0.0, "tipo": "clip+proc",
		"que": "La pistola sube junto a la oreja y baja golpeando con la base de la empuñadura.", "para": "Cuerpo a cuerpo con pistola.",
		"donde": "c90_actor._melee · c90_moves.weapon_strike_pose"},
	"cuchillo": {"clip": "stab / stab_reverse", "ref": 0.0, "tipo": "clip", "que": "Puñalada / puñalada en reverso.", "para": "Cuchillo en mano.", "donde": "Actor._melee + c90_actor._melee_hit"},
	"machete": {"clip": "lab_a_machete_h / lab_a_machete_down / lab_a_machete_back", "ref": 0.0, "tipo": "clip",
		"que": "Tajos con arma de una mano (horizontal, de arriba, revés).", "para": "Machete, hacha, cuchillo largo (melee_style = machete).", "donde": "c90_actor._melee"},
	"espada": {"clip": "lab_a_sword_draw / lab_a_sword_slash / lab_a_sword_sheath", "ref": 0.0, "tipo": "clip",
		"que": "Desenvainar, tajo y envainar con espada.", "para": "Espada (melee_style = espada).", "donde": "c90_actor._melee"},
	"puños": {"clip": "punch_jab / punch_cross / kick_front", "ref": 0.0, "tipo": "clip", "que": "Combinación jab, cruzado, patada.", "para": "Sin arma.", "donde": "Actor._melee"},
	"estrangular": {"clip": "lab_a_choke", "ref": 0.0, "tipo": "clip", "que": "Se acerca por detrás y estrangula.", "para": "Derribo silencioso por la espalda.", "donde": "SIN CONECTAR: falta un clip de la víctima que coincida (sólo se ve en el laboratorio)"},
	"granada": {"clip": "throw_grenade", "ref": 0.0, "tipo": "clip", "que": "Saca el seguro y lanza.", "para": "Granadas (frag, humo, aturdidora, incendiaria).", "donde": "Actor._throw_grenade + c90_actor.grenade_velocity (cenital)"},
	# ------------------------------------------------------------------ REACCIONES
	"reaccion_chica": {"clip": "(procedural)", "ref": 0.0, "tipo": "proc", "que": "Sacudón del tronco hacia donde empuja la bala; el arma se desvía y vuelve.",
		"para": "Impactos que no tumban: el operador sigue tirando.", "donde": "c90_actor._react (_flinch)"},
	"reaccion_grande_izq": {"clip": "lab_a_react_left", "ref": 0.0, "tipo": "clip", "que": "Golpe fuerte desde la izquierda.", "para": "Impacto grande desde la izquierda.", "donde": "c90_actor._react"},
	"reaccion_grande_der": {"clip": "lab_a_react_right", "ref": 0.0, "tipo": "clip", "que": "Golpe fuerte desde la derecha.", "para": "Impacto grande desde la derecha.", "donde": "c90_actor._react"},
	"reaccion_vientre": {"clip": "hit_gut_shot", "ref": 0.0, "tipo": "clip", "que": "Se dobla por un impacto en el vientre.", "para": "Impacto grande de frente.", "donde": "c90_actor._react"},
	"reaccion_cabeza": {"clip": "lab_a_react_head", "ref": 0.0, "tipo": "clip", "que": "Latigazo de cabeza.", "para": "Rozón en la cabeza (casco).", "donde": "c90_actor._react"},
	"reaccion_tendido": {"clip": "lab_d_prone_hit", "ref": 0.0, "tipo": "clip", "que": "Impacto estando cuerpo a tierra.", "para": "Tendido.", "donde": "c90_actor._react"},
}

## MUERTES. La animación manda hasta que el cuerpo se viene abajo; ahí se afloja y sigue la física (c90_trapo).
## [clip, hacia dónde queda la cabeza (° respecto del pecho: 0 adelante, + derecha, ±180 atrás), etiquetas, velocidad, desde (s del clip: se saltea lo que
##  tarda en reaccionar), afloja (s del clip en que la cadera baja de 0,65 m)]. Medido con tests/muerte_clips.
## Etiquetas: pie · agachado · tendido · corre (postura) y vientre · cabeza · explosion (qué lo mató). Una que sólo dice «vientre» no se usa para otra cosa.
const DEATHS := [
	["death_fall_back", 158, ["pie", "cabeza", "explosion"], 0.9, 0.05, 0.47], ["lab_d_fall_back_2", 162, ["pie"], 1.0, 0.0, 0.63],
	["lab_d_fall_over", 161, ["pie"], 0.95, 0.1, 0.57], ["lab_d_death_plain", 165, ["pie"], 1.05, 0.2, 0.87],
	["lab_d_shoulder", 178, ["pie"], 1.15, 0.05, 1.0], ["lab_d_rifle_hit_back", -173, ["pie", "cabeza"], 0.85, 0.0, 0.40],
	["lab_d_left_01", -61, ["pie", "explosion"], 1.0, 0.0, 0.83], ["lab_d_left_02", -98, ["pie"], 1.05, 0.0, 0.93],
	["lab_d_right_side", -72, ["pie"], 1.2, 0.0, 1.13], ["lab_d_right_01", 67, ["pie", "explosion"], 1.0, 0.0, 0.80],
	["lab_d_right_02", 105, ["pie"], 1.15, 0.0, 0.80], ["death_fall_fwd", 59, ["pie"], 0.95, 0.0, 0.60],
	["lab_d_fwd_02", -6, ["pie", "corre"], 1.2, 0.0, 1.17], ["lab_d_dying_6", -7, ["pie", "cabeza"], 1.45, 0.1, 1.13],
	["lab_d_dying_2", 30, ["pie"], 1.5, 0.1, 1.37],
	["death_chest", 174, ["pie_v", "vientre"], 1.35, 0.4, 1.5], ["lab_d_rifle", -50, ["pie_v", "vientre"], 1.4, 0.05, 1.83],
	["lab_d_dying_5", -1, ["pie_v", "vientre"], 1.0, 0.2, 0.87], ["lab_d_dying_10", 2, ["pie_v", "vientre"], 1.35, 0.15, 1.77],
	["death_front", 33, ["pie_v", "vientre"], 1.3, 0.1, 1.37], ["lab_d_falling_down", 138, ["pie_v", "vientre"], 0.95, 0.15, 0.60],
	["death_head", 161, ["pie_v", "cabeza"], 1.6, 0.05, 1.17], ["lab_d_back_head", -14, ["pie_v", "cabeza"], 1.7, 0.1, 1.17],
	["lab_d_flying_back", 180, ["pie_v", "explosion"], 1.0, 0.0, 0.70],
	["lab_d_run_dying", -71, ["corre"], 1.0, 0.0, 0.80],
	["lab_d_crouch", 137, ["agachado"], 1.1, 0.2, 0.60], ["lab_d_rifle_kneel_hit", 161, ["agachado"], 0.8, 0.05, 0.22],
	["lab_d_back_head", -14, ["agachado"], 1.4, 1.35, 1.95], ["lab_d_dying_6", -7, ["agachado"], 1.3, 1.2, 1.60],
	["lab_d_prone", -1, ["tendido"], 1.2, 0.15, 0.30],
]

## QUÉ HACE EL ARMA EN CADA CLIP (c90_actor._update_visual y el laboratorio lo leen; lo mide tests/anim_audit.tscn):
##   apunta  = el clip sólo mueve el cuerpo: la IK pone el arma al hombro y las manos en ella (locomoción, agachado, tendido quieto).
##   en_mano = el clip YA trae el arma en las manos (paquetes de fusil: patada, culatazo, reacción, pasar a tendido): no se apunta, el arma
##             va entre las manos de la animación.
##   al_hombro = el IK sostiene el fusil en el hombro apuntando adelante (no dispara) mientras el cuerpo baja o sube: pasar a tendido y
##             volver, impacto estando tendido. Con el arma del clip, el cañón cruzaba el pecho al tirarse al piso (auditado: 12–15 cm).
##   espalda = el clip usa las manos para otra cosa (curar, revisar, RCP, saltar, trepar, golpes sin arma, arrastrarse): el fusil se lleva
##             por encima del hombro a la espalda (la pistola a la funda) y vuelve al terminar. Nunca queda «en el aire» atravesando el cuerpo.
##   suelta  = muertes: el arma cae al piso (c90_actor._die).
## Por defecto: apunta (y suelta para los clips de muerte lab_d_* / death_*).
const ARMA := {
	"lab_a_kick_door": "en_mano", "lab_a_kick_door_full": "en_mano", "lab_a_rifle_butt": "en_mano", "lab_a_pistol_whip": "en_mano",
	"lab_a_inspect_rifle": "en_mano", "hit_small": "en_mano", "lab_d_prone_hit": "al_hombro", "lab_t_kneel_prone": "al_hombro",
	"lab_t_prone_kneel": "al_hombro",
	"kneel_work": "espalda", "lab_a_cpr": "espalda", "lab_a_cpr_receive": "espalda", "lab_a_open_lid": "espalda", "pickup": "espalda",
	"button": "espalda", "lab_a_vault": "espalda", "lab_a_choke": "espalda", "lab_a_carry": "espalda", "lab_a_carry_walk": "espalda",
	"lab_a_door_in": "espalda", "lab_a_door_out": "espalda", "lab_a_search": "espalda", "lab_a_climb_through": "espalda",
	"punch_jab": "espalda", "punch_cross": "espalda", "punch_hook": "espalda", "kick_front": "espalda", "kick_side": "espalda",
	"stab": "espalda", "stab_reverse": "espalda", "knife_idle": "espalda", "lab_a_machete_h": "espalda", "lab_a_machete_down": "espalda",
	"lab_a_machete_back": "espalda", "lab_a_machete_idle": "espalda", "lab_a_sword_draw": "espalda", "lab_a_sword_slash": "espalda",
	"lab_a_sword_sheath": "espalda", "lab_a_react_left": "espalda", "lab_a_react_right": "espalda", "lab_a_react_head": "espalda",
	"hit_gut_shot": "espalda", "throw_grenade": "espalda", "lab_prone_fwd": "espalda", "lab_prone_back": "espalda", "idle": "espalda",
}

static func weapon_mode(clip: String) -> String:
	if ARMA.has(clip):
		return ARMA[clip]
	if clip.begins_with("lab_d_") or clip.begins_with("death_"):
		return "suelta"
	return "apunta"

## Recargas por clase de arma (data/weapons.json → class). seq = qué secuencia procedural usa c90_moves.
const RELOADS := {"rifle": "cargador", "smg": "cargador", "dmr": "cargador", "sniper": "cargador_cerrojo", "pistol": "pistola", "shotgun": "cartuchos"}

static func role(id: String) -> Dictionary:
	return ROLES.get(id, {})

## Muerte según el contexto. fall_deg = hacia dónde empuja el disparo respecto del pecho (0 adelante, + derecha). causa = "" | vientre | cabeza | explosion.
## Gana la que cae más cerca de fall_deg, con algo de azar para que no se repita; `libre` (grados → bool) descarta caer contra una pared si hay otra opción.
static var _ultima := ""
static var forzada := ""                  ## (pruebas) nombre de la muerte que tiene que salir
static func pick_death(fall_deg: float, posture: String, causa := "", libre := Callable()) -> Array:
	var best: Array = []
	var bd := 1e9
	if forzada != "":
		for m in DEATHS:
			if m[0] == forzada and (best.is_empty() or (m[2] as Array).has(posture)):
				best = m
		return best
	for pasada in 2:
		var l := []
		for m in DEATHS:
			var tg: Array = m[2]
			if pasada == 0 and causa != "" and not (tg.has(causa) and (tg.has(posture) or tg.has(posture + "_v"))):
				continue
			if (pasada == 1 or causa == "") and not tg.has(posture):
				continue
			var d := absf(angle_difference(deg_to_rad(fall_deg), deg_to_rad(float(m[1]))))
			if causa == "vientre":                         # el que se agarra el estómago se dobla y cae para cualquier lado
				d *= 0.25
			d += randf() * 0.7 + (0.8 if m[0] == _ultima else 0.0)
			l.append([d, m])
		l.sort_custom(func(p, q): return p[0] < q[0])
		for e in l:                                        # mirar si hay lugar para caer cuesta: del más parecido en adelante, hasta que ninguno pueda ganarle al elegido
			if e[0] >= bd:
				break
			var d: float = e[0] + (1.6 if libre.is_valid() and not bool(libre.call(float(e[1][1]))) else 0.0)
			if d < bd:
				bd = d
				best = e[1]
		if not best.is_empty():
			break
	if best.is_empty():
		best = DEATHS[0]
	_ultima = best[0]
	return best
