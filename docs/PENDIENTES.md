# Pendientes (se hacen cuando se pidan)

## Al 25/12/2026 (0.99) — lo vigente; lo de más abajo es historia
* **Barco (EL AUSTRAL) y PLATAFORMA TIFÓN con 12 bots:** el dueño los sintió pesados. Medir en el teléfono dibujos, triángulos y memoria por zona y comparar con LAB-02.
* **Familia M4 y bullpup simples:** siguen pesadas (7 a 10 mil triángulos la M4); para bajarlas hay que rehacerles la textura (hornear de nuevo).
* **Cuerpo del rival de cerca** (unos 9 mil triángulos, dos veces por el contorno): es lo que más pesa ahora de un rival; retopología posible pero toca las piezas de Oliver.
* **NIGHTFALL en el Z2356:** cuadros por segundo, memoria, cambio de piso, volumen de pasos y ambientes, tamaño de los botones del inventario.
* **Servidor:** el proyecto de Supabase del juego está pausado y el plan gratis permite dos activos (están los dos de Black Veil). Decide el dueño: pausar uno o pasar de plan. Mientras tanto el día sale de la fecha.
* Rivales con humo y aturdidoras; segundo edificio unido por el pasillo; caminar por la cornisa (el dueño dijo que no importa si no está).
* Tráiler de una incursión · jugar en línea.
* Cámara de la 3.ª persona: cambiar sola de hombro sólo si del otro lado hay 25 % más de lugar durante 0,25 s, nunca apuntando; ignorar objetos finos (del estudio NIGHTFALL).

**02/12/2026: el juego es SOLO el modo lateral vertical (Torre Alfa y Abismo Vertical). Se quitó por completo el modo de 1.ª y 3.ª persona (Torre explorable).** Se mantienen las mejoras gráficas: armas al 35 %, personajes de color, colores tenues, sonidos nuevos.

* Dirección vigente: `docs/DIRECCION_LINEAS_Y_EDIFICIOS.md` (piel en línea con color, armas simples). Láser como accesorio comprable y mira de punto por defecto siguen anotados.

## Pedido del dueño (01/12/2026): armas
* **Todas las armas con piel al 35 %**, una por una (`tools/weapon_skin`): paleta de varios colores por arma y **ajustar la mira de cada una** (`data/sights.json`: tipo holo/iron/scope, distancia del ojo, altura, zoom) hasta que se vea bien al apuntar. Hoy tienen piel: M4A1, AK-47, M1911.
* Al apuntar no debe verse **ninguna parte del casco ni del cuerpo** tapando la vista (se recorta la cabeza del propio jugador) y **se quita el punto de mira** (la holográfica y el visor traen su propia retícula).

## Siguiente (modo lateral vertical)
* **Estilo de color del mapa:** hoy queda «E» (colores fuertes pintados, luz sólo en focos reales). Si se quiere otro, elegir entre (A industrial sobrio · B cálido arena · C laboratorio menta · D militar oliva; `LinedBake.STYLES`, `LinedBake.style`) y dejarlo fijo.
* Más contenido en los mapas verticales (pedido del dueño 02/12/2026).
* Armas: repartir mejor los colores arma por arma (todas ya tienen la piel al 35 %: `tools/weapon_skin`).
* Personajes: más variedad de colores por equipo/clase y mejorar el contraste entre amigos y enemigos.

## Economía y tienda (0.37, ver `docs/ECONOMIA_Y_PROGRESION.md` §8)
* Probar el ciclo en el teléfono (5 extracciones + 5 partidas rápidas) y ajustar `data/economy.json` con los créditos reales.
* Facturación de Google Play para PREMIUM (campaña y pieles) y validación en el servidor; pieles con las paletas de líneas.
* Contratos semanales y temporada con premios de aspecto. HISTORIA: capítulo 1 jugable para que el dueño lo analice (`docs/CAMPANA_CAP1.md`); capítulos 2–8, música, medallas y guardar el progreso de la campaña.
* Munición de más en los contenedores: si se guarda más de 5 cargadores de un tipo, el sobrante no pasa al arma (vuelve al extraer, se pierde al morir). Decidir si se sube el tope o se avisa en el depósito.

