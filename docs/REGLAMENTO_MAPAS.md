# Reglamento de mapas de las partidas rápidas

> **Norma permanente del dueño (26/12/2026).** Vale para todos los mapas presentes y futuros de las partidas rápidas; la torre de extracción tiene las suyas (`docs/NIGHTFALL.md`).
> La parte 1 dice cómo está puesto en el juego (se mantiene al día). La parte 2 es el texto del dueño, sin tocar.

## Parte 1 · Cómo está puesto en el juego

**Orden de la pantalla, siempre: MODO → MAPA → REGLAS → CONFIRMAR → PARTIDA.** Todo sale de dos archivos de datos; sumar un mapa o un modo no toca la lógica de la pantalla.

### `data/modos.json`: qué se juega
Cada modo trae lo de antes (`n`, `corto`, `icono`, `meta`, `min`, `reaparece`, `equipos`, `desc`, `solo`) y además:
- `reglas`: lo que se puede elegir en ese modo, en el orden en que se muestra. `{"k": clave, "t": título, "ops": [[valor, texto], …], "def": valor}`. La pantalla dibuja una fila por regla, sin saber qué significa.
- La partida recibe `reglas = {clave: valor}` y las pone encima de los valores del modo (`partida.preparar`): `meta`, `min` y `reaparece` pisan los de siempre; las demás las lee el árbitro de `cfg`.

### `data/fichas.json`: qué mapa sirve para qué
Una ficha por mapa: `ficha` (EV_MP_001…), `tema`, `tipos` (arquetipos A a G), `medidas` [ancho, largo, alto en m], `jugadores` {min, rec, max}, `distancias` {corta, media, larga: de 0 a 1}, `rasgos` (frases cortas) y `modos`:
- `modos.<modo>.estado`: `APROBADA`, `CONDICIONAL`, `NO` o `PENDIENTE`. **La pantalla muestra sólo las APROBADAS.**
- `modos.<modo>.opciones`: `[{"tam": "" | "chico", "variante": "" | "_7", "n": [jugadores por equipo aprobados]}]`. En los modos sin equipos, `n` es la mitad del total.
- `modos.<modo>.nota`: por qué es condicional o no va, en una frase.

- `modos.<modo>.partidas`: cuántas partidas simuladas respaldan esa fila.

Las medidas salen del mapa, no se escriben a mano, y un modo no se aprueba sin pasar las pruebas. **El archivo lo escribe `tools/mapas/ficha.py`** con lo medido (`docs/mapas/mediciones.json`), lo que cuenta cada mapa (`docs/mapas/descripciones.json`)
y los topes, que están todos juntos en `UMBRALES`. Sin partidas suficientes, queda CONDICIONAL: no se muestra.

### Los topes (lo que mide `ficha.py` en la computadora)
| Qué | Tope |
|---|---|
| Partidas por combinación | 3 como mínimo |
| Cae antes de los 5 s de volver | 8 % de las vueltas |
| Vuelve a la vista de un rival | 3 % |
| Vuelve a menos de 10 m de un rival habiendo otro lugar | 0,5 % |
| Arranca con un rival a la vista · invulnerable pasados los 2 s | ninguno |
| Tarda en volver a pelear | 20 s la mitad de las veces, 45 s casi siempre |
| Zonas peleadas (uno adentro y un rival a menos de 6 m) | 10 % del tiempo o más |
| Conquista | 4 minutos o más |
| Rondas | bomba 20 s, eliminación 15 s, 2 vs 2 9 s, 1 vs 1 7 s, o más (la del medio) |
| Una misma base gana · el que ataca en bomba | 60 % como mucho · entre 40 y 60 %. Se rechaza sólo si ni con el margen de error entra |

### `data/modos.json`: lo que se sumó
- `que`: la frase corta de qué hay que hacer. `cupo`: cantidades por equipo que admite (1 vs 1, 2 vs 2). `armas`: el modo sólo deja ésas (francotiradores).
- `reaparece` negativo = por oleadas: −10 es «todos juntos cada 10 s». En los modos por rondas es 0.
- Reglas que lee la partida: `meta`, `min`, `reaparece`, `armas` (`todas`, `pistolas`, `escopetas`, `precision`) y `fuego_amigo` (0 o 1). Cada una se comprueba en `tests/modos.tscn`.

### Reapariciones (R11 a R16)
En `systems/modes/aparicion.gd`; resumen en `docs/MAPAS_Y_MODOS.md` §3. Qué tiene que traer un mapa, campo por campo y modo por modo: ahí mismo, §3 bis.

