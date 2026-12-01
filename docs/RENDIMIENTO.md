# Rendimiento y configuración gráfica

Objetivo: 1280×720, **30 FPS mínimo** en Android de gama baja, 60 en los que puedan.

## Presets (CONFIGURACIÓN → Calidad gráfica)

| Ajuste | BAJA | MEDIA | ALTA |
|---|---|---|---|
| Resolución 3D (1,00 = 720p de alto, sin importar el teléfono) | 540p | 720p | 900p |
| Sombras | círculo simple bajo cada personaje | ídem | + sombra real de la luna sobre personajes |
| Luces reales sobre personajes (siguen al jugador) | ninguna | 2 | 4 |
| Antialiasing | — | FXAA | MSAA 2x |
| Partículas / humo / explosiones | bajo (35 %) | medio (70 %) | alto |
| Decorado | sólo lo necesario | medio | todo |
| Fondo | plano | fachadas | fachadas + niebla |
| Pisos vecinos visibles | actual | ±1 | ±2 |
| FPS | 30 | 30 | 60 |
| Rayos X | sólo huesos | completo | completo |

El primer arranque elige el preset según el teléfono (`Settings.autodetect`). Cualquier cambio suelto pasa a
«Personalizada».

## Optimizaciones ya hechas

* Geometría fija juntada en una malla por material y por piso (`BoxBatcher`): ~10 llamadas de dibujo por piso.
* Pisos lejanos ocultos según «Pisos vecinos visibles»; lámparas sólo cerca del jugador en MEDIA.
* Proyectiles sin nodos (registros en arreglos), partículas y fragmentos de grupos fijos, sin crear/destruir en combate.
* Anatomía de rayos X cargada sólo cuando se usa, ~63 k triángulos, nunca en dos personajes a la vez.
* Texturas tileables de 512 px, compresión ETC2/ASTC.

## Captador de rendimiento

CONFIGURACIÓN → **Rendimiento** → «ANALIZAR RENDIMIENTO» (también en la pausa y en el menú principal).
Recorre la torre (3 estaciones por piso) y en cada una mide la línea base y vuelve a medir **haciendo desaparecer** una
categoría por vez: luces, sombras, decorado, tuberías, fondo, velos, cajas/barriles, personajes, escombros del cráter,
carteles, estructura, partículas, niebla/brillo y escala de render. Después apaga uno por uno los 12 objetos con más
triángulos frente a la cámara. Resultado: ranking «qué pesa más» (ms ganados, % del cuadro, dibujos y primitivas
ahorrados), objetos más pesados, recomendaciones y los tirones (>50 ms) registrados durante el juego con su contexto.
Se guarda en `user://informe_rendimiento.txt` y `.json` y se copia al portapapeles.

Nota: la corrida de prueba de este repositorio se hizo con renderizado por software (llvmpipe, ~3 FPS), así que sus
números sólo validan el procedimiento; los valores reales hay que tomarlos en el teléfono.


## Primer informe en teléfono real (Mali-G57, ALTA, antes de esta pasada)

238 ms por cuadro (4 FPS), 507 llamadas de dibujo, 281 000 primitivas. Reparto: lámparas 62 %, píxeles 53 %,
estructura 48 %, sombras 27 %, niebla y brillo 17 %. Causas y arreglos:

| Causa | Arreglo |
|---|---|
| ~30 luces reales: cada una se recalcula sobre todo lo que toca (pisos y paredes incluidos) | Pisos y paredes usan `systems/map/fast_surface.gdshader`: **sin luces reales**, la luz de las lámparas está pintada (suma de focos con caída suave, una sola pasada). Quedan 0 / 2 / 4 luces reales que siguen al jugador y sólo afectan personajes y objetos |
| Dibujaba a la resolución nativa del teléfono (≈ 2,5 veces los píxeles de 720p) | La resolución 3D se calcula contra el alto de la pantalla: 1,00 = 720p siempre |
| Sombras reales de todo | Estructura y objetos no proyectan; círculo de sombra simple bajo cada personaje; sombra real de la luna sólo en ALTA y sólo personajes |
| Niebla y brillo (pasadas de pantalla completa) | Eliminados |
| Tuberías, cables y manchas como geometría | Pintados en el shader de la pared (sin geometría) |
| Pisos de 3 m de profundidad | 1,95 m (alcanza para pisar) |
| Velos de sectores en todos los pisos | Sólo los del piso actual y vecinos |

Resultado medido con el mismo captador en ALTA (renderizado por software, sólo valen las cuentas, no los ms):
**507 → 196 llamadas de dibujo y 281 000 → 136 000 primitivas.**

## Analizador de rendimiento de la anatomía (modo práctica)

Modo práctica → panel «PRÁCTICA» → **ANALIZAR RENDIMIENTO (anatomía)**. Automático, ≈ 1,5 minutos (en este entorno, con render por
software, 90-100 s), sin tocar luces, sombras ni decorado: sólo juega con maniquíes y anatomías. Código: `systems/core/anatomy_perf.gd`
(AnatomyPerf) y `systems/core/prof.gd` (tiempos por llamado: AnatomyBody, Injuries, Blood, Dismember).

