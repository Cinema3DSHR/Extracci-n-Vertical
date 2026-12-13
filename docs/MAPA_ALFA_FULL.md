# Alfa Full — la Torre Alfa con imagen realista

> **Desde 0.44 sólo existe la versión PRERENDERIZADA en el juego** (botón ALFA FULL). Lo descrito abajo como «3D» es el GENERADOR (se exporta a Blender
> con `tools/alfa_full/exportar_glb.gd` para re-renderizar los mosaicos); ya no se puede jugar. Ver la sección «Versión PRERENDERIZADA».

**Qué es:** una copia de la Torre Alfa con **las mismas medidas, los mismos pisos, huecos, paredes, escaleras, ascensor,
cráter, cajas, enemigos y las mismas colisiones**, pero dibujada en estilo realista: hormigón, chapa y acero con
texturas reales, luces con sombras, tornillos, caños, columnas, vigas y carteles. La Torre Alfa original (estilo en
línea) no cambió.

* Se juega desde el menú: botón **ALFA FULL** (sin red), entre «SIN RED · Torre» y «SIN RED · Abismo».
* Código: `systems/map/alfa_full.gd` (datos = `TorreAlfa.data()` copiado, sólo cambia el nombre),
  `systems/map/alfa_full_builder.gd` (materiales, luces, ambiente, modelos con textura) y
  `systems/map/alfa_full_detail.gd` (capa de detalle, **sólo imagen**).
* Si se cambia la Torre Alfa (`torre_alfa.gd`), Alfa Full cambia igual: siguen siendo el mismo mapa.

## Cómo se garantiza que es el mismo mapa
Prueba automática **`alfa_full`** (`tests/run_tests.gd`): arma la Torre Alfa y Alfa Full y compara **cada forma de
colisión** (tipo, posición, giro, medida, capa y máscara). Falla si hay una sola distinta, si cambia la cantidad de
enemigos, si Alfa Full no tiene luces reales o si no tiene más detalle que la Torre. Se comprobó que falla corriendo
una pared 0,5 m (`BoxShape3D (10.0, …) ≠ (10.5, …)`) y que pasa con el mapa real.

## Qué tiene (piso por piso, todo sale de los datos del mapa)
| Capa | Detalle |
|---|---|
| Materiales | Texturas PBR CC0 de Poly Haven (color + normal + oclusión/rugosidad/metal) en el shader `alfa_surface.gdshader`: oclusión en los rincones piso/pared y techo/pared, zócalo gastado, chorreaduras desde el techo, polvo contra la pared del fondo y manchas grandes que rompen el mosaico. |
| Luces | Un artefacto industrial colgante por lámpara del mapa (carcasa galvanizada, dos tubos, varillas) con **foco real hacia abajo con sombra**; luz roja de alarma; luz de relleno suave desde el frente; sol con sombras **sólo en el exterior** (capa 2: azotea y vereda), cielo, niebla, brillo y tono fílmico. Las losas proyectan sombra (la luz no pasa al piso de abajo). |
| Estructura | Columnas de hormigón con esquineros pintados (P0, P2, P4) o perfiles H con placa base y 4 anclajes (P1, P3, de chapa); viga de borde doble T bajo cada losa con rigidizadores cada 1,5 m y empalmes abulonados cada 7,5 m; tapa de chapa en el canto de las losas; dinteles de acero en las puertas; cantoneras en los huecos. |
| Instalaciones | Caño galvanizado con bridas abulonadas y colgadores, red de incendio roja, caño eléctrico, bandeja portacables con cables y ménsulas; los caños terminan en codo hacia la losa junto a trampillas y ascensor. |
| Terminaciones | Zócalo pintado y agujeros de encofrado en el hormigón; tapajuntas con remaches y chapa de patada en los pisos de chapa; línea de tránsito amarilla y juntas de dilatación en el piso. |
| Equipamiento | Extintor con cartel por sector, tableros eléctricos con caños, carteles de piso (B0…B4), «hueco en losa», «uso obligatorio de casco», «peligro alta tensión»; los rótulos grandes de piso pasan a pintura de esténcil. |
| Tarimas, escaleras | Tapa de chapa antideslizante con tornillos; entrepiso con riostras en cruz y baranda con parantes; escalera con largueros, pisadas antideslizantes, narices pintadas y parantes; grampas de las escaleras de mano. |
| Cráter, azotea | Hierros retorcidos en los bordes rotos y escombros chicos; equipos de aire acondicionado con rejillas, chimeneas, caño sobre durmientes, coronamiento de parapetos, marcas del helipuerto y helicóptero con pintura militar. |
| Decorado y cajas | Los mismos modelos de la galería Sweet Home 3D, pero **con sus texturas originales** (copiados de Nexus a `assets/alfa_full/props/`). |

