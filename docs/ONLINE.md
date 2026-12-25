# En línea: perfil, ranking y tiempo real (Supabase)

Proyecto Supabase: `dultoruyzkitfbyucoyi` (Extracci-n-Vertical, us-east-1, plan Free). Todo es **opcional**: con el modo en línea apagado (por defecto, `Settings.online`) o sin red, el juego es idéntico al de siempre.

## Qué hay
| Pieza | Dónde | Para qué |
|---|---|---|
| Esquema SQL | `supabase/migrations/*.sql` (en orden, idempotentes; se prueban con `tools/online/sql_test.sh` y el flujo «SQL · prueba de migraciones») | Tablas `profiles`, `rankings`, `matches`; seguridad por filas (RLS); funciones `ensure_profile`, `set_name`, `submit_result`, `top_players`, `my_rank`; políticas de los canales privados de Realtime. |
| Sesión | `systems/net/online.gd` (autoload `Online`), `supabase_api.gd` | Usuario **anónimo** de Supabase Auth (sin registro, se guarda el refresh token en `user://online_session.json`), perfil, ranking. Renueva el token solo. |
| Tiempo real | `phoenix_socket.gd`, `interest_grid.gd`, `net_mesh.gd`, `remote_ghost.gd` | Un solo WebSocket (protocolo Phoenix de Realtime) con canales privados por cuadrante. |
| Pantalla | `ui/ranking_screen.gd` (botón RANKING del menú) | Tu puesto, los 50 mejores, cambiar nombre. |
| Configuración | `data/online.json` | URL y clave **anon** (pública por diseño). **Nunca** poner la `service_role`. |

## Ranking y perfil (REST, sólo al terminar la partida)
* El cliente manda `submit_result(mapa, resultado, bajas, botín, segundos)`; el servidor **limita** lo que puede valer (60 bajas, 200 000 de botín, 15 s–2 h), rechaza partidas a menos de 20 s una de otra y calcula los puntos: extracción `100 + 5·bajas + botín/100`, muerte `2·bajas − 10`, abandono `−15` (nunca baja de 0). Es a prueba de errores, **no de tramposos**: el cliente informa lo que pasó; para ranking competitivo serio haría falta que el servidor valide partidas (pendiente).
* RLS: cada usuario sólo lee su propio perfil/ranking/partidas; no hay políticas de insert, así que todo se escribe por las funciones. La tabla de posiciones sale de `top_players` (sin datos privados). La clave anon sin usuario no puede llamar a ninguna función.
* Costo: 1 llamada por partida + abrir el ranking. Despreciable.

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
* ✔ En vivo contra el proyecto (desde Godot, con red): registro anónimo, perfil, ranking, rechazo de partidas seguidas, lectura propia por RLS, función denegada sin sesión (`tests/online_live.tscn`, parte REST).
* ✔ Con pruebas automáticas (sin red): cuadrantes, vecinas, ritmos, mensajes compactos, protocolo Phoenix y la malla completa con un socket simulado (`red` y `malla` en `tools/run_tests.sh`).
* ✔ (0.34) En vivo, incluido Realtime: dos clientes en canales privados g:/h:/c: reciben 10/10 mensajes y un canal con prefijo ajeno es denegado; latencia mediana medida 50 ms en una corrida y 1567 ms en otra (desde el entorno de desarrollo, por proxy): falta medirla en teléfonos.
* ✘ (nota previa, ya superada) No se creía posible probar el WebSocket. Falta ver en un teléfono/PC: unirse a canales privados (las políticas de `realtime.messages` no se verificaron), latencia real y fantasmas moviéndose. Para probarlo: `godot --headless --path . tests/online_live.tscn` en una PC con internet (imprime `OK …` con latencias) y luego dos teléfonos con «Modo en línea» encendido en Configuración.

## Pendientes
Validar partidas en el servidor (anti-trampa), ver a los demás con el modelo real del operador (hoy es un muñeco liviano), daño entre jugadores y bots compartidos, matchmaking por nivel, temporadas (columna `season`), cálculo real de gasto con la telemetría del juego (`NetMesh.stats`), pasar a Pro cuando haya jugadores.


## Cuentas, salas y administración (0.34)
* **Cuenta:** correo + contraseña (mín. 8), usuario único, ID de jugador desde 10001. Progreso y logros viven en el servidor (`profiles.save`, `achievements`).
* **Salas:** `find_match(modo, mapa)`; 10 por sala; los de más van a otra. Relleno con operadores del lado del cliente (no consumen Realtime).
* **Ajustes del dueño (SQL en el panel de Supabase):** `update app_config set value='250' where key='fake_online_target';` · `fake_online_enabled` = `false` para mostrar sólo el número real · `bots_enabled` = `false` para no rellenar · `capacity` = tamaño de sala.
* **Aviso honesto:** el relleno sin etiqueta y el contador ficticio pueden considerarse engañosos (tiendas de apps, consumidor). Los resultados los informa el cliente (se puede hacer trampa; hay topes). Humano contra humano: el daño aún no se sincroniza.
* **Supabase Pro** aporta: sin pausa por inactividad, más mensajes y conexiones simultáneas de Realtime (Free: 100 msg/s, 200 conexiones), copias de seguridad diarias, más base de datos y ancho de banda. Hasta ~10 jugadores simultáneos Free alcanza; salas de 20 o varias salas a la vez, pasar a Pro.
* **Historia:** sólo un botón deshabilitado; falta diseñar escenas y la colaboración francotirador-operador.

## El día de NIGHTFALL (0.99)
* **Qué hace:** una fila por fecha en `public.nightfall_dias` dice qué abunda ese día en la torre, cuántas valijas caen, si los ascensores andan y qué paga de más un comprador. El juego la pide con la
  función `nightfall_dia()` sólo si hay sesión iniciada; si no hay red, sesión o fila, el día sale de la fecha y es el mismo para todos (`systems/modes/dia.gd`). Los valores fuera de rango se recortan en el teléfono.
* **Cómo se carga un día** (panel de Supabase → SQL):
  `insert into public.nightfall_dias (dia, datos) values ('2026-12-31', '{"id":"oro","n":"FIN DE AÑO","t":"El banco quedó sin custodia.","valijas":5,"mult":1.3,"pedido":["whisky",3,3.0]}');`
  Las claves están explicadas en la cabecera de `supabase/migrations/20261225000000_nightfall_dia.sql`. La tabla no se lee directo: sólo por la función.
* **Estado:** migración escrita y probada en un Postgres local (`tools/online/sql_test.sql`). **No está aplicada:** el proyecto del juego está pausado y el plan gratis admite dos proyectos activos, que hoy son los de
  Black Veil. Lo decide el dueño.
