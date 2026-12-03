-- El motor: pisos de salas conectadas, el héroe, la espada, los enemigos y el jefe. Lua puro,
-- sin nada de la API de WoW, con paso fijo (E.DT): así se prueba fuera del juego y la misma
-- semilla da la misma cripta.
--
-- Coordenadas en baldosas: una sala va de 0 a E.W en x y de 0 a E.H en y (y crece hacia abajo).
-- La baldosa (tx, ty) ocupa [tx-1, tx) × [ty-1, ty). Cada cosa tiene centro x, y y medio tamaño.
-- Baldosas: # muro · . suelo · P pilar (los voladores pasan) · D puerta · > escalera.

local _, ns = ...
ns = ns or {}
local E = {}
ns.Engine = E

E.W, E.H = 15, 11
E.DT = 1 / 60

E.HERO = { half = 0.35, speed = 5, hp = 6, invuln = 1.0, push = 10, pushTime = 0.15 }
E.SWORD = { time = 0.2, cooldown = 0.32, reach = 1.0, width = 1.1, dmg = 1, push = 12 }
E.HEART_CHANCE = 12 -- % de que un enemigo suelte un corazón

-- Enemigos. ai: chase (persigue) · flutter (revolotea) · stalk (acecha a tirones) · boss
E.MOBS = {
	slime = { name = "Limo de la cripta", half = 0.38, speed = 2.0, hp = 3, dmg = 1, ai = "chase", cost = 1, from = 1 },
	bat = { name = "Murciélago", half = 0.3, speed = 3.4, hp = 1, dmg = 1, ai = "flutter", cost = 1, fly = true, from = 1 },
	skel = { name = "Esqueleto", half = 0.36, speed = 2.7, hp = 4, dmg = 1, ai = "stalk", cost = 2, from = 2 },
	boss = { name = "Limo Arcano", half = 0.85, speed = 1.5, hp = 14, dmg = 2, ai = "boss", heavy = true },
}
local KINDS = { "slime", "bat", "skel" }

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

local floor, abs, sqrt, min, max = math.floor, math.abs, math.sqrt, math.min, math.max

-- Aleatorio con semilla (Park-Miller, como Asedio): r(n) da 1..n
function E.Rng(seed)
	local s = floor(seed or 1) % 2147483647
	if s <= 0 then s = s + 2147483646 end
	return function(n)
		s = (s * 16807) % 2147483647
		return s % n + 1
	end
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
		t[d.ty][d.tx] = "D"
	end
	return t
end

