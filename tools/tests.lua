local E = ns.Engine
local function check(name, got, want)
	if got ~= want then error(name .. ": " .. tostring(got) .. " ~= " .. tostring(want), 2) end
	ok(name)
end
local IDLE = {}
local function run(g, input, steps)
	for _ = 1, steps do g:Step(input) end
end

-- misma semilla, mismos enemigos
local a, b = E.New(42), E.New(42)
check("semilla igual", a.enemies[1].x .. a.enemies[1].y, b.enemies[1].x .. b.enemies[1].y)
check("oleada 1 con 2 enemigos", #a.enemies, 2)
for _, e in ipairs(a.enemies) do
	check("enemigo lejos del héroe", (e.x - a.hero.x) ^ 2 + (e.y - a.hero.y) ^ 2 >= 16, true)
end

-- caminar choca con la pared y resbala
local g = E.New(1)
g.enemies = {}
g.NextWave = function() end
run(g, { left = true }, 300)
check("el pilar frena", math.abs(g.hero.x - (4 + E.HERO.half)) < 0.01, true)
g.hero.y = 9.5 -- fila sin pilares
run(g, { left = true }, 300)
check("pared izquierda", math.abs(g.hero.x - (1 + E.HERO.half)) < 0.01, true)
check("mira a la izquierda", g.hero.fx, -1)
run(g, { up = true, left = true }, 300)
check("resbala hasta la esquina", math.abs(g.hero.y - (1 + E.HERO.half)) < 0.01, true)
check("en diagonal sigue mirando a la izquierda", g.hero.fx, -1)
run(g, { down = true }, 1)
check("mira abajo", g.hero.fy, 1)
check("no atraviesa pilares", g:Blocked(g.hero.x, g.hero.y, g.hero.half), false)

-- la espada: 3 golpes matan un limo, con retroceso
g = E.New(1)
g.NextWave = function() end
local h = g.hero
h.x, h.y, h.fx, h.fy = 5.5, 4.5, 1, 0
g.enemies = { { kind = "slime", x = 6.6, y = 4.5, half = E.SLIME.half, hp = 3, maxHp = 3, stun = 0, kx = 0, ky = 0 } }
local e = g.enemies[1]
g:Step({ attack = true })
check("golpe resta vida", e.hp, 2)
check("retroceso", e.stun > 0 and e.kx > 0, true)
run(g, IDLE, 30)
check("se aleja al recibir el golpe", e.x > 6.6, true)
g:Step({ attack = true })
check("un golpe por blandida", e.hp, 2) -- lejos ya no alcanza o está en enfriamiento
for _ = 1, 4 do
	e.x, e.y, e.stun = 6.6, 4.5, 0
	run(g, IDLE, 30)
	e.x, e.y = 6.6, 4.5
	g:Step({ attack = true })
end
run(g, IDLE, 1)
check("muere", #g.enemies, 0)
check("cuenta la muerte", g.kills, 1)

-- el limo te daña, te empuja y te da invulnerabilidad
g = E.New(1)
g.NextWave = function() end
h = g.hero
h.x, h.y = 5.5, 4.5
g.enemies = { { kind = "slime", x = 5.9, y = 4.5, half = E.SLIME.half, hp = 3, maxHp = 3, stun = 0, kx = 0, ky = 0 } }
g:Step(IDLE)
check("te daña", h.hp, E.HERO.hp - 1)
check("invulnerable", h.invuln > 0, true)
g:Step(IDLE)
check("no daña dos veces seguidas", h.hp, E.HERO.hp - 1)
check("te empuja lejos", h.kx < 0, true)

-- muerte
h.hp, h.invuln = 1, 0
g.enemies[1].x, g.enemies[1].y = h.x, h.y
g:Step(IDLE)
check("game over", g.over, true)
local dead = false
for _, ev in ipairs(g:Events()) do if ev[1] == "dead" then dead = true end end
check("aviso de muerte", dead, true)

-- al vaciar la sala llega otra oleada más grande
g = E.New(7)
g.enemies = {}
g:Step(IDLE)
check("oleada 2", g.wave, 2)
check("con 3 enemigos", #g.enemies, 3)

-- la interfaz se arma y dibuja sin errores
ns.UI.Toggle()
ns.UI.Draw()
check("ventana abierta", ns.UI.frame:IsShown(), true)
-- el bucle del juego con teclas de verdad
local x0 = ns.UI.game.hero.x
ns.UI.Press("D", true)
ns.UI.frame._s_OnUpdate(ns.UI.frame, 0.2)
check("D mueve a la derecha", ns.UI.game.hero.x > x0, true)
ns.UI.Press("D", false)
ns.UI.Press("SPACE", true)
ns.UI.frame._s_OnUpdate(ns.UI.frame, 1 / 60)
check("Espacio blande la espada", ns.UI.game.hero.swing > 0, true)
ns.UI.game.over = true
ns.UI.Press("R", true)
check("R reinicia tras morir", ns.UI.game.over, false)
ns.UI.Press("ESCAPE", true)
check("Esc cierra", ns.UI.frame:IsShown(), false)
