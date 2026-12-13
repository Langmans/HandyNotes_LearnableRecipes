local addonName, ns = ...
---@type Addon
local Addon = ns

-- The HandyNotes plugin: which vendors get a pin, their tooltip, and a route there on a right
-- click. A vendor gets a pin when it sells a recipe this character can learn now and does
-- not know (or, with the options, one it needs more skill for, one it knows, or one another
-- character could learn), and sells to that character's faction.

local L = Addon.L
local ICON = "Interface\\Icons\\INV_Scroll_03"
local EMPTY = {}

-- How a character stands to a recipe of its profession.
local learn = { now = 1, later = 2, known = 3 }

-- The skill's colour: the profession window's for each skill-up chance, and red for a recipe the
-- character needs more skill for.
local skillColours = {
    unlearnable = { 1, 0.125, 0.125 },
    optimal = { 1, 0.5, 0.25 },
    medium = { 1, 1, 0 },
    easy = { 0.25, 0.75, 0.25 },
    trivial = { 0.5, 0.5, 0.5 },
}

---The player's other characters, with the option on; refilled for each map and tooltip.
---@type AddonCharacter[]
local others = {}

---@param a AddonCharacter
---@param b AddonCharacter
---@return boolean
local function ByName(a, b)
    return a.name < b.name
end

local function FillOthers()
    wipe(others)
    if not Addon.db.alts then return end
    for _, character in pairs(Addon.db.characters) do
        if character ~= Addon.me then others[#others + 1] = character end
    end
    table.sort(others, ByName)
end

---Whether a character can learn a recipe now, later, or not at all at this vendor (wrong faction,
---no such profession, or more skill needed without the option). Known or not is asked apart.
---@param character AddonCharacter
---@param recipe AddonRecipe
---@param side string? the one faction the vendor sells to
---@return integer?
local function Learnable(character, recipe, side)
    if side and character.faction ~= side then return nil end
    local profession = character.professions[recipe.skill]
    if not profession then return nil end
    if profession.rank >= recipe.learnedAt then return learn.now end
    if Addon.db.upcoming then return learn.later end
    return nil
end

---The colour of a recipe's skill for a character with a rank in its profession; nil without
---skill-up data.
---@param rank number
---@param recipe AddonRecipe
---@return number[]?
local function SkillColour(rank, recipe)
    if rank < recipe.learnedAt then return skillColours.unlearnable end
    local tiers = recipe.difficulty
    if not tiers then return nil end
    if rank < tiers[2] then return skillColours.optimal end
    if rank < tiers[3] then return skillColours.medium end
    if rank < tiers[4] then return skillColours.easy end
    return skillColours.trivial
end

---Whether this character has the standing a recipe needs to be bought (true when it needs none).
---@param recipe AddonRecipe
---@return boolean
local function Reputed(recipe)
    local faction, needed = recipe.faction, recipe.standing
    if not faction or not needed then return true end
    return Addon.standings[faction] >= needed
end

---How this character stands to a recipe at a vendor: now, later (more skill or reputation
---needed, with the option), known (with the option), or nil.
---@param spellID number
---@param recipe AddonRecipe
---@param side string?
---@return integer?
local function Mine(spellID, recipe, side)
    local state = Learnable(Addon.me, recipe, side)
    if state == learn.now and not Reputed(recipe) then state = Addon.db.upcoming and learn.later or nil end
    if not state or not Addon.KnowsSelf(spellID, recipe) then return state end
    if Addon.db.known then return learn.known end
    return nil
end

---@param character AddonCharacter
---@param spellID number
---@param recipe AddonRecipe
---@param side string?
---@return boolean
local function Theirs(character, spellID, recipe, side)
    return Learnable(character, recipe, side) ~= nil and character.known[spellID] ~= true
end

---@param vendor AddonVendor
---@return boolean
local function Wanted(vendor)
    for _, spellID in ipairs(vendor.recipes) do
        local recipe = Addon.recipes[spellID]
        if Mine(spellID, recipe, vendor.side) then return true end
        for _, character in ipairs(others) do
            if Theirs(character, spellID, recipe, vendor.side) then return true end
        end
    end
    return false
end

---HandyNotes' iterator: the next wanted vendor of the map after coord.
---@param nodes table<number, AddonVendor>
---@param coord number?
---@return number? coord
---@return nil uiMapID the map asked for
---@return string? icon
---@return number? scale
---@return number? alpha
local function NextPin(nodes, coord)
    local vendor
    coord, vendor = next(nodes, coord)
    while coord do
        if Wanted(vendor) then return coord, nil, ICON, Addon.db.scale, Addon.db.alpha end
        coord, vendor = next(nodes, coord)
    end
    return nil
end

---ProfessionsForever's window when that addon is loaded (WoW: Forever), else nil.
---@return AddonProfessionsForeverUI?
local function ProfessionsForeverUI()
    local ui = ProfessionsForever and ProfessionsForever.UI
    if ui and ui.OpenRecipe then return ui end
    return nil
end

---The first recipe at a vendor this character's own pin line is for (now, later or known, as the
---options have it); nil when only another character can learn there.
---@param vendor AddonVendor
---@return number? spellID
---@return AddonRecipe? recipe
local function FirstOwn(vendor)
    for _, spellID in ipairs(vendor.recipes) do
        local recipe = Addon.recipes[spellID]
        if Mine(spellID, recipe, vendor.side) then return spellID, recipe end
    end
    return nil
end

local handler = {}

