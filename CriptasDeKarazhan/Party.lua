-- Fase 7: expedición en equipo (2 a 5 del mismo grupo), solo con mensajes de addon al grupo.
-- WoW deja ~1 mensaje por segundo por prefijo, así que no hay combate compartido en tiempo real:
-- todos bajan por la MISMA cripta (misma semilla), cada uno en su partida, y se cuentan cómo van
-- cada 2 s. Los compañeros que están en tu misma sala se ven como espectros; el puntaje es de todos.
--   L                          alguien abre una sala de equipo
--   J raza clase               me sumo (al que abrió)
--   X                          me voy
--   G semilla a:raza:clase,... empieza
--   U piso sx sy x y vida max muertes caído   cómo voy (x, y en décimas de baldosa)

local _, ns = ...
ns = ns or {}
local E = ns.Engine
local P = {}
ns.Party = P

P.PREFIX = "CriptasEQ"
P.MAX = 5
P.EVERY = 2 -- segundos entre mensajes (el límite de WoW recarga 1 por segundo)

local function short(name) return name and (Ambiguate and Ambiguate(name, "none") or name:match("^[^-]+")) or name end
function P.Me() return short(UnitName and UnitName("player") or "yo") end

local function channel()
	if IsInRaid and IsInRaid() then return "RAID" end
	if IsInGroup and IsInGroup() then return "PARTY" end
end
function P.Send(msg)
	local kind = channel()
	if kind and C_ChatInfo and C_ChatInfo.SendAddonMessage then C_ChatInfo.SendAddonMessage(P.PREFIX, msg, kind) end
end

local function changed() if ns.UI and ns.UI.RefreshParty then ns.UI.RefreshParty() end end
local function valid(race, class) return ns.Meta.RACE[race] and ns.Meta.CLASS[class] end

P.lobby, P.invite, P.joined, P.session = nil, nil, nil, nil

-- La expedición: members = { {name, race, class}, ... }; mates[nombre] = cómo va cada otro
function P.Session(seed, members)
	local s = { seed = seed, members = members, mates = {}, wait = 0 }
	for _, m in ipairs(members) do
		if m.name ~= P.Me() then s.mates[m.name] = { race = m.race, class = m.class, depth = 1, hp = 1, maxHp = 1, kills = 0 } end
	end
	return s
end

-- La partida de cada uno: con la raza y clase con que se sumó, sin desbloqueos (parejo para todos)
function P.Game(s, race, class)
	for _, m in ipairs(s.members) do
		if m.name == P.Me() then race, class = m.race, m.class end
	end
	local g = E.New(s.seed, { race = race, class = class, unlocks = {} })
	g.team = s
	s.game = g
	return g
end

function P.Line(g)
	local h = g.hero
	return ("U %d %d %d %d %d %d %d %d %d"):format(g.depth, g.room.x, g.room.y, math.floor(h.x * 10), math.floor(h.y * 10),
		h.hp, h.maxHp, g.kills, g.over and 1 or 0)
end

-- Cada tanto (y apenas pasa algo importante, sin pasarse del ritmo) cuento cómo voy
function P.Update(dt)
	local s = P.session
	if not s or not s.game or s.sentOver then return end
	s.wait = s.wait - dt
	local g = s.game
	local urgent = g.depth ~= s.lastDepth or g.over
	if s.wait <= 0 or (urgent and s.wait <= P.EVERY - 1) then
		P.Send(P.Line(g))
		s.wait, s.lastDepth, s.sentOver = P.EVERY, g.depth, g.over
	end
end

function P.Receive(s, sender, text)
	local m = s.mates[sender]
	if not m then return end
	local d, sx, sy, x, y, hp, mx, k, over = text:match("^U (%d+) (%-?%d+) (%-?%d+) (%d+) (%d+) (%-?%d+) (%d+) (%d+) ([01])$")
	if not d then return end
	m.depth, m.rx, m.ry, m.x, m.y = tonumber(d), tonumber(sx), tonumber(sy), tonumber(x) / 10, tonumber(y) / 10
	m.hp, m.maxHp, m.kills, m.over = math.max(0, tonumber(hp)), tonumber(mx), tonumber(k), over == "1"
	m.seen = true
	changed()
end

