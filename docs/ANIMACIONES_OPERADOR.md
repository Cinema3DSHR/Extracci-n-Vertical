# Animaciones del operador — qué hace cada una, para qué sirve y dónde está conectada

Generado por `tools/anim_analisis/doc_animaciones.gd` desde `systems/actor/c90_anim_set.gd` (no editar a mano: editar el registro y volver a generar).
Clips: `assets/anims/player_anims.res` (lista y recortes en `tools/anim_builder/anims.json`, originales en `mixamo-respaldo`).
Revisión visual: LABORATORIO DE ANIMACIONES → grupo **EN EL JUEGO · CONECTADAS** (cada papel con su clip) y **PROCEDURALES** (acciones con IK).

Tipos: **clip** = animación tal cual · **clip+IK** = clip con las manos puestas en el arma por IK · **proc** = movimiento hecho por código (IK, sin clip) · **clip+proc** = clip de cuerpo y manos/arma por código.
`ref` = metros por segundo que recorre el clip a velocidad 1 (el código ajusta la velocidad de reproducción para que los pies no patinen).

**Arma** (c90_anim_set.ARMA, qué hace el fusil durante el clip): **apunta** = IK en el hombro, puede disparar · **al_hombro** = IK en el hombro sin disparar (pasar a tendido y volver) · **en_mano** = el clip trae el arma en las manos · **espalda** = las manos hacen otra cosa: el fusil va primero a la espalda (el clip espera en su primer cuadro) y vuelve al terminar · **suelta** = muertes, el arma cae.
Auditoría de poses (brazo dentro del torso, arma atravesando el cuerpo): `docs/AUDITORIA_POSES.md`.

