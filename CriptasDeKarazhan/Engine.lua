-- El motor: pisos de salas conectadas, biomas, el héroe, la espada, los enemigos y los jefes.
-- Lua puro, sin nada de la API de WoW, con paso fijo (E.DT): así se prueba fuera del juego y la
-- misma semilla da la misma cripta.
--
-- Coordenadas en baldosas: una sala va de 0 a E.W en x y de 0 a E.H en y (y crece hacia abajo).
-- La baldosa (tx, ty) ocupa [tx-1, tx) × [ty-1, ty). Cada cosa tiene centro x, y y medio tamaño.
-- Baldosas: # muro · . suelo · P pilar (los voladores pasan) · D puerta · > escalera
--           ^ pinchos · ~ agua (frena) · * runa de fuego

local _, ns = ...
ns = ns or {}
local L = ns.L
local E = {}
ns.Engine = E

E.W, E.H = 15, 11
E.DT = 1 / 60

E.HERO = { half = 0.35, speed = 5, hp = 6, invuln = 1.0, push = 10, pushTime = 0.15 }
E.SWORD = { time = 0.2, cooldown = 0.32, reach = 1.0, width = 1.1, dmg = 1, push = 12 }
E.HEART_CHANCE = 12 -- % de que un enemigo suelte un corazón
E.SHOT_SPEED = 6

-- Enemigos. ai: chase · flutter · stalk · ghost · charge · explode · shoot · blink · boss_*
E.MOBS = {
	slime = { name = L["Limo de la cripta"], half = 0.38, speed = 2.0, hp = 3, dmg = 1, ai = "chase", cost = 1 },
	bat = { name = L["Murciélago"], half = 0.3, speed = 3.4, hp = 1, dmg = 1, ai = "flutter", cost = 1, fly = true },
	skel = { name = L["Esqueleto"], half = 0.36, speed = 2.7, hp = 4, dmg = 1, ai = "stalk", cost = 2 },
	ghost = { name = L["Alma en pena"], half = 0.36, speed = 1.7, hp = 3, dmg = 1, ai = "ghost", cost = 2, fly = true },
	hound = { name = L["Mastín espectral"], half = 0.4, speed = 2.2, hp = 4, dmg = 1, ai = "charge", cost = 2, dash = 9 },
	wisp = { name = L["Chispa de maná"], half = 0.3, speed = 2.6, hp = 2, dmg = 2, ai = "explode", cost = 2, fly = true },
	archer = { name = L["Arquero esquelético"], half = 0.36, speed = 2.0, hp = 3, dmg = 1, ai = "shoot", cost = 2 },
	mage = { name = L["Aprendiz espectral"], half = 0.36, speed = 0, hp = 3, dmg = 1, ai = "blink", cost = 3 },
	bigslime = { name = L["Limo gordo"], half = 0.55, speed = 1.5, hp = 6, dmg = 1, ai = "chase", cost = 3, split = "slime" },
	-- jefes (uno por bioma)
	slimeking = { name = L["Limo Arcano"], half = 0.85, speed = 1.5, hp = 14, dmg = 2, ai = "boss_slime", heavy = true, boss = true },
	cellarlord = { name = L["Señor de las Bodegas"], half = 0.8, speed = 1.8, hp = 18, dmg = 2, ai = "boss_charge", heavy = true, boss = true, dash = 11 },
	librarian = { name = L["Bibliotecario Espectral"], half = 0.75, speed = 0, hp = 18, dmg = 2, ai = "boss_spiral", heavy = true, boss = true, fly = true },
	dancer = { name = L["Bailarín Espectral"], half = 0.6, speed = 2.4, hp = 11, dmg = 1, ai = "boss_dance", heavy = true, boss = true },
	astrologer = { name = L["Astrólogo Loco"], half = 0.75, speed = 0, hp = 22, dmg = 2, ai = "boss_stars", heavy = true, boss = true },
}

-- Biomas: cambian cada 3 pisos; el último no termina.
E.BIOMES = {
	{ name = L["Criptas"], hazard = "^", mobs = { "slime", "bat", "skel", "ghost" }, boss = "slimeking" },
	{ name = L["Bodegas inundadas"], hazard = "~", mobs = { "slime", "bat", "hound", "wisp", "bigslime" }, boss = "cellarlord" },
	{ name = L["Biblioteca del Guardián"], hazard = "*", mobs = { "mage", "ghost", "bat", "archer", "wisp" }, boss = "librarian" },
	{ name = L["Salón de Baile Espectral"], hazard = "^", mobs = { "ghost", "skel", "archer", "mage", "hound" }, boss = "dancer" },
	{ name = L["Observatorio"], hazard = "*", mobs = { "mage", "wisp", "archer", "hound", "bigslime" }, boss = "astrologer" },
	{ name = L["Abismo del Vacío"], hazard = "mix", mobs = { "skel", "ghost", "hound", "wisp", "archer", "mage", "bigslime" }, boss = "random" },
}
E.BOSSES = { "slimeking", "cellarlord", "librarian", "dancer", "astrologer" }
E.AFFIXES = { "fast", "armored", "vampiric", "explosive" }
E.AFFIX_NAME = { fast = L["Veloz"], armored = L["Blindado"], vampiric = L["Vampírico"], explosive = L["Explosivo"] }

