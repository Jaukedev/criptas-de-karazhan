-- Lo común: datos guardados, eventos y el comando /cripta.

local ADDON, ns = ...
ns = ns or {}
local L = ns.L
local C = {}
ns.Core = C

local DEFAULTS = { best = 0, runs = 0, window = {} }

local handlers = {}
function C.On(event, f)
	handlers[event] = handlers[event] or {}
	table.insert(handlers[event], f)
	C.frame:RegisterEvent(event)
end

C.frame = CreateFrame("Frame")
C.frame:SetScript("OnEvent", function(_, event, ...)
	for _, f in ipairs(handlers[event] or {}) do f(...) end
end)
C.On("ADDON_LOADED", function(name)
	if name ~= ADDON then return end
	CriptasDeKarazhanDB = CriptasDeKarazhanDB or {}
	for k, v in pairs(DEFAULTS) do
		if CriptasDeKarazhanDB[k] == nil then CriptasDeKarazhanDB[k] = type(v) == "table" and {} or v end
	end
	ns.db = ns.Meta.Init(CriptasDeKarazhanDB)
end)
-- tu raza y clase reales: lo que se elige por defecto
C.On("PLAYER_LOGIN", function()
	local db = ns.db
	if not db then return end
	db.realRace = ns.Meta.TokenRace(select(2, UnitRace("player")))
	db.realClass = ns.Meta.TokenClass(select(2, UnitClass("player")))
end)
C.On("PLAYER_LOGOUT", function() if ns.UI then ns.UI.Save() end end)

-- En WoW Forever cada personaje tiene nombre y apellido; el remitente de un mensaje llega así
function C.Me()
	if not UnitName then return "yo" end
	local n, s = UnitName("player")
	if not n then return "yo" end
	if s and s ~= "" then return n .. " " .. s end
	return n
end

function C.Say(msg)
	DEFAULT_CHAT_FRAME:AddMessage(L["|cffb48cffCriptas de Karazhan:|r "] .. msg)
end

SLASH_CRIPTASDEKARAZHAN1 = "/karazhan"
SLASH_CRIPTASDEKARAZHAN2 = "/criptas"
SlashCmdList.CRIPTASDEKARAZHAN = function(arg)
	if arg and arg:lower():match("^rend") then
		local p = ns.UI.perf
		if p.n == 0 then C.Say(L["abre la ventana y juega un rato para medir."]) return end
		C.Say((L["%.2f ms por cuadro en promedio, %.2f el peor (%d cuadros)."]):format(p.total / p.n, p.worst, p.n))
		return
	end
	ns.UI.Toggle()
end
