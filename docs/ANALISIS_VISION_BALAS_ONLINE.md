# Análisis: cajas, visión, láser, balas y online

Lectura del código tal como está hoy (no es una medición en partida; donde hay números salen de las constantes). Sirve de base para el modo online.

## 1. Las cajas tienen colisión, ¿y esconden?

| Objeto | Capa | Qué lo ve |
|---|---|---|
| Cajas, barriles, vidrios, paneles (`Destructible`) | **8** | frenan **balas** (máscara `1\|4\|8`), el **láser** (misma máscara), la **vista de los bots** (`1\|8`) y a los **personajes** (`mask 1\|8`) |
| Paredes y pisos (`TowerBuilder`) | 1 | lo mismo |
| Hitboxes de los personajes | 4 | las balas y el láser los golpean; la vista de los bots los **ignora** (se excluyen) |

Tamaños de colisión: caja de madera 0,75 × **0,62** × 0,75 · caja metálica 0,95 × **0,70** × 0,70 · barril 0,6 × **0,90** × 0,6.

**La vista de los bots** (`BotBrain._see`, `bot_brain.gd:100-114`): **un solo rayo** del ojo al **pecho** del objetivo (1,30 m de pie, 0,90 m agachado), más la niebla de humo. Alcance 17 m (8 m si el objetivo está agachado y quieto) y, en patrulla, sólo mira hacia donde está de frente.

Consecuencias:
* Un objetivo **agachado** (pecho a 0,90 m) detrás de una caja de **0,62 m** **sigue visible**: el rayo pasa por encima. Detrás de un barril de 0,90 m queda justo al borde.
* Si la caja se agranda "un poquito" (por ejemplo 0,95–1,0 m de alto), el rayo al pecho agachado **choca** y el bot **no ve** al jugador agachado, aunque sí lo escucharía (`NoiseBus`). De pie (pecho a 1,30 m) una caja baja no tapa nada.
* Como sólo se mira el pecho, **la cabeza asomada no cuenta**: hoy un bot no ve a quien se asoma por arriba de la caja con sólo la cabeza. Para que la cobertura sea justa habría que lanzar 2–3 rayos (cabeza, pecho, pelvis) y que baste uno limpio.
* La caja **se rompe** (60 hp la de madera, 220 la metálica, 45 el barril): al romperse deja de existir la colisión y el bot ve al instante.

## 2. Láser

`Actor._update_laser`: rayo desde la boca del cañón, hasta **40 m**, máscara `1|4|8` con áreas. **Se detiene en el primer objeto** (caja, pared, personaje) y el punto rojo se dibuja ahí. El láser **no atraviesa cajas** (la caja de madera sí la atraviesa una bala con suficiente penetración, el láser no; la metálica y el barril no las pasa ninguna bala: espesor 999). Está bien como está. Cuando la caja desaparece el láser sigue de largo en el cuadro siguiente.

## 3. Hasta dónde viaja la munición (edificio de costado)

* Todas las balas viajan en el plano z = 0. `Ballistics`: velocidad 200–560 m/s según el arma, vida máxima 2,5 s ⇒ **500 a 1.400 m**. El mapa mide ~120 m: **la bala cruza todo el edificio de izquierda a derecha** hasta que choque con algo de capa 1/4/8.
* **Le pega a un enemigo que vos no ves**, si no hay pared, piso o caja en el medio. La niebla de exploración (`fog_war`) es sólo un velo visual (`tower_builder.gd:844`): no frena el daño.
* El alcance del arma sólo baja el daño: pasado el alcance cae hasta la mitad a 2× el alcance.
* Partes finas (cabeza, cuello, brazos, piernas) las atraviesa con calibres potentes (penetración ≥ 2,5) y sigue; el torso sólo los calibres de ≥ 10. Una bala puede herir a dos personas alineadas.
* Las paredes del Abismo con `locked`/`shutter` son capa 1: frenan todo.

## 4. Online: qué pasa con alguien escondido detrás de una caja

Hoy no hay red (`docs/MULTIJUGADOR.md`). Reglas propuestas:

1. **El servidor decide qué ve cada jugador** (anti-wallhack): para cada par (observador, otro), 3 rayos desde el ojo del observador a **cabeza, pecho y pelvis**, máscara `1|8` + humo. Si **al menos uno** llega limpio, el otro es visible. Si ninguno, **el servidor no le manda la pose** (ni el láser, ni el arma). Detrás de la caja desaparece del cliente: no existe en su pantalla.
2. **Margen de aparición** de ~150 ms (se evalúa un poco antes con la velocidad) para que al pararse no "salte" de golpe; el cliente le hace un fundido corto.
3. **Si le disparo a la caja y se rompe** (la fase del `Destructible` es estado del servidor), el servidor reevalúa en ese mismo tick: el escondido pasa a visible. Los fragmentos son sólo visuales.
4. **Si se para, lo veo:** apenas su cabeza o pecho asoma por encima de la caja, un rayo queda limpio y aparece. Si se agacha otra vez, deja de enviarse.
5. **Sonido sí cruza:** pasos, recarga y disparos del escondido siguen llegando por `NoiseBus` (con dirección aproximada), así que hay información sin ver.
6. **Balas:** el servidor las simula contra los hitboxes reales, estén visibles o no (si le apunto a ciegas "a través del humo" y pasa por su cuerpo, le pego). El impacto viaja a todos los que lo pueden ver.
7. Para que la cobertura sea justa en online hay que pasar la vista de los bots a los 3 rayos y fijar la altura de las cajas (hoy 0,62–0,90 m).

## 5. Cámara de muerte online (sin cámara lenta)

Hoy `BulletTime` frena el tiempo del juego: en red no se puede. Propuesta:
* **Nunca se toca `Engine.time_scale`.** Tampoco se congela al resto.
* Al morir alguien, el servidor manda un evento compacto (hueso de entrada, tramo de la trayectoria, tipo de munición, semilla). Cada cliente que **ve el cuerpo** reconstruye el daño interno en su propia `AnatomyBody` y muestra el **corte de rayos X** (el estilo Sniper Elite o el círculo, ya elegibles) durante ~0,7 s sobre el cuerpo que cae, **mientras el juego sigue**.
* **Zoom corto** (FOV −8 % en ~0,25 s y vuelve) sólo para el que mató, sin mover la cámara de los demás.
* **Límite:** si hay varias muertes seguidas, sólo las **2–3 últimas** de la ventana de 2 s muestran rayos X; el resto, sangre y listo. Presupuesto de rendimiento medido con el analizador (1 ventana a la vez en gama baja).
* El replay completo con bala en vuelo y cámara lenta queda **sólo para el modo campaña/offline**.

## 6. Mapas

Torre Alfa (5 pisos + azotea, 26 sectores) y Abismo Vertical (8 pisos, 120 m) quedan **anotados como mapas del online** (`docs/ATLAS_MAPAS.md`). Sus datos siguen siendo los mismos; el modo se elige aparte.
