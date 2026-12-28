# MERIDIANO LIVIANO: el mismo edificio con caras planas y la foto del render

Pedido del dueño (26/12/2026): probar el método de «mapas livianos» de Operación Nexus con MERIDIANO, sólo en EXTRACCIÓN, al lado del mapa de siempre para poder comparar los dos.

## Qué es
* El plano, los choques, los caminos, el botín, las puertas, los bots y las salidas son **los mismos archivos** (`assets/mapas/nightfall/<módulo>/modulo.json` y `nav.json`). Cambia sólo lo que se dibuja:
  `assets/mapas/liviano/<módulo>/h/`, con el mismo formato que `nightfall/<módulo>/h/`.
* `systems/torre/modulo.gd` › `usar_liviano(si)` elige de dónde se lee; un módulo que no tenga versión liviana usa la de siempre. Lo llama `scenes/main.gd` con `cfg.liviano`. Las partidas rápidas van siempre con el completo.
* En el menú: EXTRACCIÓN → **MAPA COMPLETO / MAPA LIVIANO** (se guarda en `user://menu.cfg`). El liviano es un paquete aparte (`mapa_liviano`) que se baja sólo si se lo pide; necesita también el de MERIDIANO.
* AJUSTES › IMAGEN › MEDIR: con el liviano bajado mide sólo los lugares que **tienen** versión liviana (Bowling, Banco, Restaurante y Oficinas; los de siempre se suman solos cuando se conviertan) y al pie dice cuáles faltan.
  Tres columnas: COMPLETO, LIVIANO y LIVIANO, UNA CARA (sin dibujar el lado de atrás). Orden: completo, liviano, completo otra vez, siempre con los mismos tres rivales y el mismo equipo (`medir` en `incursion.gd`): si no, cada pasada tenía otra cantidad de piezas y la comparación no valía.

## Cómo se hace un módulo: `tools/mapas/liviano.py`
`python3 tools/mapas/liviano.py <módulo…> [--contar] [--fuente <carpeta con nf_*.tar>] [--ppm 80]` y después `godot --headless --import`.
1. **Forma.** De `mapa.json` sale cada pieza. Caja → caja; cilindros, copas y caños → prismas de 3 a 12 lados; esferas chicas → cajitas; cada hoja de planta → un rombo. Las bolas del bowling siguen redondas.
2. **A la foto.** Lo que sobresale menos de unos 4 cm de una cara (cajones, manijas, teclas, papeles, platos, cuadros, zócalos, llaves de luz, alfombras) no tiene triángulos. Las filas de libros o botellas son una caja.
3. **Paredes, pisos y techos** del mismo plano se juntan en una cara, y se parten sólo donde cambia la zona de carga o el ambiente (cada ambiente apaga su luz).
4. **Lo que no se ve** desde ningún punto de los caminos no se hace.
5. **La foto.** De cada píxel de cada cara sale un rayo desde 6 cm afuera hacia adentro contra lo horneado en Blender, y se copia el color de lo primero que mira al rayo. Lo que se horneó enterrado (negro puro) se rellena con lo de al lado.
6. **Reparto de píxeles** (`--ppm 50`, el de fábrica): lo que se lee (carteles, pantallas, láminas) 90 px/m; muebles a la altura de los ojos 70; paredes 55; pisos y el resto 50; techos 35. Un cartel sobre una pared
   grande es una lámina propia de dos triángulos, para no subir la pared entera.
7. **Las caras miran todas para afuera** (`una_cara` en `indice.json`): se puede dibujar un solo lado. De fábrica se siguen dibujando los dos, hasta medirlo en el teléfono.

## Control: nada que frene puede ser invisible
`python3 tools/mapas/liviano_control.py [módulo…]` después de generar; tiene que dar **0 fallas**. Por cada choque de `modulo.json` tira rayos contra sus costados: si en el mapa completo hay algo que se ve desde donde
se camina y en el liviano no hay nada, falla. Con la primera versión marca los 11 paneles que faltaban (8 en oficinas, 3 en el banco).
Después mira para todos lados desde los caminos y mide lo que quedó **negro** donde el completo no lo es; falla si pasa de 0,25 por mil de la vista (hoy: 0,05 a 0,10).

## Estado: PRUEBA con cuatro módulos (el dueño pidió no convertir el resto hasta verla)
| Módulo | Triángulos | Imagen en la placa (completo → liviano) |
|---|---|---|
| `oficinas` | 54.724 → 16.446 | 9,0 → 9,9 MB |
| `restaurante` | 73.582 → 20.947 | 7,9 → 9,2 MB |
| `m_bolera` | 28.383 → 10.569 | 8,6 → 9,0 MB |
| `m_banco` | 39.846 → 12.350 | 11,2 → 12,8 MB |

