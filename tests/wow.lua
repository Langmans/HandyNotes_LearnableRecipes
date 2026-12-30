-- A simulated client for the addon: HandyNotes (its plugin registry and coordinates), the two data
-- libraries (LibProfessionDB-1.0, LibItemDB-1.0), AceEvent and AceConfigDialog, LibGoThere, the
-- character (name, faction, professions, spellbook, profession window) and the tooltips.
-- NewClient() resets the globals and loads the .toc's files; client:login() fires the events of a
-- login.

---@class TestClientOptions
---@field name string? the folder name the addon is loaded as; default the real one
---@field era boolean? Classic Era: professions from the skill lines, the old profession window, no C_TooltipInfo
---@field faction string? default "Alliance"
---@field realm string? default "Realm"; "" as on WoW: Forever
---@field surname string? a second value from UnitName("player"), as on WoW: Forever
---@field professions table<number, number>? skill line -> rank; default Tailoring 50
---@field spellbook table<number, true>? recipe spell IDs IsSpellKnown says yes to
---@field tooltipKnown table<number, true>? recipe items whose tooltip says "Already known"
---@field uncached table<number, true>? recipe items the client has no data for yet
---@field saved table? the saved variables from an earlier session
---@field noTooltipInfo boolean? WoW: Forever without C_TooltipInfo
---@field notReady boolean? LibProfessionDB has no data
---@field noReputation boolean? LibItemDB without GetRequiredReputation
---@field foreverDB boolean? LibForeverProfessions-1.0 installed
---@field interface number? the client's interface number; default 16001, WoW: Forever
---@field standings table<number, number>? faction -> standing (1-8); default Neutral (4)
---@field professionsForever boolean? ProfessionsForever loaded: its global, noting which recipes it opened

local ALREADY_KNOWN = "Already known"

-- Skill lines, as LibProfessionDB names them.
TAILORING, COOKING = 197, 185
local PROFESSION_NAMES = { [TAILORING] = "Tailoring", [COOKING] = "Cooking" }

-- The recipes LibProfessionDB holds: spell ID -> profession, entry, recipe item, vendors.
-- difficulty: the skill-up tiers { orange, yellow, green, grey }.
RECIPES = {
    [3001] = {
        TAILORING,
        { name = "Red Linen Shirt", requiredSkill = 40, difficulty = { 40, 65, 80, 95 } },
        2001,
        { 100 },
    },
    [3002] = {
        TAILORING,
        { name = "Blue Linen Vest", requiredSkill = 55, difficulty = { 55, 70, 85, 100 } },
        2002,
        { 100 },
    },
    [3003] = { TAILORING, { name = "Haunting Silk", requiredSkill = 150 }, 2003, { 101 } },
    [3004] = {
        COOKING,
        { name = "Westfall Stew", requiredSkill = 75, difficulty = { 75, 115, 135, 155 } },
        2004,
        { 102 },
    },
    -- The same skill as Westfall Stew: sorted by name.
    [3010] = {
        COOKING,
        { name = "Boar Ribs", requiredSkill = 75, difficulty = { 75, 80, 100, 120 } },
        2010,
        { 102 },
    },
    -- Never in the game (IsHiddenRecipe).
    [3005] = { TAILORING, { name = "Hidden Robe", requiredSkill = 10 }, 2005, { 100 } },
    -- Taught by a trainer: no recipe item.
    [3006] = { TAILORING, { name = "Trainer Cloak", requiredSkill = 20 }, nil, { 100 } },
    -- Sold by a vendor LibItemDB has no place for.
    [3007] = { TAILORING, { requiredSkill = 30 }, 2007, { 103 } },
    -- No vendor at all.
    [3008] = { TAILORING, { name = "Dropped Gloves", requiredSkill = 30 }, 2008, nil },
    -- No skill given: learnable from the start.
    [3009] = { TAILORING, { name = "Simple Bag" }, 2009, { 100 } },
    -- Needs Argent Dawn at Exalted (REPUTATION).
    [3011] = { TAILORING, { name = "Argent Cloak", requiredSkill = 30 }, 2011, { 106 } },
}

