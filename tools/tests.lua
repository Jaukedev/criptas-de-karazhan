local E = ns.Engine
local function check(name, got, want)
	if got ~= want then error(name .. ": " .. tostring(got) .. " ~= " .. tostring(want), 2) end
	ok(name)
end
local IDLE = {}
local function run(g, input, steps)
	for _ = 1, steps do g:Step(input) end
end
local function count(t) local n = 0; for _ in pairs(t) do n = n + 1 end; return n end

-- las plantillas: 9×13 y libres junto a las puertas y en el centro
for i, l in ipairs(E.LAYOUTS) do
	check("plantilla " .. i .. " alto", #l, 9)
	for _, row in ipairs(l) do check("plantilla " .. i .. " ancho", #row, 13) end
	for _, at in ipairs({ { 7, 1 }, { 7, 9 }, { 1, 5 }, { 13, 5 }, { 7, 5 } }) do
		check("plantilla " .. i .. " libre en " .. at[1] .. "," .. at[2], l[at[2]]:sub(at[1], at[1]), ".")
	end
end

-- pisos: misma semilla, mismo piso; todas las salas conectadas con puertas en los dos lados
local function signature(g)
	local keys = {}
	for k, r in pairs(g.rooms) do keys[#keys + 1] = k .. r.kind .. r.layout end
	table.sort(keys)
	return table.concat(keys, ";")
end
check("semilla igual, piso igual", signature(E.New(42)), signature(E.New(42)))
check("semilla distinta, piso distinto", signature(E.New(42)) ~= signature(E.New(43)), true)
for seed = 1, 30 do
	local g = E.New(seed)
	local n = count(g.rooms)
	if n < 6 or n > 14 then error("piso con " .. n .. " salas") end
	local bosses, seen, queue = 0, {}, { g.room }
	for _, r in pairs(g.rooms) do
		if r.kind == "boss" then bosses = bosses + 1 end
		for dir in pairs(r.doors) do
			local d = E.DIRS[dir]
			local o = g.rooms[(r.x + d.dx) .. "," .. (r.y + d.dy)]
			if not (o and o.doors[d.opp]) then error("puerta sin sala al otro lado") end
		end
	end
	if bosses ~= 1 then error("pisos con " .. bosses .. " jefes") end
	seen[g.room] = true
	while #queue > 0 do
		local r = table.remove(queue)
		for dir in pairs(r.doors) do
			local d = E.DIRS[dir]
			local o = g.rooms[(r.x + d.dx) .. "," .. (r.y + d.dy)]
			if not seen[o] then seen[o] = true; queue[#queue + 1] = o end
		end
	end
	if count(seen) ~= n then error("salas sueltas en la semilla " .. seed) end
end
ok("30 pisos bien conectados, con un jefe cada uno")

-- la entrada está limpia y sin enemigos; su puerta se puede cruzar
local g = E.New(5)
check("empieza en la entrada", g.room.kind, "start")
check("entrada limpia", g.room.cleared, true)
check("sin enemigos en la entrada", #g.room.enemies, 0)
local dir = next(g.room.doors)
local d = E.DIRS[dir]
check("puerta abierta para el héroe", g:Solid(d.tx, d.ty, g.hero), false)
check("las puertas frenan a los enemigos", g:Solid(d.tx, d.ty, { kind = "slime" }), true)

-- caminar hasta esa puerta lleva a la sala de al lado, que se cierra con enemigos dentro
local from = g.room
g.hero.x, g.hero.y = d.tx - 0.5 - d.dx * 1.5, d.ty - 0.5 - d.dy * 1.5
local input = { up = d.dy < 0, down = d.dy > 0, left = d.dx < 0, right = d.dx > 0 }
for _ = 1, 120 do
	g:Step(input)
	if g.room ~= from then break end
end
check("cruzó a otra sala", g.room ~= from, true)
check("la sala nueva está visitada", g.room.visited, true)
check("con enemigos", #g.room.enemies > 0, true)
check("puertas cerradas mientras haya enemigos", g:Solid(E.DIRS[d.opp].tx, E.DIRS[d.opp].ty, g.hero), true)
local h = g.hero
check("aparece junto a la puerta por la que entró", math.abs(h.x - E.DIRS[d.opp].ex) < 0.6 and math.abs(h.y - E.DIRS[d.opp].ey) < 0.6, true)
for _, e in ipairs(g.room.enemies) do
	check("enemigo lejos al entrar", (e.x - h.x) ^ 2 + (e.y - h.y) ^ 2 >= 3.5 ^ 2, true)
end
-- al vaciarla se abren
g.room.enemies = {}
g:Step(IDLE)
check("sala limpia", g.room.cleared, true)
check("puerta abierta otra vez", g:Solid(E.DIRS[d.opp].tx, E.DIRS[d.opp].ty, g.hero), false)
local opened = false
for _, ev in ipairs(g:Events()) do if ev[1] == "clear" then opened = true end end
check("aviso de sala limpia", opened, true)

-- colisiones: pared y resbalar
g = E.New(1)
g.room.enemies = {}
g.hero.x, g.hero.y = 3.5, 3.5
run(g, { left = true }, 200)
check("pared izquierda", math.abs(g.hero.x - (1 + E.HERO.half)) < 0.01, true)
run(g, { up = true, left = true }, 200)
check("resbala hasta la esquina", math.abs(g.hero.y - (1 + E.HERO.half)) < 0.01, true)
check("en diagonal sigue mirando a la izquierda", g.hero.fx, -1)

-- espada: golpe, retroceso, muerte
g = E.New(1)
h = g.hero
h.x, h.y, h.fx, h.fy, h.invuln = 5.5, 4.5, 1, 0, 999
g.room.cleared = false
local e = g:Mob("slime", 6.6, 4.5)
g:Step({ attack = true })
check("golpe resta vida", e.hp, e.maxHp - 1)
check("retroceso", e.stun > 0 and e.kx > 0, true)
for _ = 1, 5 do
	e.x, e.y, e.stun = 6.6, 4.5, 0
	run(g, IDLE, 25)
	e.x, e.y = 6.6, 4.5
	g:Step({ attack = true })
end
check("muere", #g.room.enemies, 0)
check("cuenta la muerte", g.kills, 1)

-- daño, invulnerabilidad y game over
g = E.New(1)
h = g.hero
h.x, h.y = 5.5, 4.5
g.room.cleared = false
e = g:Mob("slime", 5.9, 4.5)
g:Step(IDLE)
check("te daña", h.hp, E.HERO.hp - 1)
g:Step(IDLE)
check("no daña dos veces seguidas", h.hp, E.HERO.hp - 1)
h.hp, h.invuln = 1, 0
e.x, e.y = h.x, h.y
g:Step(IDLE)
check("game over", g.over, true)

-- murciélagos vuelan sobre pilares; esqueletos no
check("murciélago cruza pilares", (function()
	local t = E.New(1)
	t.room.tiles[4][4] = "P"
	return t:Solid(4, 4, { fly = true }) == false and t:Solid(4, 4, { kind = "skel" }) == true
end)(), true)

-- más profundo, más enemigos y más vida
g = E.New(9)
g.depth = 1
local m1 = g:Mob("slime", 3.5, 3.5)
g.depth = 5
local m5 = g:Mob("slime", 3.5, 3.5)
check("más vida en pisos hondos", m5.maxHp > m1.maxHp, true)
check("y más rápidos", m5.speed > m1.speed, true)

-- el jefe: aparece al entrar, invoca, deja corazón y escalera; la escalera baja de piso
g = E.New(3)
local boss
for _, r in pairs(g.rooms) do if r.kind == "boss" then boss = r end end
g.room = boss
g:Populate()
check("jefe en su sala", g.room.enemies[1].kind, "boss")
g.hero.x, g.hero.y = 1.6, 9.5
run(g, IDLE, 60 * 4)
check("el jefe invoca limos", #g.room.enemies > 1, true)
for _, m in ipairs(g.room.enemies) do m.hp = 0 end
g.hero.invuln = 99
g:Step(IDLE)
check("sala del jefe limpia", g.room.cleared, true)
check("aparece la escalera", g.room.tiles[6][8], ">")
check("el jefe suelta un corazón", #g.room.pickups >= 1, true)
g.hero.hp = 2
local p = g.room.pickups[1]
g.hero.x, g.hero.y, g.hero.invuln = p.x, p.y, 99
g:Step(IDLE)
check("el corazón cura", g.hero.hp, 4)
g.hero.x, g.hero.y = 7.5, 5.5
g:Step(IDLE)
check("la escalera baja al piso 2", g.depth, 2)
check("el piso 2 empieza en su entrada", g.room.kind, "start")

-- la interfaz se arma y dibuja sin errores
ns.UI.Toggle()
ns.UI.Draw()
check("ventana abierta", ns.UI.frame:IsShown(), true)
-- el bucle del juego con teclas de verdad
ns.UI.game.room.enemies = {}
ns.UI.game.hero.x, ns.UI.game.hero.y = 5.5, 4.5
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

-- Sala de Juegos: Criptas está en el menú compartido
local found
for _, gm in ipairs(SalaDeJuegos.games) do if gm.id == "criptas" then found = gm end end
check("criptas en la sala de juegos", found ~= nil, true)
found.open()
check("se abre desde la sala", ns.UI.frame:IsShown(), true)