### Lo que todavía no aplica o no se cumple
- **Servidor autoritativo, sincronización y pruebas con jugadores reales:** las partidas rápidas son contra bots y sin red. No aplica hasta que haya multijugador.
- **Rendimiento medido:** nada de esto se midió en el teléfono (Z2356).
- **Diagramas de rutas y de líneas de visión:** las herramientas los calculan en números (`tests/medir_mapa`), pero no los dibujan.
- **Casi todos los modos de los siete mapas viejos quedaron CONDICIONAL por falta de partidas**, no porque hayan fallado: se dejó de medir porque esos mapas se retiran. Hoy sólo DUELO en cuatro tamaños chicos y PRÁCTICA están aprobados.
- **PRÁCTICA** se aprueba con el terreno medido y sin partidas: no tiene reloj, puntos ni lados.
- **FRANCOTIRADORES** no tiene ningún mapa: el modo está hecho y probado, y espera uno con tiro largo.

## Parte 2 · El texto del dueño

PROMPT MAESTRO — SISTEMA UNIVERSAL DE DISEÑO, CLASIFICACIÓN Y SELECCIÓN DE MAPAS MULTIJUGADOR

Proyecto: EXTRACCIÓN VERTICAL
Motor: Godot 4.7.2
Plataforma: Android
Documento: Reglamento maestro de mapas multijugador
Prioridad: Norma permanente de diseño y organización.


### 1. TU RESPONSABILIDAD

Actuá como responsable de diseño de niveles, arquitectura de mapas y diseño competitivo de EXTRACCIÓN VERTICAL.

Tu responsabilidad es establecer una metodología permanente para diseñar, clasificar, validar y organizar todos los mapas multijugador presentes y futuros.

No diseñes mapas arbitrariamente.

Cada mapa debe tener una finalidad jugable, una estructura espacial coherente y una lista de modos para los cuales realmente está preparado.

Debés cumplir este reglamento cada vez que se solicite un mapa nuevo, una modificación de un mapa existente o una ampliación del catálogo.

El reglamento se aplica a todo el proyecto, no solamente a la Fábrica de Vidrio Blindado.

Reglas generales de desarrollo

- No reconstruyas el proyecto desde cero.
- No elimines mapas existentes sin autorización.
- No mezcles sistemas de otros proyectos.
- No modifiques innecesariamente el sistema de renderizado prerenderizado.
- Conservá los personajes, armas, animaciones, físicas y sistemas existentes.
- Respetá la arquitectura híbrida de escenarios prerenderizados y objetos dinámicos 3D.
- Conservá la calidad visual establecida en las pruebas del proyecto.
- Antes de modificar código existente, inspeccioná su funcionamiento real.
- No inventes características técnicas que no hayan sido comprobadas.


### 2. ORDEN OBLIGATORIO DE SELECCIÓN DE PARTIDA

La organización de la interfaz debe seguir exactamente este orden:

#### ETAPA 1 — Selección del modo

Primero se muestran los modos de juego disponibles.

El jugador selecciona el tipo de partida que quiere jugar.

Ejemplos:

- Duelo por equipos.
- Todos contra todos.
- Dominación.
- Hardpoint.
- Headquarters.
- Baja confirmada.
- Juego de armas.
- Eliminación por rondas.
- Duelo 1 vs 1.
- Duelo 2 vs 2.
- Combate de francotiradores.

#### ETAPA 2 — Selección del mapa

Después de seleccionar el modo, se muestran exclusivamente los mapas que tengan compatibilidad aprobada para ese modo.

No mostrar mapas incompatibles.

Cada tarjeta de mapa debe mostrar:

- Nombre.
- Imagen representativa.
- Temática.
- Dimensiones.
- Cantidad recomendada de jugadores.
- Cantidad mínima y máxima validada.
- Características principales.
- Distancias de combate.
- Compatibilidad con el modo seleccionado.

Si un mapa solamente admite determinadas configuraciones de jugadores, debe indicarlo.

#### ETAPA 3 — Configuración de partida

Una vez seleccionado el mapa, se muestra la configuración de la partida.

La configuración debe construirse dinámicamente según el modo y las capacidades del mapa.

Ejemplo para Duelo por equipos:

Cantidad de jugadores por equipo

- 1 vs 1.
- 2 vs 2.
- 3 vs 3.
- 4 vs 4.
- 5 vs 5.
- 6 vs 6.

Mostrar solamente las configuraciones validadas para ese mapa.

Límite de eliminaciones

- 20. 
- 30. 
- 50. 
- 75. 
- 100. 

Duración

- 5 minutos.
- 7 minutos.
- 10 minutos.
- 15 minutos.

Reaparición

- 3 segundos.
- 5 segundos.
- 7 segundos.
- Por oleadas, cuando corresponda.

Otras reglas

