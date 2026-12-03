-- El motor: una sala, el héroe, la espada y los enemigos. Lua puro, sin nada de la API de
-- WoW, con paso fijo (E.DT): así se prueba fuera del juego y la misma semilla da lo mismo.
--
-- Coordenadas en baldosas: la sala va de 0 a E.W en x y de 0 a E.H en y (y crece hacia
-- abajo). La baldosa (tx, ty) ocupa [tx-1, tx) × [ty-1, ty). Cada cosa tiene centro x, y y
-- medio tamaño `half`.

local _, ns = ...
ns = ns or {}
local E = {}
ns.Engine = E

E.W, E.H = 15, 11
E.DT = 1 / 60

E.HERO = { half = 0.35, speed = 5, hp = 6, invuln = 1.0, push = 10, pushTime = 0.15 }
E.SWORD = { time = 0.2, cooldown = 0.32, reach = 1.0, width = 1.1, dmg = 1, push = 12 }
E.SLIME = { half = 0.38, speed = 2.0, hp = 3, dmg = 1, stun = 0.25 }

-- shortcut: una sola sala fija hasta la fase 2 (generador de mazmorra)
E.ROOM = {
	"###############",
	"#.............#",
	"#..#.......#..#",
	"#.............#",
	"#.............#",
	"#......#......#",
	"#.............#",
	"#.............#",
	"#..#.......#..#",
	"#.............#",
	"###############",
}

local floor, abs, sqrt = math.floor, math.abs, math.sqrt

-- Aleatorio con semilla (Park-Miller, como Asedio): r(n) da 1..n
function E.Rng(seed)
	local s = floor(seed or 1) % 2147483647
	if s <= 0 then s = s + 2147483646 end
	return function(n)
		s = (s * 16807) % 2147483647
		return s % n + 1
	end
end

local G = {}
G.__index = G

function E.New(seed, lines)
	local g = setmetatable({
		rng = E.Rng(seed), tiles = {}, enemies = {}, wave = 0, kills = 0, time = 0, over = false,
		events = {},
	}, G)
	for y, line in ipairs(lines or E.ROOM) do
		g.tiles[y] = {}
		for x = 1, #line do g.tiles[y][x] = line:sub(x, x) end
	end
	g.hero = {
		x = 7.5, y = 8.5, half = E.HERO.half, hp = E.HERO.hp, maxHp = E.HERO.hp,
		fx = 0, fy = 1, -- hacia dónde mira
		swing = 0, cooldown = 0, invuln = 0, knock = 0, kx = 0, ky = 0, hit = {},
	}
	g:NextWave()
	return g
end

function G:Solid(tx, ty)
	local row = self.tiles[ty]
	return not row or row[tx] == nil or row[tx] == "#"
end

-- ¿La caja con centro (x, y) toca alguna baldosa sólida?
function G:Blocked(x, y, half)
	for ty = floor(y - half) + 1, floor(y + half - 1e-6) + 1 do
		for tx = floor(x - half) + 1, floor(x + half - 1e-6) + 1 do
			if self:Solid(tx, ty) then return true end
		end
	end
	return false
end

-- Mueve por ejes separados para resbalar por las paredes; si choca, queda pegado a la pared.
function G:Move(e, dx, dy)
	local hitWall = false
	if dx ~= 0 then
		local nx = e.x + dx
		if self:Blocked(nx, e.y, e.half) then
			hitWall = true
			if dx > 0 then nx = floor(nx + e.half) - e.half - 1e-4 else nx = floor(nx - e.half) + 1 + e.half + 1e-4 end
			if self:Blocked(nx, e.y, e.half) then nx = e.x end
		end
		e.x = nx
	end
	if dy ~= 0 then
		local ny = e.y + dy
		if self:Blocked(e.x, ny, e.half) then
			hitWall = true
			if dy > 0 then ny = floor(ny + e.half) - e.half - 1e-4 else ny = floor(ny - e.half) + 1 + e.half + 1e-4 end
			if self:Blocked(e.x, ny, e.half) then ny = e.y end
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