-- The reputation recipe items need, as LibItemDB gives it: item -> faction, standing (8 Exalted).
ARGENT_DAWN = 529
REPUTATION = { [2011] = { ARGENT_DAWN, 8 } }
local FACTION_NAMES = { [ARGENT_DAWN] = "Argent Dawn" }

-- Where LibItemDB places the vendors; 103 has no row, 104 only a dungeon.
NPCS = {
    [100] = {
        name = "Both Vendor",
        side = "AH",
        places = { { uiMapID = 1429, points = { { x = 50, y = 50 }, { x = 52.5, y = 60 } } } },
    },
    [101] = {
        name = "Alliance Vendor",
        side = "A",
        places = { { uiMapID = 1453, points = { { x = 40, y = 30 } } }, { instance = "Gnomeregan" } },
    },
    [102] = { name = "Horde Vendor", side = "H", places = { { uiMapID = 1454, points = { { x = 60, y = 70 } } } } },
}
-- Recipe 3003 is also sold by a vendor standing exactly where vendor 100 stands.
RECIPES[3003][4] = { 101, 105 }
NPCS[105] = { side = "", places = { { uiMapID = 1429, points = { { x = 50, y = 50 } } } } }
-- The Argent Dawn's quartermaster, in the Eastern Plaguelands.
NPCS[106] = { name = "Quartermaster", side = "AH", places = { { uiMapID = 1423, points = { { x = 81, y = 58 } } } } }

---The libraries the addon finds through LibStub.
---@param notReady boolean?
---@param noReputation boolean? an ItemDB from before GetRequiredReputation
---@return table professionDB, table itemDB
local function Libraries(notReady, noReputation)
    local professionDB = {}
    function professionDB:IsReady()
        return not notReady
    end
    function professionDB:Iterate()
        local spellID
        return function()
            local recipe
            spellID, recipe = next(RECIPES, spellID)
            if spellID then return recipe[1], spellID, recipe[2] end
        end
    end
    function professionDB:GetName(_, spellID)
        return RECIPES[spellID][2].name and ("Pattern: " .. RECIPES[spellID][2].name)
    end
    function professionDB:GetRecipeItem(spellID)
        return RECIPES[spellID][3], false
    end
    function professionDB:IsHiddenRecipe(spellID)
        return spellID == 3005
    end
    function professionDB:GetRecipeSources(spellID)
        local npcs = RECIPES[spellID][4]
        if not npcs then return { trainer = { { id = 1 } } } end
        local vendor = {}
        for i, npc in ipairs(npcs) do
            vendor[i] = { id = npc, name = "Source " .. npc }
        end
        return { vendor = vendor }
    end
    local itemDB = {}
    function itemDB:IsReady()
        return true
    end
    function itemDB:GetNpcPlaces(npcID)
        return NPCS[npcID]
    end
    if not noReputation then
        function itemDB:GetRequiredReputation(itemID)
            local need = REPUTATION[itemID]
            if need then return need[1], need[2] end
        end
    end
    return professionDB, itemDB
end

