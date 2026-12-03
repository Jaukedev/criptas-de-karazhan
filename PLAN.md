# Criptas de Karazhan: plan completo

Roguelite de acción con vista desde arriba, dentro de WoW Forever. Bajas por las criptas sin fondo
de Karazhan sala por sala. Cada sala se cierra al entrar y se abre al limpiarla. Cada piso tiene un
jefe que guarda la escalera. Subes de nivel, juntas botín, y se juega solo o en equipo, con
rankings.

Este documento tiene dos partes:

1. **Fases de construcción**: qué se construye y en qué orden, hasta la versión 1.0 completa.
2. **Plan de refinamiento**: pasadas de calidad sobre lo ya construido, una vez terminado el
   primer maqueteo (fases 0 a 2).

---

## Parte 1: fases de construcción

| Fase | Qué | Estado |
|---|---|---|
| 0 | Esqueleto: addon, ventana, teclado, tests | ✅ |
| 1 | Combate base: moverse, espada, daño, retroceso, invulnerabilidad | ✅ |
| 2 | Mazmorra: pisos generados, puertas que se abren al limpiar, jefe, escalera, minimapa, píxel-art | ✅ maqueteo |
| 3 | Enemigos y biomas | ✅ |
| 4 | Progresión dentro de la partida: experiencia, niveles, mejoras | ✅ |
| 5 | Objetos y botín: drops, cofres, salas especiales, reliquias, objetos activos | ✅ |
| 6 | Progreso entre partidas: guardado, desbloqueos, elegir raza y clase, logros | ✅ |
| 7 | Mazmorras en equipo (2 a 5 jugadores) | |
| 8 | Rankings: hermandad, reino y Cripta del Día | ✅ |
| 9 | Pulido: sonido, efectos, menús, opciones, tutorial | ✅ (sin música por bioma, antorchas ni cambio de teclas) |
| 10 | Lanzamiento 1.0 | |

### Fase 3: enemigos y biomas
- **Biomas**: cambian cada 3 pisos. Cada uno trae sus baldosas, su paleta, sus enemigos, sus peligros y su jefe:
  | Pisos | Bioma | Peligros | Jefe |
  |---|---|---|---|
  | 1–3 | Criptas | pinchos que salen y se esconden | Limo Arcano (invoca limos) |
  | 4–6 | Bodegas inundadas | agua que frena, barriles que explotan | Señor de las Bodegas (embestidas) |
  | 7–9 | Biblioteca del Guardián | libros voladores, runas que queman | Bibliotecario Espectral (proyectiles en espiral) |
  | 10–12 | Salón de Baile Espectral | suelo que se hunde por turnos | Pareja de Danza (dos jefes coordinados) |
  | 13–15 | Observatorio | portales, gravedad que tira | Astrólogo Loco (teletransporte y lluvia de estrellas) |
  | 16+ | Abismo del Vacío (infinito) | mezcla de todo, cada vez más rápido | jefes de los biomas anteriores, potenciados |
- **Enemigos**: 12 o más, con comportamientos distintos:
  - cuerpo a cuerpo que persigue;
  - tirador a distancia (proyectiles con su aviso antes del disparo);
  - embestida en línea recta;
  - el que se teletransporta;
  - invocador;
  - el que explota al morir;
  - con escudo frontal (hay que rodearlo);
  - fantasma que atraviesa muros;
  - torreta fija;
  - el que se divide al morir;
  - ladrón que roba monedas y huye;
  - araña que pone redes que frenan.
- **Élites**: un enemigo normal con 1 o 2 afijos (rápido, blindado, vampírico, explosivo, invocador), un aura de color y mejor botín.
- **Telegrafiado**: todo ataque fuerte se anuncia 0,4 s antes con un destello o una marca en el suelo.
- ✅ **Listo cuando**: se distingue cada bioma con los ojos cerrados (paleta, peligros, música de ambiente del juego) y cada enemigo pide una forma distinta de pelear.

### Fase 4: progresión en la partida
- **Experiencia** al matar. Cada nivel ofrece **elegir 1 de 3 mejoras**: vida máxima, daño, velocidad, alcance de espada, crítico, robo de vida, armadura, enfriamiento.
- Las mejoras tienen **sinergias** (p. ej. crítico + robo de vida) y algunas son raras.
- ✅ **Listo cuando**: dos partidas al piso 5 se sienten distintas según lo que elegiste.

### Fase 5: objetos y botín
- **Tablas de botín** por enemigo y por bioma: monedas, corazones, llaves, bombas, maná.
- **Cofres**:
  - normal;
  - cerrado con llave;
  - maldito (buen premio con un costo).
