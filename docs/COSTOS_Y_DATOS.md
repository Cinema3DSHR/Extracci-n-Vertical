# Datos para analizar el gasto (juego ↔ Supabase)

Pensado para pasárselo a otra IA o a una persona y decidir **si conviene pagar Supabase Pro u otro servicio**. Todo lo de abajo sale del código (`systems/net/online.gd`, `supabase/*.sql`); las cifras de uso son estimaciones de `tools/online_usage.py` (sin tiempo real) y `tools/online_cost.py` (con tiempo real). Los límites de Supabase hay que confirmarlos en https://supabase.com/pricing y https://supabase.com/docs/guides/realtime/limits antes de decidir.

## 1. Modo actual (el que sale en la APK)
Cada jugador juega **su propia partida contra la IA** en el teléfono. El servidor guarda cuenta, progreso, logros y ranking. **No hay tiempo real** (`app_config.realtime_enabled = false`), **no hay salas con humanos**, no hay contador de jugadores (`fake_online_enabled = false`). Cuando el dueño lo decida se enciende el tiempo real con una fila de configuración; no hace falta una APK nueva.

## 2. Inventario de llamadas (todas HTTPS a `*.supabase.co`, con el JWT del usuario)
| Cuándo | Llamada | Tamaño aprox. | Frecuencia |
|---|---|---|---|
| Abrir la app con sesión | `POST /auth/v1/token?grant_type=refresh_token` | 1 KB | 1 por apertura (+1 por hora abierta) |
| Idem | `GET /rest/v1/profiles` (nombre e ID) | 0,3 KB | 1 por apertura |
| Idem | RPC `get_save` | 1–16 KB (el perfil) | 1 por apertura |
| Idem | RPC `client_config` | 0,1 KB | 1 por apertura |
| Idem | `flush_outbox` (partes pendientes) | 0 si no hay | 1 por apertura |
| Guardar el perfil (comprar, vender, salir/volver de partida) | RPC `put_save` (revisión + JSON) | 1–16 KB | se junta: 1 subida cada 15 s sin cambios; ≈3 por partida |
| BUSCAR PARTIDA | RPC `find_match` | 0,3 KB | 1 por partida |
| Fin de partida | RPC `submit_result` (con `uid` anti-duplicado) | 0,3 KB | 1 por partida (reintenta si no hay red) |
| Fin de partida con logro | RPC `unlock_achievements` | 0,2 KB | ≈ 0,5 por partida |
| Pantalla RANKING / CUENTA | `top_players`, `my_rank`, `GET achievements` | 2–8 KB | a demanda |
| (sólo si `show_count` o `realtime`) | RPC `ping_online` | 0,1 KB | 1 por minuto |
| (sólo con tiempo real) | WebSocket Realtime, canales privados g:/h:/c: | ver `tools/online_cost.py` | ver §5 |

## 3. Qué se guarda (base de datos)
`profiles` (1 fila por jugador, `save` jsonb ≤ 16 KB), `rankings` (1 por jugador y temporada), `matches` (1 fila ≈ 0,25 KB por partida, con `uid` único), `achievements` (≤ 9 por jugador), `rooms`/`room_members`/`online_presence` (sólo se usan con tiempo real), `app_config` (sin acceso del cliente). Sin archivos ni imágenes (Storage no se usa).

## 4. Estimación mensual sin tiempo real (`python3 tools/online_usage.py`)
| Jugadores activos | Partidas/día c/u | Partidas/mes | Llamadas/mes | Salida | Base de datos |
|---|---|---|---|---|---|
| 100 | 3 | 9 000 | 77 k | 0,07 GB | 3 MB |
| 1 000 | 3 | 90 000 | 765 k | 0,7 GB | 29 MB |
| 5 000 | 3 | 450 000 | 3,8 M | 3,5 GB | 147 MB |
| 20 000 | 3 | 1,8 M | 15 M | 13,9 GB | 586 MB |
| 50 000 | 1 | 1,5 M | 22 M | 24 GB | 732 MB |

