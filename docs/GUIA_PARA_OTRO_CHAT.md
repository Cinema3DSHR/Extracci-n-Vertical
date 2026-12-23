# Guía para un chat nuevo (estado al 05/12/2026)

> **22/12/2026 (0.91) — sólo 3.ª persona con cámara táctica, muerte pesada sin cámara lenta, sin anatomía ni rayos X.** Desde 0.93 (23/12) la muerte es de trapo, con física (`systems/actor/c90_trapo.gd`). Lo que se diga abajo de rayos X, anatomía, cámara lenta o 1.ª persona es historia.
> **22/12/2026 — único mapa: el laboratorio LAB-02.** C90 y la Hacienda se borraron (código, datos, imágenes, herramientas y pruebas). Tamaños de cada parte y propuesta de limpieza: `docs/AUDITORIA_LIMPIEZA.md`. Lo que sigue puede describir estados anteriores.

> **17/12/2026 — mapas de costado retirados.** Torre Alfa, Abismo Vertical, Alfa Full, Historia (francotirador), Práctica y los modos «sin red» se eliminaron: el juego pasa a mapas cenitales prerenderizados (C90 como ejemplo, Hacienda como mapa definitivo). Lo que sigue describe el estado anterior en esos puntos; ver `docs/CHANGELOG.md` 0.64.


Leer en este orden: **esta guía** → `README.md` (estado) → `docs/ARQUITECTURA.md` (sistemas y números fijos) → `docs/PENDIENTES.md` (lo que falta) → `docs/CHANGELOG.md` (lo último). Hablar con el dueño en **español rioplatense**, claro y sin tecnicismos de más.

## 1. Qué es el juego hoy
Shooter táctico de extracción 2.5D para Android (Godot 4.7.2, GDScript, GL Compatibility, Jolt a 60 Hz). Edificios industriales vistos de costado; plano de juego z = 0 (X horizontal, Y arriba). Mapas: **Torre Alfa** (5 pisos + azotea, 26 sectores) y **Abismo Vertical** (subterráneo, 8 pisos): **los dos están reservados para el online**. Modo práctica con maniquí. Sin red todavía.

**Publicado (rama `main`, APK en el Release v177):** puntería corregida, formas de los rayos X, una sola anatomía, cierre del juego sin abortar.
**Sólo en la rama `ccr-8c5f228f-ssghme` (NO publicado, sin APK):** una sola anatomía v3 + limpieza de archivos, ajustes de rendimiento del rayos X, alcance máximo de la bala (2×), precalentado de shaders, y toda la documentación nueva.

**Ciclo de juego (0.37, rama de la sesión):** nivel/XP, destreza que mueve a los rivales, contratos diarios, PARTIDA RÁPIDA, TIENDA con ofertas/vender/premium, resumen con JUGAR OTRA, HISTORIA reservada: `docs/ECONOMIA_Y_PROGRESION.md`.
**HISTORIA cap. 1 jugable (0.38):** francotirador en la mira guiando a Lobo, bala en cámara lenta en cada impacto, trampas, radio en español neutro (el dueño NO quiere acento argentino en las voces): `docs/CAMPANA_CAP1.md`, código en `systems/campaign/`.
**Francotirador realista (0.39):** balística a 300 m (caída, viento, torreta), penetración en cadena con bala deformada por hueso/madera, onda de choque de Mach en la toma, mira con regla de aumento y retícula en mil, patio de carga con árboles papercraft (el dueño pidió líneas visibles, colores sólidos vivos, nada «básico», nada de autos).

