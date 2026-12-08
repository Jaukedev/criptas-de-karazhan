-- Fase 6: progreso entre partidas. Razas y clases, polvo arcano y desbloqueos, logros, bestiario,
-- estadísticas, y guardar la partida a medias. Lua puro: todo trabaja sobre la tabla guardada (db).

local _, ns = ...
ns = ns or {}
local L = ns.L
local E = ns.Engine
local M = {}
ns.Meta = M
local floor, min = math.floor, math.min

-- Las 8 razas: aspecto (sprites "<id>Down1"...), tamaño al dibujar y un rasgo racial pequeño.
M.RACES = {
	{ id = "human", name = L["Humano"], token = "Human", text = L["Espíritu humano: +10% de experiencia"], xp = 1.1 },
	{ id = "dwarf", name = L["Enano"], token = "Dwarf", text = L["Buscar tesoros: +8% de botín"], stats = { luck = 8 }, size = 0.9 },
	{ id = "nightelf", name = L["Elfo de la noche"], token = "NightElf", text = L["Presteza: +6% de esquivar"], stats = { armor = 6 } },
	{ id = "gnome", name = L["Gnomo"], token = "Gnome", text = L["Mente expansiva: +2 de maná"], stats = { maxMana = 2 }, size = 0.82 },
	{ id = "orc", name = L["Orco"], token = "Orc", text = L["Furia sangrienta: +25% de daño"], stats = { dmg = 0.25 } },
	{ id = "undead", name = L["No-muerto"], token = "Scourge", text = L["Canibalizar: +6% de curarte al matar"], stats = { steal = 6 } },
	{ id = "tauren", name = L["Tauren"], token = "Tauren", text = L["Resistencia: +1 corazón"], stats = { maxHp = 2 }, size = 1.15 },
	{ id = "troll", name = L["Trol"], token = "Troll", text = L["Rabiar: espada 8% más rápida"], stats = { cd = 0.92 } },
}
M.RACE = {}
for _, r in ipairs(M.RACES) do M.RACE[r.id] = r end
-- razas que no están en la lista se parecen a una que sí
local RACE_LIKE = {
	BloodElf = "nightelf", Draenei = "human", Worgen = "human", Goblin = "gnome", Pandaren = "dwarf",
	VoidElf = "nightelf", Nightborne = "nightelf", LightforgedDraenei = "human", HighmountainTauren = "tauren",
	DarkIronDwarf = "dwarf", MagharOrc = "orc", ZandalariTroll = "troll", KulTiran = "human", Mechagnome = "gnome",
	Vulpera = "gnome", Dracthyr = "human", EarthenDwarf = "dwarf",
}

-- Las clases: color de la túnica, objeto inicial y un ajuste. La tuya se juega gratis.
M.CLASSES = {
	{ id = "warrior", name = L["Guerrero"], color = { 0.78, 0.61, 0.43 }, icon = "ClassIcon_Warrior", active = "charge", stats = { maxHp = 2, armor = 5 }, text = L["Más vida y armadura; Carga"] },
	{ id = "mage", name = L["Mago"], color = { 0.45, 0.8, 1 }, icon = "ClassIcon_Mage", active = "blink", stats = { maxMana = 2, crit = 5 }, text = L["Más maná y crítico; Parpadeo"] },
	{ id = "hunter", name = L["Cazador"], color = { 0.67, 0.83, 0.45 }, icon = "ClassIcon_Hunter", active = "bow", stats = { speed = 1.06, luck = 4 }, text = L["Rápido y con suerte; Arco"] },
	{ id = "rogue", name = L["Pícaro"], color = { 1, 0.96, 0.41 }, icon = "ClassIcon_Rogue", active = "vanish", stats = { cd = 0.8, crit = 8, reach = -0.15 }, text = L["Dagas rápidas y críticas; Esfumarse"] },
	{ id = "priest", name = L["Sacerdote"], color = { 1, 1, 1 }, icon = "ClassIcon_Priest", active = "heal", stats = { maxMana = 2 }, text = L["Más maná; Sanación"] },
}
M.CLASS = {}
for _, c in ipairs(M.CLASSES) do M.CLASS[c.id] = c end
local CLASS_LIKE = {
	WARRIOR = "warrior", PALADIN = "warrior", DEATHKNIGHT = "warrior", MAGE = "mage", WARLOCK = "mage", EVOKER = "mage",
	HUNTER = "hunter", SHAMAN = "hunter", ROGUE = "rogue", MONK = "rogue", DEMONHUNTER = "rogue", PRIEST = "priest", DRUID = "priest",
}

