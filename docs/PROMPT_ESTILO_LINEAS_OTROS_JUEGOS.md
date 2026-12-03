# Prompt: llevar el estilo «líneas + superficies lisas» de Extracción Vertical a otro juego

Para pegar al inicio de OTRO chat de Claude Code (por ejemplo, el de Dream Rally). Es autosuficiente: trae el estilo, los shaders y el método de prueba. Al final hay un prompt corto para generar imágenes de referencia.

---

## PROMPT PARA CLAUDE CODE

Hablame en español rioplatense. Trabajá SOLO en una rama nueva (por ejemplo `estilo-lineas`); no toques `main`, no abras PR y no subas a `main` salvo que te lo pida. Antes de cambiar nada, leé el README y la documentación de arquitectura del proyecto y respetá sus reglas (pruebas, documentación, no inventar resultados).

### Objetivo
Crear una versión de este juego con **el mismo estilo artístico que Extracción Vertical** (mismo dueño, otro juego), para poder comparar y testear los dos. Es un estilo de **dibujo técnico**: superficies planas de color sólido tenue, aristas dibujadas con línea fina oscura, **sin texturas, sin luces ni sombras, sin mallas pesadas, polígonos bajos**. La versión del estilo es intercambiable: tiene que poder encenderse y apagarse con una opción, para comparar contra el aspecto actual.

Quiero ver, en este orden: **(1) interior de los autos (vista de conductor), (2) varios modelos de autos vistos por fuera, (3) la ciudad**. Después, lo demás.

### Cómo se ve (reglas del estilo)
1. **Sin texturas.** Cada pieza es un color sólido. Nada de normal maps, PBR, reflejos, partículas de polvo, bloom, niebla ni sombras.
2. **Sin luces.** Se dibuja con material `unshaded`: el tono depende solo de hacia dónde mira cada plano (pisos/techos de carrocería casi blancos, frentes un poco más oscuros, costados algo más grises, parte de abajo la más oscura). Así se lee el volumen sin iluminar.
3. **Aristas en tinta.** Cada borde marcado (ángulo entre caras mayor a 25°) se dibuja como una cinta fina de **grosor constante en pantalla** (no se achica con la distancia), color tinta casi negra `(0.14, 0.14, 0.15)`. Las líneas lejanas se aclaran con la profundidad. Las aristas se calculan **una sola vez** por malla (herramienta de horneado) y se guardan; en el juego se agrupan en tramos grandes para tener muy pocas llamadas de dibujo.
4. **Contorno de silueta** en autos y personajes (casco invertido inflado, dibujado detrás, mismo color tinta). El grosor es un parámetro global para poder ajustarlo en pantalla.
5. **Paleta:** colores **sólidos, pálidos y tenues**, nunca chillones. Cada objeto con **más de un color** (carrocería, vidrios, llantas, interior). Entre autos, colores bien distintos para distinguirlos de lejos. Paleta base del estilo «industrial pintado»: grises azulados `(0.40,0.42,0.47)`, `(0.62,0.66,0.72)`, concreto `(0.70,0.66,0.60)`, acero `(0.36,0.42,0.55)`, amarillo de advertencia `(0.97,0.72,0.10)`, madera/caja `(0.78,0.52,0.28)`, verdes apagados `(0.50,0.60,0.56)`. Fondo de cielo y menús: `(0.93,0.94,0.96)`; texto `(0.07,0.07,0.09)`; acento `(0.27,0.40,0.62)`.
6. **Polígonos bajos:** formas simples y reconocibles. Presupuesto orientativo: auto exterior ≤ 2 500 triángulos, interior de cabina ≤ 3 500, edificio de ciudad ≤ 200 (cajas con huecos), calle y vereda como planos.
7. **Superficies, no volúmenes:** una pared es un plano; la ventana es un hueco o un plano de otro tono con su marco en línea; los cristales son un plano de color azul grisáceo pálido (sin transparencia real si se puede evitar).