-- Un piso: árbol de salas que crece desde la entrada; el jefe en la más lejana.
function E.Floor(rng, depth)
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
	for _, r in ipairs(list) do
		r.kind = r.kind or "fight"
		r.layout = r.kind == "fight" and rng(#E.LAYOUTS) or 1
		r.tiles = E.BuildTiles(r)
	end
	return rooms, start
end

-- La partida ----------------------------------------------------------------------------------

local G = {}
G.__index = G

function E.New(seed)
	local g = setmetatable({ rng = E.Rng(seed), seed = seed, depth = 0, kills = 0, time = 0, over = false, events = {} }, G)
	g.hero = {
		hero = true, x = 7.5, y = 5.5, half = E.HERO.half, hp = E.HERO.hp, maxHp = E.HERO.hp,
		fx = 0, fy = 1, walk = 0, swing = 0, cooldown = 0, invuln = 0, knock = 0, kx = 0, ky = 0, hit = {},
	}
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

function G:NextFloor()
	self.depth = self.depth + 1
	self.rooms, self.room = E.Floor(self.rng, self.depth)
	local h = self.hero
	h.x, h.y, h.knock, h.swing = 7.5, 5.5, 0, 0
	if self.depth > 1 then h.hp = min(h.maxHp, h.hp + 2) end
	self:emit("floor", self.depth)
end

function G:Solid(tx, ty, who)
	local row = self.room.tiles[ty]
	local c = row and row[tx]
	if c == nil or c == "#" then return true end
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
	local cx, cy = h.x + h.fx * (h.half + S.reach / 2), h.y + h.fy * (h.half + S.reach / 2)
	if h.fx ~= 0 then return cx, cy, S.reach / 2, S.width / 2 end
	return cx, cy, S.width / 2, S.reach / 2
end

-- Enemigos ------------------------------------------------------------------------------------

function G:Mob(kind, x, y)
	local M, d = E.MOBS[kind], self.depth
	local hp = M.hp + floor((d - 1) / 2)
	if kind == "boss" then hp = M.hp + 4 * (d - 1) end
	local e = {
		kind = kind, x = x, y = y, half = M.half, hp = hp, maxHp = hp, fly = M.fly, heavy = M.heavy,
		speed = M.speed * min(1.5, 1 + 0.05 * (d - 1)),
		stun = 0, kx = 0, ky = 0, t = 0, dx = 0, dy = 0, summon = 3,
	}
	table.insert(self.room.enemies, e)
	return e
end

-- Una baldosa libre lejos del héroe
function G:FreeSpot(minDist)
	local h = self.hero
	for _ = 1, 80 do
		local tx, ty = self.rng(E.W - 2) + 1, self.rng(E.H - 2) + 1
		local x, y = tx - 0.5, ty - 0.5
		if self.room.tiles[ty][tx] == "." and (x - h.x) ^ 2 + (y - h.y) ^ 2 >= minDist * minDist then return x, y end
	end
end

-- Enemigos de una sala según un presupuesto que crece con el piso.
function G:Populate()
	local r = self.room
	if r.kind == "boss" then
		self:Mob("boss", 7.5, 5.5)
		return
	end
	local budget = 2 + self.depth + self.rng(3) - 1
	local pool = {}
	for _, k in ipairs(KINDS) do if E.MOBS[k].from <= self.depth then pool[#pool + 1] = k end end
	for _ = 1, 30 do
		if budget <= 0 then break end
		local k = pool[self.rng(#pool)]
		if E.MOBS[k].cost <= budget then
			local x, y = self:FreeSpot(3.5)
			if x then self:Mob(k, x, y) end
			budget = budget - E.MOBS[k].cost
		end
	end
end

function G:Enter(dir)
	local d = E.DIRS[dir]
	local next = self.rooms[key(self.room.x + d.dx, self.room.y + d.dy)]
	if not next then return end
	self.room = next
	local h = self.hero
	h.x, h.y, h.knock, h.swing = E.DIRS[d.opp].ex, E.DIRS[d.opp].ey, 0, 0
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
	if d < 0.01 then return 0, 0 end
	return dx / d, dy / d
end

function G:Think(e, dt)
	local h, M = self.hero, E.MOBS[e.kind]
	e.t = e.t + dt
	local ai = M.ai
	if ai == "chase" or ai == "boss" then
		local ux, uy = toward(e, h)
		local speed = e.speed
		if ai == "boss" then
			if e.hp <= e.maxHp / 2 then speed = speed * 1.4 end
			e.summon = e.summon - dt
			if e.summon <= 0 and #self.room.enemies < 5 then
				e.summon = 4
				local x, y = self:FreeSpot(2.5)
				if x then self:Mob("slime", x, y); self:emit("summon") end
			end
		end
		self:Move(e, ux * speed * dt, uy * speed * dt)
	elseif ai == "stalk" then
		-- avanza 1 s y se detiene medio segundo
		if e.t % 1.5 < 1.0 then
			local ux, uy = toward(e, h)
			self:Move(e, ux * e.speed * dt, uy * e.speed * dt)
		end
	elseif ai == "flutter" then
		-- cada medio segundo elige un rumbo cerca del héroe; rebota en los muros
		if e.t >= 0.5 or (e.dx == 0 and e.dy == 0) then
			e.t = 0
			local ux, uy = toward(e, h)
			local a = (self.rng(181) - 91) * math.pi / 180
			e.dx, e.dy = ux * math.cos(a) - uy * math.sin(a), ux * math.sin(a) + uy * math.cos(a)
		end
		if self:Move(e, e.dx * e.speed * dt, e.dy * e.speed * dt) then e.t = 0.5 end
	end
end

-- El paso ------------------------------------------------------------------------------------

-- input = { up, down, left, right, attack } (attack: se pulsó en este paso)
function G:Step(input)
	if self.over then return end
	local dt, h, H, room = E.DT, self.hero, E.HERO, self.room
	self.time = self.time + dt

	-- héroe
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
				self:Move(h, ix * n * H.speed * dt, iy * n * H.speed * dt)
				h.moving = true
				h.walk = h.walk + dt
			end
		end
	end
	if input.attack and h.cooldown <= 0 and h.knock <= 0 then
		h.swing, h.cooldown, h.hit = E.SWORD.time, E.SWORD.cooldown, {}
		self:emit("swing")
	end
	h.swing = max(0, h.swing - dt)

	-- salir por una puerta abierta o bajar la escalera
	local c = room.tiles[floor(h.y) + 1] and room.tiles[floor(h.y) + 1][floor(h.x) + 1]
	if c == "D" and room.cleared then
		for dir, d in pairs(E.DIRS) do
			if room.doors[dir] and floor(h.x) + 1 == d.tx and floor(h.y) + 1 == d.ty then self:Enter(dir); return end
		end
	elseif c == ">" then
		self:NextFloor()
		return
	end

	-- espada contra enemigos
	local sx, sy, sw, sh = self:SwordBox()
	for _, e in ipairs(room.enemies) do
		if sx and not h.hit[e] and E.Overlap(sx, sy, sw, sh, e.x, e.y, e.half, e.half) then
			h.hit[e] = true
			e.hp = e.hp - E.SWORD.dmg
			local push = e.heavy and 0.25 or 1
			e.stun, e.kx, e.ky = e.heavy and 0.1 or 0.25, h.fx * E.SWORD.push * push, h.fy * E.SWORD.push * push
			self:emit("hit", e)
		end
	end

	-- enemigos
	local alive = {}
	for _, e in ipairs(room.enemies) do
		if e.hp <= 0 then
			self.kills = self.kills + 1
			self:emit("kill", e)
			if e.kind == "boss" or self.rng(100) <= E.HEART_CHANCE then
				room.pickups[#room.pickups + 1] = { kind = "heart", x = e.x, y = e.y, half = 0.3 }
			end
		else
			if e.stun > 0 then
				e.stun = e.stun - dt
				self:Move(e, e.kx * dt, e.ky * dt)
			else
				self:Think(e, dt)
			end
			if h.invuln <= 0 and E.Overlap(h.x, h.y, h.half, h.half, e.x, e.y, e.half, e.half) then
				h.hp = h.hp - E.MOBS[e.kind].dmg
				h.invuln = H.invuln
				local ux, uy = toward(e, h)
				if ux == 0 and uy == 0 then ux, uy = -h.fx, -h.fy end
				h.knock, h.kx, h.ky = H.pushTime, ux * H.push, uy * H.push
				h.swing = 0
				self:emit("hurt")
				if h.hp <= 0 then
					h.hp = 0
					self.over = true
					self:emit("dead")
				end
			end
			alive[#alive + 1] = e
		end
	end
	room.enemies = alive

	-- sala limpia: se abren las puertas; en la del jefe aparece la escalera
	if not room.cleared and #alive == 0 then
		room.cleared = true
		self:emit("clear")
		if room.kind == "boss" then
			room.tiles[6][8] = ">"
			self:emit("stairs")
		end
	end

	-- recoger
	local keep = {}
	for _, p in ipairs(room.pickups) do
		if E.Overlap(h.x, h.y, h.half, h.half, p.x, p.y, p.half, p.half) and h.hp < h.maxHp then
			h.hp = min(h.maxHp, h.hp + 2)
			self:emit("pickup", p)
		else
			keep[#keep + 1] = p
		end
	end
	room.pickups = keep
end
