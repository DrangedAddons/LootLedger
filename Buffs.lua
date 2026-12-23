---------------------------------------------------------
--  LootLedger - what each class brings to a raid
--  Author: Dranged
---------------------------------------------------------
-- The game has no list of which buffs a class brings, so this one is written
-- out. It is the rule set of the raid planner at guildsforever.com
-- (guildsforever.com/raid-planner), read on 2026-12-06 by placing each spec in
-- its planner and noting what it reported. That planner follows WoW Forever's
-- class changes (paladins and shamans on both sides, raid-wide totems and
-- shouts, one Blessing per player). When Forever changes a class this file is
-- what needs redoing.
--
-- The planner works from a player's spec. LootLedger knows the class and the
-- role, so a rule here is written against those:
--   { "PRIEST" }                    every priest
--   { "DRUID", yes = "tank melee" } only with one of these main roles (the role
--                                   gives the spec away: a druid tank is a bear)
--   { "PRIEST", maybe = "heal" }    with these roles it depends on the spec (a
--                                   healing priest may or may not be Discipline)
--   { "HUNTER", maybe = true }      depends on the spec whatever the role
-- A player with no role set is a "maybe" for any rule that asks for a role.
-- Every rule that asks for a role, or is a maybe, also has spec = "..." with
-- the specs it is true of (keys of NS.SPECS). A player whose spec has been set
-- (NS.Spec) is judged by that alone, and is never a maybe. The spec lists were
-- read on 2026-12-07 by placing each of the planner's 28 specs on its own.
-- The planner has since added Furious Howl (Wolf) to its raid buffs. No spec
-- brings it by itself (it is a hunter's pet), so it has no rule here.
-- need = how many such players it takes (two shamans for a second air totem).
-- what = what the buff or debuff does, in a line, for its tooltip: cut down
-- from the spell text the planner shows for it, with that text's numbers (the
-- raid-wide versions at level 60: Prayer of Fortitude, Gift of the Wild). The
-- planner has no such text for utility, single target and cooldowns.
-- same = a word for what it gives, on the ones that give the same thing under
-- different names. A group with one of them has no use for the others, so one
-- that is missing while another of the same word is had is "covered": not
-- needed, and not counted as missing.
--   "crit": Leader of the Pack and Moonkin Aura. Forever's spell text for both
--     (spells 24932 and 24907, build 1.60.1.71309) is "Increases Critical
--     Strike chance by 3%".
--   "boss attack power": Demoralizing Shout, Demoralizing Roar, Vindication.
--     The same 204 off the boss's attack power; the planner shows only one of
--     them at a time.
-- Faerie Fire and Curse of Recklessness take the same armor off but have no
-- such word: nothing read so far says one makes the other pointless.
-- Sections with count = true are counted (how many can interrupt); the others
-- are had or not.
local ADDON, NS = ...

NS.BUFFS_FROM = "guildsforever.com raid planner"
NS.BUFFS_READ = "7 Dec 2026"

-- The specs of each class, as the planner lists and names them, with the role
-- each has there. The planner says Tank, Healer or DPS; melee or ranged for a
-- DPS spec is filled in here. A player's role is their spec's (NS.RaidRoles).
-- icon = the game's own icon for the spec's talent tree, by file ID: the
-- TalentTab table's SpellIconID, build 1.60.1.71309 (Arms and Assassination
-- share one there). The two Ferals are one tree, whose icon is Bear Form's;
-- Feral (Bear) has that one and Feral has Cat Form's spell icon.
NS.SPECS = {
    WARRIOR = {
        { key = "arms", label = "Arms", role = "melee", icon = 132292 },
        { key = "fury", label = "Fury", role = "melee", icon = 132347 },
        { key = "protection", label = "Protection", role = "tank", icon = 134952 },
    },
    PALADIN = {
        { key = "holy", label = "Holy", role = "heal", icon = 135920 },
        { key = "protection", label = "Protection", role = "tank", icon = 135893 },
        { key = "retribution", label = "Retribution", role = "melee", icon = 135873 },
    },
    HUNTER = {
        { key = "beastmastery", label = "Beast Mastery", role = "ranged", icon = 132164 },
        { key = "marksmanship", label = "Marksmanship", role = "ranged", icon = 132222 },
        { key = "survival", label = "Survival", role = "ranged", icon = 132215 },
    },
    ROGUE = {
        { key = "assassination", label = "Assassination", role = "melee", icon = 132292 },
        { key = "combat", label = "Combat", role = "melee", icon = 132090 },
        { key = "subtlety", label = "Subtlety", role = "melee", icon = 132320 },
    },
    PRIEST = {
        { key = "discipline", label = "Discipline", role = "heal", icon = 135987 },
        { key = "holy", label = "Holy", role = "heal", icon = 237542 },
        { key = "shadow", label = "Shadow", role = "ranged", icon = 136207 },
    },
    SHAMAN = {
        { key = "elemental", label = "Elemental", role = "ranged", icon = 136048 },
        { key = "enhancement", label = "Enhancement", role = "melee", icon = 136051 },
        { key = "restoration", label = "Restoration", role = "heal", icon = 136052 },
    },
    MAGE = {
        { key = "arcane", label = "Arcane", role = "ranged", icon = 135932 },
        { key = "fire", label = "Fire", role = "ranged", icon = 135810 },
        { key = "frost", label = "Frost", role = "ranged", icon = 135846 },
    },
    WARLOCK = {
        { key = "affliction", label = "Affliction", role = "ranged", icon = 136145 },
        { key = "demonology", label = "Demonology", role = "ranged", icon = 136172 },
        { key = "destruction", label = "Destruction", role = "ranged", icon = 136186 },
    },
    DRUID = {
        { key = "balance", label = "Balance", role = "ranged", icon = 136096 },
        { key = "bear", label = "Feral (Bear)", role = "tank", icon = 132276 },
        { key = "feral", label = "Feral", role = "melee", icon = 132115 },
        { key = "restoration", label = "Restoration", role = "heal", icon = 136041 },
    },
}

