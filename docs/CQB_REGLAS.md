# CQB — reglas de combate en espacios cerrados que sigue el operador

Resumen de doctrina pública de combate en espacios cerrados y en localidades, traducido a **qué hace el personaje en el juego**.
Para cada regla dice dónde está en el código. Las animaciones y dónde se conectan están en `docs/ANIMACIONES_OPERADOR.md`.

## Fuentes consultadas

Manuales públicos, citados por su designación. Cuando varias fuentes coinciden, la regla se toma como «práctica estándar».

* **FM 3-06.11** *Combined Arms Operations in Urban Terrain* (Ejército de EE. UU., 2002). Capítulo 3 (técnicas en zona urbana) y
  apéndices de entrada y despeje de habitaciones. Sus reemplazos, **ATTP 3-06.11** y **ATP 3-06.11**, mantienen las técnicas de
  entrada, despeje y movimiento.
* **MCRP 12-10B.1** (antes MCWP 3-35.3) *Military Operations on Urbanized Terrain*, Infantería de Marina de EE. UU.: despeje de
  habitaciones, apertura de brechas y movimiento en edificios.
* **TC 3-22.9** *Rifle and Carbine*, capítulos de posiciones de tiro y recargas: posiciones de espera (alta y baja), cambio de
  hombro, recarga rápida y recarga táctica.
* **TCCC**, *Tactical Combat Casualty Care*, pautas del comité CoTCCC: cuidado bajo fuego, arrastres de uno y dos rescatistas, y
  prioridad de sacar al herido de la línea de fuego antes de tratarlo.
* Material de instrucción público de cursos CQB y de tiro defensivo: «slicing the pie», caminata táctica rodando del talón a la
  punta, transición de hombro y transición a pistola.

## Reglas y su implementación