- **Salas especiales** en el generador:
  - tesoro;
  - tienda (monedas);
  - santuario (cambiar vida por poder);
  - desafío (oleadas con premio);
  - secreta (se abre con bombas).
- **Objetos activos** (usan maná, uno equipado y otro de reserva):
  - arco;
  - bombas;
  - nova de escarcha;
  - parpadeo;
  - escudo de luz;
  - gancho.
- **Reliquias pasivas**: 40 o más, con **rarezas en los colores de WoW** (común, poco común, rara, épica, legendaria) y **conjuntos** que dan un bono al juntar 2 o 3 piezas.
- Íconos de las reliquias: los íconos del propio juego (`Interface\Icons`), con tooltip al estilo WoW.
- ✅ **Listo cuando**: hay al menos 3 estilos de juego que se arman con objetos (a distancia, bombas, tanque que se cura).

### Fase 6: progreso entre partidas
- **Guardar a mitad de partida** (semilla + estado), a prueba de cerrar el juego o aterrizar.
- **Oro de reliquia** que queda al morir y un **árbol de desbloqueos**: nuevas reliquias en el botín, salas nuevas, mejoras iniciales.
- **Elegir raza**: las 8 razas de WoW, cada una con su aspecto (piel, rasgos) y un rasgo racial pequeño; por defecto, tu raza real.
- **Héroes por clase** (se desbloquean): Guerrero (espada y carga), Mago (proyectil y parpadeo), Cazador (arco y mascota), Pícaro (dagas rápidas y sigilo), Sacerdote (bastón y curación), con tu clase real como héroe inicial.
- **Logros, bestiario** (enemigos vistos y derrotados) y **estadísticas**.
- ✅ **Listo cuando**: después de 10 partidas siempre hay algo nuevo que desbloquear.

### Fase 7: expedición en equipo (2 a 5 jugadores) ✅
- **Cambio de plan**: WoW deja **1 mensaje de addon por segundo por prefijo** (10 de reserva) en
  todos los tipos de chat desde 10.2.7. El combate compartido en tiempo real necesita varios por
  segundo, así que no entra. Repartirlo en varios prefijos sería saltarse el límite del servidor.
- **Lo que hay**: expedición por el grupo o la banda, sin servidores.
  - Alguien abre la sala desde el campamento; los demás reciben el aviso y se suman con su raza y clase.
  - Todos bajan por la **misma cripta** (misma semilla), sin desbloqueos, cada uno en su partida.
  - Cada uno cuenta cómo va **cada 2 s** (piso, sala, posición, vida, muertes). Si alguien baja de
    piso o cae, se avisa antes, sin pasar de 1 por segundo.
  - Los compañeros que están en tu misma sala se ven como **espectros** con su nombre.
  - Arriba a la izquierda aparece cómo va cada uno.
  - El **puntaje es del equipo**. La partida termina cuando caen todos.
- El motor ya admite varios héroes en una misma partida (tests de experiencia, mejoras por turno,
  caídos que vuelven al bajar). Queda para cuando haya otra vía de red.

### Fase 8: rankings
- **Ranking de hermandad y del reino**, dentro del juego y sin nada externo:
  - Cada addon anuncia sus mejores partidas en un canal oculto (como la fila de Asedio) y en la hermandad.
  - Al entrar, los demás te pasan su lista: el ranking del reino se arma entre todos.
- **Cripta del Día y Cripta de la Semana**: misma semilla para todos, así el ranking es justo porque todos juegan la misma cripta.
- **Contra trampas: repetición verificable**:
  - El motor es determinista: con la semilla y las teclas pulsadas se reproduce la partida exacta.
  - Las partidas del top se envían como «semilla + teclas comprimidas» y los otros addons las **vuelven a simular** para comprobar el puntaje antes de aceptarlo.
- Sin ranking mundial: todo queda dentro del juego, sin programas ni servidores externos.
- **Temporadas**: rankings que se reinician cada mes, con un título o un adorno cosmético para el top.
- ✅ **Listo cuando**: la Cripta del Día muestra un top del reino verificado.

### Fase 9: pulido
- **Sonido**: sonidos del propio juego (golpes, puertas, cofres, subida de nivel) y música de ambiente por bioma.
- **Efectos**:
  - partículas al golpear y al morir;
  - números de daño;
  - una pausa de unos 50 ms en cada golpe;
  - sombras bajo los personajes;
  - antorchas que iluminan.
- **Animaciones**: ataque, muerte, aparición y jefes con poses.
- **Menús**:
  - pantalla de título;
  - pausa;
  - opciones: teclas, volumen, escala, sacudida de pantalla, modo daltónico;
  - tutorial jugable en la primera sala.