Tornillos y tuercas: un `MultiMesh` por piso (una llamada de dibujo para cientos de piezas). Mallas de detalle juntadas
por material y por tramos de 15 m (Godot descarta los tramos fuera de cámara). Nada del detalle tiene colisión.

## Recursos
* Texturas: `assets/alfa_full/tex/` (1k, CC0, Poly Haven; procedencia en `procedencia.json`). Se bajan con
  `python3 tools/alfa_full/fetch_textures.py 1k`. Franjas de peligro y carteles propios: `tools/alfa_full/make_textures.py`.
* Modelos: `assets/alfa_full/props/` (copia de `Operaci-n-Nexus-1/game/assets/sh3d/models`, sin modificar Nexus).
* Paquete de contenido nuevo **`mapa_alfa_full`** (preset «Paquete mapa Alfa Full», ≈ 44 MB) en `build.yml`: se
  publica con la próxima subida a `main` (todavía no se publicó).

## Fotos (contenedor, 1600×720, llvmpipe)
`docs/alfa_full/`: `alfa_full_f<piso>_<x>.jpg` y, para comparar, `torre_f0_5.jpg` y `torre_f1_22.jpg`.
Sacarlas de nuevo: `xvfb-run -a -s "-screen 0 1600x720x24" godot --path . --rendering-driver opengl3 --resolution 1600x720 tests/alfa_full_shots.tscn -- <carpeta> alfa_full 0:5 1:22 …`

## Rendimiento: NO medido en el teléfono
Lo único verificado es en el contenedor (render por software): ~64 mil triángulos fijos de detalle y entre ~220 y ~880
llamadas de dibujo según la vista (con 2–3 pisos visibles). Texturas con mipmaps y compresión de VRAM (ETC2/ASTC en Android). **En el Z2356 no se probó.** Lo más caro son los focos con sombra (uno por lámpara de
los pisos visibles) y los mapas de normales. Si en el celu no da, las palancas son (en orden): sombras sólo en el foco
más cercano, apagar mapas de normales en los detalles chicos, bajar texturas a 512 en lo lejano, hornear la luz.

## Pendientes / ideas
* Medir en el teléfono con el analizador (Alfa Full vs. Torre Alfa en el mismo lugar).
* Contenedor marítimo de cobertura se ve muy oscuro: darle pintura propia.
* Personajes y armas siguen en su estilo actual (el pedido fue el mapa).
* Fondo de ciudad detrás de la azotea, ventanas en las paredes exteriores, vapor y polvo en el aire.

## Versión PRERENDERIZADA (opción A de Nexus)
Mismo mapa, pero lo estático es imagen: Cinema3DSHR (`prerender/alfa_full/`, flujo `prerender_alfa_full.yml`) exporta el mapa con el
código del juego (`tools/alfa_full/exportar_glb.gd`), lo arma en Blender con los mismos materiales PBR y 30 focos reales, y renderiza 72
mosaicos de 6 m (144 px/m, ortográfica, cabeceo 10°, Cycles 512 muestras + OIDN, 60 máquinas a la vez). En el juego (`map_id =
"alfa_full_bake"`) `AlfaFullBuilder.baked = true` arma sólo colisiones y objetos vivos (cajas, puertas, ascensor, velos, actores) y
`alfa_full_bake.gd` pega los mosaicos en z = 0 (sin luz, sin escribir profundidad, prioridad −128). Entorno sin tono/brillo/niebla
(la imagen ya trae el suyo). Sin mosaicos descargados cae a la versión 3D. Límite conocido: los actores se dibujan siempre por delante de
la imagen (no pasan «detrás» de columnas del fondo). Pendiente: helicóptero muy oscuro en el render; sombras de los actores sobre la imagen.
Repetir el render: cambiar `prerender/alfa_full/orden.json` en Cinema3DSHR (tag, muestras, ref); bajar los PNG del Release a
`assets/alfa_full/bake/` (WebP sin pérdida) y reimportar.