-- Puntaje del equipo: lo de todos sumado
function P.Score(s)
	local R = ns.Rank
	local total = s.game and R.Score(s.game) or 0
	for _, m in pairs(s.mates) do total = total + (m.depth - 1) * 100 + m.kills end
	return total
end

-- ¿Terminaron todos?
function P.AllOver(s)
	if not (s.game and s.game.over) then return false end
	for _, m in pairs(s.mates) do if not m.over then return false end end
	return true
end

-- Los compañeros que están en mi misma sala (para dibujarlos)
function P.Here(s)
	local out, g = {}, s.game
	if not g then return out end
	for name, m in pairs(s.mates) do
		if m.seen and not m.over and m.depth == g.depth and m.rx == g.room.x and m.ry == g.room.y then
			out[#out + 1] = { name = name, m = m }
		end
	end
	table.sort(out, function(a, b) return a.name < b.name end)
	return out
end

-- Sala de equipo ---------------------------------------------------------------------------------
function P.Open(race, class)
	if not channel() then return false end
	P.lobby = { list = { { name = P.Me(), race = race, class = class } } }
	P.invite, P.joined = nil, nil
	P.Send("L")
	changed()
	return true
end

function P.Join(race, class)
	if not P.invite then return end
	P.joined = P.invite
	P.Send(("J %s %s"):format(race, class))
	changed()
end

function P.Leave()
	if P.lobby or P.joined or P.session then P.Send("X") end
	P.lobby, P.joined, P.session = nil, nil, nil
	changed()
end

-- El que abrió la sala la empieza con quienes se sumaron
function P.Start(seed)
	local l = P.lobby
	if not l or #l.list < 2 then return nil end
	local parts = {}
	for i, m in ipairs(l.list) do parts[i] = ("%s:%s:%s"):format(m.name, m.race, m.class) end
	P.Send(("G %d %s"):format(seed, table.concat(parts, ",")))
	P.session = P.Session(seed, l.list)
	P.lobby = nil
	changed()
	return P.session
end

function P.OnMessage(prefix, text, kind, sender)
	if prefix ~= P.PREFIX or type(text) ~= "string" then return end
	sender = short(sender)
	if sender == P.Me() then return end
	local cmd = text:sub(1, 1)
	if cmd == "U" then
		if P.session then P.Receive(P.session, sender, text) end
	elseif cmd == "L" then
		if not P.session then P.invite, P.joined = sender, nil; changed() end
	elseif cmd == "J" and P.lobby then
		local race, class = text:match("^J (%a+) (%a+)$")
		if not valid(race, class) then return end
		for _, m in ipairs(P.lobby.list) do
			if m.name == sender then m.race, m.class = race, class; changed(); return end
		end
		if #P.lobby.list < P.MAX then P.lobby.list[#P.lobby.list + 1] = { name = sender, race = race, class = class } end
		changed()
	elseif cmd == "X" then
		if P.lobby then
			for i = #P.lobby.list, 2, -1 do
				if P.lobby.list[i].name == sender then table.remove(P.lobby.list, i) end
			end
		end
		if P.invite == sender then P.invite, P.joined = nil, nil end
		if P.session and P.session.mates[sender] then P.session.mates[sender].over = true end
		changed()
	elseif cmd == "G" and P.joined == sender and not P.session then
		local seed, rest = text:match("^G (%d+) (.+)$")
		local list, mine = {}, false
		for name, race, class in (rest or ""):gmatch("([^:,]+):(%a+):(%a+)") do
			if not valid(race, class) or #list >= P.MAX then return end
			list[#list + 1] = { name = name, race = race, class = class }
			mine = mine or name == P.Me()
		end
		if not mine or #list < 2 then return end
		P.session = P.Session(tonumber(seed), list)
		P.invite, P.joined = nil, nil
		if ns.UI and ns.UI.StartTeam then ns.UI.StartTeam(P.session) end
	end
end

if ns.Core then
	if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then C_ChatInfo.RegisterAddonMessagePrefix(P.PREFIX) end
	ns.Core.On("CHAT_MSG_ADDON", P.OnMessage)
	ns.Core.On("GROUP_ROSTER_UPDATE", function()
		if not channel() and (P.lobby or P.joined or P.invite) then P.lobby, P.joined, P.invite = nil, nil, nil; changed() end
	end)
	if C_Timer and C_Timer.NewTicker then C_Timer.NewTicker(0.5, function() P.Update(0.5) end) end
end
