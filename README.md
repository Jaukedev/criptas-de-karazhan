# Criptas de Karazhan

Roguelite de acción para WoW Forever, con vista desde arriba. Bajas por las criptas sin fondo de
Karazhan sala por sala:
- cada sala se cierra al entrar y se abre al limpiarla;
- cada piso tiene un jefe que guarda la escalera;
- cada piso es más difícil.

Todo pasa dentro del addon, con arte propio.

**Estado: 0.2.0, maqueteo jugable.** Incluye:
- pisos generados de 6 a 14 salas;
- puertas que se abren al limpiar;
- limos, murciélagos (vuelan sobre los pilares) y esqueletos;
- el jefe Limo Arcano, que invoca limos;
- escalera al piso siguiente, corazones que caen, minimapa y récord.

El plan completo para llegar a la 1.0 está en [PLAN.md](PLAN.md): enemigos y biomas, mejoras, botín,
mazmorras en equipo, rankings y el plan de refinamiento.

- **Abrir:** el botón de la **Sala de Juegos**, compartido con Asedio Arcano y los juegos que
  vengan, o `/karazhan`.
- **Teclas** (solo con la ventana abierta): WASD o flechas para moverte · Espacio o J para la espada ·
  R para volver a empezar al morir · Esc para cerrar (la partida espera).
- En combate de verdad la ventana se cierra sola y el teclado vuelve al juego.

## Instalar

Copia la carpeta `CriptasDeKarazhan` a `World of Warcraft\_forever_\Interface\AddOns` y **reinicia el
juego** (un addon nuevo o imágenes nuevas no se cargan con `/reload`).

## Cómo está hecho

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
```

## Licencia

MIT (ver `LICENSE`). El arte es propio y no usa recursos de otros juegos.
