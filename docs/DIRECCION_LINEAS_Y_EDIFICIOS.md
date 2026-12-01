# Dirección: todo en línea + superficies lisas con color

> 02/12/2026: se descartó el modo de 1.ª / 3.ª persona y los edificios explorables; el juego sigue siendo el lateral vertical. Quedan vigentes las secciones 1 (estilo «piel») y lo de colores.

Decisiones del dueño (01/12/2026). **Nada de esto está implementado todavía**; son el plan y lo medido en las pruebas.

## 1. Estilo: «piel» en línea con color sólido tenue
* Todo se dibuja como **líneas + superficie lisa de color sólido tenue** (como las paredes ahora). Sin texturas, sin mallas pesadas.
* **Armas:** se descarta la malla original y se usa una «piel»: cáscara exterior simplificada (forma reconocible, guardamonte, mira, cargador, culata) + contorno en línea + color propio de cada arma (gris/negro, marrón militar, verde oliva…). Nunca rojo/verde chillón. **Más de un color por arma** (cañón, caja, culata/empuñadura, accesorios) para que no sea todo del mismo tono.
* **Medido (M4A1):** 9.348 triángulos / 619 KB → ~5.400 (35 %) o ~3.800 (18 %) con líneas; la cáscara automática (voxel + decimado) da ~3.300 pero con bordes dentados. El dueño probó el arma original pesada en otro juego a 30–40 FPS con personajes reales y destrucción: **el peso de armas no es un problema**; lo que cuenta es que el estilo sea bonito y consistente.
* Versión elegida como base: **líneas + relleno al 35 %** (mejor lectura que la cáscara voxel), pintada con paleta por arma. A retocar a mano en Blender si algo pierde calidad (informar al dueño y mejorar un poco).
* **Personajes:** superficie lisa pintada con colores sólidos y tenues, bien distinguibles entre sí (equipos/clases), con sus líneas. Sin la malla extrema.
* Cualquier modelo 3D nuevo que pase el dueño se convierte a línea + superficie plana y se descarta el original.
* Colores de paleta (pendiente de elegir pocos/medios/full): sólidos pálidos, sin luces ni sombras.

## 2. Cámaras
* Primera persona: gusta como se vio (se ve el arma y un pedacito de la mira).
* Tercera persona: gusta la toma **de costado, sobre el hombro** (la cámara muestra hombro, cabeza y arma).
* **Se quita el láser por defecto.** El láser pasa a ser un **accesorio comprable** (rojo). Mira por defecto: **una mirita de punto** y listo.

## 3. Edificios explorables (nuevo sistema de mapa)
* Hoy: una pared vertical (corte lateral). Nuevo: **edificios con ingreso, habitaciones a los costados, un centro, explorables**.
* Mantener la técnica actual: **superficies planas** (líneas + color), **sin paredes con grosor** y sin polígonos extra. Una pared es una superficie; la puerta es un hueco; para que no se vea «finita» se agrega otra paredcita (otra superficie) y la pared de la otra habitación.
* Puertas en cada tramo/habitación (cortan la vista en profundidad, se abren o se rompen). Los velos de sectores ya cumplen algo parecido en la cámara lateral.
* Primer paso: **un edificio de un solo piso para probar**, tomando **Torre Alfa** como base. El dueño pasa el plano/idea de la primera planta.
* Los modelos del pack «Sweet Home» y los objetos que el dueño entregue se convierten a línea + superficie plana para amueblar.

## 4. Pedidos inmediatos
1. Mostrar cómo quedaría pintado el personaje sin la malla extrema (líneas + superficie lisa, colores sólidos tenues, distinguibles).
2. Esperar el plano de la primera planta del edificio antes de construirlo.
