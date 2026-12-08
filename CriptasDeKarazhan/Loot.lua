-- Fases 4 y 5: experiencia y mejoras, botín, cofres, salas especiales, bombas, objetos activos con
-- maná y reliquias (con rareza y conjuntos). Lua puro como Engine.lua: agrega métodos a la partida.

local _, ns = ...
ns = ns or {}
local L = ns.L
local E = ns.Engine
local G = E.G
local floor, min, max, sqrt, cos, sin = math.floor, math.min, math.max, math.sqrt, math.cos, math.sin

E.BOMB = { fuse = 1.5, radius = 1.6, dmg = 3 }
E.ARROW_SPEED = 10
E.PRICE = { heart = 3, mana = 3, bomb = 4, key = 5 }
E.ICON = { -- iconos del juego para el botín que no es píxel-art
	coin = "INV_Misc_Coin_01", key = "INV_Misc_Key_13", xp = "Spell_Holy_BorrowedTime",
}

function E.XpNeed(level) return 5 + 4 * (level - 1) end

-- Rarezas con los colores de WoW. weight: qué tan seguido sale; price: en la tienda.
E.RARITY = {
	{ name = L["Común"], color = "ffffff", weight = 50, price = 7 },
	{ name = L["Poco común"], color = "1eff00", weight = 28, price = 10 },
	{ name = L["Raro"], color = "0070dd", weight = 15, price = 14 },
	{ name = L["Épico"], color = "a335ee", weight = 6, price = 19 },
	{ name = L["Legendario"], color = "ff8000", weight = 1.5, price = 26 },
}

-- Estadísticas: maxHp (medios corazones), dmg, speed (×), reach, crit (%), steal (%), armor (%),
-- cd (× enfriamiento de la espada), maxMana, luck (%), y de una vez: bombs, keys, gold.
function E.AddStats(h, s)
	if s.maxHp then
		h.maxHp = max(2, h.maxHp + s.maxHp)
		if s.maxHp > 0 then h.hp = h.hp + s.maxHp end
		h.hp = min(h.hp, h.maxHp)
	end
	h.dmg = h.dmg + (s.dmg or 0)
	h.speed = h.speed * (s.speed or 1)
	h.reach = h.reach + (s.reach or 0)
	h.crit = min(75, h.crit + (s.crit or 0))
	h.steal = min(50, h.steal + (s.steal or 0))
	h.armor = min(50, h.armor + (s.armor or 0))
	h.cd = max(0.12, h.cd * (s.cd or 1))
	if s.maxMana then h.maxMana, h.mana = h.maxMana + s.maxMana, h.mana + s.maxMana end
	h.luck = h.luck + (s.luck or 0)
	h.bombs = h.bombs + (s.bombs or 0)
	h.keys = h.keys + (s.keys or 0)
	h.gold = h.gold + (s.gold or 0)
end

-- Mejoras al subir de nivel (se ofrecen 3 al azar)
E.UPGRADES = {
	{ id = "vida", name = L["Vigor"], text = L["+1 corazón"], icon = "Spell_Holy_Resurrection", stats = { maxHp = 2 } },
	{ id = "fuerza", name = L["Fuerza"], text = L["+50% de daño de espada"], icon = "Ability_MeleeDamage", stats = { dmg = 0.5 } },
	{ id = "prisa", name = L["Prisa"], text = L["+12% de velocidad"], icon = "spell_nature_swiftness", stats = { speed = 1.12 } },
	{ id = "alcance", name = L["Alcance"], text = L["Espada 25% más larga"], icon = "INV_Spear_06", stats = { reach = 0.25 } },
	{ id = "critico", name = L["Golpe crítico"], text = L["+10% de golpes dobles"], icon = "Ability_Marksmanship", stats = { crit = 10 } },
	{ id = "robo", name = L["Robo de vida"], text = L["+6% de curarte al matar"], icon = "Ability_Racial_BloodRage", stats = { steal = 6 } },
	{ id = "armadura", name = L["Armadura"], text = L["+8% de esquivar un golpe"], icon = "Ability_Defend", stats = { armor = 8 } },
	{ id = "celeridad", name = L["Celeridad"], text = L["Espada 12% más rápida"], icon = "Spell_Nature_TimeStop", stats = { cd = 0.88 } },
	{ id = "mana", name = L["Mente arcana"], text = L["+2 de maná y lo llena"], icon = "INV_Enchant_EssenceMagicLarge", stats = { maxMana = 2 }, refill = true },
	{ id = "fortuna", name = L["Fortuna"], text = L["+6% de botín y rarezas"], icon = "racial_dwarf_findtreasure", stats = { luck = 6 } },
}