- Fuego amigo.
- Multiplicadores.
- Rachas.
- Armamento permitido.
- Bonificaciones.
- Medallas.
- Condiciones de victoria.

No mostrar opciones que no correspondan al modo seleccionado.

La cantidad de equipos también debe estar separada de la cantidad de jugadores por equipo.

TDM tradicional utiliza dos equipos. Una variante de tres equipos solamente debe habilitarse cuando exista un modo específico y el mapa haya sido diseñado y validado para tres facciones.

#### ETAPA 4 — Resumen y comienzo

Mostrar:

- Modo.
- Mapa.
- Jugadores.
- Equipos.
- Objetivo.
- Duración.
- Reglas especiales.

Después se inicia la partida.

ORDEN INMODIFICABLE: MODO → MAPA → REGLAS → CONFIRMACIÓN → PARTIDA.


### 3. CLASIFICACIÓN UNIVERSAL DE MAPAS

Cada mapa debe pertenecer a uno o varios arquetipos.

Los arquetipos no son temáticas visuales. Son estructuras espaciales y funcionales.

#### TIPO A — MAPA DE TRES CARRILES

Características:

- Dos extremos principales.
- Tres rutas de circulación.
- Una ruta central de enfrentamiento.
- Dos rutas laterales.
- Conexiones secundarias.
- Coberturas distribuidas.
- Sectores de aparición opuestos.
- Puntos de encuentro reconocibles.

Uso principal:

- Team Deathmatch.
- Dominación.
- Baja confirmada.

Uso condicionado:

- Hardpoint.
- Headquarters.
- Free For All.
- Gun Game.

No obligar a que las tres rutas sean corredores rectos y paralelos. Pueden curvarse, conectarse y compartir sectores.

La regla es mantener varias opciones de circulación y evitar que una única ruta controle todo el mapa.

#### TIPO B — ARENA DE COMBATE DISTRIBUIDO

Características:

- Múltiples sectores conectados.
- Circulación multidireccional.
- Ausencia de un único frente de combate.
- Varias posiciones de aparición.
- Coberturas distribuidas.
- Distancias de enfrentamiento variadas.
- Buena conectividad entre sectores.

Modos principales:

- Free For All.
- Gun Game.
- Duelo 1 vs 1.
- Duelo 2 vs 2.

Uso condicionado:

- Team Deathmatch con equipos pequeños.

FFA requiere especial atención a la distribución de jugadores y apariciones. No reutilizar automáticamente los puntos de aparición de un TDM.

#### TIPO C — MAPA DE CONTROL TERRITORIAL

Características:

- Varios sectores importantes.
- Zonas de control distribuidas.
- Rutas alternativas hacia los objetivos.
- Coberturas parciales.
- Rotación entre objetivos.
- Posibilidades de atacar y recuperar posiciones.

Modos principales:

- Dominación.
- Hardpoint.
- Headquarters.

Uso condicionado:

- Team Deathmatch.
- Baja confirmada.

#### TIPO D — MAPA DE COMBATE CERRADO

Características:

- Habitaciones pequeñas y medianas.
- Pasillos interconectados.
- Distancias cortas.
- Coberturas próximas.
- Varias entradas y conexiones.
- Rotaciones rápidas.
- Visibilidad controlada.

Modos principales:

- Gun Game.
- Free For All.
- Duelo 1 vs 1.
- Duelo 2 vs 2.
- Team Deathmatch de pocos jugadores.

Uso condicionado:

- Eliminación por rondas.

#### TIPO E — MAPA TÁCTICO DE ELIMINACIÓN

Características:

- Distribución de sectores.
- Coberturas relevantes.
- Rutas alternativas.
- Información limitada.
- Zonas de control.
- Enfrentamientos con mayor importancia individual.
- Menos exposición accidental.

Modos principales:

- Eliminación por rondas.
- Duelo 2 vs 2.
- Combate táctico por equipos.

No aplicar automáticamente la misma densidad de coberturas ni la misma distribución de spawns de un TDM.

#### TIPO F — MAPA DE FRANCOTIRADORES

Características:

- Líneas de visión largas intencionales.
- Coberturas intermedias.
- Posiciones elevadas.
- Rutas para desplazarse entre posiciones.
- Flanqueos.
- Contrajuego para posiciones dominantes.

Modos principales:

- Combate de francotiradores.
- Duelo de francotiradores.
- Variantes por equipos.

No convertir cualquier mapa abierto en un mapa de francotiradores. Debe diseñarse expresamente para ese tipo de combate.

#### TIPO G — MAPA MIXTO MULTIFUNCIÓN

Características:

- Combinación equilibrada de zonas abiertas y cerradas.
- Circulación mediante varios sectores.
- Coberturas de distintas alturas.
- Distancias cortas y medias.
- Zonas de objetivos.
- Posiciones de aparición alternativas.

