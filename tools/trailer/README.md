# Tráiler: la IA jugando, filmada con las cámaras del juego

Sin las 60 máquinas: Godot graba en el contenedor (`--write-movie`). Los videos **no** van al repositorio. Todo se corre desde una carpeta de trabajo de afuera.

1. **Grabar tomas:** `tests/trailer.tscn` (los argumentos están arriba del guion). `nightfall` = raid; `mer_*` = partida rápida; `azotea` = llega el helicóptero; `menus` = armería y equipo (a 2400×1080). El 10.º argumento `botin` hace que saquee más.
   Cada toma deja `X.avi` y `X.jsonl` (qué pasa en cada décima).
2. **Elegir:** `linea.py X.jsonl` (una letra por segundo: F tira, v ve a alguien, P corta el ángulo, L saquea, c cubierto o asomado, r corre; `+` = baja) y `hoja.sh hoja.jpg X:desde:hasta` (fotos con el tiempo en décimas).
3. **Montar:** `montar.py plan.txt salida.mp4`. `plan.txt` es el del tráiler del 29/12/2026 (3:19). La música es propia (`musica.py`), sin gastar en ningún servicio; el sonido es el del juego.
