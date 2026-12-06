# Benchmark de rendimiento (M1)

Sistema de medición para saber **qué** optimizar y **si** una optimización sirvió. **No optimiza nada y no cambia el juego**: mide el juego real
(mapas, enemigos, anatomía, rayos X, efectos) con la calidad de siempre.

> **Estado de validación.** La prueba de humo (`tools/run_tests.sh benchmark`) comprueba la estructura (arranque, recolección, JSON completo,
> estado restaurado, comparador) **en la computadora**. **El rendimiento en el Z2356 (Mali-G57) NO está validado**: los FPS, tiempos de GPU,
> temperaturas y frecuencias salen de correr el benchmark en el teléfono. Hasta entonces, nada de lo que mida la computadora (render por software o
> sin pantalla) vale como dato de Android.

## 1. Qué hay

| Archivo | Para qué |
|---|---|
| `systems/bench/benchmark_runner.gd` + `scenes/benchmark.tscn` | pantalla técnica: elegir escenario y repetición, iniciar, cancelar, progreso, métricas en vivo, comprobar mediciones, copiar resultados |
| `systems/bench/bench_scenarios.gd` | arma cada escenario con una partida REAL (`Game`, modo «rápida», semilla 12345) |
| `systems/bench/bench_driver.gd` | jugador guionado y determinista (interfaz `ActorInput`) |
| `systems/bench/bench_metrics.gd` | recolector: tiempos de cuadro reales, percentiles, CPU, GPU, memoria, escena, picos, ventanas de 5 s, termica de mejor esfuerzo |
| `data/benchmark.json` | escenarios y tiempos (10 s de calentamiento, 60 s de medición, 3 repeticiones) |
| `tools/bench/compare.py` | comparador de dos resultados (o dos carpetas) |
| `tools/bench/adb_monitor.sh` | monitor EXTERNO: temperatura, estado térmico, PSS, memoria nativa y gráfica, frecuencias, cuadros perdidos |
| `tools/bench/perfetto.cfg` | configuración de Perfetto (frecuencias, planificador, FrameTimeline) |
| `tests/benchmark_smoke.gd` | prueba de humo (corre dentro de `tools/run_tests.sh`) |

Cambios mínimos en archivos existentes (sólo integración, sin cambiar comportamiento): `systems/ai/bot_brain.gd` (`_physics_process` mide su tiempo sólo
si `BenchMetrics.ai_on`; el cuerpo pasó a `_physics_process_impl` sin cambios), `systems/ui/settings_menu.gd` (botón BENCHMARK en Ajustes → Rendimiento,
**sólo cuando se abre desde el menú principal**), `scenes/main.gd` (conecta ese botón y el argumento `--benchmark`), `tests/run_tests.gd` (agrega la prueba de humo).

## 2. Cómo ejecutarlo

### En el Z2356 (lo que hay que hacer)
1. Instalá la APK que **incluya este benchmark** (se genera al subir el cambio a `main`).
2. Condiciones fijas para que dos corridas se puedan comparar: batería > 50 %, sin cargador (o siempre con él), brillo fijo, modo avión, sin otras apps abiertas, teléfono a temperatura ambiente (enfriá 10 min entre tandas), mismo preset de calidad.
3. Menú principal → **Configuración → Rendimiento → ▶ BENCHMARK**.
4. Tocá **Comprobar mediciones** (te dice qué mediciones da este teléfono; la definitiva es la de cada escenario).
5. Elegí un escenario (o «TODOS»: S1…S9, ~25 min con 3 repeticiones) y tocá **INICIAR**. Mientras mide **no toques la pantalla**; el botón CANCELAR flotante o el botón «atrás» cortan la prueba y restauran todo.
6. Al terminar: **Copiar resumen** (una línea por corrida) o **Copiar último JSON** para pegarlo en el chat, o sacá los archivos con ADB (sección 3).