## Más adelante
* Progresión: resistencia/velocidad del operador (nivel, XP, contratos y equipo por nivel ya están en 0.37).
* Modos de juego (`docs/MODOS_DE_JUEGO.md`) y online hasta 20 jugadores (`docs/ANALISIS_VISION_BALAS_ONLINE.md`, `docs/MULTIJUGADOR.md`): servidor autoritativo, visibilidad por rayos, cámara de muerte sin cámara lenta pero con rayos X en cada impacto. IA por perfiles.
* Rendimiento del rayos X: `docs/RENDIMIENTO.md`.
* Colores sólidos pálidos: elegir entre pocos / medios / full.

## Pendientes que se habían perdido (restaurados 02/12/2026)
* **Cajas que ocultan:** HECHO 02/12 (cajas de 1,0 m; la vista de los bots sigue con un solo rayo al pecho). Original: una caja (0,62–0,90 m) no tapa a un jugador de pie ni agachado a un bot (la vista es un solo rayo al pecho: 1,30 m de pie / 0,90 m agachado). Propuesta: subir la colisión de las cajas "de cobertura" a ~0,95–1,0 m y pasar la vista a 3 rayos (cabeza, pecho, pelvis); mismo mapa y colisión para todos los modos; en online lo calcula el servidor. Falta que el dueño confirme alturas y si aplica al modo práctica.
* **Esquemas de control (nada implementado; opciones aparte en Ajustes):** 1) Clásico (el actual). 2) Apuntado rápido: joystick izquierdo = avanzar/retroceder y subir/bajar la mira; botones a la derecha disparar, saltar, agacharse, interactuar (definir si la mira vuelve a horizontal al soltar y cómo se da vuelta). 3) Versión 3 «apuntado con franja»: izquierdo = adelante/atrás, arriba salta, abajo agacha; botón rojo dispara; franja transparente arriba para apuntar a izquierda/derecha y regular el ángulo (dudas: marcas graduadas o suave; un pulgar no puede disparar y regular la franja a la vez). Se analiza y propone antes de implementar.
* Modos: extracción (listo en Abismo), conquista de pisos, plantar bomba, deathmatch por zona/piso. Online hasta 20 jugadores (todos arrancan abajo sin armas), capa Supabase sin credenciales inventadas.
* Mapas online: Torre Alfa y Abismo Vertical.
* Abismo Vertical: ajuste fino tras la prueba en el teléfono, animación de caída de puertas, armas ocultas, lore, más mecanismos.
* Rivales parados: en algunas partidas uno o dos se quedan en un hall o una escalera (`tests/incursion.tscn -- 7 200 juega 5`: dos, igual en 0.99.16 y 0.99.17; con 11 y 29 no pasa).
* 0.99.17: ver jugando si los costos del árbol y la fuerza de los rivales por promedio quedan bien; se ajustan en `CUESTA`/`PIDE` (`habilidades.gd`), `UMBRAL` (`especialidades.gd`) y `CURVA` (`datos.gd`).
* Portada 0.99.16: medir en el Z2356 cuánto cuesta el operador en 3D.
* Rehacer las escenas/duelos exportados con las armas y municiones nuevas.
* Pack «Flat Guns East»: no trae MAC-10 real; el «SMG Compact» (31 cm) hace de subfusil compacto. Si se quiere un MAC-10, falta ese modelo.

## Nuevo (02/12/2026): escalera diagonal de Torre Alfa (SIN HACER, a pedido del dueño)
* RESUELTO 02/12/2026 (escalera elevada: se pasa por debajo caminando y se sube saltando). Antes: la escalera diagonal del P0 (x 12–18,6) era **sólo para subir** y su base (junto al montacargas, a propósito como cobertura en x = 13) **corta la ruta del piso de abajo**: caminando a la derecha por P0 el jugador se frena en x ≈ 12,05. Decidir cómo seguir por el piso bajo sin subir: pasaje/hueco bajo la escalera, mover el montacargas, escalera opcional, o ambas rutas.
* Pintado de luz y sombra: medir el costo en el teléfono (informe de rendimiento) y, si hace falta, agregar un interruptor en Configuración.

