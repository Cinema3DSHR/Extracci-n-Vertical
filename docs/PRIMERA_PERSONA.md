# Vista en 1.ª persona (0.97)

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