## 1b. Estado al 05/12 (lo más nuevo; manda sobre lo de arriba si hay diferencias)
* **14/12 · Auditoría de poses (0.51):** `docs/AUDITORIA_POSES.md`. Antes de tocar un clip o un procedimiento del operador, correr el auditor (`tests/anim_audit.tscn`, de a un caso con filtro) y mirar las capturas (`tests/anim_audit_shot.tscn`). Regla del dueño: se apunta sólo si la animación lo permite; si no, el fusil va primero a la espalda (`c90_anim_set.ARMA`). El esqueleto del operador está girado 90° (eje lateral Z): no usar ejes fijos del esqueleto para los polos del codo.
* **14/12 · Operador táctico (0.50):** animaciones conectadas en C90. Qué hace cada una y dónde: `docs/ANIMACIONES_OPERADOR.md` (se genera desde `systems/actor/c90_anim_set.gd`); reglas CQB: `docs/CQB_REGLAS.md`. Código nuevo SIN class_name (paquete): `c90_arm_ik.gd` (cambio de hombro, modo títere), `c90_moves.gd` (recargas, sacar/guardar, puerta, mochila), `c90_door.gd`. No tocar los scripts congelados (`python3 tools/closure.py --sig` = `901f5e9f60278d9f`). Pendiente: render de C90 sin hojas de puerta para usar puertas vivas; clip de víctima para el estrangulamiento; probar en el teléfono.
* **Todo el francotirador realista (0.39) y el arreglo de la pantalla negra (0.39.1) ya están en `main`; última APK probada: v224.** La pantalla negra después de bajar los recursos era un error de compilación en `systems/ui/campaign_screen.gd` (variable `n` repetida); ahora una prueba (`scripts` en `tests/run_tests.gd`) compila todos los scripts y falla si alguno no carga.
* Las pruebas `campana` y `bots` del CI son sensibles al tiempo: esperan por reloj real (20 s), no por cuadros.
* **Rayos X para otros juegos:** `docs/RAYOS_X_PARA_OTRO_JUEGO.md` (qué es, capturas en `docs/rayos_x/`) y `docs/GUIA_RAYOS_X_PARA_OTRO_CHAT.md` (guía paso a paso, errores típicos como el círculo feo).
* **Este sistema (anatomía, heridas, sangre, desmembramiento, rayos X) ya se portó a Operación Nexus** (rama `ccr-fba2b8a3-t0r1x4`, módulo `game/gore/`, detalle en `docs/GORE_RAYOS_X.md` de ese repo). Es una COPIA: si cambiás `systems/anatomy/`, `systems/actor/injuries.gd`, `dismember.gd` o `systems/fx/blood.gd`, avisá al dueño que Nexus no se actualiza solo. Nexus es 3D de verdad (`GoreCfg.plane_2d = false`); acá sigue siendo 2.5D.
* La tarea «una sola anatomía base + parámetros por personaje» quedó **para el chat de Nexus** (`docs/PENDIENTE_ANATOMIA_UNICA.md` en ese repo). Este chat y este repo no la hacen.
* Regla: este chat se ocupa sólo de Extracción Vertical; no editar Operación Nexus desde acá salvo que el dueño lo pida.

## 2. Método de trabajo (obligatorio)
1. Leer los documentos de arriba **antes** de tocar código. Cambio mínimo en el sistema que corresponde; balance en `data/*.json` o constantes de cada clase.
2. **Probar de verdad:** `tools/run_tests.sh` (20 pruebas, debe terminar con 0 fallas y sin `SCRIPT ERROR`). Imágenes: `xvfb-run -a godot --path . --rendering-driver opengl3 tests/shots.tscn -- <carpeta> [escenario]`; rayos X: `tests/anatomia_shots.tscn -- <carpeta> v3` (con `XSHAPE=0|1` para la forma); puntería: `tests/punteria_quieto.tscn`; analizador: `tests/anatomia_rendimiento.tscn`. **Nunca inventar resultados**: si algo no se pudo medir (por ejemplo el teléfono), decirlo.
3. Una prueba nueva debe **fallar sin el arreglo** (comprobarlo, como se hizo con el alcance de la bala).
4. Actualizar la documentación del sistema tocado y `docs/CHANGELOG.md` en el mismo cambio.
5. Reglas del proyecto (`CLAUDE.md`): plano z = 0; `Actor.aim_dir` nunca lo cambia el movimiento; no destruir estructura (losas, paredes); efectos siempre desde los grupos fijos de `Fx`.
6. **Publicación:** desarrollar en la rama indicada por la sesión. Subir a `main` publica APK + paquetes (`.github/workflows/build.yml`) y es una acción hacia afuera: **preguntar siempre antes**. Una subida a la rama sólo corre las pruebas (~2 min); los cambios de solo documentación no disparan nada; dos subidas seguidas cancelan la corrida anterior. Para ahorrar Actions: juntar varios cambios y subir a `main` sólo cuando haya una tanda lista para probar en el celu.
7. GitHub: sólo `gh api` (REST); no existe `gh pr`/`gh release list`. El link de la APK es `https://github.com/webmaletin-art/Extracci-n-Vertical/releases/download/v<N>/ExtraccionVertical.apk`.
8. Commits con las líneas de atribución que indique la sesión. No abrir PR salvo pedido.

