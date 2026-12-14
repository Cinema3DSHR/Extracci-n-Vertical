# Animaciones de C90: clasificación corregida, datos medidos y tarea para un modelo potente

Estado: **preparado para entregar a un modelo más potente (Opus 5.5)**. Lo hecho acá es medición, reclasificación, el espejo que faltaba y el laboratorio actualizado.
La integración en el actor (`c90_actor.gd`) y la lógica de muertes por zona de impacto **no está hecha**: ver «Tarea para el modelo potente».

## 1. Qué corrigió el dueño (14/12/2026, probando el laboratorio en el celular)
* «Agachado con rifle (1)» y «(2)» **no son agachados**: son el **paso táctico lento** de equipo en habitación (un paso a la vez, silueta apenas baja, apuntando).
  La (2) es un paso lateral hacia la **derecha** que abre la pierna y luego junta la otra; hacía falta el espejo hacia la **izquierda**.
* Agachado de verdad = el torso baja (cadera ≈ 0,7 de la altura de pie o menos). «Arrodillado fijo» es una postura **quieta** (si estoy agachado y no avanzo).
* Pedido: clasificar y aplicar bien estos clips; contar las animaciones de muerte; ver si hay clips de **herido** (caminar lento / rengueando / hacia atrás / de costado) y de
  **caído acostado con la cabeza erguida**; dejar todo listo para que lo haga un modelo más potente; **identificar las animaciones probándolas sobre el esqueleto**, no por el nombre.

## 2. Qué se hizo
| Qué | Dónde |
|---|---|
| Analizador sobre el esqueleto (pies, cadera, torso, manos; pose final de caídas) | `tools/anim_analisis/analizar.gd`, `analizar.sh` |
| Análisis de **821 clips** de mixamo-respaldo (caminar_correr, armas_shooter, caidas_muertes + packs de locomoción/heridos) con la descripción del índice | `tools/anim_analisis/analizar_todo.py` → `datos/analisis_clips.json` |
| Tablas por categoría (paso lento, agachado, arrodillado, gateo, heridos, muertes por pose final) | `tools/anim_analisis/resumen.py` → `datos/clasificacion_auto.md` |
| **Espejo izquierda↔derecha** de una animación (`"mirror_of": "<id>"` en `anims.json`) | `tools/anim_builder/build.gd` (`_mirror`) |
| Clip nuevo `lab_rifle_crouch_2_izq` = espejo de `lab_rifle_crouch_2` (paso táctico lento a la izquierda) | `tools/anim_builder/anims.json` |
| +44 clips candidatos (pasos de a uno, heridos, arrastre, 22 muertes/derribos) → `player_anims.res` ahora tiene **167 clips** (~5,9 MB; `assets/anims` va en el paquete «personajes», no en la APK) | `anims.json`, `assets/anims/player_anims.res` |
| Laboratorio reagrupado (ver §3) | `systems/core/anim_lab.gd` (`GROUPS`) |

Cómo se mide (resumen): se reproduce cada clip sobre su esqueleto Mixamo y, en 30 muestras/s, se calcula en el marco del pecho (rumbo medio de Spine2): altura de cadera
(1 = de pie), apoyo de cada pie (histéresis), eje y sentido de marcha (PCA del movimiento de los pies + pie apoyado; en clips no-inplace también el desplazamiento de la raíz),
cadencia, largo de paso, fracción con los dos pies apoyados, inclinación del torso, posición de las manos (fusil alzado o bajo) y la pose final (cadera, tronco vertical, pecho
hacia arriba = boca arriba / hacia abajo = boca abajo, cabeza). Convención de `dir`: 0° adelante, +90° a su derecha, 180° atrás, −90° a su izquierda.
**Límites:** `dir` es relativo al pecho; en las poses de fusil el torso está girado respecto de las piernas, por eso un «adelante» puede dar −35…−50°. Los números ordenan y
descartan; **la decisión final se toma mirando el clip en el laboratorio**.

