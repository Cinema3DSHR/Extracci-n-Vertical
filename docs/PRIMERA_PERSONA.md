# Vista en 1.ª persona (0.99.3)

El jugador ve brazos y armas propios (`systems/actor/brazos_1p.gd`); los demás siguen viendo el cuerpo entero de 3.ª persona, que sigue animado y con sus
zonas de impacto pero no se dibuja en la pantalla propia. Se elige con VISTA (botón, tecla T o Ajustes → Cámara; `Opt.vista`: 1 o 3).

## Cómo funciona
* **Cámara** (`c90_camera._primera`): en los ojos (1,62 m de pie, 1,10 agachado, 0,40 tendido), se asoma al inclinarse sin atravesar paredes.
* **Dibujo aparte:** `vista_1p.gdshaderinc` proyecta brazos y arma con 55° fijos y los pone en la franja más cercana de la profundidad: no se deforman
  con el campo visual del mapa ni atraviesan paredes. Shaders sin luces del motor. Ninguna capa a pantalla completa.
* **Agarre** (`data/agarres_1p.json`, por arma): `r` mano del gatillo, `r_gatillo` dedo apretando, `l` mano de apoyo, `m` mano en el cargador, `tapa` parte de
  arriba del cargador, `ojo` distancia del ojo a la mira. Las izquierdas se guardan en espejo. Hombro izquierdo = todo el conjunto con escala x −1.
* **Piezas móviles** (`data/partes_1p.json`): corredera, cerrojo, bomba y cargador de cada arma.
* **Tiro:** sale del ojo hacia el centro de la vista; la trazante se dibuja desde la boca (`boca` en `c90_shots`).
* **Paquete:** `assets/brazos` viaja en el paquete `brazos`. Sin él, `BrazosS.disponible()` es falso y se juega en 3.ª persona.

## Agregar o corregir un arma
1. `tools/brazos_1p/exportar_armas.tscn` y `partes_moviles.tscn` (Godot) sacan malla y piezas.
2. `resolver_agarre.py` cierra los dedos contra la malla; `resolver_objetos.py` hace lo mismo con cargadores, cartucho, granada y cuchillo.
3. `juntar.py` arma `data/agarres_1p.json`.
4. Mirar y medir: `tests/primera.tscn -- <carpeta> <arma> cadera,mira,recarga:0.5` y `… todas medir` (la cámara tiene que quedar a más de 3 cm de todo).

## Miras (0.97)
- La marca `Sight` de cada modelo está en el borde de arriba del aparato. `ajuste.mira_d` = [x, y] en cm la lleva al centro del visor o del anillo. `ajuste.punto` = true dibuja el punto rojo con aro (miras de reflejo).
- Para buscar el valor: `tests/primera.tscn -- <carpeta> <arma> mira,alza:-0.3,alza:-0.6,…` y elegir la foto donde el punto cae en el centro del visor.
- `ajuste.apoyo_d` = [x, y, z] en cm corre la mano de apoyo a lo largo del guardamano sin volver a resolver los dedos.

## Miras con aumento, por la lente (0.99.2)
- `piezas.json` → `lente` = [m desde el centro del riel hasta el vidrio de atrás, radio del vidrio, radio de afuera del ocular]. `brazos_1p._armar` arrima el ojo hasta que el vidrio mide `h` (0,42 medias pantallas) y pone ahí la malla de `lente.gd`: vidrio, aro de goma y retículo (`_marcas`).
- La segunda cámara (`lente.gd`) copia la del jugador con un campo angosto. No ve lo que está en `LENTE.CAPA` (brazos, arma y láser propios). El centro de la lente es siempre el centro de la vista, que es adonde va la bala.
- Es la única vista cuadrada: los shaders la reconocen porque ancho = alto, y así la nocturna y la térmica (`ve`) aclaran o marcan cuerpos sólo ahí adentro.
- `grande` = pantalla completa (`_telescopio`); `doble` = altura del punto rojo de arriba, que se usa si al empezar a apuntar hay algo a menos de `PZ.CERCA` (11 m); `z_cerca` = aumento de cerca de la variable.
- Pieza nueva: modelo en `tools/objetos/piezas.py` → `objetos.py` (hornea) → `importar.py <carpeta> assets/piezas` → fila en `piezas.json` y en `items.json` → `iconos.tscn -- - piezas solo:<id> a:<carpeta>` → `tools/detalle/detalle.tscn`. Revisar en `tools/piezas/ver.tscn` (todas las armas) y `tests/piezas.tscn`.