Entrada independiente (sin tocar el menú): `--benchmark` abre la misma pantalla; además `--bench-escenario=S2 --bench-rep=1 --bench-auto` la inicia sola.
En la computadora: `godot --path . -- --benchmark` o directamente `godot --path . scenes/benchmark.tscn`.
Desde ADB (sin tocar la pantalla; **no probado en el Z2356**): `adb shell am start -n com.webmaletin.extraccionvertical/com.godot.game.GodotApp --esa command_line_params "--benchmark,--bench-escenario=S2,--bench-auto"`.

### La prueba de 15 minutos (S10)
1. En la computadora: `tools/bench/adb_monitor.sh -d 960 -t -o s10_v181` (el `-t` además graba Perfetto).
2. En el teléfono: BENCHMARK → escenario **S10** → INICIAR. Va sin tope de FPS (`Engine.max_fps = 0`) **sólo durante la prueba**; al terminar, cancelar o fallar se restaura el tope normal del juego.
3. El JSON trae una **ventana cada 5 s** (`ventanas[]`: FPS, p95, p99, memoria, dibujos, primitivas y lectura térmica de la app) y el monitor ADB trae la temperatura y las frecuencias.
4. Throttling confirmado = el p95 sube en las ventanas finales **y a la vez** baja la frecuencia de CPU/GPU o sube el estado térmico.

## 3. ADB
* Platform-tools de Android en el PATH; en el teléfono: Opciones de desarrollador → **Depuración USB** (aceptar la huella RSA). `adb devices` debe mostrarlo como `device`.
* `tools/bench/adb_monitor.sh [-s SERIE] [-p paquete] [-i 5] [-d segundos] [-o carpeta] [-t]`. Comprueba que ADB detecte el teléfono **antes** de empezar y avisa si falta el paquete. Escribe `monitor.csv` (una fila cada 5 s), `crudo/` (volcados completos de `thermalservice`, `battery`, `meminfo`) y `resumen.txt`. Cada columna que no se pudo leer dice **NA**.
* Columnas: `bateria_c`, `bateria_pct`, `estado_termico`, `zona_max_c`, `pss_total_mib`, `native_heap_mib`, `graphics_mib`, `cpu_khz` (una por núcleo), `gpu_freq` (rutas probadas: devfreq, `/sys/kernel/gpu`, `/sys/kernel/ged`, kgsl), `cuadros_sf` y `huecos_mayores_50ms` (SurfaceFlinger `--latency` de la capa de la app), `jank_gfxinfo`.
* **Los formatos de `dumpsys` y las rutas `/sys` cambian entre fabricantes y versiones de Android. El script se probó contra un `adb` simulado (formato supuesto); en el Z2356 hay que mirar qué columnas quedan en NA y, si hace falta, ajustar el análisis.** Lo que falte se documenta acá.
* Traer los JSON: la pantalla muestra la **ruta real** al terminar (`user://benchmark/`). Si el teléfono la deja en `/storage/emulated/0/Android/data/com.webmaletin.extraccionvertical/files/benchmark/`: `adb pull` de esa carpeta. Si la deja en el almacenamiento interno privado, sólo se puede con una APK depurable (`adb shell run-as com.webmaletin.extraccionvertical cat files/benchmark/<archivo>`); si no, usar **Copiar resumen / Copiar último JSON**. *(No verificado en el Z2356.)*
* Perfetto: `adb shell perfetto -c - --txt -o /data/misc/perfetto-traces/ev_bench.pftrace < tools/bench/perfetto.cfg`, después `adb pull` y abrir en https://ui.perfetto.dev. La configuración sigue el esquema público y **no se probó en el Z2356**: los eventos que el kernel no exponga (por ejemplo `power/gpu_frequency`) no aparecerán.

## 4. Escenarios (semilla 12345, 10 s de calentamiento + 60 s de medición, 3 repeticiones)