-- Objetos activos (tecla Q), gastan maná
E.ACTIVES = {
	bow = { name = L["Arco del Cazador"], cost = 1, icon = "Ability_Hunter_SniperShot", text = L["Dispara una flecha (2 de daño)"] },
	nova = { name = L["Nova de Escarcha"], cost = 3, icon = "Spell_Frost_FrostArmor02", text = L["Congela y daña a los cercanos"] },
	blink = { name = L["Parpadeo"], cost = 2, icon = "Spell_Nature_Cyclone", text = L["Te teletransporta 3 casillas"] },
	shield = { name = L["Escudo de Luz"], cost = 3, icon = "spell_holy_sealofsacrifice", text = L["2,5 s sin recibir daño"] },
	charge = { name = L["Carga"], cost = 2, icon = "Ability_Rogue_Sprint", text = L["Embistes 4 casillas dañando a quien toques (3 de daño)"] },
	vanish = { name = L["Esfumarse"], cost = 2, icon = "Spell_Shadow_Charm", text = L["2 s invisible: no te tocan"] },
	heal = { name = L["Sanación"], cost = 3, icon = "Spell_Holy_Resurrection", text = L["Curas 1 corazón"] },
}
E.ACTIVE_LIST = { "bow", "nova", "blink", "shield", "charge", "vanish", "heal" }

