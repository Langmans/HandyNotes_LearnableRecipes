local _, ns = ...
---@type Addon
local Addon = ns

-- What each of the player's characters knows, saved account-wide in the saved variables'
-- `characters`, so the "other characters" option can show their recipes too. Per character: name,
-- realm, class file, faction, professions (skill line -> rank) and known (recipe spell ID -> true
-- or false). No single source is complete, so four answer:
--   - the spellbook at login: a true is reliable, a false proves nothing, so only trues are kept;
--   - the profession window: WoW: Forever's says `learned` for each recipe of the profession it
--     shows, Classic Era's lists only the known ones;
--   - NEW_RECIPE_LEARNED, the moment a recipe is learned (Core.lua);
--   - the recipe item's tooltip ("Already known"), asked once per item and session when the map
--     shows a recipe nothing else has answered for (Addon.KnowsSelf).

local SCANNER = Addon.Global("Scanner")
local EMPTY = {}

---This character's full name. WoW: Forever gives characters a surname, returned as UnitName's
---second value and joined as NameUtil.GetUnitFullName does; two characters can share a first name.
---@return string
function Addon.PlayerName()
    local name, surname = UnitName("player")
    if not surname or surname == "" then return name end
    local consts = Constants and Constants.CharacterNameSeparatorConsts
    return name .. (consts and consts.CHARACTERNAME_SURNAME_SEPARATOR or " ") .. surname
end

---"Name-Realm", or the name alone where the client gives no realm (WoW: Forever, whose full names
---are unique in the whole region).
---@return string
function Addon.CharacterKey()
    local realm = GetRealmName()
    if realm == "" then return Addon.PlayerName() end
    return Addon.PlayerName() .. "-" .. realm
end

---Drops broken saved entries, and creates or updates this character's. On ADDON_LOADED.
function Addon.LoadCharacter()
    local characters = Addon.db.characters
    for key, character in pairs(characters) do
        if type(character) ~= "table" or type(character.name) ~= "string" then
            characters[key] = nil
        else
            if type(character.professions) ~= "table" then character.professions = {} end
            if type(character.known) ~= "table" then character.known = {} end
        end
    end
    local key = Addon.CharacterKey()
    local me = characters[key] or { professions = {}, known = {} }
    characters[key] = me
    me.name = Addon.PlayerName()
    me.realm = GetRealmName()
    local _, class = UnitClass("player")
    me.class = class
    me.faction = UnitFactionGroup("player")
    Addon.me = me
end

---The skill line of the recipes' profession with this name in the client's language. Classic
---Era names professions, not skill lines, in its skill list and its profession window.
---@param name string?
---@return number?
local function SkillLineNamed(name)
    for skill in pairs(Addon.skills) do
        ---@diagnostic disable-next-line: wrong-flavor-api
        if C_TradeSkillUI.GetTradeSkillDisplayName(skill) == name then return skill end
    end
    return nil
end

-- The rank per profession as the log has it last.
---@type table<number, number>
local logged = {}

---Reads this character's professions: on WoW: Forever from GetProfessions; on Classic Era, whose
---GetProfessions answers nothing, from the skill lines by name.
function Addon.ReadProfessions()
    ---@type table<number, AddonProfession>
    local professions = {}
    local indexes = { GetProfessions() }
    for slot = 1, 7 do
        local index = indexes[slot]
        if index then
            local _, _, rank, _, _, _, skill = GetProfessionInfo(index)
            if skill then professions[skill] = { rank = rank } end
        end
    end
    if not next(professions) and GetNumSkillLines then
        for index = 1, GetNumSkillLines() do
            ---@diagnostic disable-next-line: wrong-flavor-api
            local name, isHeader, _, rank = GetSkillLineInfo(index)
            local skill = not isHeader and SkillLineNamed(name)
            if skill then professions[skill] = { rank = rank } end
        end
    end
    Addon.me.professions = professions
    for skill, profession in pairs(professions) do
        if logged[skill] ~= profession.rank then
            logged[skill] = profession.rank
            Addon.Log("character", ("profession %d at %d"):format(skill, profession.rank))
        end
    end
end

---Marks every recipe the spellbook says this character knows.
function Addon.ScanSpellbook()
    local isKnown = C_SpellBook and C_SpellBook.IsSpellKnown or IsSpellKnown
    for spellID in pairs(Addon.recipes) do
        if isKnown(spellID) then Addon.me.known[spellID] = true end
    end
end