| Papel | Clip(s) | Tipo | Arma | ref m/s | Qué hace | Para qué sirve / cuándo | Dónde está conectada |
|---|---|---|---|---|---|---|---|
| de_pie_quieto | `idle_aim` | clip+IK | apunta | 0.0 | Parado, fusil al hombro apuntando. | Posición de espera del operador con arma larga. | c90_actor._loco_anim (quieto, de pie) |
| pistola_quieto | `pistol_idle` | clip+IK | apunta | 0.0 | Parado con la pistola a dos manos. | Espera con arma corta. | c90_actor._loco_anim |
| sin_arma_quieto | `idle` | clip | espalda | 0.0 | Parado sin arma. | Puños. | c90_actor._loco_anim |
| cuchillo_quieto | `knife_idle` | clip | espalda | 0.0 | Guardia con cuchillo. | Cuchillo en mano. | c90_actor._loco_anim |
| a_cubierto_izquierda | `sneak_l` | clip+IK | apunta | 0.98 | De espaldas a la pared, camina de costado con el arma baja. | Pegado a una pared, de pie (sólo el jugador, en 3.ª persona). | cubierta.clip |
| a_cubierto_derecha | `sneak_r` | clip+IK | apunta | 0.98 | De espaldas a la pared, camina de costado con el arma baja. | Pegado a una pared, de pie (sólo el jugador, en 3.ª persona). | cubierta.clip |
| a_cubierto_agachado_izquierda | `lab_crouched_sneak_l` | clip+IK | apunta | 1.07 | Lo mismo, agachado. | Pegado a una pared o a un mueble alto, agachado. | cubierta.clip |
| a_cubierto_agachado_derecha | `lab_crouched_sneak_r` | clip+IK | apunta | 1.07 | Lo mismo, agachado. | Pegado a una pared o a un mueble alto, agachado. | cubierta.clip |
| tactico_lento_adelante | `lab_rifle_crouch_1` | clip+IK | apunta | 0.59 | Paso táctico lento: un pie por vez, rodillas flexionadas, apuntando. | Joystick poco inclinado (marcha SIGILO): avanzar hacia una puerta o esquina sin perder la puntería. | c90_actor._loco_anim (gait sneak, sector adelante) |
| tactico_lento_derecha | `lab_rifle_crouch_2` | clip+IK | apunta | 0.29 | Paso lateral derecho: abre la pierna y junta («paso grande, paso chico»). | Cortar el pastel hacia la derecha (ir abriendo el ángulo de una puerta paso a paso). | c90_actor._loco_anim (sneak, sector derecha) |
| tactico_lento_izquierda | `lab_rifle_crouch_2_izq` | clip+IK | apunta | 0.29 | Espejo del anterior hacia la izquierda. | Cortar el pastel hacia la izquierda. | c90_actor._loco_anim (sneak, sector izquierda) |
| tactico_lento_atras | `lab_rifle_crouch_back` | clip+IK | apunta | 0.32 | Retroceso táctico lento apuntando (punta del pie primero). | Salir de una habitación o alejarse de una amenaza sin darle la espalda. | c90_actor._loco_anim (sneak, sector atrás) |
| caminar_8_direcciones | `walk_f / walk_fr / walk_r / walk_br / walk_b / walk_bl / walk_l / walk_fl` | clip+IK | apunta | 1.4 | Caminata táctica apuntando en 8 direcciones. | Joystick a medias (marcha CAMINAR). | c90_actor._loco_anim (gait walk) |
| correr_8_direcciones | `run_f … run_fl` | clip+IK | — | 3.3 | Trote apuntando en 8 direcciones. | Joystick a fondo (marcha CORRER): cruzar un espacio abierto. | c90_actor._loco_anim (gait run) |
| pistola_caminar | `pistol_walk_f / pistol_walk_b` | clip+IK | apunta | 1.4 | Caminar con pistola. | Arma corta. | c90_actor._loco_anim |
| pistola_correr | `pistol_run_f / pistol_run_b` | clip+IK | apunta | 3.4 | Correr con pistola. | Arma corta. | c90_actor._loco_anim |
| agachado_quieto | `crouch_aim` | clip+IK | apunta | 0.0 | Rodilla a tierra apuntando (fijo). | Botón AGACHARSE quieto: tirar apoyado, menos silueta detrás de un mueble bajo. | c90_actor._loco_anim (posture crouch) |
| agachado_8_direcciones | `cwalk_f … cwalk_fl` | clip+IK | — | 1.3 | Caminar agachado (cadera baja) apuntando en 8 direcciones. | Moverse detrás de cubiertas bajas o bajo ventanas. | c90_actor._loco_anim (posture crouch) |
| tendido_quieto | `lab_t_prone_idle` | clip+IK | apunta | 0.0 | Cuerpo a tierra con el fusil al hombro. | Botón TENDERSE (tecla Z): la silueta más baja, tiro apoyado. | c90_actor._loco_anim (posture prone) · c90_game._toggle_prone |
| tendido_adelante | `lab_prone_fwd` | clip | espalda | 0.24 | Arrastrarse cuerpo a tierra hacia adelante. | Avanzar tendido (el arma la llevan los brazos de la animación). | c90_actor._loco_anim (prone, adelante) |
| tendido_atras | `lab_prone_back` | clip | espalda | 0.29 | Retroceder cuerpo a tierra. | Salir de la línea de fuego tendido. | c90_actor._loco_anim (prone, atrás) |
| pasar_a_tendido | `lab_t_kneel_prone` | clip | al_hombro | 0.0 | De rodilla a cuerpo a tierra con el fusil. | Transición al tenderse. | c90_actor._posture_update |
| levantarse_de_tendido | `lab_t_prone_kneel` | clip | al_hombro | 0.0 | De cuerpo a tierra a rodilla. | Transición al levantarse. | c90_actor._posture_update |
| herido_quieto | `injured_idle` | clip | apunta | 0.0 | Parado herido. | Pierna rota sin arma. | c90_actor._loco_anim |
| herido_caminar | `injured_walk_f / injured_walk_b` | clip | apunta | 1.0 | Rengueando. | Pierna rota. | c90_actor._loco_anim |
| cambio_de_hombro | `(procedural)` | proc | — | 0.0 | Transición de hombro: el fusil se recoge contra el pecho, las manos se cruzan y la culata pasa al otro hombro; el torso gira en espejo. | Asomarse por la izquierda de una esquina/puerta exponiendo menos cuerpo. Automático al inclinarse (◀ INCLINAR = hombro izquierdo, INCLINAR ▶ = derecho) o con el botón HOMBRO (tecla X) con el tronco recto. | c90_arm_ik._process_attached (shoulder_l) · c90_actor._update_shoulder |
| recarga_fusil | `(procedural)` | proc | — | 0.0 | Fusil al espacio de trabajo, mano izquierda al cargador, lo saca (vacío: lo tira · con balas: lo guarda), toma uno del chaleco, lo inserta, golpe al retén del cerrojo si estaba vacío y vuelve al guardamanos. | Botón RECARGAR con fusil, subfusil o tirador (dura lo que dice data/weapons.json → reload). | c90_moves.reload_pose · c90_actor._puppet_pose (Firearm.reloading) |
| recarga_pistola | `(procedural)` | proc | — | 0.0 | Pistola frente al pecho, cae el cargador, la izquierda toma otro del cinturón, lo inserta en la empuñadura y, si estaba vacía, tira de la corredera por arriba. | RECARGAR con pistola. | c90_moves.reload_pose · c90_actor._puppet_pose (Firearm.reloading) |
| recarga_escopeta | `(procedural)` | proc | — | 0.0 | Escopeta girada con la ventana de carga hacia la mano izquierda; cartucho por cartucho desde el porta-cartuchos y bombeo al final si estaba vacía. | RECARGAR con escopeta (tantos cartuchos como falten). | c90_moves.reload_pose · c90_actor._puppet_pose (Firearm.reloading) |
| bombeo_cerrojo | `(procedural)` | proc | — | 0.0 | Escopeta: la mano izquierda lleva el guardamanos atrás y adelante. Tirador: la derecha levanta, tira, empuja y baja el cerrojo. | Después de cada disparo de escopeta de bombeo o fusil de cerrojo (Firearm.cycle_left). | c90_moves.pump_frame / bolt_frame · c90_actor._puppet_pose (Firearm.cycle_left) |
| guardar_fusil_espalda | `(procedural)` | proc | — | 0.0 | El fusil sube vertical frente al hombro derecho, pasa por encima del hombro y queda colgado en diagonal en la espalda. | Cambiar a pistola, cuchillo o manos libres. | c90_moves.stow_xf · c90_actor.equip |
| sacar_fusil_espalda | `(procedural)` | proc | — | 0.0 | Lo inverso: de la espalda, por encima del hombro, al hombro de tiro. | Volver al fusil. | c90_moves.stow_xf · c90_actor.equip |
| enfundar_pistola | `(procedural)` | proc | — | 0.0 | La pistola baja apuntando al suelo y entra en la funda del muslo derecho. | Cambiar de pistola a fusil. | c90_moves.stow_xf · c90_actor.equip |
| desenfundar_pistola | `(procedural)` | proc | — | 0.0 | De la funda al frente, la izquierda se suma a la empuñadura. | Transición a pistola (fusil vacío en combate). | c90_moves.stow_xf · c90_actor.equip |
| fusil_colgado_al_pecho | `(procedural)` | proc | — | 0.0 | El fusil cuelga de la correa cruzado sobre el pecho, cañón abajo. | Cuando las dos manos hacen otra cosa (mochila, RCP, saltar una ventana). | c90_moves.slung_xf · c90_actor._update_visual |
| abrir_puerta_mano | `(procedural)` | proc | — | 0.0 | La mano izquierda suelta el guardamanos, toma el picaporte y empuja; la derecha sigue apuntando el fusil hacia la abertura. | Abrir una puerta sin bajar el arma (USAR junto a una puerta). | c90_actor.door_open · c90_door.gd |
| patear_puerta | `lab_a_kick_door` | clip | en_mano | 0.0 | Gira y patea la puerta con el fusil en las manos. | Abrir de golpe (puerta trabada); la hoja se abre violenta y aturde a quien esté detrás. | c90_actor.door_kick |
| volar_puerta | `kneel_work + (procedural)` | clip+proc | espalda | 0.0 | Se agacha, pega la carga en la cerradura, se aparta al costado de la pared y detona: la hoja vuela. | Entrada explosiva (gasta una C4). Botón VOLAR (aparece cerca de una puerta cerrada) o tecla V. | c90_actor.door_breach · c90_game._ctx_action |
| puerta_escopetazo | `(procedural)` | proc | — | 0.0 | Con escopeta: apunta a la cerradura y dispara a quemarropa. | Entrada balística. | c90_actor.door_breach (con escopeta en mano) |
| curarse | `kneel_work` | clip | espalda | 0.0 | Rodilla a tierra trabajando con las manos (venda, torniquete, inyección). | Curaciones (USAR botiquín). | Actor.use_medical (base) |
| rcp_dar | `lab_a_cpr` | clip | espalda | 0.0 | Reanimación: de rodillas, compresiones en el pecho. | Levantar a un compañero caído (revivir). | c90_actor.revive · c90_game: botón REANIMAR junto a un compañero caído |
| rcp_recibir | `lab_a_cpr_receive` | clip | espalda | 0.0 | Acostado boca arriba recibiendo RCP. | El compañero caído mientras lo reaniman / lo arrastran. | c90_actor.revive · c90_actor.drag |
| arrastrar_companero | `cwalk_b + (procedural)` | clip+proc | apunta | 1.2 | Arrastre por el cuello del chaleco: agachado, la izquierda tira del herido, la derecha sostiene el arma apuntando, retrocede. | Sacar a un herido de la línea de fuego (cuidado bajo fuego: primero cubrirse). | c90_actor.drag_start / drag_stop · c90_game: botón ARRASTRAR / SOLTAR (tecla V) junto a un compañero caído |
| buscar_loot | `kneel_work` | clip | espalda | 0.0 | Rodilla a tierra revisando con las manos. | Revisar un cajón, un cuerpo o una caja (USAR). | c90_actor.loot |
| abrir_tapa | `lab_a_open_lid` | clip | espalda | 0.0 | Levanta la tapa de un baúl y mira adentro. | Cajas con tapa. | c90_actor.loot (tapa) |
| juntar_del_piso | `pickup` | clip | espalda | 0.0 | Se agacha y levanta algo del piso. | Objetos sueltos. | c90_actor.loot (suelto) |
| saltar_ventana | `lab_a_vault` | clip | espalda | 0.86 | Apoya las manos en el antepecho y pasa por encima. | Pasar por una ventana rápido (SALTAR frente a un antepecho). | c90_actor.vault_window |
| mochila | `kneel_work + (procedural)` | clip+proc | espalda | 0.0 | Rodilla a tierra, fusil al pecho, se saca la mochila por el hombro derecho, la apoya adelante, la abre y revisa, la cierra y se la vuelve a colgar. | Revisar o reacomodar el equipo (botón MOCHILA o tecla B). | c90_actor.backpack · c90_game (botón MOCHILA) |
| culatazo | `lab_a_rifle_butt + (procedural)` | clip+proc | en_mano | 0.0 | Culatazo horizontal: la culata sale del hombro y barre por delante del hombro derecho a la altura de la cabeza; la mano izquierda hace de pivote. El clip pone el paso y el giro del cuerpo. | Cuerpo a cuerpo con fusil en mano (GOLPE): no se suelta el arma. | c90_actor._melee · c90_moves.weapon_strike_pose |
| golpe_pistola | `lab_a_pistol_whip + (procedural)` | clip+proc | en_mano | 0.0 | La pistola sube junto a la oreja y baja golpeando con la base de la empuñadura. | Cuerpo a cuerpo con pistola. | c90_actor._melee · c90_moves.weapon_strike_pose |
| cuchillo | `stab / stab_reverse` | clip | espalda | 0.0 | Puñalada / puñalada en reverso. | Cuchillo en mano. | Actor._melee + c90_actor._melee_hit |
| machete | `lab_a_machete_h / lab_a_machete_down / lab_a_machete_back` | clip | espalda | 0.0 | Tajos con arma de una mano (horizontal, de arriba, revés). | Machete, hacha, cuchillo largo (melee_style = machete). | c90_actor._melee |
| espada | `lab_a_sword_draw / lab_a_sword_slash / lab_a_sword_sheath` | clip | espalda | 0.0 | Desenvainar, tajo y envainar con espada. | Espada (melee_style = espada). | c90_actor._melee |
| puños | `punch_jab / punch_cross / kick_front` | clip | espalda | 0.0 | Combinación jab, cruzado, patada. | Sin arma. | Actor._melee |
| estrangular | `lab_a_choke` | clip | espalda | 0.0 | Se acerca por detrás y estrangula. | Derribo silencioso por la espalda. | SIN CONECTAR: falta un clip de la víctima que coincida (sólo se ve en el laboratorio) |
| granada | `throw_grenade` | clip | espalda | 0.0 | Saca el seguro y lanza. | Granadas (frag, humo, aturdidora, incendiaria). | Actor._throw_grenade + c90_actor.grenade_velocity (cenital) |
| reaccion_chica | `(procedural)` | proc | — | 0.0 | Sacudón del tronco hacia donde empuja la bala; el arma se desvía y vuelve. | Impactos que no tumban: el operador sigue tirando. | c90_actor._react (_flinch) |
| reaccion_grande_izq | `lab_a_react_left` | clip | espalda | 0.0 | Golpe fuerte desde la izquierda. | Impacto grande desde la izquierda. | c90_actor._react |
| reaccion_grande_der | `lab_a_react_right` | clip | espalda | 0.0 | Golpe fuerte desde la derecha. | Impacto grande desde la derecha. | c90_actor._react |
| reaccion_vientre | `hit_gut_shot` | clip | espalda | 0.0 | Se dobla por un impacto en el vientre. | Impacto grande de frente. | c90_actor._react |
| reaccion_cabeza | `lab_a_react_head` | clip | espalda | 0.0 | Latigazo de cabeza. | Rozón en la cabeza (casco). | c90_actor._react |
| reaccion_tendido | `lab_d_prone_hit` | clip | al_hombro | 0.0 | Impacto estando cuerpo a tierra. | Tendido. | c90_actor._react |