-- Reliquias. rarity 1..5 · stats (ver E.AddStats) · flag: efecto especial · set: conjunto
E.RELICS = {
	{ id = "colmillo", name = L["Colmillo de Huargo"], rarity = 1, icon = "inv_misc_pelt_wolf_01", text = L["+25% de daño"], stats = { dmg = 0.25 }, set = "cazador" },
	{ id = "botas", name = L["Botas del Viajero"], rarity = 1, icon = "Ability_Rogue_Sprint", text = L["+8% de velocidad"], stats = { speed = 1.08 }, set = "cazador" },
	{ id = "amuleto", name = L["Amuleto de Vigor"], rarity = 1, icon = "INV_Jewelry_Necklace_15", text = L["+1 corazón"], stats = { maxHp = 2 } },
	{ id = "bolsa", name = L["Bolsa de Pólvora"], rarity = 1, icon = "INV_Misc_Bag_08", text = L["+3 bombas"], stats = { bombs = 3 } },
	{ id = "llavero", name = L["Llavero del Carcelero"], rarity = 1, icon = "INV_Misc_Key_11", text = L["+2 llaves"], stats = { keys = 2 } },
	{ id = "monedero", name = L["Monedero Goblin"], rarity = 1, icon = "INV_Misc_Coin_01", text = L["+10 de oro, +3% de botín"], stats = { gold = 10, luck = 3 } },
	{ id = "afilar", name = L["Piedra de Afilar"], rarity = 1, icon = "Trade_BlackSmithing", text = L["+6% de crítico"], stats = { crit = 6 }, set = "forjaz" },
	{ id = "guantes", name = L["Guantes de Cuero Curtido"], rarity = 1, icon = "trade_leatherworking", text = L["Espada 6% más rápida"], stats = { cd = 0.94 } },
	{ id = "capa", name = L["Capa de Lana"], rarity = 1, icon = "trade_tailoring", text = L["+6% de esquivar"], stats = { armor = 6 } },
	{ id = "runa", name = L["Runa de Maná"], rarity = 1, icon = "INV_Misc_Rune_01", text = L["+2 de maná"], stats = { maxMana = 2 }, set = "medivh" },
	{ id = "mapa", name = L["Mapa de la Cripta"], rarity = 1, icon = "INV_Misc_Map_01", text = L["Ves todo el piso en el mapa"], flag = "map" },
	{ id = "raiz", name = L["Raíz de Paz"], rarity = 2, icon = "INV_Misc_Herb_01", text = L["Curas ½ corazón al limpiar una sala"], flag = "clearHeal" },
	{ id = "catalejo", name = L["Catalejo Enano"], rarity = 2, icon = "INV_Misc_Spyglass_02", text = L["Ves las salas secretas en el mapa"], flag = "seer" },
	{ id = "pocion", name = L["Poción de Sanación Mayor"], rarity = 2, icon = "INV_Potion_12", text = L["+1 corazón y te cura del todo"], stats = { maxHp = 2 }, heal = true },
	{ id = "lanza", name = L["Lanza de Guardia"], rarity = 2, icon = "INV_Spear_06", text = L["Espada 35% más larga"], stats = { reach = 0.35 } },
	{ id = "reloj", name = L["Reloj de Bolsillo"], rarity = 2, icon = "INV_Misc_PocketWatch_01", text = L["Espada 10% más rápida"], stats = { cd = 0.9 } },
	{ id = "ojo", name = L["Ojo Vigilante"], rarity = 2, icon = "INV_Misc_Eye_04", text = L["+10% de crítico"], stats = { crit = 10 } },
	{ id = "trebol", name = L["Flor de la Suerte"], rarity = 2, icon = "INV_Misc_Flower_02", text = L["+10% de botín"], stats = { luck = 10 } },
	{ id = "espinas", name = L["Aura de Espinas"], rarity = 2, icon = "Ability_GhoulFrenzy", text = L["Al recibir daño, dañas a los cercanos"], flag = "thorns" },
	{ id = "iman", name = L["Imán Gnómico"], rarity = 2, icon = "INV_Misc_Gear_01", text = L["El botín viene hacia ti"], flag = "magnet" },
	{ id = "sed", name = L["Sed de Sangre"], rarity = 2, icon = "Ability_Racial_BloodRage", text = L["+8% de curarte al matar"], stats = { steal = 8 } },
	{ id = "fragmento", name = L["Fragmento de Alma"], rarity = 2, icon = "INV_Enchant_ShardGlowingSmall", text = L["+1 de maná por enemigo"], flag = "manaOnKill" },
	{ id = "pagare", name = L["Pagaré Goblin"], rarity = 2, icon = "INV_Letter_15", text = L["La tienda cobra 25% menos"], flag = "discount" },
	{ id = "emboscada", name = L["Daga de Emboscada"], rarity = 2, icon = "INV_Weapon_ShortBlade_04", text = L["Daño doble a enemigos sin heridas"], flag = "firstStrike" },
	{ id = "aliento", name = L["Segundo Aliento"], rarity = 2, icon = "Spell_Nature_Tranquility", text = L["Más tiempo invulnerable tras un golpe"], flag = "secondWind" },
	{ id = "tomo", name = L["Tomo de la Biblioteca"], rarity = 2, icon = "INV_Misc_Book_05", text = L["+2 de maná, +4% de crítico"], stats = { maxMana = 2, crit = 4 }, set = "medivh" },
	{ id = "furia", name = L["Furia del Berserker"], rarity = 3, icon = "Spell_Fire_Incinerate", text = L["Daño doble con 1 corazón o menos"], flag = "lastStand" },
	{ id = "pacto", name = L["Pacto de Sangre"], rarity = 3, icon = "Spell_Shadow_Charm", text = L["+2 de maná al recibir daño"], flag = "bloodMana" },
	{ id = "escarcha", name = L["Hoja de Escarcha"], rarity = 3, icon = "Spell_Frost_FrostArmor02", text = L["La espada aturde más tiempo"], flag = "frost" },
	{ id = "luz", name = L["Espada de Luz"], rarity = 3, icon = "Spell_Holy_SearingLight", text = L["Con la vida llena, la espada lanza un haz"], flag = "beam" },
	{ id = "carcaj", name = L["Carcaj Élfico"], rarity = 3, icon = "Ability_Hunter_AspectOfTheMonkey", text = L["El arco dispara tres flechas"], flag = "doubleShot", set = "cazador" },
	{ id = "polvora", name = L["Pólvora de Forjaz"], rarity = 3, icon = "trade_engineering", text = L["Bombas más grandes y fuertes"], flag = "bigBomb", set = "forjaz" },
	{ id = "corona", name = L["Corona del Rey Limo"], rarity = 3, icon = "INV_Misc_Gem_Variety_01", text = L["+1 corazón, +25% de daño"], stats = { maxHp = 2, dmg = 0.25 } },
	{ id = "martillo", name = L["Martillo de Forjaz"], rarity = 3, icon = "INV_Hammer_03", text = L["+50% de daño, 5% más lento"], stats = { dmg = 0.5, speed = 0.95 }, set = "forjaz" },
	{ id = "estrellas", name = L["Polvo de Estrellas"], rarity = 3, icon = "Spell_Nature_StarFall", text = L["+8% de botín, +6% de crítico"], stats = { luck = 8, crit = 6 } },
	{ id = "eco", name = L["Eco Arcano"], rarity = 3, icon = "Spell_Nature_WispSplode", text = L["Los enemigos estallan al morir"], flag = "chain" },
	{ id = "ganzua", name = L["Llave Maestra"], rarity = 3, icon = "INV_Misc_Key_13", text = L["Abres cofres cerrados sin llave"], flag = "skeleton" },
	{ id = "grimorio", name = L["Grimorio de Medivh"], rarity = 4, icon = "INV_Misc_Book_11", text = L["+4 de maná; los objetos cuestan 1 menos"], stats = { maxMana = 4 }, flag = "cheapMana", set = "medivh" },
	{ id = "talisman", name = L["Talismán del Guardián"], rarity = 4, icon = "INV_Jewelry_Talisman_06", text = L["+12% de esquivar, +1 corazón"], stats = { armor = 12, maxHp = 2 } },
	{ id = "arena", name = L["Arena del Tiempo"], rarity = 4, icon = "Spell_Holy_BorrowedTime", text = L["Los enemigos nuevos son 15% más lentos"], flag = "slow" },
	{ id = "fenix", name = L["Pluma de Fénix"], rarity = 4, icon = "Spell_Holy_Resurrection", text = L["Al morir, revives una vez"], flag = "phoenix" },
	{ id = "vacio", name = L["Corazón del Vacío"], rarity = 5, icon = "Spell_Shadow_AntiShadow", text = L["+100% de daño, −1 corazón"], stats = { dmg = 1, maxHp = -2 } },
	{ id = "atiesh", name = L["Fragmento de Atiesh"], rarity = 5, icon = "Spell_Nature_StarFall", text = L["+50% de daño, +4 de maná, espada más rápida, +10% de crítico"], stats = { dmg = 0.5, maxMana = 4, cd = 0.85, crit = 10 } },
}
E.RELIC = {}
for _, r in ipairs(E.RELICS) do E.RELIC[r.id] = r end

