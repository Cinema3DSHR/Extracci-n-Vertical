# Auditoría de poses del operador (C90): brazo dentro del torso y arma atravesando el cuerpo

> **24/12/2026 (0.94):** la postura de combate cambió (operador casi de frente), así que las cifras de abajo son de antes. Lo que marca hoy el auditor: patada a la puerta (arma 7,5 cm), golpe con la pistola (6,5), recarga de pistola (arma 6,0 en la funda, a propósito; mano izquierda 5,2), culatazo (3,8), agachado hacia atrás a la derecha (3,7).

Pedido del dueño (14/12/2026): «revisá cada animación… a veces se gira el centro y no el hombro y se mete el brazo dentro del torso…
hay acciones que deben soltar el fusil para dar un golpe o arrastrar… apuntar con el fusil sólo si la animación lo permite; si no,
el fusil a la espalda».

**Todo lo de este documento está medido en el contenedor (Godot 4.7.2 sin pantalla, 30 cuadros por segundo). No se probó en el teléfono.**

## 1. Cómo se mide

* `tests/anim_audit.tscn` reproduce cada clip del registro (`c90_anim_set.ROLES`, 129 en total con las 36 muertes) y cada procedimiento
  del laboratorio (recargas, hombro izquierdo, puertas, mochila, tendido, culatazo, arrastre, RCP…), con el operador y su fusil.
  ```
  godot --headless --fixed-fps 30 --path . tests/anim_audit.tscn -- <salida.md> [filtro] [--trace]
  ```
  Para resultados limpios, correr cada caso por separado con el filtro: corridos en fila, algunos heredan el estado del anterior.
* `tests/anim_audit_probe.gd` es un modificador del esqueleto que va **último**, después de la animación, el IK y la corrección
  de brazos, y lee la pose FINAL de cada cuadro:
  * **brazo:** puntos del húmero (desde el 35 %), del codo, del antebrazo y de la mano, contra el torso. El torso es una elipse
    sobre cada hueso de la columna, medida sobre la malla del operador con chaleco (Spine1: 0,20 m de ancho, 0,215 m adelante y
    0,145 m atrás) menos el radio del brazo.
  * **arma:** 13 puntos de la culata a la boca (sin los primeros 22 cm, que apoyan en el hombro), contra el torso, la cabeza y los
    muslos.
  * Se marca un caso cuando algo entra más de **2 cm**. No se cuenta el primer décimo de segundo, donde el laboratorio corta de golpe
    desde el clip anterior.
* `tests/anim_audit_shot.tscn` saca tres vistas del cuadro peor (de frente, desde arriba y de costado):
  ```
  xvfb-run -a godot --path . --rendering-driver opengl3 tests/anim_audit_shot.tscn -- <carpeta> "clip@seg,proc:x@seg"
  ```

## 2. Qué se encontró y qué se corrigió