## Láser y marca (0.99.3)
- Es una pieza (`laser` en `PZ.LUGARES`): `PZ.LASER` dice cuál le toca a cada clase; precisión y revólveres no admiten. `st.pz_laser` = 1 rojo, 2 verde; sin eso `c90_actor._update_laser` no dibuja el rayo. El color lo elige el jugador para cada arma en el banco (`Profile.selected["rayo:<arma>"]`, `PZ.rayo_verde`); si no tocó nada, el de fábrica.
- `tools/piezas/laser.py` busca en la malla de cada arma dónde apoya (`montajes.json`: `laser`, y `laser_d` para el otro lado). `PZ.armar` deja en la meta `laser` el punto del que sale el rayo y en `laser_i` el que corresponde con el arma en el hombro izquierdo (el conjunto se dibuja en espejo): el aparato no cambia de lado real. En 1.ª persona lo da `brazos.sale_laser()`.
- Sin láser (o apagado), `hud._marca` dibuja `Opt.marca` (0 punto, 1 círculo, 2 cruz, 3 nada) en `c90_actor.punto_tiro()`: el lugar donde pega el tiro, no el centro de la pantalla. En 1.ª persona se esconde al apuntar con la mira.

## Cambio de hombro (0.97)
- `_hombro` lleva el avance (`_cambio`, 0,62 s; espera a que termine la recarga, el cerrojo o el culatazo) y a la mitad da vuelta el conjunto (`_lado`, escala x).
- `_manos_cambio` mueve las manos por fuera del arma: primero la del gatillo va al guardamanos, después la otra toma la empuñadura. Nunca se suelta el arma del todo.
- Fotos a mitad de camino: `tests/primera.tscn -- <carpeta> <arma> cambio:0.3,cambio:0.65,hombro`. En 3.ª persona: `tests/manos_lado.tscn` (fotos y a cuántos cm está cada mano).

## Empuñadura vertical delantera (0.97)
`resolver_agarre.vertical` toma el grip como una empuñadura de pistola con la mano girada `giro` grados alrededor de él. Sin ese giro el antebrazo queda debajo del arma y no se ve. De 52° a 70° según el arma.

## Retroceso (0.97)
- `_tiro` da el golpe; `_rp` (posición) y `_rr` (giro) son el resorte de cada bala; `_empuje` → `_peso` es la masa del arma, que se hunde con la ráfaga. Apuntando se achica todo, y el tope de `o.z` evita que el arma llegue a la cara.
- La subida de la mira está en `c90_actor._patada` (`_por_subir`) y el salto de la vista en `c90_camera._culatazo`.
- Medir: `tests/retroceso.tscn -- <arma> [mira]` (una línea por cuadro). Fotos: `tests/primera.tscn -- <carpeta> <arma> rafaga:2,rafaga:14,rafagamira:22`.

## Las mismas manos en 3.ª persona (0.99.9, pistolas y revólveres)
1. `tools/agarre/exportar_manos.tscn -- <manos>` (Godot) saca la mano de los 5 cuerpos; `python3 tools/agarre/preparar_manos.py <manos> <crear_brazos>` la pasa al formato del resolver (la izquierda, espejada).
2. `blender -b --python tools/agarre/resolver_operador.py -- <manos> <exportar_armas> <salida.json> <cuerpos> [armas]` apoya las dos manos con colisión: derecha con el índice en el gatillo, después izquierda contra el arma y la derecha. Unos 25 s por arma con un núcleo libre.
3. `python3 tools/agarre/juntar_operador.py <salidas…>` arma `data/agarres_op.json`.
- Un arma corta nueva sin resolver usa los marcos genéricos de `WeaponGrip` (peor, pero funciona).
- El índice va siempre adentro del guardamonte con pistola (pedido del dueño, 26/12/2026).
