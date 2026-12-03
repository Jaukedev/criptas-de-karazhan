-- La ventana: la sala con píxel-art (Media/Atlas.tga), un panel con piso, vida y minimapa, y el
-- teclado tomado solo mientras juegas. Todas las texturas se crean una vez y se reusan.

local _, ns = ...
ns = ns or {}
local C, E, A = ns.Core, ns.Engine, ns.ATLAS
local UI = {}
ns.UI = UI

local TS = 32 -- píxeles por baldosa (el atlas está a la misma escala: se ve nítido)
local PAD = 16
local SIDE = 150
local floor = math.floor

local F = CreateFrame("Frame", "CriptasDeKarazhanFrame", UIParent, "BackdropTemplate")
UI.frame = F
F:SetSize(PAD + E.W * TS + 12 + SIDE + PAD, E.H * TS + PAD * 2 + 30)
if F.SetBackdrop then
	F:SetBackdrop({
		bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
		edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Gold-Border",
		tile = true, tileSize = 32, edgeSize = 32, insets = { left = 11, right = 12, top = 12, bottom = 11 },
	})
end
local header = F:CreateTexture(nil, "ARTWORK")
header:SetTexture("Interface\\DialogFrame\\UI-DialogBox-Header")
header:SetSize(320, 64)
header:SetPoint("TOP", 0, 12)
local title = F:CreateFontString(nil, "OVERLAY", "GameFontNormal")
title:SetPoint("TOP", header, "TOP", 0, -14)
title:SetText("Criptas de Karazhan")
local close = CreateFrame("Button", nil, F, "UIPanelCloseButton")
close:SetPoint("TOPRIGHT", -4, -4)
F:SetPoint("CENTER", 0, 40)
F:SetFrameStrata("HIGH")
F:SetMovable(true)
F:EnableMouse(true)
F:RegisterForDrag("LeftButton")
F:SetScript("OnDragStart", F.StartMoving)
F:SetScript("OnDragStop", function(self)
	self:StopMovingOrSizing()
	local p, _, rp, x, y = self:GetPoint()
	if ns.db then ns.db.window = { p, rp, x, y } end
end)
F:Hide()
if UISpecialFrames then table.insert(UISpecialFrames, "CriptasDeKarazhanFrame") end

local board = CreateFrame("Frame", nil, F)
board:SetSize(E.W * TS, E.H * TS)
board:SetPoint("BOTTOMLEFT", PAD, PAD)
UI.board = board
local function placeBoard(dx, dy)
	board:ClearAllPoints()
	board:SetPoint("BOTTOMLEFT", PAD + (dx or 0), PAD + (dy or 0))
end

-- Sprites del atlas --------------------------------------------------------------------------

local CELL, INSET = A.cell / A.size, 0.5 / A.size
local function setSprite(t, name, flipX, flipY)
	local i = ns.SPRITES[name]
	local col, row = i % A.cols, floor(i / A.cols)
	local l, r, tp, b = col * CELL + INSET, (col + 1) * CELL - INSET, row * CELL + INSET, (row + 1) * CELL - INSET
	if flipX then l, r = r, l end
	if flipY then tp, b = b, tp end
	t:SetTexture(A.file, nil, nil, "NEAREST")
	t:SetTexCoord(l, r, tp, b)
end
UI.SetSprite = setSprite

-- Baldosas: dos capas por casilla (suelo y lo que va encima), creadas una vez.
local tiles = {}
local function tileTex(tx, ty)
	local k = ty * 100 + tx
	local t = tiles[k]
	if not t then
		t = { base = board:CreateTexture(nil, "BACKGROUND"), over = board:CreateTexture(nil, "BORDER") }
		for _, tex in pairs(t) do
			tex:SetSize(TS, TS)
			tex:SetPoint("TOPLEFT", (tx - 1) * TS, -(ty - 1) * TS)
		end
		tiles[k] = t
	end
	return t
end

local DOOR_AT = {}
for dir, d in pairs(E.DIRS) do DOOR_AT[d.ty * 100 + d.tx] = dir end