| Problema | Causa | Corrección |
|---|---|---|
| Codo hacia atrás y brazo metido en el pecho al apuntar | El esqueleto del operador (malla de Tripo con huesos de Mixamo) está girado 90°: su eje lateral es Z. El polo del codo del ArmIK congelado se calcula en ejes del esqueleto, así que un codo apuntaba atrás y el otro adelante | `c90_arm_ik.chest_pole`: el polo se arma con el marco del PECHO (hombros, cuello) y tiene en cuenta el torso horizontal (tendido) |
| Tronco encorvado sobre el fusil (caminar agachado) | El clip se inclina más de 11° y la empuñadura queda dentro del chaleco | `c90_arm_ik`: con el arma al hombro, el tronco se endereza lo que pase de `LEAN_MAX` (0,2 rad) |
| Brazos libres dentro del torso en clips de Mixamo (trabajar de rodillas, estrangular, arrastrarse, muertes) | Mixamo usa un muñeco delgado; el operador lleva chaleco | Nuevo `c90_arm_clear.gd`, después del IK: gira el hombro hacia afuera lo justo. Si la mano sostiene el arma, gira el codo alrededor de la línea hombro–mano y la mano no se mueve. La corrección sólo se acepta si mejora |
| Fusil apuntando en clips que usan las manos | Se apuntaba en todos los clips | `c90_anim_set.ARMA`: modo por clip (apunta / al_hombro / en_mano / espalda / suelta). Sólo se apunta en «apunta» |
| El fusil cruzaba el cuello y el pecho al ir a la espalda | El camino se calculaba con la dirección de apuntado y rotaba alrededor del origen del arma; además era muy rápido (dos cuadros para pasar por encima del hombro) | `c90_moves.stow_pose`: se gira alrededor de la empuñadura (`lerp_about`), en el marco del pecho, la culata sale primero hacia adelante y la empuñadura pasa por fuera del hombro derecho. Dura 0,6 s. Tendido tiene su propio camino (sube por encima de la espalda) |
| El fusil cruzaba el cuerpo cuando la acción y la guardada iban a la vez | El clip se agachaba o giraba mientras el fusil viajaba | **Primero el fusil a la espalda, después la acción**: el clip queda en su primer cuadro hasta que el fusil llega (`_needs_stow_first`, `_stow_hold`; en procedimientos, `"stow_first"`: RCP, mochila) |
| Culatazo con el fusil a un metro de las manos | La pose de golpe se armaba desde la mano de apoyo y dejaba la empuñadura fuera de alcance | `c90_moves.weapon_strike_pose`: la empuñadura va 0,5 m delante del hombro y la culata barre por delante del hombro derecho |
| Granada: el fusil desaparecía o quedaba vertical delante de la cara | El Actor base lo escondía; el clip lo dejaba en la mano que lanza | `throw_grenade` pasa a «espalda»: el fusil se ve, va a la espalda y después se lanza |
| Arrastre: una mano en el chaleco y la otra con el fusil | — | Fusil a la espalda, las dos manos en la manija del chaleco, y se inclina recién con el fusil guardado |
| Mano que saltaba del arma a la tarea en un cuadro | Cambio brusco de objetivo | `_back_pose`: cada mano va del arma a su tarea por un camino continuo |
| Mochila: la izquierda cruzaba el pecho | Tomaba la mochila mientras pasaba por el costado derecho | La izquierda ayuda sólo con la mochila en el piso; las hombreras se toman por fuera del hombro |
| Pasar a tendido y volver: el cañón cruzaba el pecho | El arma del clip | Modo «al_hombro»: el IK mantiene el fusil en el hombro apuntando adelante mientras el cuerpo baja o sube |

Resultado: antes, **95 de 130** casos marcados. Ahora, medidos de a uno, **28 de 129** pasan los 2 cm y **12** pasan los 5 cm.
Todas las caminatas, carreras, giros, paso táctico, agachado quieto, las acciones con el fusil a la espalda y las 36 muertes quedan
en 2 cm o menos.

## 3. Lo que todavía marca (medido de a uno; cm dentro del torso)

