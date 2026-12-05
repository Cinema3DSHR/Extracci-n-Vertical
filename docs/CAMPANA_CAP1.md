# HISTORIA · Capítulo 1 «Llegada a la Torre» (Operación Meridiano)

Modo campaña jugable: **HISTORIA → Capítulo 1 → NORMAL / VETERANO**. Código en `systems/campaign/`, datos del nivel en
`Chapter1` (`systems/campaign/chapter1.gd`), voces en `data/campaign/voices.json` + `assets/audio/story/`.
Prueba automática: `tools/run_tests.sh campana`. Capturas: `tests/campana_shots.tscn`.

## Idea

Juegas como **SOMBRA**, un francotirador en la azotea del edificio de enfrente, **a 300 m** (`Chapter1.SNIPER_POS`). La vista es **siempre la mira**
(nunca se dibuja al tirador). Guías a **LOBO**, el operador en el terreno, desde el patio hasta la caja fuerte del último
piso y lo extraes en helicóptero desde la azotea. **CÓNDOR** es el piloto y el mando. El edificio es el mismo estilo de
torre vertical del modo extracción (pisos cortados, escaleras de mano), visto de frente desde lejos.

Tono: película de acción militar. Apertura con franjas de cine, placa de título y planos de cámara; radio en español
**latino neutro** (sin voseo) con jerga táctica corta; final con el helicóptero despegando.

## Controles

| Mira y rifle | Órdenes a Lobo (botones redondos a la izquierda) |
|---|---|
| Arrastrar: mover la mira · **regla graduada de AUMENTO** (derecha): deslizar hacia arriba acerca, ×3…×20 continuo (rueda del mouse) | **MARCAR**: tocar la escena agrega un punto a la ruta (no lo mueve) |
| **CONTENER** (Shift): ~5 s de pulso quieto; sin aire tiembla más (arco azul = aire) | **AVANZAR**: recorre los puntos en orden; si un punto está en otro piso va solo a la escalera y sube/baja |
| **DISPARAR** (espacio) · cerrojo 1,5 s (arco alrededor del botón) · cargador 5 | **ALTO**: se detiene (la ruta queda) · **SIGILO**: agachado, lento y silencioso |
| **RECARGAR** (R) · reserva 20 (NORMAL) / 12 (VETERANO) · **AJUSTAR** (E): pone la torreta de elevación a la distancia del telémetro | **BORRAR** la ruta · **LOBO**: centra la mira en él |

**Datos de tiro** (arriba a la derecha): distancia del **telémetro**, **viento** (flecha, m/s, con ráfagas), torreta de
**ELEVACIÓN** en milésimas y **CORREGIR**: cuánto falta compensar con las marcas de la retícula (↑ caída, ←/→ deriva).
La **retícula** está en milésimas en el primer plano focal (crece con el aumento; las marcas valen lo mismo siempre): cruz
fina hasta 10 mil, postes gruesos, marcas cada 1 mil (cada 2 a poco aumento) con números, medias milésimas abajo a mucho
aumento y punto rojo. En **NORMAL**, al CONTENER, un rombo rojo marca dónde pegaría la bala; en VETERANO no hay ayuda.

## Balística (`Sniper`, real: la bala es un proyectil que vuela)

- 7,62 × 51: sale a **850 m/s**, la frena el aire (arrastre cuadrático, k = 0,00068 1/m: a 300 m va a ~690 m/s) y cae
  con la gravedad. Cero a **100 m**: a 300 m pega **~0,5 m más abajo** (≈ 1,7 mil). Se compensa con las marcas o con
  AJUSTAR (torreta), que resuelve el ángulo exacto para la distancia medida.
- **Viento** cruzado (x) de ~2,6 m/s con ráfagas lentas: corre la bala según el tiempo de vuelo (~0,4 s a 300 m).
- **Adelantar** al que camina: en 0,4 s un guardia avanza ~0,6 m.
- La bala se integra en pasos de 2,5 ms con rayos por tramo; lo que toca decide qué sigue:
  - **Cuerpo**: daño según la velocidad que le queda (lo mortal lo decide la anatomía). Si **sale** del cuerpo sigue
    desde el orificio de salida con el 68 % de la velocidad, o con el 42 % y **deformada y desviada** si tocó hueso
    (`Injuries.process` → `exit`). Así le pega **al de atrás** (dos de un tiro) con lo que quedó de la bala.
  - **Madera** (troncos, palés, cajas, carretes) y destructibles blandos: la atraviesa, sale deformada, desviada y más lenta.
  - **Hormigón y metal**: la frena (chispa, polvo); en ángulo rasante (< 13°) **rebota** reflejada, deformada y lenta.
  - **Tambores vacíos** (x −11,5): se caen con estrépito y los guardias del patio van a mirar (distracción).
  - Cadenas de las trampas, barriles explosivos.

