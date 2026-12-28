# Cliente liviano: la APK se instala poco; las mejoras se bajan al abrir

**Qué viaja por paquete (`.pck`, se bajan al abrir el juego, se verifican con SHA-256 y se montan encima):**
`personajes` (cuerpos, animaciones, modelos de armas; 11 MB), `texturas_armas` (62 MB), `armas` (4,5 MB), `equipo`, `piezas`, `brazos`, `sonidos` y **`codigo`** (systems/, scenes/, data/; ≈ 9 MB).
Desde la 0.99.20 todos menos `codigo` viajan comprimidos (EVZ1 + Zstandard, `tools/comprimir_pck.py`) y el lanzador los abre al instalarlos (`boot/pckz.gd`). Los arma `tools/publicar/paquetes.sh`.
El lanzador (`boot/boot.gd`) compara la versión de cada paquete con la instalada y baja sólo lo que cambió (partes de 16 MB, con reintento).

**El código se actualiza sin reinstalar:** `codigo.pck` se monta ÚLTIMO con `replace_files = true`, así sus scripts y escenas pisan los de
la APK. Límite: lo que el motor ya cargó antes de montar paquetes (autoloads, lanzador y todo lo que ellos referencian) no se puede
pisar. `tools/closure.py --list` lo enumera (29 scripts). Si cambia algo de eso, `project.godot`, `boot/` o aparece/mueve un `class_name`,
la firma (`tools/closure.py --sig`) cambia y `build.yml` sube `min_apk`: los teléfonos viejos muestran «Instalá la APK más reciente» (se instala
encima, sin perder datos). Si la firma no cambia, `min_apk` se conserva y los teléfonos viejos se actualizan solos.

**Reglas al programar:**
* Un script NUEVO que deba llegar por paquete no lleva `class_name` (la APK vieja no lo conoce): se usa `const X := preload("res://…gd")`.
* No tocar los scripts congelados salvo necesidad real (cada cambio ahí obliga a APK nueva).

**Modo seguro:** al montar código nuevo el lanzador deja la marca `arranque_pendiente`. Un vigilante comprueba a los 4 s que el menú arrancó
(escena viva y su script compilado); a los 15 s borra la marca. Si el menú no abre, descarta `codigo.pck`, anota la versión mala
(`codigo_malo.json`, no se vuelve a bajar) y cierra el juego: al reabrir corre el código de la APK. Si se cuelga o cierra antes, la marca
queda y el próximo arranque descarta ese código.

**Prueba local (sin teléfono):** `tools/test_cliente_liviano.sh` — «APK» base + paquete de código servido por HTTP local: baja y monta, código
roto → modo seguro, versión mala no se re-baja. Verificado en el contenedor (Linux headless), **no en el Z2356**.

**Publicar:** sólo subiendo a `main` (`build.yml` crea el Release con la APK, `manifest.json` y los paquetes que cambiaron).
APK siempre en: https://github.com/webmaletin-art/Extracci-n-Vertical/releases/latest/download/ExtraccionVertical.apk

## Mapas opcionales (0.94)
El lanzador (`boot/boot.gd`, congelado) baja sólo los paquetes con `"required": true`. Los mapas grandes van al manifiesto como `mapa_<id>` con
`"required": false`: el lanzador los ignora y los baja el menú con `systems/core/paquetes.gd` (partes de 16 MB que se retoman, SHA-256, montaje sin
reiniciar). Lo ya bajado queda en `user://content` y el lanzador lo monta solo en la próxima apertura. Si una versión nueva cambia un mapa, el menú
vuelve a ofrecer BAJAR. Los arma `.github/workflows/build.yml` con sus ajustes de `export_presets.cfg`. Prueba: `tools/test_mapas.sh <id>`.

## Teléfonos viejos y de 32 bits (0.99.20)
El dueño confirmó (28/12/2026) que con esto se instaló en otros celulares.
Hasta la 0.99.19 el APK traía sólo el procesador de 64 bits (`arm64-v8a`) y pedía Android 7: en un Moto G3 (32 bits, Android 6) no se instalaba. Ahora un solo APK trae los dos (`armeabi-v7a` y `arm64-v8a`) y pide **Android 6**.
* El motor oficial pide Android 7 porque su biblioteca nombra la cámara y cinco funciones que aparecieron ahí. `tools/android/preparar.py` baja el mínimo en la plantilla y agrega `libantiguos.so` (`tools/android/antiguos.c`):
  la cámara contesta «no hay» (el juego no la usa) y las cinco funciones se resuelven con las de siempre. En los teléfonos nuevos se usan las del sistema.
  También vacía, en las clases Java del motor, cuatro preguntas que Android 6 no sabe contestar y el juego no necesita: si hay Vulkan, el dibujo del cursor del ratón (al crear la vista y al cambiarlo) y la lista de discos.
* **Lo que va adentro del APK no puede pedir nada de `assets/` al arrancar** (`preload`): en una instalación nueva los paquetes todavía no bajaron. Lo vigila `python3 tools/closure.py --check`, que corre con las pruebas.
* Por eso el APK se arma con Gradle (`gradle_build/use_gradle_build`), en GitHub Actions. Al cambiar de versión de Godot, el programa avisa si algo de lo que reemplaza ya no está.
* **Hilos en Android 6:** ese Android cierra el juego si un hilo del motor termina sin avisarle a Java. `antiguos.c › red_de_hilos` (sólo por debajo de Android 7) anota cada hilo que se presenta y lo despide solo al terminar.
* **Placas viejas (16 KB por bloque):** sólo entran 64 mallas con la luz del lugar puesta a cada una; la que no entra salía **negra** (la pantalla de carga las llenaba y al jugador le tocaba el fusil negro). La carga ahora suelta lo ya dibujado y en teléfonos viejos la llevan sólo los cuerpos y lo de 1.ª persona (`luz_viva.gd › corto`: 35 a 39 en un 5 contra 5). Se reproduce sin teléfono con `rendering/limits/global_shader_variables/buffer_size=1024` en un `override.cfg`.
* Más abajo no se puede: el juego necesita OpenGL ES 3.0 y las bibliotecas de Google que usa el motor piden Android 5 o 6.
* La primera vez, un teléfono viejo (placa de esa época o menos de 2,2 GB de memoria) arranca con el 3D en 480 y el detalle en 25 % (`c90_options.viejo()`).
* Al armar cada APK, `preparar.py` revisa en los cuatro procesadores que todo lo que el motor le pide al sistema exista en Android 6 o esté en `libantiguos.so`. Es lo único que se puede comprobar del procesador de 32 bits de verdad (ARM) sin un teléfono: el virtual es x86.
* Prueba: `.github/workflows/android_viejo.yml` instala y abre el juego en teléfonos virtuales de 32 bits con Android 6 y 7, baja los paquetes, entra a una partida y deja las fotos en el registro de la corrida (líneas `FOTO`, en base64).