Puede admitir varios modos, siempre que cumpla las condiciones particulares de cada uno.

La compatibilidad nunca se asigna solamente por la apariencia del mapa.


### 4. MATRIZ DE MODOS COMPATIBLES

Utilizá esta clasificación como punto de partida para filtrar mapas.

Tipo de mapa| Modos principales| Modos adicionales
Tres carriles| TDM, Dominación, KC| HP, HQ, FFA
Arena distribuida| FFA, Gun Game| 1v1, 2v2
Control territorial| Dominación, HP, HQ| TDM, KC
Combate cerrado| FFA, Gun Game, 1v1, 2v2| TDM pequeño
Eliminación táctica| Eliminación, 2v2| TDM táctico
Francotiradores| Sniper, duelo sniper| TDM sniper
Mixto| TDM, KC, Dominación| HP, HQ, FFA, Gun Game

Abreviaturas:

- TDM: Team Deathmatch.
- FFA: Free For All.
- DOM: Dominación.
- HP: Hardpoint.
- HQ: Headquarters.
- KC: Kill Confirmed.

Esta matriz es orientativa. La compatibilidad final de cada mapa se determina mediante validación.

Reglas particulares

TDM

- Preferentemente dos equipos.
- Frente de combate legible.
- Varias rutas entre bases.
- Reaparición individual.
- Evitar zonas de aparición expuestas.
- Ritmo de enfrentamiento rápido.

FFA

- Sin equipos.
- Apariciones distribuidas por el mapa.
- Mayor cantidad de ubicaciones candidatas.
- Evitar que varios jugadores aparezcan frente a frente.
- Evitar sectores vacíos o zonas controladas por un único jugador.
- Evaluar la densidad de jugadores respecto del tamaño.

Dominación

- Tres objetivos identificados como A, B y C.
- Posiciones equilibradas.
- Zona B como posible sector central disputado.
- No ubicar los tres objetivos en una única línea obligatoria.
- Varias rutas hacia cada objetivo.
- Cobertura parcial.
- Reapariciones por equipo y sistema de oleadas opcional.

Hardpoint

- Posiciones de objetivo predefinidas.
- Entre 4 y 5 posiciones como configuración inicial recomendada.
- Rotación equilibrada.
- Al menos dos accesos a cada posición.
- Evitar posiciones imposibles de recuperar.
- Reapariciones configurables por oleadas.

Headquarters

- Sectores de HQ identificados.
- Múltiples accesos.
- Alternativas de ataque.
- Coberturas defensivas con contrajuego.
- Validar la mecánica de bloqueo de reaparición del equipo defensor.

Kill Confirmed

- Compatible con mapas de TDM si se validan las rutas de recogida.
- Las identificaciones deben poder recuperarse.
- Evitar que caigan en posiciones inaccesibles.
- Mantener rutas alternativas para disputarlas.

Gun Game

- Diversidad de distancias.
- Circulación rápida.
- Espacios para armas de corto y medio alcance.
- Evitar que una categoría de armas resulte injustamente perjudicada.

Eliminación por rondas

- Sin reaparición normal durante la ronda.
- Información y posicionamiento importantes.
- Balance entre rutas y zonas de encuentro.
- Tiempo de ronda suficiente para resolver el combate.

1v1 y 2v2

- Arenas compactas.
- Alta legibilidad.
- Pocas zonas de camping dominante.
- Rutas de flanqueo proporcionadas al tamaño.
- Apariciones enfrentadas pero protegidas.

Francotiradores

- Distancias largas intencionales.
- Posiciones alternativas.
- Protección y contraataque.
- Ninguna posición debe controlar toda la arena.


### 5. REGLAMENTO DE ORGANIZACIÓN ESPACIAL

Estas reglas son obligatorias como criterios de diseño, pero sus parámetros numéricos deben ajustarse a cada escala y modo.

#### R01 — Identidad jugable

Todo mapa debe responder antes de su producción:

- ¿Para qué modo fue creado?
- ¿Qué cantidad de jugadores admite?
- ¿Qué distancia de combate prioriza?
- ¿Qué rutas ofrece?
- ¿Qué tipo de enfrentamientos pretende generar?

#### R02 — Simetría funcional

Los equipos deben tener oportunidades comparables.

No es obligatorio espejar visualmente el mapa.

Comparar:

- Tiempo de llegada.
- Coberturas.
- Accesos.
- Alturas.
- Visibilidad.
- Flanqueos.
- Posiciones dominantes.

#### R03 — Rutas alternativas

Los mapas de combate por equipos deben ofrecer alternativas de circulación.

La estructura de tres carriles es una herramienta recomendada, no una plantilla obligatoria.

