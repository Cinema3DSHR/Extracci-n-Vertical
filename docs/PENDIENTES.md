# Pendientes (se hacen cuando se pidan)

**02/12/2026: se vuelve a los mapas laterales verticales (Torre Alfa y Abismo Vertical) con las mejoras gráficas (armas al 35 %, personajes de color).** La Torre explorable en 1.ª / 3.ª persona queda como prueba en el menú. Los pendientes viejos del juego lateral (esquemas de control, cajas que ocultan a los bots, ajustes de Abismo, armería a 1600×720) vuelven a valer; ver `docs/PLAN_EDIFICIO_EXPLORABLE.md` para el modo en 3D.

* Dirección vigente: `docs/DIRECCION_LINEAS_Y_EDIFICIOS.md` (piel en línea con color, armas simples, láser accesorio, mira de punto).
* Plan del edificio explorable y etapas: `docs/PLAN_EDIFICIO_EXPLORABLE.md`.

## Pedido del dueño (01/12/2026): armas
* **Todas las armas con piel al 35 %**, una por una (`tools/weapon_skin`): paleta de varios colores por arma y **ajustar la mira de cada una** (`data/sights.json`: tipo holo/iron/scope, distancia del ojo, altura, zoom) hasta que se vea bien al apuntar. Hoy tienen piel: M4A1, AK-47, M1911.
* Al apuntar no debe verse **ninguna parte del casco ni del cuerpo** tapando la vista (se recorta la cabeza del propio jugador) y **se quita el punto de mira** (la holográfica y el visor traen su propia retícula).

## Siguiente (modo «Torre explorable», prueba del piso S2)
* **Probar en el teléfono** los dos pisos (fluidez, IA, controles, sonido, puertas) y ajustar con el registro de rendimiento de la pausa.
* Más pisos arriba (P2 Talleres, P3 Procesamiento…) y subsuelos S1/S3 con la mina; los bots que bajan/suben por su cuenta.
* Carga por celdas con precarga detrás de las puertas (`ExploreMap.rooms` ya tiene las celdas) y medición de FPS.
* Enemigos que navegan por habitaciones/puertas (grafo de celdas), con vista y ruido en 3D.
* Cámara de muerte más lejana y de frente (rayos X al impacto, sin acercarse tanto) para el modo explorable.
* Puertas: abrirlas con botón (hoy se abren al acercarse), forzarlas y patearlas; luz de estado; las de seguridad con tarjeta.
* Animación de granada sincronizada y «corte de pastel» (CQB) — buscar primero en el pack de animaciones.
* Armas: aplicar la «piel» (35 % + color por pieza) a las demás, con más de un color por arma (`tools/weapon_skin`).
* Personajes: superficie lisa de color tenue, colores distinguibles por equipo/clase, y baja de polígonos.
* Escalera/ascensor a P1 y demás pisos según los planos de Torre Alfa (planta tipo P3 y subsuelo S1/S3).
* Objetos del pack «Sweet Home»: convertir a línea + superficie plana para amoblar.
* Láser como accesorio comprable (rojo); mira de punto por defecto (ya).

## Más adelante
* Progresión: experiencia, resistencia/velocidad del operador, chaleco, cargadores con más capacidad, economía (armas y munición cara).
* Modos de juego (`docs/MODOS_DE_JUEGO.md`) y online hasta 20 jugadores (`docs/ANALISIS_VISION_BALAS_ONLINE.md`, `docs/MULTIJUGADOR.md`): servidor autoritativo, visibilidad por rayos, cámara de muerte sin cámara lenta pero con rayos X en cada impacto. IA por perfiles.
* Rendimiento del rayos X: `docs/RENDIMIENTO.md`.
* Colores sólidos pálidos: elegir entre pocos / medios / full.