-- Conjuntos: con todas las piezas, un bono
E.SETS = {
	cazador = { name = L["Equipo del Cazador"], pieces = { "colmillo", "botas", "carcaj" }, text = L["+15% de velocidad, +50% de daño"], stats = { speed = 1.15, dmg = 0.5 } },
	forjaz = { name = L["Herencia de Forjaz"], pieces = { "afilar", "polvora", "martillo" }, text = L["+10% de esquivar, +5 bombas"], stats = { armor = 10, bombs = 5 } },
	medivh = { name = L["Legado de Medivh"], pieces = { "runa", "tomo", "grimorio" }, text = L["+10% de crítico, +2 de maná"], stats = { crit = 10, maxMana = 2 } },
}

local function rotate(ux, uy, a) return ux * cos(a) - uy * sin(a), ux * sin(a) + uy * cos(a) end

function G:InitLoot()
	local h = self.hero
	h.dmg, h.speed, h.reach, h.cd = E.SWORD.dmg, E.HERO.speed, E.SWORD.reach, E.SWORD.cooldown
	h.crit, h.steal, h.armor, h.luck = 0, 0, 0, 0
	h.mana, h.maxMana, h.gold, h.keys, h.bombs = 3, 4, 0, 0, 1
	h.level, h.xp, h.relics, h.owned, h.has, h.sets, h.active = 1, 0, {}, {}, {}, {}, "bow"
	self.arrows, self.bombs, self.placed, self.pending, self.levelQ = {}, {}, {}, 0, {}
end