## 3. Clasificación vigente (lo que muestra el laboratorio)
| Grupo | Clips (id del laboratorio) | Datos que lo respaldan |
|---|---|---|
| **De pie · paso táctico lento** (un paso a la vez, apuntando) | `lab_rifle_crouch_1` (adelante), `lab_rifle_crouch_2` (derecha), `lab_rifle_crouch_2_izq` (izquierda, espejo), `lab_rifle_crouch_back` (atrás), `sneak_l`/`sneak_r` (lateral tras cubierta) | cadera 0,87–0,89; 0,10–0,49 m/s; paso 0,10–0,32 m; 0,33–0,76 del tiempo con los dos pies apoyados |
| **De pie · paso y espera** (nuevos) | `lab_step_fwd/back/left/right` (`Stepping_*`, `Single_Step_Right`), `lab_cautious_steps` (`Walking_15`), `lab_corner_11/12` (`Walking_11/12`, paso lateral desde la esquina), `lab_one_foot_back` | cadera 0,90–0,95; paso 0,06–0,29 m; 0,5–0,87 con los dos pies apoyados |
| **De pie · sigilo encorvado (ninja)** | `sneak_f`, `lab_sneak_fwd2`, `lab_sneak_female`, `lab_cover_sneak_l/r` | torso muy inclinado (73–90°): **no** es el «sigilo con silueta baja apuntando» que pidió el dueño |
| **Agachado** (torso baja) | `cwalk_*`, `lab_crouch_walk_fwd`, `lab_crouch_walking`, `lab_crouch_running`, `lab_crouched_sneak_l/r` | cadera 0,68–0,75 |
| **Arrodillado fijo (quieto)** | `crouch_aim` | cadera 0,46 |
| **Herido** | `injured_*`, `lab_inj_*` (quieto, tambalea, brazo herido, trote, corriendo, de espaldas, pide ayuda) | pack `Male_Injured_Pack` + `Injured_Walking/Jog` |
| **A ras de suelo** | `lab_crawl*`, `lab_prone_*` | cadera 0,14–0,44 |
| **Muertes** (por pose final) | boca arriba (15), boca abajo (16), de costado/mixtas (7), sentado (1) + 6 del juego | `fin_pecho_mira_arriba` > 0,6 / < −0,6 / resto |
| **Tendido / derribado** (reacciones; algunos quedan con la cabeza levantada) | `lab_d_liver`, `lab_d_knocked_down` (cabeza 0,38), `lab_d_falling_down` (sentado, cabeza 0,41), `lab_d_rifle_hit_back`, `lab_d_rifle_kneel_hit`, `lab_d_prone_hit` | cabeza final ≥ 0,25 con cadera ≤ 0,2 |

Lo que **no** existe en la biblioteca (3 292 clips) y habría que crear o aceptar un reemplazo: caminar herido «rengueando» **hacia los costados** (sólo hay adelante, atrás y giros),
paso táctico lento **diagonal**, y arrastrarse herido de costado. Los espejos (`mirror_of`) resuelven las simetrías (`lab_step_*`, `sneak_*`, `lab_corner_*`).

## 4. Tarea para el modelo potente (en este orden)
1. **Verificar visualmente** en el laboratorio (`start_anim_lab`, o `tests/anim_lab_shot.gd` con `xvfb-run`) cada clip candidato de §3 y de `datos/clasificacion_auto.md`; corregir el
   grupo/etiqueta si el dato y la vista no coinciden. Regenerar el espejo de la derecha de `lab_step_right`→`lab_step_left` etc. con `mirror_of` si conviene uno solo.
2. **Marchas en `c90_actor.gd` (`_loco_anim`, `_sector`)**: SIGILO = paso táctico lento (usar `lab_rifle_crouch_*` + `_izq` + `lab_step_*`, y decidir si el paso es **continuo** o **paso y espera**
   según la velocidad del joystick); descartar `sneak_f` (ninja encorvado) como sigilo por defecto; AGACHADO sólo con el botón de agacharse (`cwalk_*`), y **arrodillado fijo** cuando está agachado y quieto.
3. **Heridos:** estado «herido» por vida baja → locomoción `injured_*` / `lab_inj_*` (más lenta, con renguera); estado «caído pero vivo» (`lab_d_knocked_down`, `lab_d_falling_down`, `lab_crawl*`).
   Decidir qué hace el jugador herido hacia los costados (no hay clip: usar espejo/diagonal o limitar velocidad).
