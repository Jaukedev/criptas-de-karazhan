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
check("jefe en su sala", g.room.enemies[1].kind, "slimeking")
g.hero.x, g.hero.y = 1.6, 9.5
run(g, IDLE, 60 * 4)
check("el jefe invoca limos", #g.room.enemies > 1, true)
for _, m in ipairs(g.room.enemies) do m.hp = 0 end
g.hero.invuln = 99
g:Step(IDLE)
check("sala del jefe limpia", g.room.cleared, true)
check("aparece la escalera", g.room.tiles[6][8], ">")
check("el jefe suelta un corazón", #g.room.pickups >= 1, true)
check("matar al jefe sube de nivel", g.choice ~= nil, true)
while g.choice do g:Choose(1) end
g.hero.hp = 2
local p
for _, q in ipairs(g.room.pickups) do if q.kind == "heart" then p = q end end
g.hero.x, g.hero.y, g.hero.invuln = p.x, p.y, 99
g:Step(IDLE)
check("el corazón cura", g.hero.hp, 4)
g.hero.x, g.hero.y = 7.5, 5.5
g:Step(IDLE)
check("la escalera baja al piso 2", g.depth, 2)
check("el piso 2 empieza en su entrada", g.room.kind, "start")

-- ============ fase 3: biomas, peligros, enemigos, élites y jefes ============
check("bioma del piso 1", E.Biome(1).name, "Criptas")
check("bioma del piso 4", E.Biome(4).name, "Bodegas inundadas")
check("el abismo no termina", E.Biome(40).name, "Abismo del Vacío")
for i, b in ipairs(E.BIOMES) do
	for _, k in ipairs(b.mobs) do if not E.MOBS[k] then error("bioma " .. i .. " con enemigo desconocido " .. k) end end
	if b.boss ~= "random" and not E.MOBS[b.boss] then error("bioma " .. i .. " sin jefe") end
end
ok("cada bioma con enemigos y jefe que existen")

-- los peligros nunca tapan entradas ni el centro
for seed = 1, 40 do
	local t = E.New(seed)
	t.depth = 1 + seed % 18
	local rooms = E.Floor(t.rng, t.depth)
	for _, r in pairs(rooms) do
		for code in pairs(E.SAFE) do
			local c = r.tiles[math.floor(code / 100)][code % 100]
			if c == "^" or c == "~" or c == "*" then error("peligro en casilla segura, semilla " .. seed) end
		end
		if r.kind ~= "fight" then
			for y = 1, E.H do for x = 1, E.W do
				local c = r.tiles[y][x]
				if c == "^" or c == "~" or c == "*" then error("peligro fuera de una sala de pelea") end
			end end
		end
	end
end
ok("peligros solo en salas de pelea y lejos de puertas y centro")

local function fresh(depth)
	local t = E.New(11)
	t.depth = depth or 1
	t.room.cleared = false
	t.room.enemies = {}
	t.hero.x, t.hero.y = 3.5, 3.5
	return t
end

-- pinchos: dañan solo levantados
g = fresh()
g.room.tiles[4][4] = "^"
g.time = 1.0 -- bajados (ciclo 2,4 s, arriba los primeros 0,9)
g:Step(IDLE)
check("pinchos bajados no dañan", g.hero.hp, E.HERO.hp)
g.time = 2.4
g:Step(IDLE)
check("pinchos levantados dañan", g.hero.hp, E.HERO.hp - 1)

-- runa de fuego: avisa y después quema
g = fresh()
g.room.tiles[4][4] = "*"
g.time = 2.0
check("la runa avisa", g:RuneState(), "warn")
g:Step(IDLE)
check("avisando no quema", g.hero.hp, E.HERO.hp)
g.time = 2.7
g:Step(IDLE)
check("la runa quema", g.hero.hp, E.HERO.hp - 1)

-- agua: frena al que camina, no al que vuela
g = fresh()
g.hero.x = 5.5
g:Step({ right = true })
local dry = g.hero.x - 5.5
g = fresh()
g.hero.x = 5.5
g.room.tiles[4][6] = "~"
g:Step({ right = true })
check("el agua frena", g.hero.x - 5.5 < dry * 0.7, true)

-- arquero: avisa, dispara; la flecha daña; la espada la desvía; los pilares la frenan
g = fresh()
local a = g:Mob("archer", 8.5, 3.5)
a.cd = 0.41
g:Step(IDLE)
check("el arquero avisa antes de disparar", a.tele, true)
run(g, IDLE, 40)
check("dispara", #g.shots >= 1, true)
run(g, IDLE, 120)
check("la flecha daña", g.hero.hp < E.HERO.hp, true)
g = fresh()
g.hero.fx, g.hero.fy, g.hero.invuln = 1, 0, 0
g.shots = { { x = 4.6, y = 3.5, vx = -6, vy = 0, half = 0.15, dmg = 1 } }
g:Step({ attack = true })
check("la espada desvía la flecha", #g.shots, 0)
check("sin daño", g.hero.hp, E.HERO.hp)
g = fresh()
g.room.tiles[4][7] = "P"
g.shots = { { x = 7.9, y = 3.5, vx = -6, vy = 0, half = 0.15, dmg = 1 } }
run(g, IDLE, 30)
check("el pilar frena la flecha", #g.shots, 0)
check("el pilar te cubre", g.hero.hp, E.HERO.hp)

-- mastín: apunta alineado, embiste, choca y queda mareado
g = fresh()
g.hero.invuln = 999
local m = g:Mob("hound", 10.5, 3.5)
m.cd = 0
g:Step(IDLE)
check("el mastín apunta", m.state, "aim")
run(g, IDLE, 31)
check("embiste", m.state, "dash")
run(g, IDLE, 120)
check("choca y se marea", m.state == "dizzy" or m.state == "walk", true)

-- chispa de maná: se enciende cerca y explota
g = fresh()
local w = g:Mob("wisp", 4.5, 3.5)
g:Step(IDLE)
check("la chispa se enciende", w.state, "fuse")
run(g, IDLE, 50)
check("explota y daña", g.hero.hp < E.HERO.hp, true)
check("y desaparece", #g.room.enemies, 0)

-- limo gordo: se divide en dos limos al morir
g = fresh()
local big = g:Mob("bigslime", 9.5, 7.5)
big.hp = 0
g:Step(IDLE)
local slimes = 0
for _, e in ipairs(g.room.enemies) do if e.kind == "slime" then slimes = slimes + 1 end end
check("el limo gordo se divide en dos", slimes, 2)

-- alma en pena: desvanecida no recibe golpes
g = fresh()
g.hero.fx, g.hero.fy, g.hero.invuln = 1, 0, 999
local gh = g:Mob("ghost", 4.6, 3.5)
gh.t = 2.5
g:Step({ attack = true })
check("desvanecida no recibe golpes", gh.hp, gh.maxHp)

-- élites
g = fresh(4)
local base = g:Mob("skel", 9.5, 7.5)
local tank = g:Mob("skel", 9.5, 8.5)
g:MakeElite(tank, "armored")
check("élite blindado con el doble de vida", tank.maxHp, base.maxHp * 2)
local fast = g:Mob("skel", 9.5, 6.5)
g:MakeElite(fast, "fast")
check("élite veloz más rápido", fast.speed > base.speed, true)
g.room.enemies = {}
local vamp = g:Mob("slime", 3.9, 3.5)
g:MakeElite(vamp, "vampiric")
vamp.hp = 1
g:Step(IDLE)
check("élite vampírico se cura al pegarte", vamp.hp, 3)
g = fresh()
local ex = g:Mob("slime", 9.5, 7.5)
g:MakeElite(ex, "explosive")
ex.hp = 0
g:Step(IDLE)
check("élite explosivo deja una marca al morir", #g.marks, 1)

-- cada jefe aparece en su bioma y pelea 12 s sin errores
for i, b in ipairs(E.BIOMES) do
	g = E.New(20 + i)
	g.depth = (i - 1) * 3 + 3
	for _, r in pairs(g.rooms) do if r.kind == "boss" then g.room = r end end
	g.room.enemies = {}
	g:Populate()
	check("jefe del bioma " .. b.name, g.room.enemies[1].boss, true)
	if b.boss == "dancer" then check("los bailarines son dos", #g.room.enemies, 2) end
	g.hero.x, g.hero.y, g.hero.invuln = 2.5, 2.5, 1e9
	for _ = 1, 60 * 12 do g:Step({ attack = true }) end
end
ok("los seis jefes pelean sin errores")

-- ============ fases 4 y 5: niveles, botín, salas especiales, objetos y reliquias ============
check("hay 40 reliquias o más", #E.RELICS >= 40, true)
for _, rl in ipairs(E.RELICS) do
	if not (rl.icon and rl.text and E.RARITY[rl.rarity] and (rl.stats or rl.flag)) then error("reliquia incompleta " .. rl.id) end
end
for id, s in pairs(E.SETS) do
	for _, p in ipairs(s.pieces) do if E.RELIC[p].set ~= id then error("pieza mal puesta " .. p) end end
end
ok("reliquias completas y conjuntos bien armados")

-- experiencia: subir de nivel pausa hasta elegir una mejora
g = fresh()
check("empieza en nivel 1", g.hero.level, 1)
g:GainXp(E.XpNeed(1))
check("sube a nivel 2", g.hero.level, 2)
check("ofrece 3 mejoras", #g.choice, 3)
local t0 = g.time
g:Step(IDLE)
check("pausado mientras eliges", g.time, t0)
local before = { maxHp = g.hero.maxHp, dmg = g.hero.dmg, speed = g.hero.speed }
g.choice = { 1, 2, 3 }
check("elegir vigor", g:Choose(1), true)
check("vigor da un corazón", g.hero.maxHp, before.maxHp + 2)
check("ya no pausa", g.choice, nil)
g:GainXp(E.XpNeed(2) + E.XpNeed(3))
check("dos niveles de una vez", g.hero.level, 4)
g:Choose(2)
check("queda otra elección pendiente", g.choice ~= nil, true)
g:Choose(3)
check("sin más elecciones", g.choice, nil)

-- mejoras de estadísticas se notan
g = fresh()
g.room.enemies = {}
g.hero.x, g.hero.y = 3.5, 5.5
run(g, { right = true }, 30)
local plain = g.hero.x - 3.5
g = fresh()
g.room.enemies = {}
g.hero.x, g.hero.y = 3.5, 5.5
E.AddStats(g.hero, { speed = 1.5 })
run(g, { right = true }, 30)
check("prisa: llegas más lejos", g.hero.x - 3.5 > plain * 1.3, true)
g = fresh()
E.AddStats(g.hero, { reach = 1 })
g.hero.fx, g.hero.fy, g.hero.swing = 1, 0, 0.1
local sx = g:SwordBox()
check("alcance: espada más larga", sx > g.hero.x + g.hero.half + 0.9, true)

-- matar da experiencia y a veces botín
g = fresh()
local m = g:Mob("skel", 6.5, 3.5)
m.hp = 0
g.hero.invuln = 99
g:Step(IDLE)
check("matar da experiencia", g.hero.xp, E.MOBS.skel.cost)

-- recoger botín
g = fresh()
g.room.cleared = true
for _, k in ipairs({ "coin", "key", "bomb" }) do g:Drop(k, 3.5, 3.5) end
g.hero.mana = 0
g:Drop("mana", 3.5, 3.5)
g:Step(IDLE)
check("oro", g.hero.gold, 1)
check("llave", g.hero.keys, 1)
check("bomba", g.hero.bombs, 2)
check("maná", g.hero.mana, 2)
check("no queda nada", #g.room.pickups, 0)

-- tienda: sin oro no compras; con oro sí; el pagaré descuenta
g = fresh()
g.room.cleared = true
g.hero.hp = 2
local item = g:Drop("heart", 3.5, 3.5, { price = 3 })
g:Step(IDLE)
check("sin oro no compras", #g.room.pickups, 1)
g.hero.gold = 5
g:Step(IDLE)
check("compras con oro", g.hero.gold, 2)
check("y te cura", g.hero.hp, 4)
g.hero.has.discount = 1
check("pagaré: 25% menos", g:Price({ price = 12 }), 9)

-- cofres
g = fresh()
local ch = g:Drop("chest", 3.5, 3.5)
g:Mob("skel", 12.5, 8.5).speed = 0
g:Step(IDLE)
check("el cofre no se abre con enemigos", ch.kind, "chest")
g.room.cleared = true
g:Step(IDLE)
check("cofre abierto", ch.kind, "chestOpen")
check("suelta botín", #g.room.pickups >= 2, true)
g = fresh()
g.room.cleared = true
ch = g:Drop("chest", 3.5, 3.5, { lock = "locked" })
g:Step(IDLE)
check("cerrado sin llave", ch.kind, "chest")
g.hero.keys = 1
g:Step(IDLE)
check("la llave lo abre", ch.kind, "chestOpen")
check("gasta la llave", g.hero.keys, 0)
local gotRelic
for _, p in ipairs(g.room.pickups) do if p.kind == "relic" then gotRelic = p end end
check("cofre cerrado da reliquia", gotRelic ~= nil, true)
g = fresh()
g.room.cleared = true
ch = g:Drop("chest", 3.5, 3.5, { lock = "cursed" })
g:Step(IDLE)
check("cofre maldito duele", g.hero.hp, E.HERO.hp - 2)

-- reliquias: estadísticas, efectos y conjuntos
g = fresh()
g:AddRelic("martillo")
check("martillo: más daño", g.hero.dmg, E.SWORD.dmg + 0.5)
g:AddRelic("afilar")
g:Events()
g:AddRelic("polvora")
local setDone
for _, ev in ipairs(g:Events()) do if ev[1] == "set" then setDone = ev[2] end end
check("conjunto completo", setDone, "Herencia de Forjaz")
check("bono del conjunto", g.hero.bombs, 1 + 5)
local seen = {}
for _ = 1, 30 do
	local id = g:RandomRelic()
	if id then
		if seen[id] or g.hero.owned[id] then error("reliquia repetida " .. id) end
		seen[id] = true
	end
end
ok("las reliquias al azar no se repiten")

g = fresh()
g:AddRelic("fenix")
g.hero.hp = 1
g:HurtHero(5, 0, 0)
check("fénix: revives", g.over, false)
check("con vida", g.hero.hp > 0, true)
g.hero.invuln = 0
g.hero.hp = 1
g:HurtHero(5, 0, 0)
check("solo una vez", g.over, true)

g = fresh()
g:AddRelic("espinas")
local near1 = g:Mob("skel", 4.2, 3.5)
g:HurtHero(1, 4.2, 3.5)
check("espinas dañan al cercano", near1.hp < near1.maxHp, true)

-- bombas: mecha, daño y muros agrietados
g = fresh()
local foe = g:Mob("skel", 4.5, 3.5)
foe.speed = 0
g:Step({ bomb = true })
check("pones una bomba", #g.bombs, 1)
check("gastas la bomba", g.hero.bombs, 0)
g.hero.x, g.hero.y = 11.5, 7.5
run(g, IDLE, 60 * 2)
check("la bomba estalla", #g.bombs, 0)
check("y daña", foe.hp <= E.MOBS.skel.hp - E.BOMB.dmg, true)

-- salas especiales y secretas en los pisos
local secrets, treasure, shop = 0, 0, 0
for seed = 1, 30 do
	local rooms = E.Floor(E.Rng(seed), 3)
	for _, r in pairs(rooms) do
		if r.kind == "treasure" then treasure = treasure + 1 end
		if r.kind == "shop" then shop = shop + 1 end
		if r.kind == "secret" then
			secrets = secrets + 1
			local cracked = false
			for dir in pairs(r.doors) do
				local d = E.DIRS[dir]
				local o = rooms[(r.x + d.dx) .. "," .. (r.y + d.dy)]
				local back = E.DIRS[d.opp]
				if o and o.tiles[back.ty][back.tx] == "C" then cracked = true end
				if o.kind == "boss" then error("secreta junto al jefe") end
			end
			if not cracked then error("secreta sin muro agrietado") end
		end
	end
end
check("cada piso tiene tesoro", treasure, 30)
check("cada piso tiene tienda", shop, 30)
check("casi siempre hay sala secreta", secrets >= 25, true)

-- la bomba abre el muro agrietado y la sala secreta tiene un cofre
g = E.New(5)
local parent, sdir
for _, r in pairs(g.rooms) do
	for dir, v in pairs(r.doors) do if v == "secret" then parent, sdir = r, dir end end
end
g.room = parent
g.room.cleared, g.room.enemies = true, {}
local d = E.DIRS[sdir]
g.hero.x, g.hero.y = d.ex, d.ey
check("el muro agrietado no deja pasar", g:Solid(d.tx, d.ty, g.hero), true)
g.hero.bombs = 1
g:Step({ bomb = true })
g.hero.invuln = 99
run(g, IDLE, 100)
check("la bomba abre el pasaje", g.room.tiles[d.ty][d.tx], "D")
g.hero.x, g.hero.y = d.tx - 0.5, d.ty - 0.5
g:Step(IDLE)
check("entras a la sala secreta", g.room.kind, "secret")
local chest
for _, p in ipairs(g.room.pickups) do if p.kind == "chest" then chest = p end end
check("con un cofre", chest ~= nil, true)

-- tesoro y tienda se amueblan al entrar
for _, kind in ipairs({ "treasure", "shop", "shrine" }) do
	g = E.New(8)
	g.depth = 2
	local target = { kind = kind, x = 9, y = 9, doors = { W = true }, enemies = {}, pickups = {}, cleared = true, layout = 1 }
	target.tiles = E.BuildTiles(target)
	g.rooms["9,9"] = target
	g.room.x, g.room.y = 8, 9
	g:Enter("E")
	check(kind .. " amueblado", #g.room.pickups >= 1, true)
end

-- santuario: un corazón por una mejora
g = fresh()
g.room.cleared = true
local altar = g:Drop("altar", 3.5, 3.5)
g:Step(IDLE)
check("el santuario cobra un corazón", g.hero.hp, E.HERO.hp - 2)
check("y da una mejora", g.choice ~= nil, true)
check("se apaga", altar.kind, "altarUsed")

-- objetos activos: arco, nova, parpadeo, escudo
g = fresh()
local bat = g:Mob("skel", 8.5, 3.5)
bat.speed = 0
g.hero.fx, g.hero.fy = 1, 0
local mana0 = g.hero.mana
g:Step({ active = true })
check("el arco gasta maná", g.hero.mana, mana0 - 1)
run(g, IDLE, 60)
check("la flecha daña", bat.hp, E.MOBS.skel.hp - 2)
g.hero.mana = 0
g:Events()
g:Step({ active = true })
check("sin maná no dispara", #g.arrows, 0)
g = fresh()
g.hero.active, g.hero.mana = "nova", 9
local fz = g:Mob("skel", 4.5, 3.5)
g:Step({ active = true })
check("la nova congela", fz.frozen, true)
g = fresh()
g.hero.active, g.hero.mana = "blink", 9
g.hero.x, g.hero.y, g.hero.fx, g.hero.fy = 3.5, 5.5, 1, 0
g:Step({ active = true })
check("parpadeo te mueve 3 casillas", math.abs(g.hero.x - 6.5) < 0.05, true)
g = fresh()
g.hero.active, g.hero.mana = "shield", 9
g:Step({ active = true })
check("el escudo te protege", g:HurtHero(1, 0, 0), false)
g = fresh()
g.room.cleared = true
g:Drop("active", 3.5, 3.5, { id = "nova" })
g:Step(IDLE)
check("cambias de objeto", g.hero.active, "nova")
check("el viejo queda en el suelo", g.room.pickups[1].id, "bow")
g:Step(IDLE)
check("y no se recoge solo", g.hero.active, "nova")

-- resistencia: 30 partidas con teclas al azar por todos los biomas, sin errores
local r = E.Rng(99)
local keys = { "up", "down", "left", "right" }
for seed = 1, 30 do
	g = E.New(seed)
	g.depth = 1 + (seed % 6) * 3
	g.hero.maxHp, g.hero.hp = 1e9, 1e9
	if seed % 3 == 0 then for _, rl in ipairs(E.RELICS) do g:AddRelic(rl.id) end end
	g.hero.active = E.ACTIVE_LIST[seed % 4 + 1]
	local inp = {}
	for step = 1, 60 * 40 do
		if g.choice then g:Choose(r(3)) end
		if step % 20 == 0 then
			inp = { [keys[r(4)]] = true, attack = r(3) == 1, active = r(6) == 1, bomb = r(15) == 1 }
			-- de vez en cuando, cruzar a otra sala para que se pueblen distintas
			if r(10) == 1 and g.room.cleared then
				local dir = next(g.room.doors)
				if dir then g:Enter(dir) end
			end
			if r(8) == 1 then g.room.enemies = {} end
		end
		g:Step(inp)
		g:Events()
	end
end
ok("30 partidas al azar por todos los biomas sin errores")

-- ============ fase 6: razas, clases, progreso entre partidas y guardado ============
local Meta = ns.Meta
check("8 razas", #Meta.RACES, 8)
for _, rc in ipairs(Meta.RACES) do
	for _, v in ipairs({ "Down1", "Down2", "Up1", "Up2", "Side1", "Side2" }) do
		if not ns.SPRITES[rc.id .. v] then error("falta sprite " .. rc.id .. v) end
	end
end
ok("cada raza tiene sus 6 dibujos")
check("tu raza real por defecto", Meta.TokenRace("Tauren"), "tauren")
check("no-muerto", Meta.TokenRace("Scourge"), "undead")
check("razas nuevas se parecen a una", Meta.TokenRace("BloodElf"), "nightelf")
check("raza desconocida: humano", Meta.TokenRace(nil), "human")
check("tu clase real", Meta.TokenClass("ROGUE"), "rogue")
check("paladín juega de guerrero", Meta.TokenClass("PALADIN"), "warrior")

-- rasgos raciales y kit de clase
g = E.New(4, { race = "tauren", class = "warrior", unlocks = {} })
check("tauren: +1 corazón y guerrero +1", g.hero.maxHp, E.HERO.hp + 4)
check("guerrero empieza con Carga", g.hero.active, "charge")
g = E.New(4, { race = "orc", class = "rogue", unlocks = {} })
check("orco pega más", g.hero.dmg, E.SWORD.dmg + 0.25)
check("pícaro ataca más rápido", g.hero.cd < E.SWORD.cooldown, true)
g = E.New(4, { race = "human", class = "mage", unlocks = {} })
g:GainXp(10)
check("humano: +10% de experiencia", math.abs(g.hero.xp - (11 - E.XpNeed(1))) < 1e-6, true)
g = E.New(4, { race = "gnome", class = "priest", unlocks = { vigor = true, bombs = true, gold = true } })
check("desbloqueo: vigor inicial", g.hero.maxHp, E.HERO.hp + 2)
check("desbloqueo: bombas", g.hero.bombs, 3)
check("desbloqueo: oro", g.hero.gold, 10)
check("gnomo: maná lleno", g.hero.mana, g.hero.maxMana)

-- objetos de clase: carga, esfumarse, sanación
g = fresh()
g.hero.active, g.hero.mana = "charge", 9
g.hero.x, g.hero.y, g.hero.fx, g.hero.fy = 2.5, 5.5, 1, 0
local target = g:Mob("skel", 4.5, 5.5)
target.speed = 0
g:Step({ active = true })
check("la carga avanza", g.hero.x > 4, true)
check("y daña", target.hp, E.MOBS.skel.hp - 3)
g = fresh()
g.hero.active, g.hero.mana, g.hero.maxMana = "heal", 9, 9
g:Step({ active = true })
check("sanación con vida llena no gasta", g.hero.mana, 9)
g.hero.hp = 2
g:Step({ active = true })
check("sanación cura", g.hero.hp, 4)
g = fresh()
g.hero.active, g.hero.mana = "vanish", 9
g:Step({ active = true })
check("esfumarse: no te tocan", g:HurtHero(1, 0, 0), false)

-- la bóveda: sin desbloquear no salen épicas ni legendarias
g = E.New(4, { race = "human", class = "warrior", unlocks = {} })
for _ = 1, 40 do
	local id = g:RandomRelic()
	if id and E.RELIC[id].rarity >= 4 then error("reliquia de la bóveda sin desbloquear: " .. id) end
end
ok("sin bóveda no hay épicas ni legendarias")
local noChallenge = true
for seed = 1, 20 do
	for _, rm in pairs(E.Floor(E.Rng(seed), 2, {})) do if rm.challenge then noChallenge = false end end
end
check("sin desbloquear no hay salas de desafío", noChallenge, true)

-- polvo arcano, desbloqueos, logros y bestiario
local mdb = Meta.Init({ realClass = "mage" })
check("tu clase real ya está abierta", Meta.ClassOpen(mdb, "mage"), true)
check("las otras no", Meta.ClassOpen(mdb, "rogue"), false)
check("sin polvo no compras", Meta.Buy(mdb, "rogue"), false)
mdb.dust = 50
check("con polvo sí", Meta.Buy(mdb, "rogue"), true)
check("cobra", mdb.dust, 10)
check("ya es tuya", Meta.ClassOpen(mdb, "rogue"), true)
check("no se compra dos veces", Meta.Buy(mdb, "rogue"), false)
mdb.class = "rogue"
check("opciones de la partida", Meta.Options(mdb).class, "rogue")
g = E.New(6, Meta.Options(mdb))
g.depth = 3
local slime = g:Mob("slime", 3, 3)
local got = Meta.OnEvent(mdb, g, { "kill", slime })
check("bestiario cuenta muertes", mdb.beast.slime.kills, 1)
local names = {}
for _, a in ipairs(got) do names[a.id] = true end
check("logro por llegar al piso 3", names.floor3, true)
check("el logro da polvo", mdb.dust, 10 + Meta.ACH_DUST)
check("no se repite", #Meta.OnEvent(mdb, g, { "room" }), 0)
g.kills, g.bossKills = 8, 1
local dust = Meta.EndRun(mdb, g)
check("polvo por la partida", dust, 2 * 3 + 2 + 4)
check("cuenta la partida", mdb.stats.runs, 1)
check("y el piso más hondo", mdb.stats.deepest, 3)
-- siempre hay algo nuevo para desbloquear durante muchas partidas
local total = 0
for _, u in ipairs(Meta.UNLOCKS) do total = total + u.cost end
check("desbloqueos para más de 10 partidas", total > 10 * 20, true)

-- guardar y seguir: la partida restaurada sigue igual que la original
g = E.New(21, { race = "dwarf", class = "hunter", unlocks = { vault = true } })
for _ = 1, 120 do g:Step({ right = true, attack = true }) end
local saved = Meta.Snapshot(g)
local back = Meta.Restore(saved)
check("se restaura", back ~= nil, true)
check("misma sala", back.room.x .. back.room.y, g.room.x .. g.room.y)
check("misma raza", back.race, "dwarf")
local inputs = { { down = true }, { left = true, attack = true }, { up = true, active = true } }
for i = 1, 300 do
	local inp = inputs[i % 3 + 1]
	g:Step(inp); back:Step(inp)
end
check("misma posición después", math.abs(g.hero.x - back.hero.x) + math.abs(g.hero.y - back.hero.y) < 1e-9, true)
check("mismo aleatorio después", g.rng(1000), back.rng(1000))
check("guardado viejo se ignora", Meta.Restore({ version = 0 }), nil)
-- la copia no comparte tablas con la partida
saved.heroes[1].hp = -5
check("copia independiente", g.hero.hp ~= -5, true)

-- ============ fase 8: Cripta del Día, repeticiones verificables y rankings ============
local Rank, Net = ns.Rank, ns.Net
local NOW = 1765000000
_G.GetServerTime = function() return NOW end
check("misma semilla el mismo día", Rank.Seed("day", Rank.Day(NOW)), Rank.Seed("day", Rank.Day(NOW + 3600)))
check("otra semilla al día siguiente", Rank.Seed("day", Rank.Day(NOW)) ~= Rank.Seed("day", Rank.Day(NOW) + 1), true)
check("la semanal es otra", Rank.Seed("week", Rank.Week(NOW)) ~= Rank.Seed("day", Rank.Day(NOW)), true)
local rt = Rank.Decode(Rank.Encode({ { 0, 5 }, { 25, 600 }, { "c", 2 }, { 127, 1 } }))
check("codificar y decodificar", rt[2][1] .. "," .. rt[2][2] .. "," .. rt[3][2] .. "," .. rt[4][1], "25,600,2,127")
check("basura no se decodifica", Rank.Decode("zz.$$;c9"), nil)

-- una Cripta del Día grabada hasta morir
local function dailyRun(race, class, seedInputs)
	-- un bot que juega solo con teclas (lo único que guarda la repetición): va al enemigo más
	-- cercano y pega; con la sala limpia va a la escalera o a una puerta; después de un rato deja
	-- de pelear para que la partida termine
	local period = Rank.Day(NOW)
	local dg = E.New(Rank.Seed("day", period), Rank.Options(race, class))
	dg.mode, dg.period, dg.rec = "day", period, {}
	local rr = E.Rng(seedInputs)
	local doorPick, jitter = nil, 0
	for step = 1, 60 * 60 * 30 do
		if dg.over then break end
		if dg.choice then dg:Choose(rr(3)) end
		local h, room = dg.hero, dg.room
		local tx, ty, attack
		local tired = step > 60 * 60 * 6
		if not room.cleared and #room.enemies > 0 then
			local best, bd
			for _, e in ipairs(room.enemies) do
				local d = (e.x - h.x) ^ 2 + (e.y - h.y) ^ 2
				if not bd or d < bd then best, bd = e, d end
			end
			tx, ty, attack = best.x, best.y, not tired
			if tired then tx, ty = h.x, h.y end
		elseif room.tiles[6][8] == ">" then
			tx, ty = 7.5, 5.5
		else
			if not doorPick or doorPick.room ~= room then
				local dirs = {}
				for dir in pairs(room.doors) do
					local d = E.DIRS[dir]
					if room.tiles[d.ty][d.tx] == "D" then dirs[#dirs + 1] = dir end
				end
				table.sort(dirs)
				doorPick = { room = room, dir = dirs[rr(#dirs)] }
			end
			local d = E.DIRS[doorPick.dir]
			tx, ty = d.tx - 0.5, d.ty - 0.5
		end
		local inp = { attack = attack and step % 10 == 0, active = attack and step % 90 == 0, bomb = step % 1500 == 0 }
		if jitter > 0 then
			jitter = jitter - 1
			inp[({ "up", "down", "left", "right" })[(math.floor(step / 20) % 4) + 1]] = true
		else
			if tx > h.x + 0.2 then inp.right = true elseif tx < h.x - 0.2 then inp.left = true end
			if ty > h.y + 0.2 then inp.down = true elseif ty < h.y - 0.2 then inp.up = true end
		end
		local x0, y0 = h.x, h.y
		dg:Step(inp)
		dg:Events()
		if (inp.up or inp.down or inp.left or inp.right) and math.abs(h.x - x0) + math.abs(h.y - y0) < 1e-4 and jitter == 0 and rr(4) == 1 then jitter = 30 end
	end
	return dg, period
end
local dg, period = dailyRun("orc", "warrior", 5)
check("la partida terminó", dg.over, true)
ok(("  bot: piso %d, %d muertes, %d tramos de teclas, %d bytes"):format(dg.depth, dg.kills, #dg.rec, #Rank.Encode(dg.rec)))
local code = Rank.Encode(dg.rec)
local v = Rank.Verifier("day", period, "orc", "warrior", code)
local guard = 0
while not v:Run(5000) do guard = guard + 1; if guard > 1000 then error("no termina") end end
check("la repetición da el mismo piso", v.result.depth, dg.depth)
check("las mismas muertes", v.result.kills, dg.kills)
check("el mismo puntaje", v.result.score, Rank.Score(dg))
check("y también muere", v.result.over, true)
local cheat = Rank.Verifier("day", period, "tauren", "warrior", code)
while not cheat:Run(5000) do end
check("con otra raza ya no da igual", cheat.result.score ~= Rank.Score(dg) or cheat.result.depth ~= dg.depth or cheat.result.kills ~= dg.kills or cheat.result.over ~= true, true)
check("repetición rota", Rank.Verifier("day", period, "orc", "warrior", "x").err ~= nil, true)

-- tablas: mejor por persona, ordenadas, sin las rechazadas
local board = { list = {} }
Rank.Put(board, "Ana", { score = 300 })
Rank.Put(board, "Bea", { score = 500 })
Rank.Put(board, "Ana", { score = 200 })
Rank.Put(board, "Cid", { score = 900, verified = false })
local top = Rank.Top(board)
check("ordenado", top[1].name .. top[2].name, "BeaAna")
check("se queda con lo mejor", top[2].e.score, 300)
check("las tramposas no salen", #top, 2)

-- enviar tu puntaje y verificar el de otro jugador por mensajes de addon
local sent = {}
_G.C_ChatInfo = { SendAddonMessage = function(_, msg, kind, target) sent[#sent + 1] = { msg, kind, target } end, RegisterAddonMessagePrefix = function() end }
_G.IsInGuild = function() return true end
local ndb = Meta.Init({})
ns.db = ndb
Rank.Init(ndb, NOW)
local changed = Rank.Submit(ndb, dg, "Yo", NOW)
check("tu puntaje entra al día y a la hermandad", #changed, 2)
check("y guardas la repetición", ndb.rank.mine.day.code, code)
Net.Announce(changed)
local saw
for _, s in ipairs(sent) do if s[1]:match("^S day") and s[2] == "GUILD" then saw = s[1] end end
check("se anuncia a la hermandad", saw, Rank.Line("day", period, ndb.rank.mine.day.entry))

-- llega el puntaje honesto de "Otro" y el inflado de "Trampa"
local og = dailyRun("troll", "rogue", 9)
local ocode = Rank.Encode(og.rec)
local oentry = { score = Rank.Score(og), depth = og.depth, kills = og.kills, race = "troll", class = "rogue" }
Net.OnMessage(Net.PREFIX, Rank.Line("day", period, oentry), "CHANNEL", "Otro-Reino")
local fake = { score = Rank.Score(og) + 500, depth = og.depth + 5, kills = og.kills, race = "troll", class = "rogue" }
Net.OnMessage(Net.PREFIX, Rank.Line("day", period, fake), "CHANNEL", "Trampa")
check("llegan sin verificar", ndb.rank.day.list.Otro.verified, nil)
local function serve(name, c)
	sent = {}
	Net.Tick()
	local asked
	for _, s in ipairs(sent) do if s[1]:match("^R day") and s[3] == name then asked = true end end
	check("pide la repetición a " .. name, asked, true)
	local n = math.ceil(#c / Net.CHUNK)
	for i = 1, n do
		Net.OnMessage(Net.PREFIX, ("P day %d %d %d %s"):format(period, i, n, c:sub((i - 1) * Net.CHUNK + 1, i * Net.CHUNK)), "WHISPER", name)
	end
	local guard2 = 0
	while Net.current do Net.Tick(); guard2 = guard2 + 1; if guard2 > 100000 then error("verificación sin fin") end end
end
-- el orden de la cola es por quién llegó primero al top sin verificar
local first = Net.queue[1] and Net.queue[1].name
if first == "Trampa" then serve("Trampa", ocode); serve("Otro", ocode) else serve("Otro", ocode); serve("Trampa", ocode) end
check("el honesto queda verificado", ndb.rank.day.list.Otro.verified, true)
check("el tramposo queda rechazado", ndb.rank.day.list.Trampa.verified, false)
local names = {}
for _, row in ipairs(Rank.Top(ndb.rank.day)) do names[row.name] = true end
check("el tramposo no sale en el top", names.Trampa, nil)
check("el honesto sí", names.Otro, true)
-- pedir tu repetición: te la piden y respondes (sin C_Timer, va directo)
local savedTimer = _G.C_Timer
_G.C_Timer = nil
sent = {}
Net.OnMessage(Net.PREFIX, ("R day %d"):format(period), "WHISPER", "Otro")
_G.C_Timer = savedTimer
local parts = {}
for _, s in ipairs(sent) do
	local i, n, part = s[1]:match("^P day %d+ (%d+) (%d+) (.*)$")
	if i then parts[tonumber(i)] = part end
end
check("mandas tu repetición entera", table.concat(parts), code)
check("H responde con tus puntajes", (function()
	sent = {}
	Net.OnMessage(Net.PREFIX, "H", "CHANNEL", "Nuevo")
	return #sent >= 1 and sent[1][1]:match("^S day") ~= nil
end)(), true)

-- la interfaz se arma y dibuja sin errores
ns.UI.Toggle()
ns.UI.Draw()
check("ventana abierta", ns.UI.frame:IsShown(), true)
check("sin partida guardada abre el campamento", ns.UI.game, nil)
ns.UI.Press("SPACE", true)
check("Espacio empieza una partida", ns.UI.game ~= nil, true)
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
-- teclas nuevas y el dibujo con botín, reliquias y cartas
local ug = ns.UI.game
ug.hero.mana, ug.hero.active = 4, "bow"
ns.UI.Press("Q", true)
ns.UI.frame._s_OnUpdate(ns.UI.frame, 1 / 60)
check("Q usa el objeto", #ug.arrows, 1)
ns.UI.Press("E", true)
ns.UI.frame._s_OnUpdate(ns.UI.frame, 1 / 60)
check("E pone una bomba", #ug.bombs, 1)
ug:AddRelic("ojo")
ug:AddRelic("vacio")
for _, k in ipairs({ "coin", "key", "mana", "chest", "altar" }) do ug:Drop(k, 9.5, 8.5) end
ug:Drop("relic", 7.5, 8.5, { id = "atiesh", price = 26 })
ug:Drop("active", 11.5, 8.5, { id = "blink" })
ug:GainXp(E.XpNeed(ug.hero.level))
ns.UI.Draw()
check("cartas a la vista", ug.choice ~= nil, true)
ns.UI.Press("2", true)
check("2 elige la mejora", ug.choice, nil)
ns.UI.Draw()
ns.UI.game.over = true
ns.UI.Press("R", true)
check("R vuelve al campamento tras morir", ns.UI.game, nil)
ns.UI.Press("SPACE", true)
check("y de ahí otra partida", ns.UI.game.over, false)
ns.UI.Press("ESCAPE", true)
check("Esc cierra", ns.UI.frame:IsShown(), false)

-- ============ fase 9: pulido ============
ns.db = ns.Meta.Init({ realClass = "warrior", realRace = "orc" })
ns.UI.Toggle()
ns.UI.ShowMenu()
ns.UI.Press("SPACE", true)
local pg = ns.UI.game
check("tu raza real por defecto en el juego", pg.race, "orc")
check("pista del comienzo, una vez", ns.db.hints.start, true)
local t1 = pg.time
ns.UI.Press("P", true)
ns.UI.frame._s_OnUpdate(ns.UI.frame, 0.2)
check("P pausa", pg.time, t1)
ns.UI.Draw()
ns.UI.Press("P", true)
ns.UI.frame._s_OnUpdate(ns.UI.frame, 0.2)
check("P sigue", pg.time > t1, true)
-- golpe: partículas, número de daño y una pausa corta
pg.room.cleared = false
local dummy = pg:Mob("skel", pg.hero.x + 1, pg.hero.y)
dummy.speed = 0
pg.hero.fx, pg.hero.fy = 1, 0
ns.UI.Press("SPACE", true)
ns.UI.frame._s_OnUpdate(ns.UI.frame, 1 / 60)
local t2 = pg.time
ns.UI.frame._s_OnUpdate(ns.UI.frame, 0.02)
check("pausa breve al golpear", pg.time, t2)
ns.UI.Draw()
ns.UI.frame._s_OnUpdate(ns.UI.frame, 0.1)
check("después sigue", pg.time > t2, true)
-- guardar al cerrar y seguir al abrir
ns.UI.Press("ESCAPE", true)
check("al cerrar se guarda", ns.db.save ~= nil, true)
-- opciones
ns.db.opts.colorblind = true
ns.UI.Toggle()
ns.UI.Draw()
check("se reabre la misma partida", ns.UI.game.race, "orc")
ns.UI.RefreshOptions()
-- el aviso en los vuelos
ns.UI.Press("ESCAPE", true)
_G.UnitOnTaxi = function() return true end
ns.UI.CheckFlight()
check("despegas: sugiere jugar", ns.UI.flyBtn:IsShown(), true)
_G.UnitOnTaxi = function() return false end
ns.UI.CheckFlight()
check("aterrizas: el aviso se va", ns.UI.flyBtn:IsShown(), false)
ns.db.opts.flight = false
_G.UnitOnTaxi = function() return true end
ns.UI.CheckFlight()
check("sin la opción no avisa", ns.UI.flyBtn:IsShown(), false)

-- Sala de Juegos: Criptas está en el menú compartido
local found
for _, gm in ipairs(SalaDeJuegos.games) do if gm.id == "criptas" then found = gm end end
check("criptas en la sala de juegos", found ~= nil, true)
found.open()
check("se abre desde la sala", ns.UI.frame:IsShown(), true)

-- ============ fase 7: equipo ============
local Party = ns.Party
-- dos héroes en una partida: cada uno con su raza, clase y teclas
local tg = E.New(77, { team = { { race = "orc", class = "warrior", name = "A" }, { race = "gnome", class = "mage", name = "B" } }, me = 2 })
check("dos héroes", #tg.heroes, 2)
check("yo soy el segundo", tg.hero, tg.heroes[2])
check("cada uno su clase", tg.heroes[1].active .. tg.heroes[2].active, "chargeblink")
check("no aparecen encimados", tg.heroes[1].x ~= tg.heroes[2].x or tg.heroes[1].y ~= tg.heroes[2].y, true)
local bx = tg.heroes[2].x
run(tg, { {}, { right = true } }, 20)
check("se mueve solo el que aprieta", tg.heroes[2].x > bx and tg.heroes[1].x == 7.5, true)
-- la experiencia es para todos; cada uno elige su mejora
tg:GainXp(5)
check("los dos suben", tg.heroes[1].level .. tg.heroes[2].level, "22")
check("elige primero el primero", tg.choiceFor, 1)
tg:Step({ {}, { choose = 1 } })
check("el otro no puede elegir por él", tg.choiceFor, 1)
tg:Step({ { choose = 2 }, {} })
check("luego el segundo", tg.choiceFor, 2)
tg:Step({ {}, { choose = 3 } })
check("sin mejoras pendientes", tg.choice, nil)
-- caer no termina la partida si queda alguien; al bajar vuelve
tg.heroes[1].hp, tg.heroes[1].invuln = 1, 0
tg.hero = tg.heroes[1]
tg:HurtHero(1, 0, 0)
check("cae uno", tg.heroes[1].dead, true)
check("la partida sigue", tg.over, false)
tg.hero = tg.heroes[2]
tg:NextFloor()
check("al bajar se levanta", tg.heroes[1].dead == nil and tg.heroes[1].hp > 0, true)
tg.heroes[1].hp, tg.heroes[2].hp, tg.heroes[1].invuln, tg.heroes[2].invuln = 1, 1, 0, 0
for _, h in ipairs(tg.heroes) do tg.hero = h; tg:HurtHero(1, 0, 0) end
check("caen todos: fin", tg.over, true)
-- guardar: el héroe sigue siendo el mismo de la lista
local sv = Meta.Restore(Meta.Snapshot(E.New(5)))
check("guardado: mismo héroe", sv.hero, sv.heroes[1])

-- expedición: sala de equipo por el grupo, misma cripta para todos, se cuentan cómo van
local psent = {}
_G.C_ChatInfo.SendAddonMessage = function(prefix, msg, kind) if prefix == Party.PREFIX then psent[#psent + 1] = { msg, kind } end end
_G.IsInGroup = function() return true end
_G.UnitName = function() return "Ana" end
ns.db = ns.Meta.Init({ realClass = "warrior", realRace = "human" })
check("abro la sala", Party.Open("human", "warrior"), true)
check("aviso al grupo", psent[#psent][1] .. psent[#psent][2], "LPARTY")
check("sola no empieza", Party.Start(1), nil)
Party.OnMessage(Party.PREFIX, "J orc hunter", "PARTY", "Beto-Reino")
Party.OnMessage(Party.PREFIX, "J dragon mage", "PARTY", "Malo")
check("se suma Beto (y no una raza inventada)", #Party.lobby.list, 2)
ns.UI.Toggle()
ns.UI.RefreshParty()
ns.UI.StartTeam(Party.Start(5150))
check("arranca: mensaje con la semilla", psent[#psent][1], "G 5150 Ana:human:warrior,Beto:orc:hunter")
local eg = ns.UI.game
check("mi partida es de la expedición", eg.team, Party.session)
check("misma cripta que la de Beto", signature(eg), signature(E.New(5150, { race = "orc", class = "hunter", unlocks = {} })))
-- Beto cuenta cómo va: en mi sala se dibuja su espectro
Party.OnMessage(Party.PREFIX, ("U 1 %d %d 50 40 5 6 3 0"):format(eg.room.x, eg.room.y), "PARTY", "Beto-Reino")
local here = Party.Here(Party.session)
check("Beto en mi sala", #here == 1 and here[1].m.x, 5)
ns.UI.Draw()
check("puntaje del equipo", Party.Score(Party.session), ns.Rank.Score(eg) + 3)
Party.OnMessage(Party.PREFIX, "U 2 0 0 75 55 6 6 9 0", "PARTY", "Beto-Reino")
check("bajó: ya no está en mi sala", #Party.Here(Party.session), 0)
check("se suma su piso", Party.Score(Party.session), ns.Rank.Score(eg) + 109)
-- no me paso del límite de WoW (1 mensaje por segundo por prefijo)
psent = {}
for _ = 1, 120 do Party.Update(0.5) end
check("un mensaje cada 2 s", #psent, 30)
check("con cómo voy", psent[1][1], Party.Line(eg))
ns.UI.Save()
check("no se guarda a medias", ns.db.save == nil or ns.db.save.seed ~= eg.seed, true)
-- me caigo: aviso; terminamos cuando caen todos
eg.over = true
psent = {}
Party.Update(1.2)
check("aviso que caí", psent[1] and psent[1][1]:sub(-1), "1")
check("Beto sigue", Party.AllOver(Party.session), false)
Party.OnMessage(Party.PREFIX, "U 3 0 0 75 55 0 6 12 1", "PARTY", "Beto-Reino")
check("caímos todos", Party.AllOver(Party.session), true)
ns.UI.Draw()
ns.UI.Press("R", true)
check("R deja la expedición", Party.session, nil)
-- me invitan: me sumo y empieza con lo que manda el que abrió
Party.OnMessage(Party.PREFIX, "L", "PARTY", "Caro")
check("me llega la invitación", Party.invite, "Caro")
Party.Join("gnome", "mage")
check("me sumo con mi raza", psent[#psent][1], "J gnome mage")
Party.OnMessage(Party.PREFIX, "G 77 Caro:troll:rogue,Otro:human:priest", "PARTY", "Caro")
check("si no estoy en la lista, no empieza", Party.session, nil)
Party.OnMessage(Party.PREFIX, "G 77 Caro:troll:rogue,Ana:gnome:mage", "PARTY", "Caro")
check("empieza la de Caro", ns.UI.game.team ~= nil and ns.UI.game.seed, 77)
check("con mi raza", ns.UI.game.race, "gnome")
Party.Leave()

-- ============ fase 10: rendimiento ============
-- 40 enemigos en una sala: cuánto tarda un paso del motor (el intérprete de los tests es más lento que el de WoW)
local pg2 = E.New(31337)
pg2.hero.hp, pg2.hero.maxHp = 9999, 9999
pg2.room.cleared = false
local kinds = { "skel", "bat", "ghost", "slime", "archer", "hound" }
for i = 1, 40 do pg2:Mob(kinds[i % 6 + 1], 2 + (i % 10), 2 + math.floor(i / 10)) end
local t0 = os.clock()
for i = 1, 600 do pg2:Step({ right = i % 120 < 60, left = i % 120 >= 60, attack = i % 20 == 0 }); pg2.events = {} end
local ms = (os.clock() - t0) * 1000 / 600
ok(("  rendimiento: %.3f ms por paso con %d enemigos"):format(ms, #pg2.room.enemies))
check("menos de 1 ms por paso", ms < 1, true)
check("se mide el cuadro en el juego", ns.UI.perf.n > 0, true)
SlashCmdList.CRIPTASDEKARAZHAN("rendimiento")
ok("  /karazhan rendimiento responde")

-- WoW Forever: nombre y apellido (el remitente llega "Nombre Apellido"); mi propio aviso no cuenta
_G.UnitName = function() return "Ana", "Sol" end
check("me llamo con apellido", ns.Core.Me(), "Ana Sol")
Party.Open("human", "warrior")
Party.OnMessage(Party.PREFIX, "J orc hunter", "PARTY", "Ana Sol")
check("mi propio mensaje no me suma", #Party.lobby.list, 1)
Party.OnMessage(Party.PREFIX, "J orc hunter", "PARTY", "Beto Paz")
check("se suma con apellido", Party.lobby.list[2].name, "Beto Paz")
Party.Start(9)
check("lista con apellidos", psent[#psent][1], "G 9 Ana Sol:human:warrior,Beto Paz:orc:hunter")
Party.Leave()

-- idiomas: cada texto que pasa por L[...] tiene inglés y portugués
do
	local missing, BS, broken = {}, string.char(92), {}
	for _, f in ipairs({ "Core.lua", "Engine.lua", "Loot.lua", "Meta.lua", "Net.lua", "Party.lua", "Rank.lua", "UI.lua" }) do
		local h = assert(io.open("../../CriptasDeKarazhan/" .. f, "rb"))
		local src = h:read("*a")
		h:close()
		-- "Interface\Icons" con una sola barra no es una ruta: Lua se come la barra
		for p in src:gmatch('"Interface' .. BS .. '[^' .. BS .. '][^"]*"') do broken[#broken + 1] = f .. ": " .. p end
		for k in src:gmatch('L%["(.-[^' .. BS .. BS .. '])"%]') do
			k = k:gsub(BS .. "n", "\n")
			local t = ns.LT[k]
			if not (t and t[1] and t[2]) then missing[#missing + 1] = k end
		end
	end
	check("todo traducido", table.concat(missing, " | "), "")
	check("rutas con doble barra", table.concat(broken, " | "), "")
end
