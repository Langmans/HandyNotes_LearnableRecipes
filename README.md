# HandyNotes: Learnable Recipes

[![CI](https://github.com/Langmans/HandyNotes_LearnableRecipes/actions/workflows/ci.yml/badge.svg)](https://github.com/Langmans/HandyNotes_LearnableRecipes/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/Langmans/HandyNotes_LearnableRecipes?include_prereleases)](https://github.com/Langmans/HandyNotes_LearnableRecipes/releases)
![Coverage](https://img.shields.io/badge/coverage-100%25-brightgreen)
![WoW: Forever](https://img.shields.io/badge/WoW-Forever%20%2816001%29-c79c6e)
![Classic Era](https://img.shields.io/badge/WoW-Classic%20Era%20%2811509%29-c79c6e)
![HandyNotes](https://img.shields.io/badge/needs-HandyNotes-blue)
[![License: MIT](https://img.shields.io/badge/license-MIT-yellow)](https://github.com/Langmans/HandyNotes_LearnableRecipes/blob/main/LICENSE)

A [HandyNotes](https://www.curseforge.com/wow/addons/handynotes) plugin for Classic Era and
WoW: Forever. It puts a pin on the world map and the minimap at every vendor that sells a recipe
your character **can learn now** and **does not know yet**, so the map shows where to go next,
not every recipe vendor in the world.

> [!NOTE]
> **Inspiration:** my RecipeHound, which puts recipe vendors in tooltips. I wanted
> them on the map too, but only the recipes I can learn right now.

![Recipe vendor pins in Stormwind City and the tooltip of one, with and without the option for recipes that need more skill](media/example.svg)

- Hover a pin: the vendor, and the recipes to learn there with the skill each needs. Green: you
  can learn it now. The skill has the colour of the skill-up chance at your skill, as in the
  profession window (orange, yellow, green, grey), or red when you need more skill.
- A recipe that needs reputation says so under it ("Requires Argent Dawn – Exalted"), red while
  your standing is too low. Until then it counts as a recipe for later, like one that needs more
  skill.
- Right-click a pin: a route to the vendor, through the route or waypoint addon you have —
  Shortest Path Forever, PathLab, Polestar, Move Fast, Waypoint UI, Carbonite or TomTom — else the
  game's own waypoint ([LibGoThere-1.0](https://github.com/Langmans/LibGoThere-1.0) picks it).
- With ProfessionsForever (WoW: Forever), left-click a pin: its window opens on the first recipe
  there for your character.
- Vendors that do not sell to your faction get no pin.

## Requirements

- HandyNotes
- ProfessionDB (LibProfessionDB-1.0): the recipes, their recipe items and who sells them
- ItemDB (LibItemDB-1.0): where those vendors stand
- Optional, on WoW: Forever:
  [LibForeverProfessions](https://www.curseforge.com/wow/addons/libforeverprofessions), for more
  vendors and recipes. It does not say which faction a vendor belongs to: one that ItemDB does not
  know either gets a pin for both.

## Options

In HandyNotes' settings under Plugins → Learnable Recipes, or `/lrecipes`:

| Option | Default | |
|---|---|---|
| Your other characters too | off | also the recipes your other characters can learn, at vendors of their faction; their names follow the recipe in the tooltip |
| Recipes you need more skill for | off | also recipes of your professions you cannot learn yet, greyed |
| Recipes you already know | off | also the recipes you know, dark grey with "(known)", so their vendors keep a pin |
| Show on the minimap | on | |
| Icon scale, icon alpha | 1 | times HandyNotes' own |
| Route addon | the best one you have | which addon a right-click goes through; the ones you do not have are greyed out. If you remove the one you chose, the best of the others takes over until it is back |

Your other characters are known once you have logged in on each of them with the addon enabled.

## How it knows what you know

No single source is complete, so four answer, and the first that says "known" wins:

1. The spellbook at login.
2. Your profession window, when you open it (WoW: Forever says known or not for every recipe of
   the profession; Classic Era lists the known ones).
3. Learning a recipe while playing.
4. The recipe item's own tooltip: "Already known". Read once per item and session, only for
   recipes the map is about to show.

## See also

[RecipeHound](https://github.com/Langmans/RecipeHound) works
the other way round: from a reagent in your bags. Its tooltip names the recipes that use it and
the nearest vendor of each, from the same ProfessionDB and ItemDB data.

## Technical

- `Recipes.lua` reads every vendor-sold recipe with a recipe item from LibProfessionDB once at
  load (leaving out recipes it marks as never in the game) and places their vendors with
  LibItemDB, per map, keyed by HandyNotes' coordinate. On WoW: Forever, LibForeverProfessions adds
  its vendors and recipes, and a place for a vendor LibItemDB has none for. A vendor on no map (only
  in a dungeon, or a creature this client lacks) gets no pin.
- `Characters.lua` keeps each character's professions and known recipes in the saved variables
  (`characters`, keyed "Name-Realm", or the full name alone on WoW: Forever, which has no realms).
- `Pins.lua` is the HandyNotes handler; `Options.lua` the AceConfig group HandyNotes shows.
- `Debug.lua`, with _DebugLog installed, logs what was loaded, what was read about the character and
  the routes asked for, in a tab of its own under `/dl`.
- LibGoThere-1.0 is embedded from the `.pkgmeta` externals into `Libs\` (not committed; copy it
  there to run the addon from the repository). The tests stand in for it.
- Every name the game sees (saved variables, the scanning tooltip, the slash command, the plugin)
  comes from the folder name; renaming the addon is the folder, the .toc and these texts.
  `tests/names_spec.lua` loads it as "Tester" to prove it.

### Development

`.lua\bin\lua.exe tests\check.lua` runs StyLua, WoW Lua LS (100% type coverage), the busted specs
on a simulated client (`tests/wow.lua`) and the 100% line coverage check. `tests\setup-lua.ps1`
sets the tools up.
