# Plan: Torre Alfa explorable en 1.ª / 3.ª persona (01/12/2026)

Pedido del dueño con los planos de Torre Alfa (exterior, corte vertical, planta tipo P3 y planta S2 «Conexión / Mina»). **Nada implementado todavía.** Se hace por etapas; cada una se prueba y se le muestra antes de seguir.

## A. Reglas de diseño (todas del dueño)
* **Arquitectura con sentido real:** cada habitación con su puerta bien puesta; nada de habitaciones porque sí, pasillos sin sentido ni puertas que dejen ver parte de otra habitación. Si algo del plano no cierra, se corrige y se avisa en un mensajito.
* Edificio **para arriba** (P0–P7) y **subsuelo** (S1, S2, S3). Primera prueba: **un solo piso**, tomando la **S2** del plano (núcleo de distribución, taller técnico, sala de bombas, cuarto eléctrico, almacén industrial, túnel de conexión, depósito, mantenimiento, vestuarios, control, sala de seguridad, ascensor y dos escaleras). Con **escalera hasta el nivel siguiente (P1) y una puerta cerrada arriba** que todavía no se abre (se habilita cuando exista ese piso). Ascensor y escalera conectan pisos.
* **Colores** de piso y pared bien grises, bien distinguidos, ordenados. Todo en **línea + superficie plana de color sólido tenue**; sin texturas ni mallas pesadas. Detalle alto (es barato así): lámparas/focos **modelados pero sin iluminar** (sin luces reales), sillas/mesas/pantallas/ventanas **prolijas y bien orientadas**.
* Objetos del pack **Sweet Home** (u otros que pase el dueño): se toman, se pasan a línea + superficie y se descarta el original. Escalera del edificio anterior: gusta, agregar más variantes.
* **Puertas:** corredizas (de costado) y de abrir; edificio futurista → **se abren con un botón/lector** (sin picaportes), pero bien detalladas (marco, panel, luz de estado). Las normales se pueden **forzar (brecha) y patear**. De seguridad (amarillas, llave/tarjeta).
* **Colisiones:** jugador, enemigos, armas (el arma **no atraviesa** la pared) y balas respetan todo lo que sea mapa. **Enemigos inteligentes** que se mueven por el edificio (navegación por habitaciones/puertas).
* **Ruido:** el sistema actual sigue igual.

## B. Controles y cámara (cambio de sistema)
* Pantalla izquierda: joystick de movimiento (adelante/atrás/izquierda/derecha); **más estirado = más rápido, suave = sigilo** (se mantiene).
* Pantalla derecha: **mira libre** (arrastrar para subir/bajar/girar la mira, no es joystick); botones de disparar, agacharse y saltar.
* **Los disparos van adonde está la mira** (no a sectores predeterminados). En primera persona se puede **apuntar por la mira del arma (ADS)**.
* Cámaras: primera persona (arma y un pedacito de la mira) y **tercera persona de costado, sobre el hombro**. **Se quita el láser por defecto** (accesorio comprable, rojo). **Mira por defecto: punto.**
* Arma: **línea + relleno simplificado al 35 %** con paleta de varios colores por arma (decidido).

## C. Rendimiento: carga por celdas con predicción
* El edificio se divide en **celdas (habitaciones/pasillos)** conectadas por **puertas = portales**. Sólo se dibuja la celda actual y las visibles a través de puertas abiertas/vidrios; lo de atrás de una pared no se dibuja.
* **Precarga predictiva:** al acercarse a una puerta o escalera se carga/prepara en segundo plano la celda de detrás (para que no se trabe al entrar). Distancia máxima de dibujo por celda.
* Meta: fluido en el Mali-G57; medir antes y después.

## D. Animaciones pendientes
* **Granada:** hoy sale antes de que termine la animación y no la sigue → sincronizar el soltado con el gesto (revisar `Actor`, lanzamiento).
* **CQB «corte de pastel» (slicing the pie):** mirar de costado inclinando el torso al pasar una puerta/esquina. Buscar primero en el pack de animaciones (mixamo-respaldo; sólo lectura); si no está, componerla con IK/inclinación.

## E. Decisiones técnicas que hay que tomar (las anoto, propongo)
1. **El juego deja de ser 2.5D (plano z = 0).** `CLAUDE.md` y todo el código (apuntado, balística, bots, cámara, anatomía) asumen el plano. El edificio explorable necesita un mundo 3D real. Propuesta: **un modo nuevo («Torre explorable») con su propio jugador/cámara/IA**, sin romper Torre Alfa y Abismo actuales, y migrar después lo que convenga.
2. **Mapa:** generarlo desde un archivo de datos (celdas, paredes, puertas, escaleras, objetos) como el actual `abismo.gd`/`tower_builder.gd`, con colisiones simples (cajas) y las superficies en línea ya existentes (`LinedBake`).
3. **Navegación de bots** por celdas/puertas (grafo de habitaciones) en vez de la malla de navegación completa.

## F. Etapas propuestas (cada una termina con capturas y prueba)
1. **Armas «piel» 35 %** con paleta multicolor (M4A1, AK, pistola, francotirador) y retoque.
2. **Controles nuevos** (mira libre a la derecha, disparo adonde se apunta, ADS, corrida por estiramiento) + cámaras 1.ª y 3.ª sobre el hombro, en un nivel de prueba vacío.
3. **Piso S2 explorable:** paredes, puertas (corredizas/abribles con botón), habitaciones amobladas, colisiones, escalera y ascensor con puerta cerrada arriba.
4. **Celdas + precarga** y medición de rendimiento en el teléfono.
5. **Enemigos** que navegan el piso; ruido; granada y CQB corregidos.
6. Siguientes pisos (P0, P1…) según el plano.

## G. Notas sobre los planos
* Plano **S2**: núcleo central con salidas a S3 (mina, izquierda) y S1 (servicios, derecha); ascensor y dos escaleras abajo hacia P1; salas laterales con una sola puerta cada una. Revisar al modelar que ninguna sala quede sin acceso y que las salas contiguas no se vean entre sí.
* Plano **P3 (planta tipo)**: eje largo con escaleras en los extremos, ascensor a la derecha y salas a ambos lados.
* Corte vertical: 9 niveles (7 sobre el suelo, 2 subterráneos) con núcleo de ascensor y escalera exterior de emergencia.
