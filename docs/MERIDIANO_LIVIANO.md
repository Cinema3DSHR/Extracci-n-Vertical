# MERIDIANO LIVIANO: el mismo edificio con caras planas y la foto del render

Pedido del dueño (26/12/2026): probar el método de «mapas livianos» de Operación Nexus con MERIDIANO, sólo en EXTRACCIÓN, al lado del mapa de siempre para poder comparar los dos.

## Qué es
* El plano, los choques, los caminos, el botín, las puertas, los bots y las salidas son **los mismos archivos** (`assets/mapas/nightfall/<módulo>/modulo.json` y `nav.json`). Cambia sólo lo que se dibuja:
  `assets/mapas/liviano/<módulo>/h/`, con el mismo formato que `nightfall/<módulo>/h/`.
* `systems/torre/modulo.gd` › `usar_liviano(si)` elige de dónde se lee; un módulo que no tenga versión liviana usa la de siempre. Lo llama `scenes/main.gd` con `cfg.liviano`. Las partidas rápidas van siempre con el completo.
* En el menú: EXTRACCIÓN → **MAPA COMPLETO / MAPA LIVIANO** (se guarda en `user://menu.cfg`). El liviano es un paquete aparte (`mapa_liviano`) que se baja sólo si se lo pide; necesita también el de MERIDIANO.
* AJUSTES › IMAGEN › MEDIR: si el liviano está bajado, recorre los cinco lugares con el completo, el liviano y otra vez el completo, y muestra las dos columnas.

## Cómo se hace un módulo: `tools/mapas/liviano.py`
`python3 tools/mapas/liviano.py <módulo…> [--contar] [--fuente <carpeta con nf_*.tar>] [--ppm 80]` y después `godot --headless --import`.
1. **Forma.** De `mapa.json` sale cada pieza. Caja → caja; cilindros, copas y caños → prismas de 3 a 12 lados; esferas chicas → cajitas; cada hoja de planta → un rombo. Las bolas del bowling siguen redondas.
2. **A la foto.** Lo que sobresale menos de unos 4 cm de una cara (cajones, manijas, teclas, papeles, platos, cuadros, zócalos, llaves de luz, alfombras) no tiene triángulos. Las filas de libros o botellas son una caja.
3. **Paredes, pisos y techos** del mismo plano se juntan en una cara, y se parten sólo donde cambia la zona de carga o el ambiente (cada ambiente apaga su luz).
4. **Lo que no se ve** desde ningún punto de los caminos no se hace.
5. **La foto.** De cada píxel de cada cara sale un rayo desde 6 cm afuera hacia adentro contra lo horneado en Blender, y se copia el color de lo primero que mira al rayo. Lo que se horneó enterrado (negro puro) se rellena con lo de al lado.
6. **Reparto de píxeles** (con `--ppm 80`): muebles 80 px/m, paredes 67, pisos 62, techos 46.

## Godot o Blender
La forma y el armado no necesitan ninguno de los dos: salen de los datos del plano. Para la foto conviene **Blender (Cycles) en la nube**: luz que rebota, sombras blandas y colores que se contagian. Godot no lo hace igual
y no sería más rápido, porque los muebles, las luces y las texturas ya están armados en Blender. Godot queda para revisar y jugar.

## El mapa de siempre
Se midió cuánto tiene detrás de lo que se ve: 3 a 4 % de los triángulos (bolera 899 de 28.383, oficinas B 1.313 de 31.244, técnica 341 de 17.746). Ya estaba recortado; sacar eso no se nota y puede dejar agujeros. No se tocó.