NS.BUFFS = {
    { key = "buffs", title = "Raid-wide buffs",
        { "Power Word: Fortitude", { "PRIEST" }, what = "Stamina +70" },
        { "Divine Spirit", { "PRIEST" }, what = "Spirit +40" },
        { "Mark of the Wild", { "DRUID" }, what = "Armor +385, all attributes +16, all resistances +27" },
        { "Paladin Blessings", { "PALADIN" }, what = "One Blessing on each player, whoever casts it" },
        { "Arcane Intellect", { "MAGE" }, what = "Intellect +31" },
        { "Battle Shout", { "WARRIOR" }, what = "Melee attack power +139" },
        { "Windfury Totem", { "SHAMAN" }, what = "Main hand hits: 20% chance of an extra attack with 246 more attack power" },
        { "Strength of Earth", { "SHAMAN" }, what = "Strength +53" },
        { "Grace of Air Totem", { "SHAMAN" }, need = 2, what = "Agility +89" },
        { "Trueshot Aura", { "HUNTER", maybe = true, spec = "marksmanship" }, what = "Ranged attack power +100" },
        { "Leader of the Pack", same = "crit", { "DRUID", yes = "tank melee", spec = "bear feral" }, what = "Critical strike chance +3%" },
        { "Moonkin Aura", same = "crit", { "DRUID", yes = "ranged", spec = "balance" }, what = "Critical strike chance +3%" },
    },
    { key = "debuffs", title = "Debuffs on the boss",
        { "Sunder Armor", { "WARRIOR" }, what = "Boss armor -450 a stack, up to 5 stacks" },
        { "Demoralizing Shout", same = "boss attack power", { "WARRIOR" }, what = "Boss melee attack power -204" },
        { "Thunder Clap", { "WARRIOR", yes = "tank", maybe = "melee", spec = "arms protection" }, what = "Boss attacks 20% slower" },
        { "Demoralizing Roar", same = "boss attack power", { "DRUID", yes = "tank", spec = "bear" }, what = "Boss melee attack power -204" },
        { "Faerie Fire", { "DRUID" }, what = "Boss armor -505" },
        { "Insect Swarm", { "DRUID", yes = "ranged", spec = "balance" }, what = "Boss chance to hit -2%" },
        { "Hunter's Mark", { "HUNTER" }, what = "Ranged attack power +143 for everyone attacking the boss" },
        { "Curse of Recklessness", { "WARLOCK" }, what = "Boss armor -505, and it can't flee or be feared" },
        { "Curse of the Elements", { "WARLOCK" }, need = 2, what = "Boss magic resistances -75, magic damage it takes +10%" },
        { "Judgement of the Crusader", { "PALADIN" }, what = "Holy damage the boss takes: up to +161 a hit" },
        { "Judgement of Wisdom", { "PALADIN" }, need = 2, what = "Attacks and spells on the boss can restore 59 mana to the attacker" },
        { "Judgement of Light", { "PALADIN" }, need = 3, what = "Melee attacks on the boss can heal the attacker for 61" },
        { "Vindication", same = "boss attack power", { "PALADIN", yes = "melee", spec = "retribution" }, what = "Boss attack power -204" },
    },
    { key = "utility", title = "Utility", count = true,
        { "Interrupts", { "WARRIOR" }, { "ROGUE" }, { "SHAMAN" }, { "MAGE" }, { "WARLOCK" },
            { "PRIEST", yes = "melee ranged", spec = "shadow" }, { "DRUID", yes = "tank", spec = "bear" } },
        { "Magic dispels", { "PALADIN" }, { "PRIEST" }, { "WARLOCK" } },
        { "Curse removal", { "MAGE" }, { "DRUID" } },
        { "Poison cures", { "PALADIN" }, { "SHAMAN" }, { "DRUID" } },
        { "Disease cures", { "PALADIN" }, { "PRIEST" }, { "SHAMAN" } },
        { "Purge", { "PRIEST" }, { "SHAMAN" }, { "WARLOCK" } },
        { "Tranq Shot", { "HUNTER" } },
        { "Battle res", { "WARLOCK" }, { "DRUID" } },
    },
    { key = "single", title = "Single target", count = true,
        { "Fear Ward", { "PRIEST" } },
        { "Power Infusion", { "PRIEST", maybe = "heal", spec = "discipline" } },
        { "Innervate", { "DRUID" } },
    },
    { key = "cooldowns", title = "Cooldowns", count = true,
        { "Healing", { "PALADIN" }, { "SHAMAN", yes = "heal", spec = "restoration" }, { "DRUID" } },
        { "Defensives", { "WARRIOR", yes = "tank", spec = "protection" }, { "PALADIN" }, { "HUNTER", maybe = true, spec = "survival" }, { "ROGUE" },
            { "MAGE" }, { "WARLOCK" }, { "DRUID" } },
    },
}