### Qué hacer en este juego
**Interior del auto (vista de conductor):** tablero, volante, instrumentos como formas planas con líneas (el velocímetro es un círculo en línea con aguja), palanca, espejos, pilares A/B, butacas, parante de puerta, parabrisas con marco. Los cristales dejan ver la calle en el mismo estilo. Distintos interiores por modelo (color y forma de tablero).
**Autos:** al menos 4–6 modelos de carrocerías distintas (compacto, sedán, rally/hatch, pickup, deportivo, utilitario), con ruedas simples (cilindro de pocos lados, llanta en otro tono), parabrisas, luces como parches de color plano (no emiten luz) y silueta en tinta. Mismo juego de materiales para todos, así se pueden cambiar colores desde datos.
**Ciudad:** calles con marcas viales (líneas blancas/amarillas planas), veredas, cordones con arista marcada, edificios de cajas con ventanas en línea (patrón repetido, sin texturas), semáforos y postes como prismas simples, árboles como prismas/conos de pocos lados, cartelería plana, plazas. Cielo liso claro. Todo en bloques agrupados (chunks) para poder ocultar lo lejano.
**Rendimiento (Android):** objetivo 60 FPS en un teléfono de gama media con renderer de compatibilidad (GL Compatibility). El estilo debe costar **menos** que el aspecto actual (sin luces, sin sombras, sin texturas). Agrupá las aristas en pocos nodos, usá instancias/MultiMesh para repetidos, y medí llamadas de dibujo y primitivas antes y después.

### Cómo implementarlo (Godot)
Creá un módulo `estilo_lineas/` autocontenido: los tres shaders de abajo, un script `TechView` que asigna a cada malla el material plano con su color de paleta y le agrega las aristas y la silueta, una herramienta de **horneado** (`bake_lined`) que extrae aristas y guarda mallas listas, una tabla de paletas por tipo de pieza (como `LinedBake.STYLES`: `kinds` = tipo de arquitectura, `props` = color por prefijo de nombre), y un interruptor global `estilo_lineas` en opciones. Parámetros globales (uniformes de shader): `tech_shade` (0–1, cuánto varía el tono por orientación), `tech_contrast` (0–1), `tech_line_w` (grosor en px), `tech_line_k` (0 apaga las líneas).
Si hay modelos 3D pesados, conviértelos: se descarta la malla original y se deja una versión simplificada + color plano + líneas. No inventes modelos nuevos sin avisar.

### Cómo probarlo y mostrármelo
1. Con el juego o una escena de prueba, sacá capturas reales (en Godot: `xvfb-run -a godot --path . --rendering-driver opengl3 <escena> -- <carpeta>`), a 1280×720, de: interior de cada auto, cada auto por fuera (3/4 frontal), una calle de la ciudad de día, y una vista de manejo.
2. Mostrame las capturas y decime **qué tal se lee** (¿se distinguen los autos? ¿las líneas ensucian a velocidad? ¿se entiende la ruta?).
3. Medí y reportá llamadas de dibujo, primitivas y FPS con el estilo y sin él. **No inventes números**: si no pudiste medir algo, decilo.
4. Corré las pruebas del proyecto; que no falle nada. Actualizá la documentación y el registro de cambios.
5. Antes de borrar o reemplazar assets del juego, preguntame.