| Id | Qué hace | Estado |
|---|---|---|
| S1 | Torre Alfa: estaciones por los pisos; el jugador camina de un lado a otro en cada una | ✅ |
| S2 | Abismo Vertical: ídem por los 8 niveles | ✅ |
| S3 | Abismo con `camera_distance = 16` | ✅ |
| S4a/b/c | Torre con 10 / 20 / 30 personajes **activos** (se agregan con `TowerBuilder._enemy`; no se elimina ni se duerme a nadie) | ✅ |
| S5 | Combate: 8 rivales extra alrededor del jugador (inmortal), los cercanos pasan a COMBATE; la IA hace el resto | ✅ |
| S6 | Diez explosiones (`Explosion.spawn`, tipos del juego) cada 4 s | ✅ |
| S7 | Reutiliza **`AnatomyPerf`** sin tocarlo; su resultado va en `anatomia{}` (no mide por cuadro; dura ~1–2 min) | ✅ estructura · valores sólo en el teléfono |
| S8 | Veinte cambios de piso cada 3 s (reubicación del jugador → camino real `Game._process` → `_update_floor_visibility`) | ✅ |
| S9a/b/c/d | Abismo con la cámara a 7 / 9 / 12 / 16 m | ✅ |
| S10 | 15 minutos: Abismo + combate en bucle, sin tope de FPS, ventanas de 5 s (1 repetición por defecto) | ✅ |

**Limitaciones asumidas (no se inventó ninguna mecánica):** el «recorrido» es por estaciones con reubicación del jugador: subir caminando por escaleras de mano, escaleras y ascensor no se automatiza de forma fiable sin tocar mecánicas y queda como **pendiente** (figura en `no_disponible` de cada JSON). Los personajes aparecen en sus posiciones normales; la repetición 1 incluye la carga «en frío» de la anatomía (la repetición 2 y 3 ya la tienen en memoria): el JSON lo marca en `configuracion.cache_anatomia_precalentada`.

Durante una corrida el benchmark fija `Settings.bullet_time = 0` (sin cámara lenta), la distancia de cámara del escenario y, en S10, `Engine.max_fps = 0`; todo se restaura al terminar, cancelar o fallar. No guarda configuración en disco ni toca el perfil, el depósito o la progresión (usa la partida **rápida**, equipo prestado, y `game.over = true`).

## 5. Qué mide cada cosa

| Métrica | Cómo se obtiene | ¿De quién depende? |
|---|---|---|
| `cuadro_ms.p50/p95/p99/max` | tiempos REALES entre cuadros (reloj del sistema), percentil por «rango más cercano» | siempre disponible |
| `fps_medio` | cuadros ÷ tiempo | siempre |
| `fps_min` | 1000 ÷ cuadro más lento | siempre |
| `fps_1pct_low` | FPS del **promedio del 1 % de cuadros más lentos** | siempre |
| `tirones.mayores_50ms/100ms` y `picos[]` | cuadros que superan el umbral, con segundo y contexto (piso, proyectiles, dibujos) | siempre |
| `cpu_ms.proceso` / `fisica` | `Performance.TIME_PROCESS` / `TIME_PHYSICS_PROCESS` (promedio por cuadro) | motor |
| `cpu_ms.ia` | tiempo de `BotBrain._physics_process` sumado por cuadro (medidor del benchmark) | si hay bots activos |
| `cpu_ms.render_cpu` | `viewport_get_measured_render_time_cpu` | **driver/motor**: si no da valores válidos → `disponible:false` |
| `gpu_ms` | `viewport_get_measured_render_time_gpu` | **driver**: Mali-G57 no verificado. Nunca se reemplaza por un tiempo de CPU |
| `memoria_mib.estatica…` | `OS.get_static_memory_usage()` y `Performance.MEMORY_STATIC` (inicial, media, máx., final) | motor (memoria de Godot, no del proceso) |
| `memoria_mib.textura/buferes/video_godot` | `Performance.RENDER_*_MEM_USED` | motor (no incluye lo que reserva el driver) |
| `memoria_mib.pss` | **sólo** `adb dumpsys meminfo` → siempre `disponible:false` en el JSON de la app | ADB |
| `escena.dibujos/primitivas/objetos` | `RenderingServer.get_rendering_info` por cuadro (promedio) | motor |
| `escena.nodos/personajes/enemigos_activos/animaciones_activas/procesos_activos` | censo del árbol al principio y al final de la medición | motor |
| `fisica.*` | `Performance.PHYSICS_3D_ACTIVE_OBJECTS / COLLISION_PAIRS / ISLAND_COUNT` | motor |
| `termico` | lectura de mejor esfuerzo de `/sys` (batería, zonas térmicas, frecuencias de CPU y GPU) | **Android/fabricante**: suele estar bloqueada; si no se puede → `disponible:false` con el motivo |
| `sistema` | `OS.get_memory_info()` → memoria del **sistema**, no del proceso (no confundir) | Android |

