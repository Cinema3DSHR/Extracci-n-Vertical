# MERIDIANO: el único mapa del juego

Pedido del dueño: `docs/PEDIDO_COMPLEJO.md`. Lámina: `docs/meridiano/plano_general.webp`. El plano es **datos**: `tools/mundo/plano.py` escribe `data/mundo.json`
(qué sector va en cada lugar, por qué puertas se comunican, salidas y partidas rápidas) y de ahí leen el juego, la lámina y los generadores. Si cambia el plano, se cambia ahí.

## La idea
Un edificio que creció hasta volverse una ciudad: abajo, ancho, el centro comercial MERIDIANO; en el medio, la torre; debajo de todo, la estación del subte donde quedó
varado el Expreso 47. Se hace **de cero** y reutiliza los interiores, muebles, autos y materiales que ya sirven. Los mapas viejos salen del menú recién cuando esté terminado y validado.

| Nivel | Qué hay |
|---|---|
| −3 (dos alturas) | Estación y Expreso 47, con otro tren que pasa |
| −1 | Estacionamiento (2), cámaras frías, muelles, sala de máquinas, archivo, centro de datos, seguridad y armería |
| 0 | Galería central de doble altura (2), supermercado, banco, pileta, bowling, centro médico, club |
| 1 | Balcones de la galería, cine, gimnasio, laboratorios, electrónica, oficinas |
| 2 a 4 | Terraza jardín; departamentos, hotel, obra, dirección y presidencia |
| 5 | Azotea y helipuerto |

## Reglas de construcción
1. **Un sector = un módulo** de 30 × 26 m (24 × 26 los de la torre) que se genera, valida, fotografía y hornea solo. Si algo sale mal se rehace ese módulo y nada más.
2. **Las puertas entre sectores salen de `PASOS`** (`plano.huecos(id)`): los dos lados siempre coinciden. Lo mismo las escaleras que cruzan de piso (`CAJAS`).
3. **Pared propia:** cada módulo nuevo deja medio metro contra su borde; entre dos sectores queda una pared gruesa que tapa la vista y el ruido.
4. **Todo cerrado:** nunca más de unos 30 m de vista libre. En memoria, el sector donde estás y los de al lado; se dibuja sólo lo que se ve por las puertas.
5. Prerenderizado a 50 px por metro, caras planas, sin luces ni efectos del motor. Cada ambiente tiene su luz prendida y apagada.
6. Validador en 0 fallas y fotos sin hornear revisadas **antes** de gastar el horno.

## Partidas rápidas
Una arena es un sector (o dos pegados) con sus pasos cerrados por la hoja que ya tiene cada uno (persiana, cortafuego, blindada). No se crea ni se descarga nada aparte: es configuración.
El resto del edificio no se carga. Los campos `rapidas` del plano dicen qué modos admite cada sector; se confirma cuando pasa las pruebas del modo.

## Orden de obra
1. Subte · 2. Galería central (oeste y este) · 3. Estacionamiento · 4. Supermercado y banco · 5. Laboratorios y armería · 6. Pileta, bowling, cine y gimnasio · 7. Máquinas, muelles y cámaras frías · 8. Electrónica y terraza.
El armado en el juego (cargador, caminos de los bots, arenas) se hace con los primeros sectores, sin esperar al final.

## Estado
| Sector | Generado | Validado | Fotos | Horneado | En el juego |
|---|---|---|---|---|---|
| Los 11 interiores de la torre | sí | sí | sí | sí (0.99.9) | sólo en la torre anterior |
| Subte | en curso | | | | |
