# Auditoría y limpieza (22/12/2026)

Pedido del dueño: «auditá el juego, limpiá lo que no va, borrá C90 y la Hacienda; el punto de partida es el laboratorio; quiero saber
cuántos MB ocupa cada cosa y tu propuesta de limpieza».

## 1. Cuánto baja el teléfono (medido)
Tamaños de los paquetes **publicados** (manifiesto del Release v345, antes de esta limpieza) y desglose por dentro (exportando el paquete
«personajes» en el contenedor y leyendo cada archivo).

| Paquete | Antes | Después | Qué tiene |
|---|---:|---:|---|
| APK | 27,6 MB | 27,6 MB | motor + arranque (no cambia: misma firma `6310e8cac8b95aea`) |
| personajes | 292,0 MB | 292,0 MB | armas, anatomía, personajes, animaciones, sonidos (detalle abajo) |
| laboratorio_prerender | 202,5 MB | 202,5 MB | el mapa LAB-02: 89 zonas horneadas en Blender (atlas ETC2 + mallados) |
| **c90_prerender** | **337,9 MB** | **borrado** | mapa C90 (mosaicos + horneado de día + emergencia roja) |
| **hacienda_prerender** | **295,3 MB** | **borrado** | mapa Hacienda nocturna |
| mapa_torre_alfa | 2,2 MB | 2,2 MB | equipo puesto (mochila, casco, chaleco) y texturas de cajas/peligro: el nombre es viejo, el contenido se usa |
| codigo | 2,2 MB | ≈ 1,7 MB | todo el código y los datos |
| **Total instalación nueva** | **1.160 MB** | **≈ 526 MB** | **−634 MB** |

En un teléfono que ya los tenía bajados, el código nuevo **borra del teléfono** `c90_prerender.pck` y `hacienda_prerender.pck` (y partes a
medio bajar) al abrir el menú (`scenes/main.gd → _borrar_paquetes_viejos`; el cargador de la APK no borra nunca nada). El espacio se libera del todo
al cerrar el juego esa vez. Verificado en el contenedor con una carpeta de contenido simulada. **No probado en el Z2356.**

### Por dentro del paquete «personajes» (292 MB)
| Parte | MB | Detalle |
|---|---:|---|
| **Armas** | **139,5** | 71 armas. Texturas: color 88,1 (44 largas a 1536 px, 27 cortas a 1024) · normales 35,5 (1024 / 512) · ORM 8,9 · mallas 7,0 |
| **Anatomía (rayos X)** | **113,6** | 6 copias de la anatomía v3, una ajustada a cada personaje: 18,9 MB cada una |
| Personajes | 12,5 | 6 personajes (malla + guante + texturas) |
| Animaciones | 9,5 | 232 clips; 226 se usan (6 sin uso: 3 % de las claves) |
| Sonidos | 5,4 | efectos, ambientes, voces de radio |
| Objetos 3D | 5,2 | 32 objetos «en línea» (cajas, barriles, estantes) para objetos rompibles |
| Munición | 4,0 | cartuchos, vainas, balas |
| Íconos | 2,0 | íconos de armas e ítems |

## 2. Lo que se borró en esta ronda (hecho)
* **Mapa C90:** `assets/c90/` (99 MB en el repo), `data/maps/c90.json`, sus mosaicos/horneados, menú «C90 · CQB CENITAL», herramientas `tools/c90/`.
* **Hacienda:** `assets/hacienda/` (34 MB), `data/maps/hacienda.json`, `systems/map/hacienda_map.gd`, `hacienda_luz.gd` (red de luz),
  `systems/interaction/hacienda_door.gd` (puertas vivas), `systems/map/c90_haces.gd` (haces de luz), herramientas `tools/hacienda/`, menú «HACIENDA».
* **Base de mapas** `systems/map/c90_map.gd`: quedó sólo lo que usa el laboratorio (de 334 a ~95 líneas: sin mosaicos de C90, sin puertas vivas,
  sin red de luz). `c90_game.gd` arranca por defecto en el laboratorio; opciones `haces` y `ambiente` fuera.
* **Menú:** botón grande «JUGAR · LABORATORIO LAB-02»; «PARTIDAS EN LÍNEA · próximamente». Argumento `--laboratorio`.
* **Compilación:** fuera los paquetes C90 y Hacienda y dos configuraciones muertas de Alfa Full (`export_presets.cfg`, `build.yml`).
* **Pruebas:** 13 pruebas de imagen de C90/Hacienda borradas; `mira_shots` y `killcam_shots` pasan al laboratorio; la suite (`tools/run_tests.sh`)
  ahora prueba la partida en el laboratorio (`mapa`, `mirar`, `balistica` adaptadas): **20 pruebas, 0 fallas, 0 SCRIPT ERROR**; cliente liviano OK.
