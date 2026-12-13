-- The log for _DebugLog (Debug.lua), on a stand-in for that addon's DLAPI.

describe("the debug log", function()
    local lines
    before_each(function()
        lines = {}
        _G.DLAPI = {
            DebugLog = function(tab, format, ...)
                lines[#lines + 1] = tab .. ": " .. format:format(...)
            end,
        }
    end)
    after_each(function()
        _G.DLAPI = nil
    end)

    it("has what was loaded, and the character's professions", function()
        NewClient():login()
        assert.truthy(lines[1]:find("^HandyNotes_LearnableRecipes: data~%d+ recipes, %d+ vendors on a map$"), lines[1])
        assert.are.equal("HandyNotes_LearnableRecipes: character~profession 197 at 50", lines[2])
    end)

    it("has a skill that went up, and a recipe learned", function()
        local client = NewClient():login()
        lines = {}
        client:fire("SKILL_LINES_CHANGED")
        assert.are.same({}, lines)
        client:fire("NEW_RECIPE_LEARNED", 7755)
        assert.are.same({ "HandyNotes_LearnableRecipes: character~learned recipe 7755" }, lines)
    end)

    it("says when ProfessionDB has no data", function()
        NewClient({ notReady = true }):login()
        assert.are.equal("HandyNotes_LearnableRecipes: WARN~data~ProfessionDB has no data: no recipes", lines[1])
    end)

    it("has a profession window that was read, and one that was not", function()
        local client = NewClient():login()
        lines = {}
        for _, read in ipairs({ false, true, true }) do
            client.ns.ScanTradeSkill = function()
                return read
            end
            client.ns:TRADE_SKILL_SHOW()
        end
        assert.are.same({
            "HandyNotes_LearnableRecipes: character~profession window not read",
            "HandyNotes_LearnableRecipes: character~profession window read",
        }, lines)
    end)

    it("has the route asked for", function()
        local client = NewClient():login()
        local mapID, nodes = next(client.ns.maps)
        local coord, vendor = next(nodes)
        client:handler().OnClick(nil, "RightButton", false, mapID, coord)
        assert.are.equal("HandyNotes_LearnableRecipes: route~to " .. vendor.name, lines[#lines])
    end)

    it("keeps a | from colouring the line, a ~ from ending a flag, and a % as it is", function()
        local log = NewClient():login().ns.Log
        lines = {}
        log("skin", "a | b ~8 100%")
        assert.are.same({ "HandyNotes_LearnableRecipes: skin~a || b ≈8 100%" }, lines)
    end)
end)
