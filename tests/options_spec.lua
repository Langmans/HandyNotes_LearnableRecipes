-- The options: in HandyNotes' own settings, under Plugins, and a slash command that opens them.

describe("the options", function()
    it("start at their defaults", function()
        local client = NewClient():login()
        assert.is_false(client:option("alts"))
        assert.is_false(client:option("upcoming"))
        assert.is_false(client:option("known"))
        assert.is_true(client:option("minimap"))
        assert.equal(1, client:option("scale"))
        assert.equal(1, client:option("alpha"))
    end)

    it("list each setting with a label", function()
        local client = NewClient():login()
        local args = client.HandyNotes.options[ADDON_NAME].args
        for _, key in ipairs({ "alts", "upcoming", "known", "minimap", "scale", "alpha" }) do
            assert.is_string(args[key].name, key)
        end
    end)

    it("are kept, and only what differs from the defaults is saved", function()
        local client = NewClient():login()
        client:setOption("upcoming", true)
        client:setOption("scale", 1)
        client:fire("PLAYER_LOGOUT")
        local saved = _G[ADDON_NAME .. "DB"]
        assert.is_true(saved.upcoming)
        assert.is_nil(rawget(saved, "scale"))
        local again = NewClient({ saved = saved }):login()
        assert.is_true(again:option("upcoming"))
    end)

    it("let the player choose which route addon shows the way", function()
        local client = NewClient():login()
        local route = client.HandyNotes.options[ADDON_NAME].args.route
        assert.equal("auto", client.routeChoice(ADDON_NAME))
        route.set({}, "tomtom")
        assert.equal("tomtom", client.routeChoice(ADDON_NAME))
        client:fire("PLAYER_LOGOUT")
        assert.equal("tomtom", _G[ADDON_NAME .. "DB"].route)
    end)

    it("open from the slash command at the addon's page in HandyNotes", function()
        local client = NewClient():login()
        SlashCmdList[ADDON_NAME:upper()]("")
        assert.equal("HandyNotes", client.dialog.opened)
        assert.same({ "HandyNotes", "plugins", ADDON_NAME }, client.dialog.selected)
        assert.equal("/lrecipes", _G["SLASH_" .. ADDON_NAME:upper() .. "2"])
    end)
end)
