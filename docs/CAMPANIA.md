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
| `companero.gd` | Alex: se cubre cerca y nunca adelante, relevo en las puertas, elige al otro y tira con vos. |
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

## Lo que Alex anticipa (`mision.gd › _anticipa`, cinco veces por segundo)
| Qué pasa | Qué dice |
|---|---|
| Apuntás a uno que otro está viendo | `no_espera`, `todavia`, `mucho_ruido` |
| Queda solo | `ahora`; si te había frenado, `ahora_ya` |
| Son dos | elige al otro, apunta y avisa (`yo_der` / `yo_izq`); tira cuando tirás vos |
| Uno te está por ver | `no_cruces`, `agachate`, `sospecha`; al pasar, `se_fue` o `cruza` |
| Te quedás mirando | `observa`, `tranquilo`, `rodeamos`, `no_dispares` |
| Tirás igual / tirás a tiempo | `te_dije` / `bien_visto` |

## Agregar un capítulo
Copiar `capitulo1.gd`, sumarlo a `mapa_mision.gd › CAPITULOS`, escribir sus `_paso_*` y sus frases en `tools/campania/guion.py`, y grabar con `tools/campania/grabar.py --tope N` (gasta créditos: pedir autorización).

## Probar
`godot --headless --path . --fixed-fps 60 tests/campania.tscn -- <modo> [segundos] [semilla] [desde qué paso] [hasta qué paso]`. Modos: `recorrido` (plano, heridos, botín, reintento), `callado` (Alex frena, elige y tira a la vez), `anda` (la misión entera caminando, sin gente), `sigilo` (un jugador paciente), `juega` (uno a lo bruto) y `menu` (del menú a la misión y volver). Fotos: `campania_shots`, `cine_shots`, `campania_menu`.

## Falta
Escena de la mesa (voces grabadas), capítulos 2 a 4 y los de Bruno y Dante. **Sin medir en el teléfono.**

## Medido en el contenedor (jugadores simulados, 30/12/2026)
- Caminando sin gente, la misión entera lleva unos 280 s y Alex nunca queda a más de 26 m.
- Paciente: la estación se pasa sin alarma; todos los tramos se pudieron pasar, casi siempre con una alarma (cocheras, sala de datos y armería). El simulado siempre acierta a la cabeza: una persona va a tener más trabajo.
- A lo bruto: en 150 s no pasa de la estación y cae una o dos veces.