No debe existir un único camino imprescindible salvo que el modo lo requiera.

#### R04 — Líneas de visión

Clasificar cada línea de visión como:

1. Intencional y equilibrada.
2. Intencional con contrajuego.
3. Accidental y a corregir.

Las líneas que permiten atacar directamente una zona de aparición protegida deben corregirse.

#### R05 — Cobertura

Combinar:

- Coberturas permanentes.
- Coberturas parciales.
- Coberturas destructibles.
- Zonas abiertas.
- Sectores de rotación.

La cobertura nunca debe impedir completamente la circulación ni convertir una posición en inexpugnable.

#### R06 — Puntos elevados

Toda posición elevada dominante debe tener contrajuego.

Debe existir alguna combinación de flanqueo, exposición, acceso alternativo o limitación de campo de visión.

#### R07 — Cuellos de botella

Se permiten cuando son intencionales.

Deben tener opciones de contrajuego y no bloquear el único acceso a un objetivo.

#### R08 — Flujo circular

Siempre que la estructura lo permita, conectar sectores mediante circuitos que faciliten rotar y cambiar de dirección.

No todos los mapas necesitan ser completamente circulares.

#### R09 — Lectura espacial

Cada sector debe poder reconocerse mediante arquitectura, señalética, iluminación, colores y elementos distintivos.

El jugador debe comprender dónde está sin tener que abrir continuamente el mapa.

#### R10 — Tamaño y densidad

El tamaño debe corresponder a la cantidad de jugadores.

No agrandar mapas simplemente para hacerlos visualmente más impresionantes.

Cada sector debe justificar su presencia mediante movimiento, combate, objetivos o decisiones tácticas.


### 6. SISTEMA MAESTRO DE REAPARICIONES

Las reapariciones deben ser específicas de cada modo y mapa.

#### R11 — Catálogo de apariciones

Cada mapa debe contar con múltiples candidatos de aparición.

Cada candidato debe guardar:

- ID.
- Posición.
- Equipo o facción habilitada.
- Área de seguridad.
- Salidas.
- Distancia a objetivos.
- Líneas de visión críticas.
- Capacidad de aparición.
- Estado disponible o bloqueado.

No utilizar un número fijo universal de spawns para todos los mapas.

La cantidad debe escalar con jugadores, sectores y simultaneidad de reapariciones.

#### R12 — Evaluación dinámica

El sistema debe evaluar:

- Distancia al enemigo más cercano.
- Línea de visión.
- Tiempo necesario para quedar expuesto.
- Enemigos mirando hacia la posición.
- Combates recientes.
- Historial de apariciones.
- Cantidad de aliados próximos.
- Proximidad a objetivos.
- Posibilidades de salida.
- Riesgo de spawn camping.

Elegir el candidato más seguro entre los disponibles, pero evitar que la selección se vuelva completamente predecible.

#### R13 — Historial

Mantener un registro reciente de ubicaciones utilizadas.

Penalizar las repeticiones excesivas.

No forzar una reaparición en una zona que haya quedado peligrosa solamente porque el sistema quiera distribuir jugadores uniformemente.

#### R14 — Protección

La protección de aparición debe ser limitada y controlada.

Podrá utilizarse una ventana breve de protección en situaciones necesarias.

Nunca permitir que un jugador dispare mientras disfruta de invulnerabilidad.

La protección debe terminar cuando el jugador comienza a atacar o al concluir el intervalo.

Validar esta mecánica para que no pueda explotarse.

#### R15 — Prueba de seguridad

Todo mapa debe superar pruebas de muerte inmediatamente después de reaparecer.

La prueba de cinco segundos es un criterio de evaluación: comprobar si existen muertes causadas por exposiciones inevitables, líneas directas o spawn camping.

No significa que el jugador deba ser invulnerable durante cinco segundos.

#### R16 — FFA

El sistema FFA debe ser independiente del sistema de TDM.

Debe distribuir jugadores por el mapa, evitar apariciones frente a enemigos y controlar la densidad en cada sector.

No utilizar automáticamente los mismos puntos de aparición de un modo por equipos.


### 7. ELEMENTOS DESTRUCTIBLES Y DINÁMICOS

Todo mapa puede contar con objetos interactivos y destructibles.

Ejemplos:

- Vidrios.
- Paneles.
- Puertas.
- Ventanas.
- Barreras.
- Muebles.
- Cajas.
- Vehículos.
- Objetos industriales.
- Maquinaria.
- Estructuras móviles.

#### R17 — Estados definidos

Todo elemento debe contar con estados bien identificados.

Ejemplo de un panel de vidrio:

- Intacto.
- Primer impacto.
- Agrietado.
- Muy dañado.
- Destruido.
- Restos o limpieza, si corresponde.

