# Pendientes (se hacen cuando se pidan)

**02/12/2026: el juego es SOLO el modo lateral vertical (Torre Alfa y Abismo Vertical). Se quitó por completo el modo de 1.ª y 3.ª persona (Torre explorable).** Se mantienen las mejoras gráficas: armas al 35 %, personajes de color, colores tenues, sonidos nuevos.

* Dirección vigente: `docs/DIRECCION_LINEAS_Y_EDIFICIOS.md` (piel en línea con color, armas simples). Láser como accesorio comprable y mira de punto por defecto siguen anotados.

## Pedido del dueño (01/12/2026): armas
* **Todas las armas con piel al 35 %**, una por una (`tools/weapon_skin`): paleta de varios colores por arma y **ajustar la mira de cada una** (`data/sights.json`: tipo holo/iron/scope, distancia del ojo, altura, zoom) hasta que se vea bien al apuntar. Hoy tienen piel: M4A1, AK-47, M1911.
* Al apuntar no debe verse **ninguna parte del casco ni del cuerpo** tapando la vista (se recorta la cabeza del propio jugador) y **se quita el punto de mira** (la holográfica y el visor traen su propia retícula).

## Siguiente (modo lateral vertical)
* **Elegir el estilo de color del mapa** (A industrial sobrio · B cálido arena · C laboratorio menta · D militar oliva; `LinedBake.STYLES`, `LinedBake.style`) y dejarlo fijo.
* Más contenido en los mapas verticales (pedido del dueño 02/12/2026).
* Armas: repartir mejor los colores arma por arma (todas ya tienen la piel al 35 %: `tools/weapon_skin`).
* Personajes: más variedad de colores por equipo/clase y mejorar el contraste entre amigos y enemigos.

## Más adelante
* Progresión: experiencia, resistencia/velocidad del operador, chaleco, cargadores con más capacidad, economía (armas y munición cara).
* Modos de juego (`docs/MODOS_DE_JUEGO.md`) y online hasta 20 jugadores (`docs/ANALISIS_VISION_BALAS_ONLINE.md`, `docs/MULTIJUGADOR.md`): servidor autoritativo, visibilidad por rayos, cámara de muerte sin cámara lenta pero con rayos X en cada impacto. IA por perfiles.
* Rendimiento del rayos X: `docs/RENDIMIENTO.md`.
* Colores sólidos pálidos: elegir entre pocos / medios / full.
