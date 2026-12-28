# Rendimiento

Teléfono de referencia: ZTE Blade V60 (Z2356, Mali‑G57, 2400×1080). Los números del contenedor sirven para comparar una versión con otra, no dicen cuánto tarda el teléfono. Lo anterior a la 0.99 (torre de costado, luces en
tiempo real, rayos X) está en el historial de Git (commit `007ad06`).

## La regla que salió de la 0.99.20
**En plena partida no se fabrica ni se lee nada:** una malla, un material, un sombreador o un sonido que aparece por primera vez se lee del disco, se sube a la placa y ese cuadro tarda el doble o el triple. El dueño lo vio como
«cuando aparecen los enemigos baja a 20–25 y después se estabiliza en 47–50». Todo se carga y se dibuja una vez detrás de la foto de carga (`ui/cargando.gd`), y los efectos salen de grupos fijos.

## Qué producía los tirones
| Causa | Arreglo |
|---|---|
| Cada rival que reaparecía sorteaba ropa nueva: un cuerpo entero fabricado y subido en ese cuadro | conserva la suya toda la partida (`ropa.gd`, `figura.gd`) |
| El modelo del arma se volvía a leer del disco al aparecer un rival o soltarla | se lee una vez (`firearm.gd`) |
| Cada recarga de cualquiera rehacía los cargadores del chaleco | se esconde el que se sacó |
| La granada compilaba su sombreador en cada explosión | grupos fijos, calentados al cargar |
| Hasta 48 marcas de bala y 200 manchas de sangre, cada una un dibujo | tres dibujos en total (`fx.gd`, `c90_blood.gd`) |
| El goteo de sangre tiraba hasta 108 rayos por cuadro; varios cuerpos caían en el mismo cuadro; varios rivales pensaban en el mismo cuadro | repartido |
| Todo golpe cuerpo a cuerpo de cualquiera frenaba el juego 45–60 ms a propósito | sacado |
| Al reaparecer, el cuerpo repetía la caída entera sin mostrarla (2 ms) | arranca parado (`c90_actor.gd › revivir`) |
| Un error del motor que se escribía una vez por segundo (un color de sangre que ya no existía) | sacado |
| Un aviso por cada nodo creado se sumaba en cada partida y no se sacaba nunca | sacado |

Medido en el contenedor (`tests/tirones.tscn`, solo, cuadros con más de 6 ms de cuentas en 35 s de duelo 5 contra 5): galería 50 → 6 · terraza 43 → 8. **Sin medir en el teléfono.**

## MEDIR en el Z2356 (foto del dueño, 28/12/2026, NATIVA, detalle 50 %, versión anterior a la 0.99.22)
| Lugar | FPS | Dibujos |
|---|---|---|
| Galería | 32,5 | 103 |
| Estación | 44,6 | 77 |
| Cocheras | 44,7 | 109 |
| Pasillo de hotel | 45,4 | 70 |
| Terraza con mira | 48,0 | 100 |
| Bowling | 45,9 | 76 |
| Banco | 45,1 | 82 |
| Restaurante | 42,9 | 71 |
| Oficinas | 41,0 | 83 |
| **Promedio** | **43,3** | **86** |

Peor tirón, 40 ms. Qué frena (oficinas, 24,6 ms): el mapa 7,3 ms; 3 rivales 4,9; los botones 3,1; brazos y arma 2,6. A 720 no mejora nada: ahí manda el procesador.

**Lo que se hizo con eso (0.99.22, medido en el contenedor, sin medir en el teléfono):** la altura del piso, la pose de la caída y los dedos dejaron de calcularse en cada cuadro; de lejos los cuerpos se simplifican antes en placas viejas (`segun_distancia.gd › CADA_VIEJO`);
la cuenta de qué se ve por las puertas cuesta un tercio (0,95 → 0,30 ms), con el mismo resultado en 3.200 vistas. Duelo 5 contra 5 en la galería: 4,79 y 4,61 → 4,17 y 3,66 ms por cuadro; el 5 % peor, 7,0 → 5,6 ms.

## Moto G3 (contado por el dueño, 28/12/2026, sin foto de MEDIR; todavía no estaba publicada la 0.99.21)
60 FPS en casi todo el mapa y **en todas las calidades**; con unos 10 rivales baja a 30. Si la calidad no cambia nada, lo probable es que el límite sea el procesador (rivales) y no la placa. Falta confirmarlo con MEDIR.

## Un rival, antes y ahora (a 3 m)
| | 0.98 | 0.99.19 | 0.99.20 |
|---|---|---|---|
| Puntos del cuerpo que se doblan | 13.077 | 20.576 | 10.273 (6.185 y 3.997 de lejos) |
| Dibujos | 10 | 9 | 9 |

Torniquetes, inyecciones, venda, pistolera y ropa van en esa única malla. Los cargadores del chaleco son otra, de 420 puntos.

## Cómo medir
* En el teléfono: AJUSTES › IMAGEN › **MEDIR** (`systems/core/medir.gd`): siempre los mismos rivales; apaga una cosa por vez y dice qué frena.
* `tests/tirones.tscn -- <arena> duelo 5 35 6` (o `nightfall incursion 8 45 6`): cuadros lentos y qué pasaba. Correrla sola.
* `tests/costo_gente.tscn`: cuentas y dibujos por rival · `tests/visibles_torre.tscn`: lo que se dibuja por piso.