## 3. Reglas de licencias, seguridad y recursos
* El **paquete de anatomía africano es comprado**: se puede usar en el juego, la página, los videos y educación; **no** se vende ni se presenta como propio. El repo es **PÚBLICO**: jamás subir los archivos originales ni intermedios (`fuentes_privadas/` está en `.gitignore`); al repo sólo van las mallas ya ajustadas a cada personaje (`assets/anatomy/fit_v3/*.scn`) y los scripts sin el modelo.
* **Tripo3D:** la clave sólo por credencial del proxy (nunca en chat ni repo); comprobar el costo antes de operaciones pagas; anotar cada gasto en `docs/tripo/ledger.jsonl` (quedan ~200 créditos).
* **ElevenLabs:** `tools/sfx/elevenlabs_sfx.py` anota cada gasto en `docs/audio/elevenlabs_ledger.jsonl`; la credencial la inyecta el proxy.
* No modificar `mixamo-respaldo` ni Operación Nexus (sólo leer recursos). Anotar procedencia en `docs/RECURSOS.md`. Ningún secreto en el repo.
* Los archivos de anatomía que se le pasan al dueño (GLB a color) son de uso propio y no van al repo.

## 4. Preferencias y decisiones del dueño (no re-litigar)
* **Calidad de anatomía: nunca se baja.** No reducir texturas ni geometría para ganar archivo; sólo si se mide que daña la fluidez y se le consulta.
* **Una sola anatomía: la v3** (hombre africano + corazón/cerebro/ojos de Tripo3D + vasos principales de Z-Anatomy; colores lisos por órgano, huesos rígidos con fracturas por fragmentos, sin sistema nervioso salvo cerebro y ojos). Z-Anatomy completa y la liviana de Tripo3D se borraron (siguen en el historial: ver `docs/ANATOMIA_V2.md` para recuperarlas y qué podría servir de ellas).
* **Rayos X:** ajuste «Forma de los rayos X»: *Corte estilo Sniper Elite* (ventana de siempre 25 % más chica, borde irregular) o *Círculo* (11 cm destello / 14 cm muerte). La **banda de 4 cm se descartó**. La ventana muestra anatomía real, sin filtros de color. Se dibuja sólo la zona, no todo el cuerpo.
* **Cámara lenta** sólo offline; **online no hay cámara lenta** pero sí rayos X en cada impacto y una cámara de muerte rápida con acercamiento.
* **Puntería:** el tiro va exactamente por la línea del cañón, con el error propio del arma que se abre al correr o con la mira sin asentar. Prohibido volver a poner un imán al centro del cuerpo.
* Bala: desaparece a 2× el alcance del arma.
* El dueño prueba en el celu; el informe del analizador (botón en el modo práctica) es su forma de pasar mediciones.
* No hacer cambios que no pidió; si algo es dudoso, proponer y esperar OK. Anotar las ideas en `docs/PENDIENTES.md`.

## 5. Estado técnico (resumen)
* **Anatomía:** `systems/anatomy/anatomy_body.gd` (`AnatomyBody`, nodo «Anatomia» por actor): grupos, `trace()` (triángulos finos con `TM_SCALE`; árboles de colisión armados en 2º plano con `WorkerThreadPool` y esperados al cerrar: `finish_threads`), `show_xray/show_killcam`, recorte por zona (`tight_cull`), fragmentos de hueso, shaders (`_wshader`, `_zshader`, `_ozshader`; `zone_d_rag` sólo para la ropa), precalentado (`_warm_shaders`), `skin_mode` (prueba). Daño por etiqueta: `data/anatomy_damage.json` + `systems/actor/injuries.gd`.
* **Rendimiento medido en el teléfono (Z2356, Mali-G57), v177:** la anatomía africana no traba en el primer disparo y anda a 55–61 FPS sin rayos X, pero con rayos X abiertos baja a 13–23 FPS (cuadro 33–50 ms vs 16). Hay un costo fijo de ~15 ms que se sospecha en el shader que abre la ropa. Detalle y ajustes hechos: `docs/RENDIMIENTO.md`. **Falta medir en el celu** los ajustes de la rama.
* **Balística:** `systems/weapons/ballistics.gd` (96 balas, vida 2,5 s, tope `MAX_RANGE_MULT`).
* **Visión de bots:** `systems/ai/bot_brain.gd` — un rayo del ojo al pecho; cajas (capa 8) bloquean vista, balas y láser. Análisis completo en `docs/ANALISIS_VISION_BALAS_ONLINE.md`.
* **Multijugador:** sólo diseño (`docs/MULTIJUGADOR.md`).

