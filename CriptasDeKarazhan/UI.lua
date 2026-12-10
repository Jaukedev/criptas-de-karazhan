-- La ventana: la sala con píxel-art (Media/Atlas.tga), un panel con piso, vida y minimapa, y el
-- teclado tomado solo mientras juegas. Todas las texturas se crean una vez y se reusan.

local _, ns = ...
ns = ns or {}
local L = ns.L
local C, E, A = ns.Core, ns.Engine, ns.ATLAS
local UI = {}
ns.UI = UI

local TS = 32 -- píxeles por baldosa (el atlas está a la misma escala: se ve nítido)
local PAD = 16
local SIDE = 150
local floor = math.floor

local F = CreateFrame("Frame", "CriptasDeKarazhanFrame", UIParent, "BackdropTemplate")
UI.frame = F
local FOOT = 18 -- línea de ayuda abajo
F:SetSize(PAD + E.W * TS + 12 + SIDE + PAD, E.H * TS + PAD * 2 + 30 + FOOT)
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
title:SetText(L["Criptas de Karazhan"])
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
board:SetPoint("BOTTOMLEFT", PAD, PAD + FOOT)
UI.board = board
local function placeBoard(dx, dy)
	board:ClearAllPoints()
	board:SetPoint("BOTTOMLEFT", PAD + (dx or 0), PAD + FOOT + (dy or 0))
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
			elseif c == "C" then setSprite(t.base, "wallCracked")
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
		t:SetSize(22, 22)
		t:SetPoint("TOPLEFT", 2 + ((i - 1) % 6) * 23, -26 - floor((i - 1) / 6) * 23)
		hearts[i] = t
	end
	return hearts[i]
end

-- oro, llaves y bombas
local res = {}
for i, name in ipairs({ "coin", "key", "bomb" }) do
	local t = side:CreateTexture(nil, "ARTWORK")
	t:SetSize(18, 18)
	t:SetPoint("TOPLEFT", (i - 1) * 50, -96)
	setSprite(t, name)
	local s = side:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	s:SetPoint("LEFT", t, "RIGHT", 1, 0)
	res[name] = s
end

-- barras de maná y de experiencia
local function sideBar(y, h, r, g, b)
	local bg = side:CreateTexture(nil, "ARTWORK")
	bg:SetColorTexture(0, 0, 0, 0.5)
	bg:SetSize(SIDE - 4, h)
	bg:SetPoint("TOPLEFT", 2, y)
	local fill = side:CreateTexture(nil, "OVERLAY")
	fill:SetColorTexture(r, g, b, 1)
	fill:SetPoint("TOPLEFT", bg, "TOPLEFT", 0, 0)
	fill:SetHeight(h)
	return fill
end
local manaFill = sideBar(-118, 10, 0.25, 0.5, 1)
local manaText = side:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
manaText:SetPoint("TOP", side, "TOPLEFT", SIDE / 2, -117)
local xpFill = sideBar(-132, 5, 0.85, 0.7, 0.2)
local levelText = side:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
levelText:SetPoint("TOPLEFT", 4, -139)

-- objeto activo y reliquias, con descripción al pasar el ratón
local function tip(owner, title, color, text, extra)
	if not GameTooltip then return end
	GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
	GameTooltip:SetText(("|cff%s%s|r"):format(color or "ffffff", title))
	GameTooltip:AddLine(text, 1, 1, 1, true)
	if extra then GameTooltip:AddLine(extra, 0.6, 0.6, 0.6, true) end
	GameTooltip:Show()
end
local function hideTip() if GameTooltip then GameTooltip:Hide() end end
local function slot(size, x, y)
	local b = CreateFrame("Frame", nil, side)
	b:SetSize(size, size)
	b:SetPoint("TOPLEFT", x, y)
	b:EnableMouse(true)
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetAllPoints()
	b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	b.edge = b:CreateTexture(nil, "BACKGROUND")
	b.edge:SetPoint("TOPLEFT", -1, 1)
	b.edge:SetPoint("BOTTOMRIGHT", 1, -1)
	b:SetScript("OnEnter", function(self) if self.show then self.show(self) end end)
	b:SetScript("OnLeave", hideTip)
	return b
end
local activeSlot = slot(30, 2, -156)
local activeCost = side:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
activeCost:SetPoint("BOTTOMRIGHT", activeSlot, "BOTTOMRIGHT", 0, 1)
local relicSlots = {}
local function relicSlot(i)
	if not relicSlots[i] then
		relicSlots[i] = slot(17, 37 + ((i - 1) % 6) * 19, -156 - floor((i - 1) / 6) * 19)
	end
	return relicSlots[i]
end
local function relicTip(self)
	local r = E.RELIC[self.id]
	local rar = E.RARITY[r.rarity]
	local set = r.set and E.SETS[r.set]
	tip(self, r.name, rar.color, r.text, rar.name .. (set and (" · " .. set.name .. ": " .. set.text) or ""))
end

-- compañeros de expedición: arriba a la izquierda del tablero
local teamText = board:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
teamText:SetPoint("TOPLEFT", 6, -6)
teamText:SetJustifyH("LEFT")
teamText:SetAlpha(0.85)
local killsText = side:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
killsText:SetPoint("TOPLEFT", 4, -234)

local MAP_CELL, MAP_GAP, MAP_H = 14, 3, 100
local mapBox = CreateFrame("Frame", nil, side)
mapBox:SetSize(SIDE, MAP_H)
mapBox:SetPoint("BOTTOMLEFT", 0, 0)
local mapBg = mapBox:CreateTexture(nil, "BACKGROUND")
mapBg:SetAllPoints()
mapBg:SetColorTexture(0, 0, 0, 0.35)
local mapCells = {}
local MAP_COLOR = { treasure = { 0.95, 0.8, 0.2 }, shop = { 0.3, 0.8, 0.35 }, shrine = { 0.4, 0.75, 1 }, secret = { 0.8, 0.4, 1 } }
local help = F:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
help:SetPoint("BOTTOMLEFT", PAD, PAD - 2)
help:SetText(L["WASD mover · Espacio espada · Q objeto · E bomba · 1/2/3 mejora · P pausa · Esc cerrar"])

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
		if g.hero.has.map then known = true end
		if r.kind == "secret" and not (r.visited or r.found or g.hero.has.seer) then known = false end
		local px, py = (r.x - cx) * (MAP_CELL + MAP_GAP), (r.y - cy) * (MAP_CELL + MAP_GAP)
		if known and math.abs(px) < SIDE / 2 - MAP_CELL and math.abs(py) < MAP_H / 2 - MAP_CELL / 2 then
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
			elseif MAP_COLOR[r.kind] then local c = MAP_COLOR[r.kind]; t:SetColorTexture(c[1], c[2], c[3])
			elseif r.challenge and not r.cleared then t:SetColorTexture(0.9, 0.45, 0.1)
			elseif r.cleared then t:SetColorTexture(0.55, 0.52, 0.6)
			elseif r.visited then t:SetColorTexture(0.75, 0.2, 0.2)
			else t:SetColorTexture(0.22, 0.2, 0.26) end
			t:Show()
		end
	end
	for i = n + 1, #mapCells do mapCells[i]:Hide() end
end

-- Dibujo ------------------------------------------------------------------------------------

local game, tiledFor, tiledCleared, lastDust
local ROBE = { 0.62, 0.4, 0.9 } -- túnica arcana sin clase
local function serverTime() return GetServerTime and GetServerTime() or time() end
local parts, floaters, dying = {}, {}, {} -- efectos: partículas, números de daño, enemigos que mueren
local hitstop, gamePaused = 0, false
local function opt(k)
	local o = ns.db and ns.db.opts
	if not o then return k ~= "colorblind" end
	return o[k]
end
local input = {}
local queued = {} -- teclas de un toque (espada, objeto, bomba) hasta el próximo paso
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

