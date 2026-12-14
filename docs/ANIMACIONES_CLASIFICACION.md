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
