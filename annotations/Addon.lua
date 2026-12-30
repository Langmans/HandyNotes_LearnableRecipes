---@meta
-- Editor-only types: the saved variables, the vendors Recipes.lua builds, and the parts of
-- HandyNotes, the two data libraries and LibGoThere the addon calls. Not in the .toc.

---The addon's namespace, the `...` every file gets; each file adds its part.
---@class Addon
---@field NAME string the folder name
---@field standings table<number, number> per faction a recipe needs, this character's standing (Recipes.lua)
---@field SLASH_ALIAS string
---@field L table<string, string> the texts (Locales\)
---@field Log fun(category: string, text: string, problem: string?)
---@field db AddonSettings
---@field me AddonCharacter this character's saved entry
---@field recipes table<number, AddonRecipe> by recipe spell ID
---@field maps table<number, table<number, AddonVendor>> uiMapID -> HandyNotes coordinate -> vendor
---@field skills table<number, true> the skill lines of the recipes
---@field RegisterEvent fun(self: Addon, event: string, method?: string) AceEvent-3.0
---@field SendMessage fun(self: Addon, message: string, ...: any) AceEvent-3.0
---@field TRADE_SKILL_LIST_UPDATE fun(self: Addon)
---@field TRADE_SKILL_UPDATE fun(self: Addon)

---The settings, the saved variables (`<NAME>DB`). Every setting falls back to Core.lua's DEFAULTS.
---@class AddonSettings
---@field alts boolean other characters' recipes too
---@field upcoming boolean recipes that need more skill too
---@field known boolean recipes this character knows too
---@field minimap boolean pins on the minimap
---@field scale number the pins' scale, times HandyNotes' own
---@field alpha number the pins' alpha, times HandyNotes' own
---@field route string the provider of LibGoThere the player chose, auto for the best
---@field characters table<string, AddonCharacter> by "Name-Realm", or the name alone on WoW: Forever; made by LoadSettings

---One of the player's characters, as saved.
---@class AddonCharacter
---@field name string
---@field realm? string
---@field class? string class file, such as "MAGE"
---@field faction? string "Alliance" or "Horde"
---@field professions table<number, AddonProfession> by skill line
---@field known table<number, boolean> recipe spell ID -> learned, as far as anything answered

---@class AddonProfession
---@field rank number

---A recipe a vendor sells.
---@class AddonRecipe
---@field name string
---@field skill number the profession's skill line
---@field learnedAt number the skill it is learned at, 0 when the data gives none
---@field difficulty? number[] the skill-up tiers { orange, yellow, green, grey }
---@field item number the recipe item that teaches it
---@field faction? number the faction whose reputation buying it needs
---@field standing? number the standing it needs with that faction (1-8, 8 Exalted)

---A vendor on the maps; the same table at each of its places.
---@class AddonVendor
---@field name string
---@field side? string "Alliance" or "Horde" when it sells to that faction only
---@field recipes number[] recipe spell IDs, by profession, skill and name

---The parts of HandyNotes the addon calls.
---@class AddonHandyNotes
---@field RegisterPluginDB fun(self: AddonHandyNotes, name: string, handler: table, options: table)
---@field getCoord fun(self: AddonHandyNotes, x: number, y: number): number
---@field getXY fun(self: AddonHandyNotes, coord: number): number, number

---The parts of LibProfessionDB-1.0 (addon "ProfessionDB") the addon reads.
---@class AddonProfessionDB
---@field IsReady fun(self: AddonProfessionDB): boolean
---@field Iterate fun(self: AddonProfessionDB): (fun(): number, number, AddonProfessionRecipe)
---@field GetName fun(self: AddonProfessionDB, profId: number, spellID: number): string?
---@field GetRecipeItem fun(self: AddonProfessionDB, spellID: number): number?, boolean
---@field IsHiddenRecipe fun(self: AddonProfessionDB, spellID: number): boolean
---@field GetRecipeSources fun(self: AddonProfessionDB, spellID: number): AddonRecipeSources?

---A recipe in LibProfessionDB.
---@class AddonProfessionRecipe
---@field name? string
---@field requiredSkill? number
---@field difficulty? number[] { orange, yellow, green, grey }

---Where LibProfessionDB says a recipe comes from, by kind; only `vendor` is read.
---@class AddonRecipeSources
---@field vendor? AddonRecipeSource[]

---@class AddonRecipeSource
---@field id number the NPC ID
---@field name? string English

---The part of LibItemDB-1.0 (addon "ItemDB") the addon reads.
---@class AddonItemDB
---@field GetNpcPlaces fun(self: AddonItemDB, npcID: number): AddonNpcPlaces?
---@field GetRequiredReputation? fun(self: AddonItemDB, itemID: number): number?, number? faction and standing (MINOR 47)

---The parts of LibForeverProfessions-1.0 the addon reads.
---@class AddonForeverProfessions
---@field GetProfessions fun(self: AddonForeverProfessions): AddonForeverProfession[]
---@field GetRecipeSources fun(self: AddonForeverProfessions, recipe: AddonForeverRecipe): AddonForeverSource[]
---@field GetSkillColors fun(self: AddonForeverProfessions, recipe: AddonForeverRecipe): number, number?, number?, number? orange, yellow, green, grey
---@field GetNPC fun(self: AddonForeverProfessions, npcID: number): string?, number?, number?, number? name, uiMapID, x and y (0 to 1)

---@class AddonForeverProfession
---@field id number the skill line
---@field recipes AddonForeverRecipe[]

---@class AddonForeverRecipe
---@field spell number
---@field name string English
---@field skill number the skill it is learned at
---@field recipeItem? number the item that teaches it

---Where a recipe is learned; only the vendors are read.
---@class AddonForeverSource
---@field kind string
---@field npc? number
---@field name? string English

---Where LibItemDB says a creature stands.
---@class AddonNpcPlaces
---@field name? string
---@field side? string "A", "H", "AH" or ""
---@field places AddonNpcPlace[]

---One zone (a map with points in percent) or a dungeon (instance).
---@class AddonNpcPlace
---@field uiMapID? number
---@field points? {x: number, y: number}[]
---@field instance? string

---The part of LibGoThere-1.0 (embedded, Libs\) the addon calls.
---@class AddonGoThere
---@field Navigate fun(self: AddonGoThere, owner: string, uiMapID: number, x: number, y: number, label: string?): string?, string?
---@field Prefer fun(self: AddonGoThere, owner: string, Get: fun(): string?)
---@field Option fun(self: AddonGoThere, owner: string, Set: fun(id: string)): AddonGoThereOption

---LibGoThere's AceConfig select for the choice of route addon.
---@class AddonGoThereOption
---@field order number?
---@field width string?

---The part of ProfessionsForever (WoW: Forever) the addon calls, through its global.
---@class AddonProfessionsForever
---@field UI? AddonProfessionsForeverUI

---ProfessionsForever's window.
---@class AddonProfessionsForeverUI
---@field OpenRecipe? fun(self: AddonProfessionsForeverUI, recipeID: number, skillLine: number) selects the recipe, opening its profession first

---@type AddonProfessionsForever?
ProfessionsForever = nil

---_DebugLog's global (a window of log tabs); nil when it is not loaded.
---@class DebugLogApi
---@field DebugLog fun(tab: string, format: string, ...: string) adds a line to the tab, made on first use

---@type DebugLogApi?
DLAPI = nil

---WoW: Forever's name constants; the language server's stubs lack them.
---@class Constants
---@field CharacterNameSeparatorConsts {CHARACTERNAME_SURNAME_SEPARATOR: string}?
