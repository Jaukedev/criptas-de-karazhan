-- Fase 8: rankings sin nada externo. Cripta del Día y de la Semana (misma semilla para todos),
-- puntaje, repeticiones comprimidas que se vuelven a simular para comprobar el puntaje, y las
-- tablas del ranking (día, semana y hermandad por temporada). Lua puro: Net.lua hace los envíos.

local _, ns = ...
ns = ns or {}
local E = ns.Engine
local R = {}
ns.Rank = R
local floor = math.floor

R.MODES = { day = "Cripta del Día", week = "Cripta de la Semana" }
R.TOP = 10
R.MAX_STEPS = 60 * 60 * 90 -- 90 minutos de juego: más largo no se verifica

function R.Day(t) return floor(t / 86400) end
function R.Week(t) return floor((R.Day(t) + 3) / 7) end -- semanas de lunes a domingo
function R.Period(mode, t) return mode == "week" and R.Week(t) or R.Day(t) end
function R.Season(t) return floor(R.Day(t) / 30) end -- temporadas de 30 días

-- Semilla igual para todos en el mismo período
function R.Seed(mode, period)
	local s = (period * 7919 + (mode == "week" and 104729 or 12345)) % 2147483000
	for _ = 1, 3 do s = (s * 16807 + 11) % 2147483000 end
	return s + 1
end

-- Partida justa: sin desbloqueos, con la raza y clase elegidas
function R.Options(race, class) return { race = race, class = class, unlocks = {} } end

function R.Score(g) return (g.depth - 1) * 100 + g.kills + (g.bossKills or 0) * 25 end

-- Repetición: tramos de teclas "máscara.pasos" y elecciones "cN", separados por ";" (en base 36)
local DIGITS = "0123456789abcdefghijklmnopqrstuvwxyz"
local function b36(n)
	if n == 0 then return "0" end
	local s = ""
	while n > 0 do
		local d = n % 36
		s = DIGITS:sub(d + 1, d + 1) .. s
		n = floor(n / 36)
	end
	return s
end

function R.Encode(rec)
	local out = {}
	for i, t in ipairs(rec) do
		out[i] = t[1] == "c" and ("c" .. t[2]) or (b36(t[1]) .. "." .. b36(t[2]))
	end
	return table.concat(out, ";")
end

function R.Decode(code)
	if type(code) ~= "string" or #code > 200000 then return nil end
	local rec = {}
	for tok in code:gmatch("[^;]+") do
		local c = tok:match("^c([123])$")
		if c then
			rec[#rec + 1] = { "c", tonumber(c) }
		else
			local m, n = tok:match("^(%w+)%.(%w+)$")
			m, n = m and tonumber(m, 36), n and tonumber(n, 36)
			if not m or not n or m > 127 or n < 1 then return nil end
			rec[#rec + 1] = { m, n }
		end
	end
	return rec
end

local function input(m)
	return {
		up = m % 2 >= 1, down = m % 4 >= 2, left = m % 8 >= 4, right = m % 16 >= 8,
		attack = m % 32 >= 16, active = m % 64 >= 32, bomb = m >= 64,
	}
end

-- Vuelve a jugar una repetición por partes (budget pasos por llamada, para no trabar el juego).
-- v:Run(budget) devuelve true al terminar; v.result = { score, depth, kills, over } o v.err
function R.Verifier(mode, period, race, class, code)
	local rec = R.Decode(code)
	local v = { tok = 1, left = 0, steps = 0 }
	if not rec or not ns.Meta.RACE[race] or not ns.Meta.CLASS[class] then
		v.err = "repetición inválida"
		v.Run = function() return true end
		return v
	end
	local g = E.New(R.Seed(mode, period), R.Options(race, class))
	function v:Run(budget)
		if self.err or self.result then return true end
		while budget > 0 do
			if self.left <= 0 then
				local t = rec[self.tok]
				if not t then break end
				self.tok = self.tok + 1
				if t[1] == "c" then
					g:Choose(t[2])
				else
					self.input, self.left = input(t[1]), t[2]
				end
			else
				local n = math.min(self.left, budget)
				for _ = 1, n do g:Step(self.input) end
				g.events = {}
				self.left, budget, self.steps = self.left - n, budget - n, self.steps + n
				if self.steps > R.MAX_STEPS then self.err = "demasiado larga"; return true end
			end
		end
		if self.left <= 0 and not rec[self.tok] then
			self.result = { score = R.Score(g), depth = g.depth, kills = g.kills, over = g.over }
			return true
		end
		return false
	end
	return v
end

-- Tablas del ranking en la tabla guardada ---------------------------------------------------------
-- db.rank.day / week = { period = N, list = { [nombre] = entrada } }
-- db.rank.guild = { season = N, list = { [nombre] = entrada } } (mejor piso de cada uno)
-- entrada = { score, depth, kills, race, class, verified = true|false|nil }

function R.Init(db, now)
	db.rank = db.rank or {}
	local rk = db.rank
	for _, mode in ipairs({ "day", "week" }) do
		local p = R.Period(mode, now)
		if not rk[mode] or rk[mode].period ~= p then rk[mode] = { period = p, list = {} } end
	end
	local s = R.Season(now)
	if not rk.guild or rk.guild.season ~= s then rk.guild = { season = s, list = {} } end
	rk.mine = rk.mine or {}
	return rk
end

-- Guarda una entrada si es mejor que la que había de esa persona
function R.Put(board, name, e)
	local old = board.list[name]
	if old and old.score > e.score then return false end
	if old and old.score == e.score and old.verified then return false end
	board.list[name] = e
	return true
end

-- Las mejores, ordenadas (las rechazadas al verificar no cuentan)
function R.Top(board, n)
	local out = {}
	for name, e in pairs(board.list) do
		if e.verified ~= false then out[#out + 1] = { name = name, e = e } end
	end
	table.sort(out, function(a, b)
		if a.e.score ~= b.e.score then return a.e.score > b.e.score end
		return a.name < b.name
	end)
	for i = #out, (n or R.TOP) + 1, -1 do out[i] = nil end
	return out
end

-- Al terminar una partida: guarda tu puntaje (y la repetición, si fue de la Cripta del Día/Semana)
function R.Submit(db, g, me, now)
	local rk = R.Init(db, now)
	local entry = { score = R.Score(g), depth = g.depth, kills = g.kills, race = g.race, class = g.class }
	local changed = {}
	if g.mode and g.period == rk[g.mode].period and g.rec then
		entry.verified = true -- la tuya la jugaste aquí
		if R.Put(rk[g.mode], me, entry) then
			rk.mine[g.mode] = { period = g.period, code = R.Encode(g.rec), entry = entry }
			changed[#changed + 1] = g.mode
		end
	end
	local best = { score = entry.score, depth = entry.depth, kills = entry.kills, race = entry.race, class = entry.class, verified = true }
	if R.Put(rk.guild, me, best) then changed[#changed + 1] = "guild" end
	return changed
end

-- Mensajes de una línea: "S modo período puntaje piso muertes raza clase"
function R.Line(mode, period, e)
	return ("S %s %d %d %d %d %s %s"):format(mode, period, e.score, e.depth, e.kills, e.race or "human", e.class or "warrior")
end

function R.Parse(text)
	local mode, period, score, depth, kills, race, class = text:match("^S (%a+) (%d+) (%d+) (%d+) (%d+) (%a+) (%a+)$")
	if not mode or (mode ~= "day" and mode ~= "week" and mode ~= "guild") then return nil end
	return mode, tonumber(period), { score = tonumber(score), depth = tonumber(depth), kills = tonumber(kills), race = race, class = class }
end
