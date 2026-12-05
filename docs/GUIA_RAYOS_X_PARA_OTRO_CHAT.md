# Guía para el otro chat: rayos X estilo «Sniper Elite» (hecho bien)

Esta guía es para pegarle a la IA que trabaja en el otro juego. Referencia que ya funciona: este repositorio
(`webmaletin-art/Extracci-n-Vertical`, rama `main`). Capturas de cómo debe verse: `docs/rayos_x/01_inicio.png`, `02_media.png`, `03_final.png`.
Explicación de la arquitectura completa: `docs/RAYOS_X_PARA_OTRO_JUEGO.md`.

## 1. Qué está mal en la captura que mandó el dueño
| Lo que se ve | Por qué está mal | Cómo debe ser |
|---|---|---|
| Un **círculo plano** pegado en pantalla, con el fondo **borroso y oscuro** | Es un efecto 2D de pantalla (máscara + blur), no un corte del cuerpo | El cuerpo y la escena siguen **nítidos**. El agujero está **en el modelo 3D** (ropa y piel desaparecen en el espacio del mundo) |
| Adentro hay **manchas** (verde, rosa, barras blancas) | Son formas primitivas inventadas, no anatomía | Esqueleto **real** (costillas, columna, cráneo), órganos con forma y color propios, vasos |
| Se ve **a través de la piel** con el mismo tono anaranjado | La piel no se recorta: se dibuja una imagen encima | La piel/ropa se **descarta** (`discard`) dentro de la zona, con borde quemado y sangriento |
| No hay trayectoria ni daño | No se calculó qué tocó la bala | Se traza la bala por dentro: huesos fracturados, órganos perforados |
| El personaje no se mueve con la anatomía | Anatomía suelta | La anatomía comparte el **esqueleto y pesos** del personaje y se anima con él |

Regla de oro: **la ventana no es una imagen, es un agujero en el mundo 3D por el que se ve una anatomía real que está dentro del personaje.**

## 2. Orden de trabajo (no saltear pasos)
1. **Conseguir una anatomía real.** Modelo de esqueleto + órganos + vasos (Z-Anatomy, CC BY-SA 4.0, o uno propio). Agrupar en ~100 mallas con metadatos: `system` (hueso/órgano/vaso/nervio), `bone` (hueso del personaje al que sigue), `center`, `radius`. Reducir a ~100 000 triángulos en total para celular.
2. **Pegarla al personaje.** Ajustar escala y posición dentro de la piel (cada vértice adentro, con margen) y **copiar los pesos de piel** del vértice más cercano del personaje, para que use **el mismo Skeleton3D**. Comprobar en 5–8 poses (reposo, correr, agachado, muerte) que no sale por la piel. (Referencia: `tools/anatomy/fit_anatomy.gd`.)
3. **Ocultar la anatomía** (`visible = false`) y mostrarla sólo durante la toma.
4. **Material de piel con recorte por zona** (ver §3). Es lo que da el agujero.
5. **Material de anatomía con el mismo recorte** (ver §3): sólo se ve lo que cae dentro de la esfera de la herida.
6. **Trazar la bala** contra los triángulos de la anatomía (rayo → lista de lo que cruzó). De ahí: qué hueso se fractura, qué órgano/vaso queda perforado, y el daño.
7. **La toma:** cámara lenta (~35 %), cámara de costado acercándose a la herida, viñeta suave **sólo en los bordes** (no borronear el centro), sangre. Opcional: bala por dentro avanzando y mostrando las heridas en orden.
8. **Rendimiento:** precalentar los shaders (dibujar una vez fuera de pantalla), no reescribir uniforms si no cambiaron, armar los triángulos de trazado en un hilo, colores lisos.

## 3. El corazón de la técnica: recorte en espacio del mundo (Godot 4, GL Compatibility)
Uniforms comunes (los mismos valores a la piel y a la anatomía):
`uniform vec4 zone_c[4]` (posiciones de las heridas en el mundo), `uniform int zone_n`, `uniform float zone_r` (radio, ~0,14–0,25 m), `uniform float zone_rag` (irregularidad 0–0,3), `uniform vec3 cam_pos`.