| # | Regla (doctrina) | Qué hace el operador en el juego | Código |
|---|---|---|---|
| 1 | **El arma siempre apunta hacia donde se mira.** El movimiento no cambia la puntería. | El joystick derecho apunta y el izquierdo mueve, independientes. | `Actor.aim_dir` (regla del proyecto) |
| 2 | **Caminata táctica:** rodillas flexionadas, pasos cortos, talón a punta, sin cruzar los pies, el tronco estable como torreta. | Con el joystick poco inclinado se usa el paso lento de un pie por vez (`lab_rifle_crouch_*`) y los pasos laterales «paso grande, paso chico». | `c90_actor._loco_anim` (gait sneak) |
| 3 | **Cortar el pastel (slicing the pie):** acercarse a una esquina o puerta abriendo el ángulo de a poco, sin pegarse a la pared. | ◀/▶ INCLINAR: el tronco se inclina de a poco y queda donde se deja. Paso lateral lento para abrir el ángulo. | `c90_game._build_lean_buttons`, `c90_actor._lean` |
| 4 | **Cambio de hombro:** para asomarse por la izquierda se tira desde el hombro izquierdo, y así se expone menos el cuerpo. El arma se recoge contra el pecho y el cañón no barre a nadie. | Al inclinarse a la izquierda el fusil pasa solo al hombro izquierdo (o con HOMBRO). Las manos se cruzan, el torso gira en espejo y la cabeza sigue la mira. | `c90_arm_ik._process_attached`, `c90_actor._update_shoulder` |
| 5 | **No apoyar el cañón en la pared.** El arma no debe sobresalir de la esquina antes que el tirador. | Si el fusil choca con una pared, el cuerpo se echa atrás y el cañón no la atraviesa. | `c90_actor._update_visual` (`_push`) |
| 6 | **Recarga rápida vs. táctica.** Con el arma vacía, el cargador cae y entra otro (rapidez). Con balas, el cargador usado se guarda (no se pierde munición). | Con el cargador vacío lo tira y, si es fusil, golpea el retén del cerrojo. Con balas lo guarda en el porta-cargadores. La escopeta carga cartucho por cartucho y la pistola tira de la corredera. | `c90_moves.reload_pose` |
| 7 | **Transición a pistola:** si el fusil falla en distancia corta, sacar la pistola es más rápido que recargar. | Al cambiar de arma el fusil va a la espalda por encima del hombro y la pistola sale de la funda del muslo. | `c90_actor.equip`, `c90_moves.stow_pose` |
| 8 | **Apertura de brechas: manual, mecánica, balística o explosiva.** | ABRIR: la mano de apoyo empuja y el fusil sigue apuntando a la abertura. PATEAR: patada con el arma en las manos. ESCOPETAZO: a la cerradura a quemarropa. VOLAR: carga en la cerradura, apartarse y detonar. | `c90_actor.door_open / door_kick / door_breach`, `c90_door.gd` |
| 9 | **Puerta abierta de golpe = efecto sorpresa.** Quien está detrás queda aturdido. | La patada y la voladura aturden y dañan a quien está detrás de la hoja. | `c90_door.swing(violent)` |
| 10 | **Silueta baja.** Agacharse detrás de lo bajo y tenderse ante fuego intenso. | AGACHARSE baja la cadera y TENDERSE lleva el cuerpo a tierra. Tendido, la mano de apoyo toma el arma más atrás porque el codo está en el piso. | `c90_actor._posture_update`, `c90_arm_ik.support_slide` |
| 11 | **Cuidado bajo fuego (TCCC):** primero sacar al herido de la línea de fuego y después tratarlo. Arrastre por la manija del chaleco, de espaldas. | ARRASTRAR: el fusil va primero a la espalda (no se puede tirar de 80 kg con una mano y apuntar con la otra sin que el arma atraviese el cuerpo); recién entonces se agacha y toma la manija del chaleco con LAS DOS manos y retrocede (máx. 0,8 m/s). REANIMAR: fusil a la espalda, de rodillas. | `c90_actor.drag_start`, `c90_actor._drag_pose`, `c90_actor.revive` |
| 12 | **Con las dos manos ocupadas, el arma no queda en las manos.** | Regla del dueño (14/12): se apunta sólo si la animación lo permite; si las manos hacen otra cosa (mochila, RCP, arrastre, ventana, revisar, granada, golpes sin arma) el fusil va **primero a la espalda** por fuera del hombro derecho y la acción empieza después; vuelve por el mismo camino al terminar. Modo por clip en `c90_anim_set.ARMA` (columna «Arma» de `docs/ANIMACIONES_OPERADOR.md`). | `c90_actor.hands_busy`, `_needs_stow_first`, `c90_moves.stow_pose` |
| 13 | **Ventanas: pasar rápido, bajo y sin quedarse en el marco.** | SALTAR frente a un antepecho: manos en el antepecho y pasa por encima (1,5×). Se ignora la colisión sólo durante el salto. | `c90_actor.vault_window` |
| 14 | **Cuerpo a cuerpo con arma larga:** culatazo sin soltar el arma. | GOLPE con fusil = culatazo horizontal procedural (la derecha empuja la culata delante del hombro derecho a la altura de la cabeza, la izquierda tira del cañón hacia atrás; las dos manos a ≤ 0,5 m del hombro). Con pistola = golpe con la base de la empuñadura. El arma blanca (cuchillo, machete, espada) se elige en el panel y el fusil ya está en la espalda. | `c90_actor._melee`, `c90_moves.weapon_strike_pose` |
| 15 | **El impacto no apaga al tirador.** Un impacto chico lo sacude y sigue tirando; uno grande lo tumba según de dónde viene. | Reacción procedural chica (el arma se desvía y vuelve) o clip grande por lado, vientre, cabeza o tendido. La muerte cae hacia donde empuja el disparo. | `c90_actor._react`, `c90_actor._die`, `c90_anim_set.pick_death` |

## Lo que todavía no se puede (y por qué)

* **Puertas vivas en el mapa C90:** las hojas de las puertas están **pintadas abiertas** en el render prerenderizado (no tienen
  pieza propia). Para usarlas vivas, hay que volver a renderizar los mosaicos **sin hojas** (Blender, en Cinema3DSHR) y poner un
  `c90_door.gd` en cada vano. Hasta entonces, las puertas se prueban en el laboratorio.
* **Estrangulamiento silencioso:** el clip del atacante existe (`lab_a_choke`), pero no hay uno de la víctima que coincida, así que no
  está conectado.
* **Arrastrar y reanimar** funcionan con actores caídos (estado DOWN). En C90 no hay compañeros todavía: los botones aparecen sólo
  si hay uno caído cerca.
* Todo lo de esta ronda está **verificado en el contenedor** (pruebas y capturas del laboratorio). **No está medido en el teléfono.**
