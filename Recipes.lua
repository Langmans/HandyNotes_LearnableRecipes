local _, ns = ...
---@type Addon
local Addon = ns

-- The recipe vendors, built once at load from LibProfessionDB-1.0 (addon "ProfessionDB": recipes,
-- their recipe items and the NPCs that sell them) and LibItemDB-1.0 (addon "ItemDB": where those
-- NPCs stand). Addon.maps holds per map every place a vendor stands, keyed by HandyNotes'
-- coordinate; a vendor appears at each of its places as the same table.
--
-- On WoW: Forever, LibForeverProfessions-1.0 (an optional addon, rebuilt daily from what players see)
-- adds vendors the first library does not name, and places for those LibItemDB has none for.

-- LibItemDB's `side`: who can buy from a creature. "AH" and "" are both factions.
local SIDES = { A = "Alliance", H = "Horde" }

-- WoW: Forever's interface numbers: 1.60.x.
local FOREVER_LOW, FOREVER_HIGH = 16000, 16999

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

---LibForeverProfessions, when it is installed; nil on any other client than the one it is about.
---@return AddonForeverProfessions?
local function ForeverProfessions()
    local interface = select(4, GetBuildInfo())
    if interface < FOREVER_LOW or interface > FOREVER_HIGH then return nil end
    ---@type AddonForeverProfessions?
    local lib = LibStub("LibForeverProfessions-1.0", true)
    return lib
end

---A seller as a vendor on the maps, the first time it is met: where LibItemDB places it, else
---where LibForeverProfessions does, which does not say whose side it is on. False when neither has
---it on a map (a creature this client lacks, or one only in a dungeon).
---@param itemDB AddonItemDB
---@param forever AddonForeverProfessions?
---@param handyNotes AddonHandyNotes
---@param seller AddonRecipeSource
---@return AddonVendor|false
local function NewVendor(itemDB, forever, handyNotes, seller)
    local row = itemDB:GetNpcPlaces(seller.id)
    local name = row and row.name or seller.name or ("NPC " .. seller.id)
    ---@type AddonVendor
    local vendor = { name = name, side = row and SIDES[row.side], recipes = {} }
    local placed = false
    for _, place in ipairs(row and row.places or {}) do
        if place.uiMapID and place.points then
            placed = true
            for _, point in ipairs(place.points) do
                Place(handyNotes, place.uiMapID, point.x, point.y, vendor)
            end
        end
    end
    if not placed and forever then
        local _, uiMapID, x, y = forever:GetNPC(seller.id)
        if uiMapID and x and y then
            placed = true
            Place(handyNotes, uiMapID, x * 100, y * 100, vendor)
        end
    end
    return placed and vendor
end

---The faction and standing buying a recipe item needs, when LibItemDB says so.
---@param itemDB AddonItemDB
---@param item number
---@return number? faction
---@return number? standing
local function RequiredReputation(itemDB, item)
    if not itemDB.GetRequiredReputation then return nil, nil end
    local faction, standing = itemDB:GetRequiredReputation(item)
    if faction then Addon.standings[faction] = 0 end
    return faction, standing
end

---Whether a list has a value.
---@param list number[]
---@param value number
---@return boolean
local function Has(list, value)
    for _, entry in ipairs(list) do
        if entry == value then return true end
    end
    return false
end

---Adds LibForeverProfessions' vendors, and the recipes only it knows a vendor on a map for.
---@param forever AddonForeverProfessions
---@param professionDB AddonProfessionDB
---@param itemDB AddonItemDB
---@param Sell fun(spellID: number, seller: AddonRecipeSource): boolean
---@return number added recipes
local function AddForever(forever, professionDB, itemDB, Sell)
    local added = 0
    for _, profession in ipairs(forever:GetProfessions()) do
        for _, entry in ipairs(profession.recipes) do
            local spellID, item = entry.spell, entry.recipeItem
            if item and not professionDB:IsHiddenRecipe(spellID) then
                local sold = false
                for _, source in ipairs(forever:GetRecipeSources(entry)) do
                    if source.kind == "vendor" and source.npc then
                        sold = Sell(spellID, { id = source.npc, name = source.name }) or sold
                    end
                end
                if sold and not Addon.recipes[spellID] then
                    local orange, yellow, green, grey = forever:GetSkillColors(entry)
                    local faction, standing = RequiredReputation(itemDB, item)
                    Addon.recipes[spellID] = {
                        name = entry.name,
                        skill = profession.id,
                        learnedAt = entry.skill,
                        difficulty = yellow and green and grey and { orange, yellow, green, grey } or nil,
                        item = item,
                        faction = faction,
                        standing = standing,
                    }
                    Addon.skills[profession.id] = true
                    added = added + 1
                end
            end
        end
    end
    return added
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
    local forever = ForeverProfessions()

    ---Puts a recipe at a vendor; false when that is on no map.
    ---@param spellID number
    ---@param seller AddonRecipeSource
    ---@return boolean
    local function Sell(spellID, seller)
        local vendor = vendors[seller.id]
        if vendor == nil then
            vendor = NewVendor(itemDB, forever, handyNotes, seller)
            vendors[seller.id] = vendor
        end
        if not vendor then return false end
        if not Has(vendor.recipes, spellID) then vendor.recipes[#vendor.recipes + 1] = spellID end
        return true
    end

    ---@type fun(): number, number, AddonProfessionRecipe
    local nextRecipe = professionDB:Iterate()
    for skill, spellID, entry in nextRecipe do
        local item = not professionDB:IsHiddenRecipe(spellID) and professionDB:GetRecipeItem(spellID)
        local sources = item and professionDB:GetRecipeSources(spellID)
        local sellers = sources and sources.vendor
        if item and sellers then
            local faction, standing = RequiredReputation(itemDB, item)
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
                Sell(spellID, seller)
            end
        end
    end
    if forever then recipeCount = recipeCount + AddForever(forever, professionDB, itemDB, Sell) end
    for _, vendor in pairs(vendors) do
        if vendor then
            vendorCount = vendorCount + 1
            table.sort(vendor.recipes, ByOrder)
        end
    end
    Addon.Log("data", ("%d recipes, %d vendors on a map"):format(recipeCount, vendorCount))
end
