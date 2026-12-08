-- The pins on the world map and the minimap: which vendors show, and what their tooltip says.
-- The character is an Alliance tailor at 50 unless a test says otherwise (tests/wow.lua has the data).

local BOTH, BOTH_2, SAME_SPOT = Coord(50, 50), Coord(52.5, 60), Coord(50, 50.01)
local HINT = "Right-click: route there"
local OPEN_HINT = "Left-click: open in ProfessionsForever"

describe("the pins", function()
    it("register with HandyNotes under the addon's folder name", function()
        local client = NewClient():login()
        assert.truthy(client.HandyNotes.plugins[ADDON_NAME])
        assert.equal("Learnable Recipes", client.HandyNotes.options[ADDON_NAME].name)
    end)

    it("show a vendor at each of its places when it sells a recipe the character can learn now", function()
        local client = NewClient():login()
        assert.same({ BOTH, BOTH_2 }, client:coords(1429))
        local pin = client:pins(1429)[1]
        assert.equal("Interface\\Icons\\INV_Scroll_03", pin.icon)
        assert.equal(1, pin.scale)
        assert.equal(1, pin.alpha)
    end)

    it("leave out a vendor whose recipes need more skill", function()
        local client = NewClient():login()
        assert.same({}, client:coords(1453))
        client.professions[TAILORING] = 150
        client:fire("SKILL_LINES_CHANGED")
        assert.same({ Coord(40, 30) }, client:coords(1453))
        assert.equal(1, client:redraws())
    end)

    it("move a vendor that stands exactly where another one does a little, so both show", function()
        local client = NewClient({ professions = { [TAILORING] = 150 } }):login()
        assert.same({ BOTH, SAME_SPOT, BOTH_2 }, client:coords(1429))
        local names = { client:hover(1429, BOTH)[1], client:hover(1429, SAME_SPOT)[1] }
        table.sort(names)
        assert.same({ "Both Vendor", "Source 105" }, names)
    end)

    it("leave out the recipes of a profession the character does not have", function()
        local client = NewClient({ faction = "Horde" }):login()
        assert.same({}, client:coords(1454))
        client.professions[COOKING] = 75
        client:fire("SKILL_LINES_CHANGED")
        assert.same({ Coord(60, 70) }, client:coords(1454))
    end)

    it("leave out a vendor of the other faction", function()
        local client = NewClient({ professions = { [COOKING] = 100 } }):login()
        assert.same({}, client:coords(1454))
    end)

    it("leave out known recipes: a vendor with nothing else to learn goes", function()
        local client = NewClient({ spellbook = { [3001] = true } }):login()
        assert.same({ BOTH, BOTH_2 }, client:coords(1429), "Simple Bag is still to learn")
        client:fire("NEW_RECIPE_LEARNED", 3009)
        assert.same({}, client:coords(1429))
        assert.equal(1, client:redraws())
    end)

    it("leave out recipes never in the game, without a recipe item, without a placed vendor or vendor", function()
        local client = NewClient({ professions = { [TAILORING] = 300 } }):login()
        local texts = client:hover(1429, BOTH)
        assert.same({
            "Both Vendor",
            "Pattern: Simple Bag | ",
            "Pattern: Red Linen Shirt | 40",
            "Pattern: Blue Linen Vest | 55",
            HINT,
        }, texts)
        assert.is_nil(client.ns.recipes[3006])
        assert.is_nil(client.ns.recipes[3008])
    end)

    it("names a recipe without a name by its spell", function()
        local client = NewClient():login()
        assert.equal("Recipe 3007", client.ns.recipes[3007].name)
    end)

    it("show nothing for a map without vendors, and nothing at all while the libraries are not ready", function()
        local client = NewClient():login()
        assert.same({}, client:coords(1))
        local empty = NewClient({ notReady = true }):login()
        assert.same({}, empty:coords(1429))
    end)

    it("pass the options' scale and alpha on", function()
        local client = NewClient():login()
        client:setOption("scale", 1.5)
        client:setOption("alpha", 0.5)
        local pin = client:pins(1429)[1]
        assert.equal(1.5, pin.scale)
        assert.equal(0.5, pin.alpha)
        assert.equal(2, client:redraws())
    end)

    it("show on the minimap unless switched off", function()
        local client = NewClient():login()
        assert.same({ BOTH, BOTH_2 }, client:coords(1429, true))
        client:setOption("minimap", false)
        assert.same({}, client:coords(1429, true))
        assert.same({ BOTH, BOTH_2 }, client:coords(1429))
    end)
end)

