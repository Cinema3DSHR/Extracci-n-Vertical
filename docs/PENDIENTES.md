# Pendientes (se hacen cuando se pidan)

* Progresión: experiencia, resistencia/velocidad del operador, chaleco, cargadores con más capacidad, economía (armas y munición cara).
* Mapas online: Torre Alfa y Abismo Vertical. Diseño de modos (campaña «Guía de escuadra», Extracción, Deathmatch, La Presa, Conquista Vertical, ideas nuevas): `docs/MODOS_DE_JUEGO.md`. Análisis de visión/balas/cámara de muerte en red: `docs/ANALISIS_VISION_BALAS_ONLINE.md`.
* **Esquemas de control (pendiente, nada implementado; se probarán como opciones aparte en Ajustes):**
  1. **Clásico** (el actual): joystick izquierdo mueve, derecho apunta, botón de disparo.
  2. **Apuntado rápido:** joystick izquierdo = avanzar/retroceder (horizontal) y subir/bajar la mira (vertical), corriendo o quieto; botones a la derecha: disparar, saltar, agacharse, interactuar. Pendiente de definir: si la mira vuelve a horizontal al soltar, y cómo se da vuelta (mantener hacia atrás ~0,4 s y/o botón de 180°).
  3. **Versión 3 (experimental, «apuntado con franja»):** joystick izquierdo = adelante/atrás, arriba = saltar, abajo = agacharse (se puede avanzar agachado o saltar avanzando); botón rojo a la derecha = disparar; una **franja transparente** arriba: tocar su lado izquierdo apunta hacia la izquierda (el jugador se da vuelta solo) y arrastrar arriba/abajo regula el ángulo; tocar el lado derecho apunta hacia la derecha. Dudas: marcas graduadas o suave; el pulgar derecho no puede disparar y regular la franja a la vez.
  Cuando se hable de «apuntado», se analizan las opciones y se proponen antes de implementar.
* Modos: extracción (listo en Abismo), conquista de pisos, plantar bomba, deathmatch por zona/piso.
* Online (hasta 20 jugadores, todos arrancan abajo sin armas), capa Supabase sin credenciales inventadas, IA por perfiles.
* Abismo Vertical: ajuste fino tras la prueba en el teléfono, animación de caída de puertas, armas ocultas, lore, más mecanismos.
* Colores sólidos pálidos en detalles (escaleras amarillas, puntas de munición, cables) — ver consulta de costo: casi gratis.
* Armería: revisar a 1600×720, cartuchos con línea más fina, más animaciones del operador.
* Rehacer las escenas/duelos exportados con las armas y municiones nuevas.
* Pack «Flat Guns East»: no trae un MAC con nombre propio; el «SMG Compact» (31 cm) hace de subfusil compacto tipo MAC. Si se quiere un MAC-10 real, falta ese modelo.