### Shaders de referencia (de Extracción Vertical, Godot 4.x, GL Compatibility)
**Plano (`tech_flat.gdshader`):**
```glsl
shader_type spatial;
render_mode unshaded, cull_back;
global uniform float tech_shade;
global uniform float tech_contrast;
uniform vec3 base_color : source_color = vec3(0.92, 0.92, 0.90);
uniform float bias = 0.0;            // un poco más claro u oscuro que el fondo
varying vec3 wn;
void vertex() { wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz); }
void fragment() {
	vec3 n = normalize(wn);
	float t;
	if (n.y > 0.6) t = 1.0;                 // pisos / tapas
	else if (n.y < -0.6) t = 0.8;           // por debajo
	else if (abs(n.z) > abs(n.x)) t = 0.93; // frentes / fondos
	else t = 0.86;                          // costados
	t = mix(0.92, t, tech_shade) + bias;
	vec3 paper = base_color;
	ALBEDO = mix(vec3(0.85), paper * clamp(t, 0.0, 1.05), tech_contrast);
}
```
**Aristas como cintas de ancho constante en pantalla (`tech_lines.gdshader`):** cada arista es un rectángulo de 4 vértices (`VERTEX` = un extremo, `CUSTOM0.xyz` = el otro, `CUSTOM0.w` = lado −1/1).
```glsl
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque;
global uniform float tech_line_w;
global uniform float tech_line_k;
varying float fade;
void vertex() {
	vec4 va = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec4 vb = MODELVIEW_MATRIX * vec4(CUSTOM0.xyz, 1.0);
	va.xyz *= 0.992; vb.xyz *= 0.992;          // un poco hacia la cámara: no quedan dentro de la cara
	vec4 a = PROJECTION_MATRIX * va;
	vec4 b = PROJECTION_MATRIX * vb;
	vec2 sa = a.xy / a.w * VIEWPORT_SIZE * 0.5;
	vec2 sb = b.xy / b.w * VIEWPORT_SIZE * 0.5;
	vec2 d = normalize(sb - sa + vec2(1e-5));
	vec2 nrm = vec2(-d.y, d.x) * CUSTOM0.w * tech_line_w * 0.5;
	a.xy += nrm / (VIEWPORT_SIZE * 0.5) * a.w;
	POSITION = a;
	fade = clamp(1.0 - (a.w - 8.0) / 30.0, 0.35, 1.0);   // las lejanas se aclaran
}
void fragment() {
	if (tech_line_k < 0.02) { discard; }
	ALBEDO = mix(vec3(0.97), vec3(0.14, 0.14, 0.15), tech_line_k * fade);
}
```
**Silueta (casco invertido, `tech_outline.gdshader`):**
```glsl
shader_type spatial;
render_mode unshaded, cull_front, depth_draw_opaque;
global uniform float tech_line_w;
global uniform float tech_line_k;
void vertex() {
	vec4 vp = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	float dist = max(-vp.z, 0.5);
	VERTEX += normalize(NORMAL) * tech_line_w * 0.0011 * dist;
}
void fragment() {
	if (tech_line_k < 0.02) { discard; }
	ALBEDO = mix(vec3(0.94), vec3(0.13, 0.13, 0.14), tech_line_k);
}
```
**Extracción de aristas (horneado):** por cada malla, recorrer los triángulos, agrupar por arista compartida y quedarse con las que unen caras cuyo ángulo diedro supera 25° (más las aristas de borde abierto). Armar el rectángulo de 4 vértices por arista con `CUSTOM0` y guardarlo en un `ArrayMesh` (formato con `ARRAY_CUSTOM0` RGBA_FLOAT). Unir las mallas estáticas cercanas en tramos de ~15 m.

### Reglas generales
- No cambies la física, el manejo ni la economía del juego: solo el aspecto.
- Que el estilo se pueda apagar sin recompilar y sin perder el aspecto original.
- Cuando algo no se vea bien, decímelo con la captura en vez de taparlo.

---

## PROMPT CORTO PARA GENERAR IMÁGENES DE REFERENCIA (cualquier generador de imágenes)

**Español:** «Captura de un videojuego de rally en estilo de dibujo técnico minimalista: superficies planas de color sólido pálido y tenue, sin texturas, sin sombras ni iluminación, polígonos bajos, aristas dibujadas con línea fina negra de grosor constante, contorno oscuro en la silueta de los autos, cielo liso gris muy claro, paleta de grises azulados, arena, mostaza y verde apagado. Tres imágenes: (1) interior de un auto deportivo visto desde el asiento del conductor: volante, tablero con velocímetro circular en línea, espejo retrovisor, pilares y parabrisas con la calle al frente; (2) calle de ciudad con edificios de cajas con ventanas en línea, veredas, marcas viales, semáforos y árboles de formas simples; (3) seis autos distintos en fila de tres cuartos frontal (compacto, sedán, hatch de rally, pickup, deportivo, utilitario), cada uno de un color distinto. Sin fotorrealismo, sin brillo, sin reflejos.»

**English:** "Rally racing game screenshot in a minimalist technical-drawing style: flat pale muted solid-colour surfaces, no textures, no shadows or lighting, low poly, thin constant-width black ink lines on edges, dark outline around car silhouettes, plain very light grey sky, palette of blue-greys, sand, mustard and muted green. Three images: (1) cockpit view from the driver's seat of a sports car with steering wheel, dashboard with a circular line-art speedometer, rear-view mirror, pillars and windshield showing the street; (2) city street with box buildings with line-drawn windows, sidewalks, road markings, traffic lights and simple-shaped trees; (3) six different cars lined up in front three-quarter view (compact, sedan, rally hatchback, pickup, sports car, van), each in a different colour. No photorealism, no gloss, no reflections." Negative prompt: photorealistic, textures, shadows, lighting, gradients, bloom, glossy reflections, high poly, noise.
