# Campaña: la misión del banco

Misión guiada en MERIDIANO: Oliver (el jugador) y Alex entran callados mientras Bruno y Dante bajan por la azotea. Capítulo 1 jugable desde la 0.99.41.
Todo está en `systems/campania/`, en `data/campania/voces.json` y en `assets/voces/` (paquete propio, «voces»). No usa mapas nuevos: son los sectores de la torre.

## Archivos
| Archivo | Qué hace |
|---|---|
| `capitulo1.gd` | El plano: sectores que se cargan, pasos (objetivo, lugar), puntos de control, quiénes hay en cada tramo y por dónde entran los refuerzos. Sólo datos. |
| `mapa_mision.gd` | MERIDIANO con esos sectores nada más; saca las tarjetas de las puertas. |
| `mision.gd` | El guion (extiende `modes/incursion.gd`): pasos, tramos, alarma, refuerzos, heridos, reintento y **lo que Alex dice**. |
| `mercenario.gd` | Sospecha de a poco, ronda, charla, investiga, encuentra cuerpos, extraña al compañero. Con la alarma dada pelea como un rival de la extracción. |
| `companero.gd` | Alex: avanza a la par, se tapa, informa lo que ve, elige al otro y tira con vos. |
| `voces.gd` | Radio (los nuestros) y voz con lugar (los mercenarios); no repite variante y el peligro interrumpe. |
| `tension.gd` | El zumbido cerca de un mercenario y el pulso cuando se lo estudia. Hechos por código, sin costo. |
| `tren_pasa.gd` | El tren de las dos y veinte: pasa sin parar y tapa el ruido. |
| `hud_mision.gd`, `mano_mision.gd` | Objetivo, subtítulos, sospecha, reintentar; y lo que se usa en cada paso (el tablero de la luz). |
| `cine_avion.gd` | La apertura en el avión: tres cámaras, se saltea tocando. Si el avión no está bajado, se oye en negro. |

Enganches fuera de la carpeta: `c90_game.gd` (`edificio()`), `main.gd` (`start_partida`), `menu_principal.gd` (`campania`), `cargando.gd`, `c90_actor.gd` (`laser_ir`).

## Cómo se juega el capítulo 1
1. **La estación.** De la sala de vía a la escalera del fondo. Hay uno junto a la columna: Alex pide esperar el tren y da la orden cuando tapa el tiro.
2. **Las cocheras.** De coche en coche hasta el archivo.
3. **El tablero.** En la sala de máquinas se corta la luz; desde ahí manda el visor.
4. **La sala de datos.** Dos que se cruzan: uno para cada uno.
5. **La armería.** La tarjeta de la bóveda, en el vestuario de los guardias.
6. **Los muelles.** Salida por la escalera de emergencia, sin nadie buscándolos.

Cada paso es un punto de control (`user://campania.json`). Al volver, el tramo está como la primera vez y el equipo como al llegar, con al menos medio cargador.

La escalera del oeste está cerrada con puertas (`capitulo1.gd › CERRADO`): por ahí se salteaba la estación en 22 s.

## Reglas
- **Sospecha** (`sos`, 0 a 1): luz, distancia, postura y movimiento (`se_nota`). A 0,42 pregunta y va a mirar; a 1 grita. **Los demás se enteran cuando termina de gritar** (1,15 s): el que lo baja antes sigue callado. Desde que algo le llama la atención pasan al menos 1,8 s antes del grito, salvo a menos de 4 m.
- **Nadie sabe dónde está el jugador**: buscan donde alguien lo vio u oyó.
- **Refuerzos**: tres por vez, a los 14 s de la alarma y cada 26 s, hasta tres tandas. Si nadie lo ve, a los 26–40 s desisten.
- **Gente por tramos**: 15 cuerpos que se reusan, 7 animados a la vez. Nadie aparece a la vista ni a menos de 9 m.
- **A la cabeza, caen**: el casco de los mercenarios no frena (sí el chaleco).
- **Heridos**: Oliver cae y Alex lo levanta una vez por punto de control; Alex cae y lo levanta el jugador. Los dos en el piso: se reintenta.
- **Equipo de la misión** (`KIT`): entra por `prestado.gd`; lo del jugador queda guardado y vuelve al salir. No da ni quita nada.
- **Mira térmica** en el fusil (`PZ_FUSIL`), con punto rojo encima: de lejos elige la térmica y a menos de 4,5 m el punto rojo; el botón 2.ª MIRA lo cambia.
- **Láser infrarrojo**: el de Oliver y el de Alex se ven sólo con el visor puesto.

