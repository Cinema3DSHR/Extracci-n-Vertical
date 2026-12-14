# Pendientes de C90 para un modelo más potente (Opus 5.5)

Todo lo de la ronda 2 que NO quedó resuelto, con lo necesario para retomarlo sin repetir el análisis.

1. **Rayos X / anatomía desde arriba en cámara lenta.** El dueño quiere ver, al abatir a alguien, el recorrido de la bala y la anatomía vistos desde arriba, con los NPC
   ligeramente inclinados y cayendo. El sistema existente (`BulletTime`, `AnatomyBody`, `Blood.wound`) es 2.5D y está congelado en la APK: reutilizarlo exige
   leer `docs/AUDITORIA_BULLET_TIME.md` y decidir si se hace un visor propio en el paquete de código (capa sobre el NPC con esqueleto/órganos vistos desde +Y).
2. **Muebles que no se distinguen del piso** (mesa beige sobre baldosa beige, etc.): se corrige EN EL RENDER (regla de mapas prerenderizados): `Cinema3DSHR/prerender/c90/escena.py`
   (materiales de cada parte en `data/maps/c90.json`, campo `m`). Pedir al dueño qué muebles, subir contraste/color y volver a renderizar los 35 mosaicos (release nueva `c90-v2`).
3. **Animaciones propias de asomarse** (hoy: corrimiento lateral 0,22 m + inclinación 9° del modelo). Hay `Leaning*` y `*_Cover_Sneak` en mixamo-respaldo (`animaciones/otras`, `caminar_correr`).
4. **Caída inclinada de los NPC vista desde arriba** y orientación del cuerpo al caer según la dirección del disparo (hoy usa las muertes del juego 2.5D).
6. **Animaciones: clasificación, heridos y muertes por impacto** → ver `docs/ANIMACIONES_CLASIFICACION.md` (todo medido y preparado).
5. **Pies/fusil sobre muebles bajos:** el fusil se echa atrás sólo contra obstáculos a 1,2 m de altura; muebles bajos (sofás 0,4–0,9 m) se frenan con la cápsula.
6. **Marcas de impacto en paredes** son un punto sobre el borde superior; evaluar un decal propio pequeño y sutil.
7. Medir en el Z2356: FPS con visión por cono (rayos cada 80 ms por NPC) y con las manchas (140 cuadros).