4. **Muertes por zona de impacto y por los últimos impactos:** hoy el actor sólo usa `death_head`, `death_fall_back`, `death_fall_fwd`, `death_chest`. Hay 44 muertes/derribos en el laboratorio
   agrupados por pose final. Diseñar una tabla `zona (cabeza/torso/piernas/hombro) × dirección del impacto × movimiento (quieto/caminando/corriendo/agachado) → clip`, con los **últimos impactos**
   modificando la caída (p. ej. cabeza = `death_head`/`lab_d_*_head`; torso desde atrás = `lab_d_back_head`/`lab_d_fwd_02`; piernas = `lab_d_liver`/`lab_d_walking`; ráfaga = `lab_d_flying_back`).
   Necesita que `c90_shots.gd` registre la zona/dirección del impacto por NPC (hoy sólo daño total).
5. **Reacción a ráfagas** de los NPC (agacharse, `lab_d_shoulder`/hit reactions) y **rayo X desde arriba** (ver `PENDIENTES_C90_MODELO_POTENTE.md`).
6. Regenerar `player_anims.res` con `MIXAMO_DIR=/home/user/mixamo-respaldo tools/anim_builder/build.sh`; correr `tools/run_tests.sh`; confirmar `python3 tools/closure.py --sig` = `901f5e9f60278d9f`
   (no tocar el script `Actor` congelado: todo va en `c90_actor.gd` / paquete de código). **No empujar a `main` sin permiso del dueño.**

## 5. Reglas que siguen vigentes
* Lo medido en el contenedor no es lo medido en el Z2356: no afirmar fluidez ni aspecto en el teléfono sin que el dueño lo confirme.
* Mapas prerenderizados: nada de efectos de Godot (luces, sombras, niebla, PBR).
* No gastar créditos de Tripo3D/ElevenLabs; no escribir claves en el repo.

---

# 6. Modelo de movimiento de un operador táctico (pedido del dueño, 14/12/2026) — para el modelo potente

## 6.1 Lo que pidió el dueño, tal cual lo entiendo
El personaje y los NPC deben moverse **como operadores tácticos** y **todo clip que no sea táctico se corrige, se reemplaza o se descarta** (no se mete algo sólo porque existe).
Hay **dos formas de desplazarse** y **tres de estar quieto**:

| Postura | Desplazamiento | Quieto |
|---|---|---|
| **Erguido** | (a) **táctico lento, un paso a la vez, suave**; (b) avanzar con el **torso inclinado** (Q/E o botones ◀ INCLINAR ▶: sólo el torso, el cuerpo no se corre; gradual, queda donde se lo deja); (c) más rápido según la inclinación del joystick (táctico → trote → corre). La velocidad la manda el joystick. | de pie apuntando / bajo (arma abajo) |
| **Agachado** (la cadera baja; sirve para ocultarse tras objetos y salir de la vista del enemigo, no para ser sigiloso) | tiene sus propias formas (adelante, atrás, costados, diagonales) | agachado / arrodillado fijo |
| **Tendido** | ¿hay para avanzar boca abajo? **Sí** (ver 6.3) | acostado con el rifle |

## 6.2 Cosas que el dueño pidió revisar y qué hay en la biblioteca (3 292 clips en `mixamo-respaldo`)
Todas las ids `lab_t_*` ya están en el laboratorio (grupo «ARMA Y POSTURAS», animación libre sin IK de brazos para ver el clip puro). Medidas en `tools/anim_analisis/datos/analisis_clips.json`.