local function Has(list, role)
    if type(list) ~= "string" then return false end
    for word in list:gmatch("%S+") do
        if word == role then return true end
    end
    return false
end

-- What one rule says about a player: "yes", "maybe" or nil.
local function Brings(rule, cls, role, spec)
    if rule[1] ~= cls then return nil end
    if rule.yes == nil and rule.maybe == nil then return "yes" end
    -- the spec is known: it settles it
    if spec and rule.spec then return Has(rule.spec, spec) and "yes" or nil end
    if rule.maybe == true then return "maybe" end
    if not role then return "maybe" end
    if Has(rule.yes, role) then return "yes" end
    if Has(rule.maybe, role) then return "maybe" end
    return nil
end

-- Who could bring what a row is about, whoever is in the group: one entry a
-- rule, in the rules' order. { { cls, specs = { entries of NS.SPECS[cls] } } },
-- specs nil when any spec of the class brings it.
local function Sources(def)
    local out = {}
    for i = 2, #def do
        local rule = def[i]
        local src = { cls = rule[1] }
        if rule.spec then
            src.specs = {}
            for _, spec in ipairs(NS.SPECS[rule[1]] or {}) do
                if Has(rule.spec, spec.key) then src.specs[#src.specs + 1] = spec end
            end
        end
        out[#out + 1] = src
    end
    return out
end

-- players: { { name, cls, role, spec } }, role the main one or nil, spec a key
-- of NS.SPECS[cls] or nil.
-- Returns the sections in order: { title, count, covered = how many items are
--   covered, items = { { name, need, what, sure = { names }, maybe = { names },
--   state = "yes" | "maybe" | "no", covered = name or nil, from = Sources } } }.
-- state "maybe": only reached if the players who depend on their spec have it.
-- covered: on an item the group doesn't surely have, the name of one it does
-- have that gives the same thing.
function NS.BuffSummary(players)
    local out = {}
    for _, section in ipairs(NS.BUFFS) do
        local items = {}
        for _, def in ipairs(section) do
            local item = { name = def[1], need = def.need or 1, what = def.what, same = def.same, sure = {}, maybe = {} }
            for _, p in ipairs(players) do
                local best
                for i = 2, #def do
                    local b = p.cls and Brings(def[i], p.cls, p.role, p.spec)
                    if b == "yes" then best = "yes" elseif b == "maybe" and not best then best = "maybe" end
                end
                if best == "yes" then
                    item.sure[#item.sure + 1] = p.name
                elseif best == "maybe" then
                    item.maybe[#item.maybe + 1] = p.name
                end
            end
            item.state = #item.sure >= item.need and "yes" or (#item.sure + #item.maybe >= item.need and "maybe" or "no")
            -- the same whoever is in the group: worked out once
            def.from = def.from or Sources(def)
            item.from = def.from
            items[#items + 1] = item
        end
        -- the first one had of each kind covers the others of that kind that aren't
        local had, covered = {}, 0
        for _, item in ipairs(items) do
            if item.same and item.state == "yes" and not had[item.same] then had[item.same] = item.name end
        end
        for _, item in ipairs(items) do
            if item.same and item.state ~= "yes" and had[item.same] then
                item.covered = had[item.same]
                covered = covered + 1
            end
        end
        out[#out + 1] = { key = section.key, title = section.title, count = section.count, covered = covered, items = items }
    end
    return out
end
