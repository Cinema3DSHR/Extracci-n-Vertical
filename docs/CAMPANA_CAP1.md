# HISTORIA · Capítulo 1 «Llegada a la Torre» (Operación Meridiano)

Modo campaña jugable: **HISTORIA → Capítulo 1 → NORMAL / VETERANO**. Código en `systems/campaign/`, datos del nivel en
`Chapter1` (`systems/campaign/chapter1.gd`), voces en `data/campaign/voices.json` + `assets/audio/story/`.
Prueba automática: `tools/run_tests.sh campana`. Capturas: `tests/campana_shots.tscn`.

## Idea

Juegas como **SOMBRA**, un francotirador en un piso alto del edificio de enfrente. La vista es **siempre la mira**
(nunca se dibuja al tirador). Guías a **LOBO**, el operador en el terreno, desde el patio hasta la caja fuerte del último
piso y lo extraes en helicóptero desde la azotea. **CÓNDOR** es el piloto y el mando. El edificio es el mismo estilo de
torre vertical del modo extracción (pisos cortados, escaleras de mano), visto de frente desde lejos.

Tono: película de acción militar. Apertura con franjas de cine, placa de título y planos de cámara; radio en español
**latino neutro** (sin voseo) con jerga táctica corta; final con el helicóptero despegando.

## Controles

| Mira | Órdenes a Lobo |
|---|---|
| Arrastrar: mover la mira · AUMENTO: ×2/×4/×8 (rueda del mouse) | **MARCAR**: tocar la escena agrega un punto a la ruta (no lo mueve) |
| **CONTENER**: menos balanceo (Shift) | **AVANZAR**: recorre los puntos en orden y se detiene en el último; si un punto está en otro piso va solo a la escalera y sube/baja |
| **DISPARAR** (espacio) · cerrojo 1,4 s · cargador 5 | **ALTO**: se detiene (la ruta queda) · **SIGILO**: agachado, lento y silencioso |
| **RECARGAR** (R) · reserva 20 (NORMAL) / 12 (VETERANO) | **BORRAR** la ruta · **LOBO**: centra la mira en él |

Reglas de Lobo (como los puntos tácticos de Black Veil): nunca contradice una orden, salvo para **defenderse**: si un
guardia lo ve y le dispara, se agacha y devuelve el fuego («¡Me vieron! ¡Cúbreme!»). Un punto imposible se descarta
(«Negativo, por ahí no paso»). Detrás de un **árbol** no lo ven de pie; detrás de un **arbusto**, sólo agachado.

## La bala (cámara lenta SÓLO cuando pega en un cuerpo)

1. **Errar** (pared, piso, aire): sin cámara lenta. Chispa, polvo y chasquido; el guardia cercano se pone alerta
   («Fallaste. Ahora está alerta»).
2. **Pegar en un cuerpo** (`Sniper`): la bala NO se ve salir del cañón. Aparece en pleno vuelo, girando sobre su eje
   con una estela, el mundo casi congelado; viaja muy rápido y **se frena al acercarse**; la cámara va de tres cuartos
   detrás y al final se abre al costado para ver la entrada.
3. **Dentro del cuerpo** (`BulletTime` en modo francotirador, **en cada impacto, aunque no mate**): cámara súper lenta,
   rayos X: piel que se abre, hueso que se quiebra, órganos y vasos perforados, sangre fina, la bala que se aplasta en
   hongo o se desvía. Cabeza/ojo, corazón, pelvis/testículos y piernas usan la anatomía real del juego.
4. **Dos de un tiro**: si otro guardia está pegado detrás (pareja que charla, a menos de 1,8 m, misma altura) y el tiro
   es a cabeza, cuello o torso, la bala lo atraviesa: primero la toma del primero, después la del segundo
   («¡Dos de un tiro! Eso fue espectacular»). Lobo avisa cuando están alineados en la mira.
Tocar la pantalla salta cualquier toma.

## Secuencia completa

