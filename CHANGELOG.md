# Cambios

## 1.1.0
- Aviso de versión nueva: los juegos de la Sala de Juegos cuentan su versión a tu hermandad y tu
  grupo; si alguien tiene una más nueva te avisa en el chat y en el menú (un addon no puede
  actualizarse solo).

## 1.0.2
- WoW Forever: los personajes tienen nombre y apellido. El addon ahora usa el nombre completo, así
  reconoce sus propios mensajes y las expediciones y rankings identifican bien a cada uno.

## 1.0.1
- Arreglo: en WoW no cargaba la interfaz ("más de 60 upvalues" en UI.lua). Los tests ahora revisan
  los límites del Lua de WoW (60 upvalues y 200 locales por función).

## 1.0.0
- Guía rápida en el LEEME, `/karazhan rendimiento` para medir cada cuadro en el juego.
- Test de rendimiento: unos 0,14 ms por paso del motor con 35 enemigos (meta: menos de 1 ms).
- Zip para publicar con `git archive` (ver LEEME).

## 0.8.0: expedición en equipo
- De 2 a 5 del grupo bajan por la misma cripta. Los compañeros de tu sala se ven como espectros y
  el puntaje es de todos.
- Se manda 1 mensaje cada 2 s, dentro del límite de WoW de 1 mensaje por segundo por prefijo.

## 0.7.0: Cripta del Día y rankings
- La Cripta del Día y la Semanal son la misma para todos.
- Ranking del reino y de la hermandad (sin ranking mundial).
- Los puntajes ajenos se comprueban volviendo a jugar su repetición.

## 0.6.0: pulido
- Sonidos, partículas, números de daño, sombras y pausa.
- Opciones, pistas y aviso al volar.

## 0.5.0: progreso entre partidas
- Campamento con raza (las 8 de WoW) y clase.
- Polvo arcano, desbloqueos, logros y bestiario.
- Guardado automático.

## 0.4.0: progresión y botín
- Niveles y mejoras, cofres y salas especiales.
- Bombas, objetos activos, 43 reliquias y conjuntos.

## 0.3.0: enemigos y biomas
- Seis biomas con peligros, nueve enemigos, élites y cinco jefes.

## 0.2.0: maqueteo
- Salas con puertas, jefe, píxel-art y la Sala de Juegos compartida.