describe("recipes not learnable yet", function()
    it("show greyed with the option on", function()
        local client = NewClient():login()
        client:setOption("upcoming", true)
        assert.same({ Coord(40, 30) }, client:coords(1453))
        client:hover(1429, BOTH)
        local lines = client.tooltip.lines
        assert.equal("Pattern: Blue Linen Vest", lines[4].text)
        assert.equal(0.5, lines[4].r)
        assert.equal(0.25, lines[3].r, "learnable now: green")
        assert.equal(1, lines[3].g)
    end)
end)

describe("recipes already known", function()
    it("show with the option on, dark grey with (known), and keep their vendor's pin", function()
        local client = NewClient({ spellbook = { [3001] = true, [3009] = true } }):login()
        assert.same({}, client:coords(1429))
        client:setOption("known", true)
        assert.same({ BOTH, BOTH_2 }, client:coords(1429))
        assert.same(
            { "Both Vendor", "Pattern: Simple Bag (known) | ", "Pattern: Red Linen Shirt (known) | 40", HINT },
            client:hover(1429, BOTH)
        )
        local line = client.tooltip.lines[3]
        assert.same({ 0.35, 0.35, 0.35 }, { line.r, line.g, line.b })
        assert.same({ 0.35, 0.35, 0.35 }, line.rightColour, "no skill-up colour")
    end)

    it("leave out the ones an alt knows", function()
        local alt =
            { name = "Alt", realm = "Realm", faction = "Alliance", professions = { [TAILORING] = { rank = 45 } } }
        alt.known = { [3001] = true, [3009] = true }
        local client = NewClient({ saved = { characters = { ["Alt-Realm"] = alt } }, professions = {} }):login()
        client:setOption("alts", true)
        client:setOption("known", true)
        assert.same({}, client:coords(1429))
    end)
end)