* Las llamadas de dibujo casi no bajan: las zonas de carga son las mismas. La ganancia en cuadros por segundo hay que medirla en el teléfono **antes** de convertir los demás.
* `oficinas`, `restaurante` y `m_bolera` salen del horneado nuevo, a unos 100 px/m, el doble que el del juego: ahí la copia achica, no agranda. `m_banco` sale todavía del horneado del juego (50 px/m).
* Pendiente si se sigue: hornear en Blender directamente sobre las caras nuevas, con su lámina final, sin pasar por la copia.
* Arreglado el 26/12/2026: piezas que atravesaban una cara se daban por pegadas a ella (paneles, marcos, tallos, fondos de estantes), también en paredes; piezas torneadas con forma de reloj de arena (copas, macetas);
  bidones cuadrados; hojas demasiado anchas; negro donde coincidían dos caras (se toma del mapa de siempre, y `hornear.py` ya las separa 0,3 mm).

## Godot o Blender
La forma y el armado no necesitan ninguno de los dos: salen de los datos del plano. Para la foto conviene **Blender (Cycles) en la nube**: luz que rebota, sombras blandas y colores que se contagian. Godot no lo hace igual
y no sería más rápido, porque los muebles, las luces y las texturas ya están armados en Blender. Godot queda para revisar y jugar.

## El mapa de siempre
Se midió cuánto tiene detrás de lo que se ve: 3 a 4 % de los triángulos (bolera 899 de 28.383, oficinas B 1.313 de 31.244, técnica 341 de 17.746). Ya estaba recortado; sacar eso no se nota y puede dejar agujeros. No se tocó.

## Estimación para toda la torre (28/12/2026, sin convertir nada)
Pedido del dueño: aplicar la técnica «planos con render» de BLACK VEIL (una caja por mueble entero; forma simple sólo si algo sobresale). Es el mismo método de esta página con una regla más fuerte: hoy cada **pieza** del mueble es una caja; ahí, el **mueble** es una caja.
Contado con `liviano.py --contar` y con una variante de prueba que junta las piezas de un mismo objeto (`g`) cuando su silueta llena el 80 % de la caja, y si no deja sólo las que hacen el contorno (≥ 1,5 % de la silueta).

| Toda la torre (sectores distintos) | Hoy | Como los cuatro ya convertidos | Una caja por mueble |
|---|---|---|---|
| Triángulos | 1.636 mil | 569 mil (35 %) | 388 mil (24 %) |
| de esos, los cinco autos (se quedan en 3D) | 49 mil | 48 mil | 48 mil |

* Las plantas son 60 mil de los 388 mil: es lo primero para simplificar después.
* **En pantalla** (contenedor, 48 vistas en los niveles 0, 1, 3 y 6, sólo el mapa, sin gente): promedio 26 mil triángulos y 9 a 16 dibujos; la peor vista, 166 mil y 100 dibujos (primer piso, la galería). En las vistas desde sectores ya convertidos: 47 → 18 mil en el restaurante, 29 → 17 mil en banco y bowling.
  Los **dibujos no bajan** (las zonas de carga son las mismas). Para comparar: un rival a 3 m son 38 mil.
* **Peso.** Las mallas son sólo 27 MB de los 491 MB que ocupa el mapa en la placa; el resto es imagen. Las mallas bajarían a unos 8 MB, pero las imágenes de los cuatro convertidos crecieron 11 % (muebles a 70 px/m). La descarga del mapa (hoy 238 MB) quedaría entre 250 y 285 MB si
  **reemplaza** al completo, y cerca del doble si se dejan los dos. Para que no crezca: mismos px/m que hoy.
* No hace falta renderizar de nuevo: se copia de lo ya horneado.

## Medido en el Z2356 por el dueño (28/12/2026, AJUSTES › IMAGEN › MEDIR)
3D a 2400×1080 (resolución NATIVA; la de fábrica es 720), detalle 50 %, tres rivales quietos. Cuadros por segundo · dibujos por cuadro:

| Lugar | Completo | Liviano | Liviano, una cara |
|---|---|---|---|
| Bowling | 44,3 · 81 | 46,2 · 80 | 46,3 · 80 |
| Banco | 42,9 · 82 | 45,0 · 82 | 45,7 · 82 |
| Restaurante | 40,2 · 72 | 43,3 · 72 | 44,1 · 72 |
| Oficinas | 40,0 · 84 | 42,4 · 84 | 43,2 · 84 |
| **Promedio** | **41,8** | **44,2** | **44,8** |