local floor, abs, sqrt, min, max, cos, sin, pi = math.floor, math.abs, math.sqrt, math.min, math.max, math.cos, math.sin, math.pi

function E.BiomeIndex(depth) return min(floor((depth - 1) / 3) + 1, #E.BIOMES) end
function E.Biome(depth) return E.BIOMES[E.BiomeIndex(depth)] end

-- Interiores de 13×9. Las casillas junto a las puertas y el centro quedan libres.
E.LAYOUTS = {
	{
		".............", ".............", ".............", ".............", ".............",
		".............", ".............", ".............", ".............",
	},
	{
		".............", ".............", "..P.......P..", ".............", ".............",
		".............", "..P.......P..", ".............", ".............",
	},
	{
		".............", ".P.P.....P.P.", ".............", "...P.....P...", ".............",
		"...P.....P...", ".............", ".P.P.....P.P.", ".............",
	},
	{
		".............", ".............", "...PPP.PPP...", ".............", ".............",
		".............", "...PPP.PPP...", ".............", ".............",
	},
	{
		"PP.........PP", "P...........P", ".............", "....P...P....", ".............",
		"....P...P....", ".............", "P...........P", "PP.........PP",
	},
	{
		".............", ".....P.P.....", ".....P.P.....", ".PP.......PP.", ".............",
		".PP.......PP.", ".....P.P.....", ".....P.P.....", ".............",
	},
}

-- Puertas: baldosa de la puerta y dónde apareces al entrar por ella.
E.DIRS = {
	N = { dx = 0, dy = -1, tx = 8, ty = 1, ex = 7.5, ey = 1.5, opp = "S" },
	S = { dx = 0, dy = 1, tx = 8, ty = 11, ex = 7.5, ey = 9.5, opp = "N" },
	W = { dx = -1, dy = 0, tx = 1, ty = 6, ex = 1.5, ey = 5.5, opp = "E" },
	E = { dx = 1, dy = 0, tx = 15, ty = 6, ex = 13.5, ey = 5.5, opp = "W" },
}
local ORDER = { "N", "E", "S", "W" }

-- Aleatorio con semilla (Park-Miller, como Asedio): r(n) da 1..n
-- Es una tabla que se llama como función: su estado (s) se puede guardar.
local RNG = { __call = function(r, n)
	r.s = (r.s * 16807) % 2147483647
	return r.s % n + 1
end }
function E.Rng(seed)
	local s = floor(seed or 1) % 2147483647
	if s <= 0 then s = s + 2147483646 end
	return setmetatable({ s = s }, RNG)
end

-- Pisos ----------------------------------------------------------------------------------------

local function key(x, y) return x .. "," .. y end

function E.BuildTiles(r)
	local layout = E.LAYOUTS[r.layout or 1]
	local t = {}
	for y = 1, E.H do
		t[y] = {}
		for x = 1, E.W do
			if x == 1 or y == 1 or x == E.W or y == E.H then t[y][x] = "#"
			else t[y][x] = layout[y - 1]:sub(x - 1, x - 1) end
		end
	end
	for dir in pairs(r.doors) do
		local d = E.DIRS[dir]
		t[d.ty][d.tx] = r.doors[dir] == "secret" and "C" or "D" -- C: muro agrietado (se abre con bomba)
	end
	return t
end

-- Casillas que nunca llevan peligros: el centro y las entradas de las puertas (con sus vecinas).
local SAFE = {}
for ty = 5, 7 do for tx = 7, 9 do SAFE[ty * 100 + tx] = true end end
for _, d in pairs(E.DIRS) do
	local cx, cy = floor(d.ex) + 1, floor(d.ey) + 1
	for oy = -1, 1 do for ox = -1, 1 do SAFE[(cy + oy) * 100 + cx + ox] = true end end
end
E.SAFE = SAFE

-- Grupos de peligros del bioma sobre el suelo libre.
function E.AddHazards(r, rng, depth)
	local biome = E.Biome(depth)
	local groups = 1 + rng(2) + min(2, floor(depth / 4))
	for _ = 1, groups do
		local kind = biome.hazard
		if kind == "mix" then kind = ({ "^", "~", "*" })[rng(3)] end
		local w, h = rng(2), rng(2)
		if kind == "~" then w, h = w + 1, h + 1 end
		local x0, y0 = rng(E.W - 2 - w) + 1, rng(E.H - 2 - h) + 1
		for y = y0, y0 + h - 1 do
			for x = x0, x0 + w - 1 do
				if r.tiles[y][x] == "." and not SAFE[y * 100 + x] then r.tiles[y][x] = kind end
			end
		end
	end
end

-- Un piso: árbol de salas que crece desde la entrada; el jefe en la más lejana.
function E.Floor(rng, depth, opts) -- opts.challenge: salas de desafío desbloqueadas (nil: todas)
	local want = min(6 + depth + rng(3) - 1, 14)
	local rooms, list = {}, {}
	local function add(x, y, from, dir)
		local r = { x = x, y = y, doors = {}, dist = from and from.dist + 1 or 0, enemies = {}, pickups = {} }
		rooms[key(x, y)] = r
		list[#list + 1] = r
		if from then
			from.doors[dir] = true
			r.doors[E.DIRS[dir].opp] = true
		end
		return r
	end
	local start = add(0, 0)
	for _ = 1, 600 do
		if #list >= want then break end
		local from, dir = list[rng(#list)], ORDER[rng(4)]
		local d = E.DIRS[dir]
		local x, y = from.x + d.dx, from.y + d.dy
		if not rooms[key(x, y)] then
			-- pocos vecinos: pasillos de salas, no un bloque macizo
			local n = 0
			for _, k in ipairs(ORDER) do
				if rooms[key(x + E.DIRS[k].dx, y + E.DIRS[k].dy)] then n = n + 1 end
			end
			if n <= 1 then add(x, y, from, dir) end
		end
	end
	local boss = start
	for _, r in ipairs(list) do if r.dist > boss.dist then boss = r end end
	start.kind, start.cleared, start.visited = "start", true, true
	boss.kind = "boss"
	-- salas especiales, mejor en callejones sin salida
	local ends, others = {}, {}
	for _, r in ipairs(list) do
		if not r.kind then
			local n = 0
			for _ in pairs(r.doors) do n = n + 1 end
			table.insert(n == 1 and ends or others, r)
		end
	end
	local specials = { "treasure", "shop" }
	if depth >= 2 and rng(2) == 1 then specials[3] = "shrine" end
	for _, kind in ipairs(specials) do
		local pool = #ends > 0 and ends or others
		if #pool > 0 then table.remove(pool, rng(#pool)).kind = kind end
	end
	if (not opts or opts.challenge) and #others > 0 and rng(2) == 1 then others[rng(#others)].challenge = true end
	-- una sala secreta tras un muro agrietado (nunca junto al jefe)
	for _ = 1, 80 do
		local from, dir = list[rng(#list)], ORDER[rng(4)]
		local d = E.DIRS[dir]
		local x, y = from.x + d.dx, from.y + d.dy
		if from.kind ~= "boss" and not rooms[key(x, y)] then
			local n = 0
			for _, k in ipairs(ORDER) do
				if rooms[key(x + E.DIRS[k].dx, y + E.DIRS[k].dy)] then n = n + 1 end
			end
			if n == 1 then
				add(x, y, from, dir).kind = "secret"
				from.doors[dir] = "secret"
				break
			end
		end
	end
	for _, r in ipairs(list) do
		r.kind = r.kind or "fight"
		if r.kind ~= "fight" and r.kind ~= "boss" then r.cleared = true end
		r.layout = r.kind == "fight" and rng(#E.LAYOUTS) or 1
		r.tiles = E.BuildTiles(r)
		if r.kind == "fight" then E.AddHazards(r, rng, depth) end
	end
	return rooms, start
end

-- La partida ----------------------------------------------------------------------------------

local G = {}
G.__index = G
E.G = G -- Loot.lua le agrega el botín

-- opts: race, class, unlocks (ver Meta.lua). Sin opts: héroe básico (tests).
-- En equipo: opts.team = { {race, class, name, unlocks}, ... } y opts.me = cuál soy yo.
function E.New(seed, opts)
	local g = setmetatable({
		rng = E.Rng(seed), seed = seed, depth = 0, kills = 0, time = 0, over = false, events = {},
		shots = {}, marks = {},
	}, G)
	g.heroes = {}
	local team = opts and opts.team or { opts or false }
	for i, m in ipairs(team) do
		local h = {
			hero = true, x = 7.5, y = 5.5, half = E.HERO.half, hp = E.HERO.hp, maxHp = E.HERO.hp,
			fx = 0, fy = 1, walk = 0, swing = 0, cooldown = 0, invuln = 0, knock = 0, kx = 0, ky = 0, hit = {},
			idx = i, name = m and m.name,
		}
		g.heroes[i], g.hero = h, h
		g:InitLoot()
		if E.Outfit and m then E.Outfit(g, m) end
	end
	g.me = opts and opts.me or 1
	g.hero = g.heroes[g.me]
	g.race, g.class = g.hero.race or g.race, g.hero.class or g.class
	g:NextFloor()
	return g
end

function G:emit(name, ...) self.events[#self.events + 1] = { name, ... } end

-- Lo que pasó desde la última vez (para sonidos y destellos)
function G:Events()
	local ev = self.events
	self.events = {}
	return ev
end

function G:Biome() return E.Biome(self.depth) end

function G:NextFloor()
	local was = self.depth > 0 and E.BiomeIndex(self.depth)
	self.depth = self.depth + 1
	self.rooms, self.room = E.Floor(self.rng, self.depth, self.unlocks)
	self.shots, self.marks = {}, {}
	self.arrows, self.bombs, self.placed = {}, {}, {}
	for _, h in ipairs(self.heroes) do
		if h.dead and not h.gone then h.dead, h.hp = nil, 0 end -- los caídos vuelven al bajar
		if self.depth > 1 then h.hp = min(h.maxHp, h.hp + 2) end
	end
	self:PlaceTeam(7.5, 5.5, 1, 0)
	self:emit("floor", self.depth, was ~= E.BiomeIndex(self.depth) and self:Biome().name or nil)
end

-- Pone al equipo en (x, y), uno al lado del otro sobre el eje (ax, ay) sin meterse en muros.
local SIDE = { 0, -0.8, 0.8, -1.6, 1.6 }
function G:PlaceTeam(x, y, ax, ay)
	for i, h in ipairs(self.heroes) do
		h.x, h.y, h.knock, h.swing = x, y, 0, 0
		local s = SIDE[i] or 0
		if s ~= 0 then self:Move(h, ax * s, ay * s) end
	end
end

function G:Tile(tx, ty)
	local row = self.room.tiles[ty]
	return row and row[tx]
end

function G:Solid(tx, ty, who)
	local c = self:Tile(tx, ty)
	if c == nil or c == "#" or c == "C" then return true end
	if c == "P" then return not (who and who.fly) end
	if c == "D" then return not (who and who.hero and self.room.cleared) end
	return false
end

-- ¿La caja con centro (x, y) toca alguna baldosa sólida para `who`?
function G:Blocked(x, y, half, who)
	for ty = floor(y - half) + 1, floor(y + half - 1e-6) + 1 do
		for tx = floor(x - half) + 1, floor(x + half - 1e-6) + 1 do
			if self:Solid(tx, ty, who) then return true end
		end
	end
	return false
end

-- Mueve por ejes separados para resbalar por las paredes; si choca, queda pegado a la pared.
function G:Move(e, dx, dy)
	if not e.fly and self:Tile(floor(e.x) + 1, floor(e.y) + 1) == "~" then dx, dy = dx * 0.55, dy * 0.55 end
	local hitWall = false
	if dx ~= 0 then
		local nx = e.x + dx
		if self:Blocked(nx, e.y, e.half, e) then
			hitWall = true
			if dx > 0 then nx = floor(nx + e.half) - e.half - 1e-4 else nx = floor(nx - e.half) + 1 + e.half + 1e-4 end
			if self:Blocked(nx, e.y, e.half, e) then nx = e.x end
		end
		e.x = nx
	end
	if dy ~= 0 then
		local ny = e.y + dy
		if self:Blocked(e.x, ny, e.half, e) then
			hitWall = true
			if dy > 0 then ny = floor(ny + e.half) - e.half - 1e-4 else ny = floor(ny - e.half) + 1 + e.half + 1e-4 end
			if self:Blocked(e.x, ny, e.half, e) then ny = e.y end
		end
		e.y = ny
	end
	return hitWall
end

function E.Overlap(ax, ay, ahw, ahh, bx, by, bhw, bhh)
	return abs(ax - bx) < ahw + bhw and abs(ay - by) < ahh + bhh
end

-- La caja de la espada mientras se blande: delante del héroe.
function G:SwordBox()
	local h = self.hero
	if h.swing <= 0 then return nil end
	local S = E.SWORD
	local cx, cy = h.x + h.fx * (h.half + h.reach / 2), h.y + h.fy * (h.half + h.reach / 2)
	if h.fx ~= 0 then return cx, cy, h.reach / 2, S.width / 2 end
	return cx, cy, S.width / 2, h.reach / 2
end

-- Peligros con ciclo (iguales para toda la sala: se pueden leer y esquivar)
function G:SpikesUp() return self.time % 2.4 < 0.9 end
function G:RuneState()
	local t = self.time % 3.2
	if t >= 2.6 then return "burn" elseif t >= 1.9 then return "warn" end
	return "idle"
end

-- Daño al héroe desde (sx, sy). Devuelve true si le dio.
function G:HurtHero(dmg, sx, sy)
	local h = self.hero
	if h.invuln > 0 or self.over then return false end
	if h.armor > 0 and self.rng(100) <= h.armor then
		h.invuln = 0.4
		self:emit("block")
		return false
	end
	h.hp = h.hp - dmg
	h.invuln = E.HERO.invuln + (h.has.secondWind and 0.5 or 0)
	if h.has.bloodMana then h.mana = min(h.maxMana, h.mana + 2) end
	if h.has.thorns then
		for _, e in ipairs(self.room.enemies) do
			if e.hp > 0 and (e.x - h.x) ^ 2 + (e.y - h.y) ^ 2 < 2.6 then self:Damage(e, 1) end
		end
	end
	local dx, dy = h.x - sx, h.y - sy
	local d = sqrt(dx * dx + dy * dy)
	if d < 0.01 then dx, dy, d = -h.fx, -h.fy, 1 end
	h.knock, h.kx, h.ky = E.HERO.pushTime, dx / d * E.HERO.push, dy / d * E.HERO.push
	h.swing = 0
	self:emit("hurt")
	if h.hp <= 0 and h.has.phoenix then
		h.has.phoenix = h.has.phoenix > 1 and h.has.phoenix - 1 or nil
		h.hp, h.invuln = min(h.maxHp, 4), 2
		self:emit("phoenix")
	elseif h.hp <= 0 then
		h.hp, h.dead, h.knock = 0, true, 0
		local up = false
		for _, o in ipairs(self.heroes) do up = up or not o.dead end
		if up then
			self:emit("down", h.idx)
		else
			self.over = true
			self:emit("dead")
		end
	end
	return true
end

-- Enemigos ------------------------------------------------------------------------------------

function G:Mob(kind, x, y)
	local M, d = E.MOBS[kind], self.depth
	local hp = M.hp + floor((d - 1) / 3)
	if M.boss then hp = M.hp + 2 * ((d - 1) % 3) + (d > 15 and floor(M.hp * 0.5 + (d - 16) * 2) or 0) end
	local e = {
		kind = kind, x = x, y = y, half = M.half, hp = hp, maxHp = hp, fly = M.fly, heavy = M.heavy, boss = M.boss,
		speed = M.speed * min(1.5, 1 + 0.04 * (d - 1)) * (self.hero.has.slow and 0.85 or 1),
		stun = 0, kx = 0, ky = 0, t = 0, cd = 1 + self.rng(10) / 10, dx = 0, dy = 0, summon = 3, state = "walk",
	}
	table.insert(self.room.enemies, e)
	return e
end

function G:MakeElite(e, affix)
	e.elite = affix
	if affix == "fast" then e.speed = e.speed * 1.4
	elseif affix == "armored" then e.maxHp, e.hp, e.heavy = e.maxHp * 2, e.hp * 2, true end
end

-- Una baldosa libre lejos del héroe
function G:FreeSpot(minDist)
	local h = self.hero
	for _ = 1, 80 do
		local tx, ty = self.rng(E.W - 2) + 1, self.rng(E.H - 2) + 1
		local x, y = tx - 0.5, ty - 0.5
		if self:Tile(tx, ty) == "." and (x - h.x) ^ 2 + (y - h.y) ^ 2 >= minDist * minDist then return x, y end
	end
end

-- Enemigos de una sala según el bioma y un presupuesto que crece con el piso.
function G:Populate()
	local r, biome = self.room, self:Biome()
	if r.kind == "boss" then
		local b = biome.boss == "random" and E.BOSSES[self.rng(#E.BOSSES)] or biome.boss
		if b == "dancer" then
			self:Mob("dancer", 5.5, 4.5)
			self:Mob("dancer", 9.5, 6.5).variant = 2
		else
			self:Mob(b, 7.5, 5.5)
		end
		self:emit("boss", E.MOBS[b].name)
		return
	end
	local budget = min(12, 2 + self.depth + self.rng(3) - 1)
	local eliteChance = min(35, 5 + 3 * self.depth)
	if r.challenge then
		budget, eliteChance = floor(budget * 1.6), eliteChance + 15
		self:emit("challenge")
	end
	for _ = 1, 40 do
		if budget <= 0 then break end
		local k = biome.mobs[self.rng(#biome.mobs)]
		if E.MOBS[k].cost <= budget then
			local x, y = self:FreeSpot(3.5)
			if x then
				local e = self:Mob(k, x, y)
				if self.depth >= 2 and self.rng(100) <= eliteChance then self:MakeElite(e, E.AFFIXES[self.rng(#E.AFFIXES)]) end
			end
			budget = budget - E.MOBS[k].cost
		end
	end
end

function G:Enter(dir)
	local d = E.DIRS[dir]
	local next = self.rooms[key(self.room.x + d.dx, self.room.y + d.dy)]
	if not next then return end
	self.room = next
	self.shots, self.marks = {}, {}
	self.arrows, self.bombs = {}, {}
	if not next.furnished then self:Furnish(next) end
	local o = E.DIRS[d.opp]
	self:PlaceTeam(o.ex, o.ey, d.dy ~= 0 and 1 or 0, d.dx ~= 0 and 1 or 0)
	next.visited = true
	if not next.cleared and #next.enemies == 0 then
		self:Populate()
		self:emit("locked")
	end
	self:emit("room", dir)
end

local function toward(e, h)
	local dx, dy = h.x - e.x, h.y - e.y
	local d = sqrt(dx * dx + dy * dy)
	if d < 0.01 then return 0, 0, 0 end
	return dx / d, dy / d, d
end

function G:Shoot(e, ux, uy, speed, tint)
	self.shots[#self.shots + 1] = { x = e.x, y = e.y, vx = ux * speed, vy = uy * speed, half = 0.15, dmg = 1, tint = tint }
	self:emit("shot")
end

-- Marca en el suelo que estalla al acabar su tiempo (lluvia de estrellas, explosiones)
function G:Mark(x, y, r, t, dmg)
	self.marks[#self.marks + 1] = { x = x, y = y, r = r, t = t, total = t, dmg = dmg }
end

local function rotate(ux, uy, a) return ux * cos(a) - uy * sin(a), ux * sin(a) + uy * cos(a) end

-- Embestida: apunta, carga en línea recta hasta chocar y queda aturdido.
function G:Charge(e, dt, ux, uy, d, dash)
	if e.state == "walk" then
		self:Move(e, ux * e.speed * 0.6 * dt, uy * e.speed * 0.6 * dt)
		e.cd = e.cd - dt
		local h = self.hero
		if e.cd <= 0 and d < 8 and (abs(h.x - e.x) < 0.6 or abs(h.y - e.y) < 0.6) then
			e.state, e.t = "aim", 0
			if abs(h.x - e.x) < 0.6 then e.dx, e.dy = 0, h.y > e.y and 1 or -1 else e.dx, e.dy = h.x > e.x and 1 or -1, 0 end
		end
	elseif e.state == "aim" then
		e.tele = true
		if e.t >= 0.5 then e.state, e.t, e.tele = "dash", 0, false end
	elseif e.state == "dash" then
		if self:Move(e, e.dx * dash * dt, e.dy * dash * dt) or e.t > 2 then
			e.state, e.t = "dizzy", 0
			self:emit("crash", e)
		end
	elseif e.state == "dizzy" then
		if e.t >= 1.0 then
			e.state, e.t, e.cd = "walk", 0, 1.2
			return true -- terminó una carga
		end
	end
end

function G:Think(e, dt)
	local h, M = self.hero, E.MOBS[e.kind]
	e.t = e.t + dt
	e.tele = false
	local ai = M.ai
	local ux, uy, d = toward(e, h)
	local half = e.hp <= e.maxHp / 2
	if ai == "chase" then
		self:Move(e, ux * e.speed * dt, uy * e.speed * dt)
	elseif ai == "stalk" then
		-- avanza 1 s y se detiene medio segundo
		if e.t % 1.5 < 1.0 then self:Move(e, ux * e.speed * dt, uy * e.speed * dt) end
	elseif ai == "flutter" then
		-- cada medio segundo elige un rumbo cerca del héroe; rebota en los muros
		e.cd = e.cd - dt
		if e.cd <= 0 or (e.dx == 0 and e.dy == 0) then
			e.cd = 0.5
			e.dx, e.dy = rotate(ux, uy, (self.rng(181) - 91) * pi / 180)
		end
		if self:Move(e, e.dx * e.speed * dt, e.dy * e.speed * dt) then e.cd = 0 end
	elseif ai == "ghost" then
		-- cada 3 s se desvanece 1 s: ni le pegas ni te pega
		e.faded = e.t % 3 >= 2
		self:Move(e, ux * e.speed * dt, uy * e.speed * dt)
	elseif ai == "charge" then
		self:Charge(e, dt, ux, uy, d, M.dash)
	elseif ai == "explode" then
		if e.state == "walk" then
			self:Move(e, ux * e.speed * dt, uy * e.speed * dt)
			if d < 1.3 then e.state, e.t = "fuse", 0 end
		else
			e.tele = true
			if e.t >= 0.7 then
				e.hp, e.exploded = 0, true
				if d < 1.6 then self:HurtHero(M.dmg, e.x, e.y) end
				self:emit("boom", e.x, e.y)
			end
		end
	elseif ai == "shoot" then
		-- guarda distancia y dispara cada 2,2 s, avisando antes
		local step = e.speed * dt
		if d < 3.5 then self:Move(e, -ux * step, -uy * step) elseif d > 6 then self:Move(e, ux * step, uy * step) end
		e.cd = e.cd - dt
		if e.cd <= 0.4 then e.tele = true end
		if e.cd <= 0 then
			e.cd = 2.2
			self:Shoot(e, ux, uy, E.SHOT_SPEED, "arrow")
		end
	elseif ai == "blink" then
		-- cada 3 s aparece en otro lado y lanza tres orbes en abanico
		e.cd = e.cd - dt
		if e.cd <= 0.5 then e.tele = true end
		if e.cd <= 0 then
			e.cd = 3
			for _, a in ipairs({ -0.26, 0, 0.26 }) do
				local vx, vy = rotate(ux, uy, a)
				self:Shoot(e, vx, vy, 5, "arcane")
			end
			local x, y = self:FreeSpot(3)
			if x then e.x, e.y = x, y; self:emit("blink", e) end
		end
	elseif ai == "boss_slime" then
		self:Move(e, ux * e.speed * (half and 1.4 or 1) * dt, uy * e.speed * (half and 1.4 or 1) * dt)
		e.summon = e.summon - dt
		if e.summon <= 0 and #self.room.enemies < 5 then
			e.summon = 4
			local x, y = self:FreeSpot(2.5)
			if x then self:Mob("slime", x, y); self:emit("summon") end
		end
	elseif ai == "boss_charge" then
		if self:Charge(e, dt, ux, uy, d, M.dash) then
			if half then e.cd = 0.2 end -- con media vida, cargas seguidas
			if #self.room.enemies < 3 then
				local x, y = self:FreeSpot(3)
				if x then self:Mob("hound", x, y); self:emit("summon") end
			end
		end
	elseif ai == "boss_spiral" then
		-- gira disparando 2 s de cada 4; cada 6 s cambia de sitio
		e.cd = e.cd - dt
		e.summon = e.summon - dt
		if e.t % 4 < 2 and e.cd <= 0 then
			e.cd = 0.22
			e.angle = (e.angle or 0) + 0.5
			local vx, vy = cos(e.angle), sin(e.angle)
			self:Shoot(e, vx, vy, 4.5, "arcane")
			if half then self:Shoot(e, -vx, -vy, 4.5, "arcane") end
		end
		e.tele = e.t % 4 >= 3.6
		if e.summon <= 0 then
			e.summon = 6
			local spots = { { 4.5, 3.5 }, { 10.5, 3.5 }, { 4.5, 7.5 }, { 10.5, 7.5 }, { 7.5, 5.5 } }
			local s = spots[self.rng(#spots)]
			e.x, e.y = s[1], s[2]
			self:emit("blink", e)
		end
	elseif ai == "boss_dance" then
		-- dos bailarines: uno persigue, el otro dispara; si cae uno, el otro se enfurece
		local alone = #self.room.enemies == 1
		local speed = e.speed * (alone and 1.5 or 1)
		if e.variant == 2 then
			if d < 4 then self:Move(e, -ux * speed * dt, -uy * speed * dt) else self:Move(e, uy * speed * dt, -ux * speed * dt) end
			e.cd = e.cd - dt
			if e.cd <= 0.4 then e.tele = true end
			if e.cd <= 0 then
				e.cd = alone and 1.2 or 2
				self:Shoot(e, ux, uy, E.SHOT_SPEED, "arcane")
			end
		else
			self:Move(e, ux * speed * dt, uy * speed * dt)
		end
	elseif ai == "boss_stars" then
		-- lluvia de estrellas: tres marcas (una donde estás) que estallan tras avisar
		e.cd = e.cd - dt
		e.summon = e.summon - dt
		if e.cd <= 0 then
			e.cd = half and 1.8 or 2.5
			self:Mark(h.x, h.y, 1.1, 0.9, M.dmg)
			for _ = 1, 2 do
				local x, y = self:FreeSpot(0)
				if x then self:Mark(x, y, 1.1, 0.9, M.dmg) end
			end
			self:emit("stars")
		end
		if e.summon <= 0 then
			e.summon = 5
			local x, y = self:FreeSpot(3)
			if x then e.x, e.y = x, y; self:emit("blink", e) end
			if #self.room.enemies < 4 then
				local wx, wy = self:FreeSpot(3)
				if wx then self:Mob("wisp", wx, wy); self:emit("summon") end
			end
		end
	end
end

-- El paso ------------------------------------------------------------------------------------

-- Graba las teclas de cada paso como tramos [máscara, cuántos pasos]; Choose graba { "c", n }.
-- Teclas de un paso en un número (repeticiones y equipo) y de vuelta
function E.Mask(input)
	return (input.up and 1 or 0) + (input.down and 2 or 0) + (input.left and 4 or 0) + (input.right and 8 or 0)
		+ (input.attack and 16 or 0) + (input.active and 32 or 0) + (input.bomb and 64 or 0)
end
function E.Unmask(m)
	return {
		up = m % 2 >= 1, down = m % 4 >= 2, left = m % 8 >= 4, right = m % 16 >= 8,
		attack = m % 32 >= 16, active = m % 64 >= 32, bomb = m >= 64,
	}
end

function G:Record(input)
	local m = E.Mask(input)
	local r = self.rec
	local last = r[#r]
	if last and last[1] == m then last[2] = last[2] + 1 else r[#r + 1] = { m, 1 } end
end

-- input = { up, down, left, right, attack, active, bomb, choose } (los de un toque: solo en este paso).
-- En equipo, input es una lista con uno por héroe (en el orden de g.heroes).
local NOINPUT = {}
function G:Step(input)
	local inputs = input[1] and input or { input }
	if self.rec and not self.over then self:Record(inputs[1]) end -- repetición (Cripta del Día)
	if self.over then return end
	if self.choice then -- eligiendo mejora: todo espera; en equipo elige el dueño con su tecla
		local inp = inputs[self.choiceFor or 1]
		if inp and inp.choose then self:Choose(inp.choose) end
		return
	end
	local dt, room = E.DT, self.room
	self.time = self.time + dt
	local me = self.heroes[self.me or 1]

	for i, h in ipairs(self.heroes) do
		if not h.dead then
			self.hero = h
			if self:HeroStep(h, inputs[i] or NOINPUT, dt) then self.hero = me; return end -- cambió de sala o de piso
		end
	end

	-- proyectiles: los frenan muros, pilares y puertas
	local shots = {}
	for _, s in ipairs(self.shots) do
		s.x, s.y = s.x + s.vx * dt, s.y + s.vy * dt
		for _, h in ipairs(self.heroes) do
			if not s.dead and not h.dead and E.Overlap(h.x, h.y, h.half, h.half, s.x, s.y, s.half, s.half) then
				self.hero = h
				if self:HurtHero(s.dmg, s.x - s.vx, s.y - s.vy) then s.dead = true end
			end
		end
		if not s.dead and not self:Blocked(s.x, s.y, s.half) then shots[#shots + 1] = s end
	end
	self.shots = shots

	-- marcas en el suelo
	local marks = {}
	for _, m in ipairs(self.marks) do
		m.t = m.t - dt
		if m.t <= 0 then
			for _, h in ipairs(self.heroes) do
				if not h.dead and (h.x - m.x) ^ 2 + (h.y - m.y) ^ 2 < m.r * m.r then self.hero = h; self:HurtHero(m.dmg, m.x, m.y) end
			end
			self:emit("boom", m.x, m.y)
		else
			marks[#marks + 1] = m
		end
	end
	self.marks = marks
	self:StepLoot(dt)

	-- enemigos: cada uno va por el héroe vivo más cercano
	local alive = {}
	for _, e in ipairs(room.enemies) do
		self.hero = self:Nearest(e)
		if e.hp > 0 and not self.over then
			if e.stun > 0 then
				e.stun = e.stun - dt
				self:Move(e, e.kx * dt, e.ky * dt)
			else
				self:Think(e, dt)
			end
		end
		if e.hp <= 0 then
			self.kills = self.kills + 1
			self:emit("kill", e)
			local M = E.MOBS[e.kind]
			if M.split and not e.exploded then
				for _, o in ipairs({ -0.3, 0.3 }) do
					local s = self:Mob(M.split, e.x + o, e.y)
					alive[#alive + 1] = table.remove(room.enemies)
					s.stun, s.kx, s.ky = 0.2, o * 20, 0
				end
			end
			if e.elite == "explosive" then self:Mark(e.x, e.y, 1.4, 0.6, 1) end
			self:OnKill(e)
		else
			for _, h in ipairs(self.heroes) do
				if not h.dead and not e.faded and E.Overlap(h.x, h.y, h.half, h.half, e.x, e.y, e.half, e.half) then
					self.hero = h
					if self:HurtHero(E.MOBS[e.kind].dmg, e.x, e.y) and e.elite == "vampiric" then
						e.hp = min(e.maxHp, e.hp + 2)
					end
				end
			end
			alive[#alive + 1] = e
		end
	end
	room.enemies = alive

	-- sala limpia: se abren las puertas; en la del jefe aparece la escalera
	if not room.cleared and #alive == 0 and not self.over then
		room.cleared = true
		self.shots = {}
		self:emit("clear")
		if room.kind == "boss" then
			room.tiles[6][8] = ">"
			self:emit("stairs")
		end
		self:OnClear(room)
	end

	for _, h in ipairs(self.heroes) do
		if not h.dead then self.hero = h; self:Collect(dt) end
	end
	self.hero = me
end

-- El héroe vivo más cercano a e (los enemigos lo persiguen)
function G:Nearest(e)
	local best, bd
	for _, h in ipairs(self.heroes) do
		if not h.dead then
			local d = (h.x - e.x) ^ 2 + (h.y - e.y) ^ 2
			if not bd or d < bd then best, bd = h, d end
		end
	end
	return best or self.heroes[1]
end

-- Lo de un héroe en un paso. Devuelve true si cambió de sala o de piso.
function G:HeroStep(h, input, dt)
	local room = self.room
	h.invuln = max(0, h.invuln - dt)
	h.cooldown = max(0, h.cooldown - dt)
	h.moving = false
	if h.knock > 0 then
		h.knock = h.knock - dt
		self:Move(h, h.kx * dt, h.ky * dt)
	else
		local ix = (input.right and 1 or 0) - (input.left and 1 or 0)
		local iy = (input.down and 1 or 0) - (input.up and 1 or 0)
		if ix ~= 0 or iy ~= 0 then
			-- en diagonal sigue mirando a donde miraba si es uno de los dos lados
			if ix ~= 0 and iy ~= 0 then
				if h.fx ~= ix and h.fy ~= iy then h.fx, h.fy = ix, 0 end
			elseif ix ~= 0 then h.fx, h.fy = ix, 0
			else h.fx, h.fy = 0, iy end
			local n = (ix ~= 0 and iy ~= 0) and (1 / sqrt(2)) or 1
			if h.swing <= 0 then
				self:Move(h, ix * n * h.speed * dt, iy * n * h.speed * dt)
				h.moving = true
				h.walk = h.walk + dt
			end
		end
	end
	if input.attack and h.cooldown <= 0 and h.knock <= 0 then
		h.swing, h.cooldown, h.hit = E.SWORD.time, h.cd, {}
		self:emit("swing")
		if h.has.beam and h.hp >= h.maxHp then self:Arrow(h.fx, h.fy, h.dmg, "beam") end
	end
	h.swing = max(0, h.swing - dt)
	self:UseItems(input)

	-- salir por una puerta abierta, bajar la escalera, o pisar un peligro
	local tx, ty = floor(h.x) + 1, floor(h.y) + 1
	local c = self:Tile(tx, ty)
	if c == "D" and room.cleared then
		for dir, d in pairs(E.DIRS) do
			if room.doors[dir] and tx == d.tx and ty == d.ty then self:Enter(dir); return true end
		end
	elseif c == ">" then
		self:NextFloor()
		return true
	elseif c == "^" and self:SpikesUp() then
		self:HurtHero(1, h.x - h.fx * 0.5, h.y - h.fy * 0.5)
	elseif c == "*" and self:RuneState() == "burn" then
		self:HurtHero(1, tx - 0.5, ty - 0.5)
	end

	-- espada contra enemigos y contra proyectiles (se pueden desviar)
	local sx, sy, sw, sh = self:SwordBox()
	if sx then
		for _, e in ipairs(room.enemies) do
			e.faded = e.kind == "ghost" and e.t % 3 >= 2
			if not h.hit[e] and not e.faded and E.Overlap(sx, sy, sw, sh, e.x, e.y, e.half, e.half) then
				h.hit[e] = true
				self:Damage(e, h.dmg)
				local push = e.heavy and 0.25 or 1
				if e.state ~= "dash" then
					e.stun, e.kx, e.ky = h.has.frost and 0.6 or e.heavy and 0.1 or 0.25, h.fx * E.SWORD.push * push, h.fy * E.SWORD.push * push
				end
			end
		end
		for _, s in ipairs(self.shots) do
			if E.Overlap(sx, sy, sw, sh, s.x, s.y, s.half, s.half) then s.dead = true; self:emit("deflect") end
		end
	end
end