## Muertes (elegidas por contexto y por hacia dónde empuja el último impacto)

`c90_actor._die` → `c90_anim_set.pick_death(dirección, postura, causa)`: primero la animación y, cuando la cadera se viene abajo, el cuerpo se afloja (`c90_trapo`). Dirección de caída medida sobre el esqueleto (0 = adelante, + = derecha, ±180 = atrás).

| Clip | Cae hacia (°) | Etiquetas | Velocidad | Se afloja a los (s) |
|---|---|---|---|---|
| `death_fall_back` | 158 | pie, cabeza, explosion | 0.90 | 0.47 |
| `lab_d_fall_back_2` | 162 | pie | 1.00 | 0.63 |
| `lab_d_fall_over` | 161 | pie | 0.95 | 0.49 |
| `lab_d_death_plain` | 165 | pie | 1.05 | 0.64 |
| `lab_d_shoulder` | 178 | pie | 1.15 | 0.83 |
| `lab_d_rifle_hit_back` | -173 | pie, cabeza | 0.85 | 0.47 |
| `lab_d_left_01` | -61 | pie, explosion | 1.00 | 0.83 |
| `lab_d_left_02` | -98 | pie | 1.05 | 0.89 |
| `lab_d_right_side` | -72 | pie | 1.20 | 0.94 |
| `lab_d_right_01` | 67 | pie, explosion | 1.00 | 0.80 |
| `lab_d_right_02` | 105 | pie | 1.15 | 0.70 |
| `death_fall_fwd` | 59 | pie | 0.95 | 0.63 |
| `lab_d_fwd_02` | -6 | pie, corre | 1.20 | 0.97 |
| `lab_d_dying_6` | -7 | pie, cabeza | 1.45 | 0.71 |
| `lab_d_dying_2` | 30 | pie | 1.50 | 0.85 |
| `death_chest` | 174 | pie_v, vientre | 1.35 | 0.81 |
| `lab_d_rifle` | -50 | pie_v, vientre | 1.40 | 1.27 |
| `lab_d_dying_5` | -1 | pie_v, vientre | 1.00 | 0.67 |
| `lab_d_dying_10` | 2 | pie_v, vientre | 1.35 | 1.20 |
| `death_front` | 33 | pie_v, vientre | 1.30 | 0.98 |
| `lab_d_falling_down` | 138 | pie_v, vientre | 0.95 | 0.47 |
| `death_head` | 161 | pie_v, cabeza | 1.60 | 0.70 |
| `lab_d_back_head` | -14 | pie_v, cabeza | 1.70 | 0.63 |
| `lab_d_flying_back` | 180 | pie_v, explosion | 1.00 | 0.70 |
| `lab_d_run_dying` | -71 | corre | 1.00 | 0.80 |
| `lab_d_crouch` | 137 | agachado | 1.10 | 0.36 |
| `lab_d_rifle_kneel_hit` | 161 | agachado | 0.80 | 0.21 |
| `lab_d_back_head` | -14 | agachado | 1.40 | 0.43 |
| `lab_d_dying_6` | -7 | agachado | 1.30 | 0.31 |
| `lab_d_prone` | -1 | tendido | 1.20 | 0.12 |