| Necesidad | Clips encontrados (ruta en `mixamo-respaldo/animaciones/armas_shooter/` salvo que se indique) | Observación |
|---|---|---|
| **Sacar el arma** (de la espalda / hombro / costado) | `Grab_Rifle_From_Back` (2,9 s), `Grab_Rifle_From_Behind_Shoulder` (3,5 s), `Grab_Rifle_From_The_Side` (2,5 s), `Rifle_Pull_Out` (2,0 s), `Drawing_Gun` (pistola, espalda baja) | lentos (2–3,5 s): para uso táctico conviene acortarlos (velocidad 1,3–1,6×) o recortar el inicio |
| **Guardar el arma** | `Put_Back_Rifle`, `Put_Back_Rifle_2`, `Put_Back_Rifle_Behind_Shoulder`, `Rifle_Put_Away`, `Grab_And_Put_Back_Rifle`, `Grab_Rifle_And_Put_Back`, `Grab_Rifle_From_The_Side_And_Put_Back` | ídem |
| **Bajar / subir el arma** (apuntar ↔ «low ready») | `Rifle_Aim_To_Down`, `Rifle_Down_To_Aim` (rápidos: 1,5 s / 0,9 s) | útiles para entrar a un cuarto con el arma baja y subirla al ver un blanco |
| **Cambiar el fusil de hombro** | **No existe** ningún clip (se buscó por nombre y descripción en las 3 292) | **hay que crearlo**: ver 6.4 |
| **Paso lateral con rifle alzado** (izq./der.) | `Rifle_Side_Step` (−85°, 0,25 m/s) y `Rifle_Side_Step_2` (+91°) | pareja izquierda/derecha lista (ya nombrados `lab_t_side_l/r`); cadera 0,96 (erguido) |
| **Arrodillarse / tenderse con rifle** | `Rifle_Stand_To_Kneel`, `Rifle_Kneel_To_Stand`, `Rifle_Aim_To_Kneel`, `Rifle_Kneel_To_Aim`, `Rifle_Kneel_To_Prone`, `Rifle_Prone_To_Kneel`, `animaciones/otras/Crouch_To_Prone`, `Prone_To_Crouch_Transition` | transiciones completas de postura |
| **Avanzar tendido** | `animaciones/caminar_correr/Prone_Forward` (+`_Stop`), `Moving_Backward_In_Prone_Position`, `Crawl_Backwards_In_Prone`, `Low_Crawl`, `Crawling`, `Crawl_Forward`; giros `Prone_Left/Right_Turn(_2)`; quieto `animaciones/idle_parado/Prone_Idle`; disparar `Prone_Firing_Rifle(_2)`, recargar `Prone_Reloading` | adelante y atrás hay; **no hay arrastre lateral** (usar giro + avance) |
| **Cubierta / asomarse** | `Standing_Cover_To_Cover`, `Crouch_Cover_To_Cover`, `Stand_Cover_To_Look`, `Cover_To_Stand(_2)`, `Emerging`, `Left/Right_Cover_Sneak_W_Rifle`, `Femme_Peek_Around_Corner`, `Female_Peek_And_Aim` | `Stand_Cover_To_Look` y los peek son con pistola o sin arma al frente: revisar si sirven con fusil |
| **Giros con rifle (parado y agachado)** | `Rifle_Turn`..`_8`, `Rifle_Crouch_Turn`..`_8`, `crouching_turn_90_left/right` | para girar en el lugar sin patinar |
| **Recargar caminando / quieto** | `Reload_3` (camina), `Reload_2` (corre), `Reloading`, `Reload` (arrodillado), `Prone_Reloading` | |
| **Abrir puerta / patearla** | `animaciones/interaccion/Open_Door_Outwards`, `Opening_Door_Inwards`, `armas_shooter/Rifle_Turn_And_Kick` | CQB |
| **Inclinarse con el torso (Q/E)** | **no hay clip** apto con fusil (`animaciones/otras/Leaning*` es apoyarse en la pared). Hoy es procedural (`ik.spine_roll`/`head_roll` en `c90_actor.gd`) | mantener procedural; mejorarlo con IK en lugar de clip |

## 6.3 Reglas de verificación para el modelo potente (obligatorias)
1. **Corroborar cada clip en el juego, no en el nombre ni en mis números.** Para cada clip que vaya a usar: reproducirlo en el laboratorio con el fusil en la mano, mirarlo desde arriba, costado, frente y espalda
   (`tests/anim_lab_shot.gd` saca capturas), y decidir: ¿es de operador táctico (fusil siempre alzado y pegado al hombro, cañón cubriendo la dirección de avance, paso corto, pies sin cruzar, silueta controlada)?
   Si no lo es: **corregirlo** (velocidad, recorte, espejo, mezcla con apuntado por IK) **o descartarlo**. Nada de clips «de acción de película» (saltitos, piruetas, boxeo, arco, antorcha) en la locomoción.
2. **El fusil no puede atravesar la espalda ni el hombro** en ninguna animación (se ve en las capturas de `lab_t_prone_idle`, donde el cañón entra en el torso). Revisar cada clip con el arma
   (a la mano, al hombro, a la espalda), medir la distancia del arma a los huesos del torso y corregir con: offset del agarre, rotación de la correa/arma, o cambiar de lugar el arma durante el clip.