---Classic Era's profession window lists the recipes the character knows, each link holding the
---spell ID ("enchant:7755"). One it does not list proves nothing: a header can be collapsed.
---@return boolean read
local function ScanOldTradeSkill()
    ---@diagnostic disable-next-line: wrong-flavor-api
    local skill = SkillLineNamed(GetTradeSkillLine())
    if not skill then return false end
    ---@diagnostic disable-next-line: wrong-flavor-api
    for index = 1, GetNumTradeSkills() do
        ---@diagnostic disable-next-line: wrong-flavor-api
        local link = GetTradeSkillRecipeLink(index)
        local spellID = link and tonumber(link:match("enchant:(%d+)"))
        if spellID and Addon.recipes[spellID] then Addon.me.known[spellID] = true end
    end
    return true
end

---Reads `learned` for every recipe of the profession the window shows, unless it shows someone
---else's (a link, a guild member, an NPC) or its data is not ready yet.
---@return boolean read whether it learned anything
function Addon.ScanTradeSkill()
    local api = C_TradeSkillUI
    if not (api and api.GetRecipeInfo) then return ScanOldTradeSkill() end
    -- WoW: Forever's window from here on, checked for above.
    ---@diagnostic disable: wrong-flavor-api
    if
        api.IsTradeSkillLinked()
        or (api.IsTradeSkillGuild and api.IsTradeSkillGuild())
        or (api.IsNPCCrafting and api.IsNPCCrafting())
        or not api.IsTradeSkillReady()
    then
        return false
    end
    local info = api.GetBaseProfessionInfo()
    if not info then return false end
    for spellID, recipe in pairs(Addon.recipes) do
        if recipe.skill == info.professionID or recipe.skill == info.parentProfessionID then
            local data = api.GetRecipeInfo(spellID)
            if data then Addon.me.known[spellID] = data.learned end
        end
    end
    ---@diagnostic enable: wrong-flavor-api
    return true
end

---@type GameTooltip?
local scanner
-- Recipe items whose tooltip was read this session, and those asked of the client and not here yet.
---@type table<number, true>
local scanned, pending = {}, {}

---Whether a recipe item's tooltip says "Already known": through C_TooltipInfo on WoW: Forever,
---through a hidden tooltip of the addon's own where that is missing (Classic Era).
---@param itemID number
---@return boolean
local function TooltipKnows(itemID)
    if C_TooltipInfo then
        local data = C_TooltipInfo.GetItemByID(itemID)
        for _, line in ipairs(data and data.lines or EMPTY) do
            if line.leftText == ITEM_SPELL_KNOWN then return true end
        end
        return false
    end
    scanner = scanner or CreateFrame("GameTooltip", SCANNER, nil, "GameTooltipTemplate") --[[@as GameTooltip]]
    scanner:SetOwner(WorldFrame, "ANCHOR_NONE")
    scanner:SetHyperlink("item:" .. itemID)
    for i = 1, scanner:NumLines() do
        local line = _G[SCANNER .. "TextLeft" .. i] --[[@as FontString]]
        if line:GetText() == ITEM_SPELL_KNOWN then return true end
    end
    return false
end

---Whether this character knows a recipe. When nothing has answered for it, its recipe item's
---tooltip is read, once per session; an item the client has no data for is asked for first, and
---GET_ITEM_INFO_RECEIVED redraws the map once it is there.
---@param spellID number
---@param recipe AddonRecipe
---@return boolean
function Addon.KnowsSelf(spellID, recipe)
    local known = Addon.me.known
    if known[spellID] ~= nil then return known[spellID] end
    local item = recipe.item
    if scanned[item] then return false end
    if not C_Item.IsItemDataCachedByID(item) then
        if not pending[item] then
            pending[item] = true
            C_Item.RequestLoadItemDataByID(item)
        end
        return false
    end
    scanned[item] = true
    if not TooltipKnows(item) then return false end
    known[spellID] = true
    return true
end

---Whether an arrived item is one KnowsSelf asked for; it is not waited for any more.
---@param itemID number
---@return boolean
function Addon.ItemLoaded(itemID)
    if not pending[itemID] then return false end
    pending[itemID] = nil
    return true
end

---A faction's name and this character's standing with it (1-8; 0 when the client does not say).
---WoW: Forever answers through C_Reputation, Classic Era through GetFactionInfoByID.
---@param factionID number
---@return string? name
---@return number standing
function Addon.Faction(factionID)
    if C_Reputation and C_Reputation.GetFactionDataByID then
        local data = C_Reputation.GetFactionDataByID(factionID)
        return data and data.name, data and data.reaction or 0
    end
    ---@diagnostic disable-next-line: wrong-flavor-api
    local name, _, standing = GetFactionInfoByID(factionID)
    return name, standing or 0
end

---Reads the standing with every faction a recipe needs. Whether any changed, so the pins are
---drawn again only then: UPDATE_FACTION comes with every bit of reputation gained.
---@return boolean
function Addon.ReadStandings()
    local changed = false
    for factionID, last in pairs(Addon.standings) do
        local _, standing = Addon.Faction(factionID)
        if standing ~= last then
            Addon.standings[factionID] = standing
            changed = true
        end
    end
    return changed
end