* Peor tirón: 36 ms en las tres columnas. Triángulos por cuadro en el lugar más cargado: 112 mil → 77 mil → 77 mil.
* Mejora en los cuatro lugares: de 23,9 a 22,6 ms por cuadro (22,3 con una cara). Para 60 hacen falta 16,7: el mapa solo no alcanza.
* Dibujar una sola cara suma siempre (0,1 a 0,8 cuadros): conviene dejarlo de fábrica en el liviano.
* Los 77 mil que quedan son sobre todo gente y arma.
* Galería, estación, cocheras, hotel y terraza no se pudieron medir: no tienen versión liviana.

### Segunda medición, a 1600×720 (28/12/2026)
| Lugar | Completo | Liviano | Liviano, una cara |
|---|---|---|---|
| Bowling | 39,9 · 82 | 41,5 · 81 | 42,9 · 81 |
| Banco | 39,6 · 78 | 41,2 · 78 | 41,9 · 78 |
| Restaurante | 38,0 · 73 | 39,4 · 73 | 39,9 · 73 |
| Oficinas | 36,5 · 85 | 40,1 · 85 | 39,6 · 85 |
| **Promedio** | **38,5** | **40,5** | **41,1** |

Peor tirón 51 · 35 · 35 ms; triángulos 153 mil · 118 mil · 118 mil.
* **Las dos mediciones no se comparan entre sí:** los rivales eran otros (41 mil triángulos más; se ve en las capturas) por un error de MEDIR, corregido en la 0.99.18. Las columnas de una misma captura sí.
* El liviano gana otra vez en los cuatro lugares: 1,3 ms por cuadro, lo mismo que en la primera. 35 mil triángulos ≈ 1,3 ms.
* **Los píxeles no son lo que frena:** con 2,25 veces menos no subió. Los 41 mil triángulos de más explican unos 1,5 ms de los 2,1 que empeoró. NATIVA está bien elegida.
* Sacando la cuenta de los triángulos quedan unos 19 ms por cuadro que no dependen del mapa. Sospecha: el procesador (cuentas del juego y órdenes de dibujo). En el contenedor las cuentas son 1,9 ms con los rivales congelados y 2,9 con los tres vivos;
  el teléfono es varias veces más lento. MEDIR › QUÉ FRENA lo va a decir.

### Tercera medición, NATIVA, con la 0.99.18 (28/12/2026)
| Lugar | Completo | Liviano | Liviano, una cara |
|---|---|---|---|
| Bowling | 49,8 | 56,9 | 54,3 |
| Banco | 36,2 | 38,8 | 40,1 |
| Restaurante | 38,5 | 40,0 | 40,1 |
| Oficinas | 36,8 | 39,8 | 39,8 |
| **Promedio** | **40,4** | **43,9** | **43,6** |

Peor tirón 35 · 33 · 32 ms; triángulos 144 mil · 106 mil · 106 mil.

**QUÉ FRENA** (oficinas, mapa completo): se apaga una cosa por vez.

| Sin… | Cuadros | ms | Miles de triángulos | Lo que costaba |
|---|---|---|---|---|
| (como se juega) | 38,3 | 26,1 | 149 | |
| mapa | 49,1 | 20,4 | 84 | **5,7 ms** |
| rivales (tres) | 44,9 | 22,3 | 117 | **3,8 ms** |
| cuentas del juego | 43,0 | 23,2 | 153 | 2,9 ms |
| botones y carteles | 40,1 | 24,9 | 152 | 1,2 ms |
| brazos y arma | 38,4 | 26,0 | 144 | no vale: MEDIR no los apagaba (arreglado en la 0.99.19) |
| (a 720 en vez de nativa) | 35,6 | 28,1 | 153 | 720 sale 2 ms **peor** |

* Lo que más pesa es el mapa, no el procesador como se sospechaba. Aun sin mapa quedan 20 ms: el mapa solo no lleva a 60.
* Contado en el contenedor: el arma propia y las de los rivales eran buena parte de los triángulos que no eran mapa. De ahí la retopología de la 0.99.19 (`tools/armas/README.md`).

## La idea del dueño (28/12/2026): «únicamente fotos, ni un modelo»
Es este mismo método. Una foto plana son dos triángulos (la placa no sabe dibujar otra cosa); una caja de cinco fotos, diez. Llevado al máximo (cada mueble, una caja) la torre quedaría en 388 mil contra 569 mil de hoy y 1.636 mil del
completo. No conviene pintar en la pared un mueble con fondo (de costado se ve como un póster) ni recortar con transparencia lo que tiene huecos (en el Mali cuesta más que los triángulos). El dueño lo entendió y le gustó; **todavía no pidió convertir toda la torre**.
