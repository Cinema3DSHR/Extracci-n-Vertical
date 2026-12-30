# En línea: tiempo real entre jugadores (preparado, sin activar)

**Cuentas, compras, incursiones, rivales, ranking y eventos: `docs/SERVIDOR.md`.** Este documento es sólo de lo que mandaría cada jugador para ver a los demás. Está escrito y probado, pero **no se usa**: hoy se juega contra los rivales del edificio.
El proyecto viejo de Supabase (`dultoruyzkitfbyucoyi`) quedó pausado y sin uso; el actual está en `data/online.json`.

| Pieza | Dónde |
|---|---|
| Un solo WebSocket (protocolo Phoenix de Realtime) con canales privados por cuadrante | `systems/net/phoenix_socket.gd` |
| Salas de 10 | `find_match`, `room_ping`, `leave_room` (`supabase/migrations/`) |

## Tiempo real por cuadrantes
El mapa se divide en celdas de **12 m por piso** (Torre: 5 columnas × 5 pisos). Cada jugador sólo escucha lo cercano:

| Distancia | Qué manda / oye | Ritmo |
|---|---|---|
| **Lejos** (3+ celdas) | latido **global** de toda la sala (`g:mapa:sala`) | 1 cada 20 s (40 s quieto) |
| **Medio** (hasta 2 celdas) | latido de celda (`h:mapa:sala:piso_col`) | 1 cada 4 s (8 s quieto) |
| **Cerca** (1 celda o menos, y sólo si hay alguien a ≤ 2) | posición rápida (`c:mapa:sala:piso_col`) | 5 por segundo (1 quieto) |
| Disparo / explosión fuerte (≥ 17 m de ruido) | evento de ruido por el canal global | máx. 4 por segundo |
| **Pasos** | **no se mandan**: salen de la posición recibida (`RemoteGhost`) | — |

* La **posición activa el sonido**: el fantasma de cada jugador cercano calcula su velocidad y hace sonar pasos (sigilo, caminar, correr, tipo de piso) y avisa su ruido a la IA con la misma fórmula que el jugador (`Sfx.play` → `NoiseBus`). Los disparos lejanos suenan según su radio (pistola/fusil/DMR/francotirador).
* Mensajes compactos (posición en pasos de 5 cm, velocidad en décimas, banderas): ~60 bytes.
* Salas de hasta 20 (`max_players_room`); al unirse se saluda (`hello`) y los presentes responden con su posición para contar; si está llena se prueba la sala siguiente.
* Canales **privados**: sólo usuarios con sesión (políticas sobre `realtime.messages` para los prefijos `g:`, `h:`, `c:`); en el proyecto está activo «sólo canales privados», máximo 20 canales por cliente.

## Gasto (calculadora: `python3 tools/online_cost.py`)
Cuenta mensajes **enviados + entregados** (lo más caro; si Supabase cuenta sólo enviados, es menos). Límites oficiales (revisar antes de pagar): **Free** 200 conexiones, 100 mensajes/s, 2 M mensajes/mes · **Pro** (25 USD/mes) 500 conexiones, 500 mensajes/s, 5 M incluidos y 2,50 USD por millón extra.

| Escenario | Mensajes por partida | Pico msg/s en la sala | Partidas/mes en Free |
|---|---|---|---|
| 6 jugadores, 10 min | ~15 000 | 23 | ~130 |
| 10 jugadores, 10 min | ~32 000 | 47 | ~63 |
| 20 jugadores, 10 min | ~90 000 | 127 (¡pasa los 100/s de Free!) | ~22 |
| *Sin cuadrantes (todos a todos, 10 Hz), 10 jugadores* | *600 000* | — | *3* |

Lectura honesta: los cuadrantes ya gastan **~19 veces menos** que mandar todo a todos, pero Free alcanza para **pruebas y una comunidad chica** (unas 600 partidas-jugador al mes con salas de 10). Para salas de 20 hay que pasar a Pro o bajar el ritmo. Dónde se va el gasto (10 jugadores): posición rápida ~62 %, latidos de celda ~17 %, ruidos ~11 %, latido global ~10 %. **Palancas** si hace falta gastar menos: posición rápida de 5 a 3 por segundo con interpolación (−35 %), mandar sólo si cambió la velocidad o la dirección, salas de 12, latido global a 30 s.

## Qué se probó y qué NO
* ✔ Con pruebas automáticas (sin red): cuadrantes, vecinas, ritmos, mensajes compactos, protocolo Phoenix y la malla completa con un socket simulado (`red` y `malla` en `tools/run_tests.sh`).
* ✔ (0.34) En vivo, incluido Realtime: dos clientes en canales privados g:/h:/c: reciben 10/10 mensajes y un canal con prefijo ajeno es denegado; latencia mediana medida 50 ms en una corrida y 1567 ms en otra (desde el entorno de desarrollo, por proxy): falta medirla en teléfonos.

## Pendientes
Ver a los demás con el modelo real del operador, daño entre jugadores y rivales compartidos, y medir la latencia y el gasto con teléfonos.
