-- Rankings en línea, solo con mensajes de addon (nada de servidores externos ni ranking mundial).
--
-- Canal oculto del reino (como la fila de Asedio) y la hermandad:
--   H                       hola: los demás responden por susurro con sus puntajes
--   S modo período ...      un puntaje (modo: day, week; guild solo por la hermandad)
--   R modo período          pide la repetición de alguien (susurro)
--   P modo período i n txt  un pedazo de la repetición (susurro)
-- Los puntajes de otros se aceptan "sin verificar" y se vuelven a simular con su repetición:
-- si no da lo mismo, quedan fuera del ranking.

local _, ns = ...
ns = ns or {}
local C, R = ns.Core, ns.Rank
local N = {}
ns.Net = N

N.PREFIX = "CriptasKZ"
N.CHANNEL = "CriptasKarazhan"
N.CHUNK = 220
N.STEPS_PER_TICK = 600

local function now() return GetServerTime and GetServerTime() or time() end
local function me() return UnitName and UnitName("player") or "yo" end
local function short(name) return name and name:match("^[^-]+") or name end

local function send(msg, kind, target)
	if C_ChatInfo and C_ChatInfo.SendAddonMessage then C_ChatInfo.SendAddonMessage(N.PREFIX, msg, kind, target) end
end
local function channelId()
	local id = GetChannelName and GetChannelName(N.CHANNEL)
	return id and id > 0 and id or nil
end
local function realmOn() return ns.db and ns.db.opts and ns.db.opts.realm end
local function broadcast(msg, guildOnly)
	local id = not guildOnly and realmOn() and channelId()
	if id then send(msg, "CHANNEL", id) end
	if IsInGuild and IsInGuild() then send(msg, "GUILD") end
end

local function hideChannel()
	for i = 1, (NUM_CHAT_WINDOWS or 1) do
		local f = _G["ChatFrame" .. i]
		if f and ChatFrame_RemoveChannel then ChatFrame_RemoveChannel(f, N.CHANNEL) end
	end
end

function N.Join()
	if not realmOn() or not JoinTemporaryChannel then return end
	JoinTemporaryChannel(N.CHANNEL)
	hideChannel()
	if C_Timer then C_Timer.After(2, function() hideChannel(); N.Hello() end) end
end

function N.Hello() broadcast("H") end

-- Tus puntajes a los demás (todo lo que cambió al terminar una partida)
function N.Announce(changed)
	local rk = ns.db and ns.db.rank
	if not rk then return end
	for _, mode in ipairs(changed or {}) do
		if mode == "guild" then
			local e = rk.guild.list[me()]
			if e then broadcast(R.Line("guild", rk.guild.season, e), true) end
		elseif rk.mine[mode] then
			broadcast(R.Line(mode, rk.mine[mode].period, rk.mine[mode].entry))
		end
	end
end

local function sendMine(target, kind)
	local rk = ns.db.rank
	for _, mode in ipairs({ "day", "week" }) do
		local m = rk.mine[mode]
		if m and m.period == rk[mode].period then send(R.Line(mode, m.period, m.entry), "WHISPER", target) end
	end
	local e = rk.guild.list[me()]
	if e and kind == "GUILD" then send(R.Line("guild", rk.guild.season, e), "WHISPER", target) end
end