#### R18 — Impacto competitivo

Para cada elemento documentar:

- Qué bloquea.
- Qué permite ver.
- Qué cobertura proporciona.
- Qué rutas modifica.
- Qué sucede al destruirse.
- Qué contrajuego existe.

#### R19 — Sincronización

El servidor debe confirmar los cambios importantes del mundo.

Los clientes deben recibir el estado correspondiente de puertas, vidrios y objetos.

Evitar que cada cliente tenga versiones diferentes del mismo mapa.

#### R20 — Navegación

Los objetos dinámicos deben contar con estados de colisión y navegación bien definidos.

Evitar reconstrucciones costosas de navegación en cada pequeño impacto.

Usar conexiones o rutas predefinidas cuando sea apropiado.


### 8. FICHA TÉCNICA OBLIGATORIA DE CADA MAPA

Cada mapa debe contar con un manifiesto estructurado.

Propuesta de campos:

{
  "map_id": "EV_MP_001",
  "map_name": "Fabrica de Vidrio Blindado",
  "theme": "industrial_glass_factory",
  "archetypes": ["three_lane", "objective_control"],
  "dimensions": {
    "width": 0,
    "length": 0,
    "height": 0
  },
  "players": {
    "min": 2,
    "recommended": 10,
    "max": 12
  },
  "teams": {
    "supported_counts": [2],
    "players_per_team": [1, 2, 3, 4, 5, 6]
  },
  "symmetry": "functional",
  "lanes": 3,
  "sectors": [],
  "combat_ranges": {
    "close": 0,
    "medium": 0,
    "long": 0
  },
  "spawn_zones": [],
  "objectives": [],
  "destructibles": [],
  "dynamic_obstacles": [],
  "sightlines": [],
  "supported_modes": [],
  "conditional_modes": [],
  "unsupported_modes": [],
  "validation": {
    "status": "not_tested",
    "tests": []
  }
}

Los valores deben reemplazarse por mediciones reales del mapa. No conservar dimensiones ficticias ni declarar compatibilidad sin validación.

Usar recursos de datos tipados si la arquitectura existente de Godot lo permite. JSON puede utilizarse para intercambio, herramientas o manifiestos externos.


### 9. VALIDACIÓN AUTOMÁTICA Y MANUAL

Crear una metodología de validación que se aplique antes de publicar un mapa.

#### R21 — Validación de rutas

Medir:

- Distancias.
- Tiempos de recorrido.
- Cantidad de rutas.
- Conectividad.
- Callejones sin salida.
- Alternativas de circulación.

#### R22 — Validación de visibilidad

Generar un diagnóstico de las líneas de visión relevantes.

Identificar:

- Líneas directas entre bases.
- Líneas hacia apariciones.
- Ángulos accidentales.
- Posiciones dominantes.
- Coberturas insuficientes.

#### R23 — Validación de objetivos

Verificar que los objetivos tengan accesos y contrajuego.

No declarar un objetivo balanceado exclusivamente por estar colocado en el centro geométrico.

#### R24 — Validación de reaparición

Simular jugadores y registrar:

- Distancias de seguridad.
- Exposición.
- Tiempo de contacto.
- Repetición.
- Spawn camping.
- Tiempo de vuelta al combate.

#### R25 — Validación de compatibilidad

Un mapa solo se habilita para un modo después de cumplir los requisitos estructurales y funcionales de ese modo.

#### R26 — Estado del mapa

Cada compatibilidad debe tener un estado:

- APROBADA.
- CONDICIONAL.
- NO COMPATIBLE.
- PENDIENTE DE PRUEBA.

La selección de mapas mostrará solamente las compatibilidades aprobadas para la configuración solicitada.

Las condiciones especiales deben quedar documentadas.

#### R27 — Prueba con jugadores

La validación automática no reemplaza las partidas de prueba.

Registrar:

- Tiempo hasta el primer encuentro.
- Tiempo promedio para regresar al combate.
- Frecuencia de muertes tras reaparecer.
- Distribución de rutas utilizadas.
- Uso de coberturas.
- Tiempo de control de objetivos.
- Sectores ignorados.
- Posiciones dominantes.
- Diferencias de rendimiento entre equipos.

No aprobar un mapa competitivo basándose únicamente en inspección visual.


### 10. REGLAMENTO TÉCNICO PARA GODOT 4.7.2 Y ANDROID

Respetar la arquitectura técnica existente de EXTRACCIÓN VERTICAL.

#### R28 — Escenografía prerenderizada

La escenografía estática debe utilizar el sistema prerenderizado establecido en el proyecto.

Mantener:

