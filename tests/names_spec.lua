-- Every name the game or another addon sees comes from the folder name, so a rename is the folder
-- and the .toc. Loaded as "Tester" here.

describe("the names", function()
    it("follow the folder name", function()
        local client = NewClient({ name = "Tester", era = true }):login()
        assert.truthy(client.HandyNotes.plugins.Tester)
        assert.is_table(_G.TesterDB)
        assert.equal("/tester", _G.SLASH_TESTER1)
        assert.is_function(SlashCmdList.TESTER)
        client:coords(1429)
        assert.equal(_G.TesterScanner, client.scanner)
        local pin = { GetCenter = function() end }
        client:handler().OnClick(pin, "RightButton", false, 1429, Coord(50, 50))
        assert.equal("Tester", client.routes[1][1], "LibGoThere's owner")
    end)

    it("match the .toc's saved variables", function()
        assert.equal(ADDON_NAME .. "DB", TOC_METADATA.SavedVariables)
    end)
end)

describe("the .toc", function()
    it("loads on Classic Era and WoW: Forever, after the addons it uses", function()
        assert.equal("11509, 16001", TOC_METADATA.Interface)
        assert.equal("HandyNotes, ProfessionDB, ItemDB", TOC_METADATA.Dependencies)
        assert.equal(
            "LibForeverProfessions, ShortestPathForever, Pathlab, Polestar, MoveFast, WaypointUI, Carbonite, TomTom, _DebugLog",
            TOC_METADATA.OptionalDeps
        )
        assert.truthy(TOC_TEXT:find("\nLibs\\LibGoThere%-1%.0\\lib%.xml\r?\n"))
        assert.equal("https://github.com/Langmans/" .. ADDON_NAME, TOC_METADATA["X-Website"])
    end)
end)