Con los límites publicados (Free: 500 MB base, 5 GB salida, 50 000 usuarios activos/mes; Pro 25 USD: 8 GB base, 250 GB salida, 100 000 usuarios): **Free alcanza hasta unos 5 000–10 000 jugadores activos**; arriba de eso o por «pausa por inactividad» conviene Pro. El pico de llamadas es muy bajo (decenas por segundo con decenas de miles de jugadores).

## 5. Con tiempo real (humanos contra humanos), `python3 tools/online_cost.py`
Mensajes enviados + entregados: ≈ 15 000 por partida de 6, 32 000 de 10 y 90 000 de 20 (pico 127 msg/s > 100/s de Free). Con 2 M de mensajes en Free: unas 60 partidas de 10 al mes; en Pro (5 M incluidos y 2,50 USD por M extra) cada 1 000 partidas de 10 cuestan ≈ 70 USD de extra. **El tiempo real es lo único caro**: por eso está apagado.

## 6. Resiliencia (no se pierde ni se duplica nada)
* El perfil se escribe en un archivo temporal y se reemplaza de un golpe (con copia `.bak`): un corte de luz o cierre no lo daña.
* Al salir a la partida se anota «partida abierta» junto con lo que sale del depósito, en un solo guardado. Si el juego se cierra, al abrirlo se detecta, **se pierde lo que se llevaba** (igual que morir) y cuenta como abandono; no se devuelve nada (si se devolviera, cerrar el juego al morir sería una trampa).
* La extracción (devolver sobrantes + cobrar botín + cerrar la partida) es **un solo guardado**.
* La partida corre en el teléfono: **perder la conexión no la afecta**. El parte de resultado se anota en disco (`online_pendiente.json`) y se envía solo cuando vuelve la red; el servidor lo cuenta una sola vez (`uid`).
* Las subidas del perfil a la nube se reintentan cada minuto si falló la red; si el teléfono sube una revisión vieja el servidor la rechaza (no pisa lo nuevo).
* Una venda o botiquín a medio usar no vuelve entero al depósito (se da por gastado).
* Al perder el foco (llamada, otra app) la partida se pausa sola.

## 7. Texto para pasarle a otra IA
> Soy desarrollador de un juego Android (Godot). Backend: Supabase (Auth email+contraseña, Postgres con RLS, funciones RPC). Modo actual: sin tiempo real; por jugador por día hay ≈1,5 aperturas y N partidas; cada partida = 1 `find_match`, 1 `submit_result`, ≈3 `put_save` (1–16 KB), ≈0,5 `unlock_achievements`; cada apertura = ≈6 llamadas (≈9 KB). Base: 1 fila de perfil (≤16 KB) por jugador + 0,25 KB por partida. Futuro opcional: tiempo real por cuadrantes (≈32 000 mensajes por partida de 10 jugadores). Con estos datos y los precios vigentes de Supabase Free/Pro (y alternativas como Firebase, Appwrite, PocketBase en VPS), calculá para 1 000, 10 000 y 50 000 jugadores activos al mes el costo mensual y cuándo conviene cambiar de plan o de servicio.

## 8. Cambiar la configuración (SQL en el panel de Supabase)
`update app_config set value='true'::jsonb where key='realtime_enabled';` (humanos en tiempo real) · `fake_online_enabled` (mostrar número de jugadores en el menú) · `fake_online_target` · `bots_enabled` (relleno de la sala) · `capacity` (jugadores por sala).

## 9. Medir en vez de estimar
`python3 tools/online/supabase_usage.py` (sólo lectura, sin datos personales): tamaño de la base, cuentas activas, partidas de 24 h y 7 días, configuración y llamadas por ruta si el plan guarda registros (Free: 1 día). Correrlo el mismo día de cada prueba. Los mensajes de Realtime se ven en Supabase → Usage → Realtime Messages (antes y después de la prueba, anotando los minutos jugados).
Referencia de otro proyecto con tiempo real medido (Dream Racing, 15/10/2026): 24 000–54 000 mensajes por jugador-hora en el peor caso y ≈ 62 USD por 1 000 jugador-horas en Pro; ese proyecto encontró que consultar la lista de conectados por HTTP cada 2 s era su gasto de salida mayor.