-- Repeticiones: mandar por pedazos (sin saturar) y verificar de a una
local function sendReplay(target, mode, period)
	local m = ns.db.rank.mine[mode]
	if not m or m.period ~= period or not m.code then return end
	local code = m.code
	local n = math.max(1, math.ceil(#code / N.CHUNK))
	for i = 1, n do
		local part = code:sub((i - 1) * N.CHUNK + 1, i * N.CHUNK)
		local msg = ("P %s %d %d %d %s"):format(mode, period, i, n, part)
		if C_Timer then C_Timer.After(i * 0.3, function() send(msg, "WHISPER", target) end) else send(msg, "WHISPER", target) end
	end
end

N.queue, N.incoming, N.asked = {}, {}, {}
N.current = nil

local function wantVerify(mode, name)
	local key = mode .. ":" .. name
	if N.asked[key] then return end
	local top = R.Top(ns.db.rank[mode])
	for _, row in ipairs(top) do
		if row.name == name and row.e.verified == nil then
			N.asked[key] = true
			N.queue[#N.queue + 1] = { mode = mode, name = name }
			return
		end
	end
end

local function nextRequest()
	if N.current or #N.queue == 0 then return end
	local q = table.remove(N.queue, 1)
	local board = ns.db.rank[q.mode]
	q.period, q.since = board.period, now()
	N.current = q
	send(("R %s %d"):format(q.mode, q.period), "WHISPER", q.name)
end

-- Llamado seguido (Tick): avanza la verificación en curso
function N.Tick()
	local q = N.current
	if not q then return nextRequest() end
	if q.verifier then
		if q.verifier:Run(N.STEPS_PER_TICK) then
			local v, e = q.verifier, ns.db.rank[q.mode].list[q.name]
			if e then
				local r = v.result
				e.verified = (r and r.over and r.score == e.score and r.depth == e.depth and r.kills == e.kills) and true or false
			end
			N.current = nil
			if ns.UI and ns.UI.RefreshRanking then ns.UI.RefreshRanking() end
		end
	elseif now() - q.since > 90 then
		N.current = nil -- no respondió: queda sin verificar
	end
end

function N.OnMessage(prefix, text, kind, sender)
	if prefix ~= N.PREFIX or type(text) ~= "string" or not ns.db or not ns.db.rank then return end
	sender = short(sender)
	if sender == me() then return end
	R.Init(ns.db, now())
	local cmd = text:sub(1, 1)
	if cmd == "H" then
		local last = N.asked["H:" .. sender]
		if last and now() - last < 60 then return end
		N.asked["H:" .. sender] = now()
		sendMine(sender, kind)
	elseif cmd == "S" then
		local mode, period, e = R.Parse(text)
		if not mode then return end
		if mode == "guild" then
			if kind ~= "WHISPER" and kind ~= "GUILD" then return end
			if period == ns.db.rank.guild.season then R.Put(ns.db.rank.guild, sender, e) end
		elseif period == ns.db.rank[mode].period and R.Put(ns.db.rank[mode], sender, e) then
			wantVerify(mode, sender)
		end
		if ns.UI and ns.UI.RefreshRanking then ns.UI.RefreshRanking() end
	elseif cmd == "R" then
		local mode, period = text:match("^R (%a+) (%d+)$")
		if mode == "day" or mode == "week" then sendReplay(sender, mode, tonumber(period)) end
	elseif cmd == "P" then
		local mode, period, i, n, part = text:match("^P (%a+) (%d+) (%d+) (%d+) (.*)$")
		local q = N.current
		if not q or q.name ~= sender or q.mode ~= mode or tonumber(period) ~= q.period then return end
		i, n = tonumber(i), tonumber(n)
		if n > 1000 or i < 1 or i > n then return end
		q.parts = q.parts or {}
		q.parts[i], q.total = part, n
		for k = 1, n do if not q.parts[k] then return end end
		local e = ns.db.rank[mode].list[sender]
		if not e then N.current = nil; return end
		q.verifier = R.Verifier(mode, q.period, e.race, e.class, table.concat(q.parts))
	end
end

function N.Init()
	if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then C_ChatInfo.RegisterAddonMessagePrefix(N.PREFIX) end
	C.On("CHAT_MSG_ADDON", N.OnMessage)
	if C_Timer and C_Timer.NewTicker then C_Timer.NewTicker(0.1, N.Tick) end
end

N.Init()
C.On("PLAYER_LOGIN", function()
	if ns.db then R.Init(ns.db, now()) end
	if C_Timer then C_Timer.After(6, N.Join) else N.Join() end
end)