describe("recipes that need reputation", function()
    local QUARTERMASTER = Coord(81, 58)

    it("count as later while the standing is too low, with the requirement in red", function()
        local client = NewClient():login()
        assert.same({}, client:coords(1423))
        client:setOption("upcoming", true)
        assert.same({ QUARTERMASTER }, client:coords(1423))
        assert.same(
            { "Quartermaster", "Pattern: Argent Cloak | 30", "Requires Argent Dawn – Exalted", HINT },
            client:hover(1423, QUARTERMASTER)
        )
        local lines = client.tooltip.lines
        assert.equal(0.5, lines[2].r, "the name grey, as for more skill")
        assert.same({ 1, 0.125, 0.125 }, { lines[3].r, lines[3].g, lines[3].b })
    end)

    it("count as now once the standing is met (Classic Era), the requirement grey", function()
        local client = NewClient({ era = true, standings = { [ARGENT_DAWN] = 8 } }):login()
        assert.same({ QUARTERMASTER }, client:coords(1423))
        client:hover(1423, QUARTERMASTER)
        local lines = client.tooltip.lines
        assert.equal(0.25, lines[2].r, "learnable now: green")
        assert.same({ 0.5, 0.5, 0.5 }, { lines[3].r, lines[3].g, lines[3].b })
    end)

    it("redraw the pins when the standing with such a faction changes, not on every gain", function()
        local client = NewClient():login()
        client:fire("UPDATE_FACTION")
        assert.equal(0, client:redraws())
        client.standings[ARGENT_DAWN] = 8
        client:fire("UPDATE_FACTION")
        assert.equal(1, client:redraws())
        assert.same({ QUARTERMASTER }, client:coords(1423))
    end)

    it("show the requirement unchecked, grey, on a line only an alt can learn", function()
        local alt =
            { name = "Alt", realm = "Realm", faction = "Alliance", professions = { [TAILORING] = { rank = 100 } } }
        alt.known = {}
        local client = NewClient({ saved = { characters = { ["Alt-Realm"] = alt } }, professions = {} }):login()
        client:setOption("alts", true)
        assert.same(
            { "Quartermaster", "Pattern: Argent Cloak (Alt) | 30", "Requires Argent Dawn – Exalted", HINT },
            client:hover(1423, QUARTERMASTER)
        )
        assert.equal(0.5, client.tooltip.lines[3].r)
    end)

    it("are left alone with an ItemDB that does not say", function()
        local client = NewClient({ noReputation = true }):login()
        assert.same({ QUARTERMASTER }, client:coords(1423))
        assert.equal(3, #client:hover(1423, QUARTERMASTER))
    end)
end)

describe("the skill in the tooltip", function()
    local RED, ORANGE, YELLOW, GREEN, GREY =
        { 1, 0.125, 0.125 }, { 1, 0.5, 0.25 }, { 1, 1, 0 }, { 0.25, 0.75, 0.25 }, {
            0.5,
            0.5,
            0.5,
        }

    ---The colour of the skill on the line of a recipe, hovering the vendor of map 1429.
    ---@param client table
    ---@param recipe string
    ---@return number[]?
    local function skillColour(client, recipe)
        client:hover(1429, BOTH)
        for _, line in ipairs(client.tooltip.lines) do
            if line.text == "Pattern: " .. recipe then return line.rightColour end
        end
    end

    it("has the colour of the skill-up chance at the character's skill", function()
        local client = NewClient():login()
        assert.same(ORANGE, skillColour(client, "Red Linen Shirt"), "50: orange up to 65")
        for rank, colour in pairs({ [70] = YELLOW, [85] = GREEN, [95] = GREY }) do
            client.professions[TAILORING] = rank
            client:fire("SKILL_LINES_CHANGED")
            assert.same(colour, skillColour(client, "Red Linen Shirt"), "at " .. rank)
        end
    end)

    it("is red when the character needs more skill; the name stays grey", function()
        local client = NewClient():login()
        client:setOption("upcoming", true)
        client:hover(1429, BOTH)
        assert.same(RED, skillColour(client, "Blue Linen Vest"))
        assert.equal(0.5, client.tooltip.lines[4].r)
    end)

    it("takes the alt's skill on a line only an alt can learn", function()
        local alt = { name = "Alt", realm = "Realm", faction = "Horde", professions = { [COOKING] = { rank = 100 } } }
        alt.known = {}
        local client = NewClient({ saved = { characters = { ["Alt-Realm"] = alt } } }):login()
        client:setOption("alts", true)
        client:hover(1454, Coord(60, 70))
        assert.same(GREEN, client.tooltip.lines[2].rightColour, "Boar Ribs at 100: green")
        assert.same(ORANGE, client.tooltip.lines[3].rightColour, "Westfall Stew at 100: orange")
    end)

    it("keeps the line's colour without skill-up data", function()
        local client = NewClient():login()
        assert.same({ 0.25, 1, 0.25 }, skillColour(client, "Simple Bag"))
    end)
end)

describe("alts", function()
    local ALT = {
        name = "Alt",
        realm = "Realm",
        faction = "Horde",
        class = "WARRIOR",
        professions = { [COOKING] = { rank = 100 }, [TAILORING] = { rank = 45 } },
        known = { [3009] = true },
    }

    ---@return table
    local function saved()
        local copy = {}
        for k, v in pairs(ALT) do
            copy[k] = v
        end
        -- Another one, without professions: it never adds anything.
        local bob = { name = "Bob", realm = "Realm", faction = "Alliance" }
        return { characters = { ["Alt-Realm"] = copy, ["Bob-Realm"] = bob } }
    end

    it("count with the option on, each for its own faction's vendors", function()
        local client = NewClient({ saved = saved() }):login()
        assert.same({}, client:coords(1454))
        client:setOption("alts", true)
        assert.same({ Coord(60, 70) }, client:coords(1454))
        assert.same(
            { "Horde Vendor", "Pattern: Boar Ribs (Alt) | 75", "Pattern: Westfall Stew (Alt) | 75", HINT },
            client:hover(1454, Coord(60, 70))
        )
        assert.same(1, client.tooltip.lines[2].r, "only an alt can learn it: white")
    end)

    it("are named after a recipe this character can learn too", function()
        local client = NewClient({ saved = saved() }):login()
        client:setOption("alts", true)
        assert.same(
            { "Both Vendor", "Pattern: Simple Bag | ", "Pattern: Red Linen Shirt (Alt) | 40", HINT },
            client:hover(1429, BOTH)
        )
    end)

    it("are left out when the vendor will not sell to their faction", function()
        local client = NewClient({ saved = saved(), professions = {} }):login()
        client:setOption("alts", true)
        assert.same({}, client:coords(1453))
        client:setOption("upcoming", true)
        assert.same({}, client:coords(1453), "Alliance only, and the alt is Horde")
    end)
end)

describe("the tooltip", function()
    it("names the vendor and the recipes to learn there, by profession and skill", function()
        local client = NewClient():login()
        local texts, pin = client:hover(1429, BOTH)
        assert.same({ "Both Vendor", "Pattern: Simple Bag | ", "Pattern: Red Linen Shirt | 40", HINT }, texts)
        assert.equal(pin, client.tooltip.owner)
        assert.equal("ANCHOR_RIGHT", client.tooltip.anchor)
        assert.is_true(client.tooltip.shown)
        client:handler().OnLeave(pin)
        assert.is_false(client.tooltip.shown)
    end)

    it("opens to the left of a pin on the right half of the screen", function()
        local client = NewClient():login()
        client:hover(1429, BOTH, 900)
        assert.equal("ANCHOR_LEFT", client.tooltip.anchor)
    end)

    it("says a right click routes there, and the click hands the vendor to LibGoThere", function()
        local client = NewClient():login()
        local texts, pin = client:hover(1429, BOTH)
        assert.equal(HINT, texts[#texts])
        local handler = client:handler()
        handler.OnClick(pin, "RightButton", true, 1429, BOTH)
        handler.OnClick(pin, "LeftButton", false, 1429, BOTH)
        assert.same({}, client.routes)
        handler.OnClick(pin, "RightButton", false, 1429, BOTH_2)
        assert.same({ { ADDON_NAME, 1429, 0.525, 0.6, "Both Vendor" } }, client.routes)
    end)

    it("with ProfessionsForever, says a left click opens the first recipe to learn there, and does", function()
        local client = NewClient({ professionsForever = true }):login()
        local texts, pin = client:hover(1429, BOTH)
        assert.same(
            { "Both Vendor", "Pattern: Simple Bag | ", "Pattern: Red Linen Shirt | 40", OPEN_HINT, HINT },
            texts
        )
        local handler = client:handler()
        handler.OnClick(pin, "LeftButton", true, 1429, BOTH)
        assert.same({}, client.opened)
        handler.OnClick(pin, "LeftButton", false, 1429, BOTH)
        assert.same({ { 3009, TAILORING } }, client.opened, "Simple Bag, the first on the pin")
        assert.same({}, client.routes)
    end)

    it("with ProfessionsForever, opens nothing at a vendor only an alt can learn from", function()
        local alt = { name = "Alt", realm = "Realm", faction = "Horde", professions = { [COOKING] = { rank = 100 } } }
        alt.known = {}
        local client =
            NewClient({ professionsForever = true, saved = { characters = { ["Alt-Realm"] = alt } } }):login()
        client:setOption("alts", true)
        local texts, pin = client:hover(1454, Coord(60, 70))
        assert.equal(HINT, texts[#texts])
        assert.not_equal(OPEN_HINT, texts[#texts - 1])
        client:handler().OnClick(pin, "LeftButton", false, 1454, Coord(60, 70))
        assert.same({}, client.opened)
    end)

    it("stays empty for a coordinate the addon has no vendor at", function()
        local client = NewClient():login()
        client:hover(1429, Coord(1, 1))
        assert.same({}, client.tooltip.lines)
        assert.is_nil(client.tooltip.owner)
    end)
end)