---@param uiMapID number
---@param minimap boolean
---@return function, table<number, AddonVendor>
function handler:GetNodes2(uiMapID, minimap)
    if minimap and not Addon.db.minimap then return NextPin, EMPTY end
    FillOthers()
    return NextPin, Addon.maps[uiMapID] or EMPTY
end

---The tooltip line under a recipe that needs reputation: the faction and the standing, by the
---game's own names; red while this character lacks it, else grey (also for another character's,
---which is not known).
---@param faction number
---@param needed number the standing, 1-8
---@param lacking boolean
local function AddReputation(faction, needed, lacking)
    ---@type string
    local name = Addon.Faction(faction) or ("Faction " .. faction)
    ---@type string
    local standing = _G["FACTION_STANDING_LABEL" .. needed] or tostring(needed)
    local text = L.REQUIRES_REPUTATION:format(name, standing)
    if lacking then
        GameTooltip:AddLine(text, 1, 0.125, 0.125)
    else
        GameTooltip:AddLine(text, 0.5, 0.5, 0.5)
    end
end

---The vendor's name and the recipes to learn there: green for now, grey for later, white when
---only another character can, dark grey with "(known)" for one this character knows (with the
---option), with the names of the others who can after it. The skill is
---coloured by the skill-up chance at the rank of the character the line is for (this one, else
---the first other).
---HandyNotes calls the handler's OnEnter, OnLeave and OnClick with the pin in place of the handler.
---@param pin Frame
---@param uiMapID number
---@param coord number
function handler.OnEnter(pin, uiMapID, coord)
    local vendor = Addon.maps[uiMapID] and Addon.maps[uiMapID][coord]
    if not vendor then return end
    local x = pin:GetCenter()
    GameTooltip:SetOwner(pin, x > UIParent:GetCenter() and "ANCHOR_LEFT" or "ANCHOR_RIGHT")
    GameTooltip:AddLine(vendor.name, 1, 0.82, 0)
    FillOthers()
    for _, spellID in ipairs(vendor.recipes) do
        local recipe = Addon.recipes[spellID]
        local mine = Mine(spellID, recipe, vendor.side)
        ---@type string?, AddonCharacter?
        local names, first
        for _, character in ipairs(others) do
            if Theirs(character, spellID, recipe, vendor.side) then
                names = names and (names .. ", " .. character.name) or character.name
                first = first or character
            end
        end
        if mine or names then
            local r, g, b = 1, 1, 1
            if mine == learn.now then
                r, g, b = 0.25, 1, 0.25
            elseif mine == learn.later then
                r, g, b = 0.5, 0.5, 0.5
            elseif mine == learn.known then
                r, g, b = 0.35, 0.35, 0.35
            end
            local text = mine == learn.known and (recipe.name .. L.KNOWN_SUFFIX) or recipe.name
            if names then text = text .. " (" .. names .. ")" end
            local skill = recipe.learnedAt > 0 and tostring(recipe.learnedAt) or ""
            local character = mine and Addon.me or first --[[@as AddonCharacter]]
            local colour = mine ~= learn.known and SkillColour(character.professions[recipe.skill].rank, recipe)
            if colour then
                GameTooltip:AddDoubleLine(text, skill, r, g, b, colour[1], colour[2], colour[3])
            else
                GameTooltip:AddDoubleLine(text, skill, r, g, b, r, g, b)
            end
            local faction, needed = recipe.faction, recipe.standing
            if faction and needed then AddReputation(faction, needed, mine ~= nil and not Reputed(recipe)) end
        end
    end
    if ProfessionsForeverUI() and FirstOwn(vendor) then GameTooltip:AddLine(L.OPEN_HINT, 0.5, 0.5, 0.5) end
    GameTooltip:AddLine(L.ROUTE_HINT, 0.5, 0.5, 0.5)
    GameTooltip:Show()
end

function handler:OnLeave()
    GameTooltip:Hide()
end

---A right click sends the player to the vendor, through the route or waypoint addon they have
---(LibGoThere-1.0 picks it; at the least the game's own waypoint or a map pin link). A left click,
---with ProfessionsForever loaded, opens the vendor's first recipe of this character in its window.
---@param _ Frame the pin
---@param button string
---@param down boolean
---@param uiMapID number
---@param coord number
function handler.OnClick(_, button, down, uiMapID, coord)
    if down then return end
    local vendor = Addon.maps[uiMapID][coord]
    if button == "LeftButton" then
        local ui = ProfessionsForeverUI()
        if not ui then return end
        local spellID, recipe = FirstOwn(vendor)
        if spellID and recipe then ui:OpenRecipe(spellID, recipe.skill) end
        return
    end
    if button ~= "RightButton" then return end
    local handyNotes = LibStub("AceAddon-3.0"):GetAddon("HandyNotes") --[[@as AddonHandyNotes]]
    local x, y = handyNotes:getXY(coord)
    local goThere = LibStub("LibGoThere-1.0") --[[@as AddonGoThere]]
    Addon.Log("route", "to " .. vendor.name)
    goThere:Navigate(addonName, uiMapID, x, y, vendor.name)
end

---Registers the plugin with HandyNotes, its options under HandyNotes' Plugins page.
function Addon.RegisterPlugin()
    local handyNotes = LibStub("AceAddon-3.0"):GetAddon("HandyNotes") --[[@as AddonHandyNotes]]
    handyNotes:RegisterPluginDB(addonName, handler, Addon.Options())
end