Reglas de Lobo (como los puntos tácticos de Black Veil): nunca contradice una orden, salvo para **defenderse**: si un
guardia lo ve y le dispara, se agacha y devuelve el fuego («¡Me vieron! ¡Cúbreme!»). Un punto imposible se descarta
(«Negativo, por ahí no paso»). Detrás de un **árbol** no lo ven de pie; detrás de un **arbusto**, sólo agachado.

## La bala (cámara lenta SÓLO cuando pega en un cuerpo)

1. **Errar** (pared, piso, aire): sin cámara lenta. La bala vuela en vivo; chispa, polvo y chasquido; el guardia cercano
   se pone alerta («Fallaste. Ahora está alerta»).
2. **Va a pegar en un cuerpo**: cuando le quedan ~0,11 s de vuelo (≈ 75 m) y el tramo que sigue entra en un cuerpo, el
   mundo se congela y la cámara toma la bala en vuelo (`BulletFx`): el proyectil de cobre girando por el estriado, la
   **onda de choque** (cono con el ángulo de Mach real, sen μ = 343 / v, que distorsiona el fondo con un borde
   brillante), **anillos de aire** que deja atrás y una estela de aire caliente. Viaja muy rápido y **se frena al
   acercarse**; la cámara va de tres cuartos detrás y al final se abre al costado para ver la entrada.
3. **Dentro del cuerpo** (`BulletTime` en modo francotirador, **en cada impacto, aunque no mate**): rayos X, piel que se
   abre, hueso que se quiebra, órganos y vasos perforados, sangre fina; la bala se aplasta o se desvía según lo que
   toca (el tiro de frente viaja en 3D dentro del cuerpo: no se aplana al plano).
4. **Dos de un tiro** (real, sin atajos): los guardias tienen **carriles de profundidad** (`lane` → `Actor.plane_shift`):
   la pareja de la puerta y la del P0 están uno detrás del otro; las patrullas del P2 se cruzan en carriles distintos.
   Si la bala sale del primero, sigue (deformada si tocó hueso) y la toma del segundo muestra la bala deformada
   («¡Dos de un tiro!»). Lobo avisa cuando la línea de la bala atraviesa a dos («Están alineados»).
Tocar la pantalla salta cualquier toma.

## Secuencia completa

| # | Momento | Qué pasa | Formas de resolverlo | Radio |
|---|---|---|---|---|
| 0 | **Apertura** | Franjas de cine, «OPERACIÓN MERIDIANO · Capítulo 1». Detrás de Sombra en su azotea (la torre a 300 m) → vuelo hasta el plano general de la torre → patio con el reflector y la patrulla → Lobo detrás del primer árbol. La mira se cierra sobre él. | Tocar salta | Cóndor: contexto (agente perdido, disco con nombres). Lobo: «Tú eres mis ojos». Cóndor: briefing. Lobo: «Márcame la ruta» |
| 1 | **Patio** (x −46…0) | Patrulla que va y viene **bajo un reflector colgado**; patio de carga con árboles papercraft, arbustos, contenedores apilados, palés, tambores, cajas, carretes, generador, garita, autoelevador, barreras y bolsas de arena. | a) disparo limpio cuando está lejos del resto · b) **cortar la cadena del reflector** cuando pasa debajo · c) dejarlo pasar con SIGILO detrás de los arbustos | «Mira esa carga colgando…» (al mirar la trampa) · «Ahora. Es el momento» (guardia debajo) · «Qué manera más dolorosa de morir» |
| 2 | **Puerta** (x −3…0) | **Pareja que conversa** hombro con hombro (uno detrás del otro para la mira); cada 14 s uno se va a fumar y vuelve. | a) esperar a que se separen y matar uno y después el otro · b) **dos de un tiro** mientras charlan · c) **tirar los tambores vacíos** (x −11,5): estrépito y los dos van a mirar, la puerta queda libre | «Todavía no. Están juntos. Espera a que se separen» · «Ahora…» · «Están alineados…» |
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
* Ruidos: tambores vacíos derribados (guardias del exterior a ≤ 26 m), explosión, caída de una trampa (≤ 14 m del piso), impacto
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