3. **Los clips «sacar/guardar» necesitan que el arma cambie de dueño** (hueso de la mano ↔ hueso de la espalda `Spine2`/`Spine1` con correa) en el fotograma correcto. Hoy `CharacterModel`/`c90_actor` dejan el arma
   siempre en la mano: hay que agregar un «anclaje de arma» con tres posiciones (mano, espalda, hombro) y llamarlo desde marcadores en el clip. Ver cómo se monta el arma en `c90_actor.gd` y `systems/actor/` (el
   script `Actor` está congelado: todo en `c90_actor.gd` o en un nodo auxiliar).
4. **Crear lo que falte:** sacar/guardar el arma con el recorrido correcto y **cambio de hombro** (el fusil pasa de un hombro al otro para usar la cobertura del lado contrario, por ejemplo en una esquina). Se hace
   con IK de brazos + una curva de la posición de la culata (hoy hay IK en `arm_ik.gd`, con `spine_roll`, `head_roll`, `enabled_arms`): el arma sube un poco, la culata cambia del hombro derecho al izquierdo, el torso gira ~20° y
   vuelve. Verificar que en ningún cuadro el arma atraviese el cuerpo.
5. **Regla de la ronda:** no se sube a `main` sin permiso del dueño; lo medido en el contenedor no es lo medido en el Z2356.

## 6.4 Cómo entender lo táctico antes de implementarlo (investigación pedida por el dueño)
Buscar manuales y material público sobre estos temas y escribir las reglas en `docs/` **citando la fuente** (no inventar):
* **Corte de pastel (slicing the pie / «pieing»)**: despejar una esquina o puerta abriendo el ángulo de visión de a poco, manteniendo la distancia y con el cañón siempre cubriendo lo que se ve; el cuerpo queda detrás de la cobertura y sólo el torso/cabeza avanzan.
  Palabras para buscar: `slicing the pie CQB`, `limited penetration`, `fatal funnel`, `button hook`, `cross-over / switch shoulders room clearing`, `high ready low ready`, `muzzle awareness`, `stack entry`.
* **CQB / entrada a cuartos**: formación (stack), esquinas, «fatal funnel», cobertura de sectores, desplazamiento en cuarto (paso táctico, «heel-toe», pies bajo la cadera), cambio de hombro para tirar desde la esquina contraria sin exponer el cuerpo, recarga detrás de cobertura, transiciones arma larga → pistola.
  Fuentes típicas: manuales de infantería de Estados Unidos (p. ej. FM 3-21.8 «The Infantry Rifle Platoon and Squad», FM 3-06.11, ATP 3-21.8, **FM 3-22.9 «Rifle Marksmanship»**) y manuales civiles de CQB; verificar siempre la edición y no copiar texto completo, resumirlo.
* Con eso: decidir **qué clips encajan** y **qué comportamientos faltan** (cambio de hombro, corte de pastel con inclinación gradual, bajar el arma al cruzar una puerta, sacar el arma), y registrar en el documento las reglas elegidas.

## 6.5 Estado y entregables de este traspaso
* Hecho: inventario con datos medidos (§6.2); 29 clips nuevos de arma/posturas en el laboratorio (`lab_t_*`, ahora 196 clips en `player_anims.res`); espejo (`mirror_of`) disponible para crear pares izquierda/derecha.
* **No hecho (tarea del modelo potente):** corroborar cada clip en el juego, anclaje de arma (mano/espalda/hombro), animaciones propias de sacar/guardar y cambiar de hombro, integración de las marchas/posturas en `c90_actor.gd`,
  heridos/caídos, muertes por impacto, y el documento de reglas CQB con fuentes.

---

# 7. Animaciones de recarga y de manejo de armas (pedido del dueño, 14/12/2026)

El dueño pidió **todas** las recargas (pistola, fusil, subfusil, escopeta) y que el modelo potente las analice y las aplique. Estado real de la biblioteca (buscado por nombre, descripción en inglés y revisando los
`.glb` extra y el pack «shooter realista»):