local function hex(c) return tonumber(c:sub(1, 2), 16) / 255, tonumber(c:sub(3, 4), 16) / 255, tonumber(c:sub(5, 6), 16) / 255 end
local function near(h, p) return (h.x - p.x) ^ 2 + (h.y - p.y) ^ 2 < 4 end

-- iconos del juego (reliquias en el suelo) y textos (precios, nombres), también reusados
local icons, labels = {}, {}
local iconsUsed, labelsUsed = 0, 0
local function icon(path, x, y, size)
	iconsUsed = iconsUsed + 1
	local t = icons[iconsUsed]
	if not t then
		t = board:CreateTexture(nil, "ARTWORK")
		t:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		icons[iconsUsed] = t
	end
	t:SetTexture("Interface\\Icons\\" .. path)
	t:ClearAllPoints()
	t:SetPoint("TOPLEFT", (x - size / 2) * TS, -(y - size / 2) * TS)
	t:SetSize(size * TS, size * TS)
	t:Show()
end
local function label(text, x, y)
	labelsUsed = labelsUsed + 1
	local s = labels[labelsUsed]
	if not s then
		s = board:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		labels[labelsUsed] = s
	end
	s:ClearAllPoints()
	s:SetPoint("TOP", board, "TOPLEFT", x * TS, -y * TS)
	s:SetText(text)
	s:SetAlpha(1)
	s:Show()
end

-- cartas para elegir mejora (teclas 1, 2, 3 o clic)
local cardTitle = board:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
cardTitle:SetPoint("TOP", 0, -48)
cardTitle:SetText(L["¡Subes de nivel! Elige una mejora"])
local cards = {}
for i = 1, 3 do
	local c = CreateFrame("Button", nil, board, "BackdropTemplate")
	c:SetSize(140, 150)
	c:SetPoint("CENTER", (i - 2) * 152, -12)
	c:SetFrameLevel(board:GetFrameLevel() + 10)
	if c.SetBackdrop then
		c:SetBackdrop({
			bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
			tile = true, tileSize = 16, edgeSize = 16, insets = { left = 4, right = 4, top = 4, bottom = 4 },
		})
		c:SetBackdropColor(0.08, 0.05, 0.12, 0.95)
		c:SetBackdropBorderColor(1, 0.82, 0)
	end
	c.icon = c:CreateTexture(nil, "ARTWORK")
	c.icon:SetSize(40, 40)
	c.icon:SetPoint("TOP", 0, -14)
	c.name = c:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	c.name:SetPoint("TOP", c.icon, "BOTTOM", 0, -8)
	c.text = c:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	c.text:SetPoint("TOP", c.name, "BOTTOM", 0, -6)
	c.text:SetWidth(124)
	local key = c:CreateFontString(nil, "OVERLAY", "GameFontDisable")
	key:SetPoint("BOTTOM", 0, 10)
	key:SetText(("[%d]"):format(i))
	c:SetScript("OnClick", function() if game then game:Choose(i) end end)
	c:Hide()
	cards[i] = c
end

-- sombras, enemigos que mueren, partículas, números de daño y (modo daltónico) nombre del élite
local function shadow(x, y, w)
	local t = sprite("orb", x, y, w, false, false, "BORDER")
	t:SetVertexColor(0, 0, 0)
	t:SetAlpha(0.35)
	t:ClearAllPoints()
	t:SetSize(w * TS, w * 0.4 * TS)
	t:SetPoint("CENTER", board, "TOPLEFT", x * TS, -y * TS)
end

local function drawFx(g)
	local h = g.hero
	shadow(h.x, h.y + 0.38, 0.8)
	for _, e in ipairs(g.room.enemies) do
		local look = LOOK[e.kind]
		shadow(e.x, e.y + e.half + (e.fly and 0.35 or 0.05), look[2] * (e.fly and 0.5 or 0.8))
		if opt("colorblind") and e.elite then label(("|cffffffff%s|r"):format(E.AFFIX_NAME[e.elite]), e.x, e.y - look[2] / 2 - 0.55) end
	end
	for _, d in ipairs(dying) do
		local look = LOOK[d.kind]
		local name = (d.kind == "dancer" and d.variant == 2) and "archer" or look[1]
		local grow = 1 + (0.3 - d.t)
		local tex = sprite(name .. "1", d.x, d.y, look[2] * grow, false, false, "ARTWORK")
		tex:SetVertexColor(1, 1, 1)
		tex:SetAlpha(d.t / 0.3)
	end
	for _, p in ipairs(parts) do
		local tex = sprite("orb", p.x, p.y, p.size, false, false, "OVERLAY")
		tex:SetVertexColor(p.r, p.g, p.b)
		tex:SetAlpha(p.t / p.life)
	end
	for _, f in ipairs(floaters) do
		label(f.text, f.x, f.y)
		labels[labelsUsed]:SetAlpha(math.min(1, f.t * 2))
	end
end