---LibForeverProfessions-1.0, its functions answering as the real library's do. 3001 is sold by vendor
---100, which LibItemDB knows too, and by 200, which only this library places; 3007 by 103, which
---LibItemDB has no place for; 3020 is a recipe only it has; 3021 has no recipe item, 3005 was never
---in the game, 3022 is sold by 201, which has no place, 3023 drops.
---@return table
local function ForeverProfessions()
    local npcs = { [103] = { "Found Vendor", 1424, 0.5, 0.6 }, [200] = { "Forever Vendor", 1424, 0.25, 0.75 } }
    local function vendor(id)
        return { kind = "vendor", npc = id, name = npcs[id] and npcs[id][1] or "Lost Vendor" }
    end
    local sources = {
        [3001] = { { kind = "trainer", trainers = {} }, vendor(100), vendor(200) },
        [3005] = { vendor(200) },
        [3007] = { vendor(103) },
        [3020] = { vendor(200) },
        [3021] = { vendor(200) },
        [3022] = { vendor(201) },
        [3023] = { { kind = "drop", npc = 300, name = "Bandit" } },
    }
    local recipes = {
        { spell = 3001, name = "Red Linen Shirt", skill = 40, recipeItem = 2001 },
        { spell = 3005, name = "Hidden Robe", skill = 10, recipeItem = 2005 },
        { spell = 3007, name = "Placed Shirt", skill = 30, recipeItem = 2007 },
        { spell = 3020, name = "Forever Robe", skill = 45, yellow = 60, grey = 90, recipeItem = 2020 },
        { spell = 3021, name = "Taught Robe", skill = 1 },
        { spell = 3022, name = "Lost Robe", skill = 1, recipeItem = 2022 },
        { spell = 3023, name = "Dropped Robe", skill = 1, recipeItem = 2023 },
    }
    local lib = {}
    function lib:GetProfessions()
        return { { id = TAILORING, name = "Tailoring", recipes = recipes } }
    end
    function lib:GetRecipeSources(recipe)
        return sources[recipe.spell]
    end
    function lib:GetSkillColors(recipe)
        local green = recipe.yellow and recipe.grey and math.floor((recipe.yellow + recipe.grey) / 2) or nil
        return recipe.skill, recipe.yellow, green, recipe.grey
    end
    function lib:GetNPC(id)
        if npcs[id] then return unpack(npcs[id]) end
    end
    return lib
end

---A frame: its scripts and events.
---@return table
local function Frame()
    local f = { scripts = {} }
    function f:SetScript(name, fn)
        self.scripts[name] = fn
    end
    return f
end

