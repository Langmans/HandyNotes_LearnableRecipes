local addonName, ns = ...
---@type Addon
local Addon = ns

-- The names made from the folder name, the settings, and the events that drive the other files:
-- Recipes.lua builds the vendors once, Characters.lua keeps what each character knows, Pins.lua
-- answers HandyNotes. See the README's technical part.

Addon.NAME = addonName
-- The only hand-picked name: a short alias for the slash command.
Addon.SLASH_ALIAS = "lrecipes"

---A global of the addon's own, its name first ("<NAME>DB", "<NAME>Scanner").
---@param suffix string
---@return string
function Addon.Global(suffix)
    return addonName .. suffix
end

LibStub("AceEvent-3.0"):Embed(Addon)

-- route: which addon shows the way to a vendor, a provider's id of LibGoThere.
---@type table<string, boolean|number|string>
local DEFAULTS = { alts = false, upcoming = false, known = false, minimap = true, scale = 1, alpha = 1, route = "auto" }

---The saved variables, created on first use; every setting falls back to DEFAULTS.
function Addon.LoadSettings()
    local name = Addon.Global("DB")
    ---@type table
    local db = type(_G[name]) == "table" and _G[name] or {}
    _G[name] = db
    if type(db.characters) ~= "table" then db.characters = {} end
    Addon.db = setmetatable(db, { __index = DEFAULTS })
end

---Drops the settings that equal their default, so the saved file holds only choices.
function Addon.StripDefaults()
    for key, value in pairs(DEFAULTS) do
        if rawget(Addon.db, key) == value then Addon.db[key] = nil end
    end
end

---Asks HandyNotes to draw the addon's pins again.
function Addon.Refresh()
    Addon:SendMessage("HandyNotes_NotifyUpdate", addonName)
end

-- Each client knows only its own profession window's events, and registering an unknown one is
-- an error: WoW: Forever has no TRADE_SKILL_UPDATE, Classic Era no TRADE_SKILL_LIST_UPDATE.
local EVENTS = {
    "PLAYER_LOGIN",
    "PLAYER_LOGOUT",
    "SKILL_LINES_CHANGED",
    "TRADE_SKILL_SHOW",
    "TRADE_SKILL_LIST_UPDATE",
    "TRADE_SKILL_UPDATE",
    "NEW_RECIPE_LEARNED",
    "GET_ITEM_INFO_RECEIVED",
    "UPDATE_FACTION",
}

---@param _ string the event
---@param name string the addon that finished loading
function Addon:ADDON_LOADED(_, name)
    if name ~= addonName then return end
    Addon.LoadSettings()
    Addon.LoadRecipes()
    Addon.LoadCharacter()
    Addon.RegisterPlugin()
    for _, event in ipairs(EVENTS) do
        if not C_EventUtils or C_EventUtils.IsEventValid(event) then self:RegisterEvent(event) end
    end
end

-- The professions and reputations are known by now, and the spellbook says which recipes it holds.
function Addon:PLAYER_LOGIN()
    Addon.ReadProfessions()
    Addon.ReadStandings()
    Addon.ScanSpellbook()
end

-- Reputation gained or lost: the pins change only when a standing a recipe needs does.
function Addon:UPDATE_FACTION()
    if Addon.ReadStandings() then Addon.Refresh() end
end

function Addon:PLAYER_LOGOUT()
    Addon.StripDefaults()
end

-- A profession learned, dropped or its skill gone up.
function Addon:SKILL_LINES_CHANGED()
    Addon.ReadProfessions()
    Addon.Refresh()
end

-- Whether the profession window could be read, as the log has it last.
local windowRead ---@type boolean?

-- The profession window opened or its list filled.
function Addon:TRADE_SKILL_SHOW()
    local read = Addon.ScanTradeSkill()
    if read ~= windowRead then
        windowRead = read
        Addon.Log("character", "profession window " .. (read and "read" or "not read"))
    end
    if read then Addon.Refresh() end
end
Addon.TRADE_SKILL_LIST_UPDATE = Addon.TRADE_SKILL_SHOW
Addon.TRADE_SKILL_UPDATE = Addon.TRADE_SKILL_SHOW

---@param _ string the event
---@param spellID number
function Addon:NEW_RECIPE_LEARNED(_, spellID)
    Addon.me.known[spellID] = true
    Addon.Log("character", "learned recipe " .. spellID)
    Addon.Refresh()
end

-- A recipe item the tooltip check asked the client for has arrived.
---@param _ string the event
---@param itemID number
function Addon:GET_ITEM_INFO_RECEIVED(_, itemID)
    if Addon.ItemLoaded(itemID) then Addon.Refresh() end
end

Addon:RegisterEvent("ADDON_LOADED")
