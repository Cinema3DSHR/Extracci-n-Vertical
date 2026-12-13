# Pendientes y notas para el PRÓXIMO mapa prerenderizado (dueño, 13/12/2026)

Alfa Full prerenderizado es el mapa de PRUEBA: «se ve bien» y anda muy bien en el teléfono (el dueño midió 39–42 FPS con 260 dibujos en el
mapa común, hasta 21–32 FPS en zonas con escombros/mucha sangre). Los mapas siguientes se hacen igual (Blender en Cinema3DSHR → mosaicos por
cuadrantes → cliente liviano). Antes de empezar, corregir/considerar:

1. **Los pies se esconden detrás de la fachada.** En algunos puntos del piso los pies del personaje quedan tapados por el borde del piso del
   cartel. Hipótesis a revisar con el render del próximo mapa: (a) el cabeceo de 10° desplaza el borde delantero de la losa (z ≈ +0,7 m) hacia
   abajo/arriba respecto del plano z = 0 donde caminan los actores; (b) velos de niebla de guerra en `Z_FRONT`; (c) orden de dibujo. Opciones:
   render sin cabeceo (0°) o con el borde delantero fuera del plano de los pies, y/o capa de PRIMER PLANO sólo donde haga falta.
2. **NPC atrapados** en algunos lugares (pasan de largo o quedan trabados): revisar mallas de navegación / colisiones de escombros y escaleras del
   mapa y probar con bots en cada zona.
3. **Cajas chicas con animación de trepar** (`climb`): el personaje usa la animación de trepar una caja ALTA y queda desfasado sobre cajas
   bajas. La animación debe elegirse según la ALTURA del obstáculo (bajo = paso/saltito, alto = trepar) y el cuerpo ajustarse a la altura real.
   Pantallas del dueño: personaje en el aire sobre bloques de escombro (primera captura) y sobre cajas.
4. Regla permanente: nada de luces, sombras ni sombreado del motor en mapas prerenderizados (ver `CLAUDE.md`).
5. Pendiente de publicar: retiro del Alfa Full 3D del menú (commit en la rama de trabajo, no subido a `main`).
