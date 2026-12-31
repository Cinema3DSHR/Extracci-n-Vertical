# Voces de la campaña

Textos: `tools/campania/guion.py` (la única lista; genera `data/campania/voces.json` y `charlas.json`). Lo oye el jugador por `systems/campania/voces.gd`.

## Cómo se graba
| Qué | Cómo | Por qué |
|---|---|---|
| Alex, Oliver, insultos, gritos, heridos, charlas | Frase entera (`grabar.py`) | Es lo que suena natural |
| Avisos con lugar («He oído algo... en la escalera») | Comienzo + lugar, grabados una vez y armados **fuera del juego** (`armar.py`) | 12 lugares × 3 comienzos con dos grabaciones por voz |
| Repetidas | `@clave_n` en el guion usa la grabación que ya está | No se paga dos veces |

El original de cada grabación queda en `tools/campania/crudas/`. `grabar.py --remezclar` rehace todos los `.ogg` desde ahí; nunca se comprime algo ya comprimido.

## Créditos (tope del dueño para esta etapa: 10.000)
| | Frases | Créditos |
|---|---|---|
| Alex, Oliver y tres mercenarios (dos de España, uno de Argentina) | 216 | 3.600 |
| Banco de lugares de esas tres voces (108 avisos armados) | 6 | 399 |
| Muestras de México, Brasil y Chile y controles | 18 | 443 |
| México, Brasil y Chile (elegidas por el dueño: 3, 1 y 3) | 122 | 1.964 |
| Su banco de lugares (72 avisos armados) | 6 | 380 |
| **Total** | | **6.786** |

## Compresión: la prueba
14 frases de Alex, Oliver y los tres mercenarios. «Diferencia» = distancia media entre el espectro del original y el comprimido (150 Hz a 8 kHz; menos es mejor). «Lejos» = lo mismo después de pasar por pared y eco.
| Formato (Ogg Vorbis, mono) | KB por segundo | Radio | Mercenarios | Lejos |
|---|---|---|---|---|
| 32 kHz q3 (el de antes) | 9,7 | 4,4 dB | 4,4 dB | 2,9 dB |
| 32 kHz q1 | 8,3 | 4,9 | 5,0 | 3,3 |
| **32 kHz q0 → mercenarios** | 7,2 | 6,5 | 7,2 | 4,0 |
| 24 kHz q3 | 7,4 | 7,0 | 7,8 | 3,7 |
| 24 kHz q1 | 6,0 | 11,0 | 12,6 | 4,9 |
| **16 kHz q3 → radio** | 6,2 | 6,0 | 6,8 | 3,7 |

La radio no tiene nada por encima de 7 kHz: a 16 kHz pesa un tercio menos y pierde poco. A los mercenarios se los deja a 32 kHz porque se oyen cara a cara.

| Peso | Antes | Ahora |
|---|---|---|
| Las mismas 291 grabaciones | 5,8 MB | 3,8 MB (−34 %) |
| Toda la biblioteca de hoy (825 archivos) | unos 17 MB con el formato de antes (estimado) | 11,2 MB |

Se cargan todas antes de empezar, comprimidas: traerlas del disco en medio de la partida la trabaría.
Control: 32 frases nuevas pasadas por un transcriptor automático, las 32 entendidas palabra por palabra. **Nadie las escuchó con oídos humanos todavía.**

## En el juego
- La voz va con el que habla. Si cae, se le corta. Si se abre o cierra una puerta en el medio, cambia.
- Cuatro ecos: `VozSeca`, `VozHonda` (ambientes de más de 140 m²), `VozPared`, `VozPiso`.
- Una variante no vuelve hasta que salieron todas. Hasta seis mercenarios a la vez; lo grave le gana a lo demás.
- **Insultos** sólo con la alarma dada, uno cada 6 a 10 s entre todos, también desde otras salas.
- **Apodos**: el Pelado (archivo) y el Rubio (armería) se nombran sólo si el que cayó era él.
- **Charlas**: `charlas.json`, por turnos, una vez cada una; se cortan si uno cae o sospecha.
- **Una voz por cabeza** (`mision.gd › _letras`): entran solas cuando la voz tiene sus grabaciones. Son seis: dos de España, Argentina, México, Brasil y Chile.
- **La escena de las cocheras**: los dos de la puerta del archivo son siempre el brasileño y el argentino; charlan apenas el jugador anda a menos de 17 m.

## Sumar una voz
Su identificador en `grabar.py › VOZ` → `python3 tools/campania/grabar.py --tope N merc_x.` → `python3 tools/campania/armar.py x` → importar en Godot (`godot --headless --path . --import`).