---@param options TestClientOptions?
---@return table client
function NewClient(options)
    options = options or {}
    local name = options.name or ADDON_NAME
    _G.GetBuildInfo = function()
        return "", "1", "", options.interface or 16001
    end
    local client = { options = options, sent = {}, events = {}, routes = {}, requested = {}, opened = {} }
    local professions = options.professions or { [TAILORING] = 50 }
    client.professions = professions
    local spellbook = options.spellbook or {}
    local tooltipKnown = options.tooltipKnown or {}
    local uncached = options.uncached or {}
    client.uncached = uncached

    _G[name .. "DB"] = options.saved

    local professionDB, itemDB = Libraries(options.notReady, options.noReputation)
    local handyNotes = { plugins = {}, options = {} }
    function handyNotes:RegisterPluginDB(pluginName, handler, optionsTable)
        assert(not self.plugins[pluginName], pluginName .. " is already registered")
        self.plugins[pluginName] = handler
        self.options[pluginName] = optionsTable
    end
    function handyNotes:getCoord(x, y)
        return math.floor(x * 10000 + 0.5) * 10000 + math.floor(y * 10000 + 0.5)
    end
    function handyNotes:getXY(id)
        return math.floor(id / 10000) / 10000, (id % 10000) / 10000
    end
    client.HandyNotes = handyNotes

    client.dialog = {}
    local routeChoices = {}
    local libs = {
        ["LibProfessionDB-1.0"] = professionDB,
        ["LibItemDB-1.0"] = itemDB,
        ["LibForeverProfessions-1.0"] = options.foreverDB and ForeverProfessions() or nil,
        -- Embedded from Libs\ in the game (its own repository has its tests); here it only notes
        -- where it was asked to send the player.
        ["LibGoThere-1.0"] = {
            Navigate = function(_, owner, mapID, x, y, label)
                client.routes[#client.routes + 1] = { owner, mapID, x, y, label }
                return "tomtom"
            end,
            -- client.routeChoice(owner): the route addon chosen there.
            Prefer = function(_, owner, Get)
                routeChoices[owner] = Get
            end,
            Option = function(_, owner, Set)
                return {
                    type = "select",
                    get = routeChoices[owner],
                    set = function(_, id)
                        Set(id)
                    end,
                }
            end,
        },
        ["AceAddon-3.0"] = {
            GetAddon = function(_, addon)
                assert(addon == "HandyNotes", "no addon " .. addon)
                return handyNotes
            end,
        },
        ["AceConfigDialog-3.0"] = {
            Open = function(_, app)
                client.dialog.opened = app
            end,
            SelectGroup = function(_, app, ...)
                client.dialog.selected = { app, ... }
            end,
        },
        ["AceEvent-3.0"] = {
            Embed = function(_, target)
                function target:RegisterEvent(event, method)
                    client.events[event] = method or event
                end
                function target:SendMessage(message, ...)
                    client.sent[#client.sent + 1] = { message, ... }
                end
                client.eventTarget = target
                return target
            end,
        },
    }
    _G.LibStub = setmetatable({}, {
        __call = function(_, lib, silent)
            assert(libs[lib] or silent, "no library " .. lib)
            return libs[lib]
        end,
    })

    -- ProfessionsForever's global; its own window is not simulated, only what it was asked to open.
    _G.ProfessionsForever = options.professionsForever
            and {
                UI = {
                    OpenRecipe = function(_, recipeID, skillLine)
                        client.opened[#client.opened + 1] = { recipeID, skillLine }
                    end,
                },
            }
        or nil

    -- The character.
    _G.GetRealmName = function()
        return options.realm or "Realm"
    end
    _G.UnitName = function()
        return "Me", options.surname
    end
    _G.UnitClass = function()
        return "Mage", "MAGE"
    end
    _G.UnitFactionGroup = function()
        return options.faction or "Alliance"
    end
    _G.Constants = options.surname and { CharacterNameSeparatorConsts = { CHARACTERNAME_SURNAME_SEPARATOR = " " } }
        or nil

    ---The skill lines in the order the client lists them.
    local function ordered()
        local lines = {}
        for skill in pairs(professions) do
            lines[#lines + 1] = skill
        end
        table.sort(lines)
        return lines
    end
    -- Classic Era has a GetProfessions too, which answers nothing.
    _G.GetProfessions = function()
        if options.era then return end
        local indexes = {}
        for i in ipairs(ordered()) do
            indexes[i] = i
        end
        return unpack(indexes)
    end
    _G.GetProfessionInfo = function(index)
        local skill = ordered()[index]
        return PROFESSION_NAMES[skill], nil, professions[skill], 300, nil, nil, skill
    end
    if options.era then
        _G.GetNumSkillLines = function()
            return #ordered() + 1
        end
        _G.GetSkillLineInfo = function(index)
            if index == 1 then return "Professions", true end
            local skill = ordered()[index - 1]
            return PROFESSION_NAMES[skill], false, nil, professions[skill], nil, nil, 300
        end
    else
        _G.GetNumSkillLines, _G.GetSkillLineInfo = nil, nil
    end

    -- Reputation: client.standings, faction -> standing. WoW: Forever asks C_Reputation (a table),
    -- Classic Era GetFactionInfoByID (name, description, standing).
    client.standings = options.standings or {}
    _G.FACTION_STANDING_LABEL4, _G.FACTION_STANDING_LABEL8 = "Neutral", "Exalted"
    if options.era then
        _G.C_Reputation = nil
        _G.GetFactionInfoByID = function(factionID)
            return FACTION_NAMES[factionID], "", client.standings[factionID] or 4
        end
    else
        _G.GetFactionInfoByID = nil
        _G.C_Reputation = {
            GetFactionDataByID = function(factionID)
                local name = FACTION_NAMES[factionID]
                return name and { name = name, reaction = client.standings[factionID] or 4 }
            end,
        }
    end

    _G.C_SpellBook = {
        IsSpellKnown = function(spellID)
            return spellbook[spellID] == true
        end,
    }
    _G.IsSpellKnown = nil

    -- The profession window: client.window = { skill = ..., learned = { [spellID] = bool }, ... }.
    client.window = {}
    if options.era then
        _G.C_TradeSkillUI = {
            GetTradeSkillDisplayName = function(skill)
                return PROFESSION_NAMES[skill] or ""
            end,
        }
        _G.GetTradeSkillLine = function()
            return PROFESSION_NAMES[client.window.skill] or "UNKNOWN"
        end
        _G.GetNumTradeSkills = function()
            return #(client.window.list or {})
        end
        _G.GetTradeSkillRecipeLink = function(index)
            local spellID = client.window.list[index]
            return spellID and ("|cffffffff|Henchant:" .. spellID .. "|h[x]|h|r")
        end
    else
        _G.GetTradeSkillLine, _G.GetNumTradeSkills, _G.GetTradeSkillRecipeLink = nil, nil, nil
        _G.C_TradeSkillUI = {
            GetProfessionInfoBySkillLineID = function(skill)
                return { professionName = PROFESSION_NAMES[skill] or "" }
            end,
            GetBaseProfessionInfo = function()
                return client.window.skill and { professionID = client.window.skill }
            end,
            GetRecipeInfo = function(spellID)
                local learned = client.window.learned and client.window.learned[spellID]
                if learned == nil then return nil end
                return { learned = learned }
            end,
            IsTradeSkillLinked = function()
                return client.window.linked == true
            end,
            IsTradeSkillReady = function()
                return client.window.ready ~= false
            end,
        }
    end

    -- Items and their tooltips.
    _G.ITEM_SPELL_KNOWN = ALREADY_KNOWN
    _G.C_Item = {
        IsItemDataCachedByID = function(itemID)
            return not uncached[itemID]
        end,
        RequestLoadItemDataByID = function(itemID)
            client.requested[#client.requested + 1] = itemID
        end,
    }
    ---The tooltip lines of a recipe item.
    local function tooltipLines(itemID)
        local lines = { "Pattern " .. itemID, "Requires Tailoring" }
        if tooltipKnown[itemID] then lines[#lines + 1] = ALREADY_KNOWN end
        return lines
    end
    client.scans = 0
    if options.era or options.noTooltipInfo then
        _G.C_TooltipInfo = nil
    else
        _G.C_TooltipInfo = {
            GetItemByID = function(itemID)
                client.scans = client.scans + 1
                local data = { lines = {} }
                for i, text in ipairs(tooltipLines(itemID)) do
                    data.lines[i] = { leftText = text }
                end
                return data
            end,
        }
    end
    _G.WorldFrame = {}
    -- Only the hidden scanning tooltip is made with CreateFrame("GameTooltip"); its lines are
    -- font strings named after it, as GameTooltipTemplate makes them.
    _G.CreateFrame = function(frameType, frameName, _, template)
        local frame = Frame()
        if frameType ~= "GameTooltip" then return frame end
        assert(template == "GameTooltipTemplate")
        client.scanner = frame
        if frameName then _G[frameName] = frame end
        local count = 0
        function frame:SetOwner(owner, anchor)
            self.owner, self.anchor = owner, anchor
        end
        function frame:SetHyperlink(link)
            client.scans = client.scans + 1
            local lines = tooltipLines(tonumber(link:match("item:(%d+)")))
            count = #lines
            for i, text in ipairs(lines) do
                _G[frameName .. "TextLeft" .. i] = {
                    GetText = function()
                        return text
                    end,
                }
            end
        end
        function frame:NumLines()
            return count
        end
        return frame
    end

    -- The world map's tooltip.
    local tooltip = { lines = {} }
    function tooltip:SetOwner(owner, anchor)
        self.owner, self.anchor, self.lines = owner, anchor, {}
    end
    function tooltip:AddLine(text, r, g, b)
        self.lines[#self.lines + 1] = { text = text, r = r, g = g, b = b }
    end
    function tooltip:AddDoubleLine(left, right, r, g, b, rightR, rightG, rightB)
        self.lines[#self.lines + 1] =
            { text = left, right = right, r = r, g = g, b = b, rightColour = { rightR, rightG, rightB } }
    end
    function tooltip:Show()
        self.shown = true
    end
    function tooltip:Hide()
        self.shown = false
    end
    _G.GameTooltip = tooltip
    client.tooltip = tooltip
    _G.UIParent = {
        GetCenter = function()
            return 500, 400
        end,
    }

    _G.SlashCmdList = {}
    _G.wipe = function(t)
        for k in pairs(t) do
            t[k] = nil
        end
        return t
    end
    _G.C_EventUtils = {
        IsEventValid = function(event)
            if options.era then return event ~= "TRADE_SKILL_LIST_UPDATE" end
            return event ~= "TRADE_SKILL_UPDATE"
        end,
    }

    local ns = {}
    for _, file in ipairs(TOC_FILES) do
        assert(loadfile(file))(name, ns)
    end
    client.ns = ns
    client.name = name

    ---Fires an event at the addon, as AceEvent does: the method named for it, with the event's name first.
    function client:fire(event, ...)
        local method = self.events[event]
        if not method then return false end
        self.eventTarget[method](self.eventTarget, event, ...)
        return true
    end

    ---The events of a login: the addon loaded, then the player in the world.
    function client:login()
        self:fire("ADDON_LOADED", "SomeOtherAddon")
        self:fire("ADDON_LOADED", name)
        self:fire("PLAYER_LOGIN")
        return self
    end

    ---The plugin's handler, as HandyNotes holds it.
    function client:handler()
        return assert(handyNotes.plugins[name], "plugin not registered")
    end

    ---The pins of a map, sorted by coordinate: { coord, icon, scale, alpha } each.
    function client:pins(mapID, minimap)
        local pins = {}
        local handler = self:handler()
        for coord, otherMap, icon, scale, alpha in handler:GetNodes2(mapID, minimap) do
            assert(otherMap == nil)
            pins[#pins + 1] = { coord = coord, icon = icon, scale = scale, alpha = alpha }
        end
        table.sort(pins, function(a, b)
            return a.coord < b.coord
        end)
        return pins
    end

    ---The coordinates of a map's pins.
    function client:coords(mapID, minimap)
        local coords = {}
        for i, pin in ipairs(self:pins(mapID, minimap)) do
            coords[i] = pin.coord
        end
        return coords
    end

    ---The tooltip's lines as text, a double line as "left | right".
    function client:hover(mapID, coord, x)
        local pin = {
            GetCenter = function()
                return x or 100, 100
            end,
        }
        self:handler().OnEnter(pin, mapID, coord)
        local texts = {}
        for i, line in ipairs(tooltip.lines) do
            texts[i] = line.right and (line.text .. " | " .. line.right) or line.text
        end
        return texts, pin
    end

    ---How often the addon asked HandyNotes to redraw its pins.
    function client:redraws()
        local n = 0
        for _, message in ipairs(self.sent) do
            if message[1] == "HandyNotes_NotifyUpdate" and message[2] == name then n = n + 1 end
        end
        return n
    end

    ---The plugin's options: the value an option shows, and setting one as a click would.
    function client.routeChoice(owner)
        return routeChoices[owner]()
    end
    function client:option(key)
        local group = handyNotes.options[name]
        return group.get({ key })
    end
    function client:setOption(key, value)
        local group = handyNotes.options[name]
        group.set({ key }, value)
    end

    return client
end

---A map coordinate as HandyNotes packs it, x and y in percent.
---@param x number
---@param y number
---@return number
function Coord(x, y)
    return math.floor(x * 100 + 0.5) * 10000 + math.floor(y * 100 + 0.5)
end
