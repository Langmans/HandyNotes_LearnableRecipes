local addonName, ns = ...
---@type Addon
local Addon = ns

-- The options, an AceConfig group HandyNotes shows under its Plugins page, and a slash command
-- that opens them there.

local L = Addon.L

---@param info string[] AceConfig's path; its last part is the setting's key
---@return boolean|number
local function Get(info)
    return Addon.db[info[#info]] --[[@as boolean|number]]
end

---@param info string[]
---@param value boolean|number
local function Set(info, value)
    Addon.db[info[#info]] = value
    Addon.Refresh()
end

---Which addon shows the way to a vendor: LibGoThere's own select, with its texts.
---@return AddonGoThereOption
local function RouteOption()
    local goThere = LibStub("LibGoThere-1.0") --[[@as AddonGoThere]]
    goThere:Prefer(addonName, function()
        return Addon.db.route --[[@as string]]
    end)
    local option = goThere:Option(addonName, function(id)
        Addon.db.route = id
    end)
    option.order, option.width = 7, "double"
    return option
end

---@return table
function Addon.Options()
    return {
        type = "group",
        name = L.TITLE,
        desc = L.DESC,
        get = Get,
        set = Set,
        args = {
            desc = { type = "description", name = L.DESC, order = 0 },
            alts = { type = "toggle", name = L.ALTS, desc = L.ALTS_DESC, width = "full", order = 1 },
            upcoming = { type = "toggle", name = L.UPCOMING, desc = L.UPCOMING_DESC, width = "full", order = 2 },
            known = { type = "toggle", name = L.KNOWN, desc = L.KNOWN_DESC, width = "full", order = 3 },
            minimap = { type = "toggle", name = L.MINIMAP, width = "full", order = 4 },
            scale = { type = "range", name = L.SCALE, min = 0.25, max = 3, step = 0.05, order = 5 },
            alpha = { type = "range", name = L.ALPHA, min = 0, max = 1, step = 0.05, order = 6 },
            route = RouteOption(),
        },
    }
end

local command = addonName:upper()
_G["SLASH_" .. command .. "1"] = "/" .. addonName:lower()
_G["SLASH_" .. command .. "2"] = "/" .. Addon.SLASH_ALIAS
SlashCmdList[command] = function()
    local dialog = LibStub("AceConfigDialog-3.0")
    dialog:Open("HandyNotes")
    dialog:SelectGroup("HandyNotes", "plugins", addonName)
end