-- Botín en el suelo, dentro de la sala
function G:Drop(kind, x, y, extra)
	local p = { kind = kind, x = min(E.W - 1.6, max(1.6, x)), y = min(E.H - 1.6, max(1.6, y)), half = 0.3 }
	for k, v in pairs(extra or {}) do p[k] = v end
	table.insert(self.room.pickups, p)
	return p
end

-- Una reliquia al azar que no tengas ni esté ya en el piso. Fortuna sube las rarezas.
function G:RandomRelic()
	local h, pool, total = self.hero, {}, 0
	for _, r in ipairs(E.RELICS) do
		local locked = r.rarity >= 4 and self.unlocks and not self.unlocks.vault -- épicas y legendarias: Bóveda
		if not h.owned[r.id] and not self.placed[r.id] and not locked then
			local w = E.RARITY[r.rarity].weight * (r.rarity >= 3 and (1 + h.luck / 40) or 1)
			pool[#pool + 1], total = { r.id, w }, total + w
		end
	end
	if #pool == 0 then return nil end
	local roll = self.rng(10000) / 10000 * total
	local id = pool[#pool][1]
	for _, it in ipairs(pool) do
		roll = roll - it[2]
		if roll <= 0 then id = it[1]; break end
	end
	self.placed[id] = true
	return id
end

function G:DropRelic(x, y, extra)
	local id = self:RandomRelic()
	if not id then return self:Drop("coin", x, y) end
	extra = extra or {}
	extra.id = id
	return self:Drop("relic", x, y, extra)
end

-- Lo que hay al entrar por primera vez a una sala especial
function G:Furnish(r)
	r.furnished = true
	local k, h = r.kind, self.hero
	if k == "treasure" then
		if self.rng(100) <= 25 then
			local ids = {}
			for _, id in ipairs(E.ACTIVE_LIST) do if id ~= h.active then ids[#ids + 1] = id end end
			self:Drop("active", 7.5, 4.5, { id = ids[self.rng(#ids)] })
		else
			self:DropRelic(7.5, 4.5)
		end
	elseif k == "shop" then
		local relic = self:DropRelic(5.5, 4.5)
		if relic.kind == "relic" then relic.price = E.RARITY[E.RELIC[relic.id].rarity].price end
		local goods = { "heart", "bomb", "key", "mana" }
		for i, x in ipairs({ 7.5, 9.5 }) do
			local good = table.remove(goods, self.rng(#goods))
			self:Drop(good, x, 4.5, { price = E.PRICE[good] })
		end
	elseif k == "shrine" then
		self:Drop("altar", 7.5, 4.5)
	elseif k == "secret" then
		self:Drop("chest", 7.5, 4.5, { relic = true })
		for i = 1, 3 do self:Drop("coin", 5.5 + i, 6.5) end
	end
end

function G:Price(p)
	if not p.price then return 0 end
	return self.hero.has.discount and floor(p.price * 0.75) or p.price
end

-- Experiencia y subida de nivel: el juego se pausa hasta elegir 1 de 3 mejoras.
function G:GainXp(n)
	-- en equipo la experiencia es para todos los vivos; cada uno sube y elige por su cuenta
	for _, h in ipairs(self.heroes) do
		if not h.dead then
			h.xp = h.xp + n * (h.xpRate or self.xpRate or 1)
			while h.xp >= E.XpNeed(h.level) do
				h.xp = h.xp - E.XpNeed(h.level)
				h.level = h.level + 1
				self:Pend(h)
				self:emit("level", h.level, h.idx)
			end
		end
	end
	self:Offer()
end

-- Una mejora pendiente para h (en fila: se eligen de a una)
function G:Pend(h)
	self.pending = self.pending + 1
	self.levelQ[#self.levelQ + 1] = h
end

function G:Offer()
	if self.choice or self.pending <= 0 or self.over then return end
	self.choiceHero = self.levelQ[1] or self.hero
	self.choiceFor = self.choiceHero.idx or 1
	local ids, seen = {}, {}
	while #ids < 3 do
		local i = self.rng(#E.UPGRADES)
		if not seen[i] then seen[i], ids[#ids + 1] = true, i end
	end
	self.choice = ids
end

function G:Choose(n)
	local i = self.choice and self.choice[n]
	if not i then return false end
	local u, h = E.UPGRADES[i], self.choiceHero or self.hero
	if self.rec then self.rec[#self.rec + 1] = { "c", n } end
	E.AddStats(h, u.stats)
	if u.refill then h.mana = h.maxMana end
	self.choice = nil
	self.pending = self.pending - 1
	table.remove(self.levelQ, 1)
	self:emit("upgrade", u.id)
	self:Offer()
	return true
end

function G:AddRelic(id)
	local h, r = self.hero, E.RELIC[id]
	h.owned[id] = true
	h.relics[#h.relics + 1] = id
	E.AddStats(h, r.stats or {})
	if r.heal then h.hp = h.maxHp end
	if r.flag then h.has[r.flag] = (h.has[r.flag] or 0) + 1 end
	self:emit("relic", id)
	if r.set then
		local s = E.SETS[r.set]
		h.sets[r.set] = (h.sets[r.set] or 0) + 1
		if h.sets[r.set] == #s.pieces then
			E.AddStats(h, s.stats)
			self:emit("set", s.name)
		end
	end
end

-- Daño del héroe (espada, flechas, bombas): crítico y efectos de reliquias.
function G:Damage(e, dmg)
	local h = self.hero
	if h.has.firstStrike and e.hp >= e.maxHp then dmg = dmg * 2 end
	if h.has.lastStand and h.hp <= 2 then dmg = dmg * 2 end
	local crit = h.crit > 0 and self.rng(100) <= h.crit
	if crit then dmg = dmg * 2 end
	e.hp = e.hp - dmg
	self:emit("hit", e, crit, dmg)
end

function G:OnKill(e)
	local h, M = self.hero, E.MOBS[e.kind]
	if e.boss then self.bossKills = (self.bossKills or 0) + 1 end
	if h.has.manaOnKill then h.mana = min(h.maxMana, h.mana + 1) end
	if h.steal > 0 and self.rng(100) <= h.steal then h.hp = min(h.maxHp, h.hp + 1) end
	if h.has.chain and not e.chained then
		for _, o in ipairs(self.room.enemies) do
			if o ~= e and o.hp > 0 and (o.x - e.x) ^ 2 + (o.y - e.y) ^ 2 < 2.6 then o.chained = true; self:Damage(o, 1) end
		end
		self:emit("boom", e.x, e.y)
	end
	-- corazón como siempre; aparte, una tirada de botín
	if e.boss or self.rng(100) <= (e.elite and 50 or E.HEART_CHANCE) then self:Drop("heart", e.x, e.y) end
	if e.boss then
		for i = 1, 4 do self:Drop("coin", e.x - 1.5 + i * 0.6, e.y + 0.8) end
	else
		local roll = self.rng(100) - h.luck
		local kind = roll <= 3 and "key" or roll <= 8 and "bomb" or roll <= 18 and "mana" or roll <= 50 and "coin"
		if kind then self:Drop(kind, e.x + 0.3, e.y) end
	end
	self:GainXp(e.boss and 12 or (M.cost or 1) + (e.elite and 2 or 0))
end

function G:OnClear(room)
	local h = self.hero
	for _, o in ipairs(self.heroes) do
		if not o.dead then
			o.mana = min(o.maxMana, o.mana + 1)
			if o.has.clearHeal then o.hp = min(o.maxHp, o.hp + 1) end
		end
	end
	if room.kind == "boss" then
		self:Drop("chest", 7.5, 3.5, { relic = true })
	elseif room.challenge then
		self:Drop("chest", 7.5, 5.5, { relic = true })
	elseif room.kind == "fight" and self.rng(100) <= 12 + floor(h.luck / 3) then
		local r = self.rng(100)
		self:Drop("chest", 7.5, 5.5, { lock = r > 85 and "cursed" or r > 60 and "locked" or nil })
	end
end

-- Cofres: normal (botín menor), cerrado (llave → reliquia), maldito (reliquia, pero duele).
function G:OpenChest(p)
	local h = self.hero
	if not self.room.cleared then return end
	if p.lock == "locked" and not h.has.skeleton then
		if h.keys < 1 then return end
		h.keys = h.keys - 1
	end
	p.kind = "chestOpen"
	if p.lock or p.relic then
		self:DropRelic(p.x, p.y + 1)
	else
		local loot = { "coin", "coin", "coin", "heart", "key", "bomb", "mana" }
		for i = 1, 1 + self.rng(2) do self:Drop(loot[self.rng(#loot)], p.x - 1 + i * 0.6, p.y + 0.9) end
	end
	if p.lock == "cursed" then
		h.invuln = 0
		self:HurtHero(2, p.x, p.y)
	end
	self:emit("chest", p.lock)
end

-- Santuario: das 1 corazón de vida a cambio de una mejora
function G:UseAltar(p)
	local h = self.hero
	if h.hp <= 2 then return end
	h.hp = h.hp - 2
	p.kind = "altarUsed"
	self:Pend(h)
	self:emit("altar")
	self:Offer()
end

-- Recoge lo que toca el héroe. Devuelve true si se lo lleva.
function G:Take(p)
	local h, k = self.hero, p.kind
	if k == "chest" then self:OpenChest(p); return false end
	if k == "altar" then self:UseAltar(p); return false end
	if (k == "heart" and h.hp >= h.maxHp) or (k == "mana" and h.mana >= h.maxMana) then return false end
	if p.price then
		local price = self:Price(p)
		if h.gold < price then return false end
		h.gold = h.gold - price
		self:emit("buy", p)
	end
	if k == "heart" then h.hp = min(h.maxHp, h.hp + 2)
	elseif k == "coin" then h.gold = h.gold + 1
	elseif k == "mana" then h.mana = min(h.maxMana, h.mana + 2)
	elseif k == "key" then h.keys = h.keys + 1
	elseif k == "bomb" then h.bombs = h.bombs + 1
	elseif k == "relic" then self:AddRelic(p.id)
	elseif k == "active" then
		-- cambias de objeto: el viejo queda en el suelo (no se recoge hasta que te alejes)
		if h.active then self:Drop("active", p.x, p.y, { id = h.active, wait = true }) end
		h.active = p.id
	else
		return false
	end
	return true
end

local MAGNET = { coin = true, heart = true, mana = true, key = true, bomb = true }
function G:Collect(dt)
	local h, keep = self.hero, {}
	local list = self.room.pickups
	self.room.pickups = keep -- Take puede soltar cosas nuevas (van a keep)
	for _, p in ipairs(list) do
		if h.has.magnet and MAGNET[p.kind] and not p.price then
			local dx, dy = h.x - p.x, h.y - p.y
			local d = sqrt(dx * dx + dy * dy)
			if d < 3.5 and d > 0.05 then p.x, p.y = p.x + dx / d * 5 * dt, p.y + dy / d * 5 * dt end
		end
		local touch = E.Overlap(h.x, h.y, h.half, h.half, p.x, p.y, p.half, p.half)
		if p.wait and not touch then p.wait = nil end
		if touch and not p.wait and self:Take(p) then self:emit("pickup", p) else keep[#keep + 1] = p end
	end
end

-- Bombas (E) y objeto activo (Q)
function G:Arrow(ux, uy, dmg, tint)
	local h = self.hero
	self.arrows[#self.arrows + 1] = {
		x = h.x + ux * 0.4, y = h.y + uy * 0.4, vx = ux * E.ARROW_SPEED, vy = uy * E.ARROW_SPEED,
		half = 0.18, dmg = dmg or 2, tint = tint or "arrow",
	}
	self:emit("arrow")
end

function G:UseActive(id)
	local h = self.hero
	if id == "bow" then
		self:Arrow(h.fx, h.fy)
		if h.has.doubleShot then
			for _, a in ipairs({ -0.3, 0.3 }) do self:Arrow(rotate(h.fx, h.fy, a)) end
		end
	elseif id == "nova" then
		for _, e in ipairs(self.room.enemies) do
			if e.hp > 0 and (e.x - h.x) ^ 2 + (e.y - h.y) ^ 2 < 2.8 * 2.8 then
				self:Damage(e, 1)
				e.stun, e.kx, e.ky, e.frozen = e.boss and 0.8 or 2, 0, 0, true
			end
		end
		self:emit("nova")
	elseif id == "blink" then
		for d = 3, 0.5, -0.25 do
			local x, y = h.x + h.fx * d, h.y + h.fy * d
			if not self:Blocked(x, y, h.half, h) then
				h.x, h.y, h.invuln = x, y, max(h.invuln, 0.3)
				self:emit("blink", h)
				return true
			end
		end
		return false
	elseif id == "shield" then
		h.invuln, h.shield = max(h.invuln, 2.5), 2.5
	elseif id == "vanish" then
		h.invuln, h.vanish = max(h.invuln, 2), 2
	elseif id == "heal" then
		if h.hp >= h.maxHp then return false end
		h.hp = min(h.maxHp, h.hp + 2)
		self:emit("heal")
	elseif id == "charge" then
		local hit = {}
		for _ = 1, 16 do
			if self:Blocked(h.x + h.fx * 0.25, h.y + h.fy * 0.25, h.half, h) then break end
			h.x, h.y = h.x + h.fx * 0.25, h.y + h.fy * 0.25
			for _, e in ipairs(self.room.enemies) do
				if not hit[e] and e.hp > 0 and E.Overlap(h.x, h.y, h.half + 0.2, h.half + 0.2, e.x, e.y, e.half, e.half) then
					hit[e] = true
					self:Damage(e, 3)
					e.stun, e.kx, e.ky = 0.5, h.fx * 6, h.fy * 6
				end
			end
		end
		h.invuln = max(h.invuln, 0.4)
		self:emit("charge")
	end
	return true
end

function G:UseItems(input)
	local h = self.hero
	if input.bomb and h.bombs > 0 then
		h.bombs = h.bombs - 1
		self.bombs[#self.bombs + 1] = { x = h.x, y = h.y, t = E.BOMB.fuse }
		self:emit("bombSet")
	end
	if input.active and h.active then
		local cost = max(1, E.ACTIVES[h.active].cost - (h.has.cheapMana and 1 or 0))
		if h.mana >= cost and self:UseActive(h.active) then
			h.mana = h.mana - cost
			self:emit("active", h.active)
		elseif h.mana < cost then
			self:emit("nomana")
		end
	end
end

function G:Explode(b)
	local h, room = self.hero, self.room
	local r = h.has.bigBomb and 2.3 or E.BOMB.radius
	for _, e in ipairs(room.enemies) do
		if e.hp > 0 and (e.x - b.x) ^ 2 + (e.y - b.y) ^ 2 < (r + e.half) ^ 2 then
			self:Damage(e, h.has.bigBomb and 5 or E.BOMB.dmg)
		end
	end
	if (h.x - b.x) ^ 2 + (h.y - b.y) ^ 2 < r * r then self:HurtHero(1, b.x, b.y) end
	-- abre los muros agrietados cercanos
	for _, d in pairs(E.DIRS) do
		if room.tiles[d.ty][d.tx] == "C" and (d.tx - 0.5 - b.x) ^ 2 + (d.ty - 0.5 - b.y) ^ 2 < (r + 1) ^ 2 then
			room.tiles[d.ty][d.tx] = "D"
			local o = self.rooms[(room.x + d.dx) .. "," .. (room.y + d.dy)]
			if o then o.found = true end
			self:emit("secret")
		end
	end
	self:emit("boom", b.x, b.y)
end

function G:StepLoot(dt)
	local h, room = self.hero, self.room
	local keep = {}
	for _, a in ipairs(self.arrows) do
		a.x, a.y = a.x + a.vx * dt, a.y + a.vy * dt
		for _, e in ipairs(room.enemies) do
			if not a.dead and e.hp > 0 and not e.faded and E.Overlap(a.x, a.y, a.half, a.half, e.x, e.y, e.half, e.half) then
				a.dead = true
				self:Damage(e, a.dmg)
			end
		end
		if not a.dead and not self:Blocked(a.x, a.y, a.half) then keep[#keep + 1] = a end
	end
	self.arrows = keep
	local left = {}
	for _, b in ipairs(self.bombs) do
		b.t = b.t - dt
		if b.t <= 0 then self:Explode(b) else left[#left + 1] = b end
	end
	self.bombs = left
	if h.shield then
		h.shield = h.shield - dt
		if h.shield <= 0 then h.shield = nil end
	end
	if h.vanish then
		h.vanish = h.vanish - dt
		if h.vanish <= 0 then h.vanish = nil end
	end
	for _, e in ipairs(room.enemies) do
		if e.frozen and e.stun <= 0 then e.frozen = nil end
	end
end