Una medición que no se pudo tomar **nunca** queda en cero: es `{"disponible": false, "fuente": …, "motivo": …}`.

## 6. Cómo leer los resultados
* **FPS medio** dice cuánto rinde en promedio; **p95/p99 y el 1 % low** dicen cómo se siente: un juego a 30 FPS medios con p99 = 33 ms es parejo; con p99 = 120 ms «tironea» aunque el promedio parezca bueno.
* Con el tope de 30 FPS del juego (`fps_objetivo_juego`) el FPS no pasa de 30: el dato útil es **cuánto margen hay** (`p50` bien por debajo de 33,3 ms) y cuántos cuadros se pasan. Para medir margen real se puede correr sin tope.
* **¿CPU o GPU?** Si `gpu_ms.media` ≈ `cuadro_ms.p50`, el cuadro lo manda la GPU. Si `cpu_ms.proceso + fisica` ≈ `p50` y la GPU sobra, lo manda la CPU. Si `gpu_ms` no está disponible: sólo se puede deducir de `render_cpu`, de las pruebas A/B (ocultar cosas) y de Perfetto.
* **¿Memoria?** `estatica_max` creciendo ventana tras ventana, o PSS del monitor ADB subiendo sin parar = fuga o acumulación; picos de cuadro al principio = carga.
* **¿Throttling?** El p95 y el FPS empeoran con los minutos **mientras** la frecuencia (columnas `cpu_khz`/`gpu_freq`) baja o el estado térmico sube. Sólo uno de los dos no alcanza.

## 7. Comparar versiones
```
python tools/bench/compare.py A.json B.json            # dos corridas
python tools/bench/compare.py carpeta_A carpeta_B      # varias repeticiones: compara la MEDIANA de cada escenario
python tools/bench/compare.py A B --p95 10 --dibujos 5 --memoria 5 --json comparacion.json
```
Muestra diferencias de FPS, p95, p99, CPU (proceso, física, IA, render), GPU (si está disponible en ambos), memoria, dibujos, primitivas, objetos, nodos, enemigos y animaciones. Umbrales de regresión: **p95 +10 %, dibujos +5 %, memoria +5 %**. **No declara regresión** si las condiciones difieren (escenario, mapa, modelo, GPU, resolución 3D, semilla, cámara, tope de FPS, arma del jugador, calentamiento, versión del benchmark, rayos X) o si alguna corrida no terminó (`estado` ≠ `completo`): en ese caso informa «NO COMPARABLE» con los motivos. Las métricas no medidas se listan aparte. Código de salida: 0 sin regresión · 1 regresión · 2 no comparable.

## 8. Repetibilidad
Objetivo inicial: coeficiente de variación del p95 entre las 3 repeticiones < 5 %; `compare.py` lo calcula cuando le das carpetas. **Si no se cumple no se corrigen los datos**: se documentan las causas. Causas conocidas: temperatura del teléfono (enfriar entre corridas), tareas de fondo del sistema, la repetición 1 con anatomía «en frío», aleatoriedad que el juego no gobierna con la semilla (física, IA) y el orden de las corridas.

## 9. Problemas detectados (no se tocaron: fuera de M1)
* `systems/ai/bot_brain.gd:325` (`_free_for_me`) llama a `get_meta("claimed")` sin comprobar que exista: el motor imprime `ERROR: The object does not have any 'meta' values with the key 'claimed'` muchas veces por segundo cuando los bots eligen objetivo. No rompe el juego pero ensucia el registro y gasta CPU. **Pendiente de autorización.**
* `Settings.apply()` sigue pidiendo FXAA, que Compatibility ignora (ver auditoría).