| Caso | Brazo der. | Brazo izq. | Arma | Dónde y cuándo |
|---|---|---|---|---|
| `lab_t_kneel_prone` | 5.2 | 15.5 | 11.3 | der: antebrazo t=0.93 · izq: antebrazo t=1.57 · arma: torso 33% del arma t=0.90 |
| `proc:tendido` | 5.2 | 15.3 | 11.7 | der: antebrazo t=0.50 · izq: antebrazo t=1.20 · arma: torso 100% del arma t=0.83 |
| `lab_t_prone_idle` | 0.0 | 14.9 | 1.0 | izq: antebrazo t=1.57 |
| `lab_d_prone_hit` | 0.0 | 14.7 | 0.5 | izq: húmero t=0.27 |
| `lab_t_prone_kneel` | 12.1 | 12.3 | 12.2 | der: antebrazo t=0.67 · izq: antebrazo t=0.20 · arma: torso 33% del arma t=0.90 |
| `proc:patada` | 3.7 | 6.1 | 8.6 | der: antebrazo t=1.23 · izq: húmero t=1.33 · arma: torso 42% del arma t=1.27 |
| `proc:culatazo` | 0.0 | 8.1 | 0.0 | izq: húmero t=0.20 |
| `proc:golpe_pistola` | 1.2 | 7.0 | 0.0 | izq: húmero t=1.23 |
| `proc:recarga_vacio` | 3.1 | 6.5 | 0.1 | der: antebrazo t=0.47 · izq: antebrazo t=1.33 |
| `cwalk_l` | 6.1 | 0.0 | 0.0 | der: antebrazo t=0.83 |
| `cwalk_r` | 6.0 | 0.0 | 0.0 | der: antebrazo t=1.00 |
| `proc:recarga_pistola` | 1.2 | 5.9 | 4.2 | izq: antebrazo t=2.10 · arma: muslo right 67% del arma t=0.43 |
| `lab_a_cpr_receive` | 1.7 | 0.0 | 4.5 | arma: cabeza 92% del arma t=0.67 |
| `proc:recarga_tactica` | 3.1 | 4.2 | 0.1 | der: antebrazo t=0.47 · izq: antebrazo t=0.93 |
| `proc:guardar_fusil` | 1.2 | 0.0 | 4.2 | arma: muslo right 67% del arma t=0.43 |
| `proc:sacar_fusil` | 1.2 | 0.0 | 4.2 | arma: muslo right 67% del arma t=0.43 |
| `injured_walk_f` | 0.0 | 4.0 | 0.0 | izq: húmero t=0.10 |
| `lab_rifle_crouch_2_izq` | 0.0 | 3.9 | 0.0 | izq: húmero t=1.57 |
| `cwalk_br` | 0.0 | 3.8 | 0.0 | izq: húmero t=0.63 |
| `lab_a_kick_door` | 3.7 | 0.0 | 0.7 | der: antebrazo t=1.63 |
| `proc:rcp` | 3.7 | 0.0 | 0.0 | der: antebrazo t=1.03 |
| `proc:mochila` | 3.6 | 0.0 | 0.0 | der: húmero t=3.90 |
| `proc:impacto_izq` | 3.6 | 0.0 | 0.3 | der: antebrazo t=0.23 |
| `pistol_run_b` | 1.0 | 3.3 | 0.0 | izq: húmero t=0.33 |
| `pistol_run_f` | 1.1 | 2.6 | 0.0 | izq: húmero t=0.50 |
| `cwalk_fr` | 2.4 | 0.0 | 0.0 | der: antebrazo t=0.70 |
| `proc:arrastre` | 2.3 | 0.0 | 0.0 | der: húmero t=3.23 |
| `pistol_walk_f` | 2.1 | 0.0 | 0.0 | der: húmero t=0.47 |
Cómo leerlo:
* **Tendido** (`lab_t_prone_idle`, `lab_t_kneel_prone`, `lab_t_prone_kneel`, `lab_d_prone_hit`, `proc:tendido`): las capturas se
  ven bien (el fusil adelante, sostenido con las dos manos, y el antebrazo izquierdo apoyado bajo el guardamanos). La elipse del torso
  no representa bien un cuerpo apoyado en el piso: debajo del pecho, donde va el antebrazo, el chaleco no es tan profundo. **Falta
  revisarlo en el teléfono.**
* **Pendientes reales**, para la próxima ronda:
  * `proc:patada`: con el clip de patada a la puerta el fusil entra 8,6 cm en el torso en t≈1,27.
  * `proc:culatazo`: el húmero izquierdo entra 8 cm al empezar el golpe.
  * `proc:golpe_pistola`: el húmero izquierdo entra 7 cm al volver a tomar la pistola con las dos manos.
  * `cwalk_l` / `cwalk_r`: el antebrazo derecho entra 6 cm en el paso lateral agachado.
  * Recargas: el antebrazo izquierdo entra 4–6 cm al ir al portacargador del chaleco.
* **Pistola en el muslo** (4,2 cm): es la funda del muslo al sacar o guardar la pistola. Es correcto.
* 2–4 cm: el brazo roza el chaleco. A la distancia de la cámara del juego no se distingue.