Para cada anatomía (Z-Anatomy · Tripo3D · africano) y cada calidad (ALTA · MEDIA · BAJA) crea un maniquí nuevo y mide:
carga de la anatomía; el **primer disparo** al cráneo («frío») y uno repetido («caliente») con el tiempo del daño, de mostrar los
rayos X, el cuadro del disparo y los 3 siguientes; los FPS con los rayos X abiertos; **qué grupos se dibujan por región** (cabeza,
torso, brazos, piernas); cuántas mallas hay cargadas y cuántas creadas; y, en ALTA, el cuadro con **sólo huesos / sólo órganos /
sólo vasos / sin rayos X** y con el recorte amplio vs el ajustado. Informe en `user://informe_anatomia.txt` (+ `.json`), copiado al
portapapeles. `tests/anatomia_rendimiento.tscn -- <carpeta> [rapido]` lo corre sin interfaz. **Los milisegundos de un equipo sin GPU
sólo sirven para comparar entre sí; los FPS reales hay que medirlos en el teléfono con el botón.**

### Qué se encontró (28-29/11/2026, render por software)

* **La traba del primer disparo** era construir el árbol de triángulos de la bala (el 85 % del costo; leer la malla es el 15 %):
  300 ms con la anatomía de siempre (14-16 grupos), 25 ms con el africano. Ahora los árboles se arman **en hilos de fondo** apenas
  aparece el personaje (`Actor._prepare_anatomy`, `AnatomyBody._pump_tm`: 2,5 ms por cuadro) y el disparo ya no los construye:
  el daño del primer disparo bajó de 303 ms a ≈ 5 ms. Si se dispara antes de que termine el precalentamiento (1,4 s en la anatomía
  de siempre) los grupos que faltan se arman en el momento, como antes.
* **Tripo3D:** la primera vez que se muestran los rayos X tarda 0,4-1 s: cargar y subir las texturas de 2048 px de los órganos
  (un solo grupo, 443 ms). Habría que precargarlas al aparecer el personaje.
* **Qué se dibuja en un disparo al pecho (triángulos / cuadro):** Z-Anatomy 540-680 k / +87-103 ms · africano 208-226 k / +52-55 ms ·
  Tripo3D 85-94 k / +34-38 ms (sobre el cuadro sin rayos X). Ordenado por peso: huesos, órganos, vasos; los vasos cuestan más por
  triángulo (geometría fina).
* **Recorte ajustado a la ventana** (`AnatomyBody.tight_cull`): dibuja sólo los grupos cuya caja toca la ventana de rayos X en vez de
  todo lo «cercano». Verificado con capturas del mismo cuerpo en el mismo instante (`tests/recorte_igual.tscn`): diferencia de
  imagen 0,09-0,18 %, dentro del ruido entre dos capturas idénticas (0,10-0,22 %). Gana poco (6-16 % de triángulos): los grupos
  grandes (costillas, columna, pulmones) igual tocan la ventana.
* Al disparar al cráneo con la anatomía de siempre se dibujan 20 grupos del torso (360 k triángulos, 59 %) y 4 de brazos (15 k, 2,5 %).
  Brazos y piernas son poco; el desperdicio grande es el torso y los grupos enteros de los que sólo se ve una ventana de 24 cm.

### Propuestas sin perder calidad (a medir en el teléfono con el botón)

1. **Trocear los grupos grandes** (costillas, columna, pulmones, cráneo…) en celdas de unos 10 cm en la herramienta de ajuste y dibujar
   sólo las celdas que tocan la ventana: la ventana es de 24 cm y hoy se dibuja el hueso entero.
2. **Huesos rígidos sin esqueleto** (v3: 189 de 208 grupos están atados a un solo hueso): dibujarlos como mallas comunes con la
   transformación del hueso, sin el cálculo de piel de 4 huesos por vértice.
3. **Órganos realmente opacos** (shader sin `ALPHA`): hoy se mezclan con alfa 0,9 y eso fuerza orden y mezcla por píxel; con 1,0 es
   igual de bonito y cuesta menos en teléfonos (tile-based).
4. **Precargar** las texturas de Tripo3D y los shaders al aparecer el personaje (y compilar los shaders en la pantalla de carga: el
   primer disparo de la sesión tarda 250-400 ms en compilarlos).
5. **Memoria:** hoy se cargan las anatomías de todos los personajes de la partida (1,8 M triángulos cada una la de siempre, 0,85 M la
   africana); cargar sólo la del jugador y la de los enemigos cercanos.

### Experimento: achicar la ventana de rayos X / mostrar sólo lo que atravesó la bala (`tests/exp_ventanas.tscn`)

Mismo disparo al cráneo, render por software (triángulos dibujados / cuadro sobre el cuadro sin rayos X):

| Anatomía | Ventana de muerte 24 cm | Herida 15 cm | Chica 9 cm | Sólo lo atravesado por la bala |
|---|---|---|---|---|
| Z-Anatomy | 618 k / +88 ms | 579 k / +63 ms | 369 k / +29 ms | **125 k / ≈ 0 ms** |
| Tripo3D | 102 k / +29 ms | 95 k / +26 ms | 70 k / +16 ms | 37 k / +29 ms |
| Africano | 237 k / +54 ms | 218 k / +44 ms | 164 k / +46 ms | **52 k / +31 ms** |