Distancia irregular (el borde «mordido»):
```glsl
float zone_d_rag(vec3 p) {
	float best = 1e9;
	for (int i = 0; i < 4; i++) {
		if (i >= zone_n) break;
		vec3 q = p - zone_c[i].xyz;
		float n = fract(sin(dot(floor(q * 60.0), vec3(12.9898, 78.233, 37.719))) * 43758.5453);
		best = min(best, length(q) * (1.0 + (n - 0.5) * zone_rag));
	}
	return best;
}
```
Shader de la **piel/ropa** (se pone en `material_override` de cada malla del personaje, copiando su textura):
```glsl
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float zd = zone_d_rag(wp);
	if (zd < zone_r) { discard; }                              // aquí está el agujero
	vec4 t = texture(albedo_tex, UV) * albedo_color;
	float edge = 1.0 - smoothstep(zone_r, zone_r * 1.25, zd);  // borde quemado
	ALBEDO = mix(t.rgb, vec3(0.05, 0.0, 0.0), edge * 0.9);
}
```
Shader de la **anatomía** (misma función): `if (zone_d_rag(wp) > zone_r) discard;` y color liso por sistema
(hueso crema `0.86,0.8,0.66`; órgano rojizo `0.62,0.2,0.2`; vaso rojo/azul). Con `cull_disabled` y `depth_draw_always`.
Además descartar lo que queda **entre la cámara y la herida** (cilindro del rayo cámara→herida) para que nada tape.

Cómo se actualiza: al impactar, convertir el punto de impacto a mundo cada cuadro (el cuerpo se mueve) y pasarlo en `zone_c`.

## 4. Lo que NO hay que hacer
* No usar `SubViewport` + máscara circular ni blur de fondo: eso da exactamente la captura mala.
* No dibujar formas inventadas (esferas, cápsulas) como «órganos».
* No pintar la anatomía sobre la pantalla: tiene que ser geometría 3D con profundidad.
* No mostrar toda la anatomía: sólo lo que cae dentro de la zona.
* No cambiar el resto de la escena (no oscurecer ni desenfocar el entorno).

## 5. Cómo comprobar que quedó bien (criterios de aceptación)
1. Captura del momento del impacto: el personaje y el fondo **nítidos**; un agujero irregular en la ropa con borde oscuro-rojizo.
2. Dentro del agujero se **reconocen costillas, columna o cráneo** (según la zona) y órganos con forma.
3. Si el personaje se mueve durante la toma, el agujero y la anatomía **lo siguen**.
4. Un tiro a la cabeza muestra cráneo roto con astillas y cerebro; uno al pecho, costillas y pulmón/corazón.
5. Sin la toma, la anatomía no cuesta nada (mallas ocultas, sin cálculo por cuadro).
6. El primer disparo no se congela (shaders precalentados, triángulos armados al cargar).
7. Entregar capturas de 3 momentos (inicio, mitad, final) como las de `docs/rayos_x/`.

## 6. Qué copiar tal cual desde este repo
`systems/anatomy/anatomy_body.gd` (recorte, mallas, trazado, fragmentos), `systems/anatomy/bullet_time.gd` (la toma), `systems/actor/injuries.gd` + `data/anatomy_damage.json` (daño por estructura), `tools/anatomy/*` (ajuste y fracturas), `assets/anatomy/fit_v3/*.scn` (anatomía ya ajustada a 6 personajes, 109 MB; si el otro personaje es distinto hay que repetir el ajuste del paso 2). Acreditar Z-Anatomy (`assets/anatomy/CREDITOS.md`).

## 7. Prompt corto para pegarle a la otra IA
> Quiero el rayos X de «Sniper Elite» como en `docs/GUIA_RAYOS_X_PARA_OTRO_CHAT.md` del repo Extracción Vertical. Lo que hiciste (círculo 2D con fondo borroso y formas inventadas) está mal. Hacelo con: anatomía real pegada al esqueleto del personaje, shader de piel que descarta píxeles dentro de una esfera en el mundo, shader de anatomía recortada por la misma esfera, trazado de la bala contra la anatomía y cámara lenta con cámara de costado. Seguí los pasos 1–8 en orden, mostrame captura después de cada paso y no sigas al siguiente hasta que la captura cumpla el criterio.
