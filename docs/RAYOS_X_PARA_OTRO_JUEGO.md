# Rayos X estilo «Sniper Elite»: cómo funciona y cómo llevarlo a otro juego

Capturas (toma del impacto en la Historia, 3 momentos): `docs/rayos_x/01_inicio.png`, `02_media.png`, `03_final.png`.

## Qué se ve
1. La bala impacta → cámara lenta y la cámara se acerca de costado a la herida.
2. En el cuerpo se abre una **ventana irregular** (borde quemado y ensangrentado) por la que desaparecen la ropa y la piel.
3. Dentro de la ventana se ve la **anatomía real**: esqueleto, órganos, vasos, ojos y cerebro. El resto del cuerpo queda normal.
4. Los huesos que cruzó la bala **se fracturan** (fragmentos con astillas), y los órganos y vasos tocados quedan perforados, con los orificios visibles.
5. Opcional: se ve la **bala por dentro** avanzando lenta, desviándose en el hueso, aplastándose.

## Las 5 piezas (en este orden se arma)

### 1. Anatomía pegada al personaje (la parte más trabajosa)
* Modelo anatómico (aquí Z-Anatomy + corazón/cerebro/ojos de Tripo3D), reducido a ~120 grupos (huesos, órganos, vasos, nervios).
* **Se ajusta al personaje y se le copian los pesos de piel y el MISMO esqueleto**, así se anima igual que el personaje (correr, caer, agacharse). Script: `tools/anatomy/fit_anatomy.gd` → un `.scn` por personaje (`assets/anatomy/fit_v3/<id>.scn`).
* Cada malla trae metadatos (`label`, `system` = hueso/órgano/vaso/nervio, `bone`, `center_bind`, `radius`). Los huesos tienen **fragmentos precalculados** (`tools/anatomy/build_fragments.py`, `fracture_bones.py` en Blender) para romperlos de forma natural.
* Las mallas anatómicas están **ocultas** hasta que hacen falta.

### 2. Trazado de la bala por dentro (`AnatomyBody.trace`)
* La bala se recorre como rayo contra los **triángulos** de cada grupo (TriangleMesh con BVH, armado en un hilo al cargar la partida para que el primer disparo no se congele).
* Resultado: lista ordenada de lo que cruzó (hueso → fractura, músculo/órgano/vaso/nervio → perforación), con punto y dirección de entrada/salida. De ahí salen el daño, la hemorragia y el `bullet_path` que se usa para animar la bala.
* Si el hueso la desvía o la frena, el trazado cambia de dirección o termina (`Injuries.process`).

### 3. La ventana en la ropa (shader de piel, `_zshader`)
* Al personaje se le cambia `material_override` por un shader que **descarta (`discard`) los píxeles de ropa/piel cuyo punto del mundo cae a menos de `zone_r` de una herida** (hasta 4 heridas a la vez).
* El borde se oscurece y se pone rojo (`edge` con `smoothstep`) = el «borde quemado».
* La forma irregular sale de `zone_d_rag()`: la distancia se perturba con ruido (`zone_rag` 0 = círculo, 0.3 = irregular).
* También se descarta lo que queda **entre la cámara y la herida** (túnel), para que nada tape el daño.
* Un segundo pase (`_ozshader`) dibuja el contorno del personaje respetando la misma ventana.

### 4. La anatomía dentro de la ventana (shader de órganos, `_wshader`)
* Mismo recorte por zona: sólo se dibuja el hueso/órgano/vaso que cae dentro del círculo de la herida (`_refresh_visible` decide qué mallas se muestran: huesos enteros cerca, vasos, ojos, órganos principales; el cerebro sólo si el cráneo o el cerebro están heridos).
* Colores sólidos por sistema (hueso crema, órgano rojizo, vaso rojo/azul, etc.), poco costo para el celular. Los músculos se pueden dibujar en anillo con fibras procedurales (hoy desactivados).
* Los **orificios** de la bala se hacen en el mismo shader: arrays `w_pos[6]`, `w_dir[6]` (posición, dirección y tipo de herida) y `discard` dentro del cilindro de la bala, con un borde rojo (`rim`).
* Los huesos rotos reemplazan la malla entera por sus fragmentos (`frag_meshes`), que se separan con un pequeño impulso (`_spawn_gib`).

### 5. La toma (`BulletTime`)
* Al morir (o al impactar, en el modo francotirador) se llama `anat.show_killcam(main, radius)`; `main` = la herida que mató; la cámara se acerca de costado (`_dist0` 4,2 m → `_dist1` 2,8 m) y el tiempo baja con `TimeFx.slowmo(0.35, …)`.
* Viñeta oscura, subtítulo/radio, gotas de sangre en el piso por el orificio.
* La repetición de la bala por dentro (`bullet_replay`): con `bullet_path` se mueve un modelo de bala de punto en punto, girando, y `AnatomyBody.set_reveal(seq)` va mostrando las heridas **en el orden en que la bala las hizo**. Si venía deformada (atravesó a otro, hueso, madera) entra aplastada y dando vueltas.

## Qué llevarte a tu otro juego (checklist)
1. **Anatomía**: los `.scn` ya ajustados (o repetir `fit_anatomy.gd` con tu personaje: necesita el mismo esqueleto o una retopología de pesos).
2. **Scripts**: `systems/anatomy/anatomy_body.gd` (trazado, shaders, ventana, fragmentos), `systems/anatomy/bullet_time.gd` (la toma), `systems/actor/injuries.gd` (qué daño hace cada estructura; datos en `data/anatomy_damage.json`).
3. **Dependencias chicas**: `Settings` (xray, xray_shape), `TimeFx` (cámara lenta), `Blood` (sangre), `Sfx`, `Prof` (perfilado; se puede borrar). Si tu juego no los tiene, se reemplazan por stubs.
4. **Capas de render**: el personaje debe tener sus mallas marcadas con el meta `actor_mesh` (así `_apply_skin` sabe a cuáles ponerles el shader de ventana).
5. **Parámetros que más se tocan**: `SNIPER_SCALE` (tamaño de la ventana), `SNIPER_RAG` (irregularidad), `KILL_SECONDS` (duración), `TimeFx.slowmo(0.35)` (qué tan lenta), `Settings.xray_shape` (0 irregular · 1 círculo).
6. **Rendimiento** (importante en celular): precalentar los shaders una vez (`_warm_shaders`), no reescribir uniforms si nada cambió (`_last_sig`), armar los triángulos de trazado en un hilo y colores lisos sin texturas.
7. **Licencias**: Z-Anatomy es CC BY-SA 4.0 (hay que acreditarla; ver `assets/anatomy/CREDITOS.md`).

## Cómo sacar las capturas
`xvfb-run -a godot --path . --rendering-driver opengl3 tests/campana_shots.tscn -- <carpeta>` (tomas 08_toma_cuerpo_*) o, en modo práctica, `tests/replay_shots.tscn -- <carpeta> <zona>` (la bala por dentro).