function M.TokenRace(token)
	for _, r in ipairs(M.RACES) do if r.token == token then return r.id end end
	return RACE_LIKE[token or ""] or "human"
end
function M.TokenClass(token) return CLASS_LIKE[token or ""] or "warrior" end

-- Desbloqueos con polvo arcano (lo que ganas en cada partida, aunque mueras)
M.UNLOCKS = {
	{ id = "bombs", name = L["Bolsa de pólvora"], text = L["Empiezas con 2 bombas más"], cost = 15 },
	{ id = "key", name = L["Llave de la cripta"], text = L["Empiezas con 1 llave"], cost = 15 },
	{ id = "gold", name = L["Ahorros"], text = L["Empiezas con 10 de oro"], cost = 20 },
	{ id = "challenge", name = L["Salas de desafío"], text = L["Aparecen salas de desafío con cofre"], cost = 25 },
	{ id = "mana", name = L["Reserva arcana"], text = L["Empiezas con 2 de maná más"], cost = 25 },
	{ id = "vigor", name = L["Vigor inicial"], text = L["Empiezas con 1 corazón más"], cost = 30 },
	{ id = "luck", name = L["Herradura"], text = L["+5% de botín"], cost = 35 },
	{ id = "warrior", name = L["Clase: Guerrero"], text = L["Juega como Guerrero"], cost = 40, class = true },
	{ id = "mage", name = L["Clase: Mago"], text = L["Juega como Mago"], cost = 40, class = true },
	{ id = "hunter", name = L["Clase: Cazador"], text = L["Juega como Cazador"], cost = 40, class = true },
	{ id = "rogue", name = L["Clase: Pícaro"], text = L["Juega como Pícaro"], cost = 40, class = true },
	{ id = "priest", name = L["Clase: Sacerdote"], text = L["Juega como Sacerdote"], cost = 40, class = true },
	{ id = "vault", name = L["Bóveda de Karazhan"], text = L["Reliquias épicas y legendarias en el botín"], cost = 60 },
}
M.UNLOCK = {}
for _, u in ipairs(M.UNLOCKS) do M.UNLOCK[u.id] = u end
local START = { bombs = { bombs = 2 }, key = { keys = 1 }, gold = { gold = 10 }, mana = { maxMana = 2 }, vigor = { maxHp = 2 }, luck = { luck = 5 } }