El disparo al pecho sale parecido pero con más ruido (la profundidad del tiro es al azar y a veces no toca ningún órgano).
Conclusión: mostrar sólo el recorrido (y la anatomía completa únicamente cuando el tiro mata) saca 75-80 % de los triángulos.


## Informe del analizador en el teléfono (Z2356 · Mali-G57 · 2400×1080, APK v177) — 3 corridas

Valores por anatomía en calidad ALTA (rango de las 3 corridas). «Primer tiro» = disparo apenas aparece el maniquí.

| | Z-Anatomy | Tripo3D liviana | Africano (v3) |
|---|---|---|---|
| Primer tiro (traba) | 687–774 ms | 660–738 ms | 0–19 ms |
| Qué lo traba | armar árboles de triángulos (1.ª vez) | crear 61 mallas + material (≈620 ms) | nada notable |
| Cargar la anatomía del personaje | 425–582 ms | 230–280 ms | 71–74 ms |
| FPS sin rayos X | 19–23 | 42–48 | 55–61 |
| FPS con rayos X (todos los disparos) | 10–22 | 20–36 | 13–23 |
| Triángulos dibujados (cráneo / pecho) | 535–633k / 524–583k | 92–105k / 81–128k | 225–253k / 207–262k |
| Triángulos cargados | 1,02 M | 0,21 M | 0,41 M |

Observaciones:
* Con los rayos X abiertos **las tres** rondan 15–35 FPS: el cuadro cuesta 33–50 ms contra 16 ms sin rayos X. Aun con pocos triángulos (Tripo, sólo vasos ≈ 20k) hay un costo fijo de ~15 ms: apunta al shader que reemplaza la ropa (descarta fragmentos + pasada de contorno) más que a los triángulos. Falta aislarlo (medir sin `_apply_skin`).
* El «recorte ajustado» no mejora el cuadro (dentro del ruido): los grupos son grandes (cráneo, caja torácica).
* Z-Anatomy rinde 19–23 FPS aun **sin** rayos X: hay un costo de tenerla cargada que no se explica por lo dibujado (a investigar si se conserva).
* El «mejor rendimiento medido» cambió entre corridas (Africano, Tripo, Africano): diferencias chicas y orden de las pruebas (calentamiento del teléfono) pueden influir.

### Ajustes hechos tras el informe (30/11/2026)
1. El ruido del borde irregular se calculaba en **todos** los fragmentos de huesos y órganos (el shader de heridas usa `zone_d`); ahora sólo la ropa lo usa y sólo en la franja del borde. No cambia lo que se ve.
2. Los parámetros de zona de cada material se reescribían **cada cuadro** (decenas de materiales); ahora se reescriben sólo si cambia el cuerpo, la cámara o el radio.
3. El analizador agrega «sin abrir la ropa» y «ropa sin contorno» para aislar el costo fijo (en el equipo de escritorio, por CPU: abrir la ropa ≈ 12 ms de 71; el valor del teléfono falta medirlo).
Pendiente: partir en pedazos los grupos grandes (cráneo, caja torácica) para que el recorte por zona tenga efecto; precalentar shaders.

## Piel (línea + color sólido) contra el original — 01/12/2026
Medido con 30 copias (60 paredes) en pantalla, render por software (llvmpipe) a 1600×720: sirve para **comparar** entre sí, no para conocer los FPS del Mali-G57. Los originales se dibujan como venían (material PBR con luz del sol y sombras, 2 luces puntuales); las pieles no usan luces ni sombras (así es el modo explorable).

| | Original | Piel | Diferencia |
|---|---|---|---|
| Personaje: triángulos | 19.946 | 4.986 (×2 con el contorno) | −75 % |
| Personaje: textura | 1 de 2048² (16 MB sin comprimir, 21 con mipmaps) + archivo 2,3 MB | ninguna · archivo 0,65 MB | −100 % de textura |
| Personaje: triángulos dibujados por cuadro (30) | 1.994.600 (con sombras) | 299.160 | −85 % |
| Personaje: tiempo por cuadro (30, software) | 319 ms | 75 ms | 4,2× más rápido |
| M4A1: triángulos | 9.348 | 3.290 + líneas (≈ 10.500 por cuadro con contorno) | −66 % |
| M4A1: tiempo por cuadro (30) | 190 ms | 80 ms | 2,4× |
| Pared (60): textura | 3 mapas de 2048² (≈ 64 MB sin comprimir) | 0 | −64 MB |
| Pared (60): tiempo por cuadro | 13,2 ms | 10,6 ms | 1,25× |
| Pared: llamadas de dibujo (60) | 210 | 120 | −43 % |

* Una pared es una caja de 12 triángulos en los dos casos: la diferencia está en la **textura y el shader con luces**, no en los polígonos.
* En el teléfono la textura se comprime (≈ 4–6× menos) y el costo real depende del ancho de banda; las proporciones deberían mantenerse. Falta medir en el Mali-G57.