function G:emit(name, ...) self.events[#self.events + 1] = { name, ... } end

-- Una oleada nueva lejos del héroe. shortcut: oleadas en una sala fija hasta la fase 2.
function G:NextWave()
	self.wave = self.wave + 1
	local h = self.hero
	for _ = 1, self.wave + 1 do
		for _ = 1, 60 do
			local tx, ty = self.rng(E.W), self.rng(E.H)
			local x, y = tx - 0.5, ty - 0.5
			if not self:Solid(tx, ty) and (x - h.x) ^ 2 + (y - h.y) ^ 2 >= 16 then
				self.enemies[#self.enemies + 1] = {
					kind = "slime", x = x, y = y, half = E.SLIME.half, hp = E.SLIME.hp, maxHp = E.SLIME.hp,
					stun = 0, kx = 0, ky = 0,
				}
				break
			end
		end
	end
	self:emit("wave", self.wave)
end

-- input = { up, down, left, right, attack } (attack: se pulsó en este paso)
function G:Step(input)
	if self.over then return end
	local dt, h, H = E.DT, self.hero, E.HERO
	self.time = self.time + dt

	-- héroe
	h.invuln = math.max(0, h.invuln - dt)
	h.cooldown = math.max(0, h.cooldown - dt)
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
			if h.swing <= 0 then self:Move(h, ix * n * H.speed * dt, iy * n * H.speed * dt) end
		end
	end
	if input.attack and h.cooldown <= 0 and h.knock <= 0 then
		h.swing, h.cooldown, h.hit = E.SWORD.time, E.SWORD.cooldown, {}
		self:emit("swing")
	end
	h.swing = math.max(0, h.swing - dt)

	-- espada contra enemigos
	local sx, sy, sw, sh = self:SwordBox()
	for _, e in ipairs(self.enemies) do
		if sx and not h.hit[e] and E.Overlap(sx, sy, sw, sh, e.x, e.y, e.half, e.half) then
			h.hit[e] = true
			e.hp = e.hp - E.SWORD.dmg
			e.stun, e.kx, e.ky = E.SLIME.stun, h.fx * E.SWORD.push, h.fy * E.SWORD.push
			self:emit("hit", e)
		end
	end

	-- enemigos
	local alive = {}
	for _, e in ipairs(self.enemies) do
		if e.hp <= 0 then
			self.kills = self.kills + 1
			self:emit("kill", e)
		else
			if e.stun > 0 then
				e.stun = e.stun - dt
				self:Move(e, e.kx * dt, e.ky * dt)
			else
				local dx, dy = h.x - e.x, h.y - e.y
				local d = sqrt(dx * dx + dy * dy)
				if d > 0.01 then self:Move(e, dx / d * E.SLIME.speed * dt, dy / d * E.SLIME.speed * dt) end
			end
			if h.invuln <= 0 and E.Overlap(h.x, h.y, h.half, h.half, e.x, e.y, e.half, e.half) then
				h.hp = h.hp - E.SLIME.dmg
				h.invuln = H.invuln
				local dx, dy = h.x - e.x, h.y - e.y
				local d = sqrt(dx * dx + dy * dy)
				if d < 0.01 then dx, dy, d = -h.fx, -h.fy, 1 end
				h.knock, h.kx, h.ky = H.pushTime, dx / d * H.push, dy / d * H.push
				h.swing = 0
				self:emit("hurt")
				if h.hp <= 0 then
					self.over = true
					self:emit("dead")
				end
			end
			alive[#alive + 1] = e
		end
	end
	self.enemies = alive
	if #alive == 0 and not self.over then self:NextWave() end
end

-- Lo que pasó desde la última vez (para sonidos y destellos)
function G:Events()
	local ev = self.events
	self.events = {}
	return ev
end