## Cómo acompaña Alex (0.99.48)
Un operador más. El rumbo y el ritmo los pone el jugador; él se busca su camino.
- **A la par** (`_a_la_par`, `_puesto`): cada 1,6 s elige un lugar a 1–7 m al costado del jugador. Prefiere lo tapado y lo oscuro. Descarta la línea de tiro, los marcos de puerta y el otro lado de una pared. En un pasillo o corriendo va por las huellas (`_seguir`).
- **Sabe y ve son dos cosas.** `m.sabe()` da los mercenarios cercanos: sólo le sirve para taparse, agacharse y elegir por dónde cruzar. Lo que dice sale de `veo` / `vistos`: de frente (65° para cada lado), sin nada en el medio y un cuarto de segundo.
- **Lejos y con uno que lo vería**: se queda tapado, pide que lo cubran (`cubrime`) y cruza cuando el jugador para y mira para allá (Oliver: «Te cubro»), o a los 7 s.
- **Jugador adelantado**: «Espérame. Vas muy rápido.», una vez hasta que se juntan. No lo frena.
- **Sereno** (`_sereno`): gira con un resorte amortiguado y arranca y frena de a poco. En la pelea reacciona rápido.
- **Puertas**: entra detrás y toma el otro costado. Si hay alguien del otro lado, pregunta una vez «¿Entramos o lo dejamos?»: arrimarse es entrar, alejarse es dejarlo.

## Lo que Alex dice (`mision.gd › _anticipa`, cinco veces por segundo)
| Qué pasa | Qué dice |
|---|---|
| Entra uno en su campo de visión | `veo_uno`, `detecto`, `veo_dos`, `veo_tres` |
| Dos a la vista y el jugador quieto | `izq_o_der`; al apuntarle a uno, Oliver dice cuál toma y Alex `yo_el_otro` |
| No tiene ángulo / lo tiene | `un_segundo` / `lo_tengo` |
| Uno solo y lo tiene | `listo_ejecutar` |
| Hay otro que nadie vio | `no_solos`, sin decir que lo sabe. Es una sugerencia: el jugador puede tirar |
| El jugador tira y erra | Alex baja igual al suyo; si tuvo que buscarlo, `improvise` |
| Uno está por verlos | `no_cruces`, `agachate`, `sospecha`; al pasar, `se_fue` o `cruza` |
| Tirás igual / a tiempo | `te_dije` / `bien_visto` |

**Dificultad**: cada paso sin alarma ni caídas sube `dureza` 0,06 (tope 1,25); una alarma la baja 0,04 y una caída 0,12 (piso 0,75). Cambia lo rápido que sospechan. Nunca les dice dónde está el jugador.

## Agregar un capítulo
Copiar `capitulo1.gd`, sumarlo a `mapa_mision.gd › CAPITULOS`, escribir sus `_paso_*` y sus frases en `tools/campania/guion.py`, y grabar con `tools/campania/grabar.py --tope N` (gasta créditos: pedir autorización).

## Probar
`godot --headless --path . --fixed-fps 60 tests/campania.tscn -- <modo> [segundos] [semilla] [desde qué paso] [hasta qué paso]`. Modos: `recorrido` (plano, heridos, botín, reintento), `alex` (informa lo que ve, cruza cubierto, tira si errás, pregunta en puertas, charlas y voz cortada), `callado` (Alex frena, elige y tira a la vez), `anda` (la misión entera caminando, sin gente), `ritmo` (velocidad, distancia y postura de Alex a cinco ritmos, y cuatro puertas), `sigilo` (un jugador paciente; por tramos: `sigilo 200 5 0 1`), `juega` (uno a lo bruto) y `menu` (del menú a la misión y volver). Fotos: `campania_shots`, `cine_shots`, `campania_menu`.

## Voces
`docs/VOCES_CAMPANIA.md`: qué se graba entero, qué se arma, créditos y compresión.

## Falta
Escena de la mesa (voces grabadas), capítulos 2 a 4 y los de Bruno y Dante. **Sin medir en el teléfono.**

## Medido en el contenedor (jugadores simulados, 30/12/2026)
- Alex (0.99.48): entre 2,1 y 4,9 m del jugador a los cinco ritmos. A la par del 41 al 94 % del tiempo con gente cerca; a la vista de un mercenario entre 0 y 3 % (el jugador simulado, entre 0 y 6 %).
- Seis corridas del modo `ritmo`: cinco sin fallas; en una quedó a 8,8 m al arrancar a correr y después lo alcanzó.
- Cocheras con jugador paciente, 16 corridas antes y 16 después del cambio: la alarma temprana aparece 3 veces en las dos y el jugador cae en 4 y en 6; dentro del azar.
- Caminando sin gente, la misión entera lleva unos 280 s y Alex nunca queda a más de 26 m.
- Paciente: la estación se pasa sin alarma; todos los tramos se pudieron pasar, casi siempre con una alarma (cocheras, sala de datos y armería). El simulado siempre acierta a la cabeza: una persona va a tener más trabajo.
- A lo bruto: en 150 s no pasa de la estación y cae una o dos veces.