## Recarga por clase de arma (data/weapons.json → class)

* **rifle** → secuencia `cargador` (`c90_moves.reload_pose`)
* **smg** → secuencia `cargador` (`c90_moves.reload_pose`)
* **dmr** → secuencia `cargador` (`c90_moves.reload_pose`)
* **sniper** → secuencia `cargador_cerrojo` (`c90_moves.reload_pose`)
* **pistol** → secuencia `pistola` (`c90_moves.reload_pose`)
* **shotgun** → secuencia `cartuchos` (`c90_moves.reload_pose`)

## Controles en el mapa C90

* Joystick izquierdo: poco = paso táctico lento (un pie por vez) · medio = caminar · a fondo = trotar. Derecho: apuntar.
* ◀ INCLINAR / INCLINAR ▶ (Q/E en teclado): tronco hacia ese lado; con «cambio de hombro automático» el fusil pasa al hombro de ese lado.
* TENDERSE / PARARSE (Z) · HOMBRO D/I (X) · MOCHILA (B) · AGACHARSE (C) · RECARGAR (R) · GOLPE (F; cerca de una puerta = patada) · USAR (abrir puerta, revisar).
* Botones de contexto: VOLAR (cerca de una puerta cerrada; con escopeta en mano = escopetazo) · ARRASTRAR / SOLTAR y REANIMAR (junto a un compañero caído) · tecla V.
* SALTAR frente a un antepecho de ventana = pasar por encima (`vault_window`).

