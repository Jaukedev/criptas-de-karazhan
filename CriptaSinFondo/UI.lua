-- La ventana: dibuja la sala con texturas reutilizadas y toma el teclado solo mientras juegas.
-- shortcut: cuadros de color en vez de sprites hasta la fase 6 (píxel-art propio en Media\).

local _, ns = ...
ns = ns or {}
local C, E = ns.Core, ns.Engine
local UI = {}
ns.UI = UI

local TS = 32 -- píxeles por baldosa
local PAD = 16

local F = CreateFrame("Frame", "CriptaSinFondoFrame", UIParent, "BackdropTemplate")
UI.frame = F
F:SetSize(E.W * TS + PAD * 2, E.H * TS + PAD * 2 + 44)
if F.SetBackdrop then
	F:SetBackdrop({
		bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
		edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Gold-Border",
		tile = true, tileSize = 32, edgeSize = 32, insets = { left = 11, right = 12, top = 12, bottom = 11 },
	})
end
local header = F:CreateTexture(nil, "ARTWORK")
header:SetTexture("Interface\\DialogFrame\\UI-DialogBox-Header")
header:SetSize(300, 64)
header:SetPoint("TOP", 0, 12)
local title = F:CreateFontString(nil, "OVERLAY", "GameFontNormal")
title:SetPoint("TOP", header, "TOP", 0, -14)
title:SetText("Cripta sin Fondo")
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

local status = F:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
status:SetPoint("TOPRIGHT", -PAD - 4, -28)

local board = CreateFrame("Frame", nil, F)
board:SetSize(E.W * TS, E.H * TS)
board:SetPoint("BOTTOMLEFT", PAD, PAD)
UI.board = board

-- corazones: medio corazón = 1 de vida
local hearts = {}
local function heart(i)
	if not hearts[i] then
		local t = F:CreateTexture(nil, "OVERLAY")
		t:SetSize(9, 16)
		t:SetPoint("TOPLEFT", PAD + 4 + (i - 1) * 10 + math.floor((i - 1) / 2) * 4, -28)
		hearts[i] = t
	end
	return hearts[i]
end

-- baldosas: se crean una vez
local COLORS = {
	["#"] = { 0.16, 0.14, 0.2 },
	["."] = { 0.33, 0.3, 0.36 },
}
local tiles = {}
local function drawTiles(g)
	for ty = 1, E.H do
		for tx = 1, E.W do
			local k = ty * 100 + tx
			local t = tiles[k]
			if not t then
				t = board:CreateTexture(nil, "BACKGROUND")
				t:SetSize(TS, TS)
				t:SetPoint("TOPLEFT", (tx - 1) * TS, -(ty - 1) * TS)
				tiles[k] = t
			end
			local c = COLORS[g.tiles[ty][tx]] or COLORS["."]
			local shade = ((tx + ty) % 2 == 0) and 1 or 0.92 -- damero suave para leer el movimiento
			t:SetColorTexture(c[1] * shade, c[2] * shade, c[3] * shade)
		end
	end
end

-- cosas que se mueven: un pool de texturas que se reusa cada cuadro
local pool, used = {}, 0
local function sprite(x, y, hw, hh, r, g, b, a, layer)
	used = used + 1
	local t = pool[used]
	if not t then
		t = board:CreateTexture(nil, "ARTWORK")
		pool[used] = t
	end
	t:SetDrawLayer(layer or "ARTWORK")
	t:ClearAllPoints()
	t:SetPoint("TOPLEFT", (x - hw) * TS, -(y - hh) * TS)
	t:SetSize(hw * 2 * TS, hh * 2 * TS)
	t:SetColorTexture(r, g, b, a or 1)
	t:Show()
	return t
end

local shade = board:CreateTexture(nil, "OVERLAY")
shade:SetAllPoints()
shade:SetColorTexture(0, 0, 0, 0.7)
local msg = board:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
msg:SetPoint("CENTER")

local game, tiledFor
local input = {}
local attackQueued = false

