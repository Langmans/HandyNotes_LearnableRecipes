-- What the addon knows about the player's characters: professions, known recipes, saved per
-- character in the saved variables.

local BOTH = Coord(50, 50)

---This character's saved entry.
---@param client table
---@return table
local function me(client)
    return client.ns.me
end

describe("the character", function()
    it("is saved by name and realm, with class, faction and professions", function()
        local client = NewClient():login()
        local entry = _G[ADDON_NAME .. "DB"].characters["Me-Realm"]
        assert.equal(me(client), entry)
        assert.equal("Me", entry.name)
        assert.equal("MAGE", entry.class)
        assert.equal("Alliance", entry.faction)
        assert.same({ [TAILORING] = { rank = 50 } }, entry.professions)
    end)

    it("is saved by its full name alone where the client has no realms (WoW: Forever)", function()
        NewClient({ realm = "", surname = "Smith" }):login()
        assert.truthy(_G[ADDON_NAME .. "DB"].characters["Me Smith"])
    end)

    it("keeps what an earlier session learned, and drops broken entries", function()
        local saved = {
            characters = {
                ["Me-Realm"] = { name = "Me", realm = "Realm", known = { [3001] = true } },
                broken = "x",
                nameless = {},
            },
        }
        local client = NewClient({ saved = saved }):login()
        assert.is_true(me(client).known[3001])
        assert.is_nil(saved.characters.broken)
        assert.is_nil(saved.characters.nameless)
    end)

    it("reads its professions from the skill lines on Classic Era", function()
        local client = NewClient({ era = true, professions = { [TAILORING] = 60, [COOKING] = 10 } }):login()
        assert.same({ [TAILORING] = { rank = 60 }, [COOKING] = { rank = 10 } }, me(client).professions)
    end)
end)

describe("known recipes", function()
    it("come from the spellbook at login", function()
        local client = NewClient({ spellbook = { [3001] = true } }):login()
        assert.is_true(me(client).known[3001])
        assert.is_nil(me(client).known[3009])
    end)

    it("come from WoW: Forever's profession window, true and false, unless it shows someone else's", function()
        local client = NewClient():login()
        client.window = { skill = TAILORING, learned = { [3001] = true, [3009] = true }, linked = true }
        client:fire("TRADE_SKILL_LIST_UPDATE")
        assert.is_nil(me(client).known[3001])
        client.window.linked, client.window.ready = false, false
        client:fire("TRADE_SKILL_SHOW")
        assert.is_nil(me(client).known[3001], "not ready yet")
        client.window.ready = true
        client:fire("TRADE_SKILL_LIST_UPDATE")
        assert.is_true(me(client).known[3001])
        assert.same({}, client:coords(1429))
        client.window.learned[3001] = false
        client:fire("TRADE_SKILL_LIST_UPDATE")
        assert.is_false(me(client).known[3001])
        assert.equal(2, client:redraws(), "once per window it read")
    end)

    it("are left alone by a profession window without a profession", function()
        local client = NewClient():login()
        client.window = {}
        client:fire("TRADE_SKILL_SHOW")
        assert.same({}, me(client).known)
    end)

    it("come from Classic Era's profession window, which lists only known recipes", function()
        local client = NewClient({ era = true }):login()
        assert.is_false(client.events.TRADE_SKILL_LIST_UPDATE ~= nil, "an unknown event there")
        client.window = { skill = TAILORING, list = { 3001, 4444 } }
        client:fire("TRADE_SKILL_UPDATE")
        assert.is_true(me(client).known[3001])
        assert.is_nil(me(client).known[4444])
        client.window = { skill = 999, list = { 3009 } }
        client:fire("TRADE_SKILL_SHOW")
        assert.is_nil(me(client).known[3009], "a window of a profession the data lacks")
    end)

    it("come from a recipe item's tooltip saying it is already known, each item asked once", function()
        local client = NewClient({ tooltipKnown = { [2009] = true } }):login()
        assert.same({ BOTH, Coord(52.5, 60) }, client:coords(1429), "Red Linen Shirt is still to learn")
        assert.is_true(me(client).known[3009])
        assert.is_nil(me(client).known[3001])
        assert.equal(2, client.scans)
        client:coords(1429)
        assert.equal(2, client.scans)
    end)

    it("come from a hidden tooltip of the addon's own on Classic Era", function()
        local client = NewClient({ era = true, tooltipKnown = { [2001] = true, [2009] = true } }):login()
        assert.same({}, client:coords(1429))
        assert.equal(_G[ADDON_NAME .. "Scanner"], client.scanner)
        assert.equal("ANCHOR_NONE", client.scanner.anchor)
    end)

    it("wait for a recipe item the client has no data for yet", function()
        local client = NewClient({ tooltipKnown = { [2009] = true }, uncached = { [2009] = true } }):login()
        client:coords(1429)
        assert.same({ 2009 }, client.requested)
        assert.is_nil(me(client).known[3009])
        client:fire("GET_ITEM_INFO_RECEIVED", 1234, true)
        assert.equal(0, client:redraws(), "not one the addon asked for")
        client.uncached[2009] = nil
        client:fire("GET_ITEM_INFO_RECEIVED", 2009, true)
        assert.equal(1, client:redraws())
        client:coords(1429)
        assert.is_true(me(client).known[3009])
        client:fire("GET_ITEM_INFO_RECEIVED", 2009, true)
        assert.equal(1, client:redraws(), "asked for once")
    end)

    it("are not asked of a tooltip on a client without either kind", function()
        local client = NewClient({ noTooltipInfo = true }):login()
        client:coords(1429)
        assert.equal(1, client.scans, "the hidden tooltip, as on Classic Era")
    end)
end)