- Imágenes originales.
- Mosaicos.
- Iluminación y sombras horneadas.
- Profundidad y oclusión cuando existan.
- Coordenadas y escalas.
- Separación entre fondo y elementos interactivos.

No transformar arbitrariamente un mapa prerenderizado en una escena 3D tradicional.

#### R29 — Elementos dinámicos

Separar claramente:

- Personajes.
- Armas.
- Puertas móviles.
- Vehículos interactivos.
- Vidrios destructibles.
- Efectos.
- Objetos recogibles.

#### R30 — Colisiones

Las colisiones deben ser simplificadas, coherentes con la navegación y separadas del arte.

No generar colisiones por cada pequeño detalle visual del prerenderizado.

#### R31 — Rendimiento

No imponer un presupuesto universal de triángulos o draw calls sin medir el dispositivo objetivo.

Utilizar presupuestos por perfil de dispositivo.

Medir:

- FPS y tiempo por cuadro.
- CPU y GPU.
- Draw calls.
- Triángulos.
- Memoria RAM.
- Memoria de texturas.
- Mosaicos residentes.
- Tiempo de carga.
- Picos de memoria.
- Cantidad de objetos dinámicos.

Mantener pruebas en dispositivos Android reales.

#### R32 — Compresión y streaming

No cambiar automáticamente el sistema de compresión de texturas.

Toda decisión sobre Basis Universal, ETC2, ASTC, PNG, WebP o KTX2 debe evaluarse según el uso 2D o 3D de la textura, el renderizador y el hardware.

El streaming debe cargar los sectores y mosaicos necesarios según las condiciones de visibilidad y proximidad de cámara.

Evitar recargar continuamente texturas que están entrando y saliendo del límite de cámara.

#### R33 — Multijugador

El servidor debe ser autoridad de los estados competitivos:

- Muertes.
- Reapariciones.
- Objetivos.
- Destrucción.
- Puntuación.
- Resultados.

Validar entradas remotas y evitar confiar en resultados informados por el cliente.

No transmitir innecesariamente toda la geometría ni el estado visual de cada detalle estático.


### 11. NORMAS PARA CREAR UN MAPA NUEVO CUANDO EL USUARIO LO SOLICITE

Cada vez que el usuario pida un mapa, seguir este procedimiento.

#### FASE 1 — Interpretar la solicitud

Identificar:

- Modo principal.
- Cantidad de jugadores.
- Tipo de enfrentamiento.
- Temática.
- Tamaño deseado.
- Distancias de combate.
- Verticalidad.
- Elementos interactivos.
- Necesidades especiales.

Si el usuario solicita solamente una temática, inferir una estructura razonable, pero no inventar requisitos que modifiquen el proyecto.

#### FASE 2 — Seleccionar el arquetipo

Elegir el tipo de mapa que mejor responde a la solicitud.

Justificar brevemente la elección.

#### FASE 3 — Crear el plano

Antes de desarrollar imágenes finales, diseñar un plano superior que incluya:

- Límites.
- Sectores.
- Apariciones.
- Objetivos.
- Rutas.
- Coberturas.
- Líneas de visión importantes.
- Elementos destructibles.
- Zonas peligrosas.

El plano debe ser legible y estar correctamente organizado.

#### FASE 4 — Evaluar el plano

Comprobar:

- Equilibrio.
- Tiempos.
- Conectividad.
- Accesos.
- Rutas alternativas.
- Líneas de visión.
- Seguridad de apariciones.
- Capacidad para el modo previsto.

Corregir el plano antes de producir la escenografía.

#### FASE 5 — Desarrollar la temática visual

Después de aprobar el plano, crear:

- Vista general.
- Imágenes de cada sector.
- Elementos individuales.
- Coberturas.
- Vehículos.
- Objetos interactivos.
- Variantes de destrucción.
- Referencias de iluminación.

Mantener coherencia entre todas las imágenes.

En los mapas prerenderizados, no modificar la distribución espacial durante la producción artística sin actualizar el plano y su validación.

#### FASE 6 — Crear el manifiesto

Generar la ficha técnica y los metadatos.

Registrar los modos compatibles y las configuraciones permitidas.

#### FASE 7 — Probar y aprobar

Realizar pruebas de circulación, combate, visibilidad, reaparición y rendimiento.

No declarar aprobado un mapa sin completar las validaciones correspondientes.


### 12. ORGANIZACIÓN DEL CATÁLOGO DE MAPAS

El catálogo debe ser escalable.

No crear una implementación distinta para cada mapa.

Crear un sistema común de registro y lectura de metadatos.

Cada mapa debe poder incorporarse al catálogo sin necesidad de modificar manualmente la lógica general de selección de modos.

La interfaz consulta los metadatos y filtra automáticamente los mapas compatibles.

