# Mapa C90 — casa CQB de práctica, cámara cenital 90° (13/12/2026)

Mapa de PRUEBA pedido por el dueño: una casa de práctica CQB vista **desde arriba** (cámara recta hacia abajo, arriba de la pantalla = norte),
con muebles de altura real, NPC de entrenamiento estáticos y el mismo manejo del juego (joystick izquierdo mueve, derecho apunta, la mira queda fija).

## Una sola descripción para todo
`tools/c90/layout.py` genera `data/maps/c90.json` (paredes con puertas / arcos / ventanas, 10 pisos, ~400 piezas con medidas, alto y material, 10 NPC, arranque).
* **Godot** (`systems/map/c90_map.gd`) levanta de ella las COLISIONES (lo que se ve es lo que choca: la altura importa para las balas) y los NPC.
* **Blender** (`Cinema3DSHR/prerender/c90/escena.py`) levanta de ella la casa realista: texturas Poly Haven CC0 (1k, `prerender/c90/tex`), biseles, luz de sol
  alta + cielo, lámparas cálidas, sombras reales de Cycles. Hay una copia de la descripción en `Cinema3DSHR/prerender/c90/c90.json` (se copia al cambiarla).
Medidas (escala real): casa 20 × 14 m, paredes de 2,6 m, billar de 8 pies; predio 28 × 20 m con cerco de 1,8 m. Habitaciones: dormitorios NO y NE, estudio, living, salón con billar,
recibidor, baño, lavadero, cocina. 3 entradas (frente, oeste, trasera). Puertas abiertas a 90°, ventanas con antepecho y vidrio.

## Render (Cinema3DSHR, regla del dueño)
`.github/workflows/prerender_c90.yml`: se dispara con un push a `prerender/c90/orden.json`.
* `modo: "previa"` → UNA imagen del mapa completo (`c90-previa-N`) para que el dueño apruebe. **Siempre antes del render final.**
* `modo: "completo"` → 35 mosaicos de 4 m (7 × 5), 192 px/m (768 px), cámara ORTOGRÁFICA a 90°, 60 máquinas, Cycles + OIDN, y Release.
Los mosaicos van a `assets/c90/bake/c90_<col>_<fila>.webp` (WebP sin pérdida) + `manifiesto.json`.

## Render final (13/12/2026) — release `c90-v1` de Cinema3DSHR
Casa CERRADA simulada: un techo por habitación, invisible para la cámara pero que tapa sol y cielo (retirado 17 cm de las paredes para que sus tapas queden a la luz).
Interiores a la sombra con rayos de sol por ventanas y puertas + lámparas cálidas; sol a ~42°. Paredes a tamaño real (sin ensanchar). 35 mosaicos de 768 px
(192 px/m), 192 muestras, OIDN, convertidos a WebP SIN pérdida (18 MB) en `assets/c90/bake`, importados ASTC+BPTC con mipmaps (igual que Alfa Full).

## En el juego (`systems/core/c90_game.gd`, botón «C90 · CQB CENITAL» del menú)
* **Mosaicos en CÍRCULO** (no por cuadrantes): se cargan en un hilo los que tocan el círculo de radio R alrededor del operador (R = 15 m por defecto) y se
  liberan a R + 5 m. Cartel plano en y = 0, sin luz, sin escritura de profundidad (`c90_map.gd`).
* **Sin efectos del motor** (regla permanente): sin luces, sombras, sombreado de 4 tonos, niebla ni destello global. Sin mosaicos (antes del render) se
  dibuja una vista de prueba de cajas planas sin luz, sólo para depurar el trazado.
* **Operador cenital** (`systems/actor/c90_actor.gd`, hereda de `Actor`): anatomía, lesiones, armas, animaciones e IK intactas; se mueve en el plano (x, z),
  el cuerpo mira hacia donde apunta, `aim_dir = (este, norte)`. **Láser rojo en el fusil** (3D real, hasta lo primero que toca).
* **Disparos** (`systems/map/c90_shots.gd`): rayo 3D a la altura del cañón con las mismas zonas de impacto y `take_damage` que Ballistics (que fuerza z = 0).
* **Cámara cenital** (`systems/camera/c90_camera.gd`): perspectiva recta hacia abajo, sigue al operador y se adelanta hacia donde apunta.
  **Cámara de muerte:** al abatir a alguien baja a ~4 m sobre la víctima, se inclina para ver el cuerpo y corre en cámara lenta (0,2×, 2 s); luego vuelve.
* **Panel de cámara** (botón ☰): altura (5–28 m), campo visual, adelanto, radio de carga, cámara de muerte sí/no. Se guarda en `user://c90.cfg` (`c90_options.gd`).
* 10 NPC estáticos con fusil (láser ámbar); al caer reaparecen a los 6 s. «ABATIDOS n» arriba a la izquierda.

## Verificado en el contenedor / pendiente en el teléfono
* Verificado (llvmpipe, sin medir FPS): prueba `c90` (colisiones, NPC, cámara recta hacia abajo, un disparo desde arriba mata al NPC), 41 pruebas sin fallas.
* **No probado en el Z2356.** Rendimiento y carga de mosaicos por círculo: a medir allá con CONFIGURACIÓN → mostrar FPS.

## Límites conocidos
* El cartel prerenderizado es ORTOGRÁFICO y plano; la cámara del juego es en perspectiva. Cerca del centro (donde está el operador) coinciden; lejos, la cabeza de
  un NPC se corre hacia afuera respecto de la pared dibujada (paralaje de ~0,2 m por metro de altura y por cada 10 m de distancia a la altura de 13 m). Si molesta: bajar el
  campo visual y subir la altura (más ortográfica).
* Dos NPC cerca de un mismo mueble pueden solaparse en el dibujo (son cuerpos 3D reales sobre una imagen).
* Notas del dueño para mapas nuevos: `docs/PENDIENTES_PROXIMO_MAPA.md` (en este mapa no aplican los pies tapados ni la animación de trepar: no hay desnivel).

## Ronda 2 (13/12/2026, tras la primera prueba del dueño en el teléfono)
Hecho: marcha táctica y animaciones de costado, asomarse (Q/E y botones), visión por cono con línea de visión, cámara de muerte sólo con zoom, marcas de impacto
sobre el borde de la pared, sangre plana en el piso, puertas con colisión, fusil que no atraviesa paredes, estilo de personaje «color con la luz del render».
Pendiente (ver `docs/PENDIENTES_C90_MODELO_POTENTE.md`): vista de rayos X/anatomía desde arriba en cámara lenta, contraste de muebles en el render, caída inclinada de los NPC,
animaciones propias de asomarse (hoy es corrimiento + inclinación del cuerpo).
