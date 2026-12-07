local _, ns = ...
---@type Addon
local Addon = ns

-- The addon's texts. English only for now; recipe and vendor names come from the libraries.
Addon.L = {
    TITLE = "Learnable Recipes",
    DESC = "Recipe vendors on the map, for the recipes your character can learn now and does not know yet.",
    ALTS = "Your other characters too",
    ALTS_DESC = "Also show vendors with recipes your other characters can learn, at the vendors that sell to their faction. Their names follow the recipe in the tooltip.",
    UPCOMING = "Recipes you need more skill for",
    UPCOMING_DESC = "Also show recipes of your professions that need more skill than you have, greyed in the tooltip.",
    MINIMAP = "Show on the minimap",
    SCALE = "Icon scale",
    ALPHA = "Icon alpha",
    TOMTOM_HINT = "Right-click: TomTom waypoint",
}