-- El panel lateral (aparte de UI.Draw: el Lua de WoW deja 60 upvalues por función)
local function drawPanel(g, h)
	depthText:SetText((L["Piso %d"]):format(g.depth))
	biomeText:SetText(g:Biome().name)
	for i = 1, #hearts > h.maxHp / 2 and #hearts or h.maxHp / 2 do
		local tex = heart(i)
		setSprite(tex, h.hp >= i * 2 and "heart" or h.hp == i * 2 - 1 and "heartHalf" or "heartEmpty")
		tex:SetShown(i <= h.maxHp / 2)
	end
	res.coin:SetText(h.gold)
	res.key:SetText(h.keys)
	res.bomb:SetText(h.bombs)
	manaFill:SetWidth(math.max(1, (SIDE - 4) * math.min(1, h.mana / h.maxMana)))
	manaText:SetText((L["Maná %d/%d"]):format(h.mana, h.maxMana))
	xpFill:SetWidth(math.max(1, (SIDE - 4) * h.xp / E.XpNeed(h.level)))
	levelText:SetText((L["Nivel %d  |cff999999%d/%d px|r"]):format(h.level, floor(h.xp), E.XpNeed(h.level)))
	if activeSlot.id ~= h.active then
		activeSlot.id = h.active
		local A = h.active and E.ACTIVES[h.active]
		activeSlot.icon:SetTexture(A and ("Interface\\Icons\\" .. A.icon) or nil)
		activeSlot.edge:SetColorTexture(1, 0.82, 0, A and 1 or 0)
		activeSlot.show = A and function(self) tip(self, A.name .. " (Q)", "ffd100", A.text, (L["Cuesta %d de maná"]):format(A.cost)) end
	end
	activeCost:SetText(h.active and math.max(1, E.ACTIVES[h.active].cost - (h.has.cheapMana and 1 or 0)) or "")
	for i = 1, math.max(#h.relics, #relicSlots) do
		local id, s = h.relics[i], relicSlot(i)
		if s.id ~= id then
			s.id = id
			if id then
				local r = E.RELIC[id]
				s.icon:SetTexture("Interface\\Icons\\" .. r.icon)
				s.edge:SetColorTexture(hex(E.RARITY[r.rarity].color))
				s.show = relicTip
			end
		end
		s:SetShown(id ~= nil)
	end
	if g.team then
		killsText:SetText((L["Equipo · puntaje %d"]):format(ns.Party.Score(g.team)))
		local lines = {}
		for _, m in ipairs(g.team.members) do
			local t = g.team.mates[m.name]
			if t then
				lines[#lines + 1] = t.over and (L["|cff808080%s · caído en el piso %d|r"]):format(m.name, t.depth)
					or (L["%s · piso %d · %d/%d"]):format(m.name, t.depth, t.hp, t.maxHp)
			end
		end
		teamText:SetText(table.concat(lines, "\n"))
	elseif g.mode then
		killsText:SetText((L["%s · puntaje %d"]):format(ns.Rank.MODES[g.mode], ns.Rank.Score(g)))
	else
		killsText:SetText((L["Derrotados %d · Récord: piso %d"]):format(g.kills, math.max(ns.db and ns.db.best or 0, g.depth)))
	end
	teamText:SetShown(g.team ~= nil)
	drawMap(g)
 end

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
	iconsUsed, labelsUsed = 0, 0
	for _, p in ipairs(g.room.pickups) do
		local k, bob = p.kind, 0.08 * math.sin(t * 5 + p.x)
		if k == "chest" then
			sprite(p.lock == "locked" and "chestLocked" or p.lock == "cursed" and "chestCursed" or "chest", p.x, p.y, 1)
		elseif k == "chestOpen" then sprite("chestOpen", p.x, p.y, 1)
		elseif k == "altar" or k == "altarUsed" then
			local tex = sprite("altar", p.x, p.y, 1.1)
			if k == "altarUsed" then tex:SetVertexColor(0.45, 0.45, 0.5) end
			if k == "altar" and near(h, p) then label(L["|cff80c0ffSantuario|r: da 1 corazón, recibe una mejora"], p.x, p.y + 0.9) end
		elseif k == "relic" or k == "active" then
			local item = k == "relic" and E.RELIC[p.id] or E.ACTIVES[p.id]
			local color = k == "relic" and E.RARITY[item.rarity].color or "ffd100"
			sprite("altar", p.x, p.y + 0.35, 0.9, false, false, "BORDER")
			local glow = sprite("orb", p.x, p.y - 0.3 + bob, 1.2, false, false, "BORDER")
			glow:SetVertexColor(hex(color))
			glow:SetAlpha(0.55)
			icon(item.icon, p.x, p.y - 0.3 + bob, 0.62)
			if near(h, p) and not p.price then label(("|cff%s%s|r\n%s"):format(color, item.name, item.text), p.x, p.y + 1.05) end
		else
			sprite(k, p.x, p.y + bob, k == "coin" and 0.5 or 0.6)
		end
		if p.price then
			local price = g:Price(p)
			label((L["%s%d oro|r"]):format(h.gold >= price and "|cffffd100" or "|cffff5050", price), p.x, p.y + 0.75)
		end
	end
	for _, b in ipairs(g.bombs) do
		local tex = sprite("bomb", b.x, b.y, 0.8)
		if b.t < 0.6 and floor(t * 14) % 2 == 0 then tex:SetVertexColor(1, 0.4, 0.4) end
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
		if e.t < 0.35 and not e.faded then tex:SetAlpha(0.2 + e.t / 0.35 * 0.8) end -- aparece
		if e.tele and floor(t * 16) % 2 == 0 then tex:SetVertexColor(1, 1, 1); tex:SetAlpha(1) end
		if e.state == "dizzy" then tex:SetAlpha(0.6 + 0.4 * math.sin(t * 20)) end
		if e.stun > 0 then tex:SetVertexColor(1, 0.45, 0.45) end
		if e.frozen then tex:SetVertexColor(0.5, 0.8, 1) end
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
	for _, a in ipairs(g.arrows) do
		local tex = sprite("orb", a.x, a.y, a.tint == "beam" and 0.8 or 0.55, false, false, "OVERLAY")
		if a.tint == "beam" then tex:SetVertexColor(1, 1, 0.75) else tex:SetVertexColor(0.6, 1, 0.5) end
	end
	if h.shield then
		local aura = sprite("orb", h.x, h.y - 0.1, 1.6, false, false, "BORDER")
		aura:SetVertexColor(1, 0.9, 0.4)
		aura:SetAlpha(0.4 + 0.2 * math.sin(t * 8))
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
		local view = h.fy == 1 and "Down" or h.fy == -1 and "Up" or "Side"
		local race = ns.Meta.RACE[g.race or "human"] or ns.Meta.RACES[1]
		local size = race.size or 1
		local c = g.class and ns.Meta.CLASS[g.class] and ns.Meta.CLASS[g.class].color or ROBE
		local y = h.y - 0.12 - (size - 1) * 0.3
		sprite("robe" .. view .. step, h.x, y, size, h.fx == -1):SetVertexColor(c[1], c[2], c[3])
		local body = sprite(race.id .. view .. step, h.x, y, size, h.fx == -1)
		if h.vanish then body:SetAlpha(0.35); pool[used - 1]:SetAlpha(0.35) end
	end
	-- compañeros de expedición en esta misma sala: espectros con su nombre
	if g.team then
		for _, w in ipairs(ns.Party.Here(g.team)) do
			local m = w.m
			local race = ns.Meta.RACE[m.race] or ns.Meta.RACES[1]
			local c = ns.Meta.CLASS[m.class] and ns.Meta.CLASS[m.class].color or ROBE
			local y = m.y - 0.12 - ((race.size or 1) - 1) * 0.3
			local robe = sprite("robeDown1", m.x, y, race.size or 1)
			robe:SetVertexColor(c[1], c[2], c[3])
			robe:SetAlpha(0.45)
			sprite(race.id .. "Down1", m.x, y, race.size or 1):SetAlpha(0.45)
			label("|cffccccff" .. w.name .. "|r", m.x, m.y - 0.9)
		end
	end
	local sx, sy = g:SwordBox()
	if sx then
		if h.fx ~= 0 then sprite("swordR", sx, sy, 1, h.fx < 0, false, "OVERLAY")
		else sprite("swordD", sx, sy, 1, false, h.fy < 0, "OVERLAY") end
	end
	drawFx(g)
	for i = used + 1, #pool do pool[i]:Hide() end
	for i = iconsUsed + 1, #icons do icons[i]:Hide() end
	for i = labelsUsed + 1, #labels do labels[i]:Hide() end

	drawPanel(g, h)

	-- elegir mejora al subir de nivel
	for i, c in ipairs(cards) do
		local u = g.choice and E.UPGRADES[g.choice[i]]
		if u then
			c.icon:SetTexture("Interface\\Icons\\" .. u.icon)
			c.name:SetText(u.name)
			c.text:SetText(u.text)
		end
		c:SetShown(u ~= nil)
	end
	local paused = InCombatLockdown()
	shade:SetShown(g.over or paused or gamePaused or g.choice ~= nil)
	msg:SetShown(g.over or paused or gamePaused)
	cardTitle:SetShown(g.choice ~= nil and not paused)
	if g.over then
		local team = g.team and (L["\n|cffffd100Equipo: %d puntos%s|r"]):format(ns.Party.Score(g.team), ns.Party.AllOver(g.team) and "" or L[" (siguen bajando)"]) or ""
		msg:SetText((L["Caíste en el piso %d\n|cffb48cff+%d de polvo arcano|r%s\n\n|cffffffffR para volver al campamento|r"]):format(g.depth, lastDust or 0, team))
	elseif paused then
		msg:SetText(L["En combate: la cripta espera"])
	elseif gamePaused then
		msg:SetText(L["Pausa\n\n|cffffffffP para seguir|r"])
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

-- Pulido: sonidos, partículas, números de daño, pausa al golpear, sombras y pistas -------------

-- sonidos del propio juego (si un nombre no existe en esta versión, prueba el siguiente)
local SOUNDS = {
	coin = { "LOOT_WINDOW_COIN_SOUND" }, chest = { "IG_BACKPACK_OPEN" }, relic = { "UI_EPICLOOT_TOAST", "IG_QUEST_LIST_COMPLETE" },
	level = { "UI_LEVEL_UP", "LEVELUP", "IG_QUEST_LIST_COMPLETE" }, boss = { "RAID_WARNING" }, stairs = { "READY_CHECK" },
	dead = { "IG_QUEST_FAILED" }, ach = { "UI_ALERT_ACHIEVEMENT", "ACHIEVEMENT_MENU_OPEN" }, buy = { "MONEY_FRAME_OPEN" },
	clear = { "IG_SPELLBOOK_CLOSE" }, secret = { "IG_PLAYER_INVITE" }, click = { "IG_MAINMENU_OPTION_CHECKBOX_ON" },
	pause = { "IG_MAINMENU_OPEN" },
}
local function sound(key)
	if not (PlaySound and SOUNDKIT) or not opt("sound") then return end
	for _, n in ipairs(SOUNDS[key] or {}) do
		if SOUNDKIT[n] then PlaySound(SOUNDKIT[n], "SFX"); return end
	end
end
UI.Sound = sound

local function burst(x, y, n, r, g, b, speed)
	for i = 1, n do
		local a = math.random() * 6.283
		local v = (speed or 3) * (0.4 + math.random() * 0.8)
		parts[#parts + 1] = { x = x, y = y, vx = math.cos(a) * v, vy = math.sin(a) * v, t = 0.45, life = 0.45, r = r, g = g, b = b, size = 0.18 + math.random() * 0.14 }
	end
end
local function floatText(x, y, text)
	floaters[#floaters + 1] = { x = x, y = y, t = 0.8, text = text }
end

local function stepFx(dt)
	local keep = {}
	for _, p in ipairs(parts) do
		p.t = p.t - dt
		p.x, p.y = p.x + p.vx * dt, p.y + p.vy * dt
		p.vx, p.vy = p.vx * 0.9, p.vy * 0.9
		if p.t > 0 then keep[#keep + 1] = p end
	end
	parts = keep
	keep = {}
	for _, f in ipairs(floaters) do
		f.t, f.y = f.t - dt, f.y - dt * 1.2
		if f.t > 0 then keep[#keep + 1] = f end
	end
	floaters = keep
	keep = {}
	for _, d in ipairs(dying) do
		d.t = d.t - dt
		if d.t > 0 then keep[#keep + 1] = d end
	end
	dying = keep
end

-- pistas para quien juega por primera vez (cada una sale una sola vez)
local hintText = board:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
hintText:SetPoint("BOTTOM", 0, 10)
hintText:SetWidth(E.W * TS - 40)
local hintBg = board:CreateTexture(nil, "OVERLAY")
hintBg:SetColorTexture(0, 0, 0, 0.6)
hintBg:SetPoint("TOPLEFT", hintText, "TOPLEFT", -8, 5)
hintBg:SetPoint("BOTTOMRIGHT", hintText, "BOTTOMRIGHT", 8, -5)
local hintFor = 0
local HINTS = {
	start = L["Muévete con WASD o las flechas. Espacio o J: espada."],
	locked = L["La sala se cerró: derrota a todos los enemigos para abrir las puertas."],
	clear = L["¡Puertas abiertas! Busca la sala del jefe: es la morada del mapa."],
	pickup = L["Q usa tu objeto (gasta maná, la barra azul) · E pone una bomba."],
	boss = L["El jefe guarda la escalera al piso siguiente."],
	stairs = L["Pisa la escalera para bajar. Bajando curas 1 corazón."],
	cracked = L["Ese muro agrietado esconde algo: ponle una bomba con E."],
	shop = L["Tienda: toca lo que quieras comprar. El precio está en oro."],
	treasure = L["Sala del tesoro: toma lo que hay en el pedestal."],
	shrine = L["Santuario: das 1 corazón de vida a cambio de una mejora."],
	level = L["¡Subes de nivel! Elige una mejora con 1, 2 o 3."],
	pause = L["P pausa la partida. Esc cierra la ventana y la partida espera."],
}
local function hint(id)
	local db = ns.db
	if not db or not db.hints or db.hints[id] or not HINTS[id] then return end
	db.hints[id] = true
	hintText:SetText(HINTS[id])
	hintFor = 6
end
UI.Hint = hint

local function polish(ev)
	local name, g = ev[1], game
	if name == "hit" then
		local e, crit, dmg = ev[2], ev[3], ev[4]
		burst(e.x, e.y, crit and 8 or 4, 1, crit and 0.85 or 1, crit and 0.3 or 1)
		if dmg then floatText(e.x, e.y - e.half - 0.2, (crit and "|cffffd100%s!|r" or "%s"):format(floor(dmg * 10 + 0.5) / 10)) end
		hitstop = 0.05
	elseif name == "kill" then
		local e = ev[2]
		burst(e.x, e.y, e.boss and 30 or 10, 0.85, 0.75, 1, e.boss and 5 or 3)
		dying[#dying + 1] = { kind = e.kind, x = e.x, y = e.y, t = 0.3, variant = e.variant }
	elseif name == "boom" then
		burst(ev[2], ev[3], 14, 1, 0.6, 0.2, 5)
	elseif name == "hurt" then
		burst(g.hero.x, g.hero.y, 6, 1, 0.25, 0.25)
	elseif name == "pickup" then
		local k = ev[2].kind
		sound((k == "coin") and "coin" or "click")
		hint("pickup")
	elseif name == "chest" then sound("chest")
	elseif name == "relic" then sound("relic")
	elseif name == "level" then sound("level"); hint("level")
	elseif name == "boss" then sound("boss"); hint("boss")
	elseif name == "stairs" then sound("stairs"); hint("stairs")
	elseif name == "dead" then sound("dead")
	elseif name == "buy" then sound("buy")
	elseif name == "secret" then sound("secret")
	elseif name == "locked" then hint("locked")
	elseif name == "clear" then if g.room.kind ~= "start" then sound("clear"); hint("clear") end
	elseif name == "room" then
		local r = g.room
		hint(r.kind)
		for _, d in pairs(E.DIRS) do if r.tiles[d.ty][d.tx] == "C" then hint("cracked") end end
		if g.depth == 1 and r.dist and r.dist >= 2 then hint("pause") end
	end
end

local function onEvent(ev)
	local name = ev[1]
	polish(ev)
	if ns.db then
		for _, a in ipairs(ns.Meta.OnEvent(ns.db, game, ev)) do say((L["|cffffd100Logro: %s|r\n%s"]):format(a.name, a.text), 2.5) end
	end
	if name == "room" or name == "floor" then UI.Save() end
	if name == "room" then fade = 0.25
	elseif name == "floor" then fade = 0.25; say(ev[3] and (L["Piso %d\n|cffd0b0ff%s|r"]):format(ev[2], ev[3]) or (L["Piso %d"]):format(ev[2]), 2.2)
	elseif name == "boss" then say(ev[2], 1.8)
	elseif name == "hurt" then if opt("shake") then shake = 0.15 end
	elseif name == "clear" then if game.room.kind ~= "start" then say(L["¡Sala despejada!"], 1.2) end
	elseif name == "stairs" then say(L["La escalera se abre"], 2)
	elseif name == "relic" then
		local r = E.RELIC[ev[2]]
		say(("|cff%s%s|r"):format(E.RARITY[r.rarity].color, r.name), 2)
	elseif name == "set" then say((L["Conjunto completo\n|cff1eff00%s|r"]):format(ev[2]), 2.5)
	elseif name == "secret" then tiledFor = nil; say(L["¡Un pasaje secreto!"], 1.8)
	elseif name == "phoenix" then say(L["|cffff8000La Pluma de Fénix arde: revives|r"], 2.2)
	elseif name == "challenge" then say(L["|cffff9020Sala de desafío|r"], 1.5)
	elseif name == "chest" and ev[2] == "cursed" then say(L["|cffa335eeCofre maldito|r"], 1.2)
	elseif name == "pickup" and ev[2].kind == "active" then say((L["|cffffd100%s|r (Q)"]):format(E.ACTIVES[ev[2].id].name), 2)
	elseif name == "dead" and ns.db then
		ns.db.runs = ns.db.runs + 1
		lastDust = ns.Meta.EndRun(ns.db, game)
		local changed = ns.Rank.Submit(ns.db, game, C.Me(), serverTime())
		if ns.Net then ns.Net.Announce(changed) end
		if game.depth > ns.db.best then ns.db.best = game.depth end
	end
end

-- El campamento: elegir raza y clase, gastar polvo arcano, ver logros y bestiario ------------------

local Meta = ns.Meta
local menu = CreateFrame("Frame", nil, board)
menu:SetAllPoints()
menu:SetFrameLevel(board:GetFrameLevel() + 20)
menu:EnableMouse(true)
menu:Hide()
local menuBg = menu:CreateTexture(nil, "BACKGROUND")
menuBg:SetAllPoints()
menuBg:SetColorTexture(0.04, 0.03, 0.07, 0.96)
local function text(parent, font, point, x, y)
	local s = parent:CreateFontString(nil, "OVERLAY", font)
	s:SetPoint(point, x, y)
	s:SetJustifyH(point:find("LEFT") and "LEFT" or "CENTER")
	return s
end
local menuTitle = text(menu, "GameFontNormalLarge", "TOP", 0, -8)
menuTitle:SetText(L["El campamento"])
local dustText = text(menu, "GameFontHighlight", "TOPRIGHT", -10, -10)
local raceText = text(menu, "GameFontHighlightSmall", "TOP", 0, -100)
local classText = text(menu, "GameFontHighlightSmall", "TOP", 0, -168)

local db = function() return ns.db or Meta.Init({}) end
local refreshMenu

local function hover(b, f)
	b:EnableMouse(true)
	b:SetScript("OnEnter", f)
	b:SetScript("OnLeave", hideTip)
end

local raceBtns = {}
for i, r in ipairs(Meta.RACES) do
	local b = CreateFrame("Button", nil, menu)
	b:SetSize(50, 56)
	b:SetPoint("TOPLEFT", 22 + (i - 1) * 56, -32)
	b.sel = b:CreateTexture(nil, "BACKGROUND")
	b.sel:SetAllPoints()
	b.sel:SetColorTexture(1, 0.82, 0, 0.25)
	b.robe = b:CreateTexture(nil, "ARTWORK")
	b.robe:SetSize(44, 44)
	b.robe:SetPoint("TOP", 0, -2)
	setSprite(b.robe, "robeDown1")
	b.body = b:CreateTexture(nil, "OVERLAY")
	b.body:SetAllPoints(b.robe)
	setSprite(b.body, r.id .. "Down1")
	local name = text(b, "GameFontHighlightSmall", "BOTTOM", 0, 0)
	name:SetText(r.name)
	name:SetWidth(56)
	name:SetHeight(10)
	b:SetScript("OnClick", function() db().race = r.id; refreshMenu() end)
	hover(b, function(self) tip(self, r.name, "ffd100", r.text) end)
	raceBtns[i] = b
end

local classBtns = {}
for i, c in ipairs(Meta.CLASSES) do
	local b = CreateFrame("Button", nil, menu)
	b:SetSize(40, 40)
	b:SetPoint("TOP", (i - 3) * 56, -122)
	b.sel = b:CreateTexture(nil, "BACKGROUND")
	b.sel:SetPoint("TOPLEFT", -3, 3)
	b.sel:SetPoint("BOTTOMRIGHT", 3, -3)
	b.sel:SetColorTexture(c.color[1], c.color[2], c.color[3], 0.9)
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetAllPoints()
	b.icon:SetTexture("Interface\\Icons\\" .. c.icon)
	b.lock = text(b, "NumberFontNormal", "BOTTOMRIGHT", 0, 1)
	b:SetScript("OnClick", function()
		local d = db()
		if Meta.ClassOpen(d, c.id) then d.class = c.id; refreshMenu() end
	end)
	hover(b, function(self)
		local d = db()
		local A = E.ACTIVES[c.active]
		tip(self, c.name, "ffd100", c.text, Meta.ClassOpen(d, c.id) and (L["Empieza con "] .. A.name) or (L["Se desbloquea con %d de polvo arcano"]):format(Meta.UNLOCK[c.id].cost))
	end)
	classBtns[i] = b
end

local unlockTitle = text(menu, "GameFontNormalSmall", "TOPLEFT", 12, -178)
unlockTitle:SetText(L["Desbloqueos (clic para comprar)"])
local unlockBtns = {}
for i, u in ipairs(Meta.UNLOCKS) do
	local b = CreateFrame("Button", nil, menu)
	b:SetSize(226, 15)
	b:SetPoint("TOPLEFT", 12 + floor((i - 1) / 7) * 234, -192 - ((i - 1) % 7) * 15)
	b.text = text(b, "GameFontHighlightSmall", "LEFT", 0, 0)
	b:SetScript("OnClick", function() if Meta.Buy(db(), u.id) then refreshMenu() end end)
	hover(b, function(self) tip(self, u.name, "b48cff", u.text, (L["Cuesta %d de polvo arcano"]):format(u.cost)) end)
	unlockBtns[i] = b
end

local achBtn = CreateFrame("Button", nil, menu)
achBtn:SetSize(150, 16)
achBtn:SetPoint("BOTTOMLEFT", 12, 34)
achBtn.text = text(achBtn, "GameFontNormalSmall", "LEFT", 0, 0)
hover(achBtn, function(self)
	local d = db()
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	GameTooltip:SetText((L["Logros (+%d de polvo cada uno)"]):format(Meta.ACH_DUST))
	for _, a in ipairs(Meta.ACHIEVEMENTS) do
		local done = d.ach[a.id]
		GameTooltip:AddDoubleLine(a.name, a.text, done and 0.3 or 0.6, done and 1 or 0.6, done and 0.3 or 0.6, 0.8, 0.8, 0.8)
	end
	GameTooltip:Show()
end)
local beastBtn = CreateFrame("Button", nil, menu)
beastBtn:SetSize(150, 16)
beastBtn:SetPoint("BOTTOMLEFT", 170, 34)
beastBtn.text = text(beastBtn, "GameFontNormalSmall", "LEFT", 0, 0)
beastBtn.text:SetText(L["Bestiario"])
hover(beastBtn, function(self)
	local d = db()
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	GameTooltip:SetText(L["Bestiario"])
	for kind, m in pairs(E.MOBS) do
		local b = d.beast[kind]
		if b then GameTooltip:AddDoubleLine(m.name, (L["visto %d · derrotado %d"]):format(b.seen, b.kills), 1, 1, 1, 0.7, 0.7, 0.7)
		else GameTooltip:AddDoubleLine("???", L["sin ver"], 0.5, 0.5, 0.5, 0.5, 0.5, 0.5) end
	end
	GameTooltip:Show()
end)
local statsText = text(menu, "GameFontDisableSmall", "BOTTOMRIGHT", -12, 37)

local go = CreateFrame("Button", nil, menu, "UIPanelButtonTemplate")
go:SetSize(220, 24)
go:SetPoint("BOTTOM", 0, 6)
go:SetText(L["Bajar a las criptas (Espacio)"])
go:SetScript("OnClick", function() UI.NewGame() end)

-- Opciones: sonido, sacudida, modo daltónico, escala de la ventana, aviso en los vuelos
local OPTIONS = {
	{ id = "sound", name = L["Sonidos"] },
	{ id = "shake", name = L["Sacudir la pantalla al recibir daño"] },
	{ id = "colorblind", name = L["Modo daltónico (nombre sobre los élites)"] },
	{ id = "flight", name = L["Sugerir una partida al volar"] },
	{ id = "realm", name = L["Ranking del reino (canal oculto)"] },
	{ id = "scale", name = L["Tamaño de la ventana"] },
}
local SCALES = { 0.8, 0.9, 1, 1.15, 1.3 }
local optPanel = CreateFrame("Frame", nil, menu, "BackdropTemplate")
optPanel:SetSize(300, 172)
optPanel:SetPoint("CENTER")
optPanel:SetFrameLevel(menu:GetFrameLevel() + 10)
optPanel:EnableMouse(true)
if optPanel.SetBackdrop then
	optPanel:SetBackdrop({
		bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		tile = true, tileSize = 16, edgeSize = 16, insets = { left = 4, right = 4, top = 4, bottom = 4 },
	})
	optPanel:SetBackdropColor(0.06, 0.04, 0.1, 0.98)
end
optPanel:Hide()
local optTitle = text(optPanel, "GameFontNormal", "TOP", 0, -10)
optTitle:SetText(L["Opciones"])
local optRows = {}
local function refreshOptions()
	local o = db().opts
	for i, row in ipairs(optRows) do
		local id = OPTIONS[i].id
		local v = o[id]
		local val = id == "scale" and ("%d%%"):format(v * 100) or (v and L["|cff1eff00sí|r"] or "|cffff5050no|r")
		row.text:SetText(("%s: %s"):format(OPTIONS[i].name, val))
	end
	F:SetScale(o.scale or 1)
end
for i, o in ipairs(OPTIONS) do
	local b = CreateFrame("Button", nil, optPanel)
	b:SetSize(280, 18)
	b:SetPoint("TOPLEFT", 12, -28 - (i - 1) * 18)
	b.text = text(b, "GameFontHighlightSmall", "LEFT", 0, 0)
	b:SetScript("OnClick", function()
		local opts = db().opts
		if o.id == "scale" then
			local nextScale = SCALES[1]
			for j, s in ipairs(SCALES) do if math.abs(s - (opts.scale or 1)) < 0.01 then nextScale = SCALES[j % #SCALES + 1] end end
			opts.scale = nextScale
		else
			opts[o.id] = not opts[o.id]
		end
		sound("click")
		refreshOptions()
	end)
	optRows[i] = b
end
local optClose = CreateFrame("Button", nil, optPanel, "UIPanelButtonTemplate")
optClose:SetSize(90, 20)
optClose:SetPoint("BOTTOM", 0, 8)
optClose:SetText(L["Listo"])
optClose:SetScript("OnClick", function() optPanel:Hide() end)
local optBtn = CreateFrame("Button", nil, menu)
optBtn:SetSize(70, 16)
optBtn:SetPoint("TOPLEFT", 10, -10)
optBtn.text = text(optBtn, "GameFontNormalSmall", "LEFT", 0, 0)
optBtn.text:SetText(L["Opciones"])
optBtn:SetScript("OnClick", function() refreshOptions(); optPanel:SetShown(not optPanel:IsShown()) end)
UI.RefreshOptions = refreshOptions

-- Cripta del Día y de la Semana, y el ranking (del reino y de la hermandad; sin ranking mundial)
local Rank = ns.Rank
local dayBtn = CreateFrame("Button", nil, menu, "UIPanelButtonTemplate")
dayBtn:SetSize(118, 24)
dayBtn:SetPoint("BOTTOMLEFT", 8, 6)
dayBtn:SetText(L["Cripta del Día"])
dayBtn:SetScript("OnClick", function() UI.NewGame("day") end)
hover(dayBtn, function(self) tip(self, L["Cripta del Día"], "ffd100", L["La misma cripta para todos hoy, sin desbloqueos: compite en el ranking del reino y de tu hermandad."], L["Tu puntaje se comprueba volviendo a jugar tu partida."]) end)
local weekBtn = CreateFrame("Button", nil, menu, "UIPanelButtonTemplate")
weekBtn:SetSize(118, 24)
weekBtn:SetPoint("BOTTOMRIGHT", -8, 6)
weekBtn:SetText(L["Cripta Semanal"])
weekBtn:SetScript("OnClick", function() UI.NewGame("week") end)
hover(weekBtn, function(self) tip(self, L["Cripta de la Semana"], "ffd100", L["La misma cripta para todos esta semana (de lunes a domingo)."]) end)

local rankPanel = CreateFrame("Frame", nil, menu, "BackdropTemplate")
rankPanel:SetSize(360, 250)
rankPanel:SetPoint("CENTER")
rankPanel:SetFrameLevel(menu:GetFrameLevel() + 10)
rankPanel:EnableMouse(true)
if rankPanel.SetBackdrop then
	rankPanel:SetBackdrop({
		bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		tile = true, tileSize = 16, edgeSize = 16, insets = { left = 4, right = 4, top = 4, bottom = 4 },
	})
	rankPanel:SetBackdropColor(0.06, 0.04, 0.1, 0.98)
end
rankPanel:Hide()
local rankTab = "day"
local rankTitle = text(rankPanel, "GameFontNormal", "TOP", 0, -10)
local rankNote = text(rankPanel, "GameFontDisableSmall", "BOTTOM", 0, 34)
local rankRows = {}
for i = 1, Rank.TOP do
	rankRows[i] = text(rankPanel, "GameFontHighlightSmall", "TOPLEFT", 14, -52 - (i - 1) * 16)
end
local OK_ICON = "|TInterface\\RaidFrame\\ReadyCheck-Ready:12|t"
local WAIT_ICON = "|TInterface\\RaidFrame\\ReadyCheck-Waiting:12|t"
function UI.RefreshRanking()
	if not rankPanel:IsShown() then return end
	local d = db()
	local rk = Rank.Init(d, serverTime())
	local board = rk[rankTab]
	rankTitle:SetText(rankTab == "guild" and L["Hermandad (mejor partida de la temporada)"] or Rank.MODES[rankTab])
	local top = Rank.Top(board)
	for i, row in ipairs(rankRows) do
		local r = top[i]
		if r then
			local e = r.e
			local race, class = Meta.RACE[e.race], Meta.CLASS[e.class]
			local crown = i == 1 and "|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_1:12|t " or ""
			local c = class and class.color or { 1, 1, 1 }
			row:SetText((L["%2d. %s|cff%02x%02x%02x%s|r  %d pts · piso %d · %s %s"]):format(i, crown, c[1] * 255, c[2] * 255, c[3] * 255, r.name,
				e.score, e.depth, race and race.name or "", e.verified and OK_ICON or (rankTab ~= "guild" and WAIT_ICON or "")))
		else
			row:SetText(i == 1 and L["|cff808080Nadie todavía. ¡Sé el primero!|r"] or "")
		end
	end
	rankNote:SetText(rankTab == "guild" and (L["La temporada se reinicia cada 30 días. Corona para el primero."])
		or (OK_ICON .. L[" verificado volviendo a jugar la partida · "] .. WAIT_ICON .. L[" comprobando"]))
end
for i, t in ipairs({ { "day", L["Día"] }, { "week", L["Semana"] }, { "guild", L["Hermandad"] } }) do
	local b = CreateFrame("Button", nil, rankPanel, "UIPanelButtonTemplate")
	b:SetSize(100, 20)
	b:SetPoint("TOPLEFT", 14 + (i - 1) * 112, -26)
	b:SetText(t[2])
	b:SetScript("OnClick", function() rankTab = t[1]; UI.RefreshRanking() end)
end
local rankClose = CreateFrame("Button", nil, rankPanel, "UIPanelButtonTemplate")
rankClose:SetSize(90, 20)
rankClose:SetPoint("BOTTOM", 0, 8)
rankClose:SetText(L["Cerrar"])
rankClose:SetScript("OnClick", function() rankPanel:Hide() end)
local rankBtn = CreateFrame("Button", nil, menu)
rankBtn:SetSize(70, 16)
rankBtn:SetPoint("TOPLEFT", 82, -10)
rankBtn.text = text(rankBtn, "GameFontNormalSmall", "LEFT", 0, 0)
rankBtn.text:SetText(L["Rankings"])
rankBtn:SetScript("OnClick", function()
	optPanel:Hide()
	rankPanel:SetShown(not rankPanel:IsShown())
	UI.RefreshRanking()
	if ns.Net then ns.Net.Hello() end
end)
UI.rankPanel = rankPanel

-- Expedición en equipo (Party.lua): todos bajan por la misma cripta y se ven como espectros
local Party = ns.Party
local teamPanel = CreateFrame("Frame", nil, menu, "BackdropTemplate")
teamPanel:SetSize(300, 190)
teamPanel:SetPoint("CENTER")
teamPanel:SetFrameLevel(menu:GetFrameLevel() + 10)
teamPanel:EnableMouse(true)
if teamPanel.SetBackdrop then
	teamPanel:SetBackdrop({
		bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		tile = true, tileSize = 16, edgeSize = 16, insets = { left = 4, right = 4, top = 4, bottom = 4 },
	})
	teamPanel:SetBackdropColor(0.06, 0.04, 0.1, 0.98)
end
teamPanel:Hide()
local teamTitle = text(teamPanel, "GameFontNormal", "TOP", 0, -10)
local teamNote = text(teamPanel, "GameFontDisableSmall", "TOP", 0, -28)
local teamRows = {}
for i = 1, Party.MAX do teamRows[i] = text(teamPanel, "GameFontHighlightSmall", "TOPLEFT", 16, -48 - (i - 1) * 16) end
local teamAct = CreateFrame("Button", nil, teamPanel, "UIPanelButtonTemplate")
teamAct:SetSize(120, 22)
teamAct:SetPoint("BOTTOMLEFT", 14, 10)
local teamClose = CreateFrame("Button", nil, teamPanel, "UIPanelButtonTemplate")
teamClose:SetSize(120, 22)
teamClose:SetPoint("BOTTOMRIGHT", -14, 10)
teamClose:SetText(L["Cerrar"])
teamClose:SetScript("OnClick", function() teamPanel:Hide() end)

local function mine() local o = Meta.Options(db()); return o.race, o.class end
local function who(m) return ("%s · %s %s"):format(m.name, Meta.RACE[m.race].name, Meta.CLASS[m.class].name) end

function UI.RefreshParty()
	for _, r in ipairs(teamRows) do r:SetText("") end
	local act
	if Party.lobby then
		teamTitle:SetText(L["Tu expedición"])
		teamNote:SetText(#Party.lobby.list < 2 and L["Esperando a tu grupo..."] or L["Todos bajan por la misma cripta"])
		for i, m in ipairs(Party.lobby.list) do teamRows[i]:SetText(who(m)) end
		act = #Party.lobby.list >= 2 and { L["Empezar"], function() UI.StartTeam(Party.Start(math.random(1, 2147483000))) end }
			or { L["Cancelar"], Party.Leave }
	elseif Party.joined then
		teamTitle:SetText(L["Expedición de "] .. Party.joined)
		teamNote:SetText(L["Esperando a que empiece..."])
		act = { L["Salir"], Party.Leave }
	elseif Party.invite then
		teamTitle:SetText(Party.invite .. L[" abrió una expedición"])
		teamNote:SetText(L["Bajan juntos por la misma cripta, sin desbloqueos"])
		act = { L["Unirme"], function() Party.Join(mine()) end }
	else
		teamTitle:SetText(L["Expedición en equipo"])
		teamNote:SetText(IsInGroup and IsInGroup() and L["De 2 a 5 de tu grupo"] or L["Necesitas estar en un grupo"])
		act = { L["Abrir"], function() Party.Open(mine()) end }
	end
	teamAct:SetText(act[1])
	teamAct:SetScript("OnClick", function() act[2](); UI.RefreshParty() end)
	if Party.invite and not menu:IsShown() and not Party.session then say(Party.invite .. L[" abrió una expedición"], 3) end
end

local teamBtn = CreateFrame("Button", nil, menu)
teamBtn:SetSize(80, 16)
teamBtn:SetPoint("TOPLEFT", 160, -10)
teamBtn.text = text(teamBtn, "GameFontNormalSmall", "LEFT", 0, 0)
teamBtn.text:SetText(L["Expedición"])
teamBtn:SetScript("OnClick", function()
	optPanel:Hide()
	rankPanel:Hide()
	UI.RefreshParty()
	teamPanel:SetShown(not teamPanel:IsShown())
end)
UI.teamPanel = teamPanel

-- Empieza mi partida de la expedición
function UI.StartTeam(s)
	if not s then return end
	teamPanel:Hide()
	if not F:IsShown() and not InCombatLockdown() then F:Show() end
	UI.NewGame(nil, s)
	C.Say(L["expedición en marcha: "] .. #s.members .. L[" bajando por la misma cripta."])
end

function refreshMenu()
	local d = db()
	if not Meta.ClassOpen(d, d.class) then d.class = d.realClass end
	local opts = Meta.Options(d)
	local race, class = Meta.RACE[opts.race], Meta.CLASS[opts.class]
	dustText:SetText((L["|cffb48cffPolvo arcano: %d|r"]):format(d.dust))
	for i, b in ipairs(raceBtns) do
		local r = Meta.RACES[i]
		b.sel:SetShown(r.id == opts.race)
		b.robe:SetVertexColor(class.color[1], class.color[2], class.color[3])
	end
	raceText:SetText((L["|cffffd100%s|r · %s"]):format(race.name, race.text))
	for i, b in ipairs(classBtns) do
		local c = Meta.CLASSES[i]
		local open = Meta.ClassOpen(d, c.id)
		b.sel:SetShown(c.id == opts.class)
		b.icon:SetDesaturated(not open)
		b.lock:SetText(open and "" or Meta.UNLOCK[c.id].cost)
	end
	classText:SetText((L["|cffffd100%s|r · %s"]):format(class.name, class.text))
	for i, b in ipairs(unlockBtns) do
		local u = Meta.UNLOCKS[i]
		local owned = d.unlocks[u.id] or (u.class and u.id == d.realClass)
		local color = owned and "|cff1eff00" or d.dust >= u.cost and "|cffffffff" or "|cff808080"
		b.text:SetText(("%s%s|r  %s"):format(color, u.name, owned and L["· tuyo"] or ("(" .. u.cost .. ")")))
	end
	local n = 0
	for _ in pairs(d.ach) do n = n + 1 end
	achBtn.text:SetText((L["Logros %d/%d"]):format(n, #Meta.ACHIEVEMENTS))
	local goal = Meta.NextGoal(d)
	statsText:SetText((L["Partidas %d · Piso más hondo %d%s"]):format(d.stats.runs, d.stats.deepest,
		goal and (L[" · Próximo: "] .. goal.name) or ""))
end

function UI.ShowMenu()
	game = nil
	UI.game = nil
	if ns.db then ns.db.save = nil end
	side:Hide()
	shade:Hide()
	msg:Hide()
	for _, c in ipairs(cards) do c:Hide() end
	cardTitle:Hide()
	bossBg:Hide(); bossFill:Hide(); bossName:Hide()
	for i = 1, #pool do pool[i]:Hide() end
	for i = 1, #icons do icons[i]:Hide() end
	for i = 1, #labels do labels[i]:Hide() end
	refreshMenu()
	menu:Show()
end

-- Guardar la partida a medias (al cambiar de sala, al cerrar la ventana y al salir del juego)
function UI.Save()
	if ns.db and game and not game.over and not game.team then ns.db.save = Meta.Snapshot(game) end
end

-- mode: nil (partida libre), "day" o "week" (misma semilla para todos, sin desbloqueos, se graba)
function UI.NewGame(mode, team)
	menu:Hide()
	side:Show()
	gamePaused = false
	local opts = ns.Meta.Options(ns.db or ns.Meta.Init({}))
	if team then
		game = ns.Party.Game(team, opts.race, opts.class)
	elseif mode then
		local period = ns.Rank.Period(mode, serverTime())
		game = E.New(ns.Rank.Seed(mode, period), ns.Rank.Options(opts.race, opts.class))
		game.mode, game.period, game.rec = mode, period, {}
	else
		game = E.New(math.random(1, 2147483000), opts)
	end
	UI.game = game
	UI.Save()
	wipe(queued)
	tiledFor = nil
	for _, ev in ipairs(game:Events()) do onEvent(ev) end
	hint("start")
	UI.Draw()
end

-- Teclas: atajos temporales (override bindings) solo con la ventana abierta y fuera de
-- combate, como Asedio. Se sueltan al cerrar y antes del combate.
local KEYS = {
	W = "up", UP = "up", S = "down", DOWN = "down", A = "left", LEFT = "left", D = "right", RIGHT = "right",
	SPACE = "attack", J = "attack", ENTER = "attack", R = "restart", P = "pause", Q = "active", E = "bomb",
	["1"] = "choose", ["2"] = "choose", ["3"] = "choose",
}
local keyBtn = CreateFrame("Button", "CriptasDeKarazhanKeys", UIParent)
keyBtn:RegisterForClicks("AnyDown", "AnyUp")
keyBtn:SetScript("OnClick", function(_, key, down) UI.Press(key, down ~= false) end)
local heldKey = {}

function UI.Press(key, down)
	if key == "ESCAPE" then if down then F:Hide() end return end
	local a = KEYS[key]
	if not a then return end
	if a == "pause" then
		if down and game and not game.over then gamePaused = not gamePaused; sound("pause") end
		return
	end
	if menu:IsShown() then
		if down and (a == "attack" or key == "ENTER") then UI.NewGame() end
		return
	end
	if a == "attack" or a == "active" or a == "bomb" then
		if down then queued[a] = true end
	elseif a == "choose" then
		if down and game then game:Choose(tonumber(key)) end
	elseif a == "restart" then
		if down and game and game.over then
			if game.team then ns.Party.Leave() end
			UI.ShowMenu()
		end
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

-- /karazhan rendimiento: cuánto tarda cada cuadro (motor + dibujo), medido con debugprofilestop
UI.perf = { n = 0, total = 0, worst = 0 }
local clock = debugprofilestop or function() return os.clock() * 1000 end
local acc = 0
F:SetScript("OnUpdate", function(_, dt)
	if not game then UI.Bind(not InCombatLockdown()); return end
	local t0 = clock()
	dt = math.min(dt, 0.25)
	-- por si no llega el "soltar" de una tecla
	for a, key in pairs(heldKey) do
		if IsKeyDown and not IsKeyDown(key) then input[a], heldKey[a] = nil, nil end
	end
	fade, shake, bannerFor = math.max(0, fade - dt), math.max(0, shake - dt), math.max(0, bannerFor - dt)
	hintFor = math.max(0, hintFor - dt)
	hintText:SetShown(hintFor > 0)
	hintBg:SetShown(hintFor > 0)
	hintText:SetAlpha(math.min(1, hintFor))
	stepFx(dt)
	hitstop = hitstop - dt
	if not InCombatLockdown() and not gamePaused and hitstop <= 0 then
		acc = acc + dt
		while acc >= E.DT do
			acc = acc - E.DT
			input.attack, input.active, input.bomb = queued.attack, queued.active, queued.bomb
			wipe(queued)
			game:Step(input)
			for _, ev in ipairs(game:Events()) do onEvent(ev) end
		end
	end
	UI.Draw()
	local p, ms = UI.perf, clock() - t0
	p.n, p.total, p.worst = p.n + 1, p.total + ms, math.max(p.worst, ms)
	UI.Bind(not InCombatLockdown())
end)

F:SetScript("OnShow", function()
	if ns.db and ns.db.opts then F:SetScale(ns.db.opts.scale or 1) end
	local w = ns.db and ns.db.window
	if w and w[1] then
		F:ClearAllPoints()
		F:SetPoint(w[1], UIParent, w[2], w[3], w[4])
	end
	if not game then
		game = ns.db and ns.Meta.Restore(ns.db.save)
		UI.game = game
		if game then tiledFor = nil else UI.ShowMenu() end
	end
end)
F:SetScript("OnHide", function()
	UI.Save()
	UI.Bind(false)
	wipe(input)
	wipe(heldKey)
end)

-- En combate la ventana se cierra: el teclado no se puede soltar con seguridad en combate.
C.On("PLAYER_REGEN_DISABLED", function() if F:IsShown() then F:Hide() end end)

function UI.Toggle()
	if F:IsShown() then F:Hide()
	elseif InCombatLockdown() then C.Say(L["termina el combate primero."])
	else F:Show() end
end

if _G.SalaDeJuegos then
	SalaDeJuegos.Register({
		id = "criptas", name = L["Criptas de Karazhan"], icon = "Interface\\AddOns\\CriptasDeKarazhan\\Media\\Icon",
		addon = "CriptasDeKarazhan", url = "github.com/Jaukedev/criptas-de-karazhan/releases",
		desc = L["Roguelite: baja sala por sala por las criptas sin fondo"],
		open = function() if not F:IsShown() then UI.Toggle() end end,
		store = function() return ns.db end,
		status = function()
			if game and not game.over and game.depth > 1 then return (L["Criptas: piso %d"]):format(game.depth) end
		end,
	})
end

-- En los vuelos: al despegar, un aviso con un botón para jugar (como Asedio). Al aterrizar no se
-- corta nada: la partida sigue y se guarda sola.
local flyBtn = CreateFrame("Button", "CriptasDeKarazhanVuelo", UIParent, "BackdropTemplate")
flyBtn:SetSize(230, 42) -- mismo tamaño que el botón de vuelo de Asedio, para apilarse debajo
flyBtn:SetFrameStrata("HIGH")
if flyBtn.SetBackdrop then
	flyBtn:SetBackdrop({
		bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		tile = true, tileSize = 16, edgeSize = 14, insets = { left = 3, right = 3, top = 3, bottom = 3 },
	})
	flyBtn:SetBackdropColor(0.08, 0.04, 0.14, 0.95)
	flyBtn:SetBackdropBorderColor(0.7, 0.55, 1)
end
local flyIcon = flyBtn:CreateTexture(nil, "ARTWORK")
flyIcon:SetSize(30, 30)
flyIcon:SetPoint("LEFT", 6, 0)
flyIcon:SetTexture("Interface\\AddOns\\CriptasDeKarazhan\\Media\\Icon")
local flyText = flyBtn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
flyText:SetPoint("TOPLEFT", flyIcon, "TOPRIGHT", 8, -1)
flyText:SetText(L["Jugar Criptas de Karazhan"])
local flySub = flyBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
flySub:SetPoint("BOTTOMLEFT", flyIcon, "BOTTOMRIGHT", 8, 1)
flySub:SetText(L["una bajada a las criptas mientras vuelas"])
flyBtn:SetScript("OnClick", function(self)
	self:Hide()
	if not F:IsShown() then UI.Toggle() end
end)
flyBtn:Hide()
UI.flyBtn = flyBtn

-- Debajo del botón de Asedio, o del temporizador de vuelo de Polestar, para no taparse entre ellos.
local function placeFly()
	flyBtn:ClearAllPoints()
	local asedio, timer = _G.AsedioArcanoMini, _G.PolestarFlightTimer
	if asedio and asedio:IsShown() and asedio.wide then flyBtn:SetPoint("TOP", asedio, "BOTTOM", 0, -4)
	elseif timer and timer:IsShown() then flyBtn:SetPoint("TOP", timer, "BOTTOM", 0, -6)
	else flyBtn:SetPoint("TOP", 0, -120) end
end

UI.flying = false
function UI.CheckFlight()
	local now = UnitOnTaxi and UnitOnTaxi("player") and true or false
	if now and opt("flight") and not F:IsShown() and not InCombatLockdown() then
		placeFly() -- cada segundo: Asedio puede aparecer o irse durante el vuelo
		if not flyBtn:IsShown() then flyBtn:Show() end
		if not UI.flying then sound("click") end
	else
		flyBtn:Hide()
	end
	UI.flying = now
end
if C_Timer and C_Timer.NewTicker then C_Timer.NewTicker(1, UI.CheckFlight) end
