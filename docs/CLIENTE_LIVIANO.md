# Cliente liviano: la APK se instala poco; las mejoras se bajan al abrir

**Qué viaja por paquete (`.pck`, se bajan al abrir el juego, se verifican con SHA-256 y se montan encima):**
`personajes`, `mapa_torre_alfa`, `mapa_alfa_full`, `alfa_full_prerender` y **`codigo`** (systems/, scenes/, data/; ≈ 1 MB).
El lanzador (`boot/boot.gd`) compara la versión de cada paquete con la instalada y baja sólo lo que cambió (partes de 16 MB, con reintento).

**El código se actualiza sin reinstalar:** `codigo.pck` se monta ÚLTIMO con `replace_files = true`, así sus scripts y escenas pisan los de
la APK. Límite: lo que el motor ya cargó antes de montar paquetes (autoloads, lanzador y todo lo que ellos referencian) no se puede
pisar. `tools/closure.py --list` lo enumera (53 scripts). Si cambia algo de eso, `project.godot`, `boot/` o aparece/mueve un `class_name`,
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
vuelve a ofrecer BAJAR. Los arma `.github/workflows/build.yml` con los ajustes 5–10 de `export_presets.cfg`. Prueba: `tools/test_mapas.sh <id>`.