| Clase de arma (en `data/weapons.json`) | Armas | Tiempo de recarga (`reload`) | Clip de recarga disponible |
|---|---|---|---|
| fusil (`rifle`) | 25 | ~2,1 s (cqbm4) | **Sí**, 6 clips de fusil (ver abajo) |
| subfusil (`smg`) | 12 | ~2,0 s (mp7) | **No hay propio** → usar los de fusil (mismo agarre de dos manos, cargador por debajo) |
| pistola (`pistol`; 15 con `hold: pistol`, 2 con `hold: rifle`) | 17 | ~1,7 s (m1911) | **Sólo `Pistol_Reload` dentro de `packs_extra_glb/pack_animaciones_personas.glb`** (esqueleto distinto, no Mixamo: hay que retargetearlo) |
| escopeta (`shotgun`) | 8 | ~2,4 s | **No hay** (ni recarga cartucho por cartucho ni bombeo/«rack») → hay que **crearla** |
| francotirador (`sniper`) | 6 | ~3,3 s | **No hay** (ni cerrojo): crear o usar la de fusil con cerrojo procedural |
| DMR (`dmr`) | 3 | ~2,8 s | los de fusil |

## 7.1 Clips de recarga de fusil encontrados (ya en el laboratorio, grupo «RECARGA Y ARMAS»)
| id | Origen | Duración | Situación |
|---|---|---|---|
| `lab_t_reload_stand` | `packs/Basic_Shooter_Pack/reloading.fbx` (igual en `Slim_Shooter_Pack`) | 3,3–6,4 s | de pie quieto |
| `lab_t_reload_crouch` | `animaciones/armas_shooter/Reload.fbx` | 6,8 s | agachado |
| `lab_t_reload_walk` | `Reload_3.fbx` | 6,7 s | **caminando** (el cuerpo sigue avanzando) |
| `lab_t_reload_walking` | `Reloading.fbx` | 3,6 s | caminando (otra) |
| `lab_t_reload_run` | `Reload_2.fbx` | 3,7 s | corriendo |
| `lab_t_reload_prone` | `Prone_Reloading.fbx` | 6,3 s | tendido |
También sirven para el manejo de armas: `lab_t_grab_ammo` (`Grabbing_Ammo`), `lab_t_draw_gun` (`Drawing_Gun`, pistola de la espalda baja), `lab_t_pistol_aim_holster` (`Pistol_Aim`), y los de sacar/guardar fusil de la sección 6.

## 7.2 Lo que falta y cómo resolverlo (tarea del modelo potente)
1. **Ajustar la duración al arma:** los clips duran 3,3–6,8 s y las armas del juego recargan en 1,7–3,3 s (`reload` en `data/weapons.json`, `reload_t` en `systems/weapons/firearm.gd`).
   Escalar la velocidad del clip a `duración_clip / reload_del_arma`, **recortando** el inicio y el final inútiles (el cargador sale y entra en un tramo corto del clip) en vez de acelerar todo.
2. **Sincronizar con el sonido** (`reload_rifle`, `reload_pistol` en `Firearm`): marcar en cada clip el cuadro «sale el cargador» y «entra el cargador» y disparar el sonido ahí. Hoy el sonido es un solo archivo.
3. **Cargador visible:** que la mano izquierda lleve un cargador (malla simple) desde el chaleco hasta el arma, y que el cargador viejo caiga. Sin eso la recarga parece un gesto vacío.
4. **Pistola:** retargetear `Pistol_Reload` del GLB al esqueleto Mixamo (el repositorio ya retargetea con `CharacterModel` + `ref_skeleton.json`), o crear una con IK (mano débil lleva el cargador al arma, saca y mete).
5. **Escopeta y francotirador:** crear con IK de brazos: escopeta = cartucho por cartucho (mano débil al portal de carga, repetir `mag` veces o hasta lleno) y bombeo; francotirador = cerrojo (mano de apoyo sube, tira atrás y adelante).
   Se pueden tomar de modelo `Gunplay` (`animaciones/armas_shooter/Gunplay.fbx`, escopeta Remington) para la pose de sostén.
6. **Recargar en cada postura:** erguido quieto, caminando, corriendo, agachado y tendido tienen clip; **agachado en movimiento** y **tras cubierta lateral** no: reutilizar el de agachado quieto y bloquear el avance.
7. **Verificar** cada recarga en el laboratorio con el arma real en la mano (que el arma no atraviese el cuerpo, que la mano llegue al cargador), y que el actor mantenga `w.reloading` para no apuntar durante la animación
   (ya hay `aiming := ... and not w.reloading` en `c90_actor.gd`).
