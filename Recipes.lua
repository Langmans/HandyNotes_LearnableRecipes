local _, ns = ...
---@type Addon
local Addon = ns

-- The recipe vendors, built once at load from LibProfessionDB-1.0 (addon "ProfessionDB": recipes,
-- their recipe items and the NPCs that sell them) and LibItemDB-1.0 (addon "ItemDB": where those
-- NPCs stand). Addon.maps holds per map every place a vendor stands, keyed by HandyNotes'
-- coordinate; a vendor appears at each of its places as the same table.

-- LibItemDB's `side`: who can buy from a creature. "AH" and "" are both factions.
local SIDES = { A = "Alliance", H = "Horde" }

Addon.recipes = {}
Addon.maps = {}
Addon.skills = {}
-- The factions recipes need reputation with, and this character's standing with each (1-8; 0
-- until read at login), kept by Characters.lua.
---@type table<number, number>
Addon.standings = {}

---Recipes by profession, then the skill they are learned at, then name.
---@param a number
---@param b number
---@return boolean
local function ByOrder(a, b)
    local ra, rb = Addon.recipes[a], Addon.recipes[b]
    if ra.skill ~= rb.skill then return ra.skill < rb.skill end
    if ra.learnedAt ~= rb.learnedAt then return ra.learnedAt < rb.learnedAt end
    return ra.name < rb.name
end

---Puts a vendor on a map, x and y in percent. A spot another vendor already has moves down by
---a hundredth of a percent, so both keep a pin.
---@param handyNotes AddonHandyNotes
---@param mapID number
---@param x number
---@param y number
---@param vendor AddonVendor
local function Place(handyNotes, mapID, x, y, vendor)
    local nodes = Addon.maps[mapID] or {}
    Addon.maps[mapID] = nodes
    local coord = handyNotes:getCoord(x / 100, y / 100)
    while nodes[coord] do
        coord = coord + 1
    end
    nodes[coord] = vendor
end

---A seller as a vendor on the maps, the first time it is met; false when LibItemDB places it on
---no map (a creature this client lacks, or one only in a dungeon).
---@param itemDB AddonItemDB
---@param handyNotes AddonHandyNotes
---@param seller AddonRecipeSource
---@return AddonVendor|false
local function NewVendor(itemDB, handyNotes, seller)
    local row = itemDB:GetNpcPlaces(seller.id)
    if not row then return false end
    local name = row.name or seller.name or ("NPC " .. seller.id)
    ---@type AddonVendor|false
    local vendor = false
    for _, place in ipairs(row.places) do
        if place.uiMapID and place.points then
            if not vendor then vendor = { name = name, side = SIDES[row.side], recipes = {} } end
            for _, point in ipairs(place.points) do
                Place(handyNotes, place.uiMapID, point.x, point.y, vendor)
            end
        end
    end
    return vendor
end

---Reads every recipe a vendor sells, with a recipe item and in the game, and puts its vendors on
---the maps. Nothing while LibProfessionDB has no data.
function Addon.LoadRecipes()
    ---@type AddonProfessionDB
    local professionDB = LibStub("LibProfessionDB-1.0")
    if not professionDB:IsReady() then
        Addon.Log("data", "no recipes", "ProfessionDB has no data")
        return
    end
    ---@type AddonItemDB
    local itemDB = LibStub("LibItemDB-1.0")
    local handyNotes = LibStub("AceAddon-3.0"):GetAddon("HandyNotes") --[[@as AddonHandyNotes]]
    ---@type table<number, AddonVendor|false> by NPC ID
    local vendors = {}
    local recipeCount, vendorCount = 0, 0
    ---@type fun(): number, number, AddonProfessionRecipe
    local nextRecipe = professionDB:Iterate()
    for skill, spellID, entry in nextRecipe do
        local item = not professionDB:IsHiddenRecipe(spellID) and professionDB:GetRecipeItem(spellID)
        local sources = item and professionDB:GetRecipeSources(spellID)
        local sellers = sources and sources.vendor
        if item and sellers then
            local faction, standing
            if itemDB.GetRequiredReputation then
                faction, standing = itemDB:GetRequiredReputation(item)
            end
            if faction then Addon.standings[faction] = 0 end
            Addon.recipes[spellID] = {
                name = professionDB:GetName(skill, spellID) or entry.name or ("Recipe " .. spellID),
                skill = skill,
                learnedAt = entry.requiredSkill or 0,
                difficulty = entry.difficulty,
                item = item,
                faction = faction,
                standing = standing,
            }
            Addon.skills[skill] = true
            recipeCount = recipeCount + 1
            for _, seller in ipairs(sellers) do
                local vendor = vendors[seller.id]
                if vendor == nil then
                    vendor = NewVendor(itemDB, handyNotes, seller)
                    vendors[seller.id] = vendor
                end
                if vendor then vendor.recipes[#vendor.recipes + 1] = spellID end
            end
        end
    end
    for _, vendor in pairs(vendors) do
        if vendor then
            vendorCount = vendorCount + 1
            table.sort(vendor.recipes, ByOrder)
        end
    end
    Addon.Log("data", ("%d recipes, %d vendors on a map"):format(recipeCount, vendorCount))
end
