-- LibForeverProfessions-1.0 next to LibProfessionDB and LibItemDB: more vendors, and places for
-- vendors LibItemDB has none for. The stand-in is ForeverProfessions in tests/wow.lua.

describe("the recipes with LibForeverProfessions", function()
    local ONLY_FOREVER, FOUND = Coord(25, 75), Coord(50, 60)

    ---The recipes of the vendor on a map's spot, by spell ID.
    local function recipesAt(client, mapID, coord)
        local vendor = (client.ns.maps[mapID] or {})[coord]
        return vendor and vendor.recipes
    end

    it("add the vendors only it knows, and recipes only it has", function()
        local client = NewClient({ foreverDB = true }):login()
        assert.same({ 3001, 3020 }, recipesAt(client, 1424, ONLY_FOREVER))
        assert.same(
            { FOUND, ONLY_FOREVER },
            (function()
                local coords = client:coords(1424)
                table.sort(coords, function(a, b)
                    return a > b
                end)
                return coords
            end)()
        )
        assert.same({
            name = "Forever Robe",
            skill = TAILORING,
            learnedAt = 45,
            difficulty = { 45, 60, 75, 90 },
            item = 2020,
        }, client.ns.recipes[3020])
    end)

    it("place a vendor LibItemDB has no place for", function()
        assert.is_nil(NewClient():login().ns.maps[1424])
        local client = NewClient({ foreverDB = true }):login()
        assert.same({ 3007 }, recipesAt(client, 1424, FOUND))
        assert.equal("Source 103", client.ns.maps[1424][FOUND].name)
    end)

    it("list a recipe once at a vendor both know", function()
        local with = recipesAt(NewClient({ foreverDB = true }):login(), 1429, Coord(50, 50))
        assert.same(recipesAt(NewClient():login(), 1429, Coord(50, 50)), with)
    end)

    it("leave out what has no recipe item, no vendor with a place, or was never in the game", function()
        local recipes = NewClient({ foreverDB = true }):login().ns.recipes
        for _, spellID in ipairs({ 3005, 3021, 3022, 3023 }) do
            assert.is_nil(recipes[spellID], spellID)
        end
    end)

    it("are the same as ever on Classic Era: its vendors are WoW: Forever's", function()
        assert.is_nil(NewClient({ foreverDB = true, interface = 11509 }):login().ns.maps[1424])
    end)
end)