-- Tono de cada bioma sobre suelo y muros (mismo arte, otra atmósfera)
local BIOME_TINT = {
	{ 1, 1, 1 }, { 0.72, 0.86, 1 }, { 1, 0.86, 0.66 }, { 1, 0.76, 0.94 }, { 0.7, 0.76, 1 }, { 0.78, 0.58, 1 },
}

local hazards = {} -- baldosas animadas de la sala (pinchos y runas)
local function drawTiles(g)
	local room = g.room
	local tint = BIOME_TINT[E.BiomeIndex(g.depth)]
	wipe(hazards)
	for ty = 1, E.H do
		for tx = 1, E.W do
			local t, c = tileTex(tx, ty), room.tiles[ty][tx]
			t.over:Hide()
			t.over:SetVertexColor(1, 1, 1)
			if c == "#" then setSprite(t.base, "wall")
			elseif c == "D" then
				local dir = DOOR_AT[ty * 100 + tx]
				local open = room.cleared
				if dir == "N" or dir == "S" then setSprite(t.base, open and "openH" or "doorH", false, dir == "S")
				else setSprite(t.base, open and "openV" or "doorV", dir == "E", false) end
			elseif c == ">" then setSprite(t.base, "stairs")
			elseif c == "~" then setSprite(t.base, "water", (tx + ty) % 2 == 0)
			else
				setSprite(t.base, ((tx * 7 + ty * 13 + room.x * 3 + room.y * 5) % 9 == 0) and "floor2" or "floor1")
				if c == "P" then setSprite(t.over, "pillar"); t.over:Show()
				elseif c == "^" or c == "*" then hazards[#hazards + 1] = { t.over, c }; t.over:Show() end
			end
			if c == "~" then t.base:SetVertexColor(1, 1, 1) else t.base:SetVertexColor(tint[1], tint[2], tint[3]) end
		end
	end
end

local function drawHazards(g)
	local up, rune = g:SpikesUp(), g:RuneState()
	for _, hz in ipairs(hazards) do
		local tex, c = hz[1], hz[2]
		if c == "^" then setSprite(tex, up and "spikesUp" or "spikesDown")
		else
			setSprite(tex, "fireRune")
			if rune == "burn" then tex:SetVertexColor(1, 1, 1); tex:SetAlpha(1)
			elseif rune == "warn" then tex:SetVertexColor(1, 0.6, 0.3); tex:SetAlpha(0.6 + 0.4 * math.abs(math.sin(g.time * 14)))
			else tex:SetVertexColor(0.5, 0.4, 0.4); tex:SetAlpha(0.6) end
		end
	end
end

-- Cosas que se mueven: un pool de texturas reusadas cada cuadro
local pool, used = {}, 0
local function sprite(name, x, y, size, flipX, flipY, layer)
	used = used + 1
	local t = pool[used]
	if not t then
		t = board:CreateTexture(nil, "ARTWORK")
		pool[used] = t
	end
	t:SetDrawLayer(layer or "ARTWORK")
	setSprite(t, name, flipX, flipY)
	t:ClearAllPoints()
	t:SetPoint("TOPLEFT", (x - size / 2) * TS, -(y - size / 2) * TS)
	t:SetSize(size * TS, size * TS)
	t:SetVertexColor(1, 1, 1)
	t:SetAlpha(1)
	t:Show()
	return t
end

local function bar(x, y, w, frac)
	used = used + 1
	local t = pool[used]
	if not t then
		t = board:CreateTexture(nil, "ARTWORK")
		pool[used] = t
	end
	t:SetDrawLayer("OVERLAY")
	t:SetColorTexture(frac and 0.9 or 0.15, frac and 0.15 or 0.02, frac and 0.15 or 0.02, 1)
	t:ClearAllPoints()
	t:SetPoint("TOPLEFT", x * TS, -y * TS)
	t:SetSize(math.max(1, w * (frac or 1) * TS), 3)
	t:SetVertexColor(1, 1, 1)
	t:SetAlpha(1)
	t:Show()
end

-- Velo para cambiar de sala, aviso grande, y la pantalla de derrota
local fadeTex = board:CreateTexture(nil, "OVERLAY")
fadeTex:SetAllPoints()
fadeTex:SetColorTexture(0, 0, 0, 1)
fadeTex:SetAlpha(0)
local shade = board:CreateTexture(nil, "OVERLAY")
shade:SetAllPoints()
shade:SetColorTexture(0, 0, 0, 0.72)
local msg = board:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
msg:SetPoint("CENTER")
local banner = board:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
banner:SetPoint("TOP", 0, -24)

-- barra del jefe, arriba de la sala
local bossBg = board:CreateTexture(nil, "OVERLAY")
bossBg:SetColorTexture(0.1, 0.02, 0.05, 0.85)
bossBg:SetSize(E.W * TS - 80, 10)
bossBg:SetPoint("TOP", 0, -8)
local bossFill = board:CreateTexture(nil, "OVERLAY")
bossFill:SetColorTexture(0.75, 0.15, 0.85, 1)
bossFill:SetPoint("TOPLEFT", bossBg, "TOPLEFT", 1, -1)
bossFill:SetHeight(8)
local bossName = board:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
bossName:SetPoint("TOP", bossBg, "BOTTOM", 0, -2)

-- Panel lateral ------------------------------------------------------------------------------

local side = CreateFrame("Frame", nil, F)
side:SetSize(SIDE, E.H * TS)
side:SetPoint("BOTTOMLEFT", board, "BOTTOMRIGHT", 12, 0)
local depthText = side:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
depthText:SetPoint("TOPLEFT", 4, -4)
local biomeText = side:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
biomeText:SetPoint("TOPRIGHT", -2, -8)
local hearts = {}
local function heart(i)
	if not hearts[i] then
		local t = side:CreateTexture(nil, "ARTWORK")
		t:SetSize(24, 24)
		t:SetPoint("TOPLEFT", 2 + ((i - 1) % 5) * 26, -30 - floor((i - 1) / 5) * 26)
		hearts[i] = t
	end
	return hearts[i]
end
local killsText = side:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
killsText:SetPoint("TOPLEFT", 4, -92)
local bestText = side:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
bestText:SetPoint("TOPLEFT", 4, -110)

local MAP_CELL, MAP_GAP = 14, 3
local mapBox = CreateFrame("Frame", nil, side)
mapBox:SetSize(SIDE, 130)
mapBox:SetPoint("TOPLEFT", 0, -132)
local mapBg = mapBox:CreateTexture(nil, "BACKGROUND")
mapBg:SetAllPoints()
mapBg:SetColorTexture(0, 0, 0, 0.35)
local mapCells = {}
local help = side:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
help:SetPoint("BOTTOMLEFT", 4, 4)
help:SetWidth(SIDE - 8)
help:SetJustifyH("LEFT")
help:SetText("WASD o flechas: moverte\nEspacio o J: espada\nLimpia cada sala para abrir sus puertas. El jefe guarda la escalera.\nEsc: cerrar (la partida espera)")

local function drawMap(g)
	local n = 0
	local cx, cy = g.room.x, g.room.y
	for _, r in pairs(g.rooms) do
		-- se ve lo visitado y las salas de al lado de lo visitado
		local known = r.visited
		if not known then
			for dir in pairs(r.doors) do
				local d = E.DIRS[dir]
				local o = g.rooms[(r.x + d.dx) .. "," .. (r.y + d.dy)]
				if o and o.visited then known = true end
			end
		end
		local px, py = (r.x - cx) * (MAP_CELL + MAP_GAP), (r.y - cy) * (MAP_CELL + MAP_GAP)
		if known and math.abs(px) < SIDE / 2 - MAP_CELL and math.abs(py) < 65 - MAP_CELL / 2 then
			n = n + 1
			local t = mapCells[n]
			if not t then
				t = mapBox:CreateTexture(nil, "ARTWORK")
				t:SetSize(MAP_CELL, MAP_CELL)
				mapCells[n] = t
			end
			t:ClearAllPoints()
			t:SetPoint("CENTER", mapBox, "CENTER", px, -py)
			if r == g.room then t:SetColorTexture(1, 0.82, 0.3)
			elseif r.kind == "boss" then t:SetColorTexture(0.6, 0.25, 0.85)
			elseif r.cleared then t:SetColorTexture(0.55, 0.52, 0.6)
			elseif r.visited then t:SetColorTexture(0.75, 0.2, 0.2)
			else t:SetColorTexture(0.22, 0.2, 0.26) end
			t:Show()
		end
	end
	for i = n + 1, #mapCells do mapCells[i]:Hide() end
end

-- Dibujo ------------------------------------------------------------------------------------

local game, tiledFor, tiledCleared
local input = {}
local attackQueued = false
local fade, shake, bannerFor = 0, 0, 0

-- Cómo se ve cada enemigo: sprite, tamaño (en baldosas), tono, y si mira hacia el héroe
local LOOK = {
	slime = { "slime", 1 }, bat = { "bat", 1, nil, false, 8 }, skel = { "skel", 1 }, ghost = { "ghost", 1 },
	hound = { "hound", 1.1, nil, true }, wisp = { "wisp", 0.9 }, archer = { "archer", 1 }, mage = { "mage", 1 },
	bigslime = { "slime", 1.5, { 0.5, 0.95, 0.9 } },
	slimeking = { "slime", 2.1, { 0.85, 0.5, 1 } },
	cellarlord = { "hound", 2.0, { 0.75, 0.35, 0.35 }, true },
	librarian = { "mage", 1.9, { 1, 0.85, 0.4 } },
	dancer = { "skel", 1.5, { 1, 0.6, 0.9 } },
	astrologer = { "mage", 2.0, { 0.7, 0.55, 1 } },
}
local ELITE_TINT = { fast = { 0.5, 1, 0.5 }, armored = { 0.6, 0.7, 1 }, vampiric = { 1, 0.35, 0.35 }, explosive = { 1, 0.7, 0.2 } }
local SHOT_TINT = { arrow = { 1, 0.85, 0.5 }, arcane = { 0.9, 0.6, 1 } }

function UI.Draw()
	local g = game
	if not g then return end
	if tiledFor ~= g.room or tiledCleared ~= g.room.cleared or g.room.tiles[6][8] == ">" then
		drawTiles(g)
		tiledFor, tiledCleared = g.room, g.room.cleared
	end
	drawHazards(g)
	used = 0
	local h, t = g.hero, g.time
	for _, m in ipairs(g.marks) do
		local tex = sprite("fireRune", m.x, m.y, m.r * 2, false, false, "BORDER")
		tex:SetVertexColor(1, 0.25, 0.25)
		tex:SetAlpha(0.35 + 0.65 * (1 - m.t / m.total))
	end
	for _, p in ipairs(g.room.pickups) do
		sprite("heart", p.x, p.y - 0.08 * math.sin(t * 5), 0.6)
	end
	local boss
	for _, e in ipairs(g.room.enemies) do
		local look = LOOK[e.kind]
		local frame = (floor((t + e.x * 0.3) * (look[5] or 4)) % 2) + 1
		local name = look[1]
		if e.kind == "dancer" and e.variant == 2 then name = "archer" end
		if name == "wisp" then frame = e.state == "fuse" and (floor(t * 12) % 2 + 1) or 1 end
		local size = look[2] * (e.state == "fuse" and (1 + e.t * 0.5) or 1)
		if e.elite then
			local aura = sprite("orb", e.x, e.y, size * 1.7, false, false, "BORDER")
			local c = ELITE_TINT[e.elite]
			aura:SetVertexColor(c[1], c[2], c[3])
			aura:SetAlpha(0.45 + 0.2 * math.sin(t * 6))
		end
		local flip = look[4] and (h.x < e.x) or (not look[4] and not e.boss and h.x < e.x)
		local tex = sprite(name .. frame, e.x, e.y - (size - 1) * 0.1, size, flip)
		local c = look[3] or (e.elite and ELITE_TINT[e.elite])
		if c then tex:SetVertexColor(c[1], c[2], c[3]) end
		if e.faded then tex:SetAlpha(0.3) end
		if e.tele and floor(t * 16) % 2 == 0 then tex:SetVertexColor(1, 1, 1); tex:SetAlpha(1) end
		if e.state == "dizzy" then tex:SetAlpha(0.6 + 0.4 * math.sin(t * 20)) end
		if e.stun > 0 then tex:SetVertexColor(1, 0.45, 0.45) end
		if e.boss then boss = boss or e
		elseif e.hp < e.maxHp then
			local w = e.half * 2
			bar(e.x - e.half, e.y - size / 2 - 0.08, w)
			bar(e.x - e.half, e.y - size / 2 - 0.08, w, e.hp / e.maxHp)
		end
	end
	for _, s in ipairs(g.shots) do
		local tex = sprite("orb", s.x, s.y, 0.7, false, false, "OVERLAY")
		local c = SHOT_TINT[s.tint] or SHOT_TINT.arcane
		tex:SetVertexColor(c[1], c[2], c[3])
	end
	-- barra del jefe (si hay dos, la suma)
	if boss then
		local hp, maxHp = 0, 0
		for _, e in ipairs(g.room.enemies) do if e.boss then hp, maxHp = hp + e.hp, maxHp + e.maxHp end end
		bossFill:SetWidth(math.max(1, (E.W * TS - 82) * hp / maxHp))
		bossName:SetText(E.MOBS[boss.kind].name)
	end
	bossBg:SetShown(boss ~= nil)
	bossFill:SetShown(boss ~= nil)
	bossName:SetShown(boss ~= nil)
	-- el héroe parpadea mientras es invulnerable
	if not (h.invuln > 0 and floor(h.invuln * 12) % 2 == 0) then
		local step = h.moving and (floor(h.walk * 8) % 2 + 1) or 1
		local name = h.fy == 1 and "heroDown" or h.fy == -1 and "heroUp" or "heroSide"
		sprite(name .. step, h.x, h.y - 0.12, 1, h.fx == -1)
	end
	local sx, sy = g:SwordBox()
	if sx then
		if h.fx ~= 0 then sprite("swordR", sx, sy, 1, h.fx < 0, false, "OVERLAY")
		else sprite("swordD", sx, sy, 1, false, h.fy < 0, "OVERLAY") end
	end
	for i = used + 1, #pool do pool[i]:Hide() end

	-- panel
	depthText:SetText(("Piso %d"):format(g.depth))
	biomeText:SetText(g:Biome().name)
	for i = 1, h.maxHp / 2 do
		local tex = heart(i)
		setSprite(tex, h.hp >= i * 2 and "heart" or h.hp == i * 2 - 1 and "heartHalf" or "heartEmpty")
		tex:Show()
	end
	killsText:SetText(("Derrotados: %d"):format(g.kills))
	bestText:SetText(("Récord: piso %d"):format(math.max(ns.db and ns.db.best or 0, g.depth)))
	drawMap(g)

	local paused = InCombatLockdown()
	shade:SetShown(g.over or paused)
	msg:SetShown(g.over or paused)
	if g.over then
		msg:SetText(("Caíste en el piso %d\n\n|cffffffffR para volver a bajar|r"):format(g.depth))
	elseif paused then
		msg:SetText("En combate: la cripta espera")
	end
	fadeTex:SetAlpha(math.max(0, fade / 0.25))
	banner:SetShown(bannerFor > 0)
	banner:SetAlpha(math.min(1, bannerFor))
	placeBoard(shake > 0 and (math.random(5) - 3) or 0, shake > 0 and (math.random(5) - 3) or 0)
end

local function say(text, secs)
	banner:SetText(text)
	bannerFor = secs or 1.5
end

local function onEvent(ev)
	local name = ev[1]
	if name == "room" then fade = 0.25
	elseif name == "floor" then fade = 0.25; say(ev[3] and ("Piso %d\n|cffd0b0ff%s|r"):format(ev[2], ev[3]) or ("Piso %d"):format(ev[2]), 2.2)
	elseif name == "boss" then say(ev[2], 1.8)
	elseif name == "hurt" then shake = 0.15
	elseif name == "clear" then if game.room.kind ~= "start" then say("¡Sala despejada!", 1.2) end
	elseif name == "stairs" then say("La escalera se abre", 2)
	elseif name == "dead" and ns.db then
		ns.db.runs = ns.db.runs + 1
		if game.depth > ns.db.best then ns.db.best = game.depth end
	end
end

function UI.NewGame()
	game = E.New(math.random(1, 2147483000))
	UI.game = game
	attackQueued = false
	tiledFor = nil
	for _, ev in ipairs(game:Events()) do onEvent(ev) end
	UI.Draw()
end

-- Teclas: atajos temporales (override bindings) solo con la ventana abierta y fuera de
-- combate, como Asedio. Se sueltan al cerrar y antes del combate.
local KEYS = {
	W = "up", UP = "up", S = "down", DOWN = "down", A = "left", LEFT = "left", D = "right", RIGHT = "right",
	SPACE = "attack", J = "attack", R = "restart",
}
local keyBtn = CreateFrame("Button", "CriptasDeKarazhanKeys", UIParent)
keyBtn:RegisterForClicks("AnyDown", "AnyUp")
keyBtn:SetScript("OnClick", function(_, key, down) UI.Press(key, down ~= false) end)
local heldKey = {}

function UI.Press(key, down)
	if key == "ESCAPE" then if down then F:Hide() end return end
	local a = KEYS[key]
	if not a then return end
	if a == "attack" then
		if down then attackQueued = true end
	elseif a == "restart" then
		if down and game and game.over then UI.NewGame() end
	else
		input[a] = down or nil
		heldKey[a] = down and key or nil
	end
end

local bound = false
function UI.Bind(on)
	if on == bound or InCombatLockdown() or not SetOverrideBindingClick then return end
	bound = on
	ClearOverrideBindings(keyBtn)
	if not on then wipe(input); return end
	for key in pairs(KEYS) do SetOverrideBindingClick(keyBtn, true, key, "CriptasDeKarazhanKeys", key) end
	SetOverrideBindingClick(keyBtn, true, "ESCAPE", "CriptasDeKarazhanKeys", "ESCAPE")
end

local acc = 0
F:SetScript("OnUpdate", function(_, dt)
	if not game then return end
	dt = math.min(dt, 0.25)
	-- por si no llega el "soltar" de una tecla
	for a, key in pairs(heldKey) do
		if IsKeyDown and not IsKeyDown(key) then input[a], heldKey[a] = nil, nil end
	end
	fade, shake, bannerFor = math.max(0, fade - dt), math.max(0, shake - dt), math.max(0, bannerFor - dt)
	if not InCombatLockdown() then
		acc = acc + dt
		while acc >= E.DT do
			acc = acc - E.DT
			input.attack = attackQueued
			attackQueued = false
			game:Step(input)
			for _, ev in ipairs(game:Events()) do onEvent(ev) end
		end
	end
	UI.Draw()
	UI.Bind(not InCombatLockdown())
end)

F:SetScript("OnShow", function()
	local w = ns.db and ns.db.window
	if w and w[1] then
		F:ClearAllPoints()
		F:SetPoint(w[1], UIParent, w[2], w[3], w[4])
	end
	if not game then UI.NewGame() end
end)
F:SetScript("OnHide", function()
	UI.Bind(false)
	wipe(input)
	wipe(heldKey)
end)

-- En combate la ventana se cierra: el teclado no se puede soltar con seguridad en combate.
C.On("PLAYER_REGEN_DISABLED", function() if F:IsShown() then F:Hide() end end)

function UI.Toggle()
	if F:IsShown() then F:Hide()
	elseif InCombatLockdown() then C.Say("termina el combate primero.")
	else F:Show() end
end

if _G.SalaDeJuegos then
	SalaDeJuegos.Register({
		id = "criptas", name = "Criptas de Karazhan", icon = "Interface\\Icons\\INV_Misc_Bone_HumanSkull_01",
		desc = "Roguelite: baja sala por sala por las criptas sin fondo",
		open = function() if not F:IsShown() then UI.Toggle() end end,
		store = function() return ns.db end,
		status = function()
			if game and not game.over and game.depth > 1 then return ("Criptas: piso %d"):format(game.depth) end
		end,
	})
end
