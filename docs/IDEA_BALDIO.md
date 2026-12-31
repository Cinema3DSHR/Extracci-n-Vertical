# Idea: terreno baldío con pastizal alto (dueño, 31/12/2026)

Mapa chico para OPERACIONES: terreno cerrado con un cerco de bloques grises, pasto alto que esconde a los operadores y pilas finas de tablones de pino atravesadas a las bases (dibujo del dueño). Sin viento: el pasto sólo se mueve cuando pasa alguien. **Es una prueba: no está en el juego.**

- Prueba: `tools/pasto/baldio.gd` (24 × 36 m, 10 pilas) y `tests/pasto_prueba.tscn -- <carpeta> <avion|hojas|tarjetas>` (`hojas clip` con `--write-movie`: video).
- **Hojas macizas, no tiras recortadas como las del guilli:** las tiras se tapan unas a otras y todas se pintan.
- Una mata repetida unas 4.300 veces por instancias, en lotes de 6 m; a más de 6,5 m, una mata más simple y del mismo alto (que lejos también tape).
- Se abre por donde pasa cada uno y vuelve sola en unos 2 s (hasta 24 lugares a la vez, en el sombreador).

## Medido en el contenedor (1280 × 720, sin placa; mismos cuatro operadores a la vista, 31/12/2026)
| | Dibujos del mapa y el arma | Triángulos en total | Tiempo por cuadro |
|---|---|---|---|
| Avión | 10 | 88–92 mil | 48–51 ms |
| Pastizal, hojas macizas | 31–45 | 113–121 mil | 52–60 ms |
| Pastizal, tiras como el guilli (primera versión, más densa) | 49–75 | 100–107 mil | 116–130 ms |

Sirve para comparar, no dice los FPS del Z2356: **sin medir en el teléfono.**

## Falta para que sea un mapa
Que los rivales tampoco vean a través del pasto, sonido al rozarlo, luz horneada de verdad, aparición de los equipos, caminos y validador, y medirlo en el teléfono.