## 6. Pendientes (orden sugerido)
1. **Medir en el celu** (con la próxima APK) los ajustes de rendimiento del rayos X; si el costo fijo sigue, aislarlo con las filas «sin abrir la ropa / ropa sin contorno» del analizador y bajarlo sin perder calidad. Después: partir los grupos grandes (cráneo, costillas) para que el recorte por zona rinda; precalentar shaders ya hecho (confirmar).
2. **Cajas que ocultan y visión de bots:** subir cajas de cobertura a ~0,95–1,0 m y pasar la vista a 3 rayos (cabeza, pecho, pelvis). Cuidado: el trepado de cajas usa 0,35–1,3 m (`Actor.VAULT_*`); probarlo jugando antes. Vale para todos los modos (mismo mapa).
3. **Controles táctiles** (`docs/PENDIENTES.md`): tres esquemas elegibles en Ajustes: *Clásico* (actual), *Apuntado rápido* (joystick izquierdo = avanzar/retroceder + subir/bajar la mira; derecha: disparar, saltar, agacharse, interactuar; zona muerta vertical 15–20 %, mira absoluta ±70°, girar manteniendo hacia atrás ~0,4 s y/o botón de 180°) y *Versión 3 experimental* (joystick = mover, arriba salta, abajo agacha; botón rojo dispara; franja transparente arriba que apunta a izquierda/derecha y regula el ángulo). El dueño dirá «apuntado» cuando quiera retomarlo: analizar opciones y proponer antes de implementar.
4. **Modos de juego** (`docs/MODOS_DE_JUEGO.md`): campaña cooperativa «Guía de escuadra», Extracción 10–20 jugadores con bots de relleno, Deathmatch, Muerte por equipos, «La Presa» (localiza y destruye), «Conquista Vertical» (por pisos/bloques/habitaciones, un equipo sube y otro baja), ideas «Marea», «Caja negra», «Bomba de piso», «El ascensor», «Apagón», «Infiltración asimétrica». Orden: red mínima → Extracción → Deathmatch/TDM → Conquista → Presa/Caja negra → campaña.
5. **Online:** servidor autoritativo, visibilidad por rayos en el servidor (anti-wallhack), cámara de muerte online sin cámara lenta con rayos X en cada impacto (`docs/ANALISIS_VISION_BALAS_ONLINE.md`).
6. Viejos (`docs/PENDIENTES.md`): progresión y economía, Abismo (ajuste fino, puertas, armas ocultas), armería a 1600×720, rehacer escenas con armas nuevas, colores pálidos en detalles.

## 7. Nuevas mecánicas propuestas (todas sin implementar)
* **Muertes de oportunidad** en campaña (con rayos X de premio): cable del ascensor que cae y aplasta, tablero eléctrico (apagón), válvula de gas, barriles, contrapeso de grúa, lámpara colgante, extintor.
* **Órdenes al escuadrón** (marcar objetivo, esperar, avanzar, cubrir) y francotirador que marca enemigos.
* **Conquista por bloques** con reaparición en el bloque propio más cercano al frente.
* **Presa:** marca aleatoria con radar de círculo que se achica; la mata el cazador y pasa a ser la presa.
* **Cuerpo de bots por perfiles** para rellenar jugadores faltantes y guardias.

## 8. Dónde está cada cosa
`systems/{core,actor,anatomy,weapons,ai,map,destruction,interaction,fx,camera,ui,audio}` · datos en `data/*.json` · pruebas en `tests/` (suite en `tests/run_tests.gd`) · herramientas en `tools/` (anatomía v3: `tools/anatomy_v3/`, fuentes de Tripo3D: `tools/anatomy_v3/fuentes_tripo/`) · documentación en `docs/`.

## Alfa Full prerenderizado y cliente liviano (0.41) · notas del próximo mapa: `docs/PENDIENTES_PROXIMO_MAPA.md`
Léase `docs/CLIENTE_LIVIANO.md` y la sección «Versión PRERENDERIZADA» de `docs/MAPA_ALFA_FULL.md`. Scripts nuevos sin `class_name` (usar `preload`).
Publicar = subir a `main` (pedir permiso al dueño). Rendimiento en el teléfono: pendiente de medir.