-- Logros: cada uno da 10 de polvo. check(db, g, ev): true cuando se cumple.
M.ACHIEVEMENTS = {
	{ id = "floor3", name = L["Bajando"], text = L["Llega al piso 3"], check = function(_, g) return g.depth >= 3 end },
	{ id = "floor6", name = L["Bodeguero"], text = L["Llega al piso 6"], check = function(_, g) return g.depth >= 6 end },
	{ id = "floor10", name = L["Ratón de biblioteca"], text = L["Llega al piso 10"], check = function(_, g) return g.depth >= 10 end },
	{ id = "floor16", name = L["Al Abismo"], text = L["Llega al piso 16"], check = function(_, g) return g.depth >= 16 end },
	{ id = "boss", name = L["Primer jefe"], text = L["Derrota a un jefe"], check = function(db) return db.stats.bosses >= 1 end },
	{ id = "allbosses", name = L["Cazajefes"], text = L["Derrota a los 5 jefes"], check = function(db)
		for _, b in ipairs(E.BOSSES) do if (db.beast[b] or {}).kills == nil or db.beast[b].kills < 1 then return false end end
		return true
	end },
	{ id = "kills100", name = L["Exterminador"], text = L["Derrota a 100 enemigos en total"], check = function(db) return db.stats.kills >= 100 end },
	{ id = "kills1000", name = L["Plaga de la cripta"], text = L["Derrota a 1000 enemigos en total"], check = function(db) return db.stats.kills >= 1000 end },
	{ id = "set", name = L["Coleccionista"], text = L["Completa un conjunto"], check = function(_, _, ev) return ev == "set" end },
	{ id = "relics10", name = L["Acaparador"], text = L["10 reliquias en una partida"], check = function(_, g) return #g.hero.relics >= 10 end },
	{ id = "secret", name = L["Pasaje secreto"], text = L["Abre una sala secreta"], check = function(_, _, ev) return ev == "secret" end },
	{ id = "buy", name = L["Buen cliente"], text = L["Compra en la tienda"], check = function(_, _, ev) return ev == "buy" end },
	{ id = "altar", name = L["Devoto"], text = L["Usa un santuario"], check = function(_, _, ev) return ev == "altar" end },
	{ id = "phoenix", name = L["Renacido"], text = L["Revive con la Pluma de Fénix"], check = function(_, _, ev) return ev == "phoenix" end },
	{ id = "level10", name = L["Veterano"], text = L["Llega a nivel 10 en una partida"], check = function(_, g) return g.hero.level >= 10 end },
	{ id = "races4", name = L["Ciudadano de Azeroth"], text = L["Juega con 4 razas distintas"], check = function(db)
		local n = 0
		for _ in pairs(db.races) do n = n + 1 end
		return n >= 4
	end },
}
M.ACH_DUST = 10

-- Rellena lo que falte en la tabla guardada
function M.Init(db)
	db.dust = db.dust or 0
	db.unlocks = db.unlocks or {}
	db.ach = db.ach or {}
	db.beast = db.beast or {}
	db.races = db.races or {}
	db.hints = db.hints or {}
	db.opts = db.opts or {}
	for k, v in pairs({ sound = true, shake = true, colorblind = false, scale = 1, flight = true, realm = true }) do
		if db.opts[k] == nil then db.opts[k] = v end
	end
	db.stats = db.stats or {}
	for _, k in ipairs({ "runs", "kills", "bosses", "relics", "deepest", "dust" }) do db.stats[k] = db.stats[k] or 0 end
	return db
end

-- ¿Se puede jugar esta clase? La real (db.realClass) y la que desbloqueaste.
function M.ClassOpen(db, id) return id == db.realClass or db.unlocks[id] == true end

function M.Buy(db, id)
	local u = M.UNLOCK[id]
	if not u or db.unlocks[id] or db.dust < u.cost then return false end
	db.dust = db.dust - u.cost
	db.unlocks[id] = true
	return true
end

-- Las opciones de una partida nueva según lo guardado
function M.Options(db)
	local class = M.ClassOpen(db, db.class) and db.class or db.realClass or "warrior"
	return { race = db.race or db.realRace or "human", class = class, unlocks = db.unlocks }
end

-- Aplica raza, clase y desbloqueos al héroe recién creado (lo llama E.New)
function E.Outfit(g, opts)
	if not opts then return end
	local h = g.hero
	g.race, g.class, g.unlocks = opts.race, opts.class, opts.unlocks or {}
	h.race, h.class = opts.race, opts.class
	local race, class = M.RACE[opts.race], M.CLASS[opts.class]
	if race and race.stats then E.AddStats(h, race.stats) end
	if class then
		E.AddStats(h, class.stats)
		h.active = class.active
	end
	for id, s in pairs(START) do
		if g.unlocks[id] then E.AddStats(h, s) end
	end
	h.mana = h.maxMana
	g.xpRate = race and race.xp or 1
	h.xpRate = g.xpRate
end

-- Lo que pasa en la partida alimenta el bestiario, las estadísticas y los logros.
-- Devuelve la lista de logros nuevos (para avisar).
function M.OnEvent(db, g, ev)
	local name, got = ev[1], {}
	if name == "kill" then
		local e = ev[2]
		local b = db.beast[e.kind] or { seen = 0, kills = 0 }
		db.beast[e.kind] = b
		b.kills = b.kills + 1
		db.stats.kills = db.stats.kills + 1
		if e.boss then db.stats.bosses = db.stats.bosses + 1 end
	elseif name == "locked" or name == "boss" then
		for _, e in ipairs(g.room.enemies) do
			if not e.counted then
				e.counted = true
				local b = db.beast[e.kind] or { seen = 0, kills = 0 }
				db.beast[e.kind] = b
				b.seen = b.seen + 1
			end
		end
	elseif name == "relic" then
		db.stats.relics = db.stats.relics + 1
	end
	if g.race then db.races[g.race] = true end
	for _, a in ipairs(M.ACHIEVEMENTS) do
		if not db.ach[a.id] and a.check(db, g, name) then
			db.ach[a.id] = true
			db.dust = db.dust + M.ACH_DUST
			got[#got + 1] = a
		end
	end
	return got
end

-- Polvo arcano por una partida: por pisos, enemigos y jefes
function M.Dust(g)
	return (g.depth - 1) * 3 + floor(g.kills / 4) + (g.bossKills or 0) * 4
end

function M.EndRun(db, g)
	local dust = M.Dust(g)
	db.dust = db.dust + dust
	db.stats.dust = db.stats.dust + dust
	db.stats.runs = db.stats.runs + 1
	db.stats.deepest = math.max(db.stats.deepest, g.depth)
	db.save = nil
	return dust
end

-- ¿Queda algo por desbloquear con lo que tienes o pronto?
function M.NextGoal(db)
	local best
	for _, u in ipairs(M.UNLOCKS) do
		if not db.unlocks[u.id] and (not u.class or u.id ~= db.realClass) and (not best or u.cost < best.cost) then best = u end
	end
	return best
end

-- Guardar a mitad de partida -------------------------------------------------------------------
-- La partida son tablas simples: se copian sin el aleatorio (se guarda su estado), sin la sala
-- actual (se guarda su clave) y sin lo que no hace falta (eventos, a quién golpeó la espada).

M.SAVE_VERSION = 1
local SKIP = { rng = true, room = true, events = true, hero = true, choiceHero = true, levelQ = true }

local function copy(v, top)
	if type(v) ~= "table" then return v end
	local out = {}
	for k, x in pairs(v) do
		if not (top and SKIP[k]) and type(k) ~= "table" and k ~= "hit" then out[k] = copy(x) end
	end
	return out
end

function M.Snapshot(g)
	local t = copy(g, true)
	t.rngState = g.rng.s
	t.roomKey = g.room.x .. "," .. g.room.y
	t.version = M.SAVE_VERSION
	return t
end

function M.Restore(t)
	if type(t) ~= "table" or t.version ~= M.SAVE_VERSION or not t.rooms or not t.rooms[t.roomKey] then return nil end
	local g = setmetatable(copy(t), E.G)
	g.rng = E.Rng(1)
	g.rng.s = t.rngState
	g.room = g.rooms[t.roomKey]
	g.events = {}
	g.heroes = g.heroes or { copy(t.hero) } -- guardado de antes del equipo
	for _, h in ipairs(g.heroes) do h.hit = {} end
	g.hero = g.heroes[g.me or 1]
	g.levelQ = {} -- solo se guarda la partida de uno: lo pendiente es suyo
	for i = 1, g.pending or 0 do g.levelQ[i] = g.hero end
	g.choiceHero = g.choice and g.hero
	g.rngState, g.roomKey, g.version = nil, nil, nil
	return g
end
