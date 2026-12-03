# Cripta sin Fondo

Roguelite de acción para WoW Forever, con vista desde arriba: baja por una cripta infinita sala por
sala, sube de nivel, junta objetos y reliquias. Cada piso es más difícil. Todo dentro del addon:
sin programas externos ni servidores.

**Estado: 0.1.0, prototipo (fase 1).** Una sala con oleadas de limos cada vez más grandes, para
probar cómo se siente moverse y pegar. Los gráficos son cuadros de color provisionales.

- **Teclas** (solo con la ventana abierta): WASD o flechas para moverte · Espacio o J para la espada ·
  R para volver a empezar al morir · Esc para cerrar.
- **Comando:** `/cripta` abre y cierra la ventana.
- En combate de verdad la ventana se cierra sola y el teclado vuelve al juego.

## Instalar

Copia la carpeta `CriptaSinFondo` a `World of Warcraft\_forever_\Interface\AddOns`.

## Plan

| Fase | Qué | Estado |
|---|---|---|
| 0 | Esqueleto: addon, ventana, teclado, tests | ✅ |
| 1 | Moverse, espada, un enemigo, vida | ✅ |
| 2 | Generador de mazmorra con semilla: pisos de 8 a 14 salas, puertas, jefe, escalera, minimapa | |
| 3 | 6 a 8 enemigos distintos, presupuesto de peligro por piso, élites, 2 jefes | |
| 4 | Experiencia y niveles (elige 1 de 3 mejoras), objetos activos, reliquias, llaves, oro, tienda | |
| 5 | Guardar a mitad de partida, mejoras permanentes, estadísticas | |
| 6 | Píxel-art propio, efectos, sonidos, botón en los vuelos, tutorial | |
| 7 | Cripta del Día: misma semilla para la hermandad y ranking (opcional) | |

## Cómo está hecho

- `Engine.lua`: el juego en Lua puro, sin API de WoW, con paso fijo de 1/60 s y aleatorio con
  semilla. Coordenadas en baldosas; colisión de cajas contra la cuadrícula.
- `UI.lua`: dibuja con texturas reutilizadas y toma las teclas con atajos temporales
  (override bindings) solo mientras juegas, como Asedio Arcano.
- `Core.lua`: datos guardados (`CriptaSinFondoDB`) y `/cripta`.

## Tests

```
cd tools/luatest
go run . ../../CriptaSinFondo ../tests.lua
```

## Licencia

MIT (ver `LICENSE`).