* Documentos `MAPA_C90.md`, `MAPA_HACIENDA.md`, `PENDIENTES_C90_MODELO_POTENTE.md` borrados (siguen en el historial de git).

## 3. Propuesta de limpieza (NO hecha: espera el OK del dueño)
Ordenada por lo que más ahorra. «Paquete» = lo que baja el teléfono.

| # | Qué | Ahorro | Costo / riesgo |
|---|---|---:|---|
| P1 | ~~**Anatomía compartida:**~~ **HECHO de otra forma (0.91): el dueño decidió sacar la anatomía del juego (−113,6 MB).** Antes: una sola anatomía v3 para los 6 personajes (hoy hay 6 copias de 19 MB), ajustada en el momento al esqueleto de cada uno | **≈ −95 MB** | Hay que comprobar con fotos de rayos X que órganos y huesos siguen dentro del cuerpo en los 6. Regla vigente del dueño: «la calidad de la anatomía nunca se baja»: esto no baja calidad, cambia cómo se ajusta. |
| P2 | **Normales de las armas largas a 512 px** (hoy 1024; el color queda igual) | ≈ −22 MB | En 1.ª persona el relieve fino se suaviza un poco; con fotos lado a lado se decide. |
| P3 | Color de las armas largas a 1024 px (hoy 1536) | ≈ −38 MB | Se nota de cerca en 1.ª persona. **No lo recomiendo** salvo que haga falta espacio. |
| P4 | Laboratorio a ~50 px/m (hoy 70) | ≈ −90 a −100 MB | Paredes un poco menos nítidas. **No lo recomiendo** ahora; primero medir memoria y FPS en el Z2356. |
| P5 | Objetos 3D «en línea» (32 cajas/barriles/estantes) si el laboratorio no tiene objetos rompibles | −5 MB | Hay que confirmar que ningún modo futuro los usa. |
| P6 | Código de la cámara **cenital** (el laboratorio sólo usa 1.ª/3.ª persona): parte de `c90_camera`, `c90_niebla` (visión desde arriba, ~300 líneas), opciones de altura/inclinación/giro | ~0 MB (código) | Limpieza de ~600 líneas; sin APK nueva. |
| P7 | 5 scripts con `class_name` sin uso (`BoxBatcher`, `NameGen`, `NetMesh`, `NoiseOverlay`, `ResultScreen`) | ~0 MB | Cambian la firma de la APK: **hay que reinstalar la APK**. Conviene juntarlo con la próxima APK obligatoria. |
| P8 | Renombrar los scripts `c90_*` (son el motor del laboratorio, no un mapa) y el paquete «mapa_torre_alfa» → «equipo» | 0 | Sólo orden; el paquete renombrado se vuelve a bajar (2,2 MB). |
| P9 | Documentos viejos de mapas y modos retirados (Torre Alfa, Alfa Full, campaña, práctica, trailer…): pasar a `docs/archivo/` y reescribir `README.md` y `GUIA_PARA_OTRO_CHAT.md` desde cero con el estado real | 0 (no van al juego) | Ninguno. Recomendado. |
| P10 | Herramientas viejas que no van al juego: `tools/anatomy` y `tools/anatomy_v2` (versiones de anatomía retiradas), `tools/trailer`, `tools/menu_scene`, `tools/art` (árboles de la campaña), `tools/ref/operator.fbx` (13 MB, mano de referencia de Black Veil, ya usada) | 0 en el juego; −14 MB en el repo | Siguen en el historial de git. |

**Mi recomendación:** P9 y P10 ya (no tocan el juego), P1 y P2 con fotos de comparación antes de aplicar (juntas ≈ −117 MB: el paquete
«personajes» pasaría de 292 a ~175 MB), P6 cuando se toque la cámara, P7 con la próxima APK. P3 y P4 sólo si hace falta más espacio.

## 4. Fuera del juego (sólo el repositorio / contenedor)
* Historial de git: 1,4 GB (binarios viejos de mapas y modelos). Achicarlo exige reescribir el historial: **no se propone** (rompe copias y Releases).
* `fotos_hacienda/` (1,1 GB) y `_orig/` (25 MB) existen sólo en el contenedor (ignorados por git): no se publican.

## 5. Segunda ronda (0.91, mismo día)
* **Anatomía fuera del juego** (pedido del dueño): −113,6 MB del paquete «personajes» (292 → ~178 MB). Instalación nueva ≈ 412 MB.
* **1.ª persona y cámara cenital fuera:** `c90_niebla.gd`, `c90_personaje_1p.gdshader`, el arma de 1.ª persona de `c90_actor` (~170 líneas), `view_cam/view_fix` del IK, pruebas `fp_arma` y `mira_shots`, 11 opciones viejas de `c90_options`.
* Sigue pendiente de OK: P2 (normales de armas), P5–P10.