## Siguiente (pedido del dueño 02/12/2026)
* Panel del operador: ilustración PNG en pose A, rayos X al abrirlo y uso del consumible tocando la zona.
* Mejoras de armas, casco, chaleco y mochila con ranuras (propuesta en `docs/DISENO_PROGRESION.md`).
* Cajas de suministros: ya existen (`data/loot_tables.json`: monedas, armas, munición, vendas); falta marcarlas más visibles y sumar botiquines/inyecciones a las tablas.
* Equipo (pedido 02/12): mejoras de puntería, estabilidad y alcance por arma; blindaje del chaleco y casco; mostrar mochila/chaleco puestos en el operador; modelos 3D (GLB) de los objetos dentro del mundo (hoy sólo íconos); organizar el botín dentro del juego (mover apilados entre contenedores a mano).

## Equipo y heridas (pedido 02/12/2026, siguiente tanda)
* Panel de heridas con el operador real: tocar la zona y ver órganos y huesos dañados (rayos X), y arrastrar el consumible adecuado para curar esa parte (hoy: silueta + botones en la pausa).
* Arma encontrada → se cuelga en la espalda (tercer puesto de arma durante la partida).
* Ver casco, chaleco y mochila puestos sobre el operador 3D (hoy sólo en los puestos).
* Armería: mostrar el depósito lleno al comprar; descartar/vender objetos del depósito.
* Inventario en la partida: HECHO 02/12 (operador con rayos X, curación por zona, acomodo y descarte). Falta: arrastrar una zona dañada con el dedo para elegir el consumible, ver más de 4 zonas a la vez y probarlo en el teléfono.
* Inventario sobre el mapa (0.31): probar en el teléfono; en una captura de escritorio, al tocar «Mano herida» la cámara se acercó pero la ventana de rayos X no se abrió (revisar `Settings.xray` y `AnatomyBody.show_xray` sobre el operador real); evitar que el texto del HUD se vea detrás de los paneles.
* Munición compartida: hoy cada arma lleva su propia reserva (aunque dos armas usen el mismo calibre, lo recogido va a la primera). Evaluar una reserva compartida por tipo de cartucho. El puesto «espalda» todavía no se elige en el depósito (sólo se llena en la partida).
* Armas largas: soltar un arma pierde su munición de reserva (pasarla a la otra arma del mismo calibre o dejarla en el piso con el arma); el puesto «espalda» no se elige en el depósito; las cajas todavía pueden soltar armas largas cuando ya llevás dos (quedan en el piso, bien) pero sin aviso de que no entran.
* En línea (0.33): probar el Realtime real en teléfonos (canales privados, latencia), validar partidas en el servidor, usar el modelo real del operador en los fantasmas, daño entre jugadores, salas de 20 en plan Pro. Detalle en `docs/ONLINE.md`.
* Cuentas (0.34): modo Historia, otros modos de BUSCAR PARTIDA, validación de resultados en el servidor, daño humano contra humano, medir latencia Realtime en teléfonos, revisar el aviso sobre relleno/contador ficticio antes de publicar en tiendas.
* Cuenta (0.36): configurar SMTP propio en Supabase y la plantilla de recuperación con código; publicar `docs/privacidad.html` y `docs/eliminar_cuenta.html` (GitHub Pages: Settings → Pages → main /docs), completar el contacto y revisar el texto legal; declarar los datos en Play → Seguridad de los datos.
* Pasar los créditos y las compras al servidor (hoy el teléfono guarda los créditos y reporta el resultado); validar impactos si algún día hay daño entre humanos.
* Fantasmas: interpolar con la hora del que manda (hoy usa la de llegada); baja por presencia del canal.
* Medir en dos teléfonos reales: latidos, mensajes por segundo y consumo (Supabase → Usage → Realtime Messages) y correr `tools/online/supabase_usage.py`.
* Limpiar las cuentas de prueba que quedan en Supabase (`ev…@example.com`).

## Ideas aprobadas para cuando esté el servidor (27/12/2026)
* **Rival con nombre que se queda con tu fusil** y vuelve a aparecer con él hasta que lo recuperes.
* **Cooperativo de dos** en MERIDIANO.
* **Retratos** del CONTACTO, el MÉDICO, el ARMERO, el CONTRABANDISTA y el INFORMANTE: los consigue el dueño; hoy son una placa con su signo (cómo ponerlos: `docs/NIGHTFALL.md` §13).
