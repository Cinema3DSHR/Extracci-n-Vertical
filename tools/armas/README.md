# Retopología de las armas, el láser y los accesorios

Rehace con menos triángulos las 71 armas (`assets/lined/weapons_skin`) y los 79 objetos y piezas sueltas (`assets/piezas`, `assets/equipo`: miras, láseres, silenciadores, cargadores, botiquines…)
**sin cambiar cómo se ven**: no se hornea nada de nuevo, se usan los mismos puntos y la misma textura.

Hay que repetirlo si entra un arma o un objeto nuevo. Cuatro pasos (`T` = una carpeta temporal; `M` = una carpeta con `npm install meshoptimizer`):

```
godot --headless --path . tools/armas/exportar.tscn -- T
node tools/armas/simplificar.mjs T M 0.35 [mallas…]      # las 150 tardan unos 15 minutos en cuatro procesos: pasarle a cada uno su lista
godot --headless --path . tools/armas/aplicar.tscn -- T
python3 tools/armas/datos.py
```

**Una o dos piezas nuevas:** después del paso 1, dejar en `T/armas.json` sólo sus renglones; tardan segundos y las demás no se tocan (así entraron el tramo de riel y la placa a 45°).

1. **exportar**: cada malla y, por triángulo, de qué parte es: mira de fábrica (1), lo que saca el kit (2), cargador (4), corredera o bombeo (8).
2. **simplificar**
   * Saca los triángulos que no se ven desde ningún lado (100 vistas; con y sin mira, cargador y corredera, y con el recorte de `arma_1p_clip`, que deja ver el brocal vacío).
   * Junta puntos de a uno, el más barato primero. Cada triángulo original deja muestras cada 2,5 mm; la junta se hace sólo si todas siguen a **menos de 0,5 mm**, con la textura en su lugar (1,4 mm) y la
     misma normal, y si lo que agrega ya estaba en la original (que no tape una muesca).
   * Busca huecos desde otras 40 vistas; donde encuentra, deja la original y repite.
   * Versiones para lejos con meshoptimizer: 0,9 · 2,2 · 5,5 · 14 · 35 mm de error. Ese error es un promedio que se queda corto: de cerca un tubo sale con caras. Por eso la malla de base no se hace con él.
   * Al final de cada renglón: `de más` (triángulos nuevos que se apartan de la original) y `huecos` (puntos, sumando las 240 fotos de control). Mirar la foto si pasan de 100.
3. **aplicar**: guarda las armas con sus versiones para lejos y la meta `partes` (grupos de cada versión). Los objetos no se tocan: su malla nueva va a `data/detalle.json`, primera y con error 0.
4. **datos**: borra de `data/` las listas de triángulos por número, que ya no hacen falta.

En el juego: `piezas.gd` › `parte()` saca o deja grupos **sin perder las versiones para lejos** (antes, un rival con mira cargaba el arma entera a cualquier distancia). `detalle.gd` › `nivel_1p()`: en 1.ª persona
va siempre la malla de base; sólo con el Detalle en 25 % va la de 0,9 mm.
