-- Lo común: datos guardados, eventos y el comando /cripta.

local ADDON, ns = ...
ns = ns or {}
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
	CriptaSinFondoDB = CriptaSinFondoDB or {}
	for k, v in pairs(DEFAULTS) do
		if CriptaSinFondoDB[k] == nil then CriptaSinFondoDB[k] = type(v) == "table" and {} or v end
	end
	ns.db = CriptaSinFondoDB
end)

function C.Say(msg)
	DEFAULT_CHAT_FRAME:AddMessage("|cff7fd4a0Cripta sin Fondo:|r " .. msg)
end

SLASH_CRIPTASINFONDO1 = "/cripta"
SlashCmdList.CRIPTASINFONDO = function() ns.UI.Toggle() end
