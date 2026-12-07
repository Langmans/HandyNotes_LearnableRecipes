-- Loaded once by busted before the spec files (see .busted). Reads the addon's .toc the way the
-- client does and defines NewClient (tests/wow.lua). busted runs from the repository root, so
-- paths are relative to it, and the repository's folder name is the addon's name.

local sh = require("tests.sh")

ADDON_NAME = "HandyNotes_LearnableRecipes"
local toc = sh.read(ADDON_NAME .. ".toc")
TOC_TEXT = toc

-- The load order: every file the .toc names, but the embedded libraries (Libs\, from the .pkgmeta
-- externals), which tests/wow.lua stands in for.
TOC_FILES = {}
for line in toc:gmatch("[^\r\n]+") do
    line = line:match("^%s*(.-)%s*$")
    if line ~= "" and not line:match("^#") and not line:match("^Libs\\") then
        TOC_FILES[#TOC_FILES + 1] = line:gsub("\\", "/")
    end
end

-- The "## Key: value" lines.
TOC_METADATA = {}
for key, value in toc:gmatch("## ([^:\r\n]+):%s*([^\r\n]-)%s*\r?\n") do
    TOC_METADATA[key] = value
end

dofile("tests/wow.lua")