Cuando se agrega un nuevo mapa, debe aparecer en los modos correspondientes después de superar la validación.

No agregar automáticamente un mapa a todos los modos por el simple hecho de existir.


### 13. COMPORTAMIENTO ESPERADO AL RECIBIR NUEVAS SOLICITUDES

Ejemplos de solicitudes que el sistema debe interpretar correctamente:

Solicitud A:
"Creame un mapa industrial para TDM 5 contra 5".

Resultado:

- Elegir arquetipo compatible.
- Diseñar dos bases.
- Evaluar rutas.
- Distribuir coberturas.
- Definir puntos de aparición.
- Crear plano.
- Validar.
- Preparar imágenes.

Solicitud B:
"Quiero una arena de todos contra todos".

Resultado:

- No utilizar automáticamente una distribución de dos bases.
- Diseñar circulación multidireccional.
- Distribuir apariciones.
- Evitar enfrentamientos inevitables al reaparecer.
- Evaluar densidad y capacidad.

Solicitud C:
"Quiero un mapa para Dominación".

Resultado:

- Diseñar tres objetivos A, B y C.
- Comprobar distancias.
- Crear varios accesos.
- Equilibrar la posición central.
- Validar rotaciones y defensa.

Solicitud D:
"Quiero una arena para 1 vs 1".

Resultado:

- Diseñar un mapa pequeño.
- Garantizar legibilidad.
- Evitar posiciones dominantes.
- Crear dos apariciones protegidas.
- Evitar ampliar innecesariamente la estructura.

Solicitud E:
"Quiero hacer un mapa para varios modos".

Resultado:

- Diseñar un arquetipo multifunción.
- Identificar qué características permiten reutilizarlo.
- Validar cada modo individualmente.
- Declarar compatibilidades aprobadas, condicionadas o rechazadas.


### 14. DOCUMENTACIÓN QUE DEBE MANTENERSE

Mantener una documentación centralizada:

- Reglamento maestro.
- Catálogo de mapas.
- Fichas individuales.
- Diagramas de rutas.
- Diagramas de líneas de visión.
- Registro de apariciones.
- Matriz de compatibilidad.
- Resultados de validaciones.
- Pruebas de rendimiento.
- Historial de modificaciones.

No duplicar documentación con distintas versiones contradictorias.

Toda modificación importante debe quedar registrada.


### 15. INSTRUCCIÓN DE IMPLEMENTACIÓN EN EL PROYECTO ACTUAL

Antes de implementar:

1. Inspeccioná cómo están organizados actualmente los modos de juego.
2. Identificá cómo se cargan los mapas.
3. Localizá la interfaz de selección existente.
4. Identificá los sistemas de aparición y puntuación.
5. Revisá si existen metadatos reutilizables.
6. Detectá qué partes pueden integrarse sin romper funcionalidades.

Después implementá progresivamente:

A. Sistema de registro de mapas y metadatos.

B. Clasificación por arquetipos y modos compatibles.

C. Flujo de selección: modo → mapa → configuración → partida.

D. Configuración dinámica de reglas por modo.

E. Validación de límites de jugadores y equipos.

F. Herramientas de diagnóstico de mapas.

G. Integración con los sistemas de aparición y objetivos existentes.

No reescribas sistemas que ya funcionan cuando puedan ampliarse.

No inventes nombres de archivos, escenas o clases. Primero buscá los recursos reales del proyecto.

Si algo no existe, proponé una integración compatible con la arquitectura actual.

Si alguna parte no puede implementarse con seguridad, documentá el motivo y no simules que quedó terminada.


### 16. CRITERIO FINAL DE APROBACIÓN

Un mapa no se considera terminado por tener una buena apariencia.

Para aprobarlo debe cumplir:

- Identidad jugable definida.
- Plano validado.
- Circulación equilibrada.
- Líneas de visión revisadas.
- Coberturas con contrajuego.
- Apariciones seguras.
- Capacidad de jugadores comprobada.
- Modos compatibles declarados.
- Configuraciones permitidas identificadas.
- Elementos dinámicos correctamente integrados.
- Rendimiento medido.
- Documentación actualizada.

REGLA FUNDAMENTAL:

UN MAPA DEBE DISEÑARSE PARA SU FINALIDAD JUGABLE. LOS MODOS SE SELECCIONAN PRIMERO; LOS MAPAS SE FILTRAN SEGÚN SU COMPATIBILIDAD; Y LAS REGLAS DE LA PARTIDA SE CONFIGURAN DESPUÉS DE ELEGIR EL MAPA.

No confundir temática, apariencia y compatibilidad competitiva.

Este reglamento es la norma permanente para todos los mapas de EXTRACCIÓN VERTICAL.