function UI.Draw()
	local g = game
	if not g then return end
	if tiledFor ~= g then drawTiles(g); tiledFor = g end
	used = 0
	local h = g.hero
	for _, e in ipairs(g.enemies) do
		local flash = e.stun > 0
		sprite(e.x, e.y, e.half, e.half, flash and 1 or 0.35, flash and 1 or 0.8, flash and 1 or 0.3)
		-- barrita de vida si está herido
		if e.hp < e.maxHp then
			sprite(e.x, e.y - e.half - 0.12, e.half, 0.05, 0.2, 0, 0)
			local w = e.half * e.hp / e.maxHp
			sprite(e.x - e.half + w, e.y - e.half - 0.12, w, 0.05, 0.9, 0.1, 0.1, 1, "OVERLAY")
		end
	end
	-- el héroe parpadea mientras es invulnerable
	local blink = h.invuln > 0 and math.floor(h.invuln * 12) % 2 == 0
	if not blink then
		sprite(h.x, h.y, h.half, h.half, 0.25, 0.55, 0.95)
		-- un ojo hacia donde mira
		sprite(h.x + h.fx * h.half * 0.55, h.y + h.fy * h.half * 0.55, 0.08, 0.08, 1, 1, 1, 1, "OVERLAY")
	end
	local sx, sy, sw, sh = g:SwordBox()
	if sx then sprite(sx, sy, sw * 0.9, sh * 0.9, 0.95, 0.9, 0.6, 0.85, "OVERLAY") end
	for i = used + 1, #pool do pool[i]:Hide() end

	for i = 1, h.maxHp do
		local t = heart(i)
		t:SetColorTexture(i <= h.hp and 0.85 or 0.2, i <= h.hp and 0.1 or 0.05, i <= h.hp and 0.15 or 0.05)
		t:Show()
	end
	status:SetText(("Oleada %d   ·   Derrotados %d"):format(g.wave, g.kills))
	local paused = InCombatLockdown()
	shade:SetShown(g.over or paused)
	msg:SetShown(g.over or paused)
	if g.over then
		msg:SetText(("Caíste en la oleada %d\n\n|cffffffffR para volver a empezar|r"):format(g.wave))
	elseif paused then
		msg:SetText("En combate: la cripta espera")
	end
end

function UI.NewGame()
	game = E.New(math.random(1, 2147483000))
	UI.game = game
	attackQueued = false
	UI.Draw()
end

-- Teclas: atajos temporales (override bindings) solo con la ventana abierta y fuera de
-- combate, como Asedio. Se sueltan al cerrar y antes del combate.
local KEYS = {
	W = "up", UP = "up", S = "down", DOWN = "down", A = "left", LEFT = "left", D = "right", RIGHT = "right",
	SPACE = "attack", J = "attack", R = "restart",
}
local keyBtn = CreateFrame("Button", "CriptaSinFondoKeys", UIParent)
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
	for key in pairs(KEYS) do SetOverrideBindingClick(keyBtn, true, key, "CriptaSinFondoKeys", key) end
	SetOverrideBindingClick(keyBtn, true, "ESCAPE", "CriptaSinFondoKeys", "ESCAPE")
end

local acc = 0
F:SetScript("OnUpdate", function(_, dt)
	if not game then return end
	-- por si no llega el "soltar" de una tecla
	for a, key in pairs(heldKey) do
		if IsKeyDown and not IsKeyDown(key) then input[a], heldKey[a] = nil, nil end
	end
	if not InCombatLockdown() then
		acc = acc + math.min(dt, 0.25)
		while acc >= E.DT do
			acc = acc - E.DT
			input.attack = attackQueued
			attackQueued = false
			local was = game.over
			game:Step(input)
			if game.over and not was and ns.db then
				ns.db.runs = ns.db.runs + 1
				if game.wave > ns.db.best then ns.db.best = game.wave end
			end
		end
		game:Events() -- shortcut: sin sonidos ni efectos hasta la fase 6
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
