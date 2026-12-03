# Criptas de Karazhan

Roguelite de acción para WoW Forever, con vista desde arriba. Bajas por las criptas sin fondo de
Karazhan sala por sala:
- cada sala se cierra al entrar y se abre al limpiarla;
- cada piso tiene un jefe que guarda la escalera;
- cada piso es más difícil.

Todo pasa dentro del addon, con arte propio.

**Estado: 1.1.0.** Cambios en [CHANGELOG.md](CHANGELOG.md). Incluye:
- **Expedición en equipo** (2 a 5 del grupo): todos bajan por la misma cripta, se ven como espectros
  en la misma sala y suman un puntaje de equipo. Solo mensajes de addon al grupo, cada 2 s;
- **Cripta del Día** y **Cripta de la Semana**: la misma cripta para todos, sin desbloqueos, con
  ranking del reino (canal oculto, como Asedio) y de la hermandad por temporadas de 30 días. Sin
  ranking mundial ni nada externo. Cada puntaje ajeno se comprueba volviendo a jugar su repetición
  (semilla + teclas): si no da lo mismo, queda fuera;
- pulido: sonidos del juego, partículas, números de daño, una pausa corta en cada golpe, sombras,
  enemigos que aparecen y se desvanecen, pausa (P), opciones (sonido, sacudida, modo daltónico,
  tamaño de ventana, aviso al volar), pistas para la primera vez y un aviso para jugar en los vuelos;
- un campamento antes de bajar: eliges **raza** (las 8 de WoW, cada una con su aspecto y un rasgo
  racial; por defecto la tuya) y **clase** (Guerrero, Mago, Cazador, Pícaro, Sacerdote; la tuya
  viene abierta, las demás se desbloquean);
- polvo arcano al terminar cada partida para comprar desbloqueos (clases, mejoras iniciales, salas
  de desafío, la Bóveda con reliquias épicas y legendarias), 16 logros, bestiario y estadísticas;
- la partida se guarda sola al cambiar de sala, al cerrar la ventana y al salir del juego;
- pisos generados de 6 a 14 salas, con puertas que se abren al limpiar;
- 6 biomas con sus peligros (pinchos, agua, runas de fuego), 9 enemigos, élites y un jefe por bioma;
- experiencia y niveles: al subir eliges 1 de 3 mejoras;
- botín (oro, llaves, bombas, maná, corazones), cofres normales, cerrados y malditos;
- salas de tesoro, tienda, santuario, desafío y una secreta tras un muro agrietado que se abre con
  bombas;
- 4 objetos activos con maná (arco, nova de escarcha, parpadeo, escudo de luz);
- 43 reliquias con rarezas de WoW y 3 conjuntos;
- minimapa y récord.

El plan completo para llegar a la 1.0 está en [PLAN.md](PLAN.md): enemigos y biomas, mejoras, botín,
mazmorras en equipo, rankings y el plan de refinamiento.

- **Abrir:** el botón de la **Sala de Juegos**, compartido con Asedio Arcano y los juegos que
  vengan, o `/karazhan`.
- **Teclas** (solo con la ventana abierta): WASD o flechas para moverte · Espacio o J para la espada ·
  Q para el objeto activo · E para poner una bomba · 1, 2 o 3 para elegir mejora · P para pausar · R para volver a
  empezar al morir · Esc para cerrar (la partida espera).
- En combate de verdad la ventana se cierra sola y el teclado vuelve al juego.

## Guía rápida

1. **El campamento.** Elige tu raza (cada una tiene un rasgo) y tu clase (cada una trae su objeto
   activo). Pulsa **Bajar** o Espacio.
2. **Cada sala** se cierra hasta que derrotas a todos. Luego se abren las puertas. En el minimapa,
   el dorado es tesoro, el verde tienda, el azul santuario y el rojo el jefe.
3. **Sube de nivel** con la experiencia de cada enemigo y elige 1 de 3 mejoras (1, 2 o 3).
4. **Cofres.** Los normales dan botín menor. Los cerrados piden una llave y dan una reliquia. Los
   malditos dan una reliquia pero duelen.
5. **Maná y objeto activo (Q).** El maná se gana limpiando salas. El arco, la nova, el parpadeo y los
   demás objetos cuestan maná.
6. **Bombas (E).** Rompen los muros agrietados: cada piso esconde una sala secreta.
7. **El jefe** abre la escalera al piso siguiente. Cada 3 pisos cambia el bioma.
8. **Al caer** ganas polvo arcano para desbloquear clases, mejoras iniciales, salas de desafío y la
   Bóveda.
9. **Para competir**: la Cripta del Día y la Semanal son la misma para todos. Mira el ranking del
   reino y de tu hermandad en «Rankings».
10. **Expedición**: en grupo, uno la abre desde el campamento y los demás se suman. Bajan todos por
    la misma cripta y suman un puntaje de equipo.

Si algo va lento, `/karazhan rendimiento` dice cuántos milisegundos tarda cada cuadro.

## Instalar

Copia la carpeta `CriptasDeKarazhan` a `World of Warcraft\_forever_\Interface\AddOns` y **reinicia el
juego** (un addon nuevo o imágenes nuevas no se cargan con `/reload`).

## Cómo está hecho

- `Loot.lua`: niveles, mejoras, botín, cofres, salas especiales, bombas, objetos y reliquias.
- `Meta.lua`: razas, clases, desbloqueos, logros, bestiario y el guardado de la partida.
- `Rank.lua`: semillas del día y la semana, puntaje, repeticiones y tablas del ranking.
- `Net.lua`: los mensajes de addon del ranking (canal oculto del reino y hermandad).
- `Party.lua`: la expedición en equipo, con mensajes de addon al grupo (1 cada 2 s, dentro del límite de WoW).
- `Engine.lua`: el juego en Lua puro, sin API de WoW, determinista (paso fijo de 1/60 s y aleatorio
  con semilla). Genera los pisos, los enemigos y su IA, y lleva colisiones, daño y botín.
- `UI.lua`: dibuja con texturas reutilizadas del atlas de píxel-art, con el panel lateral, el
  minimapa y las transiciones. Toma las teclas con atajos temporales (override bindings) solo
  mientras juegas, como Asedio Arcano.
- `SalaDeJuegos.lua`: el botón y el menú de juegos compartido. Es el mismo archivo en cada juego, y
  manda la copia de versión más alta.
- `Sprites.lua` y `Media/Atlas.tga`: los genera `tools/sprites` a partir del arte escrito como texto.

## Desarrollo

```
cd tools/luatest
go run . ../../CriptasDeKarazhan ../tests.lua      # tests del motor y la interfaz

cd tools/sprites
go run . ../../CriptasDeKarazhan vista.png          # regenerar el atlas (y una vista previa)

# zip para publicar (lo que está en el último commit)
git archive --format=zip --prefix=CriptasDeKarazhan/ -o dist/CriptasDeKarazhan-1.1.0.zip HEAD:CriptasDeKarazhan
```

## Licencia

MIT (ver `LICENSE`). El arte es propio y no usa recursos de otros juegos.