| # | Momento | Qué pasa | Formas de resolverlo | Radio |
|---|---|---|---|---|
| 0 | **Apertura** | Franjas de cine, «OPERACIÓN MERIDIANO · Capítulo 1». Plano general de la torre → patio con el reflector y la patrulla → Lobo detrás del primer árbol. La mira se cierra sobre él. | Tocar salta | Cóndor: contexto (agente perdido, disco con nombres). Lobo: «Tú eres mis ojos». Cóndor: briefing. Lobo: «Márcame la ruta» |
| 1 | **Patio** (x −46…0) | Patrulla que va y viene **bajo un reflector colgado**; 6 árboles, 5 arbustos, auto rojo. | a) disparo limpio cuando está lejos del resto · b) **cortar la cadena del reflector** cuando pasa debajo · c) dejarlo pasar con SIGILO detrás de los arbustos | «Mira esa carga colgando…» (al mirar la trampa) · «Ahora. Es el momento» (guardia debajo) · «Qué manera más dolorosa de morir» |
| 2 | **Puerta** (x −3…0) | **Pareja que conversa**; cada 14 s uno se va a fumar junto al auto y vuelve. | a) esperar a que se separen y matar uno y después el otro · b) **dos de un tiro** mientras charlan · c) **disparar al auto**: suena la alarma y los dos van a mirar, la puerta queda libre | «Todavía no. Están juntos. Espera a que se separen» · «Ahora…» · «Están alineados…» |
| 3 | **P0 · Recepción** | Otra pareja que charla (uno patrulla hasta x 16); **operario junto a dos barriles**; patrulla de la escalera (x 26–31). | barriles = explosión (mata al operario, pero se oye en todo el piso) · pareja igual que la puerta | «Estoy adentro» · «¡Eso se oyó en todo el edificio!» |
| 4 | **P1 · Depósito** | Sube por la escalera de mano (x 33). Centinela **de espaldas** (x 27); patrulla bajo una **carga colgada** del aparejo (x 17); guardia de la escalera (x 5,5) que mira a los dos lados. | carga = trampa · centinela fácil · el de la escalera hay que esperar que gire | «Subiendo» |
| 5 | **P2 · Servicios** | Dos patrullas **que se cruzan** sobre un **tanque de gas** (x 15); guardia del fondo. Al pasar x 7: «**Escucho pasos a las doce. ¿Ves algo?**» → si hay alguien cerca Lobo dice «Contacto. Enemigo al frente»; si no, Sombra: «**Negativo. No hay nada. Sigue.**» | alineados al cruzarse (dos de un tiro) · barril con los dos encima | footsteps / nothing / enemy |
| 6 | **P3 · Bóveda** | Guardia mirando la caja fuerte (x 6,5), patrulla bajo una **lámpara industrial** (x 16). Lobo llega a la caja (x 2,6) y la abre en **7 s** (se pausa si lo atacan): diales y apertura. | cubrirlo mientras trabaja | «Llegué a la caja fuerte. Cúbreme…» · «Tengo el disco» · Cóndor: «Dos minutos para la azotea» |
| 7 | **Azotea** | Sube por x 30. Patrulla (x 9–20) y vigía que gira (x 25). El helicóptero llega **35 s** después de tener el disco. | despejar y llevar a Lobo al helipuerto (x 7) | «Azotea. Despéjame la zona» · «Estoy sobre la azotea. Sube, Lobo» |
| 8 | **Final** | Lobo sube, el helicóptero despega, cámara abierta, «MISIÓN CUMPLIDA», resumen (tiempo, bajas, trampas, dos de un tiro, puntería) con REINTENTAR / HISTORIA. | — | «Paquete a bordo. Buen trabajo, Sombra» |

**Falla**: si Lobo muere («Perdimos a Lobo. Aborten la misión»).

### Reglas de la IA en la historia
* Cada guardia tiene una **rutina** (`BotBrain.route`: puntos con espera y hacia dónde mira); no sale a saquear.
* **Cuerpo descubierto**: un guardia que patrulla y ve un cadáver (≤ 9 m, su piso, vista libre) va a mirar; la primera vez
  Lobo avisa «Encontraron un cuerpo…». Por eso conviene esperar a que una pareja se separe.
* Ruidos: alarma del auto (guardias del exterior a ≤ 26 m), explosión, caída de una trampa (≤ 14 m del piso), impacto
  errado cerca.
* Dificultad: NORMAL = rivales nivel 3, Lobo 140 de vida, 20 balas; VETERANO = nivel 7, 100 de vida, 12 balas.

## Voces (ElevenLabs)

42 frases, `eleven_multilingual_v2`, voces de la biblioteca en español latino neutro: **Lobo** = Miguel (grave), **Sombra**
= George (calmo, cinematográfico), **Cóndor** = El Faraón (mando militar). Filtro de radio aplicado al generarlas.
Regenerar lo que falte: `python3 tools/audio/campaign_voices.py` (plan) / `--generar` (gasta y anota en
`docs/audio/elevenlabs_ledger.jsonl`). La primera versión con acento argentino se descartó a pedido del dueño.

## Pendiente / ideas para analizar
* Música propia por tramos (hoy: dos efectos de película, apertura y victoria).
* Más tomas de la apertura (dron rodeando la torre) y escena del agente perdido para el capítulo 2.
* Medallas por capítulo (sin alarma, sólo trampas, dos de un tiro) y guardar el capítulo completado en el perfil.
* La bala del francotirador usa la anatomía recorrida en x (de frente o de espaldas, inclinada hacia el fondo) para que
  sirvan las zonas finas (ojo, dientes, pelvis); no es la dirección geométrica exacta desde el otro edificio.