- **Botón en los vuelos**, como Asedio (desde la Sala de Juegos).
- ✅ **Listo cuando**: alguien que nunca lo vio entiende qué hacer sin leer nada.

### Fase 10: lanzamiento 1.0 ✅
- ✅ Rendimiento: unos 0,14 ms por paso del motor con 35 enemigos en los tests, y `/karazhan rendimiento` para medir el cuadro completo (con dibujo) dentro del juego.
- ✅ Guía en el LEEME, registro de cambios y zip con `git archive`.
- Pendiente fuera del código: la beta con la hermandad y el balance con sus datos, y publicar el release en GitHub y CurseForge cuando lo autorices.

---

## Parte 2: plan de refinamiento (después del primer maqueteo)

Las fases de arriba **agregan** cosas. El refinamiento **mejora** lo que ya existe, con una meta medible
en cada pasada. Se hace en este orden porque cada pasada se apoya en la anterior.

### R1: sensación de juego
- **Teclas**:
  - Una pulsación hecha justo antes de que se pueda atacar se guarda y se ejecuta al poder (memoria de pulsación de 0,1 s).
  - Moverse y atacar a la vez se siente natural.
- **Golpes**: pausa breve en cada golpe, retroceso con curva en vez de lineal, destello blanco del enemigo, sacudida suave.
- **Daño recibido**: invulnerabilidad que se ve claramente, y sonido y color distintos según quién te pegó.
- **Meta medible**: con un registro de pruebas, el 90 % de los ataques salen el mismo cuadro en que se pulsa la tecla.

### R2: legibilidad visual
- Siluetas distinguibles a primera vista; contraste revisado por bioma, con el héroe siempre lo más legible.
- Aviso antes de cada ataque fuerte, y capas claras: suelo, sombras, personajes, proyectiles, interfaz.
- **Meta medible**: en capturas en escala de grises se distingue el héroe, los enemigos y los peligros.

### R3: balance y curva de dificultad
- **Un bot que juega solo** con el motor puro (fuera del juego, miles de partidas por minuto), como el bot de Asedio.
- **Curvas objetivo**:
  - un jugador nuevo llega en promedio al piso 3-4;
  - con desbloqueos, al piso 8-10;
  - los mejores pasan el piso 15.
- Se ajustan las vidas, el daño, el presupuesto de enemigos y las tablas de botín con esos datos, no a ojo.
- **Meta medible**: los números del bot caen dentro de esos rangos.

### R4: contenido y variedad
- **Plantillas de sala**:
  - pasar de 6 a 60 o más;
  - con un formato de texto fácil de editar y un validador que revisa que no tapen puertas ni el centro.
- **Generador**:
  - reglas contra la repetición, como no poner la misma plantilla dos veces seguidas;
  - salas grandes de 2×2;
  - pasillos con trampas.
- **Meta medible**: en 20 pisos seguidos no se repite una sala igual con los mismos enemigos.

### R5: rendimiento y robustez
- Cero basura por cuadro: sin tablas nuevas en el bucle.
- Texturas y fuentes reutilizadas; perfilado dentro del juego con `debugprofilestop`.
- Datos guardados con número de versión y migraciones, para que una actualización nunca borre progreso.
- **Meta medible**: menos de 1 ms por cuadro con 40 enemigos, y cero errores de Lua en 1 hora de juego.

### R6: red (equipo y rankings)
- Tests con latencia y pérdida de mensajes simuladas, reconexión y cambio de líder.
- Límites de mensajes respetados con margen; repeticiones verificadas.
- **Meta medible**: 30 minutos en grupo de 3 sin desincronizar, con 300 ms de latencia simulada.

### R7: experiencia de uso
- Primer contacto guiado, tooltips de objetos como los de WoW e íconos coherentes.
- Opciones de accesibilidad y la Sala de Juegos pulida (estado de cada juego, último récord).
- **Meta medible**: una persona nueva termina el primer piso sin ayuda.

### R8: calidad y lanzamiento
- Lista de pruebas por versión, beta cerrada con la hermandad y estadísticas locales opcionales (en los datos guardados, no se envían a ningún lado).
- Registro de cambios y versiones semánticas.
- **Meta medible**: una semana de beta sin errores graves abiertos.

---

## Cómo se trabaja cada fase

- El motor (`Engine.lua`) es Lua puro y determinista: todo lo nuevo llega con tests en `tools/tests.lua`.
- El arte se dibuja como texto en `tools/sprites/main.go` y se regenera el atlas.
- Cada fase termina instalada en el juego, probada, con un commit y una versión nueva.
