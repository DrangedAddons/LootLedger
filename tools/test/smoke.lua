-- Runs LootLedger against the mock. Globals in: ADDON_DIR, MOCK, LOOK, OUT_DIR
dofile(MOCK)

local fails = 0
local function Check(cond, what)
    if cond then Say("  ok   " .. what) else fails = fails + 1; Say("  FAIL " .. what) end
end
Say("== look: " .. LOOK .. " ==")

---------------------------------------------------------
--  The parts of the client LootLedger reads
---------------------------------------------------------
local NOW = os.time({ year = 2026, month = 12, day = 5, hour = 19, min = 0, sec = 0 })
local CLOCK = 1000
function GetServerTime() return NOW end
function GetTime() return CLOCK end
local function Wait(s) NOW, CLOCK = NOW + s, CLOCK + s end
function GetRealmName() return "Forever PvP" end

local INSTANCE
function IsInInstance()
    if INSTANCE then return true, INSTANCE.kind end
    return false, "none"
end
function GetInstanceInfo() return INSTANCE.name, INSTANCE.kind, 1, "Normal", 5, 0, false, INSTANCE.map end
TIP = nil -- when a table, the lines the tooltip is given
GameTooltip.AddLine = function(_, text) if TIP then TIP[#TIP + 1] = tostring(text) end end
GameTooltip.AddDoubleLine = function(_, left, right) if TIP then TIP[#TIP + 1] = tostring(left) .. " = " .. tostring(right) end end
local RAID, GROUPED = false, true
function IsInRaid() return RAID end
function IsInGroup() return GROUPED end
function GetNumGroupMembers() return GROUPED and 4 or 0 end
function UnitIsGroupLeader() return true end
function UnitIsGroupAssistant() return false end
function UnitIsPlayer() return true end
local INVITED, CONVERTED = {}, 0
function InviteUnit(name) INVITED[#INVITED + 1] = name end
function ConvertToRaid() CONVERTED = CONVERTED + 1; RAID = true end
-- friends list, guild and /who
LOCALIZED_CLASS_NAMES_MALE = { MAGE = "Mage", WARRIOR = "Warrior", ROGUE = "Rogue", PRIEST = "Priest" }
local FRIENDS = { { name = "Mira Ashgrove", className = "Mage", connected = true, level = 58, area = "Ironforge" },
    { name = "Dunmar Vale", connected = false } }
local GUILD = { { "Kargan-Holt", true, "WARRIOR" }, { "Mira Ashgrove", true, "MAGE" }, { "Ivo Brandt", false, "ROGUE" } }
local WHO, WHOQ = {}, nil
C_FriendList = {
    GetNumFriends = function() return #FRIENDS end,
    GetFriendInfoByIndex = function(i) return FRIENDS[i] end,
    ShowFriends = function() end,
    SetWhoToUi = function() end,
    SendWho = function(q) WHOQ = q end,
    GetNumWhoResults = function() return #WHO end,
    GetWhoInfo = function(i) return WHO[i] end,
}
function IsInGuild() return true end
function GetNumGuildMembers() return #GUILD end
function GetGuildRosterInfo(i)
    local g = GUILD[i]
    return g[1], "Member", 1, 60, "Class", "Zone", "", "", g[2], 0, g[3]
end
function GuildRoster() end

local PEOPLE = { { "Tester", "Mock", "HUNTER" }, { "Bob", "Stonefist", "WARRIOR" }, { "Alice", "Dawn", "MAGE" },
    { "Tessa", "Quill", "PRIEST" } }
local UNITS = { player = PEOPLE[1] }
for i = 2, 4 do UNITS["party" .. (i - 1)] = PEOPLE[i] end
for i = 1, 4 do UNITS["raid" .. i] = PEOPLE[i] end
local TARGET, BOSS1
function UnitExists(unit) return UNITS[unit] ~= nil end
-- like Forever: the surname comes back where the realm normally goes
function UnitFullName(unit) local u = UNITS[unit]; if u then return u[1], u[2] end end
function UnitName(unit)
    if unit == "target" and TARGET then return TARGET.name end
    local u = UNITS[unit]
    return u and u[1]
end
function UnitClass(unit) local u = UNITS[unit]; if u then return u[3], u[3] end end
function UnitGUID(unit)
    if unit == "target" and TARGET then return TARGET.guid end
    if unit == "boss1" then return BOSS1 end
end

local LOOT, ROLLS, LOOT_METHOD, SAVED = {}, {}, "group", {}
RECIPES = {}
MATS = {}
function GetItemInfoInstant(id) return id, "Type", "Sub", "", "icon", RECIPES[id] and 9 or MATS[id] and 7 or 4, 0 end
function GetNumLootItems() return #LOOT end
function GetLootSlotLink(i) return LOOT[i].link end
function GetLootSlotInfo(i) return "icon", "name", 1, nil, LOOT[i].q end
function GetLootSourceInfo(i) return LOOT[i].guid, 1 end
function GetLootRollItemLink(id) return ROLLS[id] end
function GetLootMethod() return LOOT_METHOD end
function GetLootThreshold() return 2 end
function GetNumSavedInstances() return #SAVED end
function GetSavedInstanceInfo(i) return SAVED[i][1], SAVED[i][2], SAVED[i][3], 1, true end
function RequestRaidInfo() end
function GetItemInfo() return nil end
function GetItemIcon() return "icon" end

YOU = "You"
LOOT_ITEM = "%s receives loot: %s."
LOOT_ITEM_MULTIPLE = "%s receives loot: %sx%d."
LOOT_ITEM_SELF = "You receive loot: %s."
LOOT_ITEM_SELF_MULTIPLE = "You receive loot: %sx%d."
LOOT_ITEM_PUSHED_SELF = "You receive item: %s."
LOOT_ROLL_WON = "%s won: %s"
LOOT_ROLL_YOU_WON = "You won: %s"
LOOT_ROLL_ROLLED_NEED = "Need Roll - %d for %s by %s"
-- the newer clients' spelling, with the loot history link in front
LOOT_ROLL_ROLLED_GREED = "|HlootHistory:%d|h[Loot]|h: Greed Roll - %d for %s by %s"
LOOT_ROLL_WON_NO_SPAM_NEED = "%1$s won: %3$s |cff818181(Need - %2$d)|r"
LOOT_ROLL_YOU_WON_NO_SPAM_NEED = "You won: %2$s |cff818181(Need - %1$d)|r"
LOOT_ROLL_WON_NO_SPAM_GREED = "%1$s won: %3$s |cff818181(Greed - %2$d)|r"
INSTANCE_RESET_SUCCESS = "%s has been reset."

local function G(map, zone, npc, n)
    return ("Creature-0-1-%d-%d-%d-%010d"):format(map, zone, npc, n)
end
local function Look(guid, name)
    TARGET = guid and { guid = guid, name = name } or nil
    FireEvent("PLAYER_TARGET_CHANGED")
    FlushTimers()
end

local HEX = { [1] = "ffffff", [2] = "1eff00", [3] = "0070dd", [4] = "a335ee" }
local function L(q, id, name)
    return ("|cff%s|Hitem:%d::::::::60:::::|h[%s]|h|r"):format(HEX[q], id, name)
end

-- A stand-in for Gargul's public side
local GLISTEN, GSET = {}, 0
Gargul = {
    Events = { register = function(_, id, event, fn) GLISTEN[event] = fn; return true end },
    PackMule = {
        setDisenchanter = function(self, name) self.disenchanter = name; GSET = GSET + 1 end,
        clearDisenchanter = function(self) self.disenchanter = nil end,
    },
    Exporter = { disenchantedItemIdentifier = "||de||" },
}
local function GFire(event, entry)
    GLISTEN[event](event, entry)
    FlushTimers()
end

---------------------------------------------------------
--  Load
---------------------------------------------------------
-- saved data from 0.2.0: one session in the first group (where everything went), one put in the second
LootLedgerDB = { runs = {
    { id = 1, group = 1, inst = "Old Dungeon", map = 1, kind = "party", start = 1, last = 1, bosses = {}, loot = {}, roster = {} },
    { id = 2, group = 2, inst = "Old Raid", map = 2, kind = "raid", start = 1, last = 1, bosses = {}, loot = {}, roster = {} },
} }
local NS = LoadAddon(ADDON_DIR, "LootLedger", { "Theme.lua", "Widgets.lua", "Window.lua", "Core.lua",
    "Plan.lua", "Lookup.lua", "Portrait.lua", "Encounters.lua", "Order.lua", "ArtData.lua", "Buffs.lua", "Capture.lua", "Gargul.lua", "Export.lua", "Grid.lua", "Members.lua", "Compare.lua", "Calendar.lua",
    "Summary.lua", "Rolls.lua", "Gear.lua", "DeathRoll.lua", "History.lua", "Recent.lua", "Share.lua", "Sync.lua", "Config.lua" })
-- The checks up to "the instance's own boss order" lay sessions out the way an
-- instance the game's table doesn't have is: bosses in kill order, nothing listed
-- as not killed. The table is put back there.
REAL_ENCOUNTERS = NS.ENCOUNTERS
NS.ENCOUNTERS = {}
FireEvent("ADDON_LOADED", "LootLedger")
FireEvent("PLAYER_LOGIN")
FlushTimers()
local db = LootLedgerDB
-- Loot decisions go to the group's other LootLedgers to begin with. What
-- follows was written before that and counts the addon messages sent, so it is
-- off until its own checks at the end.
Check(db.sync == true, "loot decisions are synced with the group's other LootLedgers to begin with")
db.sync = false
-- what follows was written for the sessions list one line per session; its
-- day, month and year lines have their own checks near the end
Check(db.groupDays == true, "the sessions list folds into days, months and years to begin with")
db.groupDays = false
Check(NS.ViewAll() and LootLedgerCharDB.viewAll == nil, "a character new to the addon has Show on All")
NS.SetViewAll(false) -- what follows was written for one group at a time
Check(not NS.ViewAll() and LootLedgerCharDB.viewAll == false, "and a group picked instead is remembered")
Check(#db.groups == 2 and db.groups[1].name == "Group 1", "starts with Group 1 and Group 2")
Check(NS.ActiveGroup().pickup and NS.ViewGroup().pickup and NS.GroupRun() == nil and #NS.AllGroups() == 3,
    "with no raid group's run started, sessions are pick-up runs")
Check(db.runs[1].group == NS.PICKUP and db.runs[2].group == 2 and db.refiled,
    "sessions an older version put in the first group are refiled as pick-up runs, once")
NS.DeleteRun(db.runs[2])
NS.DeleteRun(db.runs[1])
Check(NS.HasGargul() and GLISTEN["GL.ITEM_AWARDED"] ~= nil, "listens for Gargul awards")
Check(NS.Name("Cline-Gloomhaunt-ForeverPvP") == "Cline Gloomhaunt" and NS.Name("Cline Gloomhaunt") == "Cline Gloomhaunt",
    "names are stored as First Last")

local function Enter(inst)
    INSTANCE = inst
    TARGET = nil -- zoning drops the target
    FireEvent("PLAYER_ENTERING_WORLD")
    FlushTimers()
end
local function Chat(msg)
    FireEvent("CHAT_MSG_LOOT", msg)
    FlushTimers()
end
local function Window(items)
    LOOT = items
    FireEvent("LOOT_READY")
    FireEvent("LOOT_OPENED")
end
local function Kill(id, name, guid)
    BOSS1 = guid
    FireEvent("ENCOUNTER_START", id, name, 1, 5)
    if guid then FireEvent("UNIT_DIED", guid) end
    FireEvent("ENCOUNTER_END", id, name, 1, 5, 1)
    FireEvent("BOSS_KILL", id, name)
    BOSS1 = nil
    FlushTimers()
end

---------------------------------------------------------
--  A dungeon on group loot
---------------------------------------------------------
local DM = { name = "The Deadmines", kind = "party", map = 36 }
local draft = NS.DraftRun()
local function Count(t) local n = 0; for _ in pairs(t) do n = n + 1 end return n end
Check(draft and draft.draft and Count(draft.roster) == 4 and #db.runs == 0, "in a group outside: the group is known, nothing is saved")
Enter(DM)
local run = NS.CurrentRun()
Check(run and #db.runs == 1 and run.prov and run.inst == "The Deadmines" and Count(run.roster) == 4 and run.roster["Bob Stonefist"] == "WARRIOR",
    "zoning in opens a session at once, with the group")
Check(run.group == NS.PICKUP and NS.StatusText():find("as a pick%-up run"), "filed as a pick-up run")
Check(NS.DraftRun() == nil and NS.StatusText():find("not locked in"), "inside, the session replaces the group preview")
Enter(nil)
Check(#db.runs == 0, "zoning out again with nothing seen leaves no session behind")
Enter(DM)
Chat("You receive loot: " .. L(1, 2589, "Linen Cloth") .. "x3.")
run = NS.CurrentRun()
Check(#db.runs == 1 and #run.loot == 1 and run.loot[1].n == 3 and NS.ShownCount(run) == 0 and #NS.Sections(run) == 0,
    "a white item is recorded, but below the quality shown it isn't listed")
db.minQuality = 1
Check(NS.ShownCount(run) == 1 and #NS.Sections(run) == 1, "lowering the quality shown brings it back")
db.minQuality = 2
local plans = L(1, 12682, "Plans: Thorium Armor")
RECIPES[12682] = true
Chat("Bob-Stonefist receives loot: " .. plans .. ".")
Check(db.recipeFollow == true and #run.loot == 2 and run.loot[2].recipe and not NS.Shown(run.loot[2]) and NS.ShownCount(run) == 0,
    "a recipe goes by the quality shown, like any drop")
db.minQuality = 1
Check(NS.Shown(run.loot[2]) and NS.ShownCount(run) == 2, "and shows once the quality shown reaches it")
db.minQuality = 2
db.recipeFollow = false
Check(db.recipeQuality == 0 and NS.Shown(run.loot[2]) and NS.ShownCount(run) == 1, "set apart, recipes have a quality of their own: any of them, to begin with")
db.recipeQuality = 2
Check(not NS.Shown(run.loot[2]) and NS.ShownCount(run) == 0, "the recipes' own quality hides the ones under it")
db.minQuality, db.recipeQuality = 4, 1
Check(NS.Shown(run.loot[2]) and NS.ShownCount(run) == 1, "and it can be lower than the quality shown for everything else")
db.minQuality, db.recipeQuality = 2, 0
NS.SetIgnored(12682, true, "Plans: Thorium Armor")
Check(not NS.Shown(run.loot[2]) and NS.ShownCount(run) == 0 and NS.Ignored()[12682] == "Plans: Thorium Armor",
    "an item flagged to be ignored isn't shown, recipe or not")
NS.SetIgnored(12682, false)
Check(NS.Shown(run.loot[2]) and next(NS.Ignored()) == nil, "and shows again once the flag is taken off")
db.recipeFollow = true
table.remove(run.loot, 2)
table.remove(run.loot, 1) -- so the drops below count from one
run.prov = true

local trash1 = G(36, 111, 634, 1)
Look(trash1, "Defias Overseer")
Check(run.iid == nil and run.prov and NS.CurrentRun() == run, "a mob seen decides nothing: its GUID doesn't name the copy on Forever")
local green = L(2, 4290, "Dust Bowl")
ROLLS[1] = green
Window({ { link = green, q = 2, guid = trash1 }, { link = L(1, 2589, "Linen Cloth"), q = 1, guid = trash1 } })
FireEvent("START_LOOT_ROLL", 1)
Chat("|HlootHistory:1|h[Loot]|h: Greed Roll - 55 for " .. green .. " by Bob-Stonefist")
Chat("|HlootHistory:1|h[Loot]|h: Greed Roll - 12 for " .. green .. " by Tester")
Chat("Bob-Stonefist won: " .. green)
local e = run.loot[1]
Check(NS.CurrentRun() == run and #run.loot == 1 and run.kind == "party", "a roll win is written to the session")
Check(e and e.to == "Bob Stonefist" and e.how == "greed" and e.roll == 55 and e.wait, "winner, roll type and roll number")
Check(e and e.src == "trash" and e.mob == "Defias Overseer" and e.cls == "WARRIOR", "trash drop with its mob and the winner's class")
Chat("Bob-Stonefist receives loot: " .. green .. ".")
Check(#run.loot == 1 and not e.wait, "the pick-up line completes the win instead of adding a drop")
Window({ { link = green, q = 2, guid = trash1 } })
Chat("You receive item: " .. L(3, 872, "Rockslicer") .. ".")
Check(#run.loot == 1, "reopening a corpse and receiving a traded item add nothing")
TARGET = nil

Wait(120)
local boss1 = G(36, 111, 644, 2)
Kill(1144, "Rhahk'Zor", boss1)
Check(#run.bosses == 1 and run.bosses[1].name == "Rhahk'Zor", "ENCOUNTER_END and BOSS_KILL make one kill")
local blue = L(3, 872, "Rockslicer")
ROLLS[2] = blue
FireEvent("START_LOOT_ROLL", 2) -- the roll is seen before the loot window this time
Window({ { link = blue, q = 3, guid = boss1 } })
Chat("You won: " .. blue .. " |cff818181(Need - 87)|r")
Chat("You receive loot: " .. blue .. ".")
e = run.loot[2]
Check(#run.loot == 2 and e.to == "Tester Mock" and e.how == "need" and e.roll == 87 and not e.wait, "my own need win")
Check(e.src == "boss" and e.boss == 1 and not e.guess, "boss loot by the corpse it was on")

Wait(200)
Kill(1145, "Sneed", nil) -- no death reported, and somebody else loots it
Wait(20)
local blue2 = L(3, 1937, "Buzz Saw")
ROLLS[3] = blue2
FireEvent("START_LOOT_ROLL", 3)
Chat("Need Roll - 91 for " .. blue2 .. " by Alice")
Chat("Alice won: " .. blue2)
Chat("Alice receives loot: " .. blue2 .. ".")
e = run.loot[3]
Check(#run.loot == 3 and e.to == "Alice Dawn" and e.how == "need" and e.roll == 91, "a first name is matched to the group member")
Check(e.src == "boss" and e.boss == 2 and e.guess, "an unseen rare right after a kill is the boss's, marked as a guess")

Wait(600)
local green2 = L(2, 4291, "Silken Thread")
ROLLS[4] = green2
FireEvent("START_LOOT_ROLL", 4)
Chat("Alice-Dawn won: " .. green2 .. " |cff818181(Greed - 30)|r")
Chat("Tessa-Quill receives loot: " .. L(2, 4292, "Pattern") .. ".")
Check(#run.loot == 5 and run.loot[4].src == "trash" and run.loot[4].roll == 30 and not run.loot[4].guess, "an unseen drop long after a kill is trash")
Check(run.loot[5].how == "loot" and run.loot[5].to == "Tessa Quill", "a pick-up with no roll is 'looted'")

-- leaving and coming back
Enter(nil)
Check(NS.CurrentRun() == nil, "no run outside")
Wait(300)
Enter(DM)
Chat("Tessa-Quill receives loot: " .. L(2, 4293, "Belt") .. ".")
Check(#db.runs == 1 and #run.loot == 6, "back inside within half an hour continues the session")
Look(G(36, 111, 634, 5), "Defias Miner")
Check(#db.runs == 1 and NS.CurrentRun() == run, "and it stays that session whatever mobs are seen")
Enter(nil)
FireEvent("CHAT_MSG_SYSTEM", "The Deadmines has been reset.")
Enter(DM)
Check(#db.runs == 2 and run.closed and NS.CurrentRun().prov, "an instance reset starts a new session")
Look(G(36, 222, 634, 6), "Defias Miner")
Chat("Tessa-Quill receives loot: " .. L(2, 4293, "Belt") .. ".")
Check(db.runs[2].iid == nil and not db.runs[2].prov and #db.runs[2].loot == 1, "a drop written down locks the new session in")
-- somebody else reset it: no message reaches this character, and a mob's GUID
-- says nothing about the copy (on Forever its fields differ from mob to mob)
Enter(nil)
Wait(60)
Enter(DM)
Look(G(36, 333, 634, 7), "Defias Miner")
Check(#db.runs == 2 and NS.CurrentRun() == db.runs[2] and db.runs[2].iid == nil,
    "back in soon after: the last session carries on, whatever a mob's GUID says")
Kill(1144, "Rhahk'Zor", G(36, 333, 644, 9))
Check(#db.runs == 2 and #db.runs[2].bosses == 1, "a boss in the session that carried on")
-- out, reset by somebody else, back in: trash, a boss skipped before, then the first boss again
Enter(nil)
Wait(120)
Enter(DM)
Chat("Tessa-Quill receives loot: " .. L(2, 4294, "Second Copy Trash") .. ".")
Kill(1146, "Gilnid", G(36, 334, 1763, 10))
Chat("Tessa-Quill receives loot: " .. L(3, 1156, "Lavishly Jeweled Ring") .. ".")
Check(#db.runs == 2 and #db.runs[2].loot == 3 and #db.runs[2].bosses == 2, "until a boss repeats, the new copy's drops land in the old session")
Kill(1144, "Rhahk'Zor", G(36, 334, 644, 11))
do
    local old, new = db.runs[2], db.runs[3]
    Check(#db.runs == 3 and old.closed and NS.CurrentRun() == new and #old.bosses == 1 and #old.loot == 1,
        "the same boss again: the old session closes and gets back to what it was before this visit")
    Check(#new.bosses == 2 and new.bosses[1].name == "Gilnid" and new.bosses[2].name == "Rhahk'Zor" and #new.loot == 2
        and new.loot[1].src == "trash" and new.loot[2].boss == 1 and new.start > old.last - 1 and not new.prov,
        "and everything since zoning back in moves to the new session, drops still on their boss")
end
Wait(900)
Kill(1144, "Rhahk'Zor", nil)
Check(#db.runs == 4 and #db.runs[4].bosses == 1 and db.runs[3].closed and #db.runs[3].bosses == 2 and #db.runs[4].loot == 0,
    "the same boss dying again without leaving starts a new session and moves nothing")
-- two sessions made one by hand
do
    local a, b = db.runs[3], db.runs[4]
    local drops = #a.loot + #b.loot
    ACCEPT_POPUPS = true
    local kept = NS.CombineRuns(b, a)
    Check(kept == a and #db.runs == 3 and db.runs[3] == a and #a.bosses == 2 and #a.loot == drops and NS.CurrentRun() == a and not a.closed,
        "combine: the later session folds into the earlier one, a boss both have is one, and recording carries on in it")
    Check(NS.CombineRuns(a, a) == nil and NS.CombineRuns(a, nil) == nil, "combine: needs two sessions")
    -- put a fourth session back for what follows
    Kill(1144, "Rhahk'Zor", nil)
    Check(#db.runs == 4 and NS.CurrentRun() == db.runs[4], "after combining, a repeated boss still starts a new session")
end

db.dungeons = false
NS.CheckInstance()
Chat("Tessa-Quill receives loot: " .. L(2, 4293, "Belt") .. ".")
Check(#db.runs[4].loot == 0 and NS.StatusText():find("switched off"), "nothing is written with dungeons switched off")
db.dungeons = true
NS.CheckInstance()

---------------------------------------------------------
--  A raid on master loot, for a second group, with Gargul
---------------------------------------------------------
Enter(nil)
-- the party breaks up: what was set for it goes with it
NS.SetRole("bank", "Bob Stonefist")
Check(NS.Group(NS.PICKUP).bank == "Bob Stonefist", "a pick-up group can have its roles too")
GROUPED = false
FireEvent("GROUP_ROSTER_UPDATE")
FlushTimers()
Check(NS.Group(NS.PICKUP).bank == nil and NS.DraftRun() == nil, "they are dropped when the group is gone")

-- building the raid group in the editor
local g2 = NS.Groups()[2]
NS.ShowMembers(g2)
FlushTimers()
local mframe, mgroup, mrows, sug, box = NS.MembersState()
local function Names(list)
    local out = {}
    for i, x in ipairs(list) do out[i] = x.name end
    return table.concat(out, ",")
end
local function Type(text)
    box:SetText(text)
    box:GetScript("OnTextChanged")(box)
    mframe, mgroup, mrows, sug = NS.MembersState()
end
local function Press()
    box:GetScript("OnEnterPressed")(box)
    FlushTimers()
    mframe, mgroup, mrows, sug = NS.MembersState()
end
-- four more to find under the letter my own name starts with: the matches are only looked for once something is typed
do
local inGuild = #GUILD
FRIENDS[#FRIENDS + 1] = { name = "Tamsin Reed", className = "Priest", connected = false }
for _, x in ipairs({ { "Tegan Low", false, "ROGUE" }, { "Tilda Vane", true, "MAGE" }, { "Terra Fay", true, "WARRIOR" } }) do GUILD[#GUILD + 1] = x end
Type("t")
Check(mframe:IsShown() and mgroup == g2 and #mrows == 0 and Names(sug) == "Tester Mock,Terra Fay,Tilda Vane,Tamsin Reed,Tegan Low",
    "the editor lists me, then friends and guild, online first (" .. Names(sug) .. ")")
Check(sug[1].source == "you" and sug[1].cls == "HUNTER" and g2.members["Tester Mock"] == nil, "I am offered, not put on the list unasked")
Check((function()
    -- every name in its class's colour, the offline ones too
    local rows, offline = select(6, NS.MembersState()).sugList.rows, 0
    for i, c in ipairs(sug) do
        if rows[i].text:GetText() ~= "|c" .. NS.ClassColor(c.cls) .. c.name .. "|r" then return false end
        local says = rows[i].state:GetText():find(", offline", 1, true) ~= nil
        if says ~= (not c.online) then return false end
        if not c.online and c.cls then offline = offline + 1 end
    end
    return offline > 0
end)(), "a suggestion is in its class's colour whether online or not; offline is said next to it")
FRIENDS[#FRIENDS] = nil
while #GUILD > inGuild do GUILD[#GUILD] = nil end
Type("")
end
Check(not select(6, NS.MembersState()).sugPop:IsShown() and select(6, NS.MembersState()).list.maxRows == 21
    and select(6, NS.MembersState()).sugList:GetParent() == select(6, NS.MembersState()).sugPop,
    "the page has no box of suggestions: 21 lines of members, and nothing drops down until a name is typed")
Type("mi")
Check(Names(sug) == "Mira Ashgrove" and sug[1].cls == "MAGE" and sug[1].source == "friend", "typing narrows the suggestions")
Check(select(6, NS.MembersState()).sugPop:IsShown() and select(6, NS.MembersState()).sugCatcher:IsShown()
    and select(6, NS.MembersState()).sugList.visible == 1 and select(6, NS.MembersState()).sugPop:GetHeight() == 46
    and not select(6, NS.MembersState()).sugPop.note:IsShown(), "typing drops the matches down under the box, as many lines as there are")
Check(select(6, NS.MembersState()).sugPop.hold:IsShown() and select(6, NS.MembersState()).sugPop.hold.name == "Mi"
    and select(6, NS.MembersState()).sugPop.hold.text:GetText() == "|cffffa030Add \"Mi\" as a placeholder|r",
    "and under them a line that adds what was typed as a placeholder")
Check(sug[1].level == 58 and sug[1].zone == "Ironforge" and sug[1].guild and sug[1].friend and sug[1].guildRank == "Member",
    "a suggestion carries level, place and guild rank for its tooltip")
local sugFrame
for _, f in ipairs(ALL_FRAMES()) do
    if rawget(f, "data") == sug then sugFrame = f end
end
TIP = {}
sugFrame.rows[1]:GetScript("OnEnter")(sugFrame.rows[1])
Check(table.concat(TIP, " | "):find("Level 58 Mage", 1, true) and table.concat(TIP, " | "):find("Online, in Ironforge", 1, true)
    and table.concat(TIP, " | "):find("Guild: Member, Friend", 1, true),
    "hovering a name says level, class and where they are (" .. table.concat(TIP, " | ") .. ")")
sugFrame.rows[1]:Click("LeftButton")
FlushTimers()
mframe, mgroup, mrows, sug = NS.MembersState()
Check(g2.members["Mira Ashgrove"] == "MAGE" and box:GetText() == "" and #mrows == 1, "a click on a suggestion adds it")
Check(not select(6, NS.MembersState()).sugPop:IsShown() and not select(6, NS.MembersState()).sugCatcher:IsShown(), "and the matches go away")
Type("mi")
Check(#sug == 0, "who is on the list already isn't offered again")
Type("")
Type("holt")
Check(Names(sug) == "Kargan Holt", "a surname finds them too")
Press()
Check(g2.members["Kargan Holt"] == "WARRIOR" and not (g2.unsure and g2.unsure["Kargan Holt"]), "Enter adds the one suggestion left")
-- not a friend, not in the guild: /who, and its answer to pick from
WHO = { { fullName = "Alice-Dawn", filename = "MAGE", classStr = "Mage", level = 60, area = "Stormwind" },
    { fullName = "Malice-Dawn", filename = "ROGUE", classStr = "Rogue", level = 12 },
    { fullName = "Zed-Elsewhere", filename = "PRIEST", classStr = "Priest", level = 5, area = "Alice Springs" } }
Type("alice")
Check(#sug == 0, "no suggestion for a stranger")
Check(select(6, NS.MembersState()).sugPop:IsShown() and select(6, NS.MembersState()).sugPop.note:IsShown()
    and select(6, NS.MembersState()).sugPop.note:GetText():find("Enter looks it up with /who", 1, true)
    and not select(6, NS.MembersState()).sugList:IsShown(), "what drops down then says Enter looks the name up")
box:GetScript("OnEnterPressed")(box)
Check(WHOQ == "alice" and g2.members["Alice"] == nil and Count(g2.members) == 2 and box:GetText() == "alice", "Enter looks a stranger's name up with /who and adds nothing yet")
Check(select(6, NS.MembersState()).sugPop:IsShown() and select(6, NS.MembersState()).sugPop.note:GetText() == "Looking up with /who...",
    "who: what drops down says it is looking")
PRINTED = {}
FireEvent("WHO_LIST_UPDATE")
mframe, mgroup, mrows, sug = NS.MembersState()
Check(Names(sug) == "Alice Dawn,Malice Dawn" and Count(g2.members) == 2 and box:GetText() == "alice",
    "who: the players found with that in their name are listed, not ones matched by zone (" .. Names(sug) .. ")")
Check(select(6, NS.MembersState()).sugPop:IsShown() and select(6, NS.MembersState()).sugList:IsShown() and not select(6, NS.MembersState()).sugPop.note:IsShown()
    and sugFrame.rows[1].state:GetText() == "|cff888888/who, level 60|r" and sugFrame.rows[1].text:GetText():find("Alice Dawn", 1, true)
    and table.concat(PRINTED, " | "):find("/who found 2 online for 'alice'", 1, true),
    "who: in the list under the box, each with /who and the level (" .. tostring(sugFrame.rows[1].state:GetText()) .. ")")
TIP = {}
sugFrame.rows[1]:GetScript("OnEnter")(sugFrame.rows[1])
Check(table.concat(TIP, " | "):find("Level 60 Mage", 1, true) and table.concat(TIP, " | "):find("Online, in Stormwind", 1, true),
    "who: hovering one says level, class and where they are (" .. table.concat(TIP, " | ") .. ")")
TIP = nil
WHOQ = nil
box:GetScript("OnEnterPressed")(box)
Check(WHOQ == nil and Count(g2.members) == 2 and select(6, NS.MembersState()).sugPop:IsShown(), "who: Enter with several to pick from asks nothing again and adds nobody")
Type("mal")
Check(Names(sug) == "Malice Dawn", "who: other letters narrow them like any other name (" .. Names(sug) .. ")")
Type("alice")
sugFrame.rows[1]:Click("LeftButton")
FlushTimers()
Check(g2.members["Alice Dawn"] == "MAGE" and g2.members["Alice"] == nil and not (g2.unsure and g2.unsure["Alice Dawn"]) and box:GetText() == "",
    "who: a click on one adds them with their class")
-- the whole name typed: no pick needed
Type("malice dawn")
box:GetScript("OnEnterPressed")(box)
FireEvent("WHO_LIST_UPDATE")
Check(WHOQ == "malice dawn" and g2.members["Malice Dawn"] == "ROGUE" and box:GetText() == "" and not select(6, NS.MembersState()).sugPop:IsShown(),
    "who: a whole name that /who finds is added without a pick")
NS.RemoveMember(g2, "Malice Dawn")
g2.former = nil
WHO = {}
Type("bob")
box:GetScript("OnEnterPressed")(box)
FireEvent("WHO_LIST_UPDATE")
Check(g2.members["Bob"] == nil and box:GetText() == "bob" and select(6, NS.MembersState()).sugPop.note:IsShown()
    and select(6, NS.MembersState()).sugPop.note:GetText() == "/who found nobody online. Enter adds it as a placeholder.",
    "who: nobody found, the box says so and nothing is added")
WHOQ = nil
Press()
Check(WHOQ == nil and g2.members["Bob"] == false and g2.unsure["Bob"] and box:GetText() == "", "who: Enter again keeps the name as typed")
Type("tessa quill")
Press() -- no answer at all this time
Check(g2.members["Tessa Quill"] == nil and select(6, NS.MembersState()).sugPop.note:GetText() == "/who gave no answer. Enter adds it as a placeholder.",
    "who: no answer is said too")
Press()
mframe, mgroup, mrows, sug = NS.MembersState()
Check(g2.unsure["Tessa Quill"] and #mrows == 5 and mrows[5].unsure, "and so is one that gets no answer")
Type("BOB")
Press()
Check(Count(g2.members) == 5, "a name already on the list isn't added twice")
Type("moc")
Check(Names(sug) == "Tester Mock", "my own name is found by typing")
Press()
mframe, mgroup, mrows, sug = NS.MembersState()
Check(g2.members["Tester Mock"] == "HUNTER" and #mrows == 6 and mrows[6].me and not g2.unsure["Tester Mock"], "and I can add myself")
Check(not select(6, NS.MembersState()).sugPop:IsShown(), "Enter puts the matches away")
-- the matches: put away by a click elsewhere or Escape, back when the text changes
Type("d")
Check(select(6, NS.MembersState()).sugPop:IsShown() and select(6, NS.MembersState()).sugList.visible == math.min(#sug, 10) and #sug > 0,
    "matches: one letter is enough (" .. #sug .. ")")
select(6, NS.MembersState()).sugCatcher:GetScript("OnClick")(select(6, NS.MembersState()).sugCatcher)
NS.RefreshMembers()
Check(not select(6, NS.MembersState()).sugPop:IsShown() and box:GetText() == "d", "matches: a click anywhere else puts them away, and they stay away")
box:GetScript("OnEditFocusGained")(box)
Check(select(6, NS.MembersState()).sugPop:IsShown(), "matches: back in the box, they are back")
box:GetScript("OnEscapePressed")(box)
Check(not select(6, NS.MembersState()).sugPop:IsShown() and box:GetText() == "", "matches: Escape clears the box and puts them away")
Type("i")
Check(select(6, NS.MembersState()).sugPop:IsShown(), "matches: typing again brings them back")
Type("")
Check(not select(6, NS.MembersState()).sugPop:IsShown(), "matches: an empty box has none")

-- inviting them
Check(NS.GroupRun() == nil, "no raid group's run yet")
PRINTED = {}
Check(select(2, NS.MissingMembers(g2)) == 2, "the two placeholders are counted apart from who is missing")
local sent = NS.InviteGroup(g2)
Check(sent == 3 and #INVITED == 3 and INVITED[1] == "Alice Dawn" and CONVERTED == 0, "everyone on the list with a character is invited (" .. sent .. ")")
Check(table.concat(PRINTED, " | "):find("3 invited. 2 placeholders not invited.", 1, true),
    "and chat says how many placeholders were left out (" .. table.concat(PRINTED, " | ") .. ")")
Check(NS.GroupRun() == g2 and NS.ViewGroup() == g2, "inviting a raid group starts its run")
GROUPED = true
FireEvent("GROUP_ROSTER_UPDATE")
FlushTimers()
Check(CONVERTED == 0 and not RAID, "three invited: the party stays a party")
Check(g2.members["Bob Stonefist"] == "WARRIOR" and g2.members["Bob"] == nil and g2.members["Tessa Quill"] == "PRIEST"
    and Count(g2.unsure) == 0, "typed names are matched to the players who joined")
Check(#NS.MissingMembers(g2) == 2 and NS.InviteGroup(g2) == 2 and #INVITED == 5, "inviting again only asks who is missing")
Check(CONVERTED == 1 and RAID, "more than five with them: the party becomes a raid")
NS.RenameGroup(g2.id, "Raid Team")
FireEvent("GROUP_ROSTER_UPDATE")
NS.SetRole("de", "Tessa Quill")
NS.SetRole("bank", "Bob Stonefist")
FlushTimers()
Check(g2.name == "Raid Team" and g2.de == "Tessa Quill" and g2.bank == "Bob Stonefist", "group renamed, roles set")
Check(Gargul.PackMule.disenchanter == "Tessa Quill" and GSET == 1, "Gargul is told the disenchanter once")

local MC = { name = "Molten Core", kind = "raid", map = 409 }
LOOT_METHOD = "master"
Wait(600)
Enter(MC)
run = NS.CurrentRun()
Check(#db.runs == 5 and run.group == g2.id and run.kind == "raid" and run.prov and run.roster["Tessa Quill"] == "PRIEST",
    "the raid session opens on zoning in, for the group picked")
local trash2 = G(409, 500, 11658, 20)
local belt = L(4, 16802, "Arcanist Belt")
Window({ { link = belt, q = 4, guid = trash2 } })
Chat("Bob-Stonefist receives loot: " .. belt .. ".")
e = run.loot[1]
Check(NS.CurrentRun() == run and run.iid == nil and not run.prov, "a drop written down locks the raid session in")
Check(e.how == "ml" and e.src == "trash" and e.tag == "bank", "trash handed to the trash holder is marked")

Wait(300)
local luci = G(409, 500, 12118, 21)
Kill(663, "Lucifron", luci)
local boots, gloves, helm = L(4, 16800, "Arcanist Boots"), L(4, 16805, "Felheart Gloves"), L(4, 18870, "Helm of the Lifegiver")
Window({ { link = boots, q = 4, guid = luci }, { link = gloves, q = 4, guid = luci }, { link = helm, q = 4, guid = luci } })
Chat("Alice-Dawn receives loot: " .. boots .. ".")
Chat("Tessa-Quill receives loot: " .. helm .. ".")
Check(run.loot[2].how == "ml" and run.loot[2].boss == 1 and not run.loot[2].tag, "master looted boss loot")
Check(run.loot[3].tag == "de" and run.loot[3].to == "Tessa Quill", "loot handed to the disenchanter is marked")

-- I pick the gloves up, then award them through Gargul
Chat("You receive loot: " .. gloves .. ".")
GFire("GL.ITEM_AWARDED", { checksum = "c1", itemID = 16805, itemLink = gloves, awardedTo = "Alice-Dawn",
    awardedBy = "Tester-Mock", OS = true,
    Rolls = { { player = "Alice-Dawn", amount = 77 }, { player = "Bob-Stonefist", amount = 40 } } })
e = run.loot[4]
Check(#run.loot == 4 and e.to == "Alice Dawn" and e.how == "gargul" and e.roll == 77 and e.from == "Tester Mock",
    "a Gargul award moves my pick-up to its winner, with the winning roll")
Check(e.note == "off spec" and e.cls == "MAGE" and e.boss == 1, "the award keeps the source and notes off spec")
GFire("GL.ITEM_UNAWARDED", { checksum = "c1" })
Check(e.to == "Tester Mock" and e.how == "ml" and not e.gl and not e.from, "undoing the award puts it back")
GFire("GL.ITEM_AWARDED", { checksum = "c2", itemID = 16805, itemLink = gloves, awardedTo = "Alice-Dawn",
    awardedBy = "Tester-Mock", Rolls = { { player = "Alice-Dawn", amount = 77 } } })
GFire("GL.ITEM_UNAWARDED", nil) -- Gargul fires this bare when its history is cleared
Check(e.to == "Alice Dawn" and #run.loot == 4, "awarded again; a bare un-award event changes nothing")

-- Gargul awards first, then hands the item over
local ring = L(4, 18879, "Heavy Dark Iron Ring")
Window({ { link = gloves, q = 4, guid = luci }, { link = ring, q = 4, guid = luci } })
GFire("GL.ITEM_AWARDED", { checksum = "c3", itemID = 18879, itemLink = ring, awardedTo = "Bob-Stonefist",
    awardedBy = "Tester-Mock", Rolls = {} })
e = run.loot[5]
Check(#run.loot == 5 and e.wait and e.how == "gargul" and e.src == "boss" and e.boss == 1, "an award before the hand-over waits for it")
Chat("Bob-Stonefist receives loot: " .. ring .. ".")
Check(#run.loot == 5 and not e.wait and not e.tag, "the hand-over completes the award; boss loot to the trash holder isn't marked")

-- Gargul's disenchant award for something I hold
local choker = L(4, 17109, "Choker of Enlightenment")
Window({ { link = choker, q = 4, guid = luci } })
Chat("You receive loot: " .. choker .. ".")
GFire("GL.ITEM_AWARDED", { checksum = "c4", itemID = 17109, itemLink = choker, awardedTo = "||de||", awardedBy = "Tester-Mock" })
e = run.loot[6]
Check(#run.loot == 6 and e.to == "Tessa Quill" and e.tag == "de" and e.how == "gargul", "Gargul's disenchant award goes to the disenchanter")

-- the disenchanter changed inside Gargul
Gargul.PackMule.disenchanter = "Alice-Dawn"
FireEvent("GROUP_ROSTER_UPDATE")
FlushTimers()
Check(g2.de == "Alice Dawn", "a disenchanter set in Gargul is taken over")
NS.SetRole("de", "Tessa Quill")
Check(Gargul.PackMule.disenchanter == "Tessa Quill", "and set back from here")

-- lockout: the same raid ID the next evening continues the run, a new one doesn't
SAVED = { { "Molten Core", 555, 3 * 86400 } }
FireEvent("UPDATE_INSTANCE_INFO")
Check(run.lock == 555 and run.reset > NOW, "the run learns its lockout")
Enter(nil)
Wait(22 * 3600)
Enter(MC)
Look(G(409, 501, 11658, 30), "Molten Giant")
Chat("Bob-Stonefist receives loot: " .. belt .. ".")
Check(#db.runs == 5 and #run.loot == 7, "next evening, a new copy but the same lockout: same session")
Enter(nil)
Wait(7 * 86400)
SAVED = {}
Enter(MC)
Chat("Bob-Stonefist receives loot: " .. belt .. ".")
Check(#db.runs == 6 and db.runs[6].group == g2.id, "after the reset: a new session")
Enter(nil)
Look(nil)
Check(NS.captureError == nil and NS.gargulError == nil, "no errors swallowed along the way ("
    .. tostring(NS.captureError or NS.gargulError) .. ")")

---------------------------------------------------------
--  Windows
---------------------------------------------------------
Check(NS.TabShown("groups"), "the group editor was a tab of the main window all along")
LootLedgerFrame:Hide()
NS.ShowHistory("loot")
Check(NS.TabShown("loot") and not (NS.MembersState()):IsVisible(), "opened afresh, the window is on the loot history")
FlushTimers()
local frame, sel, rows, runs, grid, _, summary = NS.HistoryState()
Check(frame:IsShown() and #runs == 4 and runs[1].summary and runs[2].draft and sel == runs[1],
    "a raid group's list: its summary first, then the current group, then the sessions")
Check(summary:IsShown() and not grid:IsShown(), "a raid group opens on its summary")
local function FindMenu()
    for _, f in ipairs(ALL_FRAMES()) do
        if rawget(f, "onPick") then return f end
    end
end
local runList, lootList
for _, f in ipairs(ALL_FRAMES()) do
    if rawget(f, "data") == runs then runList = f end
end
runList.rows[2]:Click("LeftButton")
FlushTimers()
frame, sel, rows, runs, grid = NS.HistoryState()
Check(sel.draft and not sel.summary and grid:IsShown() and not summary:IsShown() and #grid.people == 4 and #grid.cols == 1,
    "the grid shows the group before anything has dropped")
-- pick the first raid session
runList.rows[4]:Click("LeftButton")
FlushTimers()
frame, sel, rows, runs, grid = NS.HistoryState()
Check(sel == run and #grid.people == 5 and grid.people[5].de and grid.people[5].name == "Disenchanted" and #grid.cols == 2
    and grid.cols[1].name == "Lucifron" and not grid.cols[2].boss,
    "grid: players down the side, then the line of what was disenchanted; bosses then trash across the top")
local at = {}
for i, p in ipairs(grid.people) do at[p.name] = i end
local cell = grid.rows[at["Alice Dawn"]].cells[1]
Check(cell.icons[1]:IsShown() and cell.icons[2]:IsShown() and not cell.icons[3] and cell.icons[1].e.item == 16800,
    "grid: a cell holds the icons of what that player got from that boss")
Check(grid.people[at["Alice Dawn"]].kept == 2 and grid.people[at["Tessa Quill"]].kept == 0 and grid.people[at["Tester Mock"]].kept == 0,
    "grid: kept counts leave out disenchant and held loot")
Check(grid.rows[at["Tessa Quill"]].name:GetText():find("DE") and grid.rows[at["Bob Stonefist"]].name:GetText():find("trash"),
    "grid: the disenchanter and the trash holder are labelled")
Check(grid.rows[at["Bob Stonefist"]].cells[2].icons[1]:IsShown() and not grid.rows[at["Tester Mock"]].cells[1].icons[1],
    "grid: trash column filled, empty cells empty")
Check(grid.bands[1]:IsShown() and not grid.bands[2]:IsShown() and not grid.bands[3]:IsShown(),
    "grid: every other boss column has a band behind it")
cell.icons[1]:GetScript("OnEnter")(cell.icons[1])
grid.heads[1]:GetScript("OnEnter")(grid.heads[1])
cell.icons[1]:Click("RightButton")
Check(FindMenu() and FindMenu():IsShown(), "grid: right-click on an icon opens the drop's menu")
grid:GetScript("OnMouseWheel")(grid, -1)

-- columns as wide as what is in them; cells four to a line; a scroll bar when they don't all fit
do
    local function Run(bosses, each)
        local r = { group = 0, inst = "Test", bosses = {}, roster = { Ann = "MAGE" }, loot = {} }
        for i = 1, bosses do
            r.bosses[i] = { name = "Boss " .. i, t = 0 }
            for k = 1, each do
                r.loot[#r.loot + 1] = { item = 80000 + #r.loot, name = "Thing", q = 4, to = "Ann", src = "boss", boss = i, t = 0 }
            end
        end
        return r
    end
    grid:SetRun(Run(3, 1))
    Check(grid.avail == 720 and grid.cols[1].w == 64 and grid.cols[1].x == 210 and grid.cols[2].x == 274 and grid.cols[4].w == 36
        and grid.colCount == 4 and grid.heads[4]:IsShown() and not grid.heads[5]:IsShown(),
        "fit: a column is as wide as its name or its one icon needs, and the next starts where it ends")
    Check(select(4, grid.heads[2]:GetPoint()) == 274 and grid.heads[2]:GetWidth() == 62 and grid.bands[1]:GetWidth() == 64
        and select(4, grid.rows[1].cells[2].icons[1]:GetPoint()) == 274 + 32 - 3, "fit: headings, bands and icons follow the column")
    grid:SetRun(Run(12, 1))
    Check(grid.cols[1].w == 36 and grid.colCount == 13 and #grid.cols == 13 and grid.heads[13]:IsShown() and not grid.hbar:IsShown(),
        "fit: twelve bosses with names go as narrow as portrait columns rather than scroll")
    grid:SetRun(Run(6, 4))
    Check(grid.cols[1].per == 4 and grid.cols[1].w == 87 and grid.colCount == 7 and grid.rows[1]:GetHeight() == 24 and not grid.hbar:IsShown(),
        "fit: four to a line, and no scroll bar while every column fits")
    -- eight full columns and the trash: 732 wide in 720
    grid:SetRun(Run(8, 4))
    local bar = grid.hbar
    Check(grid.cols[1].per == 4 and grid.cols[1].w == 87 and grid.rows[1]:GetHeight() == 24 and grid.colCount == 8 and #grid.cols == 9,
        "fit: a full cell stays four to a line when the columns don't all fit")
    Check(bar:IsShown() and bar:GetWidth() == 720 and bar.thumbW == 708 and bar.thumbX == 0 and bar.thumb:GetWidth() == 708
        and select(2, bar:GetPoint()) == grid and select(1, bar:GetPoint()) == "BOTTOMLEFT" and select(4, bar:GetPoint()) == 210,
        "bar: then a scroll bar is along the grid's bottom, under the bosses, its thumb the share there is room for")
    bar.Seek(12)
    Check(grid.colOffset == 1 and grid.heads[1].col == grid.cols[2] and grid.heads[8].col == grid.cols[9] and bar.thumbX == 12 and bar.thumbW == 708,
        "bar: the thumb at its right end shows the last column")
    bar.Seek(3)
    Check(grid.colOffset == 0 and bar.thumbX == 0, "bar: it moves by whole columns")
    grid:SetRun(Run(25, 1))
    Check(grid.maxCols == 20 and grid.colCount == 20 and #grid.cols == 26 and grid.colOffset == 0 and bar:IsShown() and bar.thumbW == 553,
        "fit: past twenty columns the rest are scrolled to")
    grid:ScrollCols(100)
    Check(grid.colOffset == 6 and grid.heads[20].col == grid.cols[26] and grid.heads[1].col == grid.cols[7] and bar.thumbX == 167,
        "fit: and scrolling stops at the last column, the thumb at the bar's end")
    -- the mock's cursor is at 0,0: left of the thumb
    bar:GetScript("OnMouseDown")(bar, "RightButton")
    Check(grid.colOffset == 6 and bar:GetScript("OnUpdate") == nil, "bar: only the left button moves it")
    bar:GetScript("OnMouseDown")(bar, "LeftButton")
    Check(grid.colOffset == 0 and bar:GetScript("OnUpdate") ~= nil and bar.grab == 553 / 2, "bar: a click beside the thumb brings the thumb to it")
    bar:GetScript("OnUpdate")(bar, 0.1)
    bar:GetScript("OnMouseUp")(bar, "LeftButton")
    Check(grid.colOffset == 0 and bar:GetScript("OnUpdate") == nil and bar.grab == nil, "bar: letting go ends the drag")
    grid:GetScript("OnMouseWheel")(grid, -1)
    Check(grid.colOffset == 1 and grid.rowOffset == 0, "bar: with every player on screen the mouse wheel scrolls the bosses")
    bar:GetScript("OnMouseWheel")(bar, 1)
    Check(grid.colOffset == 0, "bar: and so does the wheel over the bar")
    -- the bar takes its strip from the rows: twenty players, eighteen rows
    local function Crowd(run)
        for i = 1, 19 do run.roster["Player" .. string.char(64 + i)] = "MAGE" end
        return run
    end
    grid:SetRun(Crowd(Run(3, 1)))
    Check(not bar:IsShown() and grid.rows[18]:IsShown(), "bar: without it the grid has all its rows")
    grid:SetRun(Crowd(Run(25, 1)))
    Check(bar:IsShown() and grid.rows[17]:IsShown() and not grid.rows[18]:IsShown(), "bar: with it, one row fewer, nothing drawn under it")
    grid:GetScript("OnMouseWheel")(grid, -1)
    Check(grid.rowOffset == 3 and grid.colOffset == 0, "bar: with players to scroll to, the wheel scrolls the players")
    grid:ScrollRows(-100)
    -- the border of an icon: how the player got the drop
    local how = Run(6, 1)
    for i, kind in ipairs({ "need", "greed", "ml", "gargul", "loot" }) do how.loot[i].how = kind end
    grid:SetRun(how)
    local got = {}
    for c = 1, 6 do got[c] = tostring(grid.rows[1].cells[c].icons[1].how) end
    Check(table.concat(got, " ") == "need greed ml gargul nil nil", "badge: need, greed and master loot each get one; plain looting gets none (" .. table.concat(got, " ") .. ")")
    local function Icon(c) return grid.rows[1].cells[c].icons[1] end
    Check(Icon(1).badge:IsShown() and Icon(1).badgeOf == NS.HOW_ICON.need and Icon(2).badgeOf == NS.HOW_ICON.greed
        and Icon(3).badgeOf == NS.HOW_ICON.ml and Icon(4).badgeOf == NS.HOW_ICON.ml and not Icon(5).badge:IsShown()
        and NS.HOW_ICON.need ~= NS.HOW_ICON.greed and NS.HOW_ICON.dis ~= NS.HOW_ICON.ml and NS.HOW_ICON.need:find("Dice", 1, true),
        "badge: the game's roll buttons, in the icon's corner")
    how.loot[1].q, how.loot[2].q, how.loot[3].q, how.loot[5].q = 4, 2, 3, 1
    local keepQ = db.minQuality
    db.minQuality = 0 -- so the common one is on screen too
    grid:SetRun(how)
    db.minQuality = keepQ
    Check(Icon(1).q == 4 and Icon(2).q == 2 and Icon(3).q == 3 and Icon(5).q == nil and Icon(1).how == "need",
        "border: the item's quality colour for uncommon and better, whatever the roll was")
    Check(grid.legend and grid.legend:IsShown() and #grid.legend.icons == 4 and grid.legend.icons[1].iconOf == NS.HOW_ICON.need
        and grid.legend.icons[4].iconOf == NS.HOW_ICON.dis and grid.legend.mode == "icon", "legend: the grid names the badges")
    -- the same as squares of colour, by the setting
    Check(db.howMark == "icon" and Icon(1).mark == "icon" and not Icon(1).dot:IsShown() and Icon(5).mark == nil, "mark: icons unless the setting says colours")
    db.howMark = "color"
    grid:SetRun(how)
    Check(Icon(1).mark == "color" and Icon(1).dot:IsShown() and Icon(1).dotFill:IsShown() and not Icon(1).badge:IsShown()
        and Icon(1).rgb == NS.HOW_RGB.need and Icon(2).rgb == NS.HOW_RGB.greed and Icon(3).rgb == NS.HOW_RGB.ml and Icon(4).rgb == NS.HOW_RGB.gargul and NS.HOW_RGB.gargul[3] == NS.HOW_RGB.ml[3]
        and NS.HOW_RGB.need[2] == 1 and NS.HOW_RGB.need ~= NS.HOW_RGB.greed and Icon(1).q == 4,
        "mark: set to colours, a square of the roll's colour is in the corner and the quality border stays")
    Check(Icon(5).mark == nil and not Icon(5).dot:IsShown() and not Icon(5).dotFill:IsShown() and not Icon(5).badge:IsShown(),
        "mark: a drop that was simply looted has neither")
    Check(Icon(1).dot:GetWidth() == 9 and Icon(1).dotFill:GetWidth() == 7 and select(1, Icon(1).dot:GetPoint()) == "BOTTOMRIGHT",
        "mark: the square is in the bottom right corner, with a black edge")
    Check(grid.legend.mode == "color" and grid.legend.icons[1].rgb == NS.HOW_RGB.need and grid.legend.icons[4].rgb == NS.HOW_RGB.dis
        and grid.legend.icons[1].iconOf == nil, "mark: the legend shows the colours")
    db.howMark = "icon"
    grid:SetRun(how)
    Check(Icon(1).mark == "icon" and Icon(1).badge:IsShown() and not Icon(1).dot:IsShown() and grid.legend.icons[1].iconOf == NS.HOW_ICON.need,
        "mark: and back to icons")
    grid:SetRun(run)
end

-- cells: icons centred under the boss, four to a line, rows growing to fit
do
    local function X(b) return (select(4, b:GetPoint())) end
    local function Y(b) return (select(5, b:GetPoint())) end
    -- the middle of a column, as the icons are placed
    local function CX(i) return grid.cols[i].x + grid.cols[i].w / 2 - 3 end
    Check(X(cell.icons[1]) == CX(1) - 10.5 and X(cell.icons[2]) == CX(1) + 10.5 and Y(cell.icons[1]) == 0,
        "grid: two icons sit either side of the column's middle")
    local fake = { group = 0, inst = "Test", bosses = { { name = "One", t = 0 }, { name = "Two", t = 0 } }, roster = { Ann = "MAGE", Bea = "PRIEST" }, loot = {} }
    local function Give(to, boss, n)
        for i = 1, n do
            fake.loot[#fake.loot + 1] = { item = 90000 + #fake.loot, name = "Thing", q = 4, to = to, src = boss and "boss" or "trash", boss = boss, t = 0 }
        end
    end
    Give("Ann", 1, 1)
    Give("Ann", 2, 6)
    Give("Bea", 1, 4)
    grid:SetRun(fake)
    local ann, bea = grid.rows[1], grid.rows[2]
    local one, six, four = ann.cells[1].icons, ann.cells[2].icons, bea.cells[1].icons
    Check(X(one[1]) == CX(1), "grid: a single icon is in the middle of its column")
    Check(ann:GetHeight() == 24 + 21 and bea:GetHeight() == 24,
        "grid: a row with more than four drops in a cell grows by a line, the others stay")
    Check(#six == 6 and Y(six[1]) == 10.5 and Y(six[4]) == 10.5 and Y(six[5]) == -10.5 and Y(six[6]) == -10.5,
        "grid: the fifth drop starts a second line")
    Check(X(six[1]) == CX(2) - 31.5 and X(six[4]) == CX(2) + 31.5 and X(six[5]) == CX(2) - 10.5 and X(six[6]) == CX(2) + 10.5,
        "grid: every line is centred, the short last line too")
    -- the single icon of a two-line row sits level with the row's middle
    Check(Y(one[1]) == 0 and X(four[1]) == CX(1) - 31.5 and X(four[4]) == CX(1) + 31.5 and Y(four[1]) == 0,
        "grid: four drops fill one line, centred")
    Check(select(5, bea:GetPoint(1)) == -32 - 2 - 45, "grid: the next row starts below the taller one")
    Check(grid.bands[1]:GetHeight() == 32 + 45 + 24, "grid: the band runs down to the last row")
    -- far more than fits: the cell stops at the grid's height and counts the rest
    Give("Bea", nil, 100)
    grid:SetRun(fake)
    local trash = grid.rows[2].cells[3]
    Check(grid.maxSlots == 72 and #trash.icons == 71 and trash.more:IsShown() and trash.more.text:GetText() == "+29",
        "grid: a cell bigger than the grid ends in a +N")
    Check(grid.rows[2]:IsShown() and grid.rows[2]:GetHeight() == 24 + 17 * 21 and grid.shown == 2,
        "grid: the tall row still fits on the page")
    grid:GetScript("OnMouseWheel")(grid, -1)
    Check(grid.rowOffset == 0, "grid: nothing to scroll when every row fits")
    for i = 1, 6 do fake.roster["Zed" .. i] = "ROGUE" end
    grid:SetRun(fake)
    Check(grid.shown == 2 and grid.rows[3]:IsShown() == false, "grid: rows are shown whole, the page ends before one that doesn't fit")
    grid:GetScript("OnMouseWheel")(grid, -1)
    Check(grid.rowOffset == 2 and grid.shown == 6 and grid.rows[1].name:GetText():find("Zed1"),
        "grid: scrolling stops where the last rows fill the page")
    grid:SetRun(sel)
    Check(not cell.icons[3] or not cell.icons[3]:IsShown(), "grid: back on the real session, spare icons are hidden")
end

-- several of the same item in a cell: one icon with a count
;(function()
    local fake = { group = 0, inst = "Test", bosses = { { name = "One", t = 0 } }, roster = { Ann = "MAGE", Bea = "PRIEST" }, loot = {} }
    local function Give(to, item, more)
        local e = { item = item, name = "Thing", q = 2, to = to, src = "trash", t = 3600 * #fake.loot }
        for k, v in pairs(more or {}) do e[k] = v end
        fake.loot[#fake.loot + 1] = e
        return e
    end
    Give("Ann", 91001)
    Give("Ann", 91002)
    Give("Ann", 91001)
    Give("Ann", 91001, { how = "need" })
    local last = Give("Ann", 91001)
    Give("Bea", 91001, { n = 3 })
    Give("Bea", 91001, { tag = "bank" })
    Give("Bea", 91001, { link = "|cff1eff00|Hitem:91001::::::::60|h[Thing of the Bear]|h|r" })
    grid:SetRun(fake)
    local ann, bea
    for i, p in ipairs(grid.people) do
        if p.name == "Ann" then ann = grid.rows[i].cells[2] end
        if p.name == "Bea" then bea = grid.rows[i].cells[2] end
    end
    local function Live(cell)
        local n = 0
        for _, b in ipairs(cell.icons) do if b:IsShown() then n = n + 1 end end
        return n
    end
    Check(Live(ann) == 3 and ann.icons[1].e == last and ann.icons[1].n == 3 and ann.icons[1].count:GetText() == "3"
        and ann.icons[1].countBg:IsShown(), "stack: three of one item are one icon with a 3 (" .. tostring(Live(ann)) .. ")")
    Check(ann.icons[2].e.item == 91002 and ann.icons[2].count:GetText() == "" and not ann.icons[2].countBg:IsShown(),
        "stack: a single drop has no count, and keeps its place in the order")
    Check(ann.icons[3].how == "need" and ann.icons[3].n == 1, "stack: the same item won another way is its own icon")
    local annP, beaP
    for _, p in ipairs(grid.people) do
        if p.name == "Ann" then annP = p end
        if p.name == "Bea" then beaP = p end
    end
    Check(annP.kept == 5 and grid.cols[2].n == 8 and grid.cols[2].most == 3 and annP.lines == 1,
        "stack: the loot count is still every drop; the column is as wide as its icons")
    Check(Live(bea) == 3 and bea.icons[1].count:GetText() == "3" and bea.icons[2].grey and bea.icons[2].n == 1
        and bea.icons[3].n == 1, "stack: a drop of three shows 3; a held one and one of another name stay apart")
    ann.icons[1]:GetScript("OnEnter")(ann.icons[1])
    local lines, text = NS.EntryTipState().lines, ""
    for _, line in ipairs(lines) do text = text .. tostring(line[1]) .. "\n" end
    Check(text:find("3 drops, ", 1, true) and text:find(date("%H:%M", 0) .. " to " .. date("%H:%M", last.t), 1, true)
        and text:find("Options apply to the latest drop.", 1, true), "stack: the tooltip says how many drops and from when to when")
    ann.icons[2]:GetScript("OnEnter")(ann.icons[2])
    text = ""
    for _, line in ipairs(NS.EntryTipState().lines) do text = text .. tostring(line[1]) .. "\n" end
    Check(not text:find("drops", 1, true) and not text:find("latest", 1, true), "stack: a single drop's tooltip is as it was")
    bea.icons[1]:GetScript("OnEnter")(bea.icons[1])
    text = ""
    for _, line in ipairs(NS.EntryTipState().lines) do text = text .. tostring(line[1]) .. "\n" end
    Check(not text:find("drops", 1, true), "stack: one drop of three is still one drop in the tooltip")
    NS.UI.CloseMenu()
    ann.icons[1]:Click("RightButton")
    Check(FindMenu() and FindMenu():IsShown(), "stack: right-click opens the menu, for the latest drop")
    NS.UI.CloseMenu()
    -- more stacks than the grid has room for: the +N counts drops, not icons
    for i = 1, 80 do
        Give("Bea", 92000 + i)
        if i > 75 then Give("Bea", 92000 + i) end
    end
    grid:SetRun(fake)
    for i, p in ipairs(grid.people) do
        if p.name == "Bea" then bea = grid.rows[i].cells[2] end
    end
    Check(bea.more and bea.more:IsShown() and bea.more.text:GetText() == "+17",
        "stack: the +N is the drops left out (" .. tostring(bea.more and bea.more.text:GetText()) .. ")")
    local was = TIP
    TIP = {}
    bea.more:GetScript("OnEnter")(bea.more)
    Check(tostring(TIP[1]):find("Bea: 88 drops", 1, true), "stack: the +N tooltip counts every drop (" .. tostring(TIP[1]) .. ")")
    TIP = was
    GameTooltip:Hide()
    grid:SetRun(sel)
end)()

-- the same session as a list
LootLedgerDB.view = "list"
NS.RefreshHistory()
frame, sel, rows, runs, grid = NS.HistoryState()
for _, f in ipairs(ALL_FRAMES()) do
    if rawget(f, "data") == rows then lootList = f end
end
Check(not grid:IsShown() and lootList:IsShown() and rows[1].head and rows[1].head.boss.name == "Lucifron", "list view: the session opens with its first boss")
local heads, drops, trashAt = 0, 0, nil
for i, r in ipairs(rows) do
    if r.head then
        heads = heads + 1
        if not r.head.boss then trashAt = i end
    elseif r.e then
        drops = drops + 1
    end
end
Check(heads == 2 and drops == 7 and trashAt == 7, "one boss section, then trash, every drop listed")
Check(lootList.rows[2].who:GetText():find("Alice Dawn") and lootList.rows[2].how:GetText() == "Master loot",
    "a drop row shows who and how")
lootList.rows[2]:GetScript("OnEnter")(lootList.rows[2])
-- right-click a boss drop: marks, an entry to move it to a boss by hand (the
-- fallback of 0.70.0) and one to give it to another player (0.71.0), each with
-- its list in a second menu, then ignore, delete. Third: main spec or off spec (0.72.0)
lootList.rows[2]:Click("RightButton")
local menu = FindMenu()
local moves = 0
for _, item in ipairs(menu.data) do
    if tostring(item.label):find("Move to", 1, true) or item.value == "trash" or type(item.value) == "number" then moves = moves + 1 end
end
Check(menu and menu:IsShown() and #menu.data == 10 and menu.data[1].value == "de" and menu.data[2].value == "bank"
    and menu.data[3].value == "spec" and menu.data[3].label == "Mark as off spec"
    and menu.data[4].value == "held" and menu.data[4].label == "Mark as unassigned" and menu.data[5].value == "move"
    and menu.data[5].label == "Move to boss" and menu.data[6].value == "who" and menu.data[6].label == "Move to player"
    and menu.data[7].value == "pool" and menu.data[7].label == "Put back on the Loot master list"
    and menu.data[8].value == "roll" and menu.data[8].label == "Re-roll this item"
    and menu.data[9].value == "ignore" and menu.data[10].value == "delete" and moves == 2,
    "right-click opens the drop's menu: marks, off spec, unassigned, Move to boss, Move to player, back on the list, Re-roll, ignore, delete")
local moved = rows[2].e
menu.onPick("ignore")
FlushTimers()
Check(NS.Ignored()[moved.item] ~= nil and NS.ShownCount(run) == 6 and #run.loot == 7, "the drop's menu can flag its item to be ignored")
NS.SetIgnored(moved.item, false)
FlushTimers()
menu.onPick("trash")
menu.onPick(2)
FlushTimers()
Check(moved.src == "boss" and moved.boss == 1, "a drop stays under its boss")
menu.onPick("de")
Check(moved.tag == "de", "and marked as disenchanted")
moved.tag = nil
ACCEPT_POPUPS = false
menu.onPick("delete")
Check(#run.loot == 7 and #POPUPS == 1, "deleting a drop asks first")
ACCEPT_POPUPS = true

local text, n = NS.TableText({ run })
Check(n == 7 and text:find("Night\tTime\tGroup", 1, true) and text:find("\tRaid Team\tMolten Core\tBoss\tLucifron\tArcanist Boots\t16800\t", 1, true),
    "the table text has a header and a row per drop")
Check(text:find("\tAlice Dawn\tMage\tGargul\t77\t\t", 1, true) and text:find("\tDisenchant\t", 1, true), "with the roll and the marks")
;(function()
    local head = text:match("^[^\n]*")
    local lines, main, off, none = {}, 0, 0, 0
    for line in text:gmatch("[^\n]+") do lines[#lines + 1] = line end
    for i = 2, #lines do
        local last = lines[i]:match("\t([^\t]*)$")
        if last == "Main spec" then main = main + 1 elseif last == "Off spec" then off = off + 1 elseif last == "" then none = none + 1 end
    end
    local tagged = 0
    for _, e in ipairs(run.loot) do
        if e.tag then tagged = tagged + 1 end
    end
    Check(head:find("\tNote\tSpec$") and main + none == 7 and off == 0 and none == tagged,
        "spec: the table's last column says main spec for each drop that is somebody's loot (" .. main .. ", " .. none .. ")")
    local e
    for _, x in ipairs(run.loot) do
        if not x.tag then e = x break end
    end
    local keepHow, keepPick, keepSpec = e.how, e.pick, e.spec
    e.how, e.pick = "roll", "Off spec"
    local t2 = NS.TableText({ run })
    Check(t2:find("\tOff spec roll\t", 1, true) and (t2:find("\tOff spec\n", 1, true) or t2:find("\tOff spec$")),
        "spec: a drop won on an off spec roll names the roll type and is off spec")
    e.how, e.pick, e.spec = keepHow, keepPick, "os"
    t2 = NS.TableText({ run })
    Check(t2:find("\tOff spec\n", 1, true) or t2:find("\tOff spec$"), "spec: and so is one marked by hand")
    e.spec = keepSpec
end)()
local _, nightOnly = NS.TableText({ run }, NS.Night(run.start))
Check(nightOnly == 6, "a night's table leaves out the next evening's drop")
NS.ShowExport({ run }, nil, "Molten Core")
FlushTimers()
Check(LootLedgerExport:IsShown(), "copy window opens")
NS.ShowConfig()
FlushTimers()
Check(LootLedgerConfig == nil and LootLedgerFrame:IsShown() and NS.TabShown("settings") and not NS.TabShown("loot"),
    "settings: they are a tab of the main window, not a window of their own")
do
    local page = NS.ConfigPage()
    local tabs, hasButton = {}, false
    for _, f in ipairs(ALL_FRAMES()) do
        local key, t = rawget(f, "key"), rawget(f, "text")
        if type(key) == "string" and rawget(f, "line") and t and t.GetText then tabs[key] = t:GetText() end
        if t and t.GetText and t:GetText() == "Settings" and not rawget(f, "key") then hasButton = true end
    end
    Check(tabs.settings == "Settings" and tabs.loot == "Loot history" and page:IsVisible() and page:GetParent() == LootLedgerFrame.body
        and not hasButton, "settings: the tab is next to the others, and the Settings button is gone from the loot history")
    SlashCmdList.LOOTLEDGER("")
    Check(LootLedgerFrame:IsShown() and NS.TabShown("loot") and not page:IsVisible(), "settings: /ll from there goes to the loot history")
    SlashCmdList.LOOTLEDGER("config")
    Check(NS.TabShown("settings") and page:IsVisible(), "settings: /ll config opens the tab")
    local markDD
    for _, f in ipairs(ALL_FRAMES()) do
        local t = rawget(f, "text")
        if t and rawget(f, "Refresh") and t.GetText and t:GetText() == "Icons: dice, coin, bag" then markDD = f end
    end
    Check(markDD ~= nil, "settings: there is a choice of how a loot icon shows the roll")
    if markDD then
        markDD:Click("LeftButton")
        Check(#FindMenu().data == 2 and FindMenu().data[2].value == "color", "settings: icons or colours")
        FindMenu().onPick("color")
        FlushTimers()
        Check(LootLedgerDB.howMark == "color" and markDD.text:GetText() == "Colours: a small square", "settings: the pick is saved")
        LootLedgerDB.howMark = "icon"
        markDD:Refresh()
    end
    NS.ShowHistory("loot")
end

-- groups
NS.SetViewGroup(NS.PICKUP)
FlushTimers()
frame, sel, rows, runs = NS.HistoryState()
Check(#runs == 4 and runs[1] == db.runs[4], "switching to the pick-up runs shows the dungeon sessions")
local g3 = NS.NewGroup()
NS.MoveRun(db.runs[4], g3.id)
Check(g3.name == "Group 3" and NS.RunCount(g3.id) == 1 and NS.RunCount(NS.PICKUP) == 3, "a session can be moved to a raid group")
NS.DeleteGroup(g3.id)
Check(#db.groups == 2 and #db.runs == 5, "deleting a group deletes its sessions")

-- the quality threshold sits in the main window
local qualityDD
for _, f in ipairs(ALL_FRAMES()) do
    local t = rawget(f, "text")
    if t and rawget(f, "Refresh") and t.GetText and t:GetText() == "|cff1eff00Uncommon|r" then qualityDD = f end
end
Check(qualityDD ~= nil, "the quality dropdown is in the main window")
if qualityDD then
    local grid6 = select(5, NS.HistoryState())
    NS.SetViewGroup(g2.id)
    FlushTimers()
    runList.rows[4]:Click("LeftButton") -- below the summary and the current group
    FlushTimers()
    Check(select(2, NS.HistoryState()) == run, "the raid session is picked again")
    local shownBefore = NS.ShownCount(run)
    qualityDD:Click()
    FindMenu().onPick(5)
    FlushTimers()
    LootLedgerDB.view = "grid"
    NS.RefreshHistory()
    local kept = 0
    for _, p in ipairs(grid6.people) do kept = kept + p.kept end
    Check(db.minQuality == 5 and shownBefore == 7 and NS.ShownCount(run) == 0 and #run.loot == 7 and kept == 0 and #grid6.people == 4,
        "raising it hides the drops in the table at once and keeps them in the log")
    db.minQuality = 2
    LootLedgerDB.view = "list"
    NS.SetViewGroup(NS.PICKUP)
    NS.UI.RefreshAll()
    NS.RefreshHistory()
    FlushTimers()
end

-- group names: the name box follows the group on screen, and no two groups
-- share a name. In a function of its own: the main chunk is at its limit of locals.
;(function()
    local wasShown, wasLoot = LootLedgerFrame:IsShown(), NS.TabShown("loot")
    local was = select(2, NS.MembersState())
    local a, b = NS.NewGroup("Name A"), NS.NewGroup("Name B")
    local said = #PRINTED
    Check(NS.RenameGroup(b.id, "  name a ") == false and b.name == "Name B" and #PRINTED == said + 1
        and tostring(PRINTED[#PRINTED]):find('already a group named "Name A"', 1, true), "names: a group can't take the name another group has")
    Check(NS.RenameGroup(b.id, "name b") == true and b.name == "name b" and NS.RenameGroup(b.id, "Name B") == true and b.name == "Name B",
        "names: a group can change the capitals of its own name")
    local c = NS.NewGroup("Name A")
    local d = NS.NewGroup()
    Check(c.name == "Name A 2" and NS.GroupNamed("NAME A 2") == c and NS.GroupNamed("Name A 2", c.id) == nil and d.name == "Group " .. d.id,
        "names: a new group with a name that is taken gets a number after it (" .. c.name .. ")")
    NS.ShowMembers(a)
    FlushTimers()
    local box = select(6, NS.MembersState()).name
    Check(box and box:GetText() == "Name A" and box.of == a, "names: the name box holds the name of the group on screen")
    -- another group picked while a name was being typed
    rawset(box, "HasFocus", function() return true end)
    box:SetText("Half typed")
    NS.ShowMembers(b)
    FlushTimers()
    rawset(box, "HasFocus", nil)
    Check(box:GetText() == "Name B" and box.of == b and a.name == "Name A" and b.name == "Name B" and not box.cancelled,
        "names: another group picked, the box is that group's name; what was typed is dropped and no group is renamed")
    -- Enter on a name another group has
    said = #PRINTED
    box:SetText("Name A")
    box:GetScript("OnEnterPressed")(box)
    box:GetScript("OnEditFocusLost")(box)
    FlushTimers()
    Check(b.name == "Name B" and box:GetText() == "Name B" and #PRINTED == said + 1, "names: typed into the box, a taken name is refused once and the box goes back")
    box:SetText("Name B2")
    box:GetScript("OnEnterPressed")(box)
    FlushTimers()
    Check(b.name == "Name B2" and box:GetText() == "Name B2", "names: a free name is taken")
    for _, g in ipairs({ a, b, c, d }) do NS.DeleteGroup(g.id) end
    FlushTimers()
    if was and NS.Group(was.id) == was then NS.ShowMembers(was) end
    NS.ShowHistory(wasLoot and "loot" or "groups")
    FlushTimers()
    if not wasShown then LootLedgerFrame:Hide() end
end)()

-- the tabs: Groups first; the loot history has no group buttons
do
    local names = {}
    for i, b in ipairs(NS.TabButtons()) do names[i] = b.key end
    Check(table.concat(names, ",") == "groups,loot,master,calendar,settings", "tabs: Groups first, Loot master before Raid calendar (" .. table.concat(names, ",") .. ")")
    Check(NS.TabButtons()[5]:GetPoint(1) == "TOPRIGHT" and NS.TabButtons()[4]:GetPoint(1) == "TOPLEFT"
        and select(4, NS.TabButtons()[4]:GetPoint(1)) == 3 * 154, "tabs: Settings is at the right end of the row, the others from the left")
    local found = {}
    local function Walk(f)
        for _, c in ipairs({ f:GetChildren() }) do
            local text = c.GetText and c:GetText()
            if type(text) == "string" then found[text] = true end
            Walk(c)
        end
    end
    Walk(NS.HistoryPage())
    Check(not found["New group"] and not found["Edit group"] and not found["Invite group"] and not found["Start group run"] and not found["End group run"]
        and found["Copy run"], "tabs: the loot history has no buttons for groups")
    found = {}
    Walk(NS.MembersPage())
    Check(found["New group"] and found["Invite all"] and (found["Start group run"] or found["End group run"]), "tabs: the Groups tab has them")
    -- the window opens on its first tab
    local wasShown = LootLedgerFrame:IsShown()
    local wasView, wasAll = NS.ViewGroup().id, NS.ViewAll()
    LootLedgerFrame:Hide()
    NS.ShowHistory()
    Check(NS.TabShown("groups"), "tabs: the window opens on Groups")
    -- inside a dungeon or raid it opens on Loot history
    ;(function()
        local was = INSTANCE
        local function Open(inst)
            INSTANCE = inst
            LootLedgerFrame:Hide()
            NS.ShowHistory()
        end
        Open({ name = "Molten Core", kind = "raid", map = 409 })
        Check(NS.TabShown("loot"), "tabs: inside a raid the window opens on Loot history")
        Open({ name = "Stratholme", kind = "party", map = 329 })
        Check(NS.TabShown("loot"), "tabs: inside a dungeon too")
        Open({ name = "Warsong Gulch", kind = "pvp", map = 489 })
        Check(NS.TabShown("groups"), "tabs: a battleground is not one of those")
        NS.ShowHistory("calendar")
        INSTANCE = { name = "Molten Core", kind = "raid", map = 409 }
        NS.ShowHistory()
        Check(NS.TabShown("calendar"), "tabs: a window that is open stays on its tab")
        LootLedgerFrame:Hide()
        NS.ToggleHistory()
        Check(NS.TabShown("loot"), "tabs: the minimap button opens it the same way")
        Open(nil)
        Check(NS.TabShown("groups"), "tabs: outside again, it opens on Groups")
        INSTANCE = was
    end)()
    -- the group's disenchanter and trash holder, in the Groups tab's bottom bar
    NS.ShowMembers(g2)
    FlushTimers()
    local mparts = select(6, NS.MembersState())
    local wasDe, wasBank = g2.de, g2.bank
    NS.SetRole("de", nil, nil, g2)
    FlushTimers()
    Check(mparts.de and mparts.bank and mparts.de.text:GetText() == "(nobody)", "roles: the Groups tab names the group's disenchanter and trash holder")
    mparts.de:Click("LeftButton")
    local menuItems = FindMenu().data
    Check(FindMenu():IsShown() and menuItems[1].label == "(nobody)" and #menuItems > 1 and select(5, mparts.de.up:GetPoint(1)) == math.min(#menuItems, 14) * 20 + 8,
        "roles: its list opens upwards, with nobody and the players")
    Check((function()
        -- (nobody) first, then every name A to Z, each in its class's colour
        local cls = {}
        for name, class in pairs(NS.Roster()) do cls[name] = class end
        for name, class in pairs(NS.Members(g2)) do cls[name] = cls[name] or class end
        for i = 2, #menuItems do
            local it = menuItems[i]
            if it.label ~= "|c" .. NS.ClassColor(cls[it.value] or nil) .. it.value .. "|r" then return false end
            if i > 2 and menuItems[i - 1].value:lower() > it.value:lower() then return false end
        end
        return true
    end)(), "roles: the list is A to Z, each player in their class's colour")
    local pickName = menuItems[2].value
    FindMenu().onPick(pickName)
    FlushTimers()
    Check(g2.de == pickName and mparts.de.text:GetText():find(pickName, 1, true), "roles: a pick makes them the group's disenchanter")
    mparts.bank:Click("LeftButton")
    FindMenu().onPick(pickName)
    FlushTimers()
    Check(g2.bank == pickName, "roles: and the trash holder")
    NS.SetRole("de", wasDe, nil, g2)
    NS.SetRole("bank", wasBank, nil, g2)
    NS.SetViewGroup(wasView)
    NS.SetViewAll(wasAll)
    FlushTimers()
    NS.ShowHistory("loot")
    FlushTimers()
    if not wasShown then LootLedgerFrame:Hide() end
end

-- tagging a session with a group, from its menu
local stray = db.runs[1]
local function StrayRow()
    for _, row in ipairs(runList.rows) do
        if row.item == stray and row:IsShown() then return row end
    end
end
FlushTimers()
runList.rows[3]:Click("LeftButton") -- the oldest of the three pick-up sessions left
FlushTimers()
frame, sel = NS.HistoryState()
Check(sel == stray and select(6, NS.HistoryState()) == nil, "the oldest pick-up session is picked; there is no dropdown for its group")
PRINTED = {}
StrayRow():Click("RightButton")
FindMenu().onPick(g2.id)
FlushTimers()
frame, sel, rows, runs = NS.HistoryState()
Check(stray.group == g2.id and NS.ViewGroup() == g2 and sel == stray and StrayRow() ~= nil
    and table.concat(PRINTED, " | "):find("tagged as Raid Team", 1, true), "tagging it with a raid group files it there, and the window follows it")
PRINTED = {}
StrayRow():Click("RightButton")
FindMenu().onPick(NS.PICKUP)
FlushTimers()
Check(table.concat(PRINTED, " | "):find("group tag removed", 1, true), "taking the tag off says so")
Check(stray.group == NS.PICKUP and NS.ViewGroup().pickup and select(2, NS.HistoryState()) == stray, "and back to the pick-up runs")

-- the sessions list is in columns; a session is tagged with a group, and can have a note
do
    local function RowOf(run)
        for _, row in ipairs(runList.rows) do
            if row.item == run and row:IsShown() then return row end
        end
    end
    local row = RowOf(stray)
    local c = row.cells
    Check(c and c.date:GetText():find(date("%d %b", stray.start), 1, true) and c.time:GetText():find(date("%H:%M", stray.start), 1, true)
        and c.inst:GetText() == NS.RunName(stray) and c.count:GetText():find(tostring(NS.ShownCount(stray)), 1, true) and c.tag:GetText() == ""
        and row.text:GetText() == "", "sessions: date, time, instance, drops and tag each have their column")
    local x1, x2 = select(4, c.time:GetPoint(1)), select(4, c.inst:GetPoint(1))
    local other = runList.rows[1].cells
    Check(x1 == 54 and x2 == 96 and select(4, other.inst:GetPoint(1)) == 96 and c.inst:GetWidth() == 124 and c.date:GetWidth() == 46
        and runList:GetWidth() == 370 and frame:GetWidth() == 1360, "sessions: the columns start at the same place on every line")
    local heads = NS.RunHeads()
    Check(heads.date:GetText() == "Date" and heads.inst:GetText() == "Instance" and heads.count:GetText() == "Loot" and heads.tag:GetText() == "Tag"
        and select(4, heads.inst:GetPoint(1)) == 98, "sessions: the columns are named")
    -- tagged from the menu
    row:Click("RightButton")
    local labels = {}
    for i, item in ipairs(FindMenu().data) do labels[i] = item.label end
    local all = table.concat(labels, " | ")
    Check(all:find("Tag as Raid Team", 1, true) and all:find("Add a note", 1, true) and not all:find("Move to", 1, true)
        and not all:find("Remove the group tag", 1, true) and not all:find("Remove the note", 1, true), "sessions: the menu tags it with a group, or adds a note (" .. all .. ")")
    FindMenu().onPick(g2.id)
    FlushTimers()
    local wasAll = NS.ViewAll()
    NS.SetViewAll(true)
    FlushTimers()
    row = RowOf(stray)
    Check(stray.group == g2.id and row and row.cells.tag:GetText() == "|cffffd100Raid Team|r" and NS.RunTagText(stray) == "|cffffd100Raid Team|r",
        "sessions: the tag column names the group it is tagged with")
    TIP = {}
    row:GetScript("OnEnter")(row)
    Check(table.concat(TIP, " | "):find("Tagged: Raid Team", 1, true), "sessions: and so does its tooltip")
    TIP = nil
    -- a note
    row:Click("RightButton")
    FindMenu().onPick("note")
    local nw = NS.NoteWindow()
    Check(nw and nw:IsShown() and nw.edit:GetText() == "" and nw.label:GetText():find(NS.RunName(stray), 1, true), "note: its own small window")
    nw.edit:SetText("  guild |alt run  ")
    nw.save:Click("LeftButton")
    FlushTimers()
    row = RowOf(stray)
    Check(stray.note == "guild alt run" and not nw:IsShown() and row.cells.tag:GetText() == "|cffffd100Raid Team|r  |cff9fc5e8guild alt run|r",
        "note: saved on the session and shown after the group (" .. tostring(row.cells.tag:GetText()) .. ")")
    TIP = {}
    row:GetScript("OnEnter")(row)
    Check(table.concat(TIP, " | "):find("Note: guild alt run", 1, true), "note: in the tooltip in full")
    TIP = nil
    row:Click("RightButton")
    labels = {}
    for i, item in ipairs(FindMenu().data) do labels[i] = item.label end
    all = table.concat(labels, " | ")
    Check(all:find("Edit the note", 1, true) and all:find("Remove the note", 1, true) and all:find("Remove the group tag", 1, true)
        and not all:find("Tag as Raid Team", 1, true), "sessions: a tagged session with a note can lose either (" .. all .. ")")
    FindMenu().onPick(NS.PICKUP)
    FlushTimers()
    row = RowOf(stray)
    Check(stray.group == NS.PICKUP and row.cells.tag:GetText() == "|cff9fc5e8guild alt run|r", "sessions: without the group, the note alone")
    TIP = {}
    row:GetScript("OnEnter")(row)
    Check(table.concat(TIP, " | "):find("No group tag", 1, true), "sessions: the tooltip says it has no group tag")
    TIP = nil
    row:Click("RightButton")
    FindMenu().onPick("note")
    Check(nw.edit:GetText() == "guild alt run", "note: opened again, it has the note")
    nw.edit:GetScript("OnEscapePressed")(nw.edit)
    Check(not nw:IsShown() and stray.note == "guild alt run", "note: Esc leaves it as it was")
    row:Click("RightButton")
    FindMenu().onPick("nonote")
    FlushTimers()
    Check(stray.note == nil and RowOf(stray).cells.tag:GetText() == "", "note: and removed")
    NS.SetRunNote(stray, ("x"):rep(80))
    Check(#stray.note == 60, "note: no longer than sixty letters")
    NS.SetRunNote(stray, "   ")
    Check(stray.note == nil, "note: an empty one is none")
    NS.SetViewAll(wasAll)
    NS.SetViewGroup(NS.PICKUP)
    FlushTimers()
    runList.rows[3]:Click("LeftButton")
    FlushTimers()
end

-- ending a raid group's run, and starting one while already inside
Check(NS.GroupRun() == g2, "the raid group's run is still on")
SlashCmdList.LOOTLEDGER("stop")
Check(NS.GroupRun() == nil and NS.ActiveGroup().pickup, "/ll stop ends it")
local g1 = NS.Groups()[1]
Enter(DM)
local late = NS.CurrentRun()
Look(G(36, 444, 634, 40), "Defias Miner")
Chat("Tessa-Quill receives loot: " .. L(2, 4293, "Belt") .. ".")
Check(late.group == NS.PICKUP and #late.loot == 1 and #db.runs == 6, "a new dungeon session, pick-up again")
SlashCmdList.LOOTLEDGER("start group 1")
Check(NS.GroupRun() == g1 and NS.CurrentRun() == late and late.group == g1.id and #db.runs == 6,
    "starting a raid group's run inside hands it the open session")
NS.EndGroupRun()
Enter(nil)
Wait(120)
Enter(DM)
local again = NS.CurrentRun()
Look(G(36, 444, 634, 41), "Defias Miner")
Kill(1144, "Rhahk'Zor", G(36, 444, 644, 42))
Chat("Bob-Stonefist receives loot: " .. L(3, 872, "Rockslicer") .. ".")
Check(again ~= late and again.group == NS.PICKUP and #again.bosses == 1 and again.loot[1].boss == 1 and #db.runs == 7,
    "back in without the run started: a pick-up session of its own")
NS.StartGroupRun(g1.id)
Check(NS.CurrentRun() == late and #db.runs == 6 and #late.loot == 2 and #late.bosses == 1 and late.loot[2].boss == 1,
    "starting the run then folds it into the group's recent session of that instance")
Enter(nil)
RAID, GROUPED = false, false
FireEvent("GROUP_ROSTER_UPDATE")
FlushTimers()
Check(NS.GroupRun() == nil, "leaving the group ends the raid group's run")
NS.DeleteRun(late)
GROUPED = true
FireEvent("GROUP_ROSTER_UPDATE")
FlushTimers()

-- loot databases: Dungeon Journal, then Questie, then ItemTree
ForeverDungeonJournal_NS = {
    DB = { ["The Deadmines"] = { bosses = {
        { name = "Rhahk'Zor", npcID = 644, loot = { { 872, "Rockslicer", "Axe", 3 } } },
        { name = "Sneed", npcID = 643, aliases = { "Sneed" }, loot = { { 1937, "Buzz Saw", "Sword", 3 } } },
        { name = "Gilnid", npcID = 1763, rare = true, loot = { { 1156, "Lavishly Jeweled Ring", "Finger", 3 } } },
        { name = "Trash Drops", trash = true, loot = { { 1958, "Petrified Shinbone", "Mace", 3 } } },
    } }, quests = "not a dungeon" },
    SHARED_BY_BOSS = { ["The Deadmines"] = { ["Rhahk'Zor"] = { { 5194, "Taskmaster Axe" } }, ["Sneed"] = { { 5194, "Taskmaster Axe" } } } },
    RUNLOG_ENCOUNTERS = { [1145] = { "The Deadmines", "Sneed" } },
}
local QDROPS = { [2000] = { 644 }, [2001] = { 9999 }, [2002] = {} }
for i = 1, 20 do QDROPS[2002][i] = 5000 + i end
local QDB = {
    QueryItemSingle = function(id, field) return field == "npcDrops" and QDROPS[id] or nil end,
    QueryNPCSingle = function(id) return id == 9999 and "Sneed's Shredder" or "Somebody" end,
}
QuestieLoader = { ImportModule = function(_, name) return name == "QuestieDB" and QDB or nil end }
local ITLOADED = false
local wasLoaded = C_AddOns.IsAddOnLoaded
C_AddOns.IsAddOnLoaded = function(name) return name == "ItemTree_Data" and ITLOADED end
ItemTree = {
    BossLoot = { EdgesFor = function(key) return key == "item:2004" and { { target = "npc:644" }, { target = "zone:1" } } or {} end },
    Graph = { Key = function(kind, id) return kind .. ":" .. id end,
        Parse = function(key) local k, i = tostring(key):match("^(%a+):(%d+)$"); return k, tonumber(i) end },
    Edges = { UP = "up" },
}
Wait(7200)
Enter(DM)
local dbrun = NS.CurrentRun()
Look(G(36, 555, 634, 50), "Defias Miner")
Kill(1144, "Rhahk'Zor", G(36, 555, 644, 51))
Wait(30)
Kill(1145, "Sneed's Shredder", nil) -- the game's name for the fight isn't the Journal's
Wait(5)
local function Got(id, name, q)
    Chat("Alice-Dawn receives loot: " .. L(q or 3, id, name) .. ".")
    return dbrun.loot[#dbrun.loot]
end
e = Got(1958, "Petrified Shinbone")
Check(e.src == "trash" and e.db == "Dungeon Journal" and not e.guess, "a blue right after a kill that the Journal lists as trash is trash")
Wait(600) -- long after the kills, and nobody here opened a corpse
e = Got(872, "Rockslicer")
Check(e.src == "boss" and e.boss == 1 and e.db == "Dungeon Journal" and not e.guess, "the Journal names the boss of a drop looted late")
e = Got(1937, "Buzz Saw")
Check(e.src == "boss" and e.boss == 2 and e.db == "Dungeon Journal", "a boss is matched by the Journal's own encounter list when the names differ")
e = Got(5194, "Taskmaster Axe")
Check(e.src == "boss" and e.boss == 2 and e.guess and e.db == "Dungeon Journal", "loot shared by two killed bosses goes to the last one killed, marked")
e = Got(1156, "Lavishly Jeweled Ring")
Check(e.src == "trash" and not e.db, "a boss not killed here is never named")
e = Got(2000, "Questie Item")
Check(e.src == "boss" and e.boss == 1 and e.db == "Questie", "Questie is asked next: a creature that died in the fight")
e = Got(2001, "Questie Item Two")
Check(e.src == "boss" and e.boss == 2 and e.db == "Questie", "or one whose name is the fight's")
e = Got(2002, "World Drop")
Check(e.src == "trash" and e.db == "Questie", "an item with many droppers is a world drop: trash")
e = Got(2004, "Era Item")
Check(e.src == "trash" and not e.db, "ItemTree isn't asked while its data isn't loaded")
ITLOADED = true
e = Got(2004, "Era Item")
Check(e.src == "boss" and e.boss == 1 and e.db == "ItemTree", "ItemTree is asked last")
db.lootDB = false
e = Got(872, "Rockslicer")
Check(e.src == "trash" and not e.db, "with the databases switched off it is the clock again")
db.lootDB = true
-- seen on the boss's corpse: no database is needed, or asked
Window({ { link = L(3, 2000, "Questie Item"), q = 3, guid = G(36, 555, 644, 51) } })
e = Got(2000, "Questie Item")
Check(e.src == "boss" and e.boss == 1 and not e.db, "a drop seen on the boss's corpse needs no database")
Check(NS.lookupError == nil, "no lookup error (" .. tostring(NS.lookupError) .. ")")
Enter(nil)
NS.DeleteRun(dbrun)
-- boss portraits in the grid's headings
do
    local DISPLAYS = { [1763] = 7002, [4242] = 7003, [9999] = 7004 }
    local asked = {}
    local realCreate = CreateFrame
    CreateFrame = function(kind, ...)
        local f = realCreate(kind, ...)
        if kind == "PlayerModel" then
            f.SetCreature = function(self, npc) self.npc = npc; asked[npc] = (asked[npc] or 0) + 1 end
            f.GetDisplayInfo = function(self) return self.npc and DISPLAYS[self.npc] or 0 end
            f.ClearModel = function(self) self.npc = nil end
        end
        return f
    end
    local fake = { group = 0, inst = "The Deadmines", roster = { Ann = "MAGE" }, loot = {},
        bosses = {
            { id = 1145, name = "Called Something Else", t = 0 }, -- Dungeon Journal knows the encounter: Sneed, 643
            { id = 71, name = "Gilnid", t = 0 },                  -- Dungeon Journal knows the name: 1763
            { id = 72, name = "Unlisted Boss", t = 0 },           -- one creature in the encounter: 4242
            { id = 73, name = "Sneed's Shredder", t = 0 },        -- two creatures; Questie has the name for 9999
            { id = 74, name = "Nobody Knows", t = 0 },            -- two creatures, neither by that name
            { id = 75, name = "No Model", t = 0 },                -- one creature, the game shows nothing for it
        },
        guids = { [G(36, 1, 4242, 1)] = 3, [G(36, 1, 4242, 2)] = 3, [G(36, 1, 9999, 3)] = 4, [G(36, 1, 5001, 4)] = 4,
            [G(36, 1, 5002, 5)] = 5, [G(36, 1, 5003, 6)] = 5, [G(36, 1, 6666, 7)] = 6 } }
    local n1, d1 = NS.BossNpc(fake, 1)
    Check(n1 == 643 and d1 == nil and NS.BossNpc(fake, 2) == 1763 and NS.BossNpc(fake, 3) == 4242 and NS.BossNpc(fake, 4) == 9999
        and NS.BossNpc(fake, 5) == nil and NS.BossNpc(fake, 6) == 6666 and NS.BossNpc(fake, 7) == nil,
        "portraits: a boss's creature from Dungeon Journal, else from what was in the encounter")
    grid:SetRun(fake)
    FlushTimers()
    Check(grid.heads[1].text:GetText() == "Called Something Else" and not grid.heads[1].face:IsShown() and not next(asked),
        "portraits: a game without the portrait call keeps the names")
    SetPortraitTextureFromCreatureDisplayID = function(tex, display)
        rawset(tex, "GetTexture", function() return "face" .. display end)
    end
    ForeverDungeonJournalDB = { displayIDs = { [643] = 7001 } }
    grid:SetRun(fake)
    Check(grid.heads[1].face:IsShown() and grid.heads[1].text:GetText() == "" and grid.heads[1].face:GetTexture() == "face7001"
        and LootLedgerDB.displays[643] == 7001, "portraits: a display Dungeon Journal already found is used at once")
    Check(not grid.heads[2].face:IsShown() and grid.heads[2].text:GetText() == "Gilnid", "portraits: until the display is known the name stays")
    for _ = 1, 6 do
        FlushTimers()
        grid:SetRun(fake)
    end
    Check(LootLedgerDB.displays[1763] == 7002 and LootLedgerDB.displays[4242] == 7003 and LootLedgerDB.displays[9999] == 7004
        and asked[1763] == 1 and asked[4242] == 1, "portraits: the other displays are asked of a model, once each, and kept")
    Check(grid.heads[2].face:IsShown() and grid.heads[2].face:GetTexture() == "face7002" and grid.heads[3].face:IsShown()
        and grid.heads[4].face:GetTexture() == "face7004" and grid.heads[2].text:GetText() == "", "portraits: the heading is the boss's face")
    Check(grid.cols[1].w == 36 and grid.cols[3].w == 36 and grid.cols[5].w == 64 and grid.heads[5]:GetWidth() == 62,
        "portraits: a column with a face is narrow, one that needs its name is wider")
    -- a rare spawn: Dungeon Journal lists Gilnid as one
    Check(NS.BossRare(fake, 2) == true and NS.BossRare(fake, 1) == false and NS.BossRare(fake, 3) == false
        and NS.RareOf("The Deadmines", { name = "Gilnid" }) == true and NS.RareOf("The Deadmines", { name = "Sneed" }) == false,
        "rare: Dungeon Journal says which bosses are rare spawns")
    Check(grid.heads[2].rare == true and #grid.heads[2].dragon == 3 and grid.heads[2].dragon[1]:IsShown() and grid.heads[2].dragon[3]:IsShown()
        and grid.heads[2].face:GetWidth() == 20 and grid.cols[2].w == 42 and grid.heads[1].rare == false
        and not grid.heads[1].dragon[1]:IsShown() and grid.heads[1].face:GetWidth() == 28,
        "rare: its portrait is smaller and has the silver dragon around it, in a wider column")
    fake.bosses[3].rare = true -- the game said so when it was fought
    grid:SetRun(fake)
    Check(NS.BossRare(fake, 3) == true and grid.heads[3].rare == true and grid.heads[3].dragon[2]:IsShown() and grid.cols[3].w == 42,
        "rare: a boss the game called rare when it was fought has it too")
    fake.bosses[3].rare = nil
    grid:SetRun(fake)
    Check(grid.heads[3].rare == false and not grid.heads[3].dragon[2]:IsShown() and grid.heads[3].face:GetWidth() == 28 and grid.cols[3].w == 36,
        "rare: and a head goes back to plain for a boss that isn't")
    Check(not grid.heads[5].face:IsShown() and grid.heads[5].text:GetText() == "Nobody Knows" and not grid.heads[6].face:IsShown()
        and grid.heads[6].text:GetText() == "No Model" and asked[6666] == 3 and LootLedgerDB.displays[6666] == nil,
        "portraits: a boss that can't be found keeps its name, and is asked for three times at most")
    Check(not grid.heads[7].face:IsShown() and grid.heads[7].text:GetText():find("Trash", 1, true), "portraits: Trash stays a word")
    TIP = {}
    grid.heads[2]:GetScript("OnEnter")(grid.heads[2])
    Check(TIP[1] == "Gilnid" and TIP[2] == "Rare spawn", "portraits: the name is in the heading's tooltip, and that it is a rare spawn")
    TIP = nil
    LootLedgerDB.portraits = false
    grid:SetRun(fake)
    Check(not grid.heads[1].face:IsShown() and grid.heads[1].text:GetText() == "Called Something Else", "portraits: switched off, the names are back")
    LootLedgerDB.portraits = true
    SetPortraitTextureFromCreatureDisplayID, ForeverDungeonJournalDB = nil, nil
    CreateFrame = realCreate
    NS.RefreshHistory()
    FlushTimers()
end

-- brackets over the parts of one instance
do
    local keep = ForeverDungeonJournal_NS
    ForeverDungeonJournal_NS = {
        DB = {
            ["Lower Blackrock Spire"] = { bosses = { { name = "Highlord Omokk", npcID = 9196 }, { name = "War Master Voone", npcID = 9237 } } },
            ["Upper Blackrock Spire"] = { bosses = { { name = "The Beast", npcID = 10430 }, { name = "General Drakkisath", npcID = 10363 } } },
        },
        RUNLOG_ENCOUNTERS = { [267] = { "Lower Blackrock Spire", "Highlord Omokk" }, [280] = { "Upper Blackrock Spire", "General Drakkisath" } },
        DUNGEON_SEARCH_ALIASES = { ["Lower Blackrock Spire"] = { "lbrs", "lower spire" } },
    }
    -- killed out of order, with one boss the Journal doesn't have
    local brs = { group = 0, inst = "Blackrock Spire", roster = { Ann = "MAGE" },
        bosses = { { id = 267, name = "Highlord Omokk", t = 0 }, { id = 9, name = "The Beast", t = 0 }, { id = 10, name = "Somebody Else", t = 0 },
            { id = 11, name = "War Master Voone", t = 0 }, { id = 280, name = "General Drakkisath", t = 0 } },
        loot = { { item = 70001, name = "Lower Thing", q = 4, to = "Ann", src = "boss", boss = 4, t = 0 },
            { item = 70002, name = "Upper Thing", q = 4, to = "Ann", src = "boss", boss = 5, t = 0 } } }
    Check(NS.BossWing(brs, 1) == "Lower Blackrock Spire" and NS.BossWing(brs, 2) == "Upper Blackrock Spire" and NS.BossWing(brs, 3) == nil
        and NS.BossWing(brs, 4) == "Lower Blackrock Spire", "wings: a boss's part of the instance is the Journal dungeon it is listed under")
    Check(NS.WingLabel("Lower Blackrock Spire", "Blackrock Spire") == "LBRS" and NS.WingLabel("Upper Blackrock Spire", "Blackrock Spire") == "Upper"
        and NS.WingLabel("Dire Maul: East", "Dire Maul") == "East" and NS.WingLabel("Elsewhere", "Blackrock Spire") == "Elsewhere",
        "wings: the heading is the Journal's short name, else the name without the instance's")
    grid:SetRun(brs)
    local names = {}
    for i, col in ipairs(grid.cols) do names[i] = col.name end
    Check(table.concat(names, ", ") == "Highlord Omokk, War Master Voone, The Beast, General Drakkisath, Somebody Else, Trash",
        "wings: each part's bosses sit together, parts in the order they were started (" .. table.concat(names, ", ") .. ")")
    local lower, upper = grid.wings[1], grid.wings[2]
    Check(grid.top == 14 and lower and upper and lower:IsShown() and upper:IsShown() and not grid.wings[3]
        and lower.text:GetText() == "LBRS" and upper.text:GetText() == "Upper", "wings: a bracket over each part, named")
    Check(select(4, lower:GetPoint()) == 212 and lower:GetWidth() == 2 * 64 - 5 and select(4, upper:GetPoint()) == 210 + 128 + 2
        and upper:GetWidth() == 2 * 64 - 5, "wings: a bracket spans its part's columns")
    Check(select(5, grid.heads[1]:GetPoint()) == -16 and select(5, grid.rows[1]:GetPoint(1)) == -48,
        "wings: the headings and rows start below the brackets")
    local cells = grid.rows[1].cells
    Check(cells[2].icons[1] and cells[2].icons[1].e.item == 70001 and cells[4].icons[1] and cells[4].icons[1].e.item == 70002
        and not (cells[1].icons[1] and cells[1].icons[1]:IsShown()) and grid.people[1].kept == 2, "wings: drops stay with their boss, and Kept counts the whole instance")
    TIP = {}
    lower:GetScript("OnEnter")(lower)
    Check(TIP[1] == "Lower Blackrock Spire" and TIP[2]:find("2 bosses", 1, true), "wings: the bracket's tooltip has the full name")
    TIP = nil
    -- only one part was run: it is simply the instance
    brs.bosses = { brs.bosses[1], brs.bosses[4] }
    brs.loot = {}
    grid:SetRun(brs)
    Check(grid.top == 0 and not lower:IsShown() and not upper:IsShown() and grid.cols[1].part == nil
        and select(5, grid.heads[1]:GetPoint()) == -2 and select(5, grid.rows[1]:GetPoint(1)) == -34, "wings: one part alone gets no bracket")
    ForeverDungeonJournal_NS = keep
    NS.RefreshHistory()
    FlushTimers()
end

ForeverDungeonJournal_NS, QuestieLoader, ItemTree = nil, nil, nil
C_AddOns.IsAddOnLoaded = wasLoaded

-- slash commands
SlashCmdList.LOOTLEDGER("test")
FlushTimers()
Check(#db.runs == 6 and db.runs[6].test and #db.runs[6].loot == 13, "/ll test adds a sample run")
SlashCmdList.LOOTLEDGER("test clear")
Check(#db.runs == 5, "/ll test clear removes it")
SlashCmdList.LOOTLEDGER("bank Alice Dawn")
Check(NS.Group(NS.PICKUP).bank == "Alice Dawn" and g2.bank == "Bob Stonefist", "/ll bank sets the trash holder of the group being recorded for")
SlashCmdList.LOOTLEDGER("bank none")
Check(NS.Group(NS.PICKUP).bank == nil, "/ll bank none clears it")
SlashCmdList.LOOTLEDGER("members raid")
FlushTimers()
Check(select(2, NS.MembersState()) == g2 and NS.TabShown("groups") and (NS.MembersState()):IsVisible(),
    "/ll members opens the Raid groups tab on a raid group, found by the start of its name")
SlashCmdList.LOOTLEDGER("")
Check(NS.TabShown("loot"), "/ll on the Raid groups tab goes over to the loot history")
SlashCmdList.LOOTLEDGER("start nosuchgroup")
Check(NS.GroupRun() == nil, "/ll start with an unknown name starts nothing")
SlashCmdList.LOOTLEDGER("status")
SlashCmdList.LOOTLEDGER("")
Check(not LootLedgerFrame:IsShown(), "/ll toggles the window")

---------------------------------------------------------
--  Planned raids, phases and a raid group's summary
---------------------------------------------------------
do
    local wasNow, wasQuality = NOW, db.minQuality
    db.minQuality = 2
    local function At(y, m, d, hh, mm) return os.time({ year = y, month = m, day = d, hour = hh or 12, min = mm or 0, sec = 0 }) end

    -- days
    local sun = NS.DayNum(2026, 12, 6)
    local y, m, d = NS.DayDate(sun)
    Check(y == 2026 and m == 12 and d == 6 and NS.Weekday(sun) == 7 and NS.DayNum(1970, 1, 1) == 0 and NS.Weekday(0) == 4,
        "days: 6 Dec 2026 is a Sunday and turns back into the same date")
    Check(NS.DayNum(2028, 3, 1) - NS.DayNum(2028, 2, 28) == 2 and NS.DayNum(2027, 1, 1) - NS.DayNum(2026, 12, 31) == 1,
        "days: a leap day and a new year")
    Check(NS.DayOf(At(2026, 12, 6, 23, 59)) == sun and NS.DayTime(sun, 19, 30) == At(2026, 12, 6, 19, 30), "days: to a moment and back")

    local pg = NS.NewGroup("Planners")
    NS.AddMember(pg, "Ann One", "MAGE")
    NS.AddMember(pg, "Bea Two", "PRIEST")
    NS.AddMember(pg, "Cy Three", "ROGUE")

    -- plans
    NOW = At(2026, 12, 6)
    Check(#db.plans == 0 and NS.NextRaid(pg.id) == nil and NS.NextRaidText(pg.id) == "Nothing planned.", "nothing planned to start with")
    local wed = NS.DayNum(2026, 12, 9)
    Check(NS.AddPlan(NS.PICKUP, { kind = "raid", inst = "Molten Core" }, wed, 20, 0, 0) == nil and #db.plans == 0,
        "a plan needs a raid group")
    local p = NS.AddPlan(pg.id, { kind = "raid", inst = "Molten Core" }, wed, 19, 30, 7)
    Check(p and #db.plans == 1 and NS.PlanOn(p, wed) and NS.PlanOn(p, wed + 7) and not NS.PlanOn(p, wed + 1) and not NS.PlanOn(p, wed - 7),
        "a weekly raid is on every week from its first day")
    local occ = NS.NextRaid(pg.id)
    Check(occ and occ.day == wed and not occ.now and NS.NextRaidText(pg.id):find("in 3 days", 1, true)
        and NS.NextRaidText(pg.id):find("Molten Core", 1, true), "the next raid, three days off")
    NOW = At(2026, 12, 9, 8)
    Check(NS.NextRaidText(pg.id):find("today", 1, true), "on the day it says today")
    NOW = At(2026, 12, 9, 21)
    occ = NS.NextRaid(pg.id)
    Check(occ.day == wed and occ.now and NS.NextRaidText(pg.id):find("On now", 1, true), "after the start time it is on now")
    NOW = At(2026, 12, 10, 0, 15)
    Check(NS.NextRaid(pg.id).day == wed and NS.NextRaid(pg.id).now, "still on past midnight")
    NOW = At(2026, 12, 10, 1)
    occ = NS.NextRaid(pg.id)
    Check(occ.day == wed + 7 and not occ.now, "five hours after the start the next week's raid is shown")
    NS.SkipPlanDay(p, wed + 7)
    Check(NS.NextRaid(pg.id).day == wed + 14 and not NS.PlanOn(p, wed + 7), "one date taken out of a repeating raid")
    NS.EndPlan(p, wed + 21)
    Check(p.till == wed + 20 and NS.PlanOn(p, wed + 14) and not NS.PlanOn(p, wed + 21) and not NS.PlanOn(p, wed + 28), "a repeating raid ended from a date on")
    local once = NS.AddPlan(pg.id, { kind = "raid", inst = "Onyxia's Lair" }, wed + 3, 20, 0, 0)
    Check(#NS.DayPlans(wed + 3) == 1 and #NS.DayPlans(wed + 10) == 0 and NS.NextRaid(pg.id).plan == once, "a one-off raid is on its day only, and next when it comes first")

    -- names to pick from, by type: the game's group finder first
    C_LFGList = {
        GetAvailableActivities = function(cat) return cat == 3 and { 1, 2 } or cat == 2 and { 3 } or {} end,
        GetActivityInfoTable = function(id) return ({ { fullName = "Molten Core" }, { fullName = "Blackwing Lair" }, { fullName = "Stratholme" } })[id] end,
    }
    local raids, dungeons, has = NS.InstancesOf("raid"), NS.InstancesOf("dungeon"), {}
    for _, n in ipairs(dungeons) do has[n] = true end
    Check(raids[1] == "Blackwing Lair" and raids[2] == "Molten Core" and raids[3] == "Onyxia's Lair" and #raids == 3,
        "raid names: the group finder's raids, then what was recorded or planned, each once")
    Check(dungeons[1] == "Stratholme" and has["The Deadmines"] and not has["Molten Core"] and #NS.InstancesOf("pvp") == 0,
        "dungeon names: the group finder's, then the recorded ones; no PvP names when the game gives none")
    -- a client that answers with everything at once: sorted by the game's own category and PvP flag
    C_LFGList = {
        GetAvailableActivities = function(cat) return cat == nil and { 1, 2, 3, 4 } or {} end,
        GetActivityInfoTable = function(id)
            return ({ { fullName = "Molten Core", categoryID = 3 }, { fullName = "Stratholme", categoryID = 2 },
                { fullName = "Warsong Gulch", categoryID = 8, isPvpActivity = true }, { fullName = "Elwynn Forest", categoryID = 1 } })[id]
        end,
    }
    GetNumBattlegroundTypes = function() return 2 end
    GetBattlegroundInfo = function(i) return ({ "Alterac Valley", "Warsong Gulch" })[i] end
    local pvp = NS.InstancesOf("pvp")
    Check(#pvp == 2 and pvp[1] == "Alterac Valley" and pvp[2] == "Warsong Gulch" and NS.InstancesOf("raid")[1] == "Molten Core"
        and NS.InstancesOf("dungeon")[1] == "Stratholme", "names: battlegrounds from the game's list, quest zones left out")
    -- the classic client's group finder, which is Forever's: its raids' category is 114, known by its name
    ;(function()
        local function Wait() NOW = NOW; GetTime = (function(t) return function() t = t + 10; return t end end)(GetTime and GetTime() or 0) end
        local wasTime, wasFinder = GetTime, C_LFGList
        Wait()
        local acts = { { fullName = "Zul'Gurub", categoryID = 114, mapID = 309, maxNumPlayers = 20 }, { fullName = "Stratholme", categoryID = 2, mapID = 329, maxNumPlayers = 5 },
            { fullName = "Upper Blackrock Spire", categoryID = 2, mapID = 229, maxNumPlayers = 10 }, { fullName = "Elwynn Forest", categoryID = 116, mapID = 0, maxNumPlayers = 0 },
            { fullName = "Warsong Gulch", categoryID = 118, mapID = 489, maxNumPlayers = 10, isPvpActivity = true } }
        RAIDS, DUNGEONS = "Raids", "Dungeons"
        C_LFGList = {
            GetAvailableCategories = function() return { 2, 114, 116, 118 } end,
            GetLfgCategoryInfo = function(id) return { name = ({ [2] = "Dungeons", [114] = "Raids", [116] = "Quests & Zones", [118] = "Battlegrounds" })[id] } end,
            GetAvailableActivities = function(cat) return cat == nil and { 1, 2, 3, 4, 5 } or {} end,
            GetActivityInfoTable = function(id) return acts[id] end,
        }
        local raids, dungeons = NS.InstancesOf("raid"), NS.InstancesOf("dungeon")
        Check(raids[1] == "Zul'Gurub" and dungeons[1] == "Stratholme" and dungeons[2] == "Upper Blackrock Spire" and NS.InstanceMap("Zul'Gurub") == 309,
            "names: the raids' category is the one the game calls Raids, whatever its number; a ten-player dungeon stays a dungeon")
        -- asked for by category, when the client answers nothing for everything at once
        C_LFGList.GetAvailableActivities = function(cat) return cat == 114 and { 1 } or cat == 2 and { 2 } or {} end
        Check(NS.InstancesOf("raid")[1] == "Zul'Gurub" and NS.InstancesOf("dungeon")[1] == "Stratholme", "names: or asked for by that category")
        -- no names for the categories and no constant: an instance for more than a party is a raid
        C_LFGList = { GetAvailableActivities = function(cat) return cat == nil and { 1, 2, 4, 5 } or {} end, GetActivityInfoTable = function(id) return acts[id] end }
        raids = NS.InstancesOf("raid")
        Check(raids[1] == "Zul'Gurub" and NS.InstancesOf("dungeon")[1] == "Stratholme" and NS.InstancesOf("pvp")[1] ~= nil
            and (function() for _, n in ipairs(raids) do if n == "Warsong Gulch" or n == "Elwynn Forest" then return false end end return true end)(),
            "names: without the category's name, a raid is known by its size; battlegrounds and zones are not raids")
        -- the Dungeon Journal addon's raids
        C_LFGList = nil
        ForeverDungeonJournal_NS = {
            RAIDS = { { key = "BARROW", page = "Barrow Deeps", size = 10 }, { key = "HYJAL", page = "Hyjal Summit", size = 20 } },
            DB = { ["Hyjal Summit"] = { raidPage = true, bosses = {} }, ["The Barrow Deeps"] = { raidPage = true, bosses = {} },
                ["Alcaz Prison"] = { bosses = {} }, ["Notes"] = {} },
        }
        local has, hasD, n = {}, {}, 0
        for _, name in ipairs(NS.InstancesOf("raid")) do
            has[name] = true
            if name:find("Barrow Deeps", 1, true) then n = n + 1 end
        end
        for _, name in ipairs(NS.InstancesOf("dungeon")) do hasD[name] = true end
        Check(has["Hyjal Summit"] and has["Barrow Deeps"] and n == 1 and not has["Alcaz Prison"] and not has["Notes"],
            "names: the Dungeon Journal addon's raids are in the raid list, each once (with or without \"The\")")
        Check(hasD["Alcaz Prison"] and not hasD["Hyjal Summit"] and not hasD["Barrow Deeps"] and not hasD["The Barrow Deeps"], "names: and its raids are not in the dungeon list")
        ForeverDungeonJournal_NS, RAIDS, DUNGEONS = nil, nil, nil
        GetTime, C_LFGList = wasTime, wasFinder
    end)()

    -- placeholders, notes and the label a plan gets
    local function Label(what, long) return NS.PlanLabel({ kind = what.kind, inst = what.inst, note = what.note }, long) end
    Check(Label({ kind = "raid" }) == "Raid placeholder" and Label({ kind = "dungeon" }) == "Dungeon placeholder"
        and Label({ kind = "pvp" }) == "PvP placeholder" and Label({ kind = "other" }) == "Placeholder", "a placeholder says what type it holds a slot for")
    Check(Label({ kind = "raid", note = "Karazhan" }) == "Raid: Karazhan" and Label({ kind = "other", note = "Guild meeting" }) == "Guild meeting"
        and Label({ kind = "raid", inst = "Molten Core", note = "bring fire resist" }) == "Molten Core"
        and Label({ kind = "raid", inst = "Molten Core", note = "bring fire resist" }, true):find("bring fire resist", 1, true),
        "a note names a placeholder; on a picked raid it shows in the longer texts")
    Check(NS.PlanKind({ inst = "Stratholme" }) == "dungeon" and NS.PlanKind({ inst = "Warsong Gulch" }) == "pvp"
        and NS.PlanKind({ inst = "Somewhere Else" }) == "raid", "a plan from before there were types finds its type by its name")

    -- the calendar
    NOW = At(2026, 12, 6)
    NS.SetViewGroup(pg.id)
    SlashCmdList.LOOTLEDGER("calendar")
    FlushTimers()
    local cal, cells, dayList, form, w = NS.CalendarState()
    Check(cal and cal:IsVisible() and LootLedgerFrame:IsShown() and NS.TabShown("calendar") and not NS.TabShown("loot")
        and #cells == 42 and w.month:GetText() == "December 2026" and form.group == pg.id,
        "/ll calendar opens the window on the calendar tab, at today's month, for the raid group shown")
    local tabs = {}
    for _, f in ipairs(ALL_FRAMES()) do
        if rawget(f, "key") and rawget(f, "line") then tabs[f.key] = f end
    end
    Check(tabs.loot and tabs.calendar and tabs.calendar.line:IsShown() and not tabs.loot.line:IsShown()
        and not runList:IsVisible(), "tabs: the calendar's tab is marked and the loot history is hidden")
    tabs.loot:Click("LeftButton")
    Check(NS.TabShown("loot") and runList:IsVisible() and not cal:IsVisible() and tabs.loot.line:IsShown(),
        "tabs: clicking Loot history shows it and hides the calendar")
    tabs.calendar:Click("LeftButton")
    Check(NS.TabShown("calendar") and cal:IsVisible() and not runList:IsVisible() and form.group == pg.id,
        "tabs: clicking Raid calendar brings it back")
    Check(cells[1].day == NS.DayNum(2026, 11, 30) and cells[2].day == NS.DayNum(2026, 12, 1) and cells[7].day == sun,
        "weeks start on Monday")
    Check(cells[10].day == wed and cells[10].count == 1 and cells[10].lines[1].text:GetText():find("19:30", 1, true)
        and cells[10].lines[1].text:GetText():find("Molten Core", 1, true), "a day shows its raid with the start time")
    Check(cells[17].count == 0 and cells[24].count == 1 and cells[31].count == 0 and cells[13].count == 1,
        "the weekly raid is on the days it runs, the one-off on its own")
    cells[10]:GetScript("OnEnter")(cells[10])
    cells[15]:Click("LeftButton")
    Check(w.title:GetText():find("14 December", 1, true) and #dayList.data == 0 and w.save:GetText() == "Add to calendar" and not w.remove:IsShown(),
        "clicking a day picks it")
    Check(form.kind == "raid" and w.which:GetText() == "Raid" and w.inst:IsShown(), "the form starts on Raid")
    w.inst:Click("LeftButton")
    Check(FindMenu().data[1].value == false and FindMenu().data[2].value == "Molten Core", "the raid dropdown: Placeholder first, then the raids")
    FindMenu().onPick("Molten Core")
    w.kind:Click("LeftButton")
    Check(#FindMenu().data == 4, "types: Dungeon, Raid, PvP, Other")
    FindMenu().onPick("dungeon")
    Check(form.kind == "dungeon" and form.inst == false and w.which:GetText() == "Dungeon", "changing the type clears the pick back to a placeholder")
    w.inst:Click("LeftButton")
    Check(FindMenu().data[2].value == "Stratholme", "the second dropdown lists that type")
    FindMenu().onPick("Stratholme")
    w.hour:Click("LeftButton")
    FindMenu().onPick(21)
    w.min:Click("LeftButton")
    FindMenu().onPick(15)
    w.every:Click("LeftButton")
    FindMenu().onPick(0)
    w.save:Click("LeftButton")
    local made = db.plans[3]
    Check(#db.plans == 3 and made.inst == "Stratholme" and made.kind == "dungeon" and made.note == nil and made.day == cells[15].day and made.hh == 21 and made.mm == 15
        and made.every == 0 and made.group == pg.id, "the form adds a raid to the picked day")
    Check(#dayList.data == 1 and cells[15].count == 1, "and it shows at once, in the day and in its list")
    -- a placeholder with a note, on the day after
    cells[16]:Click("LeftButton")
    w.kind:Click("LeftButton")
    FindMenu().onPick("raid")
    w.note:SetText("the new raid, once it is listed")
    w.note:GetScript("OnEnterPressed")(w.note)
    w.save:Click("LeftButton")
    local held = db.plans[4]
    Check(#db.plans == 4 and held.kind == "raid" and held.inst == nil and held.note == "the new raid, once it is listed"
        and cells[16].lines[1].text:GetText():find("Raid: the new raid", 1, true), "a placeholder with a note keeps the slot and says what for")
    Check(form.note == "" and form.kind == "raid", "the note doesn't carry over to the next raid planned")
    w.kind:Click("LeftButton")
    FindMenu().onPick("other")
    Check(not w.inst:IsShown() and not w.which:IsShown(), "Other has no second dropdown, only the note")
    w.note:SetText("Guild meeting")
    w.note:GetScript("OnEnterPressed")(w.note)
    w.save:Click("LeftButton")
    Check(#db.plans == 5 and db.plans[5].kind == "other" and db.plans[5].inst == nil and #dayList.data == 2
        and dayList.rows[2].text:GetText():find("Guild meeting", 1, true), "Other is planned by its note")
    w.kind:Click("LeftButton")
    FindMenu().onPick("pvp")
    Check(w.which:GetText() == "Battleground" and w.inst:IsShown(), "PvP has its own dropdown")
    w.inst:Click("LeftButton")
    Check(#FindMenu().data == 3 and FindMenu().data[2].value == "Alterac Valley", "with the battlegrounds")
    NS.UI.CloseMenu()
    NS.RemovePlan(db.plans[5])
    NS.RemovePlan(held)
    cells[15]:Click("LeftButton")
    dayList.rows[1]:Click("LeftButton")
    Check(select(6, NS.CalendarState()) and form.inst == "Stratholme" and form.kind == "dungeon" and form.hh == 21 and w.save:GetText() == "Save changes" and w.remove:IsShown(),
        "clicking an event in the day's list loads it into the form")
    w.hour:Click("LeftButton")
    FindMenu().onPick(22)
    w.save:Click("LeftButton")
    Check(#db.plans == 3 and made.hh == 22 and dayList.data[1].plan == made, "saving changes the raid instead of adding one")
    w.remove:Click("LeftButton")
    Check(#db.plans == 2 and #dayList.data == 0 and cells[15].count == 0, "a one-off raid is removed outright")
    cells[24]:Click("LeftButton")
    dayList.rows[1]:Click("LeftButton")
    w.remove:Click("LeftButton")
    Check(FindMenu():IsShown() and #FindMenu().data == 3, "removing a repeating raid asks which dates")
    FindMenu().onPick("one")
    Check(#db.plans == 2 and p.skip[wed + 14] and cells[24].count == 0 and cells[10].count == 1, "only that date goes")
    -- changing a raid that is already planned: one date, that date and the later ones, or all
    do
        local mon = NS.DayNum(2026, 12, 7)
        local wk = NS.AddPlan(pg.id, { kind = "raid" }, mon, 20, 0, 7)
        FlushTimers()
        local function Editing() return (select(6, NS.CalendarState())) end
        cells[15]:Click("LeftButton")
        Check(not Editing() and w.save:GetText() == "Add to calendar" and not w.open:IsShown() and not w.members:IsShown() and not w.remove:IsShown()
            and #dayList.data == 1 and w.head:GetText() == "New event" and w.add:IsShown() and form.note == "" and not cells[15].lines[1].sel:IsShown(),
            "edit: clicking a day with an event on it lists it and opens on the form that adds")
        dayList.rows[1]:Click("LeftButton")
        Check(Editing() and Editing().plan == wk and w.save:GetText() == "Save changes" and w.open:IsShown() and w.members:IsShown() and w.remove:IsShown()
            and w.head:GetText():find("Selected", 1, true) and NS.TabShown("calendar") and cells[15].lines[1].sel:IsShown(),
            "edit: clicking an event in the day's list selects it, ready to change")
        w.add:Click("LeftButton")
        Check(not Editing() and w.save:GetText() == "Add to calendar" and w.head:GetText() == "New event" and w.title:GetText():find("14 December", 1, true)
            and not w.remove:IsShown() and #dayList.data == 1, "edit: Add event goes back to a new event on the same day")
        cells[16]:Click("LeftButton")
        Check(not Editing() and w.save:GetText() == "Add to calendar" and not w.open:IsShown(), "edit: an empty day opens on the form that adds")
        cells[15]:Click("LeftButton")
        dayList.rows[1]:Click("LeftButton")
        -- typed, and Save clicked with the cursor still in the note box
        w.note.HasFocus = function() return true end
        w.note:SetText("Karazhan, first night")
        w.save:Click("LeftButton")
        w.note.HasFocus = nil
        Check(FindMenu():IsShown() and #FindMenu().data == 3 and FindMenu().data[1].label:find("14 Dec", 1, true) and wk.note == nil,
            "edit: saving a change to a repeating raid asks which dates first")
        FindMenu().onPick("one")
        NS.UI.CloseMenu()
        FlushTimers()
        local one = db.plans[#db.plans]
        Check(one ~= wk and one.day == mon + 7 and one.every == 0 and one.note == "Karazhan, first night" and one.kind == "raid" and one.hh == 20
            and wk.skip[mon + 7] and wk.note == nil and #NS.DayPlans(mon + 7) == 1 and NS.PlanOn(wk, mon + 14),
            "edit: only that date gets the note, typed with the cursor still in the box; the other dates stay as they were")
        Check(Editing() and Editing().plan == one and form.every == 0 and cells[15].lines[1].text:GetText():find("Raid: Karazhan", 1, true)
            and not cells[22].lines[1].text:GetText():find("Karazhan", 1, true), "edit: the calendar shows it on that day only, still picked")
        cells[29]:Click("LeftButton")
        dayList.rows[1]:Click("LeftButton")
        w.note:SetText("Gruul from here on")
        w.note:GetScript("OnEnterPressed")(w.note)
        w.hour:Click("LeftButton")
        FindMenu().onPick(19)
        w.save:Click("LeftButton")
        FindMenu().onPick("later")
        NS.UI.CloseMenu()
        FlushTimers()
        local later = db.plans[#db.plans]
        Check(later ~= wk and later ~= one and later.day == mon + 21 and later.every == 7 and later.note == "Gruul from here on" and later.hh == 19
            and wk.till == mon + 20 and wk.hh == 20 and wk.note == nil and NS.PlanOn(wk, mon + 14) and not NS.PlanOn(wk, mon + 21)
            and NS.PlanOn(later, mon + 28) and #NS.DayPlans(mon + 21) == 1 and #NS.DayPlans(mon + 28) == 1,
            "edit: that date and the later ones change; the earlier dates keep the old plan")
        Check(Editing() and Editing().plan == later and cells[36].lines[1].text:GetText():find("19:00", 1, true)
            and cells[22].lines[1].text:GetText():find("20:00", 1, true), "edit: and the calendar shows both")
        local n = #db.plans
        w.note:SetText("Gruul and Magtheridon")
        w.note:GetScript("OnEnterPressed")(w.note)
        w.save:Click("LeftButton")
        FindMenu().onPick("all")
        NS.UI.CloseMenu()
        FlushTimers()
        Check(later.note == "Gruul and Magtheridon" and #db.plans == n and later.day == mon + 21, "edit: every date changes the plan itself")
        cells[15]:Click("LeftButton")
        dayList.rows[1]:Click("LeftButton")
        w.note:SetText("")
        w.note:GetScript("OnEnterPressed")(w.note)
        w.save:Click("LeftButton")
        Check(one.note == nil and not FindMenu():IsShown() and #db.plans == n, "edit: a one-off raid changes without a question, and a note can be emptied")
        cells[29].lines[1]:Click("LeftButton")
        Check(Editing() and Editing().plan == later and w.title:GetText():find("28 December", 1, true) and NS.TabShown("calendar"),
            "edit: a click on an event in a day picks the day and selects the event")
        -- over to the loot history, from the button
        cells[15]:Click("LeftButton")
        dayList.rows[1]:Click("LeftButton")
        w.open:Click("LeftButton")
        local osel = select(2, NS.HistoryState())
        Check(NS.TabShown("loot") and osel.planned and osel.occ.plan == one and not osel.isNext, "open: the button takes the picked raid to the loot history")
        -- a click on an event, in the day's list or in a day, selects it; the form's button goes to its group
        local og2 = NS.NewGroup("Clicked Group")
        local theirs = NS.AddPlan(og2.id, { kind = "raid", note = "theirs" }, mon + 21, 23, 0, 0)
        NS.ShowCalendar(pg.id, mon + 21)
        FlushTimers()
        Check(#dayList.data == 2 and dayList.data[2].plan == theirs and dayList.onDouble == nil and not Editing(), "open: the day's list has both groups' events, none selected")
        dayList.rows[2]:Click("LeftButton")
        Check(NS.TabShown("calendar") and Editing() and Editing().plan == theirs and form.group == og2.id
            and cells[29].lines[2].sel:IsShown() and not cells[29].lines[1].sel:IsShown(),
            "open: a click in the day's list selects the event and stays on the calendar")
        w.members:Click("LeftButton")
        Check(NS.TabShown("groups") and select(2, NS.MembersState()) == og2, "open: Open group shows the event's group on the Groups tab")
        NS.ShowCalendar(pg.id, mon + 21)
        FlushTimers()
        cells[29].lines[1]:Click("LeftButton")
        Check(NS.TabShown("calendar") and Editing() and Editing().plan == later and cells[29].lines[1].sel:IsShown() and not cells[29].lines[2].sel:IsShown(),
            "open: a click on an event in a day selects it too")
        w.members:Click("LeftButton")
        Check(NS.TabShown("groups") and select(2, NS.MembersState()) == pg, "open: each event opens its own group")
        NS.ShowCalendar(pg.id, mon + 21)
        FlushTimers()
        TIP = {}
        cells[29].lines[1]:GetScript("OnEnter")(cells[29].lines[1])
        Check(table.concat(TIP, " | "):find("Click to select event.", 1, true) and not table.concat(TIP, " | "):find("group:", 1, true),
            "open: the tooltip of an event in a day says what the click does")
        TIP = {}
        w.add:GetScript("OnEnter")(w.add)
        Check(w.add:GetText() == "Add event" and TIP[1] == "Click to start a new event on this day." and w.new == nil and w.members:GetText() == "Open group",
            "add: Add event is by the day's name, and there is no Plan another")
        TIP = nil
        NS.RemovePlan(theirs)
        NS.DeleteGroup(og2.id)
        FlushTimers()
        NS.ShowCalendar(pg.id, mon)
        -- the same through the functions
        local tmp = NS.AddPlan(pg.id, { kind = "raid" }, mon + 1, 20, 0, 7)
        Check(NS.EditPlanFrom(tmp, mon + 1, pg.id, { kind = "raid", note = "x" }, 20, 0, 7) == tmp and tmp.note == "x" and not tmp.till,
            "edit: from its first date on is the whole plan")
        NS.EditPlan(tmp, pg.id, { kind = "raid" }, 20, 0, 0, mon + 15)
        Check(tmp.day == mon + 15 and tmp.every == 0 and tmp.note == nil, "edit: a repeating raid made a one-off keeps the date it was changed on")
        local short = NS.AddPlan(pg.id, { kind = "raid" }, mon + 2, 20, 0, 7)
        short.till = mon + 8
        n = #db.plans
        local only = NS.EditPlanDay(short, mon + 2, pg.id, { kind = "raid", note = "y" }, 20, 0)
        Check(only and only ~= short and #db.plans == n and not NS.PlanStands(short, mon + 2) and NS.PlanStands(only, mon + 2),
            "edit: a repeating raid with one date left, changed on its own, leaves no empty plan behind")
        Check(NS.EditPlanDay(wk, mon + 3, pg.id, { kind = "raid" }, 20, 0) == nil and NS.EditPlanFrom(wk, mon + 28, pg.id, { kind = "raid" }, 20, 0, 7) == nil,
            "edit: a date the raid isn't on changes nothing")
        for _, x in ipairs({ wk, one, later, tmp, only }) do NS.RemovePlan(x) end
        FlushTimers()
        Check(#db.plans == 2, "edit: the test's plans are gone again")
    end
    NS.ShowCalendar(pg.id, NS.DayNum(2027, 1, 15))
    Check(w.month:GetText() == "January 2027" and cells[1].day == NS.DayNum(2026, 12, 28), "another month")
    SlashCmdList.LOOTLEDGER("")
    Check(LootLedgerFrame:IsShown() and NS.TabShown("loot"), "/ll on the calendar tab goes over to the loot history")
    SlashCmdList.LOOTLEDGER("calendar")
    SlashCmdList.LOOTLEDGER("calendar")
    Check(not LootLedgerFrame:IsShown() and not cal:IsVisible(), "/ll calendar on the calendar tab closes the window")
    NS.ShowHistory("loot")
    Check(NS.TabShown("loot"), "opened again, the window is on the loot history")
    LootLedgerFrame:Hide()

    -- phases
    local t1 = At(2026, 11, 20, 20)
    NOW = t1
    local r1 = NS.NewRun({ group = pg.id, inst = "Molten Core", kind = "raid" })
    r1.bosses[1] = { name = "Lucifron", t = t1 }
    r1.roster = { ["Ann One"] = "MAGE", ["Bea Two"] = "PRIEST", ["Dee Pug"] = "HUNTER" }
    r1.loot = {
        { item = 16800, name = "Arcanist Boots", q = 4, to = "Ann One", cls = "MAGE", src = "boss", boss = 1, t = t1, how = "need", roll = 88 },
        { item = 16805, name = "Felheart Gloves", q = 4, to = "Dee Pug", cls = "HUNTER", src = "boss", boss = 1, t = t1, how = "ml" },
        { item = 7909, name = "Aquamarine", q = 2, to = "Bea Two", cls = "PRIEST", src = "trash", t = t1, how = "loot", tag = "bank" },
        { item = 2589, name = "Linen Cloth", q = 1, to = "Ann One", cls = "MAGE", src = "trash", t = t1, how = "loot" },
    }
    local function By(list)
        local by = {}
        for _, x in ipairs(list) do by[x.name] = x end
        return by
    end
    local people, sessions = NS.PhaseSummary(pg, 1)
    local by = By(people)
    Check(sessions == 1 and #people == 4 and people[1].name == "Ann One" and people[2].name == "Dee Pug" and people[3].name == "Bea Two"
        and people[4].name == "Cy Three", "summary: every member, plus whoever else got something, most kept first")
    Check(by["Ann One"].kept == 1 and by["Ann One"].q[4] == 1 and #by["Ann One"].loot == 1 and by["Bea Two"].kept == 0 and by["Bea Two"].bank == 1
        and by["Cy Three"].kept == 0, "summary: kept counts leave out held loot and what the quality setting hides")
    Check(by["Ann One"].runs == 1 and by["Cy Three"].runs == 0 and by["Ann One"].member and not by["Dee Pug"].member,
        "summary: sessions attended, and who isn't a member")
    Check(#NS.Phases(pg) == 1 and NS.PhaseSpan(pg, 1) == "everything so far" and not NS.UndoPhase(pg), "a group starts with one phase")
    NOW = t1 + 7 * 86400
    local ph = NS.StartPhase(pg)
    Check(#NS.Phases(pg) == 2 and ph.name == "Phase 2" and ph.t == NOW and #NS.PhaseRuns(pg, 1) == 1 and #NS.PhaseRuns(pg, 2) == 0
        and #NS.PhaseRuns(pg) == 1, "a new phase starts now: earlier sessions stay in the old one")
    Check(NS.PhaseSpan(pg, 1):find("up to", 1, true) and NS.PhaseSpan(pg, 2):find("since", 1, true), "phases say what they cover")
    NOW = NOW + 3600
    local r2 = NS.NewRun({ group = pg.id, inst = "Molten Core", kind = "raid" })
    r2.roster = { ["Ann One"] = "MAGE", ["Cy Three"] = "ROGUE" }
    r2.loot = { { item = 16821, name = "Nightslayer Chestpiece", q = 4, to = "Cy Three", cls = "ROGUE", src = "trash", t = NOW, how = "greed", roll = 12 } }
    people = NS.PhaseSummary(pg, 2)
    by = By(people)
    Check(#people == 3 and people[1].name == "Cy Three" and by["Ann One"].kept == 0 and by["Ann One"].runs == 1 and not by["Dee Pug"],
        "summary: a new phase counts from zero")
    people, sessions = NS.PhaseSummary(pg, nil)
    by = By(people)
    Check(sessions == 2 and #people == 4 and by["Ann One"].kept == 1 and by["Cy Three"].kept == 1 and by["Ann One"].runs == 2,
        "summary: all phases together")

    -- main spec and off spec
    ;(function()
        local keepTypes, keepCount = db.rollTypes, db.countOffSpec
        db.rollTypes, db.countOffSpec = nil, nil
        local types = NS.RollTypes()
        Check(#types == 2 and types[1].off == false and types[2].off == true, "spec: the roll types start as main spec on 100 and off spec on 99")
        db.rollTypes = { { max = 100, label = "Main spec" }, { max = 99, label = "Off spec" }, { max = 98, label = "Off-Spec" },
            { max = 97, label = "Transmog" } }
        types = NS.RollTypes()
        Check(types[1].off == false and types[2].off == true and types[3].off == true and types[4].off == false,
            "spec: a roll type saved before this is off spec when that is its name")
        Check(NS.SetRollTypeOff(4, true) and NS.RollTypes()[4].off == true and NS.SetRollTypeOff(3, false) and NS.RollTypeRows()[3].off == false
            and not NS.SetRollTypeOff(9, true), "spec: and each can be set to either")
        local function E(fields)
            fields.item, fields.q, fields.to, fields.src, fields.t = 16822, 4, "Cy Three", "trash", NOW
            return fields
        end
        local ms, os, old = E({ how = "roll", pick = "Main spec", roll = 90 }), E({ how = "roll", pick = "Off spec", roll = 50 }), E({ how = "roll", pick = "os" })
        local tm, gone, need = E({ how = "roll", pick = "Transmog" }), E({ how = "roll", pick = "No Such Type" }), E({ how = "need", roll = 70 })
        local gl, glOld, glMain = E({ how = "gargul", os = true }), E({ how = "gargul", note = "off spec, soft reserved" }), E({ how = "gargul", note = "soft reserved" })
        Check(not NS.IsOffSpec(ms) and NS.IsOffSpec(os) and NS.IsOffSpec(old) and NS.IsOffSpec(tm) and not NS.IsOffSpec(gone),
            "spec: a drop won on a loot master's roll is what its roll type is")
        Check(NS.IsOffSpec(gl) and NS.IsOffSpec(glOld) and not NS.IsOffSpec(glMain) and not NS.IsOffSpec(need),
            "spec: Gargul's awards say it themselves; the game's own rolls are main spec")
        NS.SetOffSpec(need, true)
        Check(need.spec == "os" and NS.IsOffSpec(need), "spec: a drop can be marked as off spec by hand")
        NS.SetOffSpec(need, false)
        Check(need.spec == nil and not NS.IsOffSpec(need), "spec: and back, which leaves no mark")
        NS.SetOffSpec(os, false)
        Check(os.spec == "ms" and not NS.IsOffSpec(os), "spec: one won on an off spec roll can be marked as main spec")
        NS.SetOffSpec(os, true)
        Check(os.spec == nil and NS.IsOffSpec(os), "spec: and back")

        -- counted or not
        local n = #r2.loot
        r2.loot[n + 1], r2.loot[n + 2] = os, ms
        local cy = By((NS.PhaseSummary(pg, 2)))["Cy Three"]
        Check(NS.CountsOffSpec() and cy.kept == 3 and cy.all == 3 and cy.ms == 2 and cy.os == 1 and cy.q[4] == 3 and #cy.loot == 3,
            "spec: off spec loot counts as loot until it is set not to, and is counted apart as well")
        NS.SetCountsOffSpec(false)
        cy = By((NS.PhaseSummary(pg, 2)))["Cy Three"]
        Check(not NS.CountsOffSpec() and db.countOffSpec == false and cy.kept == 2 and cy.all == 3 and cy.ms == 2 and cy.os == 1 and cy.q[4] == 2 and cy.own == 2
            and #cy.loot == 3, "spec: set not to count, it is out of the loot count and still listed")
        NS.SetOffSpec(r2.loot[1], true)
        cy = By((NS.PhaseSummary(pg, 2)))["Cy Three"]
        Check(cy.kept == 1 and cy.ms == 1 and cy.os == 2, "spec: a drop marked by hand follows")
        NS.SetOffSpec(r2.loot[1], false)
        Check(NS.Counts(ms) and not NS.Counts(os), "spec: (which drops count)")
        NS.SetCountsOffSpec(true)
        Check(db.countOffSpec == nil and NS.Counts(os), "spec: counting it again is how it began")
        r2.loot[n + 1], r2.loot[n + 2] = nil, nil
        db.rollTypes, db.countOffSpec = keepTypes, keepCount
        FlushTimers()
    end)()

    -- the summary in the window
    NS.ShowHistory("loot")
    NS.SetViewGroup(pg.id)
    FlushTimers()
    local _, hsel, _, hruns, hgrid, _, pane = NS.HistoryState()
    Check(hruns[1].summary and hsel == hruns[1] and #hruns == 4 and pane:IsShown() and not hgrid:IsShown(),
        "window: the raid group opens on its summary")
    -- the next raid from the calendar is the second line of the list
    local nextRow = hruns[2]
    Check(nextRow.planned and nextRow.draft and nextRow.inst == "Molten Core" and nextRow.start == NS.NextRaid(pg.id).t and hruns[3] == r2
        and runList.rows[2].line:find("next", 1, true) and runList.rows[2].line:find("Molten Core", 1, true),
        "window: the group's next planned raid is listed under the summary")
    TIP = {}
    runList.rows[2]:GetScript("OnEnter")(runList.rows[2])
    Check(table.concat(TIP, " | "):find("Planned in the calendar, every week", 1, true) and table.concat(TIP, " | "):find("In 12 days", 1, true),
        "window: its tooltip says when and how often (" .. table.concat(TIP, " | ") .. ")")
    TIP = nil
    LootLedgerDB.view = "list"
    runList.rows[2]:Click("LeftButton")
    FlushTimers()
    _, hsel, _, hruns, hgrid, _, pane = NS.HistoryState()
    Check(hsel == nextRow and hgrid:IsShown() and not pane:IsShown() and #hgrid.people == 3 and hgrid.people[1].name == "Ann One"
        and #hgrid.cols == 1, "window: picked, it shows the group's members as the roster, whatever the view")
    runList.rows[2]:Click("RightButton")
    Check(FindMenu():IsShown() and #FindMenu().data == 1, "window: right-click offers the calendar")
    FindMenu().onPick("open")
    Check(NS.TabShown("calendar") and select(5, NS.CalendarState()).title:GetText():find("09 December", 1, true)
        and select(4, NS.CalendarState()).group == pg.id, "window: and opens it on that day for that group")
    NS.ShowHistory("loot")
    local late = NOW
    NOW = At(2026, 12, 9, 21)
    NS.RefreshHistory()
    Check(nextRow.occ.now and runList.rows[2].line:find("now", 1, true), "window: once it has started the line says now")
    NOW = late
    -- from the calendar to a planned raid's page
    do
        local d1 = NS.DayOf(t1)
        local was = NS.AddPlan(pg.id, { kind = "raid", inst = "Molten Core" }, d1, 20, 0, 0)
        local gone = NS.AddPlan(pg.id, { kind = "raid", note = "called off" }, d1 - 7, 20, 0, 0)
        FlushTimers()
        Check(NS.PlanSession(NS.DayPlans(d1)[1]) == r1 and NS.PlanSession(NS.DayPlans(d1 - 7)[1]) == nil
            and NS.PlanSession(NS.DayPlans(wed)[1]) == nil, "open: a planned raid finds the session recorded that evening")
        local function Line(day)
            NS.ShowCalendar(pg.id, day)
            local _, cc = NS.CalendarState()
            for _, c in ipairs(cc) do
                if c.day == day then return c.lines[1] end
            end
        end
        -- right-click a raid in a day, then the form's button
        local function Open(day)
            Line(day):Click("RightButton")
            w.open:Click("LeftButton")
            FlushTimers()
        end
        Open(d1)
        _, hsel, _, hruns = NS.HistoryState()
        Check(NS.TabShown("loot") and hsel == r1 and #hruns == 4, "open: clicking a raid that was run opens its session")
        Open(d1 - 7)
        _, hsel, _, hruns, hgrid = NS.HistoryState()
        Check(NS.TabShown("loot") and hsel.planned and hsel.past and hsel.occ.plan == gone and hruns[3] == hsel and #hruns == 5 and hruns[2] == nextRow
            and runList.rows[3].line:find("missed", 1, true) and hgrid:IsShown() and #hgrid.people == 3,
            "open: one nothing was recorded for gets a line of its own, with the members")
        TIP = {}
        runList.rows[3]:GetScript("OnEnter")(runList.rows[3])
        Check(table.concat(TIP, " | "):find("Nothing was recorded", 1, true), "open: and its tooltip says so")
        TIP = nil
        Open(wed + 3)
        _, hsel, _, hruns, hgrid = NS.HistoryState()
        Check(hsel.planned and not hsel.past and not hsel.isNext and hsel.occ.plan == once and #hruns == 5 and hruns[3] == hsel
            and runList.rows[3].line:find("planned", 1, true) and runList.rows[2].line:find("next", 1, true)
            and #hgrid.people == 3, "open: a later raid opens on its own line under the next one, with the members to invite")
        Open(wed)
        _, hsel, _, hruns = NS.HistoryState()
        Check(hsel == nextRow and #hruns == 4, "open: the next raid opens on the line the group has anyway")
        Open(wed + 3)
        LootLedgerFrame:Hide()
        NS.ShowHistory("loot")
        NS.SetViewGroup(pg.id) -- opened afresh the window shows the group being played in
        FlushTimers()
        _, hsel, _, hruns = NS.HistoryState()
        Check(#hruns == 4 and hsel == hruns[1] and hruns[2] == nextRow, "open: closing the window takes that extra line away again")
        NS.RemovePlan(was)
        NS.RemovePlan(gone)
        FlushTimers()
    end
    db.gridSort = "most" -- these were written for most loot kept first
    runList.rows[1]:Click("LeftButton")
    FlushTimers()
    _, hsel, _, hruns, hgrid, _, pane = NS.HistoryState()
    local data = pane.list.data
    Check(#data == 3 and data[1].p.name == "Cy Three" and pane.count:GetText() == "1 session, 1 loot",
        "window: the members with the newest phase's totals")
    Check(pane.next:GetText():find("Next:", 1, true) and pane.next:GetText():find("Molten Core", 1, true)
        and pane.phaseDD.text:GetText():find("Phase 2", 1, true), "window: the next planned raid and the phase are named")
    pane.list.rows[1]:Click("LeftButton")
    data = pane.list.data
    Check(#data == 4 and data[2].e and data[2].e.to == "Cy Three" and data[2].run == r2, "window: clicking a player lists their drops")
    TIP = {}
    pane.list.rows[2]:GetScript("OnEnter")(pane.list.rows[2])
    pane.list.rows[1]:GetScript("OnEnter")(pane.list.rows[1])
    TIP = nil
    pane.list.rows[2]:Click("RightButton")
    Check(FindMenu():IsShown(), "window: right-click on a listed drop opens its menu")
    NS.UI.CloseMenu()
    pane.list.rows[1]:Click("LeftButton")
    Check(#pane.list.data == 3, "window: clicking again folds them away")
    pane.expand:Click("LeftButton")
    Check(#pane.list.data == 6 and pane.list.data[4].none and pane.expand:GetText() == "Collapse all",
        "window: expand all, with a line for players who got nothing")
    pane.expand:Click("LeftButton")
    Check(#pane.list.data == 3 and pane.expand:GetText() == "Expand all", "window: collapse all")
    pane.phaseDD:Click("LeftButton")
    Check(#FindMenu().data == 3, "window: the phase dropdown lists both phases and all of them")
    FindMenu().onPick(1)
    Check(#pane.list.data == 4 and pane.list.data[1].p.name == "Ann One" and pane.count:GetText() == "1 session, 2 loot",
        "window: an older phase can be looked at")
    pane.phaseDD:Click("LeftButton")
    FindMenu().onPick(0)
    Check(#pane.list.data == 4 and pane.count:GetText() == "2 sessions, 3 loot", "window: or all phases together")
    -- what was sent to be disenchanted: a line of its own under the players
    ;(function()
        local dust = { item = 16830, name = "Dusted Thing", q = 4, to = "Ann One", cls = "MAGE", src = "trash", t = NOW, how = "ml", tag = "de" }
        local lone = { item = 16831, name = "Stranger's Dust", q = 4, to = "Zed Nobody", cls = "PRIEST", src = "trash", t = NOW, how = "ml", tag = "de" }
        -- and what came out of them: no weapon or armour
        MATS[16832] = true
        local shard = { item = 16832, name = "Test Shard", q = 3, n = 3, to = "Ann One", cls = "MAGE", src = "trash", t = NOW, how = "ml", tag = "de" }
        local n = #r2.loot
        r2.loot[n + 1], r2.loot[n + 2], r2.loot[n + 3] = dust, lone, shard
        local people, _, _, sent = NS.PhaseSummary(pg, nil)
        local ann, zed
        for _, p in ipairs(people) do
            if p.name == "Ann One" then ann = p elseif p.name == "Zed Nobody" then zed = p end
        end
        local mine = 0
        for _, x in ipairs(ann.loot) do
            if x.e == dust then mine = mine + 1 end
        end
        Check(sent.sent and sent.de == 2 and #sent.loot == 3 and ann.de == 0 and mine == 0 and zed == nil,
            "de: disenchanted drops are in nobody's row, and holding one alone doesn't list a player")
        Check(sent.mats == 3 and shard.gear == false and dust.gear == nil and NS.IsGear(dust) and not NS.IsGear(shard)
            and NS.IsGear({ name = "No ID" }), "de: gear is counted by the piece, what is no weapon or armour by how many, as materials")
        pane:Refresh()
        local data = pane.list.data
        local last = data[#data]
        local row = pane.list.rows[#data]
        Check(#data == 5 and last.sent and last.sent.de == 2, "de: the summary ends with a Disenchanted line (" .. #data .. ")")
        Check(row.text:GetText():find("Disenchanted", 1, true) and row.de:GetText() == "2" and row.kept:GetText() == "" and row.divider:IsShown()
            and pane.count:GetText() == "2 sessions, 3 loot", "de: with its count under Disenchanted, and not counted as loot")
        Check(row.note:GetText() == "|cffbbbbbb3 materials|r", "de: and how many materials next to it (" .. tostring(row.note:GetText()) .. ")")
        Check(pane.heads.de:GetScript("OnClick") == nil and db.summarySort ~= "de", "de: its heading is no order for the players")
        TIP = {}
        row:GetScript("OnEnter")(row)
        Check(TIP[1] and TIP[1]:find("Disenchanted", 1, true) and table.concat(TIP, " | "):find("2 gear, 3 materials", 1, true), "de: the line has a tooltip")
        TIP = nil
        row:Click("LeftButton")
        data = pane.list.data
        local line = pane.list.rows[#data]
        Check(#data == 10 and data[6].part == "Gear" and data[6].n == 2 and data[7].e and data[8].e and (data[7].e == dust or data[8].e == dust)
            and data[9].part == "Materials" and data[9].n == 3 and data[10].mat and data[10].mat.e == shard and data[10].mat.n == 3,
            "de: clicking it lists the gear, then the materials, each under a heading (" .. #data .. ")")
        Check(pane.list.rows[6].text:GetText() == "|cffffd100-|r  |cffffd100Gear|r  |cffbbbbbb2|r" and pane.list.rows[9].text:GetText() == "|cffffd100-|r  |cffffd100Materials|r  |cffbbbbbb3|r"
            and pane.list.rows[9].note:GetText() == "" and not pane.list.rows[10].tint:IsShown(),
            "de: the headings say how many (" .. tostring(pane.list.rows[9].text:GetText()) .. ")")
        -- a heading folds what is under it
        pane.list.rows[6]:Click("LeftButton")
        data = pane.list.data
        Check(#data == 8 and data[6].part == "Gear" and data[6].shut and data[7].part == "Materials" and data[8].mat
            and pane.list.rows[6].text:GetText() == "|cffffd100+|r  |cffffd100Gear|r  |cffbbbbbb2|r",
            "fold: clicking the Gear heading folds the gear under it, the count stays (" .. #data .. ")")
        TIP = {}
        pane.list.rows[6]:GetScript("OnEnter")(pane.list.rows[6])
        Check(TIP[1] and TIP[1]:find("Gear", 1, true) and table.concat(TIP, " | "):find("Click to list them.", 1, true), "fold: the heading has a tooltip (" .. table.concat(TIP, " | ") .. ")")
        TIP = nil
        pane.list.rows[7]:Click("LeftButton")
        data = pane.list.data
        Check(#data == 7 and data[7].part == "Materials" and data[7].shut and data[7].n == 3
            and pane.list.rows[7].text:GetText() == "|cffffd100+|r  |cffffd100Materials|r  |cffbbbbbb3|r",
            "fold: the Materials heading the same (" .. #data .. ")")
        pane.expand:Click("LeftButton")
        pane.expand:Click("LeftButton")
        pane.list.rows[5]:Click("LeftButton")
        Check(#pane.list.data == 7 and pane.list.data[6].shut and pane.list.data[7].shut, "fold: they stay folded through Expand all and Collapse all (" .. #pane.list.data .. ")")
        pane.list.rows[7]:Click("LeftButton")
        pane.list.rows[6]:Click("LeftButton")
        data = pane.list.data
        Check(#data == 10 and data[7].e and data[9].part == "Materials" and not data[9].shut and data[10].mat, "fold: clicking again lists them (" .. #data .. ")")
        Check(line.text:GetText():find("16832", 1, true) and line.text:GetText():find(" x3", 1, true) and line.text:GetText():find("+|r", 1, true)
            and line.from:GetText():find("1 drop, ", 1, true) and not line.from:GetText():find(" to ", 1, true)
            and line.note:GetText():find("Ann One", 1, true) and line.note:GetText():find(NS.ClassColor("MAGE"), 1, true),
            "mats: a material is one line with its total, its drops and who holds it (" .. tostring(line.text:GetText()) .. " / " .. tostring(line.from:GetText()) .. ")")
        -- the same material again on another day for somebody else, and another material
        MATS[16833] = true
        local again = { item = 16832, name = "Test Shard", q = 3, n = 2, to = "Zed Nobody", cls = "PRIEST", src = "trash", t = NOW - 2 * 86400, how = "ml", tag = "de" }
        local essence = { item = 16833, name = "Test Essence", q = 2, to = "Ann One", cls = "MAGE", src = "trash", t = NOW, how = "ml", tag = "de" }
        r2.loot[n + 4], r2.loot[n + 5] = again, essence
        pane:Refresh()
        data = pane.list.data
        Check(#data == 11 and data[9].part == "Materials" and data[9].n == 6 and data[10].mat.id == 16832 and data[10].mat.n == 5
            and #data[10].mat.drops == 2 and data[11].mat.id == 16833 and data[11].mat.n == 1,
            "mats: like materials are folded into one line whatever the day, the most of first (" .. #data .. ")")
        Check(pane.list.rows[10].text:GetText():find(" x5", 1, true) and pane.list.rows[10].from:GetText():find("2 drops, ", 1, true)
            and pane.list.rows[10].from:GetText():find(" to ", 1, true) and pane.list.rows[10].note:GetText() == "|cffbbbbbb2 players|r"
            and pane.list.rows[11].text:GetText():find(" x1", 1, true),
            "mats: with the total, the days and how many hold them (" .. tostring(pane.list.rows[10].from:GetText()) .. ")")
        TIP = {}
        pane.list.rows[10]:GetScript("OnEnter")(pane.list.rows[10])
        Check(table.concat(TIP, " | "):find("Click to list the drops.", 1, true), "mats: the line has a tooltip (" .. table.concat(TIP, " | ") .. ")")
        TIP = nil
        pane.list.rows[10]:Click("LeftButton")
        data = pane.list.data
        Check(#data == 13 and data[11].e == shard and data[11].sub and data[12].e == again and data[13].mat.id == 16833
            and pane.list.rows[10].text:GetText():find("-|r", 1, true),
            "mats: clicking it lists its drops under it, newest first (" .. #data .. ")")
        Check(pane.list.rows[12].note:GetText():find("|r  Master loot", 1, true) and pane.list.rows[12].note:GetText():find("Zed Nobody", 1, true),
            "de: each drop with who it was handed to (" .. tostring(pane.list.rows[12].note:GetText()) .. ")")
        do
            local wasShift, wasInsert, linked = IsShiftKeyDown, ChatEdit_InsertLink, nil
            IsShiftKeyDown = function() return true end
            ChatEdit_InsertLink = function(text) linked = text end
            pane.list.rows[10]:Click("LeftButton")
            IsShiftKeyDown, ChatEdit_InsertLink = wasShift, wasInsert
            Check(#pane.list.data == 13 and type(linked) == "string" and linked:find("16832", 1, true), "mats: Shift-click links the material and leaves it open (" .. tostring(linked) .. ")")
        end
        pane.expand:Click("LeftButton")
        pane.expand:Click("LeftButton")
        pane.list.rows[5]:Click("LeftButton")
        Check(#pane.list.data == 13, "mats: an open material stays open through Collapse all and back (" .. #pane.list.data .. ")")
        pane.list.rows[10]:Click("LeftButton")
        Check(#pane.list.data == 11, "mats: clicking it again folds its drops away")
        r2.loot[n + 4], r2.loot[n + 5] = nil, nil
        MATS[16833] = nil
        pane:Refresh()
        Check(#pane.list.data == 10 and pane.list.data[10].mat.n == 3, "mats: the totals follow the drops there are")
        pane.list.rows[5]:Click("LeftButton")
        Check(#pane.list.data == 5, "de: and again folds them away")
        pane.expand:Click("LeftButton")
        Check(pane.list.data[#pane.list.data].mat ~= nil and pane.expand:GetText() == "Collapse all", "de: Expand all opens it too, the materials still folded")
        pane.expand:Click("LeftButton")
        Check(#pane.list.data == 5 and pane.expand:GetText() == "Expand all", "de: and Collapse all closes it")
        r2.loot[n + 1], r2.loot[n + 2], r2.loot[n + 3] = shard, nil, nil
        pane:Refresh()
        data = pane.list.data
        Check(#data == 5 and data[5].sent and pane.list.rows[5].de:GetText() == "|cff555555-|r" and pane.list.rows[5].note:GetText():find("3 materials", 1, true),
            "de: materials alone still have the line")
        pane.list.rows[5]:Click("LeftButton")
        Check(#pane.list.data == 7 and pane.list.data[6].part == "Materials" and pane.list.data[7].mat and pane.list.data[7].mat.e == shard, "de: with no Gear heading over nothing")
        pane.list.rows[5]:Click("LeftButton")
        r2.loot[n + 1] = nil
        pane:Refresh()
        Check(#pane.list.data == 4 and not pane.list.data[4].sent, "de: nothing disenchanted, no such line")
        -- an off spec drop has a faint wash behind it in a player's list
        local who, drop
        for _, p in ipairs((NS.PhaseSummary(pg, nil))) do
            if not drop and #p.loot > 0 then who, drop = p.name, p.loot[1].e end
        end
        local was = NS.IsOffSpec(drop)
        local function Open()
            for i, it in ipairs(pane.list.data) do
                if it.p and it.p.name == who then pane.list.rows[i]:Click("LeftButton") return end
            end
        end
        local function Tints()
            local own, others = false, 0
            for i, it in ipairs(pane.list.data) do
                local shown = pane.list.rows[i].tint:IsShown()
                if it.e == drop then own = shown elseif shown then others = others + 1 end
            end
            return own, others
        end
        NS.SetOffSpec(drop, true)
        pane:Refresh()
        Open()
        local own, others = Tints()
        Check(own and others == 0, "spec: an off spec drop is tinted in the player's list, nothing else is (" .. others .. ")")
        NS.SetOffSpec(drop, false)
        pane:Refresh()
        own, others = Tints()
        Check(not own and others == 0, "spec: a main spec drop isn't")
        NS.SetOffSpec(drop, was)
        Open()
        Check(#pane.list.data == 4, "spec: the list folds away again")
    end)()
    -- a player taken off the member list keeps their line while there is something to show
    ;(function()
        local function Row(name)
            for i, it in ipairs(pane.list.data) do
                if it.p and it.p.name == name then return it.p, pane.list.rows[i] end
            end
        end
        local n = #pane.list.data
        local had = r2.roster
        r2.roster = r2.roster or {}
        NS.AddMember(pg, "Old Timer", "WARRIOR")
        NS.AddMember(pg, "Never Came", "MAGE")
        r2.roster["Old Timer"] = "WARRIOR"
        pane:Refresh()
        local p, row = Row("Old Timer")
        Check(#pane.list.data == n + 2 and p and p.member and p.runs == 1 and not row.text:GetText():find("removed", 1, true), "former: a member is listed as one")
        NS.RemoveMember(pg, "Old Timer")
        NS.RemoveMember(pg, "Never Came")
        NS.RemoveMember(pg, "Nobody At All")
        pane:Refresh()
        p, row = Row("Old Timer")
        Check(pg.members["Old Timer"] == nil and pg.former["Old Timer"] == "WARRIOR" and pg.former["Nobody At All"] == nil
            and p and p.former and not p.member and p.runs == 1 and p.cls == "WARRIOR",
            "former: taken off the list, a player who was at a session is still in the summary")
        Check(row and row.text:GetText():find("|cffc79c6eOld Timer|r  |cff888888removed|r", 1, true) ~= nil or (row and row.text:GetText():find("Old Timer|r  |cff888888removed|r", 1, true) ~= nil),
            "former: in their class colour, with removed next to the name (" .. tostring(row and row.text:GetText()) .. ")")
        TIP = {}
        row:GetScript("OnEnter")(row)
        Check(table.concat(TIP, " | "):find("Removed from this group's member list", 1, true), "former: the tooltip says so")
        TIP = nil
        Check(#pane.list.data == n + 1 and not Row("Never Came") and pg.former["Never Came"] == "MAGE", "former: one with no session and no loot isn't listed")
        local drop = { item = 16840, name = "Timer's Blade", q = 4, to = "Old Timer", cls = "WARRIOR", src = "trash", t = NOW, how = "need" }
        r2.loot[#r2.loot + 1] = drop
        pane:Refresh()
        p = Row("Old Timer")
        Check(p.kept == 1 and #p.loot == 1 and p.loot[1].e == drop, "former: and their loot still counts")
        r2.roster["Old Timer"] = nil
        pane:Refresh()
        p = Row("Old Timer")
        Check(p and p.former and p.runs == 0 and p.kept == 1, "former: loot alone keeps them listed too")
        NS.AddMember(pg, "Old Timer")
        pane:Refresh()
        p, row = Row("Old Timer")
        Check(pg.former["Old Timer"] == nil and pg.members["Old Timer"] == "WARRIOR" and p.member and not p.former and p.kept == 1
            and not row.text:GetText():find("removed", 1, true), "former: added again, they are a member with the same history and class")
        r2.loot[#r2.loot] = nil
        NS.RemoveMember(pg, "Old Timer")
        pg.former = nil
        r2.roster = had
        pane:Refresh()
        FlushTimers()
        Check(#pane.list.data == n and not Row("Old Timer"), "former: nothing left of them, no line")
    end)()
    -- off spec loot: a column of its own, and counted as loot or not
    ;(function()
        local keepCount, keepSort, keepGrid = db.countOffSpec, db.summarySort, db.gridSort
        db.countOffSpec = nil
        local extra = { item = 16823, name = "Off Spec Thing", q = 4, to = "Cy Three", cls = "ROGUE", src = "trash", t = NOW, how = "need", roll = 40, spec = "os" }
        r2.loot[#r2.loot + 1] = extra
        local function Cy()
            for i, d in ipairs(pane.list.data) do
                if d.p and d.p.name == "Cy Three" then return d.p, i end
            end
        end
        pane:Refresh()
        local cy, at = Cy()
        local row = pane.list.rows[at]
        Check(pane.countOS:GetChecked() and pane.heads.kept.label == "Loot" and pane.heads.ms.label == "Main spec" and pane.heads.os.label == "Off spec"
            and pane.count:GetText() == "2 sessions, 4 loot" and cy.kept == 2 and cy.ms == 1 and cy.os == 1,
            "spec: the summary has a Main spec and an Off spec column, and Loot is both to begin with")
        Check(row.kept:GetText():find("2", 1, true) and row.ms:GetText() == "1" and row.os:GetText():find("1", 1, true),
            "spec: a player's line has the three numbers")
        NS.SetCountsOffSpec(false)
        pane:Refresh()
        cy, at = Cy()
        row = pane.list.rows[at]
        Check(not pane.countOS:GetChecked() and pane.heads.kept.label == "Loot" and cy.kept == 1 and cy.ms == 1 and cy.os == 1
            and row.kept:GetText():find("1", 1, true) and row.ms:GetText() == "1" and row.os:GetText():find("1", 1, true)
            and pane.count:GetText() == "2 sessions, 3 loot, 1 off spec not counted",
            "spec: Count off spec unticked, Loot is the main spec loot and both columns stay (" .. tostring(pane.count:GetText()) .. ")")
        pane.heads.ms:Click("LeftButton")
        Check(db.summarySort == "ms" and pane.heads.ms.text:GetText():find(" v", 1, true), "spec: the Main spec heading sorts by it")
        pane.heads.os:Click("LeftButton")
        cy, at = Cy()
        Check(db.summarySort == "os" and at == 1 and pane.heads.os.text:GetText():find(" v", 1, true), "spec: the Off spec heading sorts by it")
        pane.list.rows[1]:Click("LeftButton")
        local line
        for i, d in ipairs(pane.list.data) do
            if d.e == extra then line = pane.list.rows[i] end
        end
        Check(line and line.note:GetText():find("off spec", 1, true), "spec: a listed drop says when it is off spec")
        TIP = {}
        pane.list.rows[1]:GetScript("OnEnter")(pane.list.rows[1])
        TIP = nil
        pane.list.rows[1]:Click("LeftButton")
        NS.UI.CloseMenu()
        NS.EntryMenu(r2, extra)
        local m = FindMenu()
        Check(m.data[3].value == "spec" and m.data[3].label == "Mark as main spec", "spec: an off spec drop's menu offers main spec")
        local pick = m.onPick
        NS.UI.CloseMenu()
        pick("spec")
        Check(extra.spec == nil and not NS.IsOffSpec(extra), "spec: picking it marks the drop")
        for i = #r2.loot, 1, -1 do
            if r2.loot[i] == extra then table.remove(r2.loot, i) end
        end
        db.countOffSpec, db.summarySort, db.gridSort = keepCount, keepSort, keepGrid
        FlushTimers()
        pane:Refresh()
    end)()
    pane.newPhase:GetScript("OnEnter")(pane.newPhase)
    NOW = NOW + 600
    pane.newPhase:Click("LeftButton")
    Check(#FindMenu().data == 2, "window: New phase offers to start one or undo the newest")
    FindMenu().onPick("start")
    FlushTimers()
    Check(#NS.Phases(pg) == 3 and #pane.list.data == 3 and pane.list.data[1].p.kept == 0 and pane.phaseDD.text:GetText():find("Phase 3", 1, true),
        "window: a new phase starts from zero and is the one shown")
    pane.newPhase:Click("LeftButton")
    FindMenu().onPick("undo")
    FlushTimers()
    Check(#NS.Phases(pg) == 2 and pane.list.data[1].p.name == "Cy Three", "window: undoing it puts the totals back")
    LootLedgerDB.view = "grid"
    runList.rows[3]:Click("LeftButton")
    FlushTimers()
    _, hsel, _, hruns, hgrid, _, pane = NS.HistoryState()
    Check(hsel == r2 and hgrid:IsShown() and not pane:IsShown(), "window: a session below the summary still opens as the grid")
    -- other raid groups counted along: the same players, the same dates
    do
        local ten = NS.NewGroup("Ten")
        local early = NS.NewRun({ group = ten.id, inst = "Zul'Gurub", kind = "raid" })
        early.start = t1 + 3600 -- in the first phase
        early.loot = { { item = 19900, name = "Zulian Stone Axe", q = 4, to = "Ann One", cls = "MAGE", src = "trash", t = early.start, how = "need" } }
        local late = NS.NewRun({ group = ten.id, inst = "Zul'Gurub", kind = "raid" })
        late.loot = {
            { item = 19901, name = "Zulian Slicer", q = 4, to = "Cy Three", cls = "ROGUE", src = "trash", t = late.start, how = "need" },
            { item = 19902, name = "Zulian Scepter", q = 4, to = "Zed Elsewhere", cls = "PRIEST", src = "trash", t = late.start, how = "need" },
            { item = 19903, name = "Zulian Headdress", q = 4, to = "Ann One", cls = "MAGE", src = "trash", t = late.start, how = "ml", tag = "de" },
        }
        NS.SetAlso(pg, pg.id, true)
        NS.SetAlso(pg, NS.PICKUP, true)
        Check(#NS.AlsoGroups(pg) == 0, "combine: only other raid groups can be counted along")
        local alone = By((NS.PhaseSummary(pg, 2)))
        NS.SetAlso(pg, ten.id, true)
        local list, n, others, sent = NS.PhaseSummary(pg, 2)
        local both = By(list)
        Check(#others == 1 and others[1] == ten and n == 1 and #list == 3 and not both["Zed Elsewhere"],
            "combine: the other group adds to the players listed, nobody new")
        Check(alone["Cy Three"].kept == 1 and both["Cy Three"].kept == 2 and both["Cy Three"].own == 1 and both["Cy Three"].from[ten.id] == 1
            and #both["Cy Three"].loot == 2 and both["Ann One"].kept == 0 and both["Ann One"].de == 0,
            "combine: kept is the total, split into this group and the other")
        Check(sent.de == 1 and #sent.loot == 1 and sent.loot[1].e.item == 19903 and sent.loot[1].group == ten and #both["Ann One"].loot == 0,
            "combine: what a listed player was handed to disenchant there is with the disenchanted drops, not theirs")
        both = By((NS.PhaseSummary(pg, 1)))
        Check(both["Ann One"].kept == 2 and both["Ann One"].from[ten.id] == 1 and both["Cy Three"].kept == 0,
            "combine: the other group's sessions count in the phase their date falls in")
        runList.rows[1]:Click("LeftButton")
        FlushTimers()
        Check(pane:IsVisible() and pane.combine:GetText() == "Combined: +1" and pane.count:GetText():find("other groups counted", 1, true),
            "window: the summary says other groups are counted")
        Check(pane.list.data[1].p.name == "Cy Three" and pane.list.rows[1].note:GetText():find("Ten", 1, true)
            and pane.list.rows[1].note:GetText():find("Planners", 1, true), "window: each player's total is split by group")
        TIP = {}
        pane.list.rows[1]:GetScript("OnEnter")(pane.list.rows[1])
        Check(table.concat(TIP, " | "):find("Ten = 1 loot", 1, true) and table.concat(TIP, " | "):find("Planners = 1 loot", 1, true),
            "window: the tooltip has the split too")
        TIP = nil
        pane.list.rows[1]:Click("LeftButton")
        local other
        for _, row in ipairs(pane.list.rows) do
            if row.item and row.item.e and row.item.group == ten then other = row end
        end
        -- three players, Cy's two drops, and the line of what was disenchanted in the other group
        Check(#pane.list.data == 6 and pane.list.data[6].sent and other and other.from:GetText():find("Ten", 1, true),
            "window: a drop from the other group is listed with that group's name")
        pane.list.rows[1]:Click("LeftButton")
        pane.combine:GetScript("OnEnter")(pane.combine)
        pane.combine:Click("LeftButton")
        local menu = FindMenu()
        Check(menu:IsShown() and menu.data[#menu.data].value == "none" and #menu.data == #NS.Groups(), "window: Combine lists the other raid groups")
        menu.onPick("none")
        FlushTimers()
        Check(#NS.AlsoGroups(pg) == 0 and pane.combine:GetText() == "Combine" and pane.list.data[1].p.kept == 1
            and pane.count:GetText() == "1 session, 1 loot", "window: Only this group puts it back")
        pane.combine:Click("LeftButton")
        FindMenu().onPick(ten.id)
        FlushTimers()
        Check(pg.also[ten.id] and pane.list.data[1].p.kept == 2, "window: picking a group counts it along")
        NS.DeleteGroup(ten.id)
        FlushTimers()
        Check(#NS.AlsoGroups(pg) == 0 and pane.list.data[1].p.kept == 1, "combine: a deleted group stops counting")
        runList.rows[3]:Click("LeftButton")
        FlushTimers()
    end

    -- roles: tank, healer, melee, ranged, per raid group
    NS.SetRaidRole(pg, "Bea Two", "heal")
    NS.SetRaidRole(pg, "Cy Three", "nonsense")
    NS.SetRaidRole(NS.Group(NS.PICKUP), "Ann One", "tank")
    Check(NS.RaidRole(pg, "Bea Two") == "heal" and NS.RaidRole(pg, "Cy Three") == nil and not NS.Group(NS.PICKUP).roles
        and NS.RaidRoleLabel("heal") == "Healer" and NS.RaidRoleRank("tank") < NS.RaidRoleRank("heal") and NS.RaidRoleRank(nil) == 5,
        "roles: one of four per player, raid groups only")
    Check(db.memberSort == "role", "editor: the member list is sorted by role and main spec until another order is picked")
    db.memberSort = "name"
    NS.ShowMembers(pg)
    FlushTimers()
    local mpage, mg, mdata = NS.MembersState()
    local mlist
    for _, f in ipairs(ALL_FRAMES()) do
        if rawget(f, "data") == mdata then mlist = f end
    end
    Check(NS.TabShown("groups") and mpage:IsVisible() and mg == pg and #mdata == 3 and mdata[1].name == "Ann One" and mdata[2].role == "heal"
        and mlist.rows[2].mark:GetText() == NS.RoleIcon("heal", 14) and mlist.rows[2].main:GetText() == "|cff555555-|r"
        and mlist.rows[2].off:GetText() == "" and mlist.rows[2].de:GetText() == "",
        "editor tab: the members with their roles")
    Check(mlist.rows[1].num:GetText() == "|cff8888881|r" and mlist.rows[2].num:GetText() == "|cff8888882|r" and mlist.rows[3].num:GetText() == "|cff8888883|r"
        and mdata[3].n == 3 and select(4, mlist.rows[1].num:GetPoint(1)) < select(4, mlist.rows[1].text:GetPoint(1)),
        "editor tab: each line has its number in front, counting the members")
    mlist.rows[1]:Click("LeftButton")
    Check(FindMenu():IsShown() and #FindMenu().data == 4 and FindMenu().data[1].value == "role:spec:arcane" and FindMenu().data[3].value == "role:spec:frost"
        and FindMenu().data[4].value == "role:+de" and FindMenu().data[4].label == "Also: Disenchanter",
        "editor: clicking a member offers their class's specs and disenchanter")
    FindMenu().onPick("role:ranged")
    -- disenchanter: held on top of the role, one per group
    local wasDe = pg.de
    FindMenu().onPick("role:+de")
    FlushTimers()
    mdata = select(3, NS.MembersState())
    Check(pg.de == "Ann One" and NS.RaidRole(pg, "Ann One") == "ranged" and mdata[1].de and NS.RaidRoleText(pg, "Ann One") == ("|cffffd100DE|r " .. NS.RoleIcon("ranged", 15))
        and mlist.rows[1].mark:GetText() == NS.RoleIcon("ranged", 14) and mlist.rows[1].de:GetText() == "|cffffd100DE|r",
        "roles: disenchanter is held along with the raid role, and DE stands left of the icons")
    Check(select(4, mlist.rows[1].num:GetPoint(1)) < select(4, mlist.rows[1].mark:GetPoint(1))
        and select(4, mlist.rows[1].mark:GetPoint(1)) < select(4, mlist.rows[1].text:GetPoint(1))
        and select(4, mlist.rows[1].text:GetPoint(1)) + 112 <= select(4, mlist.rows[1].de:GetPoint(1)),
        "roles: the role's symbol stands between the number and the name")
    Check(select(4, mlist.rows[1].de:GetPoint(1)) < select(4, mlist.rows[1].main:GetPoint(1))
        and select(4, mlist.rows[1].main:GetPoint(1)) < select(4, mlist.rows[1].off:GetPoint(1)), "roles: in the member list DE is left of Main and Offspec")
    mlist.rows[1]:Click("LeftButton")
    Check(#FindMenu().data == 5 and FindMenu().data[5].value == "role:+de" and FindMenu().data[5].label:find("take off", 1, true),
        "roles: the menu says the player is the disenchanter")
    do
        local m = FindMenu()
        local function Rule(i) return m.rows[i].rule ~= nil and m.rows[i].rule:IsShown() end
        Check(m.data[3].line and m.data[5].line and not m.data[4].line and m.data[4].value == "role:spec:" and m.data[4].label == "No spec"
            and Rule(3) and not Rule(1) and not Rule(4) and not Rule(5),
            "roles: a rule under the specs, none under the menu's last line; a role from before specs can be taken off")
    end
    NS.UI.CloseMenu()
    mlist.rows[3]:Click("LeftButton")
    FindMenu().onPick("role:+de")
    FlushTimers()
    Check(pg.de == "Cy Three" and NS.RaidRoleText(pg, "Cy Three") == "|cffffd100DE|r" and NS.RaidRoleText(pg, "Ann One") == NS.RoleIcon("ranged", 15)
        and NS.RaidRoleText(pg, "Bea Two") == NS.RoleIcon("heal", 15), "roles: a group has one disenchanter, and a player can be it without a raid role")
    mlist.rows[3]:Click("LeftButton")
    FindMenu().onPick("role:+de")
    FlushTimers()
    Check(pg.de == nil and NS.RaidRoleText(pg, "Cy Three") == "|cff555555-|r", "roles: picking it again takes it off")
    NS.SetRole("de", wasDe, nil, pg)
    FlushTimers()
    mlist.rows[3]:Click("RightButton")
    Check(#FindMenu().data >= 5, "editor: right-click has the roles as well as invite and remove")
    FindMenu().onPick("role:tank")
    FlushTimers()
    mdata = select(3, NS.MembersState())
    Check(mdata[1].name == "Ann One" and mdata[1].role == "ranged" and mdata[3].role == "tank", "editor: roles are set, the list still by name")
    local sortDD
    for _, f in ipairs(ALL_FRAMES()) do
        local t = rawget(f, "text")
        if t and rawget(f, "Refresh") and t.GetText and t:GetText() == "Name" and f:IsVisible() then sortDD = f end
    end
    Check(sortDD ~= nil, "editor: there is a sort dropdown")
    if sortDD then
        sortDD:Click("LeftButton")
        FindMenu().onPick("role")
    end
    mdata = select(3, NS.MembersState())
    Check(db.memberSort == "role" and mdata[1].name == "Cy Three" and mdata[2].name == "Bea Two" and mdata[3].name == "Ann One",
        "editor: sorted by role, tanks first, then healers, melee, ranged")
    mlist.rows[1]:Click("LeftButton")
    Check(#FindMenu().data == 5 and FindMenu().data[1].value == "role:spec:assassination" and FindMenu().data[4].value == "role:spec:",
        "editor: a player with a role and no spec is offered the specs, not roles")
    -- a second role: Cy Three tanks, and can heal
    FindMenu().onPick("role:2:heal")
    FlushTimers()
    mdata = select(3, NS.MembersState())
    local main, second = NS.RaidRoles(pg, "Cy Three")
    Check(main == "tank" and second == "heal" and NS.RaidRole(pg, "Cy Three") == "tank" and type(pg.roles["Cy Three"]) == "table"
        and NS.RaidRoleText(pg, "Cy Three") == (NS.RoleIcon("tank", 15) .. " " .. NS.RoleIcon("heal", 11)) and mdata[1].name == "Cy Three" and mlist.rows[1].mark:GetText() == NS.RoleIcon("tank", 14) and mlist.rows[1].main:GetText() == "|cff555555-|r" and mlist.rows[1].off:GetText() == NS.RoleIcon("heal", 15),
        "roles: a second role is held with the main one, and the list still sorts by the main one")
    Check(not mlist.rows[1].divider:IsShown() and mlist.rows[2].divider:IsShown() and mlist.rows[3].divider:IsShown() and mdata[2].first and mdata[3].first,
        "editor: sorted by role, a line stands between one role's players and the next")
    local roleLine
    for _, f in ipairs(ALL_FRAMES()) do
        for _, region in ipairs({ f:GetRegions() }) do
            local t = region.GetText and region:GetText()
            if type(t) == "string" and t:find("Tanks|r 1", 1, true) then roleLine = t end
        end
    end
    Check(roleLine and roleLine:find("Healers|r 1|cff888888+1|r", 1, true), "editor: second roles are counted after the main ones (" .. tostring(roleLine) .. ")")
    TIP = {}
    mlist.rows[1]:GetScript("OnEnter")(mlist.rows[1])
    local tipText = table.concat(TIP, "; ")
    Check(tipText:find("Role: Tank; Second role: Healer", 1, true), "editor: the tooltip names both roles (" .. tipText .. ")")
    TIP = nil
    -- the roles themselves are in the menu of a player whose class isn't known
    pg.members["Cy Three"] = false
    local plain = NS.RaidRoleMenu({}, pg, "Cy Three")
    pg.members["Cy Three"] = "ROGUE"
    Check(#plain == 9 and plain[1].value == "role:tank" and plain[4].line and plain[5].value == "role:2:heal" and plain[5].label:find("take off", 1, true)
        and plain[7].line and plain[8].value == "role:" and plain[9].value == "role:+de",
        "roles: a player of no known class is offered the roles, the second one marked")
    mlist.rows[1]:Click("LeftButton")
    -- picking the second role as the main one swaps them
    FindMenu().onPick("role:heal")
    main, second = NS.RaidRoles(pg, "Cy Three")
    Check(main == "heal" and second == "tank" and NS.RaidRoleText(pg, "Cy Three") == (NS.RoleIcon("heal", 15) .. " " .. NS.RoleIcon("tank", 11)),
        "roles: the second role picked as the main one swaps the two")
    NS.SetRaidRole(pg, "Cy Three", "melee")
    main, second = NS.RaidRoles(pg, "Cy Three")
    Check(main == "melee" and second == "tank", "roles: another main role keeps the second")
    NS.SetSecondRole(pg, "Cy Three", "melee")
    Check(select(2, NS.RaidRoles(pg, "Cy Three")) == "tank", "roles: the second role can't be the main one")
    NS.SetSecondRole(pg, "Cy Three", "tank")
    Check(select(2, NS.RaidRoles(pg, "Cy Three")) == nil and pg.roles["Cy Three"] == "melee", "roles: picking the second role again takes it off")
    NS.SetSecondRole(pg, "Bea Two", "tank")
    NS.SetRaidRole(pg, "Cy Three", "tank")
    FlushTimers()
    mlist.rows[1]:Click("LeftButton")
    FindMenu().onPick("role:")
    FlushTimers()
    mdata = select(3, NS.MembersState())
    Check(NS.RaidRole(pg, "Cy Three") == nil and pg.roles["Cy Three"] == nil and mdata[3].name == "Cy Three" and mdata[1].name == "Bea Two",
        "editor: No role takes both off, and players without a role sort last")
    NS.SetSecondRole(pg, "Bea Two", nil)
    NS.ShowHistory("loot")
    runList.rows[1]:Click("LeftButton")
    FlushTimers()
    Check(pane:IsVisible() and not mpage:IsVisible() and pane.heads.kept.text:GetText():find(" v", 1, true) and pane.sort:IsVisible()
        and pane.sort.text:GetText() == "Most loot" and pane.heads.kept.label == "Loot", "summary: Order players by is over it too, and its heading is marked")
    pane.heads.role:Click("LeftButton")
    data = pane.list.data
    Check(db.gridSort == "role" and db.summarySort == nil and pane.sort.text:GetText() == "Role"
        and data[1].p.name == "Bea Two" and data[2].p.name == "Ann One" and data[3].p.name == "Cy Three"
        and pane.heads.role.text:GetText():find(" v", 1, true) and not pane.heads.kept.text:GetText():find(" v", 1, true)
        and pane.list.rows[1].role:GetText() == NS.RoleIcon("heal", 15) and not pane.list.rows[1].divider:IsShown() and pane.list.rows[2].divider:IsShown(),
        "summary: clicking the Role heading sorts by role, with a line between the roles")
    pane.list.rows[3]:Click("RightButton")
    Check(FindMenu():IsShown() and #FindMenu().data == 4 and FindMenu().data[1].value == "role:spec:assassination" and FindMenu().data[4].value == "role:+de",
        "summary: right-click on a player offers the specs and disenchanter")
    FindMenu().onPick("role:+de")
    FlushTimers()
    data = pane.list.data
    Check(pg.de == "Cy Three" and pane.list.rows[3].role:GetText() == "|cffffd100DE|r" and not pane.list.rows[3].text:GetText():find("DE", 1, true),
        "summary: the disenchanter is shown in the Role column")
    NS.SetRole("de", nil, nil, pg)
    FindMenu().onPick("role:tank")
    FlushTimers()
    data = pane.list.data
    Check(NS.RaidRole(pg, "Cy Three") == "tank" and data[1].p.name == "Cy Three" and data[1].p.role == "tank", "summary: the role is set and the list re-sorts")
    pane.heads.name:Click("LeftButton")
    Check(pane.list.data[1].p.name == "Ann One" and pane.list.data[3].p.name == "Cy Three", "summary: by name")
    Check(db.gridSort == "name" and pane.sort.text:GetText() == "Name" and pane.heads.name.text:GetText():find(" v", 1, true), "summary: which is the grid's order too")
    pane.heads.runs:Click("LeftButton")
    Check(db.summarySort == "runs" and db.gridSort == "name" and pane.sort.text:GetText() == "Most sessions" and pane.heads.runs.text:GetText():find(" v", 1, true),
        "summary: by a column of its own, which leaves the grid's order alone")
    pane.heads.kept:Click("LeftButton")
    Check(db.gridSort == "most" and db.summarySort == nil and pane.list.data[1].p.name == "Cy Three", "summary: and back to most kept")
    pane.heads.kept:Click("LeftButton")
    Check(db.gridSort == "least" and pane.list.data[3].p.name == "Cy Three" and pane.heads.kept.text:GetText():find(" ^", 1, true)
        and pane.sort.text:GetText() == "Least loot", "summary: Kept again is least first")
    -- from the dropdown: by class, and by the layout's parties with a line between them
    pane.sort:Click("LeftButton")
    Check(FindMenu():IsShown() and #FindMenu().data == 10 and FindMenu().data[1].value == "role" and FindMenu().data[8].value == "ms"
        and FindMenu().data[9].value == "os" and FindMenu().data[10].value == "bank",
        "summary: the dropdown has the grid's orders and the list's own")
    FindMenu().onPick("class")
    FlushTimers()
    local got = {}
    for i, row in ipairs(pane.list.data) do got[i] = row.p.name:match("^%S+") .. (row.first and "|" or "") end
    Check(db.gridSort == "class" and table.concat(got, " ") == "Ann Bea| Cy|" and not pane.heads.kept.text:GetText():find("|cffffffff", 1, true),
        "summary: by class, a line between the classes (" .. table.concat(got, " ") .. ")")
    NS.PlaceMember(pg, "Cy Three", 1)
    NS.PlaceMember(pg, "Ann One", 6)
    db.gridSort = "party"
    pane:Refresh()
    got = {}
    for i, row in ipairs(pane.list.data) do got[i] = row.p.name:match("^%S+") .. (row.first and "|" or "") end
    Check(table.concat(got, " ") == "Cy Ann| Bea|", "summary: by party, the bench last, a line between them (" .. table.concat(got, " ") .. ")")
    NS.ClearSlots(pg)
    db.gridSort, db.summarySort = "role", nil
    pane:Refresh()
    NS.ConfirmMember(pg, "Bea Two", "Bea Twoo", "PRIEST")
    Check(NS.RaidRole(pg, "Bea Twoo") == "heal" and NS.RaidRole(pg, "Bea Two") == nil, "roles: a typed name's role follows it to the real name")
    NS.RemoveMember(pg, "Bea Twoo")
    Check(pg.roles["Bea Twoo"] == nil, "roles: taken off the list, the role goes too")
    db.memberSort = "name"
    FlushTimers()

    local eg = NS.NewGroup("Nobody yet")
    NS.SetViewGroup(eg.id)
    FlushTimers()
    Check(pane:IsShown() and pane.empty:IsShown() and #pane.list.data == 0 and pane.next:GetText() == "Nothing planned."
        and #select(4, NS.HistoryState()) == 1, "window: a raid group with no members and nothing planned has only its summary")
    NS.DeleteGroup(eg.id)
    NS.DeleteGroup(pg.id)
    FlushTimers()
    Check(#db.plans == 0 and NS.ViewGroup().pickup and not pane:IsShown(), "deleting a raid group takes its planned raids with it")
    LootLedgerFrame:Hide()
    NOW, db.minQuality = wasNow, wasQuality
end

---------------------------------------------------------
--  The group page's layout: type, size, parties, slots
---------------------------------------------------------
do
    local lg = NS.NewGroup("Layout")
    local classes = { ["Ada Tank"] = "WARRIOR", ["Bo Heal"] = "PRIEST", ["Cal Melee"] = "ROGUE", ["Dee Ranged"] = "WARRIOR", ["Eve None"] = "DRUID" }
    for _, name in ipairs({ "Ada Tank", "Bo Heal", "Cal Melee", "Dee Ranged", "Eve None", "Fay Six", "Gus Seven" }) do
        NS.AddMember(lg, name, classes[name])
    end
    NS.SetRaidRole(lg, "Ada Tank", "tank")
    NS.SetRaidRole(lg, "Bo Heal", "heal")
    NS.SetRaidRole(lg, "Cal Melee", "melee")
    NS.SetRaidRole(lg, "Dee Ranged", "ranged")
    FlushTimers()
    Check(NS.GroupKind(lg) == "raid" and NS.GroupSize(lg) == 10 and NS.PartyCount(lg) == 2, "layout: a group is a raid of ten until told otherwise")
    Check(NS.PlaceMember(lg, "Ada Tank", 1) and NS.PlaceMember(lg, "Bo Heal", 2) and NS.SlotOf(lg, "Bo Heal") == 2 and NS.PartyOf(lg, "Bo Heal") == 1,
        "layout: a member is put in a slot")
    Check(not NS.PlaceMember(lg, "Nobody Here", 3) and not NS.PlaceMember(lg, "Cal Melee", 11) and not NS.PlaceMember(lg, "Cal Melee", 0),
        "layout: only members, and only slots the size has")
    NS.PlaceMember(lg, "Ada Tank", 2)
    Check(lg.slots[2] == "Ada Tank" and lg.slots[1] == "Bo Heal", "layout: onto a taken slot, the two swap")
    NS.PlaceMember(lg, "Cal Melee", 1)
    Check(lg.slots[1] == "Cal Melee" and NS.SlotOf(lg, "Bo Heal") == nil, "layout: from the bench onto a taken slot, the other goes to the bench")
    Check(table.concat(NS.Bench(lg), ",") == "Bo Heal,Dee Ranged,Eve None,Fay Six,Gus Seven", "layout: the bench is in role order (" .. table.concat(NS.Bench(lg), ",") .. ")")
    NS.PlaceMember(lg, "Dee Ranged", 7)
    NS.SetGroupSize(lg, 20)
    Check(NS.GroupSize(lg) == 20 and NS.PartyCount(lg) == 4 and NS.SlotOf(lg, "Dee Ranged") == 7 and NS.PartyOf(lg, "Dee Ranged") == 2,
        "layout: a raid of twenty is four parties")
    NS.PlaceMember(lg, "Eve None", 18)
    NS.SetGroupSize(lg, 10)
    Check(NS.SlotOf(lg, "Eve None") == nil and lg.slots[18] == nil and NS.SlotOf(lg, "Dee Ranged") == 7, "layout: made smaller, whoever stood past the size is on the bench")
    NS.SetGroupKind(lg, "dungeon")
    Check(NS.GroupSize(lg) == 5 and NS.PartyCount(lg) == 1 and NS.SlotOf(lg, "Dee Ranged") == nil and NS.SlotOf(lg, "Ada Tank") == 2,
        "layout: a dungeon group is one party of five")
    NS.SetGroupKind(lg, "raid")
    Check(NS.GroupSize(lg) == 10 and NS.GroupKind(lg) == "raid", "layout: back to a raid, the size picked is kept")
    local n = NS.PlaceEveryone(lg)
    Check(n == 5 and lg.slots[1] == "Cal Melee" and lg.slots[2] == "Ada Tank" and lg.slots[3] == "Bo Heal" and lg.slots[4] == "Dee Ranged"
        and lg.slots[7] == "Gus Seven" and #NS.Bench(lg) == 0, "layout: Place everyone fills the empty slots from the bench, placed players stay")
    NS.ConfirmMember(lg, "Gus Seven", "Gus Seventh", "MAGE")
    Check(lg.slots[7] == "Gus Seventh", "layout: a typed name's slot follows it to the real name")
    NS.RemoveMember(lg, "Gus Seventh")
    Check(lg.slots[7] == nil, "layout: taken off the list, the slot is free")
    NS.ClearSlots(lg)
    Check(next((NS.GroupSlots(lg))) == nil and #NS.Bench(lg) == 6, "layout: cleared, everyone is on the bench")
    lg.size = nil
    for _, name in ipairs({ "Hal Eight", "Ian Nine", "Jo Ten", "Kim Eleven", "Lou Twelve" }) do NS.AddMember(lg, name) end
    Check(NS.GroupSize(lg) == 15, "layout: with no size picked, the smallest that holds the list")
    for _, name in ipairs({ "Hal Eight", "Ian Nine", "Jo Ten", "Kim Eleven", "Lou Twelve" }) do NS.RemoveMember(lg, name) end
    NS.SetGroupSize(lg, 10)

    -- the page
    NS.db.memberSort = "name"
    NS.ShowMembers(lg)
    FlushTimers()
    local page, onPage, rows, _, _, parts = NS.MembersState()
    local function Rows() rows = select(3, NS.MembersState()) end
    local function Over(f, on) rawset(f, "IsMouseOver", on and function() return true end or nil) end
    local function Drag(from, onto)
        from:GetScript("OnDragStart")(from)
        if onto then Over(onto, true) end
        from:GetScript("OnDragStop")(from)
        if onto then Over(onto, false) end
    end
    Check(page:IsVisible() and onPage == lg and NS.TabShown("groups") and #parts.boxes == 2 and parts.boxes[1]:IsShown() and parts.boxes[2]:IsShown()
        and parts.slots[10] and not parts.slots[11] and parts.boxes[1].title:GetText() == "Group 1" and parts.boxes[1].count:GetText() == "0/5"
        and parts.slots[1].text:GetText():find("empty", 1, true), "page: a raid of ten is two parties of five empty slots")
    Check(#rows == 6 and parts.list.maxRows == 21 and parts.roleText:GetText():find("Whole list, 6", 1, true)
        and parts.roleText:GetText():find("Tanks|r 1", 1, true) and parts.roleText:GetText():find("No role 2", 1, true),
        "page: with nobody placed the counts are the whole list's (" .. tostring(parts.roleText:GetText()) .. ")")
    Check(parts.classText:GetText():find("Warrior|r 2", 1, true) and parts.classText:GetText():find("|cff555555Mage 0|r", 1, true)
        and parts.classText:GetText():find("Druid|r 1", 1, true) and parts.classText:GetText():find("Class not known 1", 1, true),
        "page: the classes it has, and the ones it has none of in grey (" .. tostring(parts.classText:GetText()) .. ")")
    -- an empty slot: pick from the bench
    parts.slots[3]:Click("LeftButton")
    Check(FindMenu():IsShown() and #FindMenu().data == 6 and FindMenu().data[1].value == "Ada Tank" and FindMenu().data[1].label:find("Tank", 1, true),
        "page: clicking an empty slot lists the bench, tanks first")
    FindMenu().onPick("Ada Tank")
    FlushTimers()
    Rows()
    Check(lg.slots[3] == "Ada Tank" and parts.slots[3].name == "Ada Tank" and parts.slots[3].text:GetText():find("Ada Tank", 1, true)
        and parts.slots[3].role:GetText() == NS.RoleIcon("tank", 15) and parts.boxes[1].count:GetText() == "1/5" and rows[1].party == 1
        and parts.list.rows[1].party:GetText():find("G1", 1, true) and parts.list.rows[2].party:GetText() == "",
        "page: the pick stands in the slot, and the list says which party")
    Check(parts.roleText:GetText():find("In the layout, 1 of 10", 1, true) and parts.roleText:GetText():find("Tanks|r 1", 1, true)
        and parts.roleText:GetText():find("Healers|r 0", 1, true) and parts.classText:GetText():find("Warrior|r 1", 1, true),
        "page: once someone is placed the counts are the layout's")
    -- dragging
    local bo = parts.list.rows[2]
    Check(bo.item.name == "Bo Heal", "page: the list is by name")
    Drag(bo, parts.slots[6])
    Check(lg.slots[6] == "Bo Heal", "drag: a player from the list onto a slot stands there")
    NS.UI.CloseMenu()
    bo:Click("LeftButton")
    parts.slots[1]:Click("LeftButton")
    Check(not FindMenu():IsShown(), "drag: letting go is no click")
    FlushTimers()
    bo:Click("LeftButton")
    Check(FindMenu():IsShown(), "drag: the next click is one again")
    NS.UI.CloseMenu()
    Drag(parts.slots[3], parts.slots[6])
    FlushTimers()
    Check(lg.slots[6] == "Ada Tank" and lg.slots[3] == "Bo Heal" and parts.slots[6].name == "Ada Tank", "drag: slot onto slot swaps the two")
    Drag(parts.slots[3], nil)
    FlushTimers()
    Check(lg.slots[3] == "Bo Heal", "drag: let go over nothing, nothing moves")
    Drag(parts.list.rows[3], parts.list)
    FlushTimers()
    Check(NS.SlotOf(lg, "Cal Melee") == nil, "drag: a benched player dropped on the list stays benched")
    Drag(parts.slots[6], parts.list)
    FlushTimers()
    Rows()
    Check(NS.SlotOf(lg, "Ada Tank") == nil and parts.slots[6].name == nil and rows[1].party == nil, "drag: a placed player onto the list goes to the bench")
    -- a filled slot's menus
    parts.slots[3]:Click("LeftButton")
    local d = FindMenu().data
    Check(FindMenu():IsShown() and d[1].value:find("^role:") and d[#d].value == "unplace", "page: a filled slot offers the roles and taking the player out")
    Check(d[#d - 1].value == "role:+de" and FindMenu().rows[#d - 1].rule:IsShown() and FindMenu().rows[5].rule:IsShown()
        and not (FindMenu().rows[#d].rule and FindMenu().rows[#d].rule:IsShown()),
        "page: with more lines after it, the disenchanter line has a rule under it too")
    FindMenu().onPick("unplace")
    FlushTimers()
    Check(NS.SlotOf(lg, "Bo Heal") == nil and parts.boxes[1].count:GetText() == "0/5", "page: taken out of the layout")
    parts.list.rows[5]:Click("RightButton")
    d = FindMenu().data
    local has = {}
    for _, item in ipairs(d) do has[item.value] = true end
    Check(parts.list.rows[5].item.name == "Eve None" and has.place and has.remove and not has.unplace, "page: right-click on a benched player offers the first free slot")
    FindMenu().onPick("place")
    FlushTimers()
    Check(lg.slots[1] == "Eve None", "page: and puts them in it")
    -- what the group brings (Buffs.lua)
    Check(NS.RoleIcon("tank", 15) == "|TInterface\\LFGFrame\\UI-LFG-ICON-PORTRAITROLES:15:15:0:0:64:64:0:19:22:41|t" and NS.RoleIcon(nil) == ""
        and NS.RoleIcon("ranged"):find("INV_Weapon_Bow_07:14:14", 1, true), "roles: each has an icon to put in a line")
    local function Item(sections, key, name)
        for _, section in ipairs(sections) do
            if section.key == key then
                for _, item in ipairs(section.items) do
                    if item.name == name then return item end
                end
            end
        end
    end
    local bs = NS.BuffSummary({
        { name = "W1", cls = "WARRIOR", role = "tank" }, { name = "W2", cls = "WARRIOR", role = "melee" },
        { name = "S1", cls = "SHAMAN", role = "heal" }, { name = "H1", cls = "HUNTER", role = "ranged" },
        { name = "D1", cls = "DRUID" }, { name = "P1", cls = "PRIEST", role = "heal" }, { name = "X1" },
    })
    Check(#bs == 5 and bs[1].key == "buffs" and Item(bs, "buffs", "Battle Shout").state == "yes" and #Item(bs, "buffs", "Battle Shout").sure == 2
        and Item(bs, "buffs", "Arcane Intellect").state == "no", "buffs: a class's buff is had with one of the class, and missing without")
    Check(Item(bs, "buffs", "Windfury Totem").state == "yes" and Item(bs, "buffs", "Grace of Air Totem").state == "no"
        and Item(bs, "buffs", "Grace of Air Totem").need == 2, "buffs: the second air totem takes two shamans")
    Check(Item(bs, "buffs", "Trueshot Aura").state == "maybe" and Item(bs, "buffs", "Leader of the Pack").state == "maybe"
        and Item(bs, "debuffs", "Thunder Clap").state == "yes" and Item(bs, "debuffs", "Thunder Clap").maybe[1] == "W2"
        and Item(bs, "single", "Power Infusion").state == "maybe", "buffs: what hangs on a spec is a maybe, unless the role settles it")
    Check(#Item(bs, "utility", "Interrupts").sure == 3 and #Item(bs, "utility", "Interrupts").maybe == 1 and #Item(bs, "cooldowns", "Healing").sure == 2
        and #Item(bs, "cooldowns", "Defensives").sure == 2 and #Item(bs, "cooldowns", "Defensives").maybe == 1, "buffs: utility and cooldowns are counted")
    -- the same thing under another name: W1 has Demoralizing Shout, so the druid's
    -- Roar (it hangs on the spec) and the paladin's Vindication (nobody) aren't needed
    Check(Item(bs, "debuffs", "Demoralizing Shout").covered == nil and Item(bs, "debuffs", "Demoralizing Roar").state == "maybe"
        and Item(bs, "debuffs", "Demoralizing Roar").covered == "Demoralizing Shout" and Item(bs, "debuffs", "Vindication").state == "no"
        and Item(bs, "debuffs", "Vindication").covered == "Demoralizing Shout" and bs[2].covered == 2,
        "same: one that is had covers the others that give the same")
    Check(Item(bs, "buffs", "Leader of the Pack").covered == nil and Item(bs, "buffs", "Moonkin Aura").covered == nil and bs[1].covered == 0
        and Item(bs, "debuffs", "Curse of Recklessness").covered == nil and Item(bs, "debuffs", "Faerie Fire").state == "yes",
        "same: a maybe covers nothing, and the two armor debuffs are each their own")
    -- a spec settles what a role leaves open
    do
        local ok = true
        for _, section in ipairs(NS.BUFFS) do
            for _, def in ipairs(section) do
                for i = 2, #def do
                    local rule = def[i]
                    if (rule.yes ~= nil or rule.maybe ~= nil) ~= (rule.spec ~= nil) then ok = false end
                    for word in (rule.spec or ""):gmatch("%S+") do
                        local found = false
                        for _, spec in ipairs(NS.SPECS[rule[1]]) do found = found or spec.key == word end
                        if not found then ok = false end
                    end
                end
            end
        end
        local count = 0
        for _, list in pairs(NS.SPECS) do count = count + #list end
        Check(ok and count == 28 and #NS.SPECS.DRUID == 4, "spec: every rule that hangs on a role or a spec names its specs, and they are specs of its class")
        local sp = NS.BuffSummary({
            { name = "H1", cls = "HUNTER", role = "ranged", spec = "survival" }, { name = "W1", cls = "WARRIOR", role = "melee", spec = "fury" },
            { name = "D1", cls = "DRUID", spec = "balance" }, { name = "P1", cls = "PRIEST", role = "heal", spec = "discipline" },
            { name = "W2", cls = "WARRIOR", role = "tank", spec = "arms" },
        })
        Check(Item(sp, "buffs", "Trueshot Aura").state == "no" and #Item(sp, "buffs", "Trueshot Aura").maybe == 0
            and Item(sp, "single", "Power Infusion").state == "yes" and Item(sp, "buffs", "Moonkin Aura").state == "yes"
            and Item(sp, "debuffs", "Insect Swarm").state == "yes" and Item(sp, "buffs", "Leader of the Pack").covered == "Moonkin Aura",
            "spec: a player with a spec is a yes or a no, never a maybe")
        local def, clap = Item(sp, "cooldowns", "Defensives"), Item(sp, "debuffs", "Thunder Clap")
        Check(#def.sure == 2 and #def.maybe == 0 and def.sure[1] == "H1" and def.sure[2] == "D1" and #clap.sure == 1 and clap.sure[1] == "W2"
            and #clap.maybe == 0 and Item(sp, "debuffs", "Sunder Armor").state == "yes" and #Item(sp, "utility", "Interrupts").sure == 2,
            "spec: and it goes before the role: an Arms tank has Thunder Clap, and no tank's defensives")
    end
    local function Row(key, name)
        for _, c in ipairs(parts.buffs[key]) do
            if c.item and c.item.name == name then return c end
        end
    end
    local motw, lotp, shout = Row("buffs", "Mark of the Wild"), Row("buffs", "Leader of the Pack"), Row("buffs", "Battle Shout")
    Check(#parts.buffBoxes == 4 and parts.buffBoxes[1]:IsShown() and parts.buffHeads.buffs.title:GetText() == "Raid-wide buffs"
        and parts.buffHeads.buffs.tally:GetText() == "1/12" and parts.buffHeads.utility.tally:GetText() == ""
        and parts.buffHeads.cooldowns.title:GetText() == "Cooldowns" and #parts.buffs.buffs == 12 and #parts.buffs.debuffs == 13
        and #parts.buffs.utility == 8 and #parts.buffs.single == 3 and #parts.buffs.cooldowns == 2,
        "page: what the layout brings is a table, a box for each kind (" .. tostring(parts.buffHeads.buffs.tally:GetText()) .. ")")
    Check(motw.state == "yes" and motw.iconOf:find("ReadyCheck-Ready", 1, true) and motw.name:GetText() == "|cffffffffMark of the Wild|r"
        and lotp.state == "maybe" and lotp.iconOf:find("ReadyCheck-Waiting", 1, true) and lotp.name:GetText():find("|cffffd100", 1, true)
        and shout.state == "no" and shout.iconOf:find("ReadyCheck-NotReady", 1, true) and shout.name:GetText():find("|cffff5555", 1, true),
        "page: a buff has a tick, a question mark or a cross")
    Check(Row("utility", "Curse removal").count:GetText() == "|cff40ff401|r" and Row("utility", "Curse removal").name:GetText() == "Curse removal"
        and Row("utility", "Tranq Shot").count:GetText() == "|cffff55550|r" and Row("utility", "Tranq Shot").name:GetText():find("|cffff5555", 1, true)
        and parts.buffNote:GetText():find("guildsforever", 1, true) and parts.buffNote:GetText():find("ReadyCheck-Waiting:12", 1, true),
        "page: utility and cooldowns have the number who bring them (" .. tostring(Row("utility", "Curse removal").count:GetText()) .. ")")
    TIP = {}
    motw:GetScript("OnEnter")(motw)
    local tip1 = table.concat(TIP, " | ")
    TIP = {}
    lotp:GetScript("OnEnter")(lotp)
    local tip2 = table.concat(TIP, " | ")
    TIP = {}
    shout:GetScript("OnEnter")(shout)
    local tip3 = table.concat(TIP, " | ")
    local described = true
    for _, section in ipairs(NS.BuffSummary({})) do
        for _, item in ipairs(section.items) do
            local wanted = section.key == "buffs" or section.key == "debuffs"
            if (item.what ~= nil) ~= wanted then described = false end
        end
    end
    Check(described and tip1:find("Armor +385, all attributes +16", 1, true) and tip3:find("Melee attack power +139", 1, true)
        and Row("debuffs", "Sunder Armor").item.what == "Boss armor -450 a stack, up to 5 stacks" and Row("utility", "Purge").item.what == nil,
        "page: a buff's or debuff's tooltip says what it does, in a line (" .. tip1 .. ")")
    Check(tip1:find("Mark of the Wild", 1, true) and tip1:find("Eve None", 1, true) and not tip1:find("depends", 1, true)
        and tip2:find("depends on their spec", 1, true) and tip3:find("Nobody brings it", 1, true),
        "page: hovering a row says who brings it (" .. tip1 .. " / " .. tip2 .. " / " .. tip3 .. ")")
    TIP = {}
    local grace = Row("buffs", "Grace of Air Totem")
    grace:GetScript("OnEnter")(grace)
    Check(table.concat(TIP, " | "):find("Takes 2 players, has 0", 1, true), "page: and how many it takes when that is more than one")
    -- the druid in the layout is a bear: Leader of the Pack, and no use for Moonkin Aura
    NS.SetRaidRole(lg, "Eve None", "tank")
    FlushTimers()
    NS.RefreshMembers()
    local moon, roar, vind = Row("buffs", "Moonkin Aura"), Row("debuffs", "Demoralizing Roar"), Row("debuffs", "Vindication")
    Check(lotp.state == "yes" and lotp.covered == nil and lotp.name:GetText() == "|cffffffffLeader of the Pack|r"
        and moon.state == "no" and moon.covered == "Leader of the Pack" and moon.name:GetText() == "|cff808080Moonkin Aura|r"
        and moon.iconOf:find("ReadyCheck-Ready", 1, true) and parts.buffHeads.buffs.tally:GetText() == "2/11",
        "same: a missing buff another one covers is grey, and not counted (" .. tostring(parts.buffHeads.buffs.tally:GetText()) .. ")")
    Check(roar.state == "yes" and roar.covered == nil and vind.covered == "Demoralizing Roar" and vind.name:GetText():find("|cff808080", 1, true)
        and Row("debuffs", "Demoralizing Shout").covered == "Demoralizing Roar" and shout.name:GetText():find("|cffff5555", 1, true)
        and parts.buffNote:GetText():find("another gives the same", 1, true), "same: debuffs the same way, and the note under the table says what grey is")
    TIP = {}
    moon:GetScript("OnEnter")(moon)
    local tip4 = table.concat(TIP, " | ")
    Check(tip4:find("Not needed: Leader of the Pack gives the same", 1, true) and not tip4:find("Nobody brings it", 1, true),
        "same: its tooltip says what covers it (" .. tip4 .. ")")
    -- a row the group is short of says who could bring it
    do
        local from = {}
        for _, section in ipairs(NS.BuffSummary({})) do
            for _, item in ipairs(section.items) do from[item.name] = item.from end
        end
        local bal, bear = NS.SPECS.DRUID[1], NS.SPECS.DRUID[2]
        Check(#from["Power Word: Fortitude"] == 1 and from["Power Word: Fortitude"][1].cls == "PRIEST" and from["Power Word: Fortitude"][1].specs == nil
            and #from["Moonkin Aura"][1].specs == 1 and from["Moonkin Aura"][1].specs[1] == bal
            and #from["Leader of the Pack"][1].specs == 2 and from["Leader of the Pack"][1].specs[1] == bear
            and #from["Thunder Clap"][1].specs == 2 and from["Thunder Clap"][1].specs[1].key == "arms" and from["Thunder Clap"][1].specs[2].key == "protection"
            and #from["Interrupts"] == 7 and from["Interrupts"][6].cls == "PRIEST" and from["Interrupts"][6].specs[1].key == "shadow"
            and from["Defensives"][3].specs[1].key == "survival" and from["Power Infusion"][1].specs[1].key == "discipline",
            "could: each row knows the classes that bring it, and the specs where it takes one")
        local function Tip(row)
            TIP = {}
            row:GetScript("OnEnter")(row)
            local t = table.concat(TIP, " | ")
            TIP = nil
            return t
        end
        local swarm = Tip(Row("debuffs", "Insect Swarm"))
        Check(Row("debuffs", "Insect Swarm").state == "no" and swarm:find("Nobody brings it | Could bring it: | ", 1, true)
            and swarm:find("Druid|r: " .. NS.SpecIcon(bal, 13) .. " Balance", 1, true) and not swarm:find("any spec", 1, true),
            "could: a missing row's tooltip names the class and spec that would bring it (" .. swarm .. ")")
        local fort = Tip(Row("buffs", "Power Word: Fortitude"))
        Check(fort:find("Could bring it: | |c" .. NS.ClassColor("PRIEST") .. "Priest|r |cff999999(any spec)|r", 1, true),
            "could: a class that brings it in any spec is said so (" .. fort .. ")")
        local clap = Tip(Row("debuffs", "Thunder Clap"))
        Check(clap:find("Warrior|r: " .. NS.SpecIcon(NS.SPECS.WARRIOR[1], 13) .. " Arms, " .. NS.SpecIcon(NS.SPECS.WARRIOR[3], 13) .. " Protection", 1, true),
            "could: several specs are listed (" .. clap .. ")")
        local kicks = Tip(Row("utility", "Poison cures"))
        Check(not kicks:find("Could bring it", 1, true) and not tip4:find("Could bring it", 1, true) and not Tip(lotp):find("Could bring it", 1, true),
            "could: not on a row the group has, or one another covers")
        local ward = Tip(Row("single", "Fear Ward"))
        Check(Row("single", "Fear Ward").state == "no" and ward:find("Could bring it: | ", 1, true) and ward:find("Priest|r", 1, true),
            "could: counted rows at 0 too (" .. ward .. ")")
        local grace2 = Tip(Row("buffs", "Grace of Air Totem"))
        Check(grace2:find("Takes 2 players, has 0", 1, true) and grace2:find("Shaman|r |cff999999(any spec)|r", 1, true), "could: and a row that takes two")
    end
    NS.SetRaidRole(lg, "Eve None", nil)
    FlushTimers()
    NS.RefreshMembers()
    Check(moon.covered == nil and moon.state == "maybe" and moon.iconOf:find("ReadyCheck-Waiting", 1, true)
        and parts.buffHeads.buffs.tally:GetText() == "1/12", "same: and it is a plain row again when nothing covers it")
    TIP = {}
    moon:GetScript("OnEnter")(moon)
    Check(table.concat(TIP, " | "):find("Set a player's spec in their menu", 1, true), "spec: a maybe's tooltip says how to settle it")
    TIP = nil
    -- the spec, from the player's menu: Eve None is a druid with nothing set
    local bal, bear = NS.SPECS.DRUID[1], NS.SPECS.DRUID[2]
    local function Tally() return parts.buffHeads.buffs.tally:GetText() end
    parts.slots[1]:Click("LeftButton")
    local sd = FindMenu().data
    Check(parts.slots[1].name == "Eve None" and #sd == 6 and sd[1].value == "role:spec:balance" and sd[2].value == "role:spec:bear"
        and sd[2].label:find("Main: Feral (Bear)", 1, true) and sd[2].label:find("|T132276:14:14", 1, true) and sd[2].label:find(NS.RoleIcon("tank", 12), 1, true)
        and sd[4].line and FindMenu().rows[4].rule:IsShown() and sd[5].value == "role:+de" and sd[6].value == "unplace",
        "spec: the menu offers the class's specs, each with its icon and its role's, and no roles")
    FindMenu().onPick("role:spec:balance")
    FlushTimers()
    NS.RefreshMembers()
    Check(lg.specs["Eve None"] == "balance" and select(2, NS.Spec(lg, "Eve None")) == "Balance" and NS.RaidRole(lg, "Eve None") == "ranged"
        and (lg.roles or {})["Eve None"] == nil, "spec: the pick is saved, and the role is the spec's")
    Check(moon.state == "yes" and lotp.state == "no" and lotp.covered == "Moonkin Aura" and Row("debuffs", "Insect Swarm").state == "yes"
        and Row("debuffs", "Demoralizing Roar").state == "no" and Tally() == "2/11", "spec: the table goes by it (" .. tostring(Tally()) .. ")")
    Check(NS.SpecIcon(bal, 15) == "|T136096:15:15:0:0:64:64:5:59:5:59|t" and NS.RaidRoleText(lg, "Eve None") == NS.SpecIcon(bal, 15)
        and parts.slots[1].role:GetText() == NS.RaidRoleText(lg, "Eve None"), "spec: the lists show the spec's icon, and no role icon next to it")
    local iconed = true
    for _, list in pairs(NS.SPECS) do
        for _, spec in ipairs(list) do
            if type(spec.icon) ~= "number" then iconed = false end
        end
    end
    Check(iconed and bear.icon ~= NS.SPECS.DRUID[3].icon, "spec: every spec has an icon, and the two Ferals differ")
    -- a second spec
    parts.slots[1]:Click("LeftButton")
    sd = FindMenu().data
    Check(#sd == 10 and sd[1].label:find("|cff40ff40Main: Balance|r", 1, true) and sd[5].value == "role:spec2:bear" and sd[7].value == "role:spec2:restoration"
        and sd[7].line and sd[8].value == "role:spec:" and sd[8].label == "No spec" and sd[9].value == "role:+de",
        "spec: with a main spec, the others are offered as a second one, and No spec")
    FindMenu().onPick("role:spec2:bear")
    FlushTimers()
    NS.RefreshMembers()
    local m1, m2 = NS.Specs(lg, "Eve None")
    local r1, r2 = NS.RaidRoles(lg, "Eve None")
    Check(m1 == bal and m2 == bear and r1 == "ranged" and r2 == "tank" and type(lg.specs["Eve None"]) == "table"
        and NS.RaidRoleText(lg, "Eve None") == NS.SpecIcon(bal, 15) .. " " .. NS.SpecIcon(bear, 11)
        and moon.state == "yes" and lotp.state == "no", "spec: a second spec gives the second role; the table goes by the main one")
    parts.slots[1]:Click("LeftButton")
    Check(FindMenu().data[5].label:find("take off", 1, true) and FindMenu().data[5].label:find("|cff40ff40Offspec: Feral (Bear)|r", 1, true),
        "spec: the menu marks the second spec")
    NS.UI.CloseMenu()
    TIP = {}
    parts.slots[1]:GetScript("OnEnter")(parts.slots[1])
    local tipS = table.concat(TIP, " | ")
    Check(tipS:find("Main: Balance (Ranged)", 1, true) and tipS:find("Offspec: Feral (Bear) (Tank)", 1, true) and not tipS:find("Role:", 1, true),
        "spec: both are in the player's tooltip (" .. tipS .. ")")
    TIP = nil
    NS.SetSpec(lg, "Eve None", "bear")
    FlushTimers()
    NS.RefreshMembers()
    m1, m2 = NS.Specs(lg, "Eve None")
    Check(m1 == bear and m2 == bal and NS.RaidRole(lg, "Eve None") == "tank" and lotp.state == "yes" and moon.covered == "Leader of the Pack"
        and Row("debuffs", "Demoralizing Roar").state == "yes" and Row("utility", "Interrupts").count:GetText() == "|cff40ff401|r",
        "spec: the second spec picked as the main one swaps the two, and the table follows")
    NS.SetSpec(lg, "Eve None", "feral")
    m1, m2 = NS.Specs(lg, "Eve None")
    Check(m1.key == "feral" and m2 == bal and select(2, NS.RaidRoles(lg, "Eve None")) == "ranged", "spec: another main spec keeps the second")
    NS.SetSecondSpec(lg, "Eve None", "feral")
    Check(select(2, NS.Specs(lg, "Eve None")) == bal, "spec: the second spec can't be the main one")
    NS.SetSecondSpec(lg, "Eve None", "bear")
    Check(select(2, NS.Specs(lg, "Eve None")) == bear and select(2, NS.RaidRoles(lg, "Eve None")) == "tank", "spec: another second spec replaces it")
    NS.SetSecondSpec(lg, "Eve None", "bear")
    Check(select(2, NS.Specs(lg, "Eve None")) == nil and lg.specs["Eve None"] == "feral", "spec: picking the second spec again takes it off")
    NS.SetRaidRole(lg, "Eve None", "heal")
    Check(NS.RaidRole(lg, "Eve None") == "melee" and (lg.roles or {})["Eve None"] == nil, "spec: a role can't be set over a spec")
    NS.SetSpec(lg, "Eve None", "fury")
    Check(NS.Spec(lg, "Eve None") == "feral", "spec: another class's spec is not taken")
    lg.members["Eve None"] = "WARRIOR"
    Check(NS.Spec(lg, "Eve None") == nil and NS.RaidRole(lg, "Eve None") == nil, "spec: a spec of a class the player isn't counts as none")
    lg.members["Eve None"] = "ROGUE"
    NS.SetSpec(lg, "Eve None", "combat")
    NS.SetSecondSpec(lg, "Eve None", "subtlety")
    r1, r2 = NS.RaidRoles(lg, "Eve None")
    Check(r1 == "melee" and r2 == nil and select(2, NS.Specs(lg, "Eve None")).key == "subtlety", "spec: two specs of one role are one role")
    lg.members["Eve None"] = "DRUID"
    -- a role saved before specs were what is set
    NS.SetSpec(lg, "Eve None", nil)
    NS.SetRaidRole(lg, "Eve None", "heal")
    Check(lg.specs["Eve None"] == nil and NS.RaidRole(lg, "Eve None") == "heal" and NS.RaidRoleText(lg, "Eve None") == NS.RoleIcon("heal", 15),
        "spec: without a spec, a role saved as such still counts")
    local legacy = NS.RaidRoleMenu({}, lg, "Eve None")
    Check(#legacy == 6 and legacy[5].value == "role:spec:" and legacy[1].value == "role:spec:balance", "spec: its menu is still the specs, with No spec to take the role off")
    NS.PickRaidRole(lg, "Eve None", "role:spec:")
    FlushTimers()
    NS.RefreshMembers()
    Check(NS.RaidRole(lg, "Eve None") == nil and lg.roles["Eve None"] == nil and NS.Spec(lg, "Eve None") == nil and moon.state == "maybe"
        and Tally() == "1/12", "spec: No spec takes everything off")
    -- the member list: a Main and an Offspec column of spec icons, and the
    -- role order keeps one main spec together
    do
        Check(parts.heads.main:GetText() == "Main" and parts.heads.off:GetText() == "Offspec"
            and select(4, parts.heads.main:GetPoint(1)) < select(4, parts.heads.off:GetPoint(1)), "spec: the member list has a Main and an Offspec heading")
        local added = { NS.AddMember(lg, "Zed Bal", "DRUID"), NS.AddMember(lg, "Abe Frost", "MAGE"), NS.AddMember(lg, "Moe Arc", "MAGE") }
        NS.SetSpec(lg, "Eve None", "balance")
        NS.SetSecondSpec(lg, "Eve None", "bear")
        NS.SetSpec(lg, added[1], "balance")
        NS.SetSpec(lg, added[2], "frost")
        NS.SetSpec(lg, added[3], "arcane")
        NS.SetSecondSpec(lg, added[3], "frost")
        NS.db.memberSort = "role"
        NS.RefreshMembers()
        local eve, at = nil, {}
        for i, item in ipairs(parts.list.data) do at[item.name] = i end
        for _, row in ipairs(parts.list.rows) do
            if row.item and row.item.name == "Eve None" and at["Eve None"] then eve = row end
        end
        Check(eve and eve.mark:GetText() == NS.RoleIcon("ranged", 14) and eve.main:GetText() == NS.SpecIcon(bal, 15) and eve.off:GetText() == NS.SpecIcon(bear, 15) and eve.de:GetText() == ""
            and eve.role == nil, "spec: a row has the main spec's icon and the offspec's, each in its column, and no role icon")
        Check(at["Eve None"] and at[added[1]] and at[added[2]] and at[added[3]] and at["Eve None"] < at[added[1]] and at[added[1]] < at[added[3]]
            and at[added[3]] < at[added[2]], "spec: sorted by role, a role's players are in the order of their main spec, the offspec changes nothing")
        for _, name in ipairs(added) do NS.RemoveMember(lg, name) end
        NS.SetSpec(lg, "Eve None", nil)
        FlushTimers()
        NS.RefreshMembers()
    end
    NS.db.memberSort = "party"
    NS.RefreshMembers()
    Rows()
    Check(rows[1].name == "Eve None" and rows[2].name == "Ada Tank", "page: sorted by party, the layout first and the bench after it")
    NS.db.memberSort = "name"
    -- size and type
    NS.SetGroupSize(lg, 40)
    FlushTimers()
    Check(#parts.boxes == 8 and parts.boxes[8]:IsShown() and parts.slots[40] ~= nil and parts.boxes[8].title:GetText() == "Group 8", "page: a raid of forty is eight parties")
    NS.SetGroupSize(lg, 15)
    FlushTimers()
    Check(parts.boxes[3]:IsShown() and not parts.boxes[4]:IsShown() and parts.sizeDD:IsShown(), "page: made smaller, the parties past the size go away")
    NS.SetGroupKind(lg, "dungeon")
    FlushTimers()
    Check(parts.boxes[1]:IsShown() and not parts.boxes[2]:IsShown() and parts.boxes[1].title:GetText() == "Group" and not parts.sizeDD:IsShown()
        and parts.roleText:GetText():find("In the layout, 1 of 5", 1, true), "page: a dungeon group is one party, with no size to pick")
    -- Invite all goes by the layout: the bench is left out
    ;(function()
        local wasRaid, wasGrouped, wasConverted = RAID, GROUPED, CONVERTED
        RAID, GROUPED = false, false
        local keep = lg.slots
        lg.slots = {}
        local all = NS.MissingMembers(lg)
        local list, laid = NS.InviteList(lg)
        Check(#all >= 3 and laid == false and #list == #NS.MemberNames(lg), "invite: with nobody placed, it is the whole member list (" .. #all .. ")")
        NS.PlaceMember(lg, all[1], 1)
        NS.PlaceMember(lg, all[3], 2)
        list, laid = NS.InviteList(lg)
        local n = #INVITED
        PRINTED = {}
        local sent = NS.InviteGroup(lg)
        Check(laid == true and #list == 2 and sent == 2 and #INVITED == n + 2 and INVITED[n + 1] == all[1] and INVITED[n + 2] == all[3],
            "invite: only the players placed in the layout are invited (" .. sent .. ")")
        Check(table.concat(PRINTED, " | "):find((#NS.MemberNames(lg) - 2) .. " on the bench not invited.", 1, true),
            "invite: and the chat line says how many were left on the bench (" .. table.concat(PRINTED, " | ") .. ")")
        local button = select(6, NS.MembersState()).invite
        Check(button ~= nil, "invite: the button is there")
        if button then
            TIP = {}
            button:GetScript("OnEnter")(button)
            Check(table.concat(TIP, " | "):find("placed in the layout", 1, true), "invite: the button says who it invites")
            TIP = nil
        end
        NS.EndGroupRun()
        lg.slots = keep
        RAID, GROUPED, CONVERTED = wasRaid, wasGrouped, wasConverted
    end)()
    -- a dungeon group stays a party when invited
    local wasRaid, wasGrouped, wasConverted = RAID, GROUPED, CONVERTED
    RAID, GROUPED = false, false
    PRINTED = {}
    KEEP_SLOTS, lg.slots = lg.slots, {}
    local sent = NS.InviteGroup(lg)
    Check(sent == 6 and not table.concat(PRINTED, " | "):find("forming a raid", 1, true)
        and table.concat(PRINTED, " | "):find("whole member list", 1, true), "invite: a dungeon group's party is not made a raid")
    NS.SetGroupKind(lg, "raid")
    PRINTED = {}
    NS.InviteGroup(lg)
    Check(table.concat(PRINTED, " | "):find("forming a raid", 1, true), "invite: a raid group's is")
    GROUPED = true
    NS.InviteStep()
    Check(CONVERTED == wasConverted + 1 and RAID, "invite: sent alone, the party becomes a raid when the first one joins")
    NS.EndGroupRun()
    lg.slots = KEEP_SLOTS
    RAID, GROUPED, CONVERTED = wasRaid, wasGrouped, wasConverted
    FireEvent("GROUP_ROSTER_UPDATE")
    FlushTimers()

    -- "All" in the loot history's Show dropdown
    NS.ShowHistory("loot")
    NS.SetViewGroup(NS.PICKUP)
    FlushTimers()
    local total, draft = #NS.AllRuns(), NS.DraftRun() and 1 or 0
    local pickupRuns = #select(4, NS.HistoryState())
    NS.SetViewAll(true)
    NS.UI.RefreshAll()
    FlushTimers()
    local _, sel, _, runs = NS.HistoryState()
    local groups, raidRun, pickRun = {}, nil, nil
    for _, r in ipairs(runs) do
        groups[r.group] = true
        if not r.draft and r.group ~= NS.PICKUP then raidRun = raidRun or r end
        if not r.draft and r.group == NS.PICKUP then pickRun = pickRun or r end
    end
    local showDD
    for _, f in ipairs(ALL_FRAMES()) do
        local t = rawget(f, "text")
        if t and rawget(f, "Refresh") and t.GetText and t:GetText() == ("All  (%d)"):format(total) then showDD = f end
    end
    Check(NS.ViewAll() and #runs == total + draft and #runs > pickupRuns and Count(groups) >= 2 and raidRun and pickRun and showDD ~= nil,
        "all: the list holds every group's sessions, and the dropdown says All (" .. #runs .. " of " .. total .. ")")
    local function ClickRun(run)
        for _, row in ipairs(runList.rows) do
            if row.item == run then
                row:Click("LeftButton")
                FlushTimers()
                return row
            end
        end
    end
    local row = ClickRun(raidRun)
    Check(row and NS.ViewAll() and NS.ViewGroup().id == raidRun.group and select(2, NS.HistoryState()) == raidRun
        and row.cells.tag:GetText():find(NS.Group(raidRun.group).name, 1, true), "all: picking a group's session makes that group the window's, and its line names the group")
    ClickRun(pickRun)
    Check(NS.ViewAll() and NS.ViewGroup().pickup and #select(4, NS.HistoryState()) == total + draft, "all: picking a pick-up run goes back to pick-up, the list stays whole")
    NS.SetViewGroup(raidRun.group)
    FlushTimers()
    _, sel, _, runs = NS.HistoryState()
    local only = true
    for _, r in ipairs(runs) do
        if r.group ~= raidRun.group then only = false end
    end
    Check(not NS.ViewAll() and only and runs[1].summary, "all: picking a group in the dropdown lists that group alone again")
    NS.SetViewAll(true)
    FlushTimers()
    NS.DeleteGroup(lg.id)
    NS.SetViewGroup(NS.PICKUP)
    FlushTimers()
    Check(not NS.ViewAll() and NS.ViewGroup().pickup, "all: switched off by picking Pick-up runs")
    LootLedgerFrame:Hide()
end

---------------------------------------------------------
--  The order of the groups, and a rare spawn seen in a fight
---------------------------------------------------------
do
    local a, b = NS.NewGroup("Order A"), NS.NewGroup("Order B")
    FlushTimers()
    local n = #NS.Groups()
    Check(NS.GroupPlace(a.id) == n - 1 and NS.GroupPlace(b.id) == n and select(2, NS.GroupPlace(b.id)) == n
        and NS.MoveGroup(b.id, 1) == false and NS.MoveGroup(-5, 1) == false, "order: a new group is last, and the last goes no further down")
    NS.ShowMembers(b)
    FlushTimers()
    local parts = select(6, NS.MembersState())
    Check(parts.moveUp == nil and parts.moveDown == nil and NS.GroupMenu() == nil, "order: no arrows; the list is not there until opened")
    parts.pick:Click("LeftButton")
    local gm = NS.GroupMenu()
    local function Names()
        local out = {}
        for i, row in ipairs(gm.rows) do
            if row:IsShown() then out[#out + 1] = row.group.name end
        end
        return table.concat(out, ",")
    end
    Check(gm and gm:IsShown() and not FindMenu():IsShown() and gm.rows[n].group == b and gm.rows[n - 1].group == a and gm.rows[n].grip
        and gm.rows[n].sel:IsShown() and not gm.rows[n - 1].sel:IsShown() and gm.rows[n].text:GetText():find("Order B", 1, true)
        and gm:GetHeight() == n * 22 + 4, "order: the Groups tab's list has a line for each group, with a handle, the one shown marked")
    TIP = {}
    gm.rows[n].grip:GetScript("OnEnter")(gm.rows[n].grip)
    Check(TIP[1] == "Drag to reorder.", "order: the handle says what it is for")
    TIP = nil
    -- dragging the last one up by its handle
    gm.rows[n].grip:GetScript("OnMouseDown")(gm.rows[n].grip)
    Check(gm.drag == b.id and gm:IsShown(), "order: a press on the handle picks the group up")
    gm:DragOver(n - 1)
    Check(NS.GroupPlace(b.id) == n - 1 and NS.GroupPlace(a.id) == n and gm.rows[n - 1].group == b and gm.rows[n].group == a
        and gm.rows[n - 1].sel:IsShown() and not gm.rows[n].sel:IsShown() and gm:IsShown(),
        "order: over another line it takes that place, and the list stays open (" .. Names() .. ")")
    gm:DragOver(n - 1)
    Check(NS.GroupPlace(b.id) == n - 1, "order: nothing moves while the cursor stays on its line")
    gm:DragOver(1)
    Check(NS.GroupPlace(b.id) == 1 and gm.rows[1].group == b and gm.rows[n].group == a, "order: all the way up in one drag")
    gm:DragOver(-3)
    gm:DragOver(99)
    Check(NS.GroupPlace(b.id) == n and gm.rows[n].group == b, "order: past the ends is the first or the last place")
    gm:DragOver(n - 1)
    gm.rows[n].grip:GetScript("OnMouseUp")(gm.rows[n].grip)
    Check(gm.drag == nil and gm:IsShown() and NS.GroupPlace(b.id) == n - 1 and select(2, NS.MembersState()) == b and gm.rows[n - 1].sel:IsShown(),
        "order: let go, it stays there, the list still open and the group shown the same")
    gm:DragOver(1)
    Check(NS.GroupPlace(b.id) == n - 1, "order: nothing is dragged once let go")
    local all = NS.AllGroups()
    Check(all[1].pickup and all[#all] == a and all[#all - 1] == b, "order: so does every other list, pick-up runs still first")
    -- a click on a line picks that group and closes the list
    gm.rows[n]:Click("LeftButton")
    FlushTimers()
    Check(not gm:IsShown() and select(2, NS.MembersState()) == a and parts.pick.text:GetText():find("Order A", 1, true), "order: a click on a line picks the group")
    parts.pick:Click("LeftButton")
    Check(gm:IsShown() and gm.rows[n].sel:IsShown(), "order: opened again")
    parts.pick:Click("LeftButton")
    Check(not gm:IsShown(), "order: and a second click closes it")
    Check(NS.MoveGroupTo(b.id, n - 1) == false and NS.MoveGroupTo(-5, 1) == false and NS.MoveGroupTo(b.id, 1) == true and NS.GroupPlace(b.id) == 1,
        "order: a group can be put at any place")
    NS.DeleteGroup(a.id)
    NS.DeleteGroup(b.id)
    FlushTimers()
    LootLedgerFrame:Hide()
end

---------------------------------------------------------
--  Saved data, written the way the game writes it
---------------------------------------------------------
-- the instance's own boss order, the bosses not killed, rares, and sessions of several instances
do
    NS.ENCOUNTERS = REAL_ENCOUNTERS
    local keep = ForeverDungeonJournal_NS
    ForeverDungeonJournal_NS = nil
    local _, _, _, _, grid = NS.HistoryState()
    local function Names(run)
        grid:SetRun(run)
        local t = {}
        for i, col in ipairs(grid.cols) do t[i] = (col.trash and "Trash" or col.name) .. (col.missing and "-" or "") end
        return table.concat(t, ", ")
    end
    Check(#NS.ENCOUNTERS[229] == 14 and NS.ENCOUNTERS[229][1][1] == 267 and NS.ENCOUNTERS[229][13][2] == "General Drakkisath"
        and NS.ENCOUNTERS[409][10][2] == "Ragnaros" and type(NS.ENCOUNTERS_BUILD) == "string", "order: the game's encounter table is shipped")
    -- killed out of order, with a rare the game doesn't list
    local brs = { group = 0, inst = "Blackrock Spire", map = 229, roster = { Ann = "MAGE" },
        bosses = { { id = 3063, name = "Warchief Rend Blackhand", t = 0 }, { id = 267, name = "Highlord Omokk", t = 0 },
            { id = 77001, name = "Jed Runewatcher", t = 0 }, { id = 3068, name = "The Beast", t = 0 } },
        loot = { { item = 70001, name = "Rend Thing", q = 4, to = "Ann", src = "boss", boss = 1, t = 0 },
            { item = 70002, name = "Jed Thing", q = 4, to = "Ann", src = "boss", boss = 3, t = 0 },
            { item = 70003, name = "Trash Thing", q = 4, to = "Ann", src = "trash", t = 0 } } }
    local got = Names(brs)
    Check(got == "Highlord Omokk, Shadow Hunter Vosh'gajin-, War Master Voone-, Mother Smolderweb-, Urok Doomhowl-, Quartermaster Zigris-, "
        .. "Halycon-, Gizrul the Slavener-, Overlord Wyrmthalak-, Pyroguard Emberseer-, Warchief Rend Blackhand, The Beast, "
        .. "General Drakkisath-, Lord Valthalak-, Jed Runewatcher, Trash",
        "order: the instance's bosses in its order, killed or not, a rare after them, then trash (" .. got .. ")")
    Check(grid.top == 0 and grid.colCount == 16, "order: one instance of one part has no bracket, and all 16 columns are on screen")
    local cells = grid.rows[1].cells
    Check(cells[11].icons[1].e.item == 70001 and cells[15].icons[1].e.item == 70002 and cells[16].icons[1].e.item == 70003
        and not (cells[2].icons[1] and cells[2].icons[1]:IsShown()) and grid.people[1].kept == 3, "order: drops are under their own boss wherever it stands")
    Check(grid.heads[2].text:GetText():find("|cff666666", 1, true) and not grid.heads[1].text:GetText():find("|cff666666", 1, true),
        "order: a boss not killed has its name in grey")
    TIP = {}
    grid.heads[2]:GetScript("OnEnter")(grid.heads[2])
    Check(TIP[1] == "Shadow Hunter Vosh'gajin" and TIP[2] == "Not killed" and not TIP[3], "order: its tooltip says it wasn't killed")
    TIP = nil
    local sec = {}
    for i, s in ipairs(NS.Sections(brs)) do sec[i] = s.boss and s.boss.name or "Trash" end
    Check(table.concat(sec, ", ") == "Highlord Omokk, Warchief Rend Blackhand, The Beast, Jed Runewatcher, Trash",
        "order: the list and the copied table follow the same order, kills only (" .. table.concat(sec, ", ") .. ")")
    -- a kill recorded under an ID the table doesn't have is the boss of that name
    brs.bosses[5] = { id = 99999, name = "General Drakkisath", t = 0 }
    got = Names(brs)
    Check(#grid.cols == 16 and grid.cols[13].boss == brs.bosses[5] and grid.cols[15].name == "Jed Runewatcher",
        "order: a kill under an unknown ID takes the place of the boss of its name")
    brs.bosses[5] = nil

    -- with Dungeon Journal: the instance's parts
    local LBRS, UBRS = "Lower Blackrock Spire", "Upper Blackrock Spire"
    local function B(name, npc) return { name = name, npcID = npc } end
    ForeverDungeonJournal_NS = {
        DB = {
            [LBRS] = { bosses = { B("Highlord Omokk", 9196), B("Shadow Hunter Vosh'gajin", 9236), B("War Master Voone", 9237), B("Mother Smolderweb", 10596),
                B("Urok Doomhowl", 10584), B("Quartermaster Zigris", 9736), B("Halycon", 10220), B("Gizrul the Slavener", 10268), B("Overlord Wyrmthalak", 9568) } },
            [UBRS] = { bosses = { B("Pyroguard Emberseer", 9816), B("Jed Runewatcher", 10509), B("Warchief Rend Blackhand", 10429), B("The Beast", 10430),
                B("General Drakkisath", 10363), B("Lord Valthalak", 16042) } },
        },
        DUNGEON_SEARCH_ALIASES = { [LBRS] = { "lbrs" }, [UBRS] = { "ubrs" } },
    }
    got = Names(brs)
    Check(got == "Highlord Omokk, Shadow Hunter Vosh'gajin-, War Master Voone-, Mother Smolderweb-, Urok Doomhowl-, Quartermaster Zigris-, "
        .. "Halycon-, Gizrul the Slavener-, Overlord Wyrmthalak-, Pyroguard Emberseer-, Warchief Rend Blackhand, The Beast, "
        .. "General Drakkisath-, Lord Valthalak-, Jed Runewatcher, Trash", "parts: lower before upper though upper was killed first (" .. got .. ")")
    local lower, upper = grid.wings[1], grid.wings[2]
    Check(grid.top == 14 and lower:IsShown() and upper:IsShown() and not (grid.wings[3] and grid.wings[3]:IsShown())
        and lower.text:GetText() == "LBRS" and upper.text:GetText() == "UBRS", "parts: a bracket over each")
    Check(lower.count == 1 and lower.total == 9 and upper.count == 3 and upper.total == 6 and grid.cols[15].part == grid.cols[14].part
        and grid.cols[16].part == nil, "parts: the rare is the last of its own part, trash is outside both")
    TIP = {}
    lower:GetScript("OnEnter")(lower)
    Check(TIP[1] == LBRS and TIP[2] == "1 of 9 bosses killed", "parts: the bracket's tooltip counts kills out of the part's bosses")
    TIP = nil
    -- only the upper half was run: the lower half isn't a list of skipped bosses
    local omokk = table.remove(brs.bosses, 2)
    brs.loot = {}
    got = Names(brs)
    Check(got == "Pyroguard Emberseer-, Warchief Rend Blackhand, The Beast, General Drakkisath-, Lord Valthalak-, Jed Runewatcher, Trash" and grid.top == 0,
        "parts: a part with no kill is left out, and one part alone has no bracket (" .. got .. ")")
    -- nothing killed yet: every boss of the instance
    brs.bosses = {}
    Names(brs)
    Check(#grid.cols == 15 and grid.cols[1].missing and grid.cols[14].missing and grid.cols[15].trash and grid.top == 14,
        "parts: before the first kill every boss is listed")
    ForeverDungeonJournal_NS = nil

    -- an instance that is in the table under several difficulties, each with its own IDs
    local bfd = { group = 0, inst = "Blackfathom Deeps", map = 48, roster = { Ann = "MAGE" }, bosses = {}, loot = {} }
    got = Names(bfd)
    Check(got == "Ghamoo-ra-, Lady Sarevess-, Geilhast-, Lorgus Jett-, Old Serra'kis-, Twilight Lord Kelris-, Aku'mai-, Trash",
        "difficulties: each boss once, from the ordinary rows (" .. got .. ")")
    bfd.bosses[1] = { id = 2763, name = "Geilhast", t = 0 }
    got = Names(bfd)
    Check(got == "Ghamoo-ra-, Lady Sarevess-, Geilhast, Lorgus Jett-, Old Serra'kis-, Twilight Lord Kelris-, Aku'mai-, Trash",
        "difficulties: a kill of another difficulty uses that difficulty's rows (" .. got .. ")")
    bfd.bosses[1] = { id = 2915, name = "Lady Sarevess", t = 0 }
    bfd.bosses[2] = { id = 2697, name = "Ghamoo-ra", t = 0 }
    Names(bfd)
    Check(#grid.cols == 8 and grid.cols[1].name == "Baron Aquanis" and grid.cols[2].boss == bfd.bosses[2] and grid.cols[3].boss == bfd.bosses[1],
        "difficulties: a boss's other IDs are still that boss")
    -- an instance the table doesn't have: kill order, as before
    local odd = { group = 0, inst = "Nowhere", map = 99999, roster = { Ann = "MAGE" },
        bosses = { { id = 2, name = "Second", t = 0 }, { id = 1, name = "First", t = 0 } }, loot = {} }
    Check(Names(odd) == "Second, First, Trash", "order: an instance the table doesn't have keeps its kill order")

    -- sessions of different instances made one
    local og = NS.NewGroup("Order")
    NOW = NOW + 86400
    local a = NS.NewRun({ group = og.id, inst = "Blackrock Spire", map = 229, kind = "party" })
    a.roster = { ["Ann One"] = "MAGE" }
    a.bosses[1] = { id = 3063, name = "Warchief Rend Blackhand", t = NOW }
    a.loot[1] = { item = 12590, name = "Felstriker", q = 4, to = "Ann One", src = "boss", boss = 1, t = NOW }
    a.loot[2] = { item = 70010, name = "Spire Trash", q = 4, to = "Ann One", src = "trash", t = NOW }
    NOW = NOW + 3600
    local b = NS.NewRun({ group = og.id, inst = "Ragefire Chasm", map = 389, kind = "party" })
    b.bosses[1] = { id = 88001, name = "Taragaman the Hungerer", t = NOW }
    b.loot[1] = { item = 70011, name = "Chasm Thing", q = 4, to = "Ann One", src = "boss", boss = 1, t = NOW }
    b.loot[2] = { item = 70012, name = "Chasm Trash", q = 4, to = "Ann One", src = "trash", t = NOW }
    Check(NS.CanCombine(a, b) and NS.CanCombine(b, a) and not NS.CanCombine(a, a), "combine: sessions of different instances can be combined")
    local kept = NS.CombineRuns(b, a)
    FlushTimers()
    Check(kept == a and #NS.Runs(og.id) == 1 and a.also and #a.also == 1 and a.also[1].inst == "Ragefire Chasm" and a.also[1].map == 389
        and a.bosses[2].inst == "Ragefire Chasm" and a.bosses[2].map == 389 and a.bosses[1].inst == nil and a.loot[3].boss == 2
        and a.loot[4].inst == "Ragefire Chasm" and a.loot[2].inst == nil and a.inst == "Blackrock Spire",
        "combine: the earlier session keeps its instance and lists the other; what came in says where it is from")
    Check(NS.RunName(a) == "Blackrock Spire + Ragefire Chasm", "combine: the session is named for both")
    got = Names(a)
    Check(got == "Highlord Omokk-, Shadow Hunter Vosh'gajin-, War Master Voone-, Mother Smolderweb-, Urok Doomhowl-, Quartermaster Zigris-, "
        .. "Halycon-, Gizrul the Slavener-, Overlord Wyrmthalak-, Pyroguard Emberseer-, Warchief Rend Blackhand, The Beast-, "
        .. "General Drakkisath-, Lord Valthalak-, Trash, Oggleflint-, Taragaman the Hungerer, Jergosh the Invoker-, Bazzalan-, Trash",
        "combine: each instance's bosses in its own order, each with its trash (" .. got .. ")")
    local spire, chasm = grid.wings[1], grid.wings[2]
    Check(grid.top == 14 and spire:IsShown() and chasm:IsShown() and spire.text:GetText() == "Blackrock Spire" and chasm.text:GetText() == "Ragefire Chasm"
        and grid.cols[15].part == grid.cols[1].part and grid.cols[16].part ~= grid.cols[15].part and grid.cols[20].part == grid.cols[16].part
        and spire.count == 1 and spire.total == 14 and chasm.count == 1 and chasm.total == 4,
        "combine: a bracket over each instance's columns, its trash included")
    for i, p in ipairs(grid.people) do
        if p.name == "Ann One" then cells = grid.rows[i].cells end
    end
    Check(grid.colCount == 20 and cells[11].icons[1].e.item == 12590 and cells[15].icons[1].e.item == 70010 and cells[17].icons[1].e.item == 70011
        and cells[20].icons[1].e.item == 70012, "combine: each instance's trash drops are in its own trash column")
    TIP = {}
    grid.heads[17]:GetScript("OnEnter")(grid.heads[17])
    Check(TIP[1] == "Taragaman the Hungerer" and TIP[2] == "Ragefire Chasm", "combine: a column's tooltip names its instance")
    TIP = nil
    local text = NS.TableText({ a })
    Check(text:find("Ragefire Chasm\tBoss\tTaragaman the Hungerer", 1, true) and text:find("Ragefire Chasm\tTrash", 1, true)
        and text:find("Blackrock Spire\tBoss\tWarchief Rend Blackhand", 1, true), "combine: the copied table has each drop's own instance")
    -- a third one of an instance it already holds: same bracket, same trash
    NOW = NOW + 3600
    local c = NS.NewRun({ group = og.id, inst = "Ragefire Chasm", map = 389, kind = "party" })
    c.bosses[1] = { id = 88002, name = "Bazzalan", t = NOW }
    c.bosses[2] = { id = 88001, name = "Taragaman the Hungerer", t = NOW }
    c.loot[1] = { item = 70013, name = "More Chasm Trash", q = 4, to = "Ann One", src = "trash", t = NOW }
    kept = NS.CombineRuns(a, c)
    FlushTimers()
    got = Names(a)
    Check(kept == a and #a.also == 1 and #a.bosses == 3 and a.bosses[3].inst == "Ragefire Chasm" and a.loot[5].inst == "Ragefire Chasm"
        and #grid.cols == 20 and grid.cols[19].boss == a.bosses[3] and not grid.cols[17].missing,
        "combine: a further session of an instance already in it joins that instance; a boss both have is one column")
    -- not with the session being recorded
    Enter({ name = "Stratholme", kind = "party", map = 329 })
    Kill(88003, "Timmy the Cruel")
    local live = NS.CurrentRun()
    Check(live and live.inst == "Stratholme" and not NS.CanCombine(a, live) and NS.CombineRuns(a, live) == nil,
        "combine: not across instances with the session still being recorded")
    Enter(nil)
    NS.DeleteRun(live)
    NS.DeleteRun(a)
    NS.DeleteGroup(og.id)
    ForeverDungeonJournal_NS = keep
    NS.RefreshHistory()
    FlushTimers()
end

-- the calendar's art: a raid's loading screen behind its day, its icon on its line
do
    Check(NS.ART[409] and NS.ART[409][1] == 131851 and NS.ART[409][2] == 136346 and NS.ART_NAMES["molten core"] == 409
        and NS.ART_KIND.raid == 136351 and NS.ART[2994][2] == 0 and NS.ART[2994][3] == true, "art: the art table is shipped")
    local bg, icon, wide = NS.InstanceArt("Molten Core", "raid")
    Check(bg == 131851 and icon == 136346 and wide == false, "art: an instance has its loading screen and its own icon")
    bg, icon, wide = NS.InstanceArt("Alcaz Prison", "dungeon")
    Check(bg == 7963734 and icon == NS.ART_KIND.dungeon and wide == true, "art: one without an icon of its own gets the plain dungeon one")
    bg, icon = NS.InstanceArt("Lower Blackrock Spire", "dungeon")
    Check(bg == NS.ART[229][1] and icon == NS.ART[229][2] and NS.InstanceMap("Stratholme: Living") == 329,
        "art: a part of an instance has the instance's art")
    bg, icon = NS.InstanceArt("Guild meeting", "raid")
    Check(bg == nil and icon == NS.ART_KIND.raid and NS.InstanceArt(false, "other") == nil and NS.InstanceMap("Guild meeting") == nil,
        "art: a placeholder has no picture, only its kind's icon")
    Check(select(2, NS.InstanceArt("Onyxia's Lair", "raid")) == 329121 and select(2, NS.InstanceArt("Zul'Farrak", "dungeon")) ~= NS.ART_KIND.dungeon,
        "art: an icon file not named after its instance is still found")
    local ag = NS.NewGroup("Artists")
    local day = NS.DayOf() + 3
    local p1 = NS.AddPlan(ag.id, { kind = "raid", inst = "Molten Core" }, day, 20, 0, 0)
    NS.ShowCalendar(ag.id, day)
    FlushTimers()
    local _, ccells = NS.CalendarState()
    local cell
    for _, c in ipairs(ccells) do
        if c.day == day then cell = c end
    end
    Check(cell and cell.art:IsShown() and cell.artOf == 131851 and cell.lines[1].icon:IsShown()
        and cell.lines[1].iconOf == 136346, "calendar: the day shows the raid's picture and its line the raid's icon")
    local other
    for _, c in ipairs(ccells) do
        if c.day == day + 1 then other = c end
    end
    Check(other and not other.art:IsShown() and not other.lines[1].icon:IsShown(), "calendar: a day with nothing planned has no picture")
    db.calendarArt = false
    NS.Changed()
    FlushTimers()
    Check(not cell.art:IsShown() and not cell.lines[1].icon:IsShown() and cell.lines[1]:IsShown(), "calendar: the art can be switched off")
    db.calendarArt = true

    -- a placeholder: its note says what the art is
    Check(NS.ART_SCREENS.hyjal == 131847 and NS.ART_ICONS.hyjalpast == 136341 and NS.ART_SCREENS.kalimdorwide == nil,
        "art: the pictures are also shipped by their file's name")
    bg, icon, wide = NS.PlanArt({ kind = "raid", note = "Hyjal - 20man" })
    Check(bg == 131847 and icon == 136341 and wide == false,
        "art: a placeholder gets the pictures named after a word of its note (" .. tostring(bg) .. ", " .. tostring(icon) .. ")")
    bg, icon, wide = NS.PlanArt({ kind = "raid", inst = "Hyjal Summit" })
    Check(bg == 131847 and icon == 136341 and wide == false, "art: a picked raid the game has no pictures for gets the ones named after a word of its name")
    bg, icon = NS.PlanArt({ kind = "raid", inst = "Somewhere New" })
    Check(bg == nil and icon == NS.ART_KIND.raid, "art: and the plain raid icon when there are none")
    bg, icon = NS.PlanArt({ kind = "raid", inst = "Molten Core" })
    Check(bg == 131851 and icon == 136346, "art: a picked raid with pictures of its own keeps them")
    bg, icon = NS.PlanArt({ kind = "raid", note = "maybe Molten Core" })
    Check(bg == 131851 and icon == 136346, "art: a placeholder whose note names an instance has that instance's art")
    bg, icon = NS.PlanArt({ kind = "raid", note = "Onyxia if we have time" })
    Check(bg == NS.ART[249][1] and icon == 329121, "art: one word of an instance's name is enough when no other instance has it")
    ;(function()
        local crop
        Check(NS.ART[249][4] == "raid" and NS.ART[2817][4] == "dungeon" and NS.ART_BARE["the barrow deeps"] == "raid" and NS.ART_BARE["hyjal summit"] == "raid"
            and NS.ART_BARE["onyxia's lair"] == nil, "art: the data says what each instance is, and names the ones the game has no pictures for")
        bg, icon, wide, crop = NS.PlanArt({ kind = "raid", note = "Barrow - 10man" })
        Check(bg == nil and icon == NS.ART_KIND.raid and crop == nil, "art: a raid's note is not matched to a dungeon that shares a word with a raid (" .. tostring(bg) .. ")")
        bg = NS.PlanArt({ kind = "dungeon", note = "Barrow den run" })
        Check(bg == NS.ART[2817][1], "art: the same word in a dungeon's note is that dungeon")
        bg, icon = NS.PlanArt({ kind = "raid", note = "Gnomeregan 10man" })
        Check(bg == NS.ART[90][1] and icon == NS.ART[90][2], "art: a raid's note still finds a dungeon when no raid has the word")
        bg, icon = NS.PlanArt({ kind = "raid", note = "Hyjal - 20man" })
        Check(bg == 131847 and icon == 136341, "art: Hyjal keeps the game's pictures named after it")
        bg, icon = NS.PlanArt({ kind = "raid", inst = "Nightmare Grove" })
        local bg3, icon3 = NS.PlanArt({ kind = "raid", inst = "Scarlet Enclave" })
        Check(bg == nil and icon == NS.ART_KIND.raid and bg3 == nil and icon3 == NS.ART_KIND.raid and NS.ART_ICONS.nightmareofshekzeer and NS.ART_SCREENS.scarlethalls,
            "art: a raid never borrows the picture of another instance whose file only starts with the same word")
        -- the Dungeon Journal addon's pictures, for what the game has none for
        local keep = ForeverDungeonJournal_NS
        ForeverDungeonJournal_NS = {
            RAIDS = { { page = "Barrow Deeps", art = "Media\\BarrowDeepsHome" }, { page = "Hyjal Summit", art = "Media\\HyjalSummitHome" },
                { page = "Onyxia's Lair", art = "Media\\OnyxiasLairHome" } },
            DUNGEON_HOME_ART = { ["Alcaz Prison"] = "Media\\AlcazPrisonHome", ["Onyxia's Lair"] = "Media\\Twice" },
            DUNGEON_HOME_TEXCOORD = { ["Alcaz Prison"] = { 0, 1, 0.06, 0.94 } },
        }
        bg, icon, wide, crop = NS.PlanArt({ kind = "raid", note = "Barrow - 10man" })
        Check(bg == "Media\\BarrowDeepsHome" and icon == bg and wide == false and crop and crop[1] > 0.16 and crop[2] < 0.84 and crop[3] == 0 and crop[4] == 1,
            "art: Barrow Deeps has the Dungeon Journal's picture, as an icon the middle of it (" .. tostring(icon) .. ")")
        local bg2, icon2, _, crop2 = NS.PlanArt({ kind = "raid", inst = "The Barrow Deeps" })
        Check(bg2 == bg and icon2 == icon and crop2 == crop, "art: the same when it is picked from the list, with or without \"The\"")
        bg, icon, wide, crop = NS.PlanArt({ kind = "raid", note = "Onyxia 40man" })
        Check(bg == NS.ART[249][1] and icon == 329121 and crop == nil, "art: the game's own pictures come first (Onyxia)")
        Check(icon ~= icon2, "art: Onyxia and Barrow Deeps have different icons")
        bg, icon, wide, crop = NS.PlanArt({ kind = "raid", inst = "Hyjal Summit" })
        Check(bg == 131847 and icon == 136341 and crop == nil, "art: and the game's pictures by name (Hyjal Summit)")
        bg, icon, wide, crop = NS.PlanArt({ kind = "dungeon", inst = "Alcaz Prison" })
        Check(bg == NS.ART[2994][1] and wide == true and icon == "Media\\AlcazPrisonHome" and crop and crop[3] == 0.06 and crop[4] == 0.94,
            "art: a dungeon with a loading screen and no icon gets the journal's picture as its icon")
        bg, icon = NS.PlanArt({ kind = "raid", inst = "Somewhere New" })
        Check(bg == nil and icon == NS.ART_KIND.raid, "art: what neither knows keeps the plain icon")
        -- on the calendar: the line's icon is that picture
        local ag2 = NS.NewGroup("Icon Group")
        local day = NS.DayNum(2027, 3, 3)
        local bp = NS.AddPlan(ag2.id, { kind = "raid", note = "Barrow - 10man" }, day, 20, 0, 0)
        NS.ShowCalendar(ag2.id, day)
        FlushTimers()
        local _, cc, dl = NS.CalendarState()
        local line
        for _, c in ipairs(cc) do
            if c.day == day then line = c.lines[1] end
        end
        Check(line and line.iconOf == "Media\\BarrowDeepsHome" and line.icon:IsShown() and dl.rows[1].iconOf == "Media\\BarrowDeepsHome",
            "art: the calendar shows it, in the day and in the day's list")
        NS.RemovePlan(bp)
        NS.DeleteGroup(ag2.id)
        FlushTimers()
        ForeverDungeonJournal_NS = keep
    end)()
    bg, icon = NS.PlanArt({ kind = "raid", note = "Blackrock, which one is open" })
    Check(bg == nil and icon == NS.ART_KIND.raid, "art: a word several instances share picks none of them")
    bg, icon = NS.PlanArt({ kind = "raid", note = "x" })
    local b2, i2 = NS.PlanArt({ kind = "other", note = "Guild meeting" })
    local b3, i3 = NS.PlanArt({ kind = "raid" })
    Check(bg == nil and icon == NS.ART_KIND.raid and b2 == nil and i2 == nil and b3 == nil and i3 == NS.ART_KIND.raid,
        "art: a note that names nothing has no picture, only its kind's icon")
    bg, icon = NS.PlanArt({ kind = "raid", inst = "Molten Core", note = "Hyjal after" })
    Check(bg == 131851 and icon == 136346, "art: a picked instance's art is its own, whatever the note says")

    local p2 = NS.AddPlan(ag.id, { kind = "raid", note = "Hyjal - 20man" }, day, 21, 0, 0)
    NS.ShowCalendar(ag.id, day)
    FlushTimers()
    local dlist
    _, ccells, dlist = NS.CalendarState()
    for _, c in ipairs(ccells) do
        if c.day == day then cell = c end
    end
    Check(cell.lines[2]:IsShown() and cell.lines[2].icon:IsShown() and cell.lines[2].iconOf == 136341 and cell.artOf == 131851,
        "calendar: a placeholder's line has its note's icon, and the day keeps its first raid's picture")
    Check(#dlist.data == 2 and dlist.rows[1].icon:IsShown() and dlist.rows[1].iconOf == 136346
        and dlist.rows[2].icon:IsShown() and dlist.rows[2].iconOf == 136341,
        "calendar: the day's list has each raid's icon in front of its line")
    NS.RemovePlan(p1)
    NS.Changed()
    FlushTimers()
    Check(cell.art:IsShown() and cell.artOf == 131847 and cell.lines[1].iconOf == 136341,
        "calendar: a placeholder's picture is behind its day")
    db.calendarArt = false
    NS.Changed()
    FlushTimers()
    Check(not cell.art:IsShown() and not dlist.rows[1].icon:IsShown() and dlist.rows[1]:IsShown(),
        "calendar: with the art off the day's list has no icons")
    db.calendarArt = true
    NS.RemovePlan(p2)
    NS.DeleteGroup(ag.id)
    FlushTimers()
    LootLedgerFrame:Hide()
end

-- several sessions selected together, and their menu
do
    local cg = NS.NewGroup("Combiners")
    NOW = NOW + 86400
    local a = NS.NewRun({ group = cg.id, inst = "Blackrock Spire", map = 229, kind = "party" })
    a.bosses[1] = { id = 3063, name = "Warchief Rend Blackhand", t = NOW }
    a.loot[1] = { item = 12590, name = "Felstriker", q = 4, to = "Ann One", src = "boss", boss = 1, t = NOW }
    NOW = NOW + 60
    local b = NS.NewRun({ group = cg.id, inst = "Blackrock Spire", map = 229, kind = "party" })
    b.bosses[1] = { id = 3068, name = "The Beast", t = NOW }
    b.loot[1] = { item = 12731, name = "Pristine Hide of the Beast", q = 4, to = "Bea Two", src = "boss", boss = 1, t = NOW }
    NOW = NOW + 60
    local c = NS.NewRun({ group = cg.id, inst = "Blackrock Spire", map = 229, kind = "party" })
    c.bosses[1] = { id = 3069, name = "General Drakkisath", t = NOW }
    NOW = NOW + 60
    local other = NS.NewRun({ group = cg.id, inst = "Stratholme", map = 329, kind = "party" })
    NS.ShowHistory("loot")
    NS.SetViewGroup(cg.id)
    FlushTimers()
    local _, _, _, hruns = NS.HistoryState()
    local row = {}
    for i, r in ipairs(hruns) do row[r] = runList.rows[i] end
    local function Held(key, fn)
        local wasShift, wasCtrl = IsShiftKeyDown, IsControlKeyDown
        if key == "shift" then IsShiftKeyDown = function() return true end else IsControlKeyDown = function() return true end end
        fn()
        IsShiftKeyDown, IsControlKeyDown = wasShift, wasCtrl
    end
    local function Picked() return select(8, NS.HistoryState()) end
    local function Values()
        local v = {}
        for _, item in ipairs(FindMenu().data) do v[#v + 1] = tostring(item.value) end
        return table.concat(v, " ")
    end
    row[a]:Click("LeftButton")
    Check(#Picked() == 1 and Picked()[1] == a and select(9, NS.HistoryState()):GetText() == "Sessions", "select: a click selects one session")
    row[a]:Click("RightButton")
    Check(Values():find("copy", 1, true) and Values():find("hint", 1, true) and not Values():find("combine", 1, true),
        "select: one session's menu says how to combine (" .. Values() .. ")")
    NS.UI.CloseMenu()
    Held("shift", function() row[other]:Click("LeftButton") end)
    Check(#Picked() == 4 and select(2, NS.HistoryState()) == other and row[b].multi:IsShown() and not row[other].multi:IsShown()
        and select(9, NS.HistoryState()):GetText():find("4 selected", 1, true), "select: Shift-click takes every session from the first to this one")
    row[b]:Click("RightButton")
    Check(#Picked() == 4 and Values():find("^combine copy") and Values():find("delete", 1, true),
        "select: sessions of different instances can be combined too (" .. Values() .. ")")
    NS.UI.CloseMenu()
    Held("ctrl", function() row[other]:Click("LeftButton") end)
    Check(#Picked() == 3 and Picked()[1] == a and Picked()[3] == c and select(2, NS.HistoryState()) ~= other, "select: Ctrl-click takes one away again")
    Held("ctrl", function() row[other]:Click("LeftButton") end)
    Held("ctrl", function() row[other]:Click("LeftButton") end)
    Check(#Picked() == 3, "select: and adds it, and takes it away")
    row[c]:Click("LeftButton")
    Check(#Picked() == 1 and Picked()[1] == c and not row[a].multi:IsShown(), "select: a plain click is back to one")
    Held("shift", function() row[a]:Click("LeftButton") end)
    Check(#Picked() == 3 and Picked()[1] == a and Picked()[2] == b and Picked()[3] == c, "select: a range the other way, oldest first")
    row[b]:Click("RightButton")
    Check(Values():find("^combine copy"), "select: three sessions of one instance can be combined (" .. Values() .. ")")
    ACCEPT_POPUPS = true
    FindMenu().onPick("combine")
    NS.UI.CloseMenu()
    FlushTimers()
    local _, hsel = NS.HistoryState()
    Check(hsel == a and #a.bosses == 3 and a.bosses[2].name == "The Beast" and a.bosses[3].name == "General Drakkisath" and #a.loot == 2
        and a.loot[2].boss == 2 and #NS.Runs(cg.id) == 2 and #Picked() == 1 and Picked()[1] == a,
        "combine: the three are one session with all the bosses, and it is the one shown")
    -- delete two at once
    _, _, _, hruns = NS.HistoryState()
    for i, r in ipairs(hruns) do row[r] = runList.rows[i] end
    row[a]:Click("LeftButton")
    Held("shift", function() row[other]:Click("LeftButton") end)
    row[a]:Click("RightButton")
    FindMenu().onPick("delete")
    NS.UI.CloseMenu()
    FlushTimers()
    Check(#NS.Runs(cg.id) == 0 and #Picked() == 0, "select: Delete takes all the selected sessions")
    NS.DeleteGroup(cg.id)
    FlushTimers()
    LootLedgerFrame:Hide()
end

---------------------------------------------------------
--  The loot master's list, rolls and trades
---------------------------------------------------------
do
    local wasRaid, wasGrouped, wasMethod = RAID, GROUPED, GetLootMethod
    local SENT, SAID, ROLLED, TRADES, USED, GIVEN = {}, {}, {}, {}, {}, {}
    local BAG, TIPS, TRADE_SLOTS = {}, {}, {}
    local MASTER = nil -- partyMaster of GetLootMethod: 0 is this player
    function GetLootMethod() return "master", MASTER, MASTER == 0 and 1 or 2 end
    function UnitIsUnit(a, b) return a == "raid1" and b == "player" end
    C_ChatInfo = { SendAddonMessage = function(prefix, msg, channel) SENT[#SENT + 1] = prefix .. "/" .. channel .. "/" .. msg end,
        RegisterAddonMessagePrefix = function() end }
    function SendChatMessage(text, channel) SAID[#SAID + 1] = channel .. ": " .. text end
    function RandomRoll(lo, hi) ROLLED[#ROLLED + 1] = lo .. "-" .. hi end
    function InitiateTrade(unit) TRADES[#TRADES + 1] = unit end
    function GetTradePlayerItemLink(i) return TRADE_SLOTS[i] end
    function GetMasterLootCandidate(slot, i) return ({ "Bob", "Alice", "Tester" })[i] end
    function GiveMasterLoot(slot, i) GIVEN[#GIVEN + 1] = slot .. ">" .. i end
    C_Container = {
        GetContainerNumSlots = function(bag) return bag == 0 and 6 or 0 end,
        GetContainerItemID = function(_, slot) return BAG[slot] end,
        UseContainerItem = function(bag, slot) USED[#USED + 1] = bag .. ":" .. slot end,
    }
    C_TooltipInfo = { GetBagItem = function(_, slot)
        local lines = {}
        for i, text in ipairs(TIPS[slot] or {}) do lines[i] = { leftText = text } end
        return { lines = lines }
    end }
    RANDOM_ROLL_RESULT = "%s rolls %d (%d-%d)"
    BIND_TRADE_TIME_REMAINING = "You may trade this item with players that were also eligible to loot this item for the next %s."
    ERR_TRADE_COMPLETE = "Trade complete."
    local me = NS.Me()
    local function Sys(text)
        FireEvent("CHAT_MSG_SYSTEM", text)
    end
    local function Addon(from, ...)
        FireEvent("CHAT_MSG_ADDON", "LootLedger", table.concat({ "1", ... }, "\t"), "RAID", from)
    end
    local function Said() return table.concat(SAID, " | ") end

    -- the tab
    RAID, GROUPED = false, false
    NS.ShowHistory("master")
    FlushTimers()
    local mpage, mlist, mrolls, mparts = NS.MasterState()
    Check(NS.TabShown("master") and mpage:IsVisible() and #mlist.data == 0 and mpage.empty:IsShown() and mparts.testClear == nil
        and mparts.status:GetText():find("Not in a group", 1, true), "master: the list is a tab of the main window, empty to begin with")
    Check(LootLedgerDB.rollTime == 20 and LootLedgerDB.rollCountdown == 5 and LootLedgerDB.rollAnnounce == true and LootLedgerDB.rollTakeAll == true, "master: its settings start on")

    -- the test items: a roll alone on this screen
    NS.RollTest()
    FlushTimers()
    local items = NS.Pending()
    local function Row(i) return mlist.rows[i] end
    Check(#items == 4 and #mlist.data == 4 and items[1].test and not mpage.empty:IsShown()
        and Row(1).text:GetText():find("Arcanist Boots", 1, true) and Row(1).text:GetText():find("test", 1, true)
        and Row(1).parts.state:GetText():find("to hand out", 1, true), "test: made-up items are put on the list")
    local bt = Row(1).parts.buttons
    Check(bt.roll.label == "Roll" and bt.winner == nil and bt.trade.label == "Trade" and bt.give.label == "Give" and bt.de.label == "Disenchant",
        "master: each item has its actions")
    Check(bt.roll.iconOf == NS.ROLL_ICON.roll and bt.roll.iconOf:find("Dice", 1, true) and bt.de.iconOf:find("GroupLoot-DE", 1, true)
        and NS.ROLL_ICON.winner == nil and bt.trade.iconOf:find("Reputation_01", 1, true) and bt.give.iconOf:find("Gift", 1, true)
        and bt.roll:GetWidth() == 26, "icons: the actions are icon buttons: dice, handshake, the disenchant symbol, gift")
    Check(bt.roll.on and bt.give.on and bt.de.on and not bt.trade.on,
        "icons: Trade waits for a winner")
    TIP = {}
    bt.trade:GetScript("OnEnter")(bt.trade)
    Check(TIP[1] == "Trade" and TIP[2] == "Click to open trade with the winner.", "icons: each says what it is when hovered")
    TIP = nil
    bt.trade:Click("LeftButton")
    Check(#TRADES == 0 and #NS.Pending() == 4, "icons: one that is greyed out does nothing")
    Check(NS.TradeTimeText(items[1]) == "|cffffffff1 h 55 m|r" and NS.TradeTimeText(items[2]) == "|cffff993325 m|r" and NS.TradeTimeText(items[3]) == "|cffff55558 m|r"
        and Row(2).parts.time:GetText() == NS.TradeTimeText(items[2]), "master: the trade time left, orange under half an hour and red under ten minutes")
    Row(1).parts.buttons.roll:Click("LeftButton")
    local s = NS.RollSession()
    local pop = NS.RollPopup()
    Check(s and s.open and s.test and s.mine and s.secs == 12 and #SENT == 0 and #SAID == 0, "test: a roll on a test item sends nothing")
    Check(pop and pop:IsShown() and LootLedgerRoll == pop and pop.name:GetText():find("Arcanist Boots", 1, true) and pop.test:GetText() == "Test roll: nothing is sent." and pop.nsTitle:GetText() == "Test roll" and pop.by:GetText() == "Loot master: " .. me
        and pop.note:GetText():find("/roll 99", 1, true) and #pop.buttons == 3 and pop.buttons[1]:GetText() == "Main spec" and pop.buttons[3]:GetText() == "Pass",
        "roll window: the item, who holds it, and Main spec, Off spec, Pass")
    Check(bt.roll.label == "End roll" and bt.roll.iconOf == NS.ROLL_ICON.stop and bt.roll.on and not Row(2).parts.buttons.roll.on
        and not bt.give.on and Row(1).parts.state:GetText():find("Rolling", 1, true)
        and mlist.selected == items[1] and mparts.info:GetText() == "Waiting for rolls.", "master: the item being rolled says so, and is the one shown on the right")
    Check(NS.StartRoll(items[2]) == false, "roll: one at a time")
    pop.buttons[1]:Click("LeftButton")
    Check(s.chose == 100 and s.myRoll and s.myRoll.pick == "Main spec" and s.myRoll.hi == 100 and s.myRoll.n >= 1 and s.myRoll.n <= 100 and #ROLLED == 0
        and not pop:IsShown() and #mrolls.data == 1 and mrolls.data[1].name == me, "test: my own roll is made up too, shows at once, and the roll window closes")
    pop.buttons[2]:Click("LeftButton")
    Check(s.chose == 100, "roll window: one answer a roll")
    FlushTimers()
    Check(NS.RollSession() == nil and items[1].rolls and items[1].rolls[1].name == me and bt.roll.label == "Re-roll" and bt.roll.iconOf == NS.ROLL_ICON.roll
        and Row(1).parts.state:GetText():find("Top: ", 1, true) and not pop:IsShown(), "roll: when the time is up the rolls stay on the item, and the window goes")
    -- give by hand, send to disenchant, trade
    NS.RollAward(items[2], "Mira Ashgrove")
    FlushTimers()
    Check(items[2].winner == "Mira Ashgrove" and Row(2).parts.state:GetText():find("given", 1, true), "give: an item can be given by hand")
    local p2 = items[2]
    PRINTED = {}
    Row(2).parts.buttons.trade:Click("LeftButton")
    FlushTimers()
    Check(#NS.Pending() == 3 and NS.Pending()[2] ~= p2 and #TRADES == 0 and table.concat(PRINTED, " | "):find("traded to Mira Ashgrove (test)", 1, true),
        "test: trading a test item just takes it off the list")
    NS.RollSendToDE(items[2])
    Check(items[2].winner ~= nil and items[2].de == true and NS.RollStateText(items[2]):find("disenchant", 1, true), "de: an item can be sent to the disenchanter")
    -- the winner picked from the rolls
    mlist.selected = items[1]
    NS.RefreshMaster()
    mrolls.rows[1]:Click("LeftButton")
    FlushTimers()
    Check(#NS.Pending() == 2 and table.concat(PRINTED, " | "):find("yours (Main spec, rolled", 1, true), "winner: an item the loot master wins is done at once")
    -- the pinned list: the same items and actions in a window of its own
    Check(NS.MasterPin() == nil and LootLedgerDB.masterPinShown == nil and mparts.pin:GetText() == "Pin the list", "pin: not there until asked for")
    mparts.pin:Click("LeftButton")
    FlushTimers()
    local pin, pinList = NS.MasterPin()
    local special = false
    for _, name in ipairs(UISpecialFrames) do
        if _G[name] == pin then special = true end
    end
    Check(pin and pin:IsShown() and LootLedgerDB.masterPinShown == true and #pinList.data == 2 and pinList.visible == 2 and not special
        and mparts.pin:GetText() == "Unpin the list" and pin:GetHeight() == 44 + 16 + 2 * 28 + 4 and pinList.rows[1].parts.buttons.roll:GetWidth() == 24,
        "pin: a window of its own with the items, as tall as they are, that Esc doesn't close")
    local prow = pinList.rows[1]
    Check(prow.parts and prow.parts.buttons.roll.label == "Re-roll" and prow.parts.buttons.de.iconOf == NS.ROLL_ICON.de and prow.parts.time:GetText() ~= ""
        and prow.text:GetWidth() == 200 and Row(1).text:GetWidth() == 280, "pin: every item keeps its actions and its trade time")
    TIP = {}
    prow.parts.buttons.roll:GetScript("OnEnter")(prow.parts.buttons.roll)
    Check(#TIP == 3 and TIP[2] == "Click to start roll." and TIP[3] == "Click again to end roll early.", "pin: the roll button's tooltip is two short lines (" .. table.concat(TIP, " | ") .. ")")
    TIP = {}
    prow.parts.buttons.de:GetScript("OnEnter")(prow.parts.buttons.de)
    Check(#TIP == 2 and TIP[1] == "Disenchant" and TIP[2] == "Click to send to the disenchanter.", "pin: and the others one")
    TIP = nil
    local function XOf(key) return select(4, prow.parts.buttons[key]:GetPoint(1)) end
    Check(XOf("give") == -2 and XOf("de") == -2 - 24 - 4 and XOf("de") > XOf("trade") and XOf("trade") == -2 - 2 * (24 + 4) and XOf("roll") == -2 - 3 * (24 + 4),
        "pin: roll, trade, disenchant, then give at the right end (" .. tostring(XOf("de")) .. ")")
    -- the disenchanter, named at the top and changed there
    local ag = NS.ActiveGroup()
    local wasPinDe = ag.de
    NS.SetRole("de", nil, nil, ag)
    FlushTimers()
    Check(pin.de and pin.de.text:GetText() == "(nobody)" and pin.deLabel:GetText() == "Disenchanter", "pin: the top says who the disenchanter is")
    pin.de:Click("LeftButton")
    local names = {}
    for i, item in ipairs(FindMenu().data) do names[i] = item.label end
    Check(FindMenu():IsShown() and names[1] == "(nobody)" and table.concat(names, ","):find("Tester Mock", 1, true), "pin: its list has nobody and the players here (" .. table.concat(names, ",") .. ")")
    FindMenu().onPick("Tester Mock")
    FlushTimers()
    Check(ag.de == "Tester Mock" and pin.de.text:GetText():find("Tester Mock|r", 1, true) and pin.de.text:GetText():sub(1, 2) == "|c",
        "pin: a pick makes them the group's disenchanter, shown in their class's colour")
    NS.SetRole("de", "Alice Dawn", nil, ag)
    FlushTimers()
    Check(ag.de == "Alice Dawn" and pin.de.text:GetText() == "Alice Dawn |cff888888(not in the group)|r", "pin: and it follows a change made elsewhere (" .. tostring(pin.de.text:GetText()) .. ")")
    FindMenu():Hide()
    pin.de:Click("LeftButton")
    FindMenu().onPick("")
    FlushTimers()
    Check(ag.de == nil and pin.de.text:GetText() == "(nobody)", "pin: nobody clears it")
    NS.SetRole("de", wasPinDe, nil, ag)
    FlushTimers()
    local tp, _, trel, tx = prow.parts.time:GetPoint(1)
    Check(tp == "RIGHT" and trel == "LEFT" and tx == -8 and prow.parts.state:GetNumPoints() == 2 and select(2, prow.parts.state:GetPoint(2)) == prow.parts.time,
        "pin: the trade time ends where the buttons begin, and the state ends where the time begins")
    LootLedgerFrame:Hide()
    Check(pin:IsShown(), "pin: it stays when the main window closes")
    local before = #NS.Pending()
    pinList.rows[2].parts.buttons.roll:Click("LeftButton")
    Check(NS.RollSession() and NS.RollSession().pid == pinList.data[2].id and pinList.rows[2].parts.buttons.roll.label == "End roll",
        "pin: a roll can be started from it")
    Check(#pinList.data == 3 and pinList.data[3].of == pinList.data[2] and pinList.data[3].note == "Waiting for rolls." and pinList.visible == 3
        and pinList.rows[3].text:GetText():find("Waiting for rolls.", 1, true) and not pinList.rows[3].parts.buttons.roll:IsShown()
        and pinList.rows[2].parts.buttons.roll:IsShown() and pinList.rows[2].text:GetText():sub(1, 12) == "|cffffd100-|"
        and pin:GetHeight() == 44 + 16 + 3 * 28 + 4, "pin: the rolls open under the item being rolled for")
    NS.RollChoose(99)
    Check(#pinList.data == 3 and pinList.data[3].r.name == me and pinList.data[3].r.pick == "Off spec" and pinList.rows[3].text:GetText():find("1.", 1, true)
        and pinList.rows[3].text:GetText():find("Tester Mock", 1, true) and pinList.rows[3].parts.state:GetText():find("Off spec", 1, true)
        and pinList.rows[3].parts.time:GetText() == "", "pin: a roll is a line with the player, what it was for and the number")
    TIP = {}
    pinList.rows[2]:GetScript("OnEnter")(pinList.rows[2])
    Check(table.concat(TIP, " | "):find("Off spec", 1, true), "pin: an item's tooltip lists its rolls (" .. table.concat(TIP, " | ") .. ")")
    TIP = nil
    pinList.rows[3]:Click("LeftButton")
    Check(pinList.data[2].winner == nil, "pin: no winner is named while the roll runs")
    pinList.rows[2].parts.buttons.roll:Click("LeftButton")
    FlushTimers()
    Check(NS.RollSession() == nil and #NS.Pending() == before and #pinList.data == 3,
        "pin: and ended from it, with the rolls still under it")
    pinList.rows[2]:Click("LeftButton")
    Check(#pinList.data == 2 and pinList.rows[2].text:GetText():sub(1, 12) == "|cffffd100+|", "pin: a click on the item folds its rolls away")
    pinList.rows[2]:Click("LeftButton")
    Check(#pinList.data == 3, "pin: and another opens them again")
    pinList.rows[1]:Click("LeftButton")
    Check(#pinList.data == 3 and not pinList.data[1].open, "pin: an item that wasn't rolled for has nothing to open")
    NS.RollTest()
    NS.RollTest()
    NS.RollTest()
    FlushTimers()
    Check(#pinList.data == before + 12 + 1 and pinList.visible == 14 and pin:GetHeight() == 44 + 16 + 14 * 28 + 4,
        "pin: at most fourteen lines tall; the rest scroll")
    pin:GetScript("OnDragStop")(pin)
    Check(type(LootLedgerDB.masterPin) == "table" and LootLedgerDB.masterPin.x and LootLedgerDB.masterPin.y, "pin: where it is dragged to is remembered")
    pin.close:Click("LeftButton")
    Check(not pin:IsShown() and LootLedgerDB.masterPinShown == false, "pin: its X takes it away")
    SlashCmdList.LOOTLEDGER("pin")
    Check(pin:IsShown() and LootLedgerDB.masterPinShown == true, "pin: /ll pin brings it back")
    pin.full:Click("LeftButton")
    FlushTimers()
    Check(LootLedgerFrame:IsShown() and NS.TabShown("master"), "pin: its button opens the full list")
    NS.RollTestClear()
    FlushTimers()
    Check(#NS.Pending() == 0 and pinList.visible == 1 and pin.empty:IsShown(), "test: the test items can be taken off again")
    -- nothing to hand out: the pinned list is its title bar alone
    Check(pin.compact and pin:GetHeight() == 44 and pin:GetWidth() < 500 and not pinList:IsShown() and not pin.de:IsShown()
        and not pin.deLabel:IsShown() and not pin.nsTitle:IsShown() and pin.full:IsShown() and pin.death:IsShown() and pin.close:IsShown(),
        "pin: with nothing to hand out it is a short bar with its buttons (" .. tostring(pin:GetWidth()) .. " x " .. tostring(pin:GetHeight()) .. ")")
    NS.RollTest()
    FlushTimers()
    Check(not pin.compact and pin:GetWidth() == 1040 + 36 and pin:GetHeight() == 44 + 16 + #pinList.data * 28 + 4 and pinList:IsShown()
        and pin.de:IsShown() and pin.deLabel:IsShown() and pin.nsTitle:IsShown() and not pin.empty:IsShown(),
        "pin: full size again when there is loot")
    NS.RollTestClear()
    FlushTimers()
    Check(pin.compact and pin:GetHeight() == 44, "pin: and short again when it is gone")
    -- Simulate a roll: test items, the pinned list and a roll in one click
    NS.ShowMasterPin(false)
    NS.ConfigPage().tests.simulate:Click("LeftButton")
    local sim = NS.RollSession()
    Check(#NS.Pending() == 4 and sim and sim.test and sim.pid == NS.Pending()[1].id and pin:IsShown() and #SENT == 0 and #SAID == 0
        and #pinList.data == 5 and pinList.data[2].note == "Waiting for rolls.", "simulate: one click adds the test items, pins the list and starts a roll")
    Check(NS.RollSimulate() == false, "simulate: not while a roll is open")
    NS.EndRoll()
    FlushTimers()
    NS.RollAward(NS.Pending()[1], "Mira Ashgrove")
    Check(NS.RollSimulate() == true and NS.RollSession().pid == NS.Pending()[2].id and #NS.Pending() == 4, "simulate: the next one is on the next test item still to hand out")
    NS.RollTestClear()
    FlushTimers()
    Check(NS.RollSession() == nil and #NS.Pending() == 0, "simulate: taking the test items off ends it")
    NS.ShowMasterPin(false)
    -- a test roll's chat lines: shown here only, in the chat window and the raid warning frame
    ;(function()
        local lines, warned, sounds = {}, {}, 0
        -- three chat tabs: General without raid chat, one with all of it, one with raid warnings only
        local general, onlyWarn = {}, {}
        NUM_CHAT_WINDOWS = 3
        ChatFrame1 = { AddMessage = function(_, text) general[#general + 1] = text end }
        ChatFrame2 = { AddMessage = function(_, text) lines[#lines + 1] = text end }
        ChatFrame3 = { AddMessage = function(_, text) onlyWarn[#onlyWarn + 1] = text end, messageTypeList = { "SYSTEM", "RAID_WARNING" } }
        DEFAULT_CHAT_FRAME = ChatFrame1
        function GetChatWindowMessages(i)
            if i == 2 then return "RAID", "RAID_LEADER", "RAID_WARNING" end
            return "SAY", "SYSTEM"
        end
        RaidWarningFrame = {}
        function RaidNotice_AddMessage(frame, text) if frame == RaidWarningFrame then warned[#warned + 1] = text end end
        SOUNDKIT = { RAID_WARNING = 8959 }
        function PlaySound(id) if id == 8959 then sounds = sounds + 1 end end
        function ChatFrame_ReplaceIconAndGroupExpressions(text) return (text:gsub("{rt(%d)}", "<icon %1>")) end
        SENT, SAID, PRINTED = {}, {}, {}
        Check(NS.RollSimulate() == true and #lines == 4 and table.concat(PRINTED, " | "):find("shown to you only", 1, true),
            "preview: a test roll says its lines are for this screen only")
        local link = NS.RollSession().link
        FlushTimers() -- every second of it goes by
        local head = "[Raid] [" .. me .. "]: "
        local warn = "[Raid Warning] [" .. me .. "]: "
        Check(NS.RollSession() == nil and #SENT == 0 and #SAID == 0 and #lines == 12
            and lines[1] == head .. NS.CHAT_RULE and lines[2] == warn .. "<icon 1> ROLL: " .. link .. " <icon 1>"
            and lines[3] == head .. "/roll 100 for Main spec, /roll 99 for Off spec. 12 seconds to roll." and lines[4] == lines[1]
            and lines[5] == warn .. "5 seconds left to roll." and lines[6] == head .. "4 seconds left to roll." and lines[9] == head .. "1 second left to roll."
            and lines[10] == lines[1] and lines[11] == warn .. "<icon 7> ROLL CLOSED: " .. link .. ". Nobody rolled." and lines[12] == lines[1],
            "preview: the chat window gets the lines of a real roll, raid markers drawn; nothing is sent")
        Check(#warned == 3 and warned[1] == "<icon 1> ROLL: " .. link .. " <icon 1>" and warned[2] == "5 seconds left to roll."
            and warned[3]:find("ROLL CLOSED", 1, true) and sounds == 3, "preview: the start, the countdown's first line and the close are raid warnings, with the sound")
        Check(#general == 0 and #onlyWarn == 3 and onlyWarn[1] == lines[2] and onlyWarn[3] == lines[11],
            "preview: each line goes to the chat tabs set to show that kind of chat, and to no other")
        LootLedgerDB.rollAnnounce = false
        lines, warned, sounds, PRINTED = {}, {}, 0, {}
        NS.RollSimulate()
        FlushTimers()
        Check(#lines == 0 and #warned == 0 and sounds == 0 and #PRINTED == 0, "preview: nothing with the chat setting off")
        LootLedgerDB.rollAnnounce = true
        -- a game without the raid warning frame or the icon call still gets the chat lines
        RaidNotice_AddMessage, RaidWarningFrame, PlaySound, SOUNDKIT, ChatFrame_ReplaceIconAndGroupExpressions = nil, nil, nil, nil, nil
        -- nor the tabs' settings: the main chat window gets them
        GetChatWindowMessages, NUM_CHAT_WINDOWS, ChatFrame1, ChatFrame2, ChatFrame3 = nil, nil, nil, nil, nil
        DEFAULT_CHAT_FRAME = { AddMessage = function(_, text) lines[#lines + 1] = text end }
        lines = {}
        NS.RollSimulate()
        FlushTimers()
        Check(#lines == 12 and lines[2]:find(warn .. "{rt1} ROLL: ", 1, true) == 1 and lines[5] == warn .. "5 seconds left to roll.",
            "preview: without those calls the lines still show")
        DEFAULT_CHAT_FRAME = nil
        NS.RollTestClear()
        FlushTimers()
        NS.ShowMasterPin(false)
        SENT, SAID, PRINTED = {}, {}, {}
    end)()

    -- for real: in a raid, as its master looter
    RAID, GROUPED, MASTER = true, true, 1
    FireEvent("GROUP_ROSTER_UPDATE")
    Wait(86400)
    Enter({ name = "Molten Core", kind = "raid", map = 409 })
    local boots = L(4, 16800, "Arcanist Boots")
    Chat("You receive loot: " .. boots .. ".")
    Check(#NS.Pending() == 0 and not NS.IAmLootMaster(), "list: loot handed to me by another master looter is mine, not to hand out")
    MASTER = 0
    Check(NS.IAmLootMaster(), "list: the game says who the master looter is")
    local shaker = L(4, 17073, "Earthshaker")
    Chat("You receive loot: " .. shaker .. ".")
    Chat("You receive loot: " .. L(1, 2589, "Linen Cloth") .. ".")
    local run = NS.CurrentRun()
    local e = run.loot[#run.loot - 1]
    local p = NS.Pending()[1]
    Check(#NS.Pending() == 1 and p.item == 17073 and e.item == 17073 and e.pid == p.id and e.to == me and e.how == "ml" and p.from == "Trash",
        "list: what I loot as master looter goes on the list, tied to its line in the log")
    Check(e.held == true and NS.IsHeld(e) and NS.HowText(e) == "Unassigned" and not NS.IsHeld(run.loot[#run.loot]) and run.loot[#run.loot - 2].item == 16800
        and not NS.IsHeld(run.loot[#run.loot - 2]),
        "held: what I take as master looter is unassigned; what another master looter handed me, or what is under the threshold, is mine")
    Check(pin:IsShown() and LootLedgerDB.masterPinAuto == true and #pinList.data == 1, "pin: it opens by itself when loot lands on the list")
    NS.ShowMasterPin(false)
    LootLedgerDB.masterPinAuto = false
    FlushTimers()
    Check(mparts.status:GetText():find("You are the loot master", 1, true) and #mlist.data == 1, "list: and shows on the tab")
    -- the trade time, read from the item
    BAG[3] = 17073
    TIPS[3] = { "Earthshaker", "Soulbound", (BIND_TRADE_TIME_REMAINING:gsub("%%s", "1 hour 52 min")) }
    Check(NS.TradeSeconds("1 hour 52 min") == 6720 and NS.TradeSeconds("45 sec") == 45 and NS.TradeSeconds("soon") == nil
        and NS.TradeTimeText(p) == "|cffffffff1 h 52 m|r", "time: the trade time is read from the item's tooltip")
    -- a roll
    Check(NS.StartRoll(p) == true, "roll: started")
    s = NS.RollSession()
    Check(#SENT == 2 and SENT[1] == "LootLedger/RAID/1\tT\t" .. s.sid .. "\t100=Main spec;99=Off spec"
        and SENT[2] == "LootLedger/RAID/1\tS\t" .. s.sid .. "\t17073\t20\t" .. shaker and #SAID == 4
        and SAID[1] == "RAID: " .. NS.CHAT_RULE and SAID[2] == "RAID_WARNING: {rt1} ROLL: " .. shaker .. " {rt1}"
        and SAID[3] == "RAID: /roll 100 for Main spec, /roll 99 for Off spec. 20 seconds to roll." and SAID[4] == SAID[1],
        "roll: the group's addons are told; a raid warning has the header with the item, raid chat how to roll")
    Sys("Bob rolls 57 (1-100)")
    Sys("Alice rolls 99 (1-99)")
    Sys("Tessa rolls 12 (1-100)")
    Sys("Bob rolls 100 (1-100)")
    Sys("Alice rolls 5 (1-50)")
    Sys("Bob has joined the raid group.")
    Addon("Nobody-Atall", "P", s.sid, "pass")
    Check(s.rolls["Bob Stonefist"] and s.rolls["Bob Stonefist"].n == 57 and s.rolls["Alice Dawn"].pick == "Off spec" and s.rolls["Alice Dawn"].hi == 99 and s.rolls["Tessa Quill"].n == 12
        and s.passed["Nobody Atall"] and #mrolls.data == 4, "roll: /roll results are read, the first of each player, 1-100 as main spec and 1-99 as off spec")
    Check(pop:IsShown(), "roll window: open until this player answers, whatever the others roll")
    pop.buttons[3]:Click("LeftButton")
    Check(s.passed[me] and #SENT == 2 and #ROLLED == 0 and not pop:IsShown(), "roll: the loot master can pass too, and that closes the roll window")
    NS.EndRoll()
    FlushTimers()
    Check(NS.RollSession() == nil and SENT[3] == "LootLedger/RAID/1\tE\t" .. s.sid and #p.rolls == 3 and p.rolls[1].name == "Bob Stonefist"
        and p.rolls[2].name == "Tessa Quill" and p.rolls[3].name == "Alice Dawn" and #p.passed == 2,
        "roll: ended, best first: main spec over off spec, then the number")
    Check(#SAID == 7 and SAID[5] == "RAID: " .. NS.CHAT_RULE
        and SAID[6] == "RAID_WARNING: {rt7} ROLL CLOSED: " .. shaker .. ". Highest: Bob Stonefist (Main spec, 57)." and SAID[7] == SAID[5],
        "roll: group chat is told it closed and who rolled highest; ended early, nothing was counted down")
    Check(p.winner == nil and e.to == me, "roll: it decides nothing by itself")
    mlist.selected = p
    NS.RefreshMaster()
    mrolls.rows[2]:Click("LeftButton")
    Check(p.winner == "Tessa Quill" and p.roll == 12 and e.to == "Tessa Quill" and e.cls == "PRIEST" and e.how == "roll" and e.roll == 12 and e.pick == "Main spec"
        and e.tag == nil and NS.HowText(e) == "Main spec roll 12" and #NS.Pending() == 1
        and Said():find("goes to Tessa Quill (Main spec, rolled 12)", 1, true), "winner: named from the rolls, the log's line moves to them")
    Check(e.held == nil and not NS.IsHeld(e), "held: with a winner named it is theirs")
    FlushTimers()
    Check(mrolls.rows[2].text:GetText():find("winner", 1, true), "winner: marked in the list of rolls")
    NS.RollUnaward(p)
    Check(p.winner == nil and e.to == me and e.how == "ml" and e.roll == nil and e.pick == nil, "winner: the decision can be taken back")
    Check(e.held == true and NS.IsHeld(e), "held: the decision taken back, it is unassigned again")
    -- re-roll
    NS.StartRoll(p)
    Check(p.rolls == nil and NS.RollSession() and NS.RollSession().sid ~= s.sid, "roll: a re-roll starts clean")
    NS.EndRoll()
    FlushTimers()
    -- the last seconds in group chat, and the closing line
    ;(function()
        local rule = "RAID: " .. NS.CHAT_RULE
        local function Run(from, ...)
            LootLedgerDB.rollCountdown = from
            SAID = {}
            NS.StartRoll(p)
            for i = 1, select("#", ...) do Sys((select(i, ...))) end
            FlushTimers() -- every second of it goes by
            return NS.RollSession() == nil
        end
        Check(Run(5, "Bob rolls 57 (1-100)", "Tessa rolls 57 (1-100)", "Alice rolls 90 (1-99)") and #SAID == 12 and SAID[1] == rule and SAID[4] == rule
            and SAID[5] == "RAID_WARNING: 5 seconds left to roll." and SAID[6] == "RAID: 4 seconds left to roll." and SAID[8] == "RAID: 2 seconds left to roll."
            and SAID[9] == "RAID: 1 second left to roll.", "countdown: the last five seconds, one line a second, the first of them a raid warning")
        Check(SAID[10] == rule and SAID[11] == "RAID_WARNING: {rt7} ROLL CLOSED: " .. shaker .. ". Tie: Bob Stonefist, Tessa Quill (Main spec, 57)." and SAID[12] == rule,
            "close: between rows of dashes; players level at the top are both named, and an off spec roll doesn't outrank them")
        Check(Run(3) and #SAID == 10 and SAID[5] == "RAID_WARNING: 3 seconds left to roll." and SAID[9] == "RAID_WARNING: {rt7} ROLL CLOSED: " .. shaker .. ". Nobody rolled.",
            "countdown: it starts where it is set to; a roll nobody rolled on says so")
        Check(Run(0) and #SAID == 7 and SAID[6]:find("ROLL CLOSED", 1, true), "countdown: off, the header and the closing line are still said")
        LootLedgerDB.rollTime = 10
        Check(Run(10) and #SAID == 16 and SAID[3]:find("10 seconds to roll.", 1, true) and SAID[5] == "RAID_WARNING: 9 seconds left to roll."
            and SAID[6] == "RAID: 8 seconds left to roll.", "countdown: one as long as the roll starts a second in, after the header")
        LootLedgerDB.rollTime = 20
        LootLedgerDB.rollAnnounce = false
        Check(Run(5) and #SAID == 0, "countdown: nothing is said with the chat setting off")
        LootLedgerDB.rollAnnounce, LootLedgerDB.rollCountdown = true, 5
        -- a raid warning is the leader's and the assistants'
        local wasLead = UnitIsGroupLeader
        function UnitIsGroupLeader() return false end
        Check(Run(5) and #SAID == 12 and SAID[2]:find("RAID: {rt1} ROLL: ", 1, true) and SAID[5] == "RAID: 5 seconds left to roll."
            and SAID[11]:find("RAID: {rt7} ROLL CLOSED: ", 1, true), "warning: without lead or assist all of it goes to raid chat")
        function UnitIsGroupAssistant() return true end
        Check(Run(5) and SAID[2]:find("RAID_WARNING: {rt1} ROLL: ", 1, true) and SAID[5] == "RAID_WARNING: 5 seconds left to roll.", "warning: an assistant's are raid warnings")
        function UnitIsGroupAssistant() return false end
        UnitIsGroupLeader = wasLead
    end)()
    -- death roll: two players, turn about, each rolling 1 to what the last roll landed on
    ;(function()
        local rule = "RAID: " .. NS.CHAT_RULE
        local bob, alice = "Bob Stonefist", "Alice Dawn"
        SAID = {}
        Check(NS.DeathRollProblem(bob, bob, 1000) ~= nil and NS.DeathRollProblem(bob, "Nobody Here", 1000) ~= nil and NS.DeathRollProblem(bob, "", 1000) ~= nil
            and NS.DeathRollProblem(bob, alice, 1) ~= nil and NS.DeathRollProblem(bob, alice, 2000000) ~= nil and NS.DeathRollProblem(bob, alice, 10.5) ~= nil
            and NS.DeathRollProblem(bob, alice, 1000) == nil, "death roll: two different players of the group, from a whole number, 2 to 1,000,000")
        Check(NS.DeathRollStart(bob, bob, 1000) == false and NS.DeathRoll() == nil and #SAID == 0, "death roll: nothing starts or is said for a pair that can't play")
        Check(NS.DeathRollStart(bob, alice, 1000, alice) == true and #SAID == 5 and SAID[1] == rule
            and SAID[2] == "RAID: {rt8} DEATH ROLL: Bob Stonefist vs Alice Dawn, from 1000 {rt8}"
            and SAID[3] == "RAID: Take turns to /roll the number the last roll landed on. Whoever rolls 1 loses."
            and SAID[4] == "RAID: Alice Dawn goes first: /roll 1000" and SAID[5] == rule, "death roll: group chat gets a header, how to play and who goes first")
        local g = NS.DeathRoll()
        Check(g.turn == alice and g.max == 1000 and NS.DeathRollStart(bob, "Tessa Quill", 50) == false and NS.DeathRoll() == g, "death roll: one game at a time")
        SAID = {}
        Sys("Tessa rolls 5 (1-1000)")
        Check(#SAID == 0 and #g.rolls == 0, "death roll: another player's roll is nothing to it")
        Sys("Alice rolls 437 (1-1000)")
        Check(#g.rolls == 1 and g.max == 437 and g.turn == bob and #SAID == 0,
            "death roll: a roll that counts is read, and nothing is said about it")
        SAID = {}
        Sys("Bob rolls 80 (1-100)")
        Check(#g.rolls == 1 and g.turn == bob and g.max == 437 and SAID[1] == "RAID: Bob Stonefist, that was /roll 100 and doesn't count. Roll again: /roll 437",
            "death roll: the wrong number doesn't count, and they are told to roll again")
        SAID = {}
        Sys("Bob rolls 80 (2-437)")
        Check(#g.rolls == 1 and SAID[1] == "RAID: Bob Stonefist, that was /roll 2-437 and doesn't count. Roll again: /roll 437", "death roll: nor a roll that doesn't start at 1")
        SAID = {}
        Sys("Alice rolls 12 (1-437)")
        Check(#g.rolls == 1 and g.turn == bob and SAID[1] == "RAID: Alice Dawn, it's Bob Stonefist's turn, that roll doesn't count. Bob Stonefist: /roll 437",
            "death roll: a roll out of turn doesn't count either")
        SAID = {}
        Sys("Bob rolls 20 (1-437)")
        Sys("Alice rolls 1 (1-20)")
        Check(g.over and g.loser == alice and g.winner == bob and #g.rolls == 3 and #SAID == 3 and SAID[1] == rule
            and SAID[2] == "RAID: {rt8} DEATH ROLL: Alice Dawn rolled 1. Bob Stonefist wins! {rt8}" and SAID[3] == rule, "death roll: whoever rolls 1 loses, and the winner is named")
        SAID = {}
        Sys("Bob rolls 1 (1-20)")
        Check(#SAID == 0 and #g.rolls == 3, "death roll: over, nothing more is read")
        -- with an item being rolled on, that roll's /rolls aren't the game's mistakes
        NS.DeathRollStart(bob, alice, 500, bob)
        g = NS.DeathRoll()
        NS.StartRoll(p)
        SAID = {}
        Sys("Bob rolls 44 (1-100)")
        Check(#SAID == 0 and #g.rolls == 0 and NS.RollSession().rolls[bob] ~= nil, "death roll: a roll for the item on the table is left alone")
        Sys("Bob rolls 44 (1-500)")
        Check(g.max == 44 and g.turn == alice and NS.RollSession().rolls[bob].n == 44 and NS.RollSession().rolls[bob].hi == 100, "death roll: and the game's own goes on beside it")
        NS.EndRoll()
        FlushTimers()
        SAID = {}
        Check(NS.DeathRollCancel() == true and g.over and g.cancelled and g.winner == nil and SAID[1] == "RAID: {rt8} DEATH ROLL: Bob Stonefist vs Alice Dawn is off."
            and NS.DeathRollCancel() == false, "death roll: a game can be called off")
        -- the window, from the pinned list's button
        NS.ShowMasterPin(true)
        local pinw = NS.MasterPin()
        TIP = {}
        pinw.death:GetScript("OnEnter")(pinw.death)
        Check(pinw.death:GetText() == "Death roll" and TIP[1] == "Click to set up a death roll." and select(2, pinw.death:GetPoint(1)) == pinw.full,
            "death roll: its button is next to Full list")
        TIP = nil
        pinw.death:Click("LeftButton")
        local w = NS.DeathRollWindow()
        Check(w and w:IsShown() and LootLedgerDeathRoll == w and not w.start:IsEnabled() and w.note:GetText() == "Pick two players." and not w.cancel:IsShown(),
            "death roll window: nothing to start until two players are picked")
        w.a:Click("LeftButton")
        Check(FindMenu().data[1].label == "(pick a player)" and #FindMenu().data == 1 + #NS.RosterNames() and FindMenu().data[2].label:find("^|c%x%x%x%x%x%x%x%x") ~= nil,
            "death roll window: the players are the group's, in class colour")
        FindMenu().onPick(bob)
        w.b:Click("LeftButton")
        FindMenu().onPick(bob)
        Check(not w.start:IsEnabled() and w.note:GetText() == "Pick two different players.", "death roll window: not the same player twice")
        w.b:Click("LeftButton")
        FindMenu().onPick(alice)
        Check(w.start:IsEnabled() and w.note:GetText() == "" and w.from:GetText() == "1000", "death roll window: two players and the number to start from")
        w.from:SetText("250000")
        w.from:GetScript("OnEnterPressed")(w.from)
        Check(LootLedgerDB.deathStart == 250000 and w.start:IsEnabled(), "death roll window: the starting number is kept")
        w.from:SetText("1")
        w.from:GetScript("OnEnterPressed")(w.from)
        Check(LootLedgerDB.deathStart == 2 and w.from:GetText() == "2", "death roll window: it can't go under 2")
        w.from:SetText("250")
        w.from:GetScript("OnEnterPressed")(w.from)
        SAID = {}
        w.start:Click("LeftButton")
        g = NS.DeathRoll()
        Check(g and not g.over and g.start == 250 and (g.turn == bob or g.turn == alice) and not w.start:IsShown() and w.cancel:IsShown()
            and w.status:GetText():find("to roll: |cffffd100/roll 250|r", 1, true) and SAID[4] == "RAID: " .. g.turn .. " goes first: /roll 250",
            "death roll window: Start says it in chat and picks who goes first")
        Sys(g.turn:match("^%S+") .. " rolls 90 (1-250)")
        Check(#w.list.data == 1 and w.list.data[1].n == 90 and w.status:GetText():find("/roll 90", 1, true), "death roll window: the rolls are listed, and whose turn it is")
        Sys(g.turn:match("^%S+") .. " rolls 1 (1-90)")
        Check(g.over and w.status:GetText():find("wins.", 1, true) and #w.list.data == 2 and w.list.data[1].n == 1 and w.start:IsShown() and w.start:IsEnabled()
            and not w.cancel:IsShown(), "death roll window: the winner, and Start is back for the next game")
        w.start:Click("LeftButton")
        w.cancel:Click("LeftButton")
        Check(NS.DeathRoll().cancelled and w.status:GetText():find("Cancelled", 1, true) and w.start:IsShown(), "death roll window: Cancel game calls it off")
        w:Hide()
        SlashCmdList.LOOTLEDGER("deathroll")
        Check(w:IsShown(), "death roll: /ll deathroll opens the window")
        w:Hide()
        NS.ShowMasterPin(false)
        LootLedgerDB.deathStart = 1000
        SAID = {}
    end)()
    -- loot history: the recipes' box, and the dropdown it brings up
    ;(function()
        local d = LootLedgerDB
        local check, dd, label = LootLedgerFrame.recipeFollow, LootLedgerFrame.recipeDD, LootLedgerFrame.recipeLabel
        check:Refresh()
        Check(check and check.label:GetText() == "Recipes follow the quality setting" and check:GetChecked() == true and not dd:IsShown() and not label:IsShown(),
            "recipes: the box is ticked to begin with, and there is no dropdown")
        check:SetChecked(false)
        check:Click("LeftButton")
        Check(d.recipeFollow == false and dd:IsShown() and label:IsShown() and label:GetText() == "Show recipes from" and dd.text:GetText():find(NS.QUALITY[0], 1, true),
            "recipes: unticked, a dropdown for their own quality shows")
        dd:Click("LeftButton")
        Check(#FindMenu().data == 5 and FindMenu().data[5].label:find(NS.QUALITY[4], 1, true), "recipes: poor to epic")
        FindMenu().onPick(3)
        Check(d.recipeQuality == 3 and dd.text:GetText():find(NS.QUALITY[3], 1, true), "recipes: picked")
        check:SetChecked(true)
        check:Click("LeftButton")
        Check(d.recipeFollow == true and not dd:IsShown() and not label:IsShown() and d.recipeQuality == 3, "recipes: ticked again, the dropdown goes and its pick is kept")
        d.recipeQuality = 0
    end)()
    -- death roll: a wager, in gold, silver and copper
    ;(function()
        local rule = "RAID: " .. NS.CHAT_RULE
        local bob, alice = "Bob Stonefist", "Alice Dawn"
        local function Enter(box, text)
            box:SetText(text)
            box:GetScript("OnEnterPressed")(box)
        end
        Check(NS.DeathRollMoney(502005) == "50g 20s 5c" and NS.DeathRollMoney(120000) == "12g" and NS.DeathRollMoney(7) == "7c"
            and NS.DeathRollMoney(10050, true) == "1|cffffd100g|r 50|cffeda55fc|r", "wager: an amount reads as gold, silver and copper, without the parts that are nothing")
        SAID = {}
        Check(NS.DeathRollStart(bob, alice, 100, bob, 502005) == true and NS.DeathRoll().wager == 502005 and #SAID == 6
            and SAID[3]:find("Whoever rolls 1 loses", 1, true) and SAID[4] == "RAID: The wager is 50g 20s 5c: the loser pays the winner."
            and SAID[5] == "RAID: Bob Stonefist goes first: /roll 100" and SAID[6] == rule, "wager: said with how to play")
        SAID = {}
        Sys("Bob rolls 1 (1-100)")
        Check(#SAID == 4 and SAID[1] == rule and SAID[2] == "RAID: {rt8} DEATH ROLL: Bob Stonefist rolled 1. Alice Dawn wins! {rt8}"
            and SAID[3] == "RAID: Bob Stonefist owes Alice Dawn 50g 20s 5c." and SAID[4] == rule, "wager: the result says who owes whom")
        -- the window's three boxes
        NS.ShowDeathRoll()
        local w = NS.DeathRollWindow()
        w.a:Click("LeftButton")
        FindMenu().onPick(bob)
        w.b:Click("LeftButton")
        FindMenu().onPick(alice)
        Check(w.gold:GetText() == "" and w.silver:GetText() == "" and w.copper:GetText() == "" and w.start:IsEnabled()
            and select(2, w.silver:GetPoint(1)) == w.gold.unit and select(2, w.copper:GetPoint(1)) == w.silver.unit, "wager: gold, silver and copper boxes in a row, empty to begin with")
        Enter(w.gold, "12")
        Enter(w.copper, "7")
        Check(w.gold:GetText() == "12" and w.silver:GetText() == "" and w.copper:GetText() == "7", "wager: what is typed stays in the boxes")
        SAID = {}
        w.start:Click("LeftButton")
        local g = NS.DeathRoll()
        Check(g.wager == 120007 and SAID[4] == "RAID: The wager is 12g 7c: the loser pays the winner." and w.note:GetText():find("Wager: ", 1, true)
            and w.note:GetText():find("12|cffffd100g|r 7|cffeda55fc|r", 1, true) and not w.gold:IsEnabled(), "wager: Start takes it from the boxes, and the window shows it while the game runs")
        Sys(g.turn:match("^%S+") .. " rolls 1 (1-1000)")
        Check(g.over and w.status:GetText():find("wins |cffffffff12|cffffd100g|r 7|cffeda55fc|r|r.", 1, true) and w.note:GetText() == "" and w.gold:IsEnabled(),
            "wager: the window's result has what was won")
        -- emptied, there is none
        Enter(w.gold, "")
        Enter(w.copper, "")
        SAID = {}
        w.start:Click("LeftButton")
        Check(NS.DeathRoll().wager == 0 and #SAID == 5 and SAID[4]:find("goes first", 1, true) and w.note:GetText() == "", "wager: emptied boxes, a game without one")
        SAID = {}
        Sys(NS.DeathRoll().turn:match("^%S+") .. " rolls 1 (1-1000)")
        Check(#SAID == 3 and not SAID[3]:find("owes", 1, true) and w.status:GetText():find("wins.", 1, true), "wager: and nothing is owed")
        w:Hide()
        SAID = {}
    end)()
    -- the disenchanter: their own win is not for disenchanting, what is sent there is
    local g = NS.Group(run.group)
    local wasDE = g.de
    g.de = "Bob Stonefist"
    NS.RollAward(p, "Bob Stonefist", { pick = "ms", roll = 57 })
    Check(e.to == "Bob Stonefist" and e.tag == nil and NS.HowText(e) == "Main spec roll 57", "de: what the disenchanter wins for themself isn't marked")
    NS.RollSendToDE(p)
    Check(e.to == "Bob Stonefist" and e.tag == "de" and e.how == "ml" and p.de and Said():find("(to disenchant)", 1, true), "de: what is sent to them is")
    -- trading it
    NS.RollTrade(p)
    Check(#TRADES == 1 and TRADES[1] == "raid2", "trade: opens a trade with the winner")
    UNITS.NPC = UNITS.raid2
    FireEvent("TRADE_SHOW")
    Check(#USED == 1 and USED[1] == "0:3", "trade: the item is put in the trade window")
    TRADE_SLOTS[1] = shaker
    FireEvent("TRADE_ACCEPT_UPDATE", 1, 1)
    PRINTED = {}
    FireEvent("UI_INFO_MESSAGE", 1, "Something else.")
    Check(#NS.Pending() == 1, "trade: only a finished trade counts")
    FireEvent("UI_INFO_MESSAGE", 1, ERR_TRADE_COMPLETE)
    FlushTimers()
    Check(#NS.Pending() == 0 and e.to == "Bob Stonefist" and table.concat(PRINTED, " | "):find("traded to Bob Stonefist", 1, true),
        "trade: once traded, it is off the list")
    -- traded to someone the list didn't name
    Chat("You receive loot: " .. boots .. ".")
    local p3 = NS.Pending()[1]
    local e3 = run.loot[#run.loot]
    BAG[3], BAG[4] = nil, 16800
    UNITS.NPC = UNITS.raid3
    FireEvent("TRADE_SHOW")
    Check(#USED == 1, "trade: nothing is put in for a player who has won nothing")
    TRADE_SLOTS[1] = boots
    FireEvent("TRADE_ACCEPT_UPDATE", 1, 1)
    FireEvent("UI_INFO_MESSAGE", 1, ERR_TRADE_COMPLETE)
    Check(p3 and e3.pid == p3.id and #NS.Pending() == 0 and e3.to == "Alice Dawn" and e3.how == "ml", "trade: an item traded without a decision goes to who got it")
    Check(not pin:IsShown(), "pin: with the setting off it stays away")
    LootLedgerDB.masterPinAuto = true
    g.de = wasDE

    -- what a /roll means is the loot master's to set
    local types = NS.RollTypes()
    Check(#types == 2 and types[1].max == 100 and types[1].label == "Main spec" and types[2].max == 99 and types[2].label == "Off spec"
        and NS.ROLL_TYPE_MAX == 6, "kinds: main spec on /roll 100 and off spec on /roll 99 to begin with")
    Check(NS.SetRollType(2, nil, "Small upgrade") == true and NS.AddRollType() == true and NS.RollTypeRows()[3].max == 98
        and NS.SetRollType(3, nil, " Off |spec; ") == true and NS.RollTypeRows()[3].label == "Off spec", "kinds: a kind can be renamed, and another added under the lowest")
    local ok, why = NS.SetRollType(3, 100)
    Check(ok == false and why:find("/roll 100 already stands for Main spec", 1, true) and NS.SetRollType(3, 1) == false and NS.SetRollType(3, 2.5) == false
        and NS.SetRollType(3, nil, "  ") == false and NS.SetRollType(3, 98) == true and NS.SetRollType(9, 50) == false and NS.RollTypeRows()[3].max == 98,
        "kinds: a number is used once, is a whole number from 2 up, and a kind has a name")
    Check(NS.SetRollType(1, 97) == true and NS.RollTypeRows()[1].max == 97 and NS.RollTypes()[1].label == "Main spec" and NS.RollTypes()[1].max == 97
        and NS.SetRollType(1, 100) == true, "kinds: the priority is the order of the lines, whatever the numbers are")
    Check(NS.MoveRollType == nil and NS.MoveRollTypeTo(3, 2) == true and NS.RollTypes()[2].label == "Off spec" and NS.RollTypes()[3].label == "Small upgrade"
        and NS.MoveRollTypeTo(1, 0) == false and NS.MoveRollTypeTo(3, 4) == false and NS.MoveRollTypeTo(9, 1) == false
        and NS.MoveRollTypeTo(2, 3) == true and NS.RollTypes()[2].label == "Small upgrade"
        and NS.MoveRollTypeTo(3, 1) == true and NS.RollTypes()[1].label == "Off spec" and NS.RollTypes()[2].label == "Main spec"
        and NS.MoveRollTypeTo(1, 3) == true and NS.RollTypes()[1].label == "Main spec" and NS.RollTypes()[3].label == "Off spec",
        "kinds: a roll type moves to any place in the priority, the ones between moving along")
    local c1, c3 = NS.RollTypeRows()[1].color, NS.RollTypeRows()[3].color
    Check(c1.r == 1 and c1.g == 0.55 and c1.b == 0.1 and c3.r == 0.75 and c3.b == 1, "kinds: each has a colour of its own to begin with")
    LootLedgerDB.rollTypes[4] = { max = 98, label = "Twice" }
    LootLedgerDB.rollTypes[5] = { max = "x", label = "Bad" }
    Check(#NS.RollTypes() == 3, "kinds: what can't be used is left out")
    NS.ShowHistory("settings")
    FlushTimers()
    local cfg = NS.ConfigPage()
    Check(cfg:IsVisible() and cfg.rollRows[3]:IsShown() and not cfg.rollRows[4]:IsShown() and cfg.rollRows[1].num:GetText() == "100"
        and cfg.rollRows[2].label:GetText() == "Small upgrade" and cfg.rollRows[1].pri:GetText() == "1" and cfg.rollRows[3].pri:GetText() == "3"
        and cfg.rollRows[1].swatch and cfg.addType:GetText() == "Add Roll Type" and cfg.rollRows[1].up == nil and cfg.rollRows[1].down == nil
        and cfg.rollRows[1].grip and cfg.rollRows[3].grip.on == true and cfg.typeDrag.at == nil,
        "kinds: the settings have a line for each: priority, a handle, number, name and colour, and no arrows")
    TIP = {}
    cfg.rollRows[1].grip:GetScript("OnEnter")(cfg.rollRows[1].grip)
    Check(table.concat(TIP, "|") == "Drag to reorder.", "kinds: the handle says what it is for")
    TIP = nil
    cfg.rollRows[3].grip:GetScript("OnMouseDown")(cfg.rollRows[3].grip)
    Check(cfg.typeDrag.at == 3 and cfg.rollRows[3].sel:IsShown() and not cfg.rollRows[1].sel:IsShown(), "kinds: holding a handle picks the line up")
    cfg.typeDrag:Over(2)
    Check(NS.RollTypes()[2].label == "Off spec" and cfg.rollRows[2].label:GetText() == "Off spec" and cfg.rollRows[2].num:GetText() == "98"
        and cfg.rollRows[3].label:GetText() == "Small upgrade" and cfg.typeDrag.at == 2 and cfg.rollRows[2].sel:IsShown()
        and not cfg.rollRows[3].sel:IsShown(), "kinds: dragged over the line above, it takes that place and the other moves down")
    cfg.typeDrag:Over(1)
    cfg.typeDrag:Over(-4)
    Check(NS.RollTypes()[1].label == "Off spec" and cfg.rollRows[1].pri:GetText() == "1" and cfg.rollRows[2].label:GetText() == "Main spec"
        and cfg.typeDrag.at == 1, "kinds: all the way to the top, and no further")
    cfg.typeDrag:Over(99)
    cfg.rollRows[3].grip:GetScript("OnMouseUp")(cfg.rollRows[3].grip)
    Check(NS.RollTypes()[3].label == "Off spec" and cfg.rollRows[2].label:GetText() == "Small upgrade" and cfg.typeDrag.at == nil
        and not cfg.rollRows[3].sel:IsShown(), "kinds: let go at the bottom, it stays there")
    cfg.typeDrag:Over(1)
    Check(NS.RollTypes()[3].label == "Off spec", "kinds: nothing moves once the handle is let go")
    cfg.addType:Click("LeftButton")
    Check(#NS.RollTypeRows() == 4 and cfg.rollRows[4]:IsShown() and cfg.rollRows[4].num:GetText() == "97" and cfg.rollRows[4].label:GetText() == "New roll",
        "kinds: Add puts a new line under them")
    cfg.rollRows[4].remove:Click("LeftButton")
    Check(#NS.RollTypeRows() == 3 and not cfg.rollRows[4]:IsShown(), "kinds: and Remove takes one off")
    NS.ShowHistory("master")
    FlushTimers()

    -- a roll with those kinds, handled from the pinned list. What each roller
    -- has on where the item goes is next to the roll.
    local SLOT_OF = { [17073] = "INVTYPE_2HWEAPON" }
    local wasInstant, wasVisible = GetItemInfoInstant, UnitIsVisible
    GetItemInfoInstant = function(id) return id, "Type", "Sub", SLOT_OF[id] or "", "icon", 4, 0 end
    local sulfuras, axe, plank, staff = L(4, 17182, "Sulfuras"), L(3, 12345, "Old Axe"), L(2, 2222, "Plank Shield"), L(4, 3333, "Tall Staff")
    local WORN = { player = { [16] = sulfuras }, raid2 = { [16] = axe, [17] = plank } }
    local INSPECTED = {}
    GetInventoryItemLink = function(unit, slot) return WORN[unit] and WORN[unit][slot] end
    CanInspect = function(unit) return unit ~= "raid4" end
    UnitIsVisible = function() return true end
    NotifyInspect = function(unit)
        INSPECTED[#INSPECTED + 1] = unit
        FireEvent("INSPECT_READY", UnitGUID(unit))
    end
    ClearInspectPlayer = function() end
    SENT, SAID = {}, {}
    Chat("You receive loot: " .. shaker .. ".")
    local p4 = NS.Pending()[1]
    local e4 = run.loot[#run.loot]
    Check(#NS.Pending() == 1 and pin:IsShown() and #pinList.data == 1 and e4.pid == p4.id, "pin: the next item to hand out brings it up")
    pinList.rows[1].parts.buttons.roll:Click("LeftButton")
    s = NS.RollSession()
    Check(s and SENT[1] == "LootLedger/RAID/1\tT\t" .. s.sid .. "\t100=Main spec;99=Small upgrade;98=Off spec"
        and SAID[3] == "RAID: /roll 100 for Main spec, /roll 99 for Small upgrade, /roll 98 for Off spec. 20 seconds to roll.",
        "kinds: the group's addons and group chat are told what each /roll stands for")
    Check(pop.count == 4 and pop.buttons[1]:GetText() == "Main spec" and pop.buttons[2]:GetText() == "Small upgrade" and pop.buttons[3]:GetText() == "Off spec"
        and pop.buttons[4]:GetText() == "Pass" and pop.buttons[4]:IsShown() and pop:GetHeight() == 220
        and pop.note:GetText() == "Or type /roll 100, /roll 99, /roll 98.", "roll window: a button for each kind of roll, then Pass")
    Addon("Alice-Dawn", "G", s.sid, "1", "1", staff)
    Addon("Bob-Stonefist", "G", "nonsense", "1", "1", axe)
    -- another loot master's roll for an item with the same number on their list
    Addon("Bob-Stonefist", "G", s.sid:match("^(%d+)%.") .. ".0", "1", "1", axe)
    Addon("Bob-Stonefist", "G", s.sid, "1", "1", "not a link")
    Sys("Alice rolls 97 (1-98)")
    Sys("Bob rolls 3 (1-100)")
    Sys("Tessa rolls 60 (1-99)")
    Sys("Tester rolls 88 (1-100)")
    Sys("Alice rolls 100 (1-100)")
    Sys("Tessa rolls 50 (1-97)")
    Addon("Nobody-Atall", "P", s.sid, "pass")
    local function Shown()
        local out = {}
        for i = 2, #pinList.data do
            local x = pinList.data[i]
            out[#out + 1] = x.r and (x.i .. " " .. x.r.name:match("^%S+") .. " " .. x.r.pick .. " " .. x.r.n) or x.note
        end
        return table.concat(out, ", ")
    end
    Check(Shown() == "1 Tester Main spec 88, 2 Bob Main spec 3, 3 Tessa Small upgrade 60, 4 Alice Off spec 97",
        "pin: who rolled, what for and what, the better kind first and then the higher roll; nobody who passed (" .. Shown() .. ")")
    Check(#pinList.data == 5 and pinList.visible == 5 and pinList.rows[3].text:GetText():find("Bob Stonefist", 1, true)
        and pinList.rows[3].parts.state:GetText():find("|cffff8c1aMain spec|r   |cffffffff3|r", 1, true)
        and pinList.rows[4].parts.state:GetText():find("|cff66a6ffSmall upgrade|r   |cffffffff60|r", 1, true)
        and not pinList.rows[3].parts.buttons.de:IsShown() and pinList.rows[1].parts.buttons.de:IsShown(),
        "pin: a line for each, under the item, without the item's buttons, the roll type in its colour (" .. tostring(pinList.rows[3].parts.state:GetText()) .. ")")
    Check(pinList.rows[2].parts.glow:IsShown() and pinList.rows[3].parts.glow:IsShown() and not pinList.rows[4].parts.glow:IsShown()
        and not pinList.rows[5].parts.glow:IsShown() and not pinList.rows[1].parts.glow:IsShown(), "pin: the rolls of the first priority are lightly marked")
    local gear = pinList.rows[2].parts.gear
    Check(p4.gear[me] and p4.gear[me][1] == sulfuras and gear[1]:IsShown() and gear[1].link == sulfuras and gear[1].text:GetText() == sulfuras
        and not gear[2]:IsShown() and not pinList.rows[1].parts.gear[1]:IsShown(), "gear: my own, read directly, is next to my roll")
    Check(pinList.rows[5].parts.gear[1].link == staff and pinList.rows[5].parts.gear[1].who == "Alice Dawn" and #INSPECTED == 0
        and pinList.rows[3].parts.gearNote:GetText():find("...", 1, true) and not pinList.rows[3].parts.gear[1]:IsShown(),
        "gear: a roller with LootLedger says theirs; for the others it is asked")
    pinList.rows[1].parts.buttons.roll:Click("LeftButton")
    FlushTimers()
    Check(NS.RollSession() == nil and #pinList.data == 5 and #p4.rolls == 4 and p4.rolls[3].hi == 99, "pin: the rolls stay under the item when the roll ends")
    local bob = pinList.rows[3].parts
    Check(#INSPECTED == 1 and INSPECTED[1] == "raid2" and bob.gear[1]:IsShown() and bob.gear[1].link == axe and bob.gear[2]:IsShown() and bob.gear[2].link == plank
        and bob.gearNote:GetText() == "" and bob.gear[1]:GetWidth() == 144, "gear: a player without LootLedger is inspected; both hands for a two-hander")
    Check(pinList.rows[4].parts.gearNote:GetText():find("not seen", 1, true) and not pinList.rows[4].parts.gear[1]:IsShown() and p4.gear["Tessa Quill"] == nil,
        "gear: one who can't be inspected says so")
    TIP = {}
    bob.gear[2]:GetScript("OnEnter")(bob.gear[2])
    Check(table.concat(TIP, " | "):find("Worn by Bob Stonefist", 1, true), "gear: its tooltip is the item's")
    TIP = {}
    pinList.rows[4]:GetScript("OnEnter")(pinList.rows[4])
    Check(TIP[1] == "Tessa Quill: Small upgrade 60" and TIP[2]:find("winner", 1, true) and TIP[3]:find("couldn't be read", 1, true),
        "pin: a roll's tooltip says what a click does, and why there is no gear")
    TIP = nil
    pinList.rows[4]:Click("LeftButton")
    FlushTimers()
    Check(p4.winner == "Tessa Quill" and p4.pick == "Small upgrade" and p4.roll == 60 and e4.to == "Tessa Quill" and e4.pick == "Small upgrade"
        and NS.HowText(e4) == "Small upgrade roll 60" and #pinList.data == 1
        and pinList.rows[1].parts.state:GetText():find("Small upgrade 60", 1, true) and Said():find("(Small upgrade, rolled 60)", 1, true),
        "pin: a click on a roll names the winner, the log says what the roll was for, and the rolls fold away")
    pinList.rows[1]:Click("LeftButton")
    Check(#pinList.data == 5 and pinList.rows[4].parts.state:GetText():find("winner", 1, true), "pin: opened again, the winner's roll is marked")
    -- the roll it was decided on stays with the drop, and is what its tooltip in the grid says first
    Check(e4.rolls and #e4.rolls == 4 and e4.rolls[1].name == me and e4.rolls[1].pick == "Main spec" and e4.rolls[1].n == 88
        and e4.rolls[3].name == "Tessa Quill" and e4.rolls[3].n == 60 and e4.rolls[1].hi == nil, "history: the rolls are on the drop's log entry")
    local lines, passedLine = NS.RollHistory(e4)
    Check(#lines == 4 and lines[1][1]:find("1.", 1, true) and lines[1][1]:find("Tester Mock", 1, true) and not lines[1][1]:find("won", 1, true)
        and lines[3][1]:find("Tessa Quill", 1, true) and lines[3][1]:find("won", 1, true) and lines[3][2]:find("Small upgrade|r   |cffffffff60|r", 1, true)
        and lines[1][2]:find("|cffff8c1aMain spec|r", 1, true) and passedLine == "Passed: Nobody Atall" and e4.passed[1] == "Nobody Atall" and NS.RollHistory(run.loot[1]) == nil,
        "history: best first, each with its roll type and number, the winner marked, then who passed")
    TIP = {}
    NS.EntryTip(pinList, run, e4)
    local etip = NS.EntryTipState()
    local function Left(i) return etip.lines[i] and etip.lines[i][1] or "" end
    local rollsAt
    for i, line in ipairs(etip.lines) do
        if line[1] == "Rolls" then rollsAt = i end
    end
    Check(etip:IsShown() and Left(1):find("Tessa Quill", 1, true) and Left(1):find("Small upgrade roll 60", 1, true) and rollsAt
        and Left(rollsAt + 1):find("Tester Mock", 1, true) and etip.lines[rollsAt + 1][2]:find("88", 1, true) and Left(rollsAt + 4):find("Alice Dawn", 1, true)
        and Left(rollsAt + 5) == "Passed: Nobody Atall" and Left(#etip.lines):find("Shift-click", 1, true) and etip.left[1]:GetText() == Left(1) and etip.right[rollsAt + 1]:IsShown()
        and not etip.right[1]:IsShown(), "history: the loot's tooltip says who won and lists the rolls (" .. Left(1) .. ")")
    Check(#TIP == 0 and etip.above == true, "history: the item's own tooltip is left to the game, with ours on top of it")
    NS.EntryTip(pinList, run, run.loot[1])
    Check(#etip.lines < rollsAt + 4 and not Left(3):find("Rolls", 1, true) and not etip.left[rollsAt + 4]:IsShown(), "history: a drop without a roll has no list")
    TIP = nil
    etip:Hide()
    -- in the grid: a drop won on a roll type has that type's colour, and the legend names the types
    local won = NS.RollTypeOf(e4)
    Check(won and won.label == "Small upgrade" and NS.RollTypeOf(run.loot[1]) == nil and NS.RollPickLabel("os") == "Off spec", "kinds: a drop knows the roll type it was won on")
    local _, _, _, _, g4 = NS.HistoryState()
    local function Mark()
        g4:SetRun(run)
        for _, row in ipairs(g4.rows) do
            for _, cell in ipairs(row.cells) do
                for _, b in ipairs(cell.icons) do
                    if b.e == e4 and b:IsShown() then return b end
                end
            end
        end
    end
    local mark = Mark()
    Check(mark and mark.roll and mark.roll[1] == won.color.r and mark.roll[3] == won.color.b and mark.mark == "icon", "grid: its corner mark is in the roll type's colour")
    Check(#g4.legend.types == 3 and g4.legend.types[1].label == "Main spec" and g4.legend.types[2].label == "Small upgrade" and g4.legend.types[3].text:GetText() == "Off spec"
        and g4.legend.types[2].rgb.r == won.color.r and #g4.legend.icons == 4, "grid: the legend names the roll types after the game's own")
    LootLedgerDB.howMark = "color"
    NS.RollTypeRows()[2].color.r = 0.2
    mark = Mark()
    Check(mark and mark.mark == "color" and mark.rgb and mark.rgb[1] == 0.2 and g4.legend.types[2].rgb.r == 0.2, "grid: as a square of colour too, in the colour set for it")
    LootLedgerDB.howMark = "icon"
    NS.RollAward(p4, me)
    FlushTimers()
    Check(#NS.Pending() == 0, "pin: kept by the loot master, it is off the list")
    NS.ResetRollTypes()
    Check(#NS.RollTypes() == 2 and NS.RollTypes()[2].label == "Off spec" and NS.RollTypes()[2].color.r == 0.4, "kinds: back to the two it began with")
    g4:SetRun(run)
    Check(not g4.legend.types[3].text:IsShown() and g4.legend.types[2].label == "Off spec", "grid: the legend follows the roll types")
    NS.ShowMasterPin(false)

    -- taking the loot as master looter
    local green, purple = L(2, 4290, "Dust Bowl"), L(4, 16805, "Felheart Gloves")
    LOOT_METHOD = "master"
    Window({ { link = green, q = 2, guid = G(409, 5, 11658, 1) }, { link = L(1, 2589, "Linen Cloth"), q = 1, guid = G(409, 5, 11658, 1) },
        { link = purple, q = 4, guid = G(409, 5, 11658, 1) } })
    Check(table.concat(GIVEN, " ") == "3>3 1>3", "take: as master looter, what has to be handed out is taken (" .. table.concat(GIVEN, " ") .. ")")
    GIVEN = {}
    LootLedgerDB.rollTakeAll = false
    FireEvent("LOOT_OPENED")
    Check(#GIVEN == 0, "take: not with the setting off")
    LootLedgerDB.rollTakeAll = true
    MASTER = 1
    FireEvent("LOOT_OPENED")
    Check(#GIVEN == 0, "take: not when someone else is the master looter")
    LOOT_METHOD = "group"

    -- a player's side: someone else's roll
    SENT, ROLLED = {}, {}
    Addon("Bob-Stonefist", "S", "77.1", "16800", "30", boots)
    s = NS.RollSession()
    Check(s and s.open and not s.mine and s.by == "Bob Stonefist" and s.secs == 30 and s.item == 16800 and pop:IsShown()
        and pop.by:GetText() == "Loot master: Bob Stonefist", "player: a roll someone else starts opens the window")
    pop.buttons[2]:Click("LeftButton")
    Check(#ROLLED == 1 and ROLLED[1] == "1-99" and #SENT == 0 and not pop:IsShown(), "player: Off spec does /roll 99 and closes the window")
    Sys("Tester rolls 40 (1-99)")
    Check(s.myRoll and s.myRoll.n == 40 and s.myRoll.pick == "Off spec" and not pop:IsShown(), "player: the roll is counted, and the window stays closed")
    Addon("Bob-Stonefist", "E", "other")
    Check(NS.RollSession() == s, "player: another roll's end doesn't close this one")
    Addon("Bob-Stonefist", "E", "77.1")
    Check(NS.RollSession() == nil and not pop:IsShown(), "player: the loot master's end closes it")
    FlushTimers()
    Addon("Bob-Stonefist", "S", "77.2", "16800", "30", boots)
    Check(pop:IsShown() and pop.buttons[3]:IsEnabled() and pop.note:GetText():find("/roll 100", 1, true), "player: the next roll opens the window again, to answer")
    pop.buttons[3]:Click("LeftButton")
    Check(#SENT == 1 and SENT[1] == "LootLedger/RAID/1\tP\t77.2\tpass" and #ROLLED == 1 and not pop:IsShown(), "player: Pass tells the loot master, without a roll, and closes the window")
    Addon("Bob-Stonefist", "S", "77.3", "17073", "30", shaker)
    Check(NS.RollSession().sid == "77.2", "player: a second roll doesn't replace the open one")
    FireEvent("CHAT_MSG_ADDON", "LootLedger", "2\tS\t78.1\t16800\t30\t" .. boots, "RAID", "Bob-Stonefist")
    FireEvent("CHAT_MSG_ADDON", "Other", "1\tE\t77.2", "RAID", "Bob-Stonefist")
    Check(NS.RollSession().sid == "77.2", "player: another addon's messages, or a newer format, are left alone")
    FlushTimers() -- nobody ends it: the player's own timer does
    Check(NS.RollSession() == nil and NS.rollError == nil, "player: a roll whose end never comes closes by itself (" .. tostring(NS.rollError) .. ")")
    -- the loot master's own kinds of roll come with the roll
    ROLLED = {}
    SLOT_OF[16800], WORN.player[8] = "INVTYPE_FEET", boots
    Addon("Bob-Stonefist", "T", "77.4", "50=Alt;100=Main spec;7=|;bad")
    Addon("Bob-Stonefist", "S", "77.4", "16800", "30", boots)
    s = NS.RollSession()
    Check(s and #s.types == 2 and s.types[1].max == 50 and s.types[2].max == 100 and pop.count == 3 and pop.buttons[1]:GetText() == "Alt"
        and pop.buttons[3]:GetText() == "Pass" and pop:GetHeight() == 190, "player: the window has the loot master's roll types, in their priority")
    local sentBefore = #SENT
    pop.buttons[1]:Click("LeftButton")
    Sys("Tester rolls 9 (1-50)")
    Check(#ROLLED == 1 and ROLLED[1] == "1-50" and s.myRoll and s.myRoll.pick == "Alt" and s.myRoll.n == 9 and not pop:IsShown(),
        "player: and its buttons roll with the loot master's numbers")
    Check(#SENT == sentBefore + 1 and SENT[#SENT] == "LootLedger/RAID/1\tG\t77.4\t1\t1\t" .. boots, "player: with the roll goes what I have on there")
    Addon("Bob-Stonefist", "E", "77.4")
    FlushTimers()
    Addon("Bob-Stonefist", "T", "77.5", "50=Alt")
    Addon("Bob-Stonefist", "S", "77.6", "16800", "30", boots)
    Check(#NS.RollSession().types == 2 and NS.RollSession().types[2].label == "Off spec", "player: kinds sent for another roll don't count for this one")
    Addon("Bob-Stonefist", "E", "77.6")
    Check(pop:IsShown() and pop.note:GetText() == "You didn't roll. The roll is closed." and not pop.buttons[1]:IsEnabled(),
        "player: left unanswered, the window says the roll is closed")
    FlushTimers()
    Check(not pop:IsShown(), "player: and goes away a few seconds later")
    -- a /roll typed in chat is an answer too
    Addon("Bob-Stonefist", "S", "77.7", "16800", "30", boots)
    Check(pop:IsShown(), "player: open for the next roll")
    Sys("Tester rolls 61 (1-100)")
    Check(NS.RollSession().myRoll and NS.RollSession().myRoll.n == 61 and not pop:IsShown(), "player: a /roll typed in chat closes the window as well")
    Addon("Bob-Stonefist", "E", "77.7")
    FlushTimers()

    -- a drop of the log rolled for again: one that group loot gave to somebody
    ;(function()
        local ring = L(4, 18821, "Quick Strike Ring")
        local e = { t = NOW - 600, item = 18821, link = ring, q = 4, n = 1, to = "Bob Stonefist", cls = "WARRIOR", how = "need", roll = 44, src = "trash" }
        run.loot[#run.loot + 1] = e
        local before, wasPinned = #NS.Pending(), LootLedgerDB.masterPinShown
        NS.ShowMasterPin(false)
        SENT, SAID, PRINTED = {}, {}, {}
        local function OnList(p)
            for _, x in ipairs(NS.Pending()) do
                if x == p then return true end
            end
            return false
        end
        local function PinRow(p)
            local _, pl = NS.MasterPin()
            for i, x in ipairs(pl.data) do
                if x == p then return pl.rows[i] end
            end
        end
        NS.EntryMenu(run, e)
        local at
        for i, item in ipairs(FindMenu().data) do
            if item.value == "roll" then at = i end
        end
        Check(at and FindMenu().data[at].label == "Re-roll this item" and FindMenu().data[at - 1].value == "pool"
            and FindMenu().data[at - 1].label == "Put back on the Loot master list" and FindMenu().data[at + 1].value == "ignore",
            "re-roll: a drop's menu has Put back on the Loot master list and Re-roll this item")
        FindMenu().onPick("roll")
        local s = NS.RollSession()
        local p = NS.Pending()[#NS.Pending()]
        local pinWin = NS.MasterPin()
        Check(#NS.Pending() == before + 1 and p.item == 18821 and p.link == ring and p.t == e.t and p.from == "Trash" and e.pid == p.id
            and p.holder == "Bob Stonefist" and p.was.how == "need", "re-roll: the drop goes on the loot master's list, with who has it")
        Check(s and s.open and s.mine and s.pid == p.id and s.item == 18821 and table.concat(SAID, " | "):find("Quick Strike Ring", 1, true)
            and SENT[#SENT]:find("\tS\t", 1, true), "re-roll: and its roll starts, announced like any other (" .. table.concat(SAID, " | ") .. ")")
        Check(pinWin and pinWin:IsShown() and LootLedgerDB.masterPinShown == true and PinRow(p) ~= nil, "re-roll: the pinned list opens with the item on it")
        Check(e.to == "Bob Stonefist" and e.how == "need" and e.roll == 44, "re-roll: the log keeps who has it while the roll runs")
        Check(NS.RollFromLog(run, e) == false and #NS.Pending() == before + 1 and table.concat(PRINTED, " | "):find("a roll is already open", 1, true),
            "re-roll: not while a roll is open")
        Sys("Alice rolls 80 (1-100)")
        Sys("Bob rolls 12 (1-100)")
        NS.EndRoll()
        FlushTimers()
        Check(#p.rolls == 2 and p.rolls[1].name == "Alice Dawn" and NS.RollStateText(p):find("Top:", 1, true)
            and NS.TradeTimeText(p):find("~1 h 50 m", 1, true), "re-roll: the rolls are on the item, with the time left to trade it (" .. NS.TradeTimeText(p) .. ")")
        SAID, PRINTED = {}, {}
        NS.RollAward(p, "Alice Dawn", { pick = "Main spec", roll = 80 })
        FlushTimers()
        Check(e.to == "Alice Dawn" and e.how == "roll" and e.roll == 80 and e.pick == "Main spec" and #e.rolls == 2 and p.winner == "Alice Dawn" and OnList(p),
            "re-roll: the winner named is who the log says has it now")
        Check(SAID[1] and SAID[1]:find("goes to Alice Dawn (Main spec, rolled 80). Bob Stonefist has it: please trade it.", 1, true)
            and table.concat(PRINTED, " | "):find("Bob Stonefist has it: they trade it, or give it back to you to trade.", 1, true), "re-roll: the group is told who trades it (" .. tostring(SAID[1]) .. ")")
        local prow = PinRow(p)
        TIP = {}
        prow:GetScript("OnEnter")(prow)
        Check(prow.parts.buttons.trade.on and prow.parts.buttons.roll.label == "Re-roll"
            and table.concat(TIP, " | "):find("Bob Stonefist has it. Trade works once it is in your bags.", 1, true), "re-roll: the Trade button is on with a winner named; the tooltip says who has the item")
        TIP = nil
        -- Trade while it is still with the one who got it: the trade opens, and chat says where the item is
        TRADES, USED, PRINTED = {}, {}, {}
        NS.RollTrade(p)
        Check(#TRADES == 1 and TRADES[1] == "raid3" and table.concat(PRINTED, " | "):find("isn't in your bags: Bob Stonefist still has it.", 1, true),
            "re-roll: Trade opens the trade with the winner, and says the item isn't here yet")
        UNITS.NPC = UNITS.raid3
        FireEvent("TRADE_SHOW")
        Check(#USED == 0 and p.holder == "Bob Stonefist", "re-roll: nothing to put in while somebody else has it")
        FireEvent("TRADE_CLOSED")
        -- they give it back: it is mine to trade, like any item of the list
        local wasSlot, wasTip = BAG[6], TIPS[6]
        BAG[6] = 18821
        TIPS[6] = { "Quick Strike Ring", "Soulbound", (BIND_TRADE_TIME_REMAINING:gsub("%%s", "1 hour 12 min")) }
        Wait(6)
        NS.Changed()
        FlushTimers()
        Check(NS.TradeTimeText(p):find("1 h 12 m", 1, true) and not NS.TradeTimeText(p):find("~", 1, true) and p.holder == nil,
            "re-roll: back in my bags, the item has no other holder and shows its own trade time (" .. NS.TradeTimeText(p) .. ")")
        TRADES, USED, PRINTED = {}, {}, {}
        NS.RollTrade(p)
        FireEvent("TRADE_SHOW")
        Check(#TRADES == 1 and #USED == 1 and USED[1] == "0:6" and not table.concat(PRINTED, " | "):find("still has it", 1, true),
            "re-roll: Trade then puts it in the trade window")
        FireEvent("TRADE_CLOSED")
        FlushTimers()
        Check(OnList(p), "re-roll: a trade closed with nothing traded leaves it on the list")
        -- taken back for the checks that follow, as the log had it
        BAG[6], TIPS[6] = wasSlot, wasTip
        p.holder = "Bob Stonefist"
        Wait(6)
        -- taken back: as the log had it
        NS.RollUnaward(p)
        FlushTimers()
        Check(e.to == "Bob Stonefist" and e.cls == "WARRIOR" and e.how == "need" and e.roll == 44 and e.pick == nil and e.rolls == nil and p.winner == nil,
            "re-roll: the decision taken back, the log has it as before")
        p.rolls, p.passed = nil, nil
        Check(NS.RollStateText(p):find("Bob Stonefist", 1, true) and NS.RollStateText(p):find("has it", 1, true), "re-roll: an item not rolled yet says who has it")
        -- from the log again while it is on the list: the same item, not a second one
        NS.RollFromLog(run, e)
        Check(#NS.Pending() == before + 1 and NS.RollSession() and NS.RollSession().pid == p.id, "re-roll: again from the log, it is the same item of the list")
        Sys("Bob rolls 91 (1-100)")
        NS.EndRoll()
        FlushTimers()
        -- the one who has it wins: it stays, and is off the list
        SAID = {}
        NS.RollAward(p, "Bob Stonefist", { pick = "Main spec", roll = 91 })
        FlushTimers()
        Check(not OnList(p) and #NS.Pending() == before and e.to == "Bob Stonefist" and e.how == "roll" and e.roll == 91
            and SAID[1] and not SAID[1]:find("please trade", 1, true), "re-roll: won by the one who has it, it stays there and leaves the list")
        -- once it left the list: a new item
        NS.RollFromLog(run, e)
        local p2 = NS.Pending()[#NS.Pending()]
        Check(p2 ~= p and e.pid == p2.id and p2.was.how == "roll" and p2.was.roll == 91 and NS.RollSession().pid == p2.id, "re-roll: and can be rolled for once more")
        NS.EndRoll()
        FlushTimers()
        -- one of my own: no holder, traded like any item of the list
        local mine = { t = NOW - 60, item = 18822, link = L(4, 18822, "Obsidian Edged Blade"), q = 4, n = 1, to = me, how = "greed", roll = 70, src = "trash" }
        run.loot[#run.loot + 1] = mine
        NS.RollFromLog(run, mine)
        local p3 = NS.Pending()[#NS.Pending()]
        Check(p3.item == 18822 and p3.holder == nil and p3.was.how == "greed" and NS.TradeTimeText(p3):find("not in bags", 1, true), "re-roll: my own drop has no other holder")
        NS.EndRoll()
        FlushTimers()
        NS.RollAward(p3, "Alice Dawn")
        NS.RollUnaward(p3)
        Check(mine.to == me and mine.how == "greed" and mine.roll == 70, "re-roll: and goes back to how it was won")
        -- back on the list without a roll, to hand out some other way
        local back = { t = NOW - 60, item = 18824, link = L(4, 18824, "Magma Tempered Boots"), q = 4, n = 1, to = "Tessa Quill", cls = "PRIEST", how = "greed", roll = 3, src = "trash" }
        run.loot[#run.loot + 1] = back
        NS.ShowMasterPin(false)
        SAID, SENT, PRINTED = {}, {}, {}
        NS.EntryMenu(run, back)
        FindMenu().onPick("pool")
        FlushTimers()
        local p4 = NS.Pending()[#NS.Pending()]
        Check(p4.item == 18824 and back.pid == p4.id and p4.holder == "Tessa Quill" and NS.RollSession() == nil and #SAID == 0 and #SENT == 0
            and (NS.MasterPin()):IsShown() and PinRow(p4) ~= nil and table.concat(PRINTED, " | "):find("is back on the Loot master list.", 1, true)
            and back.to == "Tessa Quill" and back.how == "greed", "pool: Put back puts the drop on the list and opens the pinned list, with no roll and nothing said")
        local n4 = #NS.Pending()
        PRINTED = {}
        NS.EntryMenu(run, back)
        FindMenu().onPick("pool")
        FlushTimers()
        Check(#NS.Pending() == n4 and table.concat(PRINTED, " | "):find("is on the Loot master list already.", 1, true), "pool: once only")
        NS.RollAward(p4, "Alice Dawn")
        FlushTimers()
        Check(back.to == "Alice Dawn" and back.how == "ml" and p4.winner == "Alice Dawn" and table.concat(SAID, " | "):find("Tessa Quill has it: please trade it.", 1, true),
            "pool: given by hand from the list, the log follows and the group is told who trades it")
        local dg = NS.Group(run.group) or NS.ActiveGroup()
        local wasDE = dg.de
        dg.de = "Bob Stonefist"
        NS.RollSendToDE(p4)
        FlushTimers()
        Check(p4.de == true and p4.winner == "Bob Stonefist" and back.tag == "de" and back.to == "Bob Stonefist", "pool: or sent to the disenchanter (" .. tostring(p4.winner) .. ")")
        dg.de = wasDE
        NS.RollUnaward(p4)
        Check(back.to == "Tessa Quill" and back.how == "greed" and back.roll == 3 and back.tag == nil, "pool: taken back, the log has it as it was")
        for i, y in ipairs(NS.Pending()) do
            if y == p4 then table.remove(NS.Pending(), i) break end
        end
        table.remove(run.loot)
        -- alone: no roll, and nothing added
        local n = #NS.Pending()
        local wasRaid, wasGrouped = RAID, GROUPED
        RAID, GROUPED = false, false
        PRINTED = {}
        local lone = { t = NOW - 60, item = 18823, link = L(4, 18823, "Aged Core Leather Gloves"), q = 4, n = 1, to = "Bob Stonefist", how = "need", src = "trash" }
        run.loot[#run.loot + 1] = lone
        Check(NS.RollFromLog(run, lone) == false and #NS.Pending() == n and lone.pid == nil and table.concat(PRINTED, " | "):find("you aren't in a group", 1, true),
            "re-roll: not without a group")
        RAID, GROUPED = wasRaid, wasGrouped
        -- as it was
        for _, x in ipairs({ p2, p3 }) do
            for i, y in ipairs(NS.Pending()) do
                if y == x then table.remove(NS.Pending(), i) break end
            end
        end
        for _ = 1, 3 do table.remove(run.loot) end
        NS.ShowMasterPin(wasPinned and true or false)
        NS.Changed()
        FlushTimers()
        SENT, SAID, PRINTED = {}, {}, {}
    end)()

    -- a trade with the disenchanter: everything sent there goes in, not one item a trade
    ;(function()
        local dg = NS.Group(run.group) or NS.ActiveGroup()
        local wasDE, wasBag, wasTips, n0, loot0 = dg.de, {}, {}, #NS.Pending(), #run.loot
        for i = 1, 6 do wasBag[i], wasTips[i], BAG[i], TIPS[i] = BAG[i], TIPS[i], nil, nil end
        local links, ps, es = {}, {}, {}
        for i, def in ipairs({ { 18901, "Dull Band" }, { 18902, "Plain Cloak" }, { 18903, "Old Mace" }, { 18904, "Fine Helm" }, { 18905, "Bent Shield" } }) do
            links[i] = L(3, def[1], def[2])
            es[i] = { t = NOW - 60, item = def[1], link = links[i], q = 3, n = 1, to = me, how = "ml", src = "trash" }
            run.loot[#run.loot + 1] = es[i]
            ps[i] = NS.ListFromLog(run, es[i])
            BAG[i] = def[1]
        end
        dg.de = "Tessa Quill"
        NS.RollSendToDE(ps[3]) -- sent there while somebody else was the disenchanter
        dg.de = "Bob Stonefist"
        NS.RollSendToDE(ps[1])
        NS.RollSendToDE(ps[2])
        NS.RollAward(ps[4], "Alice Dawn")   -- somebody else's
        NS.RollAward(ps[5], "Bob Stonefist") -- the disenchanter's own, given by hand
        FlushTimers()
        Check(ps[1].de and ps[1].winner == "Bob Stonefist" and ps[3].de and ps[3].winner == "Tessa Quill" and not ps[5].de, "de trade: items sent to the disenchanter, one under an earlier name")
        TRADES, USED, PRINTED = {}, {}, {}
        UNITS.NPC = UNITS.raid2
        FireEvent("TRADE_SHOW")
        Check(#USED == 1 and USED[1] == "0:1", "de trade: the first item goes in when the window opens")
        FlushTimers()
        Check(table.concat(USED, " ") == "0:1 0:2 0:3 0:5", "de trade: then every other one that is to be disenchanted, and what else is the disenchanter's (" .. table.concat(USED, " ") .. ")")
        TRADE_SLOTS[1], TRADE_SLOTS[2], TRADE_SLOTS[3], TRADE_SLOTS[4] = links[1], links[2], links[3], links[5]
        FireEvent("TRADE_ACCEPT_UPDATE", 1, 1)
        FireEvent("UI_INFO_MESSAGE", 1, ERR_TRADE_COMPLETE)
        FireEvent("TRADE_CLOSED")
        FlushTimers()
        Check(#NS.Pending() == n0 + 1 and NS.Pending()[#NS.Pending()] == ps[4] and es[3].to == "Bob Stonefist" and es[3].tag == "de"
            and es[1].to == "Bob Stonefist" and es[4].to == "Alice Dawn", "de trade: all of them leave the list, and the log has the disenchanter who got them")
        -- a trade closed at once: nothing more goes in, and not into the next trade
        for i = 1, 6 do TRADE_SLOTS[i] = nil end
        local e6 = { t = NOW - 60, item = 18906, link = L(3, 18906, "Torn Sash"), q = 3, n = 1, to = me, how = "ml", src = "trash" }
        local e7 = { t = NOW - 60, item = 18907, link = L(3, 18907, "Thin Robe"), q = 3, n = 1, to = me, how = "ml", src = "trash" }
        run.loot[#run.loot + 1], run.loot[#run.loot + 2] = e6, e7
        local p6, p7 = NS.ListFromLog(run, e6), NS.ListFromLog(run, e7)
        BAG[1], BAG[2] = 18906, 18907
        NS.RollSendToDE(p6)
        NS.RollSendToDE(p7)
        USED = {}
        FireEvent("TRADE_SHOW")
        FireEvent("TRADE_CLOSED")
        UNITS.NPC = UNITS.raid3
        FireEvent("TRADE_SHOW")
        FlushTimers()
        Check(table.concat(USED, " ") == "0:1 0:4", "de trade: a trade closed at once gets the first item only; the next trade gets that player's item and none of the disenchanter's (" .. table.concat(USED, " ") .. ")")
        FireEvent("TRADE_CLOSED")
        -- as it was
        for _, x in ipairs({ ps[4], p6, p7 }) do
            for i, y in ipairs(NS.Pending()) do
                if y == x then table.remove(NS.Pending(), i) break end
            end
        end
        while #run.loot > loot0 do table.remove(run.loot) end
        for i = 1, 6 do BAG[i], TIPS[i] = wasBag[i], wasTips[i] end
        dg.de = wasDE
        NS.Changed()
        FlushTimers()
        SENT, SAID, PRINTED, USED, TRADES = {}, {}, {}, {}, {}
    end)()

    -- a finished trade is noticed however the game tells it
    ;(function()
        local wasBag, wasTips, loot0, wasNPC = {}, {}, #run.loot, UNITS.NPC
        for i = 1, 6 do wasBag[i], wasTips[i], BAG[i], TIPS[i], TRADE_SLOTS[i] = BAG[i], TIPS[i], nil, nil, nil end
        local made = {}
        local function Item(id, name, slot)
            local link = L(4, id, name)
            local e = { t = NOW - 60, item = id, link = link, q = 4, n = 1, to = me, how = "ml", src = "trash" }
            run.loot[#run.loot + 1] = e
            local p = NS.ListFromLog(run, e)
            made[#made + 1] = p
            BAG[slot] = id
            return p, e, link
        end
        local function OnList(p)
            for _, x in ipairs(NS.Pending()) do
                if x == p then return true end
            end
            return false
        end
        NS.ShowMasterPin(false)
        -- the window empties before "Trade complete." comes
        local p1, e1, l1 = Item(18911, "Wiped Blade", 1)
        NS.RollAward(p1, "Alice Dawn")
        UNITS.NPC = UNITS.raid3
        USED = {}
        FireEvent("TRADE_SHOW")
        TRADE_SLOTS[1] = l1
        FireEvent("TRADE_PLAYER_ITEM_CHANGED", 1)
        FireEvent("TRADE_ACCEPT_UPDATE", 1, 1)
        TRADE_SLOTS[1] = nil
        FireEvent("TRADE_PLAYER_ITEM_CHANGED", 1)
        FireEvent("TRADE_ACCEPT_UPDATE", 1, 1)
        FireEvent("TRADE_CLOSED")
        Check(OnList(p1), "trade: closing alone doesn't take an item off the list")
        PRINTED = {}
        FireEvent("UI_INFO_MESSAGE", 1, ERR_TRADE_COMPLETE)
        Check(USED[1] == "0:1" and not OnList(p1) and e1.to == "Alice Dawn" and table.concat(PRINTED, " | "):find("traded to Alice Dawn", 1, true),
            "trade: what was accepted counts, also when the window is empty by the time the trade is complete")
        BAG[1] = nil
        FlushTimers()
        -- no "Trade complete." at all: the item is gone from the bags
        local p2, e2 = Item(18912, "Silent Helm", 2)
        NS.RollAward(p2, "Alice Dawn")
        FireEvent("TRADE_SHOW")
        FireEvent("TRADE_CLOSED")
        Check(OnList(p2), "trade: still on the list while it is in the bags")
        BAG[2] = nil
        PRINTED = {}
        FlushTimers()
        Check(not OnList(p2) and e2.to == "Alice Dawn" and table.concat(PRINTED, " | "):find("traded to Alice Dawn", 1, true),
            "trade: an item that left the bags in the trade is off the list, with nothing else to go by")
        -- cancelled: it stays, and leaving the bags later is no trade
        local p3, e3, l3 = Item(18913, "Kept Ring", 3)
        NS.RollAward(p3, "Alice Dawn")
        FireEvent("TRADE_SHOW")
        TRADE_SLOTS[1] = l3
        FireEvent("TRADE_PLAYER_ITEM_CHANGED", 1)
        TRADE_SLOTS[1] = nil
        FireEvent("TRADE_CLOSED")
        FlushTimers()
        Check(OnList(p3), "trade: a trade that was cancelled leaves the item on the list")
        BAG[3] = nil
        UNITS.NPC = UNITS.raid2
        FireEvent("TRADE_SHOW")
        FireEvent("TRADE_CLOSED")
        FlushTimers()
        Check(OnList(p3) and e3.to == "Alice Dawn", "trade: one that leaves the bags some time after a trade wasn't traded in it")
        BAG[3] = 18913
        -- somebody else opened the trade and the game has no name yet
        UNITS.NPC = nil
        USED = {}
        FireEvent("TRADE_SHOW")
        Check(#USED == 0, "trade: nothing is put in while the partner isn't known")
        UNITS.NPC = UNITS.raid3
        FlushTimers()
        Check(#USED == 1 and USED[1] == "0:3", "trade: once the name is there, the items go in (" .. table.concat(USED, " ") .. ")")
        TRADE_SLOTS[1] = l3
        FireEvent("TRADE_ACCEPT_UPDATE", 1, 1)
        FireEvent("UI_INFO_MESSAGE", 1, ERR_TRADE_COMPLETE)
        FireEvent("TRADE_CLOSED")
        Check(not OnList(p3), "trade: and the trade counts")
        BAG[3], TRADE_SLOTS[1] = nil, nil
        FlushTimers()
        -- no unit to ask at all: the name the trade window shows
        local p4, e4, l4 = Item(18914, "Named Cloak", 4)
        NS.RollAward(p4, "Alice Dawn")
        UNITS.NPC = nil
        TradeFrameRecipientNameText = { GetText = function() return "Alice" end }
        USED = {}
        FireEvent("TRADE_SHOW")
        TRADE_SLOTS[1] = l4
        FireEvent("TRADE_ACCEPT_UPDATE", 1, 1)
        FireEvent("UI_INFO_MESSAGE", 1, ERR_TRADE_COMPLETE)
        FireEvent("TRADE_CLOSED")
        Check(USED[1] == "0:4" and not OnList(p4) and e4.to == "Alice Dawn", "trade: the partner is read from the trade window when the game gives no unit")
        TradeFrameRecipientNameText = nil
        BAG[4], TRADE_SLOTS[1] = nil, nil
        FlushTimers()
        -- traded to somebody else than was named
        local p5, e5, l5 = Item(18915, "Swapped Axe", 5)
        NS.RollAward(p5, "Alice Dawn", { pick = "Main spec", roll = 77 })
        UNITS.NPC = UNITS.raid2
        USED, PRINTED = {}, {}
        FireEvent("TRADE_SHOW")
        TRADE_SLOTS[1] = l5
        FireEvent("TRADE_PLAYER_ITEM_CHANGED", 1)
        FireEvent("TRADE_ACCEPT_UPDATE", 1, 1)
        FireEvent("UI_INFO_MESSAGE", 1, ERR_TRADE_COMPLETE)
        FireEvent("TRADE_CLOSED")
        Check(#USED == 0 and not OnList(p5) and e5.to == "Bob Stonefist" and e5.how == "ml" and e5.roll == nil
            and table.concat(PRINTED, " | "):find("traded to Bob Stonefist, not Alice Dawn as named", 1, true),
            "trade: an item traded to somebody else than was named is theirs, and off the list (" .. table.concat(PRINTED, " | ") .. ")")
        BAG[5], TRADE_SLOTS[1] = nil, nil
        FlushTimers()
        -- put in, taken out again, and something else traded: still to hand out
        local p6, e6, l6 = Item(18916, "Second Thought Staff", 6)
        NS.RollAward(p6, "Alice Dawn")
        UNITS.NPC = UNITS.raid3
        FireEvent("TRADE_SHOW")
        TRADE_SLOTS[1] = l6
        FireEvent("TRADE_ACCEPT_UPDATE", 1, 0)
        TRADE_SLOTS[1] = nil
        FireEvent("TRADE_PLAYER_ITEM_CHANGED", 1)
        FireEvent("TRADE_ACCEPT_UPDATE", 0, 0)
        FireEvent("TRADE_ACCEPT_UPDATE", 1, 1)
        FireEvent("UI_INFO_MESSAGE", 1, ERR_TRADE_COMPLETE)
        FireEvent("TRADE_CLOSED")
        FlushTimers()
        Check(OnList(p6) and e6.to == "Alice Dawn" and NS.rollError == nil, "trade: an item taken out of the window again before the trade stays on the list (" .. tostring(NS.rollError) .. ")")
        -- as it was
        for _, x in ipairs(made) do
            for i, y in ipairs(NS.Pending()) do
                if y == x then table.remove(NS.Pending(), i) break end
            end
        end
        while #run.loot > loot0 do table.remove(run.loot) end
        for i = 1, 6 do BAG[i], TIPS[i], TRADE_SLOTS[i] = wasBag[i], wasTips[i], nil end
        UNITS.NPC = wasNPC
        FireEvent("TRADE_SHOW")
        FireEvent("TRADE_CLOSED")
        NS.Changed()
        FlushTimers()
        SENT, SAID, PRINTED, USED, TRADES = {}, {}, {}, {}, {}
    end)()

    -- what the group has on: one inspect a day of each player, in a raid group's session
    ;(function()
        local hood, sabatons, slippers = L(3, 4001, "Grey Hood"), L(3, 4002, "Iron Sabatons"), L(2, 4003, "Worn Slippers")
        local scanned = NS.GearScan("Bob Stonefist")
        Check(scanned and scanned[16] == axe and scanned[17] == plank and type(scanned.t) == "number" and NS.GearScan("Tessa Quill") == nil,
            "scan: the inspect for a roll kept everything that player wears")
        local cur = NS.CurrentRun()
        local gid = NS.Groups()[1].id
        local wasGroup, wasOn, wasCombat, wasNotify = cur.group, LootLedgerCharDB.run, InCombatLockdown, NotifyInspect
        local wasSent, wasSaid = SENT, SAID
        SENT, SAID = {}, {}
        local function Tick()
            NS.GearScanTick()
            FlushTimers()
        end
        local function Age(name) NS.GearScan(name).t = NOW - 86400 end
        INSPECTED = {}
        LootLedgerDB.gear = {}
        WORN.raid2[8], WORN.raid3 = sabatons, { [1] = hood, [8] = slippers, [16] = staff }
        LootLedgerCharDB.run, cur.group = nil, 0
        Tick()
        Check(#INSPECTED == 0, "scan: nobody is inspected in a pick-up run")
        LootLedgerCharDB.run = gid
        Tick()
        Check(#INSPECTED == 0, "scan: nor when the session isn't the raid group's")
        cur.group = gid
        LootLedgerDB.gearScan = false
        Tick()
        Check(#INSPECTED == 0, "scan: nor with the setting off")
        LootLedgerDB.gearScan = true
        InCombatLockdown = function() return true end
        Tick()
        Check(#INSPECTED == 0, "scan: nor in combat")
        InCombatLockdown = wasCombat
        Tick()
        scanned = NS.GearScan("Bob Stonefist")
        Check(#INSPECTED == 1 and INSPECTED[1] == "raid2" and scanned and scanned[8] == sabatons and scanned[16] == axe and scanned.t == NOW
            and NS.GearScan("Alice Dawn") == nil, "scan: in a raid group's session one player is inspected at a time, and all they wear is kept")
        Tick()
        Check(#INSPECTED == 2 and INSPECTED[2] == "raid3" and NS.GearScan("Alice Dawn")[1] == hood, "scan: then the next one")
        Tick()
        Tick()
        Check(#INSPECTED == 2 and NS.GearScan("Tessa Quill") == nil and NS.GearScan(me) == nil,
            "scan: a player seen today isn't inspected again; one who can't be, and I myself, are left alone")
        Age("Bob Stonefist")
        Tick()
        Check(#INSPECTED == 3 and INSPECTED[3] == "raid2" and NS.GearScan("Bob Stonefist").t == NOW, "scan: the day after, once more")
        -- out of range, and no answer
        Age("Alice Dawn")
        CheckInteractDistance = function(unit) return unit ~= "raid3" end
        Tick()
        Check(#INSPECTED == 3, "scan: a player out of inspect range waits")
        CheckInteractDistance = nil
        NotifyInspect = function(unit) INSPECTED[#INSPECTED + 1] = unit end
        Tick()
        Check(#INSPECTED == 4 and INSPECTED[4] == "raid3" and NS.GearScan("Alice Dawn")[1] == hood and NS.GearScan("Alice Dawn").t ~= NOW,
            "scan: an inspect that gets no answer leaves the older read")
        Tick()
        Check(#INSPECTED == 4, "scan: and isn't tried again straight away")
        NotifyInspect = wasNotify
        Wait(61)
        Tick()
        Check(#INSPECTED == 5 and INSPECTED[5] == "raid3" and NS.GearScan("Alice Dawn").t == NOW, "scan: a minute later it is")
        -- a link the game doesn't have yet
        local reads = 0
        Age("Bob Stonefist")
        GetInventoryItemID = function(unit, slot)
            if unit == "raid2" and slot == 5 then
                reads = reads + 1
                if reads == 2 then WORN.raid2[5] = hood end
                return 4001
            end
        end
        Tick()
        Check(NS.GearScan("Bob Stonefist")[5] == hood and reads == 2, "scan: an item whose link isn't there yet is read again (" .. reads .. ")")
        Age("Bob Stonefist")
        WORN.raid2[5] = nil
        Tick()
        Check(NS.GearScan("Bob Stonefist")[5] == "item:4001" and NS.GearScan("Bob Stonefist")[8] == sabatons, "scan: one that never comes is kept by its id")
        GetInventoryItemID = nil
        -- this player's own inspect window
        Age("Bob Stonefist")
        InspectFrame = { IsShown = function() return true end }
        local n = #INSPECTED
        Tick()
        Check(#INSPECTED == n, "scan: not while the game's inspect window is open")
        InspectFrame = nil
        Tick()
        Check(#INSPECTED == n + 1 and NS.GearScan("Bob Stonefist")[5] == nil, "scan: and again once it is shut")

        -- a roll: a player seen today isn't inspected for it, one seen before today is
        MASTER = 0
        Chat("You receive loot: " .. boots .. ".")
        local p5 = NS.Pending()[1]
        Age("Alice Dawn")
        n = #INSPECTED
        Check(p5 and p5.item == 16800 and NS.StartRoll(p5), "scan: a roll for boots")
        Sys("Bob rolls 50 (1-100)")
        Sys("Tessa rolls 40 (1-100)")
        Sys("Alice rolls 30 (1-100)")
        local rb, rt, ra = pinList.rows[2].parts, pinList.rows[3].parts, pinList.rows[4].parts
        Check(#pinList.data == 4 and rb.gear[1]:IsShown() and rb.gear[1].link == sabatons and rb.gear[1].seen == NS.GearScan("Bob Stonefist").t
            and not rb.gear[2]:IsShown() and rb.gearNote:GetText() == "", "roll: a player inspected today has their gear next to the roll at once")
        Check(rt.gearNote:GetText():find("...", 1, true) and ra.gear[1].link == slippers and #INSPECTED == n,
            "roll: one never seen is waited for; one seen before today shows that read meanwhile")
        TIP = {}
        rb.gear[1]:GetScript("OnEnter")(rb.gear[1])
        Check(table.concat(TIP, " | "):find("Worn by Bob Stonefist, read " .. date("%H:%M", rb.gear[1].seen), 1, true), "roll: the tooltip says when it was read")
        TIP = nil
        FlushTimers()
        Check(#INSPECTED == n + 1 and INSPECTED[n + 1] == "raid3" and NS.GearScan("Alice Dawn").t == NOW
            and pinList.rows[3].parts.gearNote:GetText():find("not seen", 1, true), "roll: only the player not seen today is inspected for it")
        NS.EndRoll()
        FlushTimers()

        -- a trade: the other player is inspected again, and what they have on is next to the trade window
        NS.RollAward(p5, "Bob Stonefist", { pick = "Main spec", roll = 50 })
        FlushTimers()
        n = #INSPECTED
        WORN.raid2[8] = slippers
        UNITS.NPC = UNITS.raid2
        TRADE_SLOTS[1] = nil
        FireEvent("TRADE_SHOW")
        Check(#INSPECTED == n and (NS.TradeGear() == nil or not NS.TradeGear():IsShown()), "trade: nothing worn in the window, no inspect and no panel")
        TRADE_SLOTS[1] = boots
        FireEvent("TRADE_PLAYER_ITEM_CHANGED", 1)
        FlushTimers()
        local tg = NS.TradeGear()
        Check(tg and tg:IsShown() and #INSPECTED == n + 1 and INSPECTED[n + 1] == "raid2" and tg.title:GetText():find("Bob Stonefist", 1, true)
            and tg.title:GetText():find("has on", 1, true) and tg.when:GetText() == "Read " .. date("%H:%M", NOW)
            and tg.lines[1].item:GetText() == "For " .. boots and tg.lines[1].gear[1]:IsShown() and tg.lines[1].gear[1].link == slippers
            and not tg.lines[1].gear[2]:IsShown() and not tg.lines[1].note:IsShown(),
            "trade: a worn item in the window inspects the other player and shows what they have on there")
        FireEvent("TRADE_PLAYER_ITEM_CHANGED", 1)
        FireEvent("TRADE_ACCEPT_UPDATE", 1, 0)
        FlushTimers()
        Check(#INSPECTED == n + 1, "trade: once for a trade")
        FireEvent("TRADE_CLOSED")
        Check(not tg:IsShown(), "trade: the panel goes with the trade window")
        -- one who can't be inspected
        UNITS.NPC = UNITS.raid4
        FireEvent("TRADE_SHOW")
        FireEvent("TRADE_PLAYER_ITEM_CHANGED", 1)
        FlushTimers()
        Check(tg:IsShown() and tg.title:GetText():find("Tessa Quill", 1, true) and tg.lines[1].note:IsShown() and tg.lines[1].note:GetText() == "not seen"
            and not tg.lines[1].gear[1]:IsShown() and tg.when:GetText():find("Couldn't be inspected", 1, true), "trade: one who can't be inspected says so")
        FireEvent("TRADE_CLOSED")
        -- handed over
        UNITS.NPC = UNITS.raid2
        FireEvent("TRADE_SHOW")
        FireEvent("TRADE_ACCEPT_UPDATE", 1, 1)
        FireEvent("UI_INFO_MESSAGE", 1, ERR_TRADE_COMPLETE)
        FireEvent("TRADE_CLOSED")
        FlushTimers()
        Check(#NS.Pending() == 0 and not tg:IsShown() and NS.rollError == nil, "trade: and the item is off the list (" .. tostring(NS.rollError) .. ")")

        MASTER = 1
        TRADE_SLOTS[1] = nil
        WORN.raid2[8], WORN.raid3 = nil, nil
        LootLedgerCharDB.run, cur.group = wasOn, wasGroup
        SENT, SAID = wasSent, wasSaid
        NS.ShowMasterPin(false)
        FlushTimers()
    end)()

    -- a scan by hand, who has been scanned, and the gear window
    ;(function()
        local hood = L(3, 4001, "Grey Hood")
        local wasCombat = InCombatLockdown
        local function Tick()
            NS.GearScanTick()
            FlushTimers()
        end
        local function Printed() return table.concat(PRINTED, " | ") end
        NS.ShowHistory("groups")
        FlushTimers()
        NS.ShowHistory("loot")
        FlushTimers()
        local buttons = NS.ScanButtons()
        local mparts = select(6, NS.MembersState())
        Check(#buttons == 2 and buttons[1]:GetText() == "Scan gear" and buttons[2]:GetText() == "Scan gear" and NS.GearScanLeft() == nil
            and (mparts.scan == buttons[1] or mparts.scan == buttons[2]), "scan button: one on the Groups tab and one on the Loot tab")
        TIP = {}
        buttons[1]:GetScript("OnEnter")(buttons[1])
        Check(TIP[1] == "Scan gear" and TIP[2] == "Click to inspect everyone in your group." and TIP[3]:find("Green square", 1, true), "scan button: its tooltip")
        TIP = nil
        -- Bob was read today, Alice the day before, Tessa never (she can't be inspected)
        WORN.raid3 = { [1] = hood }
        NS.GearScan("Alice Dawn").t = NOW - 86400
        INSPECTED, PRINTED = {}, {}
        buttons[1]:Click("LeftButton")
        FlushTimers()
        Check(NS.GearScanLeft() == 2 and buttons[1]:GetText() == "Stop (2)" and buttons[2]:GetText() == "Stop (2)" and #INSPECTED == 1 and INSPECTED[1] == "raid3"
            and NS.GearScan("Alice Dawn").t == NOW and Printed():find("inspecting 3 players", 1, true),
            "scan button: a click inspects the group, the ones not read today first (" .. tostring(buttons[1]:GetText()) .. ")")
        Tick()
        Check(#INSPECTED == 2 and INSPECTED[2] == "raid2" and NS.GearScanLeft() == 1, "scan button: then the ones read today, again")
        Tick()
        Check(NS.GearScanLeft() == nil and buttons[1]:GetText() == "Scan gear" and #INSPECTED == 2
            and Printed():find("2 of 3 players inspected. Not reached: ", 1, true) and Printed():find("Tessa Quill", 1, true),
            "scan button: it ends with who it couldn't reach (" .. Printed() .. ")")
        -- in combat it waits; a second click stops it
        InCombatLockdown = function() return true end
        PRINTED = {}
        buttons[2]:Click("LeftButton")
        FlushTimers()
        Tick()
        Check(NS.GearScanLeft() == 3 and #INSPECTED == 2 and buttons[1]:GetText() == "Stop (3)", "scan button: in combat it waits")
        InCombatLockdown = wasCombat
        Tick()
        Check(#INSPECTED == 3 and NS.GearScanLeft() == 2, "scan button: and goes on after it")
        buttons[2]:Click("LeftButton")
        FlushTimers()
        Check(NS.GearScanLeft() == nil and Printed():find("scan stopped: 1 of 3 players inspected.", 1, true) and buttons[2]:GetText() == "Scan gear",
            "scan button: a second click stops it")
        Tick()
        Check(#INSPECTED == 3, "scan button: stopped, nobody else is inspected")

        -- the squares
        NS.GearScan("Alice Dawn").t = NOW - 86400
        local sq = NS.ScanMark(LootLedgerFrame)
        NS.SetScanMark(sq, "Bob Stonefist")
        local today = sq:IsShown() and sq.state
        NS.SetScanMark(sq, "Alice Dawn")
        local before = sq:IsShown() and sq.state
        NS.SetScanMark(sq, "Tessa Quill")
        local never = sq:IsShown()
        NS.SetScanMark(sq, me)
        Check(today == "today" and before == "before" and never == false and not sq:IsShown(), "mark: read today, read before today, never read, and none for me")
        Check(NS.ScanText("Bob Stonefist") == "Gear read today, " .. date("%H:%M", NS.GearScan("Bob Stonefist").t)
            and NS.ScanText("Alice Dawn") == "Gear read " .. date("%d %b", NOW - 86400) and NS.ScanText("Tessa Quill") == "Gear not read yet"
            and NS.ScanText(me) == nil and NS.ScanText("Tessa Quill", true) == "not read yet", "mark: and in words")
        local _, _, _, _, g5 = NS.HistoryState()
        g5:SetRun(run)
        local function GridRow(name)
            for _, row in ipairs(g5.rows) do
                if row:IsShown() and row.who.name == name then return row end
            end
        end
        local rowBob, rowTessa = GridRow("Bob Stonefist"), GridRow("Tessa Quill")
        Check(rowBob and rowBob.scan:IsShown() and rowBob.scan.state == "today" and rowTessa and not rowTessa.scan:IsShown(),
            "mark: the loot grid has it by each player")
        local mrow = mparts.list.rows[1]
        Check(#mparts.list.data == 0 or (mrow.scan ~= nil), "mark: the Groups tab's member list has it too")

        -- the gear window
        local function SlotOf(n)
            for _, b in ipairs(NS.GearWindow().slots) do
                if b.slot == n then return b end
            end
        end
        local n = #INSPECTED
        TIP = {}
        rowBob.who:GetScript("OnEnter")(rowBob.who)
        Check(TIP[1]:find("Bob Stonefist", 1, true) and TIP[2]:find("Gear read today", 1, true) and TIP[3] == "Click to show gear.", "gear: a player's tooltip in the grid")
        TIP = nil
        rowBob.who:Click("LeftButton")
        FlushTimers()
        local gw = NS.GearWindow()
        Check(gw and gw:IsShown() and gw.who == "Bob Stonefist" and gw.nsTitle:GetText():find("Bob Stonefist", 1, true) and gw.when:GetText():find("Read today, ", 1, true)
            and SlotOf(16).link == axe and SlotOf(16).text:GetText():find("Old Axe", 1, true) and SlotOf(17).link == plank and SlotOf(1).link == nil
            and SlotOf(1).text:GetText():find("Head", 1, true) and #gw.slots == 17 and #INSPECTED == n,
            "gear: a click on a player in the grid opens their gear, without an inspect when it was read today")
        WORN.raid2[1] = hood
        gw.refresh:Click("LeftButton")
        FlushTimers()
        Check(#INSPECTED == n + 1 and INSPECTED[n + 1] == "raid2" and SlotOf(1).link == hood, "gear: Refresh inspects them again")
        WORN.raid2[1] = nil
        rowBob.who:Click("LeftButton")
        Check(not gw:IsShown(), "gear: a click on the same player closes it")
        -- read before today, and in the group: inspected when it opens
        n = #INSPECTED
        NS.ShowGear("Alice Dawn", "MAGE")
        FlushTimers()
        Check(gw:IsShown() and gw.who == "Alice Dawn" and #INSPECTED == n + 1 and INSPECTED[n + 1] == "raid3" and SlotOf(1).link == hood
            and gw.when:GetText():find("Read today, ", 1, true), "gear: a player not read today is inspected when it opens")
        NS.ShowGear("Tessa Quill")
        FlushTimers()
        Check(gw.who == "Tessa Quill" and gw.when:GetText():find("Not read yet.", 1, true) and gw.when:GetText():find("Not reached", 1, true)
            and SlotOf(16).link == nil and #INSPECTED == n + 1, "gear: one who can't be inspected says so")
        NS.ShowGear(me)
        Check(gw.who == me and gw.when:GetText() == "Your own gear, as it is now." and SlotOf(16).link == sulfuras and SlotOf(8).link == boots,
            "gear: my own is read as it is")
        NS.ShowGear("Nobody Atall")
        FlushTimers()
        Check(gw.who == "Nobody Atall" and gw.when:GetText() == "Not read yet." and #INSPECTED == n + 1, "gear: a player who isn't here is just not read")
        gw:Hide()
        -- the Groups tab: Inspect in the right-click menu
        NS.ShowHistory("groups")
        FlushTimers()
        local _, mg = NS.MembersState()
        local wasMember = mg and NS.Members(mg)["Bob Stonefist"] ~= nil
        if mg and not wasMember then
            NS.AddMember(mg, "Bob Stonefist", "WARRIOR")
            FlushTimers()
        end
        mparts = select(6, NS.MembersState())
        local bobRow
        for _, row in ipairs(mparts.list.rows) do
            if row:IsShown() and row.item and row.item.name == "Bob Stonefist" then bobRow = row end
        end
        Check(bobRow and bobRow.scan:IsShown() and bobRow.scan.state == "today", "mark: a member read today has the green square on the Groups tab")
        TIP = {}
        if bobRow then bobRow:GetScript("OnEnter")(bobRow) end
        Check(table.concat(TIP, " | "):find("Gear read today, ", 1, true), "mark: and the member's tooltip says when")
        TIP = nil
        if bobRow then bobRow:Click("RightButton") end
        local menu = FindMenu()
        local at
        for i, it in ipairs(menu and menu.data or {}) do
            if it.value == "gear" then at = i end
        end
        Check(at and menu.data[at].label:find("Inspect", 1, true) and menu.data[at].label:find(NS.ScanText("Bob Stonefist", true), 1, true),
            "gear: Inspect in a member's right-click menu, with when they were read")
        if at then menu.onPick("gear") end
        NS.UI.CloseMenu()
        FlushTimers()
        Check(gw:IsShown() and gw.who == "Bob Stonefist" and SlotOf(16).link == axe, "gear: and it opens their gear")
        gw:Hide()
        if mg and not wasMember then
            NS.RemoveMember(mg, "Bob Stonefist")
            FlushTimers()
        end
        Check(NS.rollError == nil, "gear: no errors (" .. tostring(NS.rollError) .. ")")

        WORN.raid3 = nil
        PRINTED = {}
        NS.ShowHistory("master")
        FlushTimers()
    end)()

    -- a test roll the group takes part in
    ;(function()
        local wasSent, wasSaid, wasRaid, wasGrouped, wasTime = SENT, SAID, RAID, GROUPED, LootLedgerDB.rollTime
        local function Sent() return table.concat(SENT, " | ") end
        for at = #NS.Pending(), 1, -1 do
            if NS.Pending()[at].test then table.remove(NS.Pending(), at) end
        end
        local had = #NS.Pending()
        -- alone there is nobody to roll with
        RAID, GROUPED = false, false
        SENT, SAID, PRINTED = {}, {}, {}
        Check(NS.RollGroupTest() == false and NS.RollSession() == nil and #SENT == 0 and #NS.Pending() == had
            and table.concat(PRINTED, " | "):find("a test roll with the group needs one", 1, true), "group test: not without a group")
        RAID, GROUPED = true, true
        LootLedgerDB.rollTime = 30
        PRINTED = {}
        NS.ShowHistory("settings")
        FlushTimers()
        local button = NS.ConfigPage().tests.groupRoll
        TIP = {}
        button:GetScript("OnEnter")(button)
        Check(button:GetText() == "Test roll with group" and TIP[2] == "Click to roll a test item with your group.", "group test: a button in the Testing section")
        TIP = nil
        button:Click("LeftButton")
        local s = NS.RollSession()
        local p
        for _, x in ipairs(NS.Pending()) do
            if s and x.id == s.pid then p = x end
        end
        Check(s and s.mine and s.live and not s.test and s.secs == 30 and p and p.test and p.item == 16800 and #NS.Pending() == had + 4 and pin:IsShown(),
            "group test: it starts a roll on a test item, for the normal roll time")
        Check(Sent():find("\tS\t" .. s.sid .. "\t16800\t30\t", 1, true) and SENT[#SENT]:sub(-5) == "\ttest" and Sent():find("\tT\t" .. s.sid, 1, true)
            and Said():find("TEST ROLL: ", 1, true) and Said():find("/roll 100 for", 1, true) and Said():find("30 seconds to roll.", 1, true)
            and table.concat(PRINTED, " | "):find("test roll sent to your group", 1, true), "group test: it is sent and announced to the group, as a test (" .. Said():sub(1, 120) .. ")")
        Check(pop:IsShown() and pop.by:GetText() == "Loot master: " .. me and pop.test:GetText() == "Test roll: nothing is handed out."
            and pop.nsTitle:GetText() == "Test roll", "group test: the roll window says it is a test")
        -- nothing in the window is drawn past its edge
        local function Ends(fs, at)
            local right
            for _, pt in ipairs(fs._points) do
                if pt[1] == at then right = pt end
            end
            return right ~= nil
        end
        local label = pop.buttons[1]:GetFontString()
        Check(Ends(pop.by, "RIGHT") and Ends(pop.test, "RIGHT") and Ends(pop.name, "RIGHT") and #label._points == 2 and Ends(label, "LEFT") and Ends(label, "RIGHT")
            and pop.buttons[1]:GetText() == "Main spec", "roll window: its lines end at its right edge, and a button's label at the button's")
        TIP = {}
        pop.buttons[1]:GetScript("OnEnter")(pop.buttons[1])
        local tipRoll = TIP[1] == "Main spec" and TIP[2] == "Click to roll 1-100."
        TIP = {}
        local last = pop.buttons[pop.count]
        last:GetScript("OnEnter")(last)
        Check(tipRoll and TIP[1] == "Pass" and TIP[2] == "Click to pass.", "roll window: a button's tooltip has its name and what it does")
        TIP = nil
        -- the players roll for real; nobody is made up (no FlushTimers here: it would run the roll's end)
        Sys("Bob rolls 57 (1-100)")
        Sys("Alice rolls 80 (1-100)")
        Addon("Tessa", "P", s.sid, "pass")
        local made = 0
        for _, who in ipairs(NS.ROLL_SAMPLE) do
            if s.rolls[who[1]] or s.passed[who[1]] then made = made + 1 end
        end
        Check(s.rolls["Bob Stonefist"] and s.rolls["Bob Stonefist"].n == 57 and s.rolls["Alice Dawn"] and s.rolls["Alice Dawn"].n == 80
            and s.passed["Tessa Quill"] and made == 0, "group test: the group's rolls and passes count, and no made-up player rolls")
        SAID = {}
        NS.EndRoll()
        FlushTimers()
        Check(NS.RollSession() == nil and Sent():find("\tE\t" .. s.sid, 1, true) and Said():find("TEST ROLL CLOSED: ", 1, true) and Said():find("Highest: Alice Dawn", 1, true)
            and p.rolls and p.rolls[1].name == "Alice Dawn", "group test: ending it tells the group, with the highest roll")
        -- naming the winner of a test item is nobody's business
        SAID = {}
        local runs, drops = #LootLedgerDB.runs, #run.loot
        NS.RollAward(p, "Alice Dawn", { pick = p.rolls[1].pick, roll = 80 })
        FlushTimers()
        Check(p.winner == "Alice Dawn" and #SAID == 0 and #LootLedgerDB.runs == runs and #run.loot == drops, "group test: its winner is not announced and nothing is recorded")
        -- from the item's menu, and ended by Remove test items
        local nextItem
        for _, x in ipairs(NS.Pending()) do
            if x.test and not x.winner then nextItem = nextItem or x end
        end
        local itemRow
        for _, r in ipairs(pinList.rows) do
            if r:IsShown() and r.item == nextItem then itemRow = r end
        end
        if itemRow then itemRow:Click("RightButton") end
        local menu = FindMenu()
        local has
        for _, it in ipairs(menu and menu.data or {}) do
            if it.value == "live" and it.label == "Test roll with the group" then has = true end
        end
        SENT = {}
        if has then menu.onPick("live") end
        NS.UI.CloseMenu()
        Check(has and NS.RollSession() and NS.RollSession().live and NS.RollSession().pid == nextItem.id and SENT[#SENT] and SENT[#SENT]:sub(-5) == "\ttest",
            "group test: a test item's right-click menu starts one too")
        Check(NS.RollSimulate() == false and NS.RollGroupTest() == false, "group test: not while a roll is open")
        NS.RollTestClear()
        FlushTimers()
        Check(NS.RollSession() == nil and #NS.Pending() == had, "group test: Remove test items ends it and takes the items off")
        -- /ll test roll
        SENT = {}
        SlashCmdList.LOOTLEDGER("test roll")
        Check(NS.RollSession() and NS.RollSession().live and #SENT >= 2, "group test: /ll test roll starts one")
        NS.RollTestClear()
        FlushTimers()

        -- a player's side: the loot master's test roll opens the window, marked
        SENT = {}
        Addon("Bob", "T", "77.1", "100=Main spec,99=Off spec")
        Addon("Bob", "S", "77.1", "16800", "20", boots, "test")
        local theirs = NS.RollSession()
        Check(theirs and not theirs.mine and theirs.live and not theirs.test and theirs.by == "Bob Stonefist" and pop:IsShown()
            and pop.by:GetText() == "Loot master: Bob Stonefist" and pop.test:GetText() == "Test roll: nothing is handed out."
            and pop.nsTitle:GetText() == "Test roll", "group test: a player's roll window opens for it and says it is a test")
        Addon("Bob", "E", "77.1")
        FlushTimers()
        Addon("Bob", "S", "77.2", "16800", "20", boots)
        Check(NS.RollSession() and not NS.RollSession().live and pop.by:GetText() == "Loot master: Bob Stonefist" and pop.test:GetText() == ""
            and pop.nsTitle:GetText() == "Roll", "group test: a real roll isn't marked")
        Addon("Bob", "E", "77.2")
        FlushTimers()
        Check(NS.RollSession() == nil and NS.rollError == nil, "group test: no errors (" .. tostring(NS.rollError) .. ")")

        LootLedgerDB.rollTime = wasTime
        RAID, GROUPED = wasRaid, wasGrouped
        SENT, SAID = wasSent, wasSaid
        PRINTED = {}
        NS.ShowHistory("master")
        FlushTimers()
    end)()

    -- the loot history, popped out of the pinned list
    ;(function()
        local wasSent, wasSaid = SENT, SAID
        SENT, SAID = {}, {}
        LootLedgerDB.recentFold, LootLedgerDB.recentAll, LootLedgerDB.recentView = nil, nil, nil
        NS.ShowMasterPin(true)
        FlushTimers()
        Check(pin.history and pin.history:IsShown() and pin.history:GetText() == "Loot history" and pin.compact and pin:GetWidth() < 500,
            "recent: the pinned list has a Loot history button, in its short form too (" .. tostring(pin:GetWidth()) .. ")")
        TIP = {}
        pin.history:GetScript("OnEnter")(pin.history)
        Check(TIP[1] == "Click to show loot history.", "recent: its tooltip")
        TIP = nil
        pin.history:Click("LeftButton")
        FlushTimers()
        local rw, rl = NS.RecentLoot()
        local today = NS.Night()
        local function Heads()
            local t = {}
            for _, r in ipairs(rl.data) do
                if r.head then t[#t + 1] = r.head end
            end
            return t
        end
        local function Drops()
            local n = 0
            for _, r in ipairs(rl.data) do
                if r.e then n = n + 1 end
            end
            return n
        end
        -- the line of a header (by its section) or of a date (by its key), scrolled to
        local function RowFor(what)
            for at, r in ipairs(rl.data) do
                if r.head == what or (r.date and r.date.key == what) then
                    rl:ScrollTo(at - 1)
                    return rl.rows[at - rl.offset], r
                end
            end
        end
        local function HeadOf(inst)
            for _, s in ipairs(Heads()) do
                if s.inst == inst then return s end
            end
        end
        local function Tall() return 44 + 16 + 28 + math.min(14, #rl.data) * 20 + 4 end
        local function Pick(dd, v)
            dd:Click("LeftButton")
            local m = FindMenu()
            m.onPick(v)
            NS.UI.CloseMenu()
            FlushTimers()
        end
        local function All(on)
            rw.all:SetChecked(on)
            rw.all:Click("LeftButton")
            FlushTimers()
        end
        local heads = Heads()
        local tonight, open, dates = true, 0, 0
        for _, s in ipairs(heads) do
            if not s.tonight or s.folded or s.night ~= today then tonight = false end
            open = open + #s.rows
        end
        for _, r in ipairs(rl.data) do
            if r.date then dates = dates + 1 end
        end
        local top = heads[1]
        Check(rw and rw:IsShown() and rw.nsTitle:GetText() == "Loot history" and top and rl.data[1].head == top and top.run == run and top.inst == run.inst
            and tonight and dates == 0 and Drops() == open and open >= 1 and rl.visible == math.min(14, #rl.data) and rw:GetHeight() == Tall()
            and rw:GetWidth() == 600 and not rw.empty:IsShown() and rw.grid == nil and not rw.all:GetChecked()
            and rw.view.text:GetText() == "Drops, newest first (list)", "recent: it opens as a list of today's drops under their instance (" .. #heads .. " instances, " .. open .. " drops)")
        local k = #top.rows
        Check(rl.rows[1].text:GetText() == run.inst and rl.rows[1].how:GetText():find(k .. (k == 1 and " drop" or " drops"), 1, true)
            and rl.rows[1].when:GetText() == date("%H:%M", top.last) and rl.rows[1].who:GetText() == "" and rl.rows[1].band:IsShown()
            and rl.rows[1].topline:IsShown() and not rl.rows[2].band:IsShown(), "recent: an instance's header has its name, its drops and when the last was")
        local newest = true
        for at = 2, #rl.data do
            local a, b = rl.data[at - 1], rl.data[at]
            if a.e and b.e and b.e.t > a.e.t then newest = false end
        end
        for at = 2, #heads do
            if heads[at].last > heads[at - 1].last then newest = false end
        end
        local first = rl.data[2].e
        Check(newest and first.item == 16800 and first.to == "Bob Stonefist" and rl.rows[2].who:GetText():find("Bob Stonefist", 1, true)
            and rl.rows[2].how:GetText():find("Main spec roll 50", 1, true) and rl.rows[2].text:GetText():find("Arcanist Boots", 1, true)
            and rl.rows[2].when:GetText() == date("%H:%M", first.t), "recent: newest first, with who got it, how and when")
        -- a drop by group loot is on it like any other
        Chat("Alice receives loot: " .. L(4, 16805, "Felheart Gloves") .. ".")
        Check(rl.data[1].head and #rl.data[1].head.rows == k + 1 and rl.data[2].e.item == 16805 and rl.rows[2].who:GetText():find("Alice Dawn", 1, true)
            and rl.rows[1].how:GetText():find((k + 1) .. " drops", 1, true), "recent: a drop someone looted themself is added as it happens")
        -- one the loot master still holds, then one with a winner that isn't traded
        MASTER = 0
        Chat("You receive loot: " .. shaker .. ".")
        local p6 = NS.Pending()[1]
        Check(p6 and rl.data[2].p == p6 and rl.rows[2].who:GetText():find("to hand out", 1, true) and rl.rows[2].how:GetText() == "",
            "recent: a drop still with the loot master says so")
        NS.RollAward(p6, "Tessa Quill")
        FlushTimers()
        Check(rl.rows[2].who:GetText():find("Tessa Quill", 1, true) and rl.rows[2].how:GetText():find("(not traded yet)", 1, true),
            "recent: one with a winner that hasn't been traded says that")
        TIP = {}
        rl.rows[2]:GetScript("OnEnter")(rl.rows[2])
        Check(NS.EntryTipState():IsShown() and NS.EntryTipState().lines[1][1]:find("Tessa Quill", 1, true), "recent: a line's tooltip is the drop's")
        TIP = nil
        NS.EntryTipState():Hide()
        rl.rows[2]:Click("RightButton")
        local menu = FindMenu()
        Check(menu and menu:IsShown() and #menu.data > 0, "recent: right-click has the drop's menu")
        NS.UI.CloseMenu()

        -- a header collapses its instance
        TIP = {}
        rl.rows[1]:GetScript("OnEnter")(rl.rows[1])
        Check(TIP[1] == run.inst and TIP[2] == "Click to collapse." and TIP[3] == "Shift-click to collapse all.", "recent: a header's tooltip")
        local before, mine = #rl.data, #rl.data[1].head.rows
        rl.rows[1]:Click("RightButton")
        Check(#rl.data == before and (FindMenu() == nil or not FindMenu():IsShown()), "recent: a right-click on a header does nothing")
        rl.rows[1]:Click("LeftButton")
        Check(rl.data[1].head.folded and rl.data[1].head.run == run and #rl.data == before - mine and (rl.data[2] == nil or rl.data[2].head ~= nil)
            and LootLedgerDB.recentFold[rl.data[1].head.key] == true and rw:GetHeight() == Tall() and rl.rows[1].how:GetText():find(mine .. " drops", 1, true),
            "recent: a click on a header collapses its instance to that line")
        TIP = {}
        rl.rows[1]:GetScript("OnEnter")(rl.rows[1])
        Check(TIP[2] == "Click to expand." and TIP[3] == "Shift-click to expand all.", "recent: and the tooltip says it opens again")
        TIP = nil
        rl.rows[1]:Click("LeftButton")
        Check(not rl.data[1].head.folded and #rl.data == before and rl.data[2].e ~= nil, "recent: a second click opens it")

        -- more sessions: another one tonight, a second instance of this one, one from two days ago, one from last year
        local function Copy(e, t, inst)
            local c = {}
            for key, v in pairs(e) do c[key] = v end
            c.t, c.pid = t, nil
            if inst then c.src, c.boss, c.inst = "trash", nil, inst end
            return c
        end
        local tOld, tGone = NOW - 2 * 86400, NOW - 400 * 86400
        local other = NS.NewRun({ inst = "Other Hall", kind = "party" })
        other.loot[1] = Copy(first, NOW - 2)
        other.loot[2] = Copy(first, NOW - 3)
        local old = NS.NewRun({ inst = "Old Keep", kind = "party" })
        old.loot[1] = Copy(first, tOld)
        local gone = NS.NewRun({ inst = "Gone Mine", kind = "party" })
        gone.loot[1] = Copy(first, tGone)
        local side = Copy(first, NOW - 1, "Side Cave")
        run.loot[#run.loot + 1] = side
        NS.Changed()
        FlushTimers()
        heads = Heads()
        Check(heads[1].run == run and heads[1].inst == run.inst and heads[2].inst == "Side Cave" and heads[2].run == run and #heads[2].rows == 1
            and heads[3].inst == "Other Hall" and #heads[3].rows == 2 and not heads[2].folded and not heads[3].folded
            and HeadOf("Old Keep") == nil and HeadOf("Gone Mine") == nil,
            "recent: each instance of today has its own header, the one looted in last on top; earlier days are not on it")

        -- Show all: every session, under its day, month and year
        TIP = {}
        rw.all:GetScript("OnEnter")(rw.all)
        Check(TIP[1] == "Show all" and TIP[3] == "Unticked: today's only." and rw.all.label:GetText() == "Show all", "recent: a Show all tick box")
        TIP = nil
        All(true)
        local dayKey, monthOld = "d:" .. today, NS.Night(tOld):sub(1, 7)
        local goneNight = NS.Night(tGone)
        local dayRow, dayLine = RowFor(dayKey)
        Check(LootLedgerDB.recentAll == true and dayLine and dayLine.date.open and dayLine.date.level == "day" and dayLine.date.n >= 3
            and dayRow.text:GetText() == date("%A %d %B", NOW - 6 * 3600) and dayRow.how:GetText():find(dayLine.date.n .. " sessions, " .. dayLine.date.drops .. " drops", 1, true)
            and dayRow.when:GetText() == "" and dayRow.band:IsShown() and HeadOf("Other Hall") and HeadOf("Side Cave"),
            "recent: ticked, a night with several sessions has a day line, today's open")
        local hallLine, hallDrop
        for at, r in ipairs(rl.data) do
            if r.head and r.head.inst == "Other Hall" then hallLine, hallDrop = r, rl.data[at + 1] end
        end
        Check(hallLine and hallLine.depth == 1 and hallDrop and hallDrop.e and hallDrop.depth == 1, "recent: what is under a date line is set in")
        if monthOld == today:sub(1, 7) then
            local keepRow, keepLine = RowFor("d:" .. NS.Night(tOld))
            Check(keepLine and keepLine.date.level == "day" and keepLine.date.n == 1 and not keepLine.date.open and keepLine.depth == 0
                and keepRow.text:GetText() == date("%A %d %B", tOld - 6 * 3600) and HeadOf("Old Keep") == nil,
                "recent: a single session of another day this month is under its own day line, closed")
        else
            local _, line = RowFor("m:" .. monthOld)
            Check(line and not line.date.open and HeadOf("Old Keep") == nil, "recent: a session of last month is under its month's line, closed")
        end
        local yearKey = "y:" .. goneNight:sub(1, 4)
        local yearRow, yearLine = RowFor(yearKey)
        Check(yearLine and yearLine.date.level == "year" and not yearLine.date.open and yearLine.depth == 0 and yearRow.text:GetText() == goneNight:sub(1, 4)
            and HeadOf("Gone Mine") == nil and RowFor("m:" .. goneNight:sub(1, 7)) == nil, "recent: an earlier year is one closed line")
        TIP = {}
        yearRow:GetScript("OnEnter")(yearRow)
        Check(TIP[1] == goneNight:sub(1, 4) and TIP[2] == "Click to expand." and TIP[3] == "Shift-click to expand all.", "recent: a date line's tooltip")
        TIP = nil
        yearRow:Click("LeftButton")
        local monthRow, monthLine = RowFor("m:" .. goneNight:sub(1, 7))
        Check(LootLedgerDB.recentFold[yearKey] == false and monthLine and monthLine.date.level == "month" and not monthLine.date.open and monthLine.depth == 1
            and monthRow.text:GetText() == date("%B %Y", tGone - 6 * 3600) and HeadOf("Gone Mine") == nil, "recent: a click opens the year: its months, closed")
        monthRow:Click("LeftButton")
        local nightRow, nightLine = RowFor("d:" .. goneNight)
        Check(nightLine and nightLine.date.level == "day" and nightLine.date.n == 1 and not nightLine.date.open and nightLine.depth == 2 and HeadOf("Gone Mine") == nil,
            "recent: and the month: its nights, closed")
        nightRow:Click("LeftButton")
        local mineHead = HeadOf("Gone Mine")
        local mineRow, mineLine = RowFor(mineHead)
        Check(mineHead and mineHead.folded and mineLine.depth == 3 and mineRow.when:GetText() == date("%d %b", tGone), "recent: and the night: its session, collapsed")
        mineRow:Click("LeftButton")
        mineHead = HeadOf("Gone Mine")
        local under
        for at, r in ipairs(rl.data) do
            if r.head == mineHead then under = rl.data[at + 1] end
        end
        Check(mineHead and not mineHead.folded and under and under.e and under.e.t == tGone and under.depth == 3, "recent: and the session: its drops")
        dayRow = RowFor(dayKey)
        dayRow:Click("LeftButton")
        Check(LootLedgerDB.recentFold[dayKey] == true and HeadOf("Other Hall") == nil and HeadOf(run.inst) == nil and select(2, RowFor(dayKey)).date.open == false,
            "recent: closing today's line hides its sessions")
        local wasShift = IsShiftKeyDown
        IsShiftKeyDown = function() return true end
        RowFor(dayKey):Click("LeftButton")
        local allOpen = true
        for _, r in ipairs(rl.data) do
            if r.date and not r.date.open then allOpen = false end
        end
        Check(allOpen and HeadOf("Other Hall") and HeadOf("Gone Mine") and HeadOf("Old Keep"), "recent: shift-click on a date line opens all of them")
        RowFor(dayKey):Click("LeftButton")
        local shutDates, lines = true, 0
        for _, r in ipairs(rl.data) do
            if r.date then
                lines = lines + 1
                if r.date.open or r.depth ~= 0 then shutDates = false end
            end
        end
        Check(shutDates and lines >= 2 and Drops() == 0 and HeadOf("Other Hall") == nil, "recent: and again closes all of them")
        RowFor(dayKey):Click("LeftButton")
        -- every session's header at once
        rl:ScrollTo(0)
        local someHead = RowFor(HeadOf("Other Hall"))
        someHead:Click("LeftButton")
        heads = Heads()
        local shut = true
        for _, s in ipairs(heads) do
            if not s.folded then shut = false end
        end
        Check(shut and #heads >= 5 and Drops() == 0 and rw:GetHeight() == Tall(), "recent: shift-click on a header collapses every session (" .. #heads .. ")")
        RowFor(HeadOf("Other Hall")):Click("LeftButton")
        heads = Heads()
        local wide, sum = true, 0
        for _, s in ipairs(heads) do
            if s.folded then wide = false end
            sum = sum + #s.rows
        end
        Check(wide and Drops() == sum, "recent: and again opens every one")
        IsShiftKeyDown = wasShift
        LootLedgerDB.recentFold = nil
        All(false)
        rl:ScrollTo(0)
        Check(LootLedgerDB.recentAll == nil and HeadOf("Old Keep") == nil and HeadOf("Gone Mine") == nil and Heads()[1].run == run and RowFor(dayKey) == nil,
            "recent: unticked, it is today's only again")

        -- the grid
        TIP = {}
        rw.view:GetScript("OnEnter")(rw.view)
        Check(TIP[1] == "View", "recent: a View dropdown")
        TIP = nil
        Pick(rw.view, "grid")
        heads = Heads()
        local runLines = 0
        for _, s in ipairs(heads) do
            if s.run == run then runLines = runLines + 1 end
        end
        Check(LootLedgerDB.recentView == "grid" and rw:GetWidth() == 796 and rl:GetWidth() == 760 and rw.grid and rw.grid:IsShown() and rw.grid.run == run
            and Drops() == 0 and #heads == 2 and runLines == 1 and heads[1].run == run and heads[2].run == other and rl.selected and rl.selected.head == heads[1]
            and rl.visible == 2 and rw:GetHeight() == 44 + 16 + 28 + 2 * 20 + 4 + 22 + rw.grid:GetHeight() and rw.grid:GetWidth() == 760
            and rw.view.text:GetText() == "Players by boss (grid)",
            "recent: as a grid it has a line per session and the newest one's grid under them (" .. tostring(rw:GetWidth()) .. " x " .. tostring(rw:GetHeight()) .. ")")
        local bobLine
        for _, prow in ipairs(rw.grid.rows) do
            if prow:IsShown() and prow.who.name == "Bob Stonefist" then bobLine = prow end
        end
        Check(rw.grid.rowCount == 6 and bobLine ~= nil and #rw.grid.people >= 2, "recent: a small group gets the short grid, with its players")
        TIP = {}
        rl.rows[2]:GetScript("OnEnter")(rl.rows[2])
        Check(TIP[1] == "Other Hall" and TIP[2] == "Click to show in the grid." and TIP[3] == nil, "recent: a session line's tooltip over the grid")
        TIP = nil
        local small = rw.grid
        for at = 1, 9 do other.roster["Extra Player" .. at] = "MAGE" end
        rl.rows[2]:Click("LeftButton")
        Check(rw.grid ~= small and rw.grid.run == other and rw.grid.rowCount == 12 and rw.grid:IsShown() and not small:IsShown() and rl.selected.head.run == other
            and #rw.grid.people == 10 and rw:GetHeight() == 44 + 16 + 28 + 2 * 20 + 4 + 22 + rw.grid:GetHeight(),
            "recent: a click on a line shows that session; a big group gets the tall grid")
        Chat("Alice receives loot: " .. L(4, 16806, "Felheart Belt") .. ".")
        Check(rw.grid.run == other and Heads()[1].run == run, "recent: the session picked stays when another one gets a drop")
        All(true)
        Check(RowFor(yearKey) ~= nil and rw.grid.run == other and Drops() == 0 and rl.visible <= 4, "recent: Show all has the date lines over the grid too, four lines at most")
        All(false)
        rl:ScrollTo(0)
        Pick(rw.view, "list")
        Check(LootLedgerDB.recentView == "list" and rw:GetWidth() == 600 and rl:GetWidth() == 564 and rw.grid == nil and not small:IsShown() and Drops() >= 3
            and rl.selected == nil and rw:GetHeight() == Tall(), "recent: and back to the list")
        NS.DeleteRun(other)
        NS.DeleteRun(old)
        NS.DeleteRun(gone)
        for at = #run.loot, 1, -1 do
            if run.loot[at] == side then table.remove(run.loot, at) end
        end
        LootLedgerDB.recentFold = nil
        NS.Changed()
        FlushTimers()
        rl:ScrollTo(0)
        Check(Heads()[1].run == run and not Heads()[1].folded and HeadOf("Other Hall") == nil and HeadOf("Side Cave") == nil, "recent: the made-up sessions are gone again")

        -- the quality shown: the Loot tab's setting, from here too
        local wasMin, shownAt2 = LootLedgerDB.minQuality, Drops()
        Chat("Bob receives loot: " .. L(2, 4290, "Dust Bowl") .. ".")
        local withGreen = Drops()
        TIP = {}
        rw.quality:GetScript("OnEnter")(rw.quality)
        Check(rw.quality:IsShown() and TIP[1] == "Lowest item quality shown" and TIP[2] == "The same setting as on the Loot tab.", "recent: a quality dropdown in its title bar")
        TIP = nil
        Pick(rw.quality, 4)
        local epics, bare = 0, false
        for at, r in ipairs(rl.data) do
            if r.e and (r.e.q or 0) >= 4 then epics = epics + 1 end
            -- a header with nothing under it would be an instance with no epics
            if r.head and not r.head.folded and not (rl.data[at + 1] and rl.data[at + 1].e) then bare = true end
        end
        Check(LootLedgerDB.minQuality == 4 and Drops() < withGreen and epics == Drops() and epics >= 1 and not bare and rl.data[2].e.item ~= 4290,
            "recent: picking Epic hides the rest, and it is the Loot tab's setting (" .. Drops() .. " of " .. withGreen .. ")")
        Pick(rw.quality, wasMin)
        Check(LootLedgerDB.minQuality == wasMin and Drops() == (wasMin <= 2 and withGreen or shownAt2) and rw.quality.text:GetText():find(NS.QUALITY[wasMin], 1, true),
            "recent: and back")
        -- closing
        pin.history:Click("LeftButton")
        Check(not rw:IsShown(), "recent: the button closes it again")
        pin.history:Click("LeftButton")
        NS.ShowMasterPin(false)
        Check(not rw:IsShown(), "recent: it closes with the pinned list")
        SlashCmdList.LOOTLEDGER("loot")
        FlushTimers()
        Check(rw:IsShown() and Drops() >= 3 and Heads()[1].run == run, "recent: /ll loot opens it without the pinned list")
        rw:Hide()
        -- the night after
        local wasNow = NOW
        Wait(86400)
        SlashCmdList.LOOTLEDGER("loot")
        FlushTimers()
        local mineNow
        for _, s in ipairs(rw.secs) do
            if s.run == run then mineNow = s end
        end
        Check(rw:IsShown() and mineNow == nil and (#rl.data > 0 or (rw.empty:IsShown() and rw.empty:GetText() == "Nothing looted today." and rl.visible == 1)),
            "recent: the night after it starts empty (" .. #rl.data .. " lines)")
        All(true)
        mineNow = nil
        for _, s in ipairs(rw.secs) do
            if s.run == run and s.inst == run.inst then mineNow = s end
        end
        Check(mineNow and not mineNow.tonight and mineNow.folded and not rw.empty:IsShown() and #rl.data >= 1, "recent: and Show all still has the session, collapsed")
        All(false)
        rw:Hide()
        Wait(wasNow - NOW)
        Check(NS.rollError == nil, "recent: no errors (" .. tostring(NS.rollError) .. ")")

        for at = #NS.Pending(), 1, -1 do
            if NS.Pending()[at] == p6 then table.remove(NS.Pending(), at) end
        end
        LootLedgerDB.recentFold, LootLedgerDB.recentAll, LootLedgerDB.recentView = nil, nil, nil
        MASTER = 1
        SENT, SAID = wasSent, wasSaid
        PRINTED = {}
        FlushTimers()
    end)()

    Enter(nil)
    NS.DeleteRun(run)
    UNITS.NPC = nil
    -- the Settings tab's Testing section has every test button
    do
        local tests = NS.ConfigPage().tests
        local keys = {}
        for key in pairs(tests) do keys[#keys + 1] = key end
        table.sort(keys)
        Check(table.concat(keys, ",") == "groupRoll,items,itemsClear,sample,sampleClear,setup,simulate" and NS.ConfigPage().simulate == tests.simulate
            and tests.items:GetText() == "Add test items" and tests.setup:GetText() == "Show master loot setup", "testing: the test buttons are one section of the settings")
        TIP = {}
        tests.simulate:GetScript("OnEnter")(tests.simulate)
        Check(#TIP == 2 and TIP[2] == "Click to roll a test item with made-up players.", "testing: each says what a click does")
        TIP = nil
        local before = #NS.Pending()
        tests.items:Click("LeftButton")
        FlushTimers()
        Check(#NS.Pending() == before + 4 and NS.TabShown("master"), "testing: Add test items puts them on the Loot master list")
        tests.itemsClear:Click("LeftButton")
        FlushTimers()
        local left = 0
        for _, p in ipairs(NS.Pending()) do
            if p.test then left = left + 1 end
        end
        Check(left == 0, "testing: and Remove test items takes them off")
        local runsBefore = #db.runs
        tests.sample:Click("LeftButton")
        FlushTimers()
        Check(#db.runs == runsBefore + 1 and db.runs[#db.runs].test, "testing: a sample run")
        tests.sampleClear:Click("LeftButton")
        FlushTimers()
        Check(#db.runs == runsBefore, "testing: and gone again")
    end

    -- becoming the master looter opens the setup window
    do
        local wasThreshold, wasSet, wasCombat = GetLootThreshold, SetLootThreshold, InCombatLockdown
        local THRESHOLD, COMBAT = 2, false
        GetLootThreshold = function() return THRESHOLD end
        SetLootThreshold = function(q) THRESHOLD = q end
        InCombatLockdown = function() return COMBAT end
        local ag = NS.ActiveGroup()
        local wasDe, wasBank, wasQuality = ag.de, ag.bank, db.minQuality
        MASTER = nil
        FireEvent("PARTY_LOOT_METHOD_CHANGED")
        if NS.MasterSetup() then NS.MasterSetup():Hide() end
        Check(not NS.IAmLootMaster() and not (NS.MasterSetup() and NS.MasterSetup():IsShown()), "setup: nothing while someone else is the master looter")
        MASTER = 0
        FireEvent("PARTY_LOOT_METHOD_CHANGED")
        local st = NS.MasterSetup()
        Check(st and st:IsShown() and LootLedgerSetup == st and st.intro:GetText():find("You are the master looter", 1, true)
            and db.masterAsk == true, "setup: becoming the master looter opens it")
        Check(st.group.text:GetText() == (ag.pickup and "No group (pick-up run)" or ag.name) and st.threshold.text:GetText():find("Uncommon", 1, true)
            and st.time.text:GetText() == "20 seconds" and not st.thresholdNote:IsShown(), "setup: it shows the group tag, the threshold and the roll time")
        st.count:Click("LeftButton")
        Check(st.count.text:GetText() == "5 seconds" and #FindMenu().data == 4 and FindMenu().data[1].label == "Off", "setup: where the chat countdown starts, or off")
        FindMenu().onPick(10)
        Check(db.rollCountdown == 10 and st.count.text:GetText() == "10 seconds" and select(1, NS.MasterState()).count.text:GetText() == "10 seconds",
            "setup: picked, and the Loot master tab's own dropdown shows the same")
        db.rollCountdown = 5
        st.threshold:Click("LeftButton")
        Check(#FindMenu().data == 3, "setup: the threshold is uncommon, rare or epic")
        FindMenu().onPick(4)
        FireEvent("PARTY_LOOT_METHOD_CHANGED")
        Check(THRESHOLD == 4 and st.threshold.text:GetText():find("Epic", 1, true), "setup: the leader sets the game's loot threshold from it")
        st.de:Click("LeftButton")
        FindMenu().onPick("Bob Stonefist")
        FlushTimers()
        st.bank:Click("LeftButton")
        FindMenu().onPick("Alice Dawn")
        FlushTimers()
        Check(NS.ActiveGroup().de == "Bob Stonefist" and NS.ActiveGroup().bank == "Alice Dawn" and st.de.text:GetText():find("Bob Stonefist|r", 1, true),
            "setup: the disenchanter and the trash holder are set in it")
        Check(st.quality == nil and db.minQuality == wasQuality, "setup: the quality shown is not asked for; that is the loot history's")
        if #NS.Groups() > 0 then
            local g1 = NS.Groups()[1]
            local wasRun = NS.GroupRun()
            st.group:Click("LeftButton")
            Check(FindMenu().data[1].label == "No group (pick-up run)" and #FindMenu().data == #NS.Groups() + 1, "setup: the tag is none or one of the raid groups")
            NS.EndGroupRun()
            FindMenu().onPick(g1.id)
            FlushTimers()
            Check(NS.GroupRun() == nil and st.group.text:GetText() == g1.name, "setup: a tag picked waits for Done")
            -- in a function of its own: the main chunk is at its limit of locals
            ;(function()
                st.de:Click("LeftButton")
                local who = FindMenu().data[2] and FindMenu().data[2].value
                local g1De = g1.de
                FindMenu().onPick(who)
                FlushTimers()
                Check(who and g1.de == who and st.de.text:GetText():find(who, 1, true), "setup: the disenchanter asked for is the tagged group's")
                NS.SetRole("de", g1De, nil, g1)
            end)()
            TIP = {}
            st.done:GetScript("OnEnter")(st.done)
            Check(table.concat(TIP, "|") == "Click to start the session.", "setup: Done says what it does")
            TIP = nil
            st.done:Click("LeftButton")
            Check(NS.GroupRun() == g1 and not st:IsShown(), "setup: Done starts the session for the tagged group and closes the window")
            NS.ShowMasterSetup()
            Check(st:IsShown() and st.group.text:GetText() == g1.name, "setup: opened again, the tag is the group being recorded for")
            st.group:Click("LeftButton")
            FindMenu().onPick(NS.PICKUP)
            FlushTimers()
            Check(NS.GroupRun() == g1 and st.group.text:GetText() == "No group (pick-up run)", "setup: no group waits for Done too")
            st.done:Click("LeftButton")
            Check(NS.GroupRun() == nil, "setup: Done with no group makes it a pick-up run")
            NS.ShowMasterSetup()
            st.group:Click("LeftButton")
            FindMenu().onPick(g1.id)
            FlushTimers()
            st:Hide()
            NS.ShowMasterSetup()
            Check(NS.GroupRun() == nil and st.group.text:GetText() == "No group (pick-up run)", "setup: closed without Done, the tag picked is dropped")
            if wasRun then NS.StartGroupRun(wasRun.id) end
            st:Hide()
            NS.ShowMasterSetup()
        end
        st.done:Click("LeftButton")
        Check(not st:IsShown(), "setup: Done closes it")
        -- not the leader: the game's threshold is not ours to set
        local wasLead = UnitIsGroupLeader
        function UnitIsGroupLeader() return false end
        NS.ConfigPage().tests.setup:Click("LeftButton")
        Check(st:IsShown() and st.thresholdNote:IsShown() and st.threshold.on ~= true, "setup: the test button opens it; the threshold is the leader's")
        THRESHOLD = 2
        st.threshold:GetScript("OnClick")(st.threshold)
        FindMenu().onPick(3)
        Check(THRESHOLD == 2, "setup: someone who isn't the leader changes nothing in the game")
        UnitIsGroupLeader = wasLead
        st:Hide()
        -- in combat it waits
        MASTER = nil
        FireEvent("PARTY_LOOT_METHOD_CHANGED")
        COMBAT = true
        MASTER = 0
        FireEvent("PARTY_LOOT_METHOD_CHANGED")
        Check(not st:IsShown(), "setup: not in the middle of a fight")
        COMBAT = false
        FireEvent("PLAYER_REGEN_ENABLED")
        Check(st:IsShown(), "setup: but right after it")
        st.intro:SetText("")
        MASTER = nil
        FireEvent("PARTY_LOOT_METHOD_CHANGED")
        Check(st.intro:GetText():find("Test:", 1, true), "setup: open while not the master looter, it says it is a test")
        st:Hide()
        -- switched off
        db.masterAsk = false
        MASTER = 0
        FireEvent("PARTY_LOOT_METHOD_CHANGED")
        Check(db.masterAsk == false and not st:IsShown(), "setup: unticked, it stays away")
        db.masterAsk = true
        MASTER = nil
        FireEvent("PARTY_LOOT_METHOD_CHANGED")
        NS.SetRole("de", wasDe, nil, NS.ActiveGroup())
        NS.SetRole("bank", wasBank, nil, NS.ActiveGroup())
        db.minQuality = wasQuality
        GetLootThreshold, SetLootThreshold, InCombatLockdown = wasThreshold, wasSet, wasCombat
        FlushTimers()
    end
    RAID, GROUPED, GetLootMethod = wasRaid, wasGrouped, wasMethod
    UnitIsUnit, C_ChatInfo, SendChatMessage, RandomRoll, InitiateTrade, GetTradePlayerItemLink = nil, nil, nil, nil, nil, nil
    GetMasterLootCandidate, GiveMasterLoot, C_Container, C_TooltipInfo = nil, nil, nil, nil
    GetItemInfoInstant, UnitIsVisible = wasInstant, wasVisible
    GetInventoryItemLink, CanInspect, NotifyInspect, ClearInspectPlayer = nil, nil, nil, nil
    FireEvent("GROUP_ROSTER_UPDATE")
    FlushTimers()
    LootLedgerFrame:Hide()
end

---------------------------------------------------------
--  Arranging the raid by the layout
---------------------------------------------------------
do
    local keepUnits, wasRaid, wasGrouped = {}, RAID, GROUPED
    for k, v in pairs(UNITS) do keepUnits[k] = v end
    local SUB, ROLE, CALLS, REFUSE = {}, {}, {}, false
    -- twelve in the raid: raidN is the game's Nth member
    local people = { { "Tester", "Mock", "HUNTER" } }
    for i = 2, 12 do people[i] = { "P" .. i, "Raider", i <= 4 and "WARRIOR" or (i <= 8 and "PRIEST" or "MAGE") } end
    for k in pairs(UNITS) do UNITS[k] = nil end
    UNITS.player = people[1]
    for i, who in ipairs(people) do
        UNITS["raid" .. i] = who
        SUB[i] = math.ceil(i / 5) -- as they joined: 5, 5, 2
    end
    function GetRaidRosterInfo(i)
        local u = UNITS["raid" .. i]
        if u then return u[1] .. "-" .. u[2], 0, SUB[i] end
    end
    local function InParty(n)
        local c = 0
        for i in ipairs(people) do
            if SUB[i] == n then c = c + 1 end
        end
        return c
    end
    function SetRaidSubgroup(i, to)
        CALLS[#CALLS + 1] = "set " .. i .. ">" .. to
        if not REFUSE and InParty(to) < 5 then SUB[i] = to end
    end
    function SwapRaidSubgroup(a, b)
        CALLS[#CALLS + 1] = "swap " .. a .. "<>" .. b
        if not REFUSE then SUB[a], SUB[b] = SUB[b], SUB[a] end
    end
    function UnitGroupRolesAssigned(unit) return ROLE[unit] or "NONE" end
    function UnitSetRole(unit, role)
        CALLS[#CALLS + 1] = "role " .. unit .. "=" .. role
        if not REFUSE then ROLE[unit] = role end
    end
    RAID, GROUPED = true, true

    local ag = NS.NewGroup("Arrangers")
    NS.SetGroupSize(ag, 15)
    for i, who in ipairs(people) do NS.AddMember(ag, who[1] .. " " .. who[2], who[3]) end
    NS.AddMember(ag, "Not Here", "ROGUE")
    local function N(i) return people[i][1] .. " " .. people[i][2] end
    -- the layout: party 1 = raiders 12, 11, 2, 3 and me; party 2 = 6, 7; party 3 = 4, 5 and one who isn't here.
    -- 8, 9 and 10 are on the bench.
    NS.PlaceMember(ag, N(12), 1)
    NS.PlaceMember(ag, N(11), 2)
    NS.PlaceMember(ag, N(2), 3)
    NS.PlaceMember(ag, N(3), 4)
    NS.PlaceMember(ag, N(1), 5)
    NS.PlaceMember(ag, N(6), 6)
    NS.PlaceMember(ag, N(7), 7)
    NS.PlaceMember(ag, N(4), 11)
    NS.PlaceMember(ag, N(5), 12)
    NS.PlaceMember(ag, "Not Here", 13)
    NS.SetSpec(ag, N(2), "protection")
    NS.SetSpec(ag, N(3), "fury")
    NS.SetSpec(ag, N(6), "holy")
    NS.SetSpec(ag, N(9), "frost") -- on the bench: still gets the role
    ROLE.raid3 = "DAMAGER"        -- already right
    PRINTED = {}
    Check(NS.ArrangeRaid(ag) == true and NS.Arranging(), "arrange: it starts")
    Check(NS.ArrangeRaid(ag) == false and table.concat(PRINTED, " | "):find("still arranging", 1, true), "arrange: not twice at once")
    FlushTimers()
    local function Party(i) return SUB[i] end
    Check(not NS.Arranging() and Party(12) == 1 and Party(11) == 1 and Party(2) == 1 and Party(3) == 1 and Party(1) == 1
        and Party(6) == 2 and Party(7) == 2 and Party(4) == 3 and Party(5) == 3,
        "arrange: everyone of the layout who is here is in their party (" .. table.concat(CALLS, ", ") .. ")")
    Check(InParty(1) == 5 and InParty(2) <= 5 and InParty(3) <= 5 and InParty(1) + InParty(2) + InParty(3) == 12, "arrange: nobody is lost and no party is over five")
    local moves, roles = 0, 0
    for _, c in ipairs(CALLS) do
        if c:find("^role") then roles = roles + 1 else moves = moves + 1 end
    end
    Check(moves <= 4 and CALLS[1] == "swap 12<>4", "arrange: by swaps where the party is full, the fewest it takes (" .. moves .. ")")
    Check(ROLE.raid2 == "TANK" and ROLE.raid3 == "DAMAGER" and ROLE.raid6 == "HEALER" and ROLE.raid9 == "DAMAGER" and ROLE.raid1 == nil and roles == 3,
        "arrange: each player's role in the game is their main one here; one already right isn't asked again")
    local said = table.concat(PRINTED, " | ")
    Check(said:find("Arrangers: 4 moved to their party, 3 roles set.", 1, true) and said:find("1 of the layout isn't here.", 1, true),
        "arrange: it says what it did (" .. said .. ")")
    -- again: nothing to do
    CALLS, PRINTED = {}, {}
    NS.ArrangeRaid(ag)
    FlushTimers()
    Check(#CALLS == 0 and table.concat(PRINTED, " | "):find("everyone is where the layout has them", 1, true), "arrange: a second click does nothing")
    -- the game not taking it
    NS.PlaceMember(ag, N(8), 8)
    NS.SetSpec(ag, N(8), "discipline")
    SUB[8] = 3
    REFUSE = true
    CALLS, PRINTED = {}, {}
    NS.ArrangeRaid(ag)
    FlushTimers()
    said = table.concat(PRINTED, " | ")
    Check(not NS.Arranging() and #CALLS == 5 and SUB[8] == 3 and said:find("didn't take the move of " .. N(8), 1, true)
        and said:find("didn't take 1 of the roles", 1, true), "arrange: a move the game doesn't take is given up on and said (" .. said .. ")")
    REFUSE = false
    -- not the leader
    local wasLeader = UnitIsGroupLeader
    function UnitIsGroupLeader() return false end
    CALLS, PRINTED = {}, {}
    Check(NS.ArrangeRaid(ag) == false and #CALLS == 0 and table.concat(PRINTED, " | "):find("leader or an assistant", 1, true), "arrange: only for the leader or an assistant")
    UnitIsGroupLeader = wasLeader
    -- a game without the calls
    local keepSet = SetRaidSubgroup
    SetRaidSubgroup = nil
    CALLS, PRINTED = {}, {}
    NS.ArrangeRaid(ag)
    FlushTimers()
    Check(SUB[8] == 3 and ROLE.raid8 == "HEALER" and table.concat(PRINTED, " | "):find("no call for moving raid members", 1, true),
        "arrange: without the game's call for moving, it says so and still sets roles")
    SetRaidSubgroup = keepSet
    -- a party: roles only
    RAID = false
    for i = 1, 4 do UNITS["party" .. i] = people[i + 1] end
    ROLE.party1 = nil
    CALLS, PRINTED = {}, {}
    NS.ArrangeRaid(ag)
    FlushTimers()
    Check(#CALLS == 2 and CALLS[1] == "role party1=TANK" and CALLS[2] == "role party2=DAMAGER" and ROLE.party1 == "TANK", "arrange: in a party it sets the roles (" .. table.concat(CALLS, ", ") .. ")")
    -- the button
    NS.ShowMembers(ag)
    FlushTimers()
    local _, _, _, _, _, parts = NS.MembersState()
    Check(parts.arrange and parts.arrange:IsVisible() and parts.arrange:GetText() == "Arrange raid", "arrange: the button is on the group's page")
    TIP = {}
    parts.arrange:GetScript("OnEnter")(parts.arrange)
    Check(TIP[1] == "Arrange raid" and table.concat(TIP, " "):find("place inside a party can't be set", 1, true), "arrange: its tooltip says what it can't do")
    TIP = nil
    RAID = true
    SUB[8] = 3
    CALLS = {}
    parts.arrange:Click("LeftButton")
    FlushTimers()
    Check(SUB[8] == 2, "arrange: a click arranges the group shown")
    NS.SetGroupKind(ag, "dungeon")
    FlushTimers()
    NS.RefreshMembers()
    Check(parts.arrange:GetText() == "Set roles", "arrange: for a dungeon group the button sets roles")

    NS.DeleteGroup(ag.id)
    for k in pairs(UNITS) do UNITS[k] = nil end
    for k, v in pairs(keepUnits) do UNITS[k] = v end
    RAID, GROUPED = wasRaid, wasGrouped
    GetRaidRosterInfo, SetRaidSubgroup, SwapRaidSubgroup, UnitGroupRolesAssigned, UnitSetRole = nil, nil, nil, nil, nil
    FireEvent("GROUP_ROSTER_UPDATE")
    FlushTimers()
    LootLedgerFrame:Hide()
end

---------------------------------------------------------
--  Bosses the game has no encounter for
---------------------------------------------------------
do
    NS.ENCOUNTERS = REAL_ENCOUNTERS
    local keep = ForeverDungeonJournal_NS
    local Q = "0.5 Quest Event"
    ForeverDungeonJournal_NS = {
        DB = {
            ["Lower Blackrock Spire"] = { bosses = {
                { name = "Highlord Omokk", npcID = 9196 }, { name = "Shadow Hunter Vosh'gajin", npcID = 9236 },
                { name = "War Master Voone", npcID = 9237 }, { name = "Mother Smolderweb", npcID = 10596 },
                { name = "Urok Doomhowl", npcID = 10584 }, { name = "Quartermaster Zigris", npcID = 9736 },
                { name = "Mor Grayhoof", npcID = 16080, rare = true, rareLabel = Q, loot = { { 71004, "Mor Thing", "Staff", 3 } } },
                { name = "Halycon", npcID = 10220 }, { name = "Gizrul the Slavener", npcID = 10268 },
                { name = "Overlord Wyrmthalak", npcID = 9568 },
                { name = "Spirestone Butcher", npcID = 9219, rare = true, loot = { { 71009, "Butcher Thing", "Axe", 3 } } },
            } },
            ["Upper Blackrock Spire"] = { bosses = {
                { name = "Pyroguard Emberseer", npcID = 9816 },
                { name = "Warchief Rend Blackhand", npcID = 10429, loot = { { 71001, "Rend Thing", "Axe", 4 } } },
                { name = "Gyth", npcID = 10339, loot = { { 71002, "Gyth Thing", "Chest", 4 } } },
                { name = "The Beast", npcID = 10430 }, { name = "General Drakkisath", npcID = 10363 },
                { name = "Lord Valthalak", npcID = 16042, rare = true, rareLabel = Q },
            } },
            ["Stratholme: Living"] = { bosses = {
                { name = "Timmy the Cruel", npcID = 10808 },
                { name = "Jarien and Sothos", npcID = 16101, pairNpcID = 16102, rare = true, rareLabel = Q, loot = { { 71005, "Twin Thing", "Sword", 3 } } },
            } },
            ["Zul'Farrak"] = { bosses = {
                { name = "Chief Ukorz Sandscalp", npcID = 7267, loot = { { 71010, "Ukorz Thing", "Axe", 3 } } },
                { name = "Ruuzlu", npcID = 7797, loot = { { 71006, "Ruuzlu Thing", "Axe", 3 } } },
            } },
            ["Blackrock Depths"] = { bosses = {
                { name = "Gorosh the Dervish", npcID = 9027, fightGroup = "Ring of Law", loot = { { 71007, "Gorosh Thing", "Axe", 3 } } },
                { name = "Theldren", npcID = 16059, rare = true, rareLabel = Q },
            } },
            ["Sunken Temple"] = { bosses = {
                { name = "Altar Bosses" },
                { name = "Gasher", npcID = 5713, childOf = "Altar Bosses", loot = { { 71008, "Gasher Thing", "Axe", 3 } } },
                { name = "Hukku", npcID = 5715, childOf = "Altar Bosses" },
            } },
        },
        RUNLOG_ENCOUNTERS = { [267] = { "Lower Blackrock Spire", "Highlord Omokk" },
            [3063] = { "Upper Blackrock Spire", "Warchief Rend Blackhand", also = { "Gyth" } } },
    }
    local function Names(run)
        local t = {}
        for i, col in ipairs((NS.Columns(run))) do t[i] = (col.trash and "Trash" or col.name) .. (col.missing and "-" or "") end
        return table.concat(t, ", ")
    end
    local function Got(link, guid)
        if guid then Window({ { link = link, q = 3, guid = guid } }) end
        Chat("Bob-Stonefist receives loot: " .. link .. ".")
        local r = NS.CurrentRun()
        return r.loot[#r.loot]
    end

    -- which is which
    Check(NS.LoneBoss(16080) == "Mor Grayhoof" and select(2, NS.LoneBoss(16080)) == true and NS.LoneBoss(16102) == "Jarien and Sothos"
        and NS.LoneBoss(9219) == "Spirestone Butcher" and NS.LoneBoss(5715) == "Altar Bosses", "lone: a Journal boss with no encounter of the game's is a kill by its creature")
    Check(NS.LoneBoss(10339) == nil and NS.LoneBoss(7797) == nil and NS.LoneBoss(9027) == nil and NS.LoneBoss(10429) == nil
        and NS.LoneBoss(16042) == nil and NS.LoneBoss(9196) == nil and NS.LoneBoss(634) == nil,
        "lone: not one that is part of another's fight, one the game has an encounter for, or a creature the Journal doesn't list")
    Check(NS.BossLabel("Blackrock Spire", "Mor Grayhoof") == Q and NS.BossLabel("Blackrock Spire", "Spirestone Butcher") == nil
        and NS.BossLabel("Blackrock Spire", "Nobody") == nil, "lone: the Journal's own word for a quest boss")
    local ev = NS.EventBosses("Blackrock Spire")
    Check(#ev == 1 and ev[1].name == "Mor Grayhoof" and #NS.EventBosses("Stratholme") == 1 and NS.EventBosses("Blackrock Depths")[1].name == "Theldren"
        and #NS.EventBosses("Zul'Farrak") == 0 and #NS.EventBosses("Sunken Temple") == 0,
        "lone: an instance's quest bosses are the labelled ones the game has no encounter for (Valthalak has one)")

    -- Gyth is part of Rend's fight
    Wait(86400)
    Enter({ name = "Blackrock Spire", kind = "party", map = 229 })
    local r = NS.CurrentRun()
    Check(r and #r.bosses == 0 and #r.loot == 0, "part: a new session")
    local rend, gyth = G(229, 5, 10429, 1), G(229, 5, 10339, 2)
    Check(NS.PartOfBoss(r, 10339) == nil, "part: before the boss is killed there is nothing to be part of")
    FireEvent("UNIT_DIED", gyth) -- seen, but outside the encounter: no kill of its own
    Check(#r.bosses == 0, "part: Gyth's death alone is no kill")
    Kill(3063, "Warchief Rend Blackhand", rend)
    Check(#r.bosses == 1 and NS.PartOfBoss(r, 10339) == 1 and NS.PartOfBoss(r, nil, "Gyth") == 1 and NS.PartOfBoss(r, 10429) == nil
        and NS.PartOfBoss(r, 16080) == nil, "part: Gyth is part of Warchief Rend Blackhand's fight, by the Journal's own table")
    local e = Got(L(4, 71002, "Gyth Thing"), gyth)
    Check(e and e.item == 71002 and e.src == "boss" and e.boss == 1, "part: a drop from Gyth's corpse is under Rend")
    Wait(600)
    local e2 = Got(L(4, 71002, "Gyth Thing"))
    local kind, index = NS.LookUp(r, 71002)
    Check(kind == "boss" and index == 1 and e2 and e2 ~= e and e2.src == "boss" and e2.boss == 1, "part: and so is one never seen on a corpse, by Gyth's loot list")
    Check(not Names(r):find("Gyth", 1, true) and Names(r):find("Warchief Rend Blackhand, ", 1, true), "part: Gyth has no column of its own")

    -- a boss summoned for a quest: listed with the instance's, killed or not
    Check(Names(r) == "Pyroguard Emberseer-, Warchief Rend Blackhand, The Beast-, General Drakkisath-, Lord Valthalak-, Trash",
        "quest: with only the upper part run, the lower part's quest boss isn't listed as skipped (" .. Names(r) .. ")")
    Kill(267, "Highlord Omokk", G(229, 5, 9196, 3))
    Check(Names(r) == "Highlord Omokk, Shadow Hunter Vosh'gajin-, War Master Voone-, Mother Smolderweb-, Urok Doomhowl-, Quartermaster Zigris-, "
        .. "Halycon-, Gizrul the Slavener-, Overlord Wyrmthalak-, Mor Grayhoof-, Pyroguard Emberseer-, Warchief Rend Blackhand, The Beast-, "
        .. "General Drakkisath-, Lord Valthalak-, Trash", "quest: Mor Grayhoof is listed after the lower part's bosses, not killed (" .. Names(r) .. ")")
    do
        NS.ShowHistory("loot")
        local _, _, _, _, grid = NS.HistoryState()
        grid:SetRun(r)
        local colMor
        for _, col in ipairs(grid.cols) do
            if col.name == "Mor Grayhoof" then colMor = col end
        end
        Check(colMor and colMor.missing and colMor.rare, "quest: its column is there, marked as the Journal marks it")
        TIP = {}
        local head = grid.heads[1]
        local was = head.col
        head.col = colMor
        head:GetScript("OnEnter")(head)
        Check(TIP[1] == "Mor Grayhoof" and TIP[2] == Q and TIP[3] == "Not killed", "quest: the tooltip says what it is, in the Journal's words (" .. table.concat(TIP, " | ") .. ")")
        head.col = was
        TIP = nil
        LootLedgerFrame:Hide()
    end
    Wait(600)
    local mor = G(229, 5, 16080, 4)
    FireEvent("UNIT_DIED", mor)
    FireEvent("PARTY_KILL", "Player-1-1", mor) -- the same death, reported twice
    FlushTimers()
    local b = r.bosses[3]
    Check(#r.bosses == 3 and b and b.name == "Mor Grayhoof" and b.lone and b.npc == 16080 and b.rare and b.id == nil and r.guids[mor] == 3,
        "quest: its creature's death is the kill, once")
    Check(Names(r):find("Overlord Wyrmthalak-, Mor Grayhoof, ", 1, true) and not Names(r):find("Mor Grayhoof-", 1, true),
        "quest: killed, it stands where it was listed, once (" .. Names(r) .. ")")
    e = Got(L(3, 71004, "Mor Thing"), mor)
    Check(e and e.src == "boss" and e.boss == 3, "quest: a drop from its corpse is under it")
    Check(NS.BossRare(r, 3) and NS.BossNpc(r, 3) == 16080 and NS.BossWing(r, 3) == "Lower Blackrock Spire", "quest: it has its portrait and its part of the instance")
    -- a plain rare spawn: a kill when it dies, never listed as skipped
    Check(not Names(r):find("Spirestone Butcher", 1, true), "rare: a plain rare spawn isn't listed until it is killed")
    Wait(600)
    local butcher = G(229, 5, 9219, 5)
    FireEvent("UNIT_DIED", butcher)
    FlushTimers()
    Check(#r.bosses == 4 and r.bosses[4].name == "Spirestone Butcher" and r.bosses[4].rare and Names(r):find("Mor Grayhoof, Spirestone Butcher, ", 1, true),
        "rare: killed, it is a boss after the listed ones (" .. Names(r) .. ")")
    -- a death during an encounter belongs to that encounter
    Wait(600)
    BOSS1 = G(229, 5, 9237, 6)
    FireEvent("ENCOUNTER_START", 269, "War Master Voone", 1, 5)
    FireEvent("UNIT_DIED", G(229, 5, 9219, 7))
    FireEvent("ENCOUNTER_END", 269, "War Master Voone", 1, 5, 1)
    BOSS1 = nil
    FlushTimers()
    Check(#r.bosses == 5 and r.bosses[5].name == "War Master Voone" and r.guids[G(229, 5, 9219, 7)] == 5, "rare: one that dies during an encounter is part of that encounter")
    Enter(nil)
    NS.DeleteRun(r)

    -- two creatures that are one boss, with a chest
    Wait(86400)
    Enter({ name = "Stratholme", kind = "party", map = 329 })
    r = NS.CurrentRun()
    Check(Names(r):find("Timmy the Cruel-, Jarien and Sothos-, ", 1, true) and select(2, Names(r):gsub("Jarien", "")) == 1, "pair: listed for the instance before anything is killed (" .. Names(r) .. ")")
    local jarien, sothos = G(329, 5, 16101, 1), G(329, 5, 16102, 2)
    FireEvent("UNIT_DIED", jarien)
    Wait(20)
    FireEvent("UNIT_DIED", sothos)
    FlushTimers()
    Check(#r.bosses == 1 and r.bosses[1].name == "Jarien and Sothos" and r.guids[jarien] == 1 and r.guids[sothos] == 1,
        "pair: Jarien and Sothos are one kill")
    Wait(30)
    kind, index = NS.LookUp(r, 71005)
    e = Got(L(3, 71005, "Twin Thing"))
    Check(kind == "boss" and index == 1 and e and e.src == "boss" and e.boss == 1, "pair: what their chest holds is under them, by their loot list")
    Enter(nil)
    NS.DeleteRun(r)

    -- the pairs the Journal only describes in words, and a fight group
    local zf = { group = 0, inst = "Zul'Farrak", map = 209, roster = {}, guids = {}, loot = {},
        bosses = { { id = 600, name = "Chief Ukorz Sandscalp", t = 0 } } }
    kind, index = NS.LookUp(zf, 71006)
    Check(NS.PartOfBoss(zf, 7797) == 1 and kind == "boss" and index == 1, "part: Ruuzlu's loot is under Chief Ukorz Sandscalp")
    local brd = { group = 0, inst = "Blackrock Depths", map = 230, roster = {}, guids = {}, loot = {},
        bosses = { { id = 227, name = "High Interrogator Gerstahn", t = 0 }, { id = 230, name = "Ring of Law", t = 0 } } }
    kind, index = NS.LookUp(brd, 71007)
    Check(NS.PartOfBoss(brd, 9027) == 2 and kind == "boss" and index == 2 and Names(brd):find("Theldren-", 1, true),
        "part: a Ring of Law challenger's loot is under the Ring of Law, and Theldren is listed")
    local st = { group = 0, inst = "Sunken Temple", map = 109, roster = {}, guids = {}, loot = {}, bosses = {} }
    Check(NS.PartOfBoss(st, 5713) == nil and NS.LookUp(st, 71008) == nil, "part: a small boss of a set is part of no other fight")

    ForeverDungeonJournal_NS = keep
    NS.RefreshHistory()
    FlushTimers()
end

---------------------------------------------------------
--  A boss's corpse, with no creature's death reported
---------------------------------------------------------
-- WoW Forever reports players' deaths only. A raid the game's encounter table
-- doesn't list, with fights named otherwise than Dungeon Journal's bosses.
do
    local keepJ, keepQ, keepT, keepMethod, keepDB = ForeverDungeonJournal_NS, QuestieLoader, ItemTree, LOOT_METHOD, db.lootDB
    QuestieLoader, ItemTree, LOOT_METHOD, db.lootDB = nil, nil, "group", true
    local J = {
        DB = { ["Summit Test"] = { raidPage = true, bosses = {
            { name = "Bandalar", npcID = 249790, loot = { { 78001, "Bandalar Thing", "Fist", 4 } } },
            { name = "Old Gloomlurker", npcID = 250070, loot = { { 78002, "Gloom Thing", "Axe", 4 } } },
            { name = "Sylvestris Dusksong", npcID = 257638, loot = { { 78003, "Dusk Thing", "Staff", 4 } } },
            { name = "Council of Thorns", groupNpcIDs = { 250082, 250084 }, loot = { { 78004, "Thorn Thing", "Ring", 4 } } },
            { name = "Trash Drops", trash = true, loot = { { 78009, "Summit Trash", "Legs", 4 } } },
        } } },
    }
    ForeverDungeonJournal_NS = J
    Check(NS.Named({ bandalar = 7 }, "Bandalar, Summit Guardian") == 7 and NS.Named({ ["bandalar, summit guardian"] = 3 }, "Bandalar, Summit Guardian") == 3
        and NS.Named({ sneed = 1 }, "Sneed's Shredder") == nil and NS.Named({}, nil) == nil,
        "corpse: a name counts with and without its title after a comma, and not by its first word")
    Enter(nil)
    Enter({ name = "Summit Test", kind = "raid", map = 9901 })
    local r = NS.CurrentRun()
    -- a fight somebody dies in, the boss's own death never reported
    local function Fight(id, name)
        FireEvent("ENCOUNTER_START", id, name, 1, 20)
        FireEvent("UNIT_DIED", "Player-6801-000F8276")
        FireEvent("ENCOUNTER_END", id, name, 1, 20, 1)
        FireEvent("BOSS_KILL", id, name)
        FlushTimers()
    end
    local function Mine(id, name)
        Chat("You receive loot: " .. L(4, id, name) .. ".")
        return r.loot[#r.loot]
    end
    local function Theirs(id, name)
        Chat("Alice-Dawn receives loot: " .. L(4, id, name) .. ".")
        return r.loot[#r.loot]
    end
    local function Corpse(guid, id, name)
        Window({ { link = L(4, id, name), q = 4, guid = guid } })
        return Mine(id, name)
    end
    TARGET = nil

    Fight(3337, "Bandalar, Summit Guardian")
    Check(#r.bosses == 1 and next(r.guids) == nil, "corpse: a player's death during a fight is not kept as the boss's")
    Check(NS.BossNpc(r, 1) == 249790, "corpse: the Journal's boss is found for a fight named with a title")
    Wait(600)
    local e = Theirs(78001, "Bandalar Thing")
    Check(e.src == "boss" and e.boss == 1 and e.db == "Dungeon Journal" and not e.guess,
        "corpse: an item of the Journal's \"Bandalar\" is the fight \"Bandalar, Summit Guardian\"'s, ten minutes on and looted by someone else")
    e = Theirs(78009, "Summit Trash")
    Check(e.src == "trash" and e.db == "Dungeon Journal", "corpse: the raid's trash list still says trash")
    local c1 = G(9901, 1, 249790, 1)
    e = Corpse(c1, 78100, "Unlisted Epic")
    Check(e.src == "boss" and e.boss == 1 and not e.guess and not e.db and r.guids[c1] == 1,
        "corpse: ten minutes after a fight somebody died in, the boss's corpse is the boss's, by its creature")

    -- no loot list at all: the corpse's name
    ForeverDungeonJournal_NS = nil
    Fight(3401, "Varrox, the Bleak")
    Wait(600)
    local c2 = G(9901, 1, 555001, 2)
    Look(c2, "Varrox")
    e = Corpse(c2, 78101, "Varrox Thing")
    Check(e.src == "boss" and e.boss == 2 and not e.guess and r.guids[c2] == 2,
        "corpse: with no loot list installed, a corpse with the kill's name is the boss's")
    TARGET = nil
    Look(nil)
    ForeverDungeonJournal_NS = J

    -- the Journal's name for the boss is no fight of the game's
    Fight(3340, "Sylvestris and Stormwraith")
    Wait(600)
    local early = Theirs(78003, "Dusk Thing")
    Check(early.src == "trash" and not early.db, "corpse: before its corpse is opened, a boss under another name has no kill to take its item")
    local c3 = G(9901, 1, 257638, 3)
    Check(NS.UnlistedKill(r) == 3, "corpse: the newest kill the Journal has no boss for is the one named otherwise")
    e = Corpse(c3, 78102, "Storm Thing")
    Check(e.src == "boss" and e.boss == 3 and not e.guess and r.guids[c3] == 3,
        "corpse: the Journal boss's corpse is filed under the fight the game names otherwise")
    e = Theirs(78003, "Dusk Thing")
    Check(e.src == "boss" and e.boss == 3 and e.db == "Dungeon Journal",
        "corpse: and from then on the Journal's list for that boss is the fight's")
    Check(NS.UnlistedKill(r) == nil, "corpse: a kill whose corpse is kept is not waiting for one any more")

    -- drops already under Trash are looked up again
    r.loot[#r.loot + 1] = { item = 78200, name = "Seen On Bandalar", q = 4, to = "Alice Dawn", src = "trash", mob = "Bandalar", t = NOW }
    local byMob = r.loot[#r.loot]
    r.loot[#r.loot + 1] = { item = 78201, name = "Before The Kill", q = 4, to = "Alice Dawn", src = "trash", mob = "Bandalar", t = r.bosses[1].t - 10 }
    local before = r.loot[#r.loot]
    r.loot[#r.loot + 1] = { item = 78009, name = "Summit Trash", q = 4, to = "Alice Dawn", src = "trash", db = "Dungeon Journal", t = NOW }
    local listed = r.loot[#r.loot]
    local moved = NS.RefileRecent()
    Check(moved == 2 and early.src == "boss" and early.boss == 3 and early.db == "Dungeon Journal",
        "refile: a drop under Trash that a loot list now places is moved to its boss (" .. tostring(moved) .. ")")
    Check(byMob.src == "boss" and byMob.boss == 1 and byMob.mob == nil, "refile: so is one that was seen on a corpse with the kill's name")
    Check(before.src == "trash" and listed.src == "trash" and NS.RefileRecent() == 0,
        "refile: not a drop from before the kill, not one a loot list put under Trash, and nothing the second time")

    -- by hand, for what the above gets wrong
    local targets, labels = NS.MoveTargets(r), {}
    for i, t in ipairs(targets) do labels[i] = t.label end
    Check(table.concat(labels, ", ") == "Bandalar, Summit Guardian, Varrox, the Bleak, Sylvestris and Stormwraith, Trash",
        "move: the targets are the session's kills in column order, then Trash (" .. table.concat(labels, " | ") .. ")")
    Check(NS.MoveValue(r, byMob) == "b1" and NS.MoveValue(r, before) == targets[4].value, "move: a drop knows which target it is under")
    NS.UI.CloseMenu()
    NS.EntryMenu(r, before)
    local m, has = FindMenu(), false
    for _, item in ipairs(m.data) do has = has or item.value == "move" end
    Check(m:IsShown() and has, "move: a drop's menu has Move to boss")
    local pick = m.onPick
    NS.UI.CloseMenu()
    pick("move")
    m = FindMenu()
    Check(m:IsShown() and #m.data == 4 and m.selected and m.selected.value == targets[4].value,
        "move: it opens the list of targets, with the drop's own marked")
    pick = m.onPick
    NS.UI.CloseMenu()
    pick("b2")
    FlushTimers()
    Check(before.src == "boss" and before.boss == 2 and before.hand and not before.guess and before.mob == "Bandalar",
        "move: picking a boss files the drop under it, marked as moved by hand")
    NS.MoveEntry(r, byMob, targets[4])
    FlushTimers()
    Check(byMob.src == "trash" and byMob.boss == nil and byMob.hand and byMob.db == nil, "move: and Trash takes a boss's drop")
    r.loot[#r.loot + 1] = { item = 78202, name = "Put Back", q = 4, to = "Alice Dawn", src = "trash", mob = "Bandalar", hand = true, t = NOW }
    Check(NS.RefileRecent() == 0 and r.loot[#r.loot].src == "trash" and byMob.src == "trash",
        "move: a drop moved by hand is not looked up again")
    local empty = { group = 0, inst = "Empty", bosses = {}, roster = {}, loot = {}, guids = {} }
    NS.EntryMenu(empty, { item = 1, name = "Lone", q = 4, to = "Ann", src = "trash", t = 0 })
    has = false
    for _, item in ipairs(FindMenu().data) do has = has or item.value == "move" end
    Check(not has, "move: a session with no kill has nowhere to move a drop")
    NS.UI.CloseMenu()

    -- to another player
    ;(function()
        local run = { group = 0, inst = "Hand Test", bosses = {}, guids = {}, loot = {},
            roster = { ["Alice Dawn"] = "MAGE", ["Bob Stonefist"] = "WARRIOR", ["Cara Vale"] = false } }
        local d = { item = 78300, name = "Wrong Hands", q = 4, to = "Bob Stonefist", cls = "WARRIOR", how = "need", roll = 96, src = "trash", t = NOW }
        run.loot[1] = d
        run.loot[2] = { item = 78301, name = "Outsider's", q = 4, to = "Dana Outsider", cls = "ROGUE", how = "loot", src = "trash", t = NOW }
        run.loot[3] = { item = 78302, name = "Dust", q = 4, to = "Disenchanted", how = "gargul", tag = "de", src = "trash", t = NOW }
        local players, names = NS.MovePlayers(run, d), {}
        for i, x in ipairs(players) do names[i] = x.value end
        Check(table.concat(names, ", ") == "Alice Dawn, Bob Stonefist, Cara Vale, Dana Outsider",
            "player: the list is the session's players and whoever holds a drop, by name (" .. table.concat(names, " | ") .. ")")
        Check(players[1].label == "|c" .. NS.ClassColor("MAGE") .. "Alice Dawn|r" and players[4].label:find(NS.ClassColor("ROGUE"), 1, true),
            "player: each name in its class colour")
        NS.UI.CloseMenu()
        NS.EntryMenu(run, d)
        local m, at, boss = FindMenu(), nil, false
        for i, item in ipairs(m.data) do
            if item.value == "who" then at = i end
            boss = boss or item.value == "move"
        end
        Check(m:IsShown() and at == 5 and m.data[5].label == "Move to player" and not boss,
            "player: a drop's menu has Move to player, also in a session with no kill")
        local pick = m.onPick
        NS.UI.CloseMenu()
        pick("who")
        m = FindMenu()
        Check(m:IsShown() and #m.data == 4 and m.selected and m.selected.value == "Bob Stonefist",
            "player: it opens the list of players, with the one who has the drop marked")
        pick = m.onPick
        NS.UI.CloseMenu()
        pick("Alice Dawn")
        FlushTimers()
        Check(d.to == "Alice Dawn" and d.cls == "MAGE" and d.moved == "Bob Stonefist" and d.how == "need" and d.roll == 96
            and d.src == "trash" and not d.hand, "player: picking one gives them the drop; how it was got and its boss stay")
        NS.EntryTip(UIParent, run, d)
        local text = ""
        for _, line in ipairs(NS.EntryTipState().lines) do text = text .. tostring(line[1]) .. "\n" end
        Check(text:find("Alice Dawn", 1, true) and text:find("Moved by hand from |c" .. NS.ClassColor("WARRIOR") .. "Bob Stonefist|r.", 1, true),
            "player: the tooltip says whose it was, in their class colour")
        TIP = nil
        NS.EntryTipState():Hide()
        Check(NS.MoveToPlayer(run, d, "Cara Vale") and d.to == "Cara Vale" and d.cls == nil and d.moved == "Bob Stonefist",
            "player: moved on, it is still known whose it was first")
        Check(NS.MoveToPlayer(run, d, "Dana Outsider") and d.cls == "ROGUE", "player: a holder off the roster has the class of their other drop")
        Check(NS.MoveToPlayer(run, d, "Bob Stonefist") and d.to == "Bob Stonefist" and d.cls == "WARRIOR" and d.moved == nil,
            "player: given back, nothing says it was moved")
        Check(NS.MoveToPlayer(run, d, "Bob Stonefist") == false and NS.MoveToPlayer(run, d, nil) == false, "player: to the same player is nothing")

        -- the roll it was decided on still names its winner
        d.rolls = { { name = "Bob Stonefist", pick = "ms", n = 96 }, { name = "Alice Dawn", pick = "ms", n = 12 } }
        NS.MoveToPlayer(run, d, "Alice Dawn")
        local lines = NS.RollHistory(d)
        Check(lines[1][1]:find("won", 1, true) and not lines[2][1]:find("won", 1, true), "player: the roll's winner is still the one who rolled highest")
        NS.MoveToPlayer(run, d, "Bob Stonefist")
        d.rolls = nil

        -- the marks are the new holder's
        local g = NS.Group(0)
        local keepDe, keepBank = g.de, g.bank
        g.de, g.bank = "Cara Vale", "Alice Dawn"
        NS.MoveToPlayer(run, d, "Alice Dawn")
        Check(d.tag == "bank", "player: a trash drop given to the trash holder is marked as held by them")
        NS.MoveToPlayer(run, d, "Bob Stonefist")
        Check(d.tag == nil, "player: and not once it is somebody else's")
        d.tag = "de"
        NS.MoveToPlayer(run, d, "Alice Dawn")
        NS.MoveToPlayer(run, d, "Bob Stonefist")
        Check(d.tag == nil, "player: a drop marked as disenchanted is the player's once it is given to one")
        d.how = "ml"
        NS.MoveToPlayer(run, d, "Cara Vale")
        Check(d.tag == "de", "player: master loot given to the disenchanter is marked for disenchanting")
        g.de, g.bank = keepDe, keepBank

        -- one on the loot master's list to hand out follows
        local pending = NS.Pending()
        local p = { id = 987654, item = 78300, t = NOW }
        pending[#pending + 1] = p
        d.pid, d.how, d.tag = p.id, "ml", nil
        NS.MoveToPlayer(run, d, "Alice Dawn")
        Check(p.winner == "Alice Dawn" and not p.roll, "player: a drop on the loot master's list is decided for that player")
        NS.MoveToPlayer(run, d, NS.Me())
        Check(p.winner == nil and d.to == NS.Me(), "player: given to the loot master, it is undecided again")
        for i = #pending, 1, -1 do
            if pending[i] == p then table.remove(pending, i) end
        end
        d.pid = nil

        -- a lone holder has nobody to give it to
        local lone = { group = 0, inst = "Lone", bosses = {}, roster = { Ann = "MAGE" }, loot = {}, guids = {} }
        lone.loot[1] = { item = 1, name = "Lone", q = 4, to = "Ann", src = "trash", t = 0 }
        NS.EntryMenu(lone, lone.loot[1])
        local has = false
        for _, item in ipairs(FindMenu().data) do has = has or item.value == "who" end
        Check(not has, "player: a session of one player has nobody to give a drop to")
        NS.UI.CloseMenu()
    end)()

    -- Gargul's award and a move by hand: the later statement stands
    ;(function()
        local n = #r.loot
        NS.GargulAward({ gl = "hand-1", item = 78310, link = L(4, 78310, "Awarded Thing"), to = "Alice Dawn", by = NS.Me(), roll = 70, received = true, os = true })
        local e = r.loot[#r.loot]
        Check(#r.loot == n + 1 and e.gl == "hand-1" and e.to == "Alice Dawn", "player: (a Gargul award to start from)")
        Check(e.os == true and NS.IsOffSpec(e), "spec: what Gargul awards as off spec is off spec loot")
        r.roster["Bob Stonefist"] = r.roster["Bob Stonefist"] or "WARRIOR"
        NS.MoveToPlayer(r, e, "Bob Stonefist")
        NS.GargulAward({ gl = "hand-1", item = 78310, link = e.link, to = "Alice Dawn", by = NS.Me(), roll = 70, note = "edited", received = true })
        Check(#r.loot == n + 1 and e.to == "Bob Stonefist" and e.moved == "Alice Dawn" and e.note == "edited",
            "player: Gargul repeating its award leaves a drop moved by hand where it is")
        NS.GargulAward({ gl = "hand-1", item = 78310, link = e.link, to = "Cara Vale", by = NS.Me(), received = true })
        Check(e.to == "Cara Vale" and e.moved == nil, "player: Gargul naming somebody else is the newer word")
        Check(e.os == nil and not NS.IsOffSpec(e), "spec: and an award edited to main spec is main spec loot again")
        NS.DeleteEntry(r, e)
        FlushTimers()
    end)()

    -- a boss of the Journal's with no kill and no fight left to be: opening its corpse is the kill
    local c4 = G(9901, 1, 250070, 4)
    e = Corpse(c4, 78103, "Gloom Find")
    Check(#r.bosses == 4 and r.bosses[4].lone and r.bosses[4].name == "Old Gloomlurker" and e.src == "boss" and e.boss == 4,
        "corpse: a Journal boss with no kill of the session gets one when its corpse is opened")

    -- a corpse nothing is known about, right after a fight somebody died in
    Fight(3399, "Nameless Fight")
    Wait(30)
    e = Corpse(G(9901, 1, 300000, 5), 78104, "Nameless Thing")
    Check(e.src == "boss" and e.boss == 5 and e.guess,
        "corpse: a player's death doesn't stop an unknown corpse right after the kill from counting as the boss's, as a guess")
    Wait(600)
    e = Corpse(G(9901, 1, 300001, 6), 78105, "Late Trash")
    Check(e.src == "trash", "corpse: an unknown corpse ten minutes later is trash")
    Check(NS.captureError == nil and NS.lookupError == nil,
        "corpse: no errors (" .. tostring(NS.captureError) .. ", " .. tostring(NS.lookupError) .. ")")

    Enter(nil)
    NS.DeleteRun(r)
    ForeverDungeonJournal_NS, QuestieLoader, ItemTree, LOOT_METHOD, db.lootDB = keepJ, keepQ, keepT, keepMethod, keepDB
    NS.RefreshHistory()
    FlushTimers()
end

---------------------------------------------------------
--  The grid's player order
---------------------------------------------------------
do
    local sg = NS.NewGroup("Sorting")
    local classes = { ["Zed Tank"] = "WARRIOR", ["Yan Heal"] = "PRIEST", ["Bix Melee"] = "ROGUE", ["Abe Ranged"] = "MAGE", ["Cat None"] = "MAGE" }
    for name, cls in pairs(classes) do NS.AddMember(sg, name, cls) end
    NS.SetRaidRole(sg, "Zed Tank", "tank")
    NS.SetRaidRole(sg, "Yan Heal", "heal")
    NS.SetRaidRole(sg, "Bix Melee", "melee")
    NS.SetRaidRole(sg, "Abe Ranged", "ranged")
    NS.PlaceMember(sg, "Cat None", 1)
    NS.PlaceMember(sg, "Abe Ranged", 6)
    NS.PlaceMember(sg, "Zed Tank", 7)
    local r = NS.NewRun({ group = sg.id, inst = "Molten Core", map = 409, kind = "raid" })
    for name, cls in pairs(classes) do r.roster[name] = cls end
    r.loot[1] = { item = 70101, name = "Sort One", q = 4, to = "Abe Ranged", src = "trash", t = NOW }
    r.loot[2] = { item = 70102, name = "Sort Two", q = 4, to = "Abe Ranged", src = "trash", t = NOW }
    r.loot[3] = { item = 70103, name = "Sort Three", q = 4, to = "Bix Melee", src = "trash", t = NOW }
    r.loot[4] = { item = 70104, name = "Sort Four", q = 4, to = "Yan Heal", src = "trash", tag = "de", t = NOW }
    FlushTimers()
    local _, _, _, _, sgrid = NS.HistoryState()
    local function Order(mode)
        LootLedgerDB.gridSort = mode
        sgrid:SetRun(r)
        local out = {}
        for i, p in ipairs(sgrid.people) do out[i] = p.name:match("^%S+") end
        return table.concat(out, " ")
    end
    local function RowOf(name)
        for i, p in ipairs(sgrid.people) do
            if p.name == name then return sgrid.rows[i].name:GetText() end
        end
    end
    local got = Order(nil)
    Check(got == "Zed Yan Bix Abe Cat Disenchanted" and sgrid.sort and sgrid.sort:IsShown() ~= nil, "sort: by role to begin with: tanks, healers, melee, ranged, then the rest (" .. got .. ")")
    Check((function()
        local p, row = sgrid.people[6], sgrid.rows[6]
        if not (p and p.de and p.sent == 1 and p.kept == 0) then return false end
        if not (row.name:GetText():find("Disenchanted", 1, true) and row.kept:GetText() == "|cff8888881|r" and row.divider:IsShown()) then return false end
        local found
        for _, cell in ipairs(row.cells) do
            local b = cell.icons[1]
            if b and b:IsShown() and b.e and b.e.item == 70104 then found = b end
        end
        if not (found and found.grey == false and found.e.to == "Yan Heal") then return false end
        for i, q in ipairs(sgrid.people) do
            if q.name == "Yan Heal" then
                for _, cell in ipairs(sgrid.rows[i].cells) do
                    local b = cell.icons[1]
                    if b and b:IsShown() then return false end
                end
            end
        end
        return true
    end)(), "grid: what was disenchanted is on its own line under the players, counted there, and not in the disenchanter's row")
    Check(RowOf("Zed Tank"):find("PORTRAITROLES", 1, true) and RowOf("Abe Ranged"):find("Bow_07", 1, true) and RowOf("Cat None"):find("spacer", 1, true),
        "sort: by role, each name has its role's icon in front")
    local function Lines()
        local out = {}
        for i, p in ipairs(sgrid.people) do
            out[i] = ((p.first and "|" or "") .. p.name:match("^%S+"))
            if (sgrid.rows[i].divider:IsShown() and true or false) ~= (p.first and true or false) then out[i] = out[i] .. "?" end
        end
        return table.concat(out, " ")
    end
    Check(Lines() == "Zed |Yan |Bix |Abe |Cat |Disenchanted", "sort: by role, a line between the roles (" .. Lines() .. ")")
    got = Order("name")
    Check(got == "Abe Bix Cat Yan Zed Disenchanted" and RowOf("Zed Tank"):sub(1, 2) == "|c" and Lines() == "Abe Bix Cat Yan Zed |Disenchanted",
        "sort: by name, with nothing in front and no lines but the one over what was disenchanted (" .. got .. ")")
    got = Order("class")
    Check(got == "Abe Cat Yan Bix Zed Disenchanted" and Lines() == "Abe Cat |Yan |Bix |Zed |Disenchanted", "sort: by class, then name, a line between the classes (" .. Lines() .. ")")
    got = Order("party")
    Check(got == "Cat Abe Zed Bix Yan Disenchanted" and RowOf("Cat None"):find("|cff8888881|r", 1, true) and RowOf("Zed Tank"):find("|cff8888882|r", 1, true)
        and RowOf("Yan Heal"):find("|cff888888-|r", 1, true) and Lines() == "Cat |Abe Zed |Bix Yan |Disenchanted",
        "sort: by the layout's parties, the bench last, a line between them (" .. Lines() .. ")")
    got = Order("most")
    Check(got == "Abe Bix Cat Yan Zed Disenchanted", "sort: most loot first; what was disenchanted counts for nobody and stays last (" .. got .. ")")
    got = Order("least")
    Check(got == "Cat Yan Zed Bix Abe Disenchanted", "sort: least loot first, the disenchanted line still last (" .. got .. ")")
    got = Order("nonsense")
    Check(got == "Zed Yan Bix Abe Cat Disenchanted", "sort: an order it doesn't know is by role")
    -- its dropdown
    LootLedgerDB.gridSort = "class"
    sgrid.sort:Refresh()
    Check(sgrid.sort.text:GetText() == "Class" and #NS.GRID_SORTS == 6 and NS.GRID_SORTS[5].label == "Most loot", "sort: the dropdown over the grid says which")
    -- a group with no roles and no layout: by name, nothing in front
    local plain = NS.NewRun({ group = NS.PICKUP, inst = "Scholomance", map = 289, kind = "party" })
    plain.roster = { ["Vic Nobody"] = "ROGUE", ["Uma Nobody"] = "MAGE" }
    LootLedgerDB.gridSort = "role"
    sgrid:SetRun(plain)
    Check(sgrid.people[1].name == "Uma Nobody" and sgrid.rows[1].name:GetText():sub(1, 2) == "|c", "sort: nobody with a role: by name, with nothing in front")
    LootLedgerDB.gridSort = "party"
    sgrid:SetRun(plain)
    Check(sgrid.people[1].name == "Uma Nobody" and sgrid.rows[1].name:GetText():sub(1, 2) == "|c", "sort: no layout: the same")
    NS.DeleteRun(plain)
    NS.DeleteRun(r)
    LootLedgerDB.gridSort = "role"
    NS.RefreshHistory()
    FlushTimers()
end

-- the sessions list in days, months and years. In a function of its own: the
-- main chunk is at its limit of locals.
;(function()
    local wasNow, wasShown, wasAll, wasView = NOW, LootLedgerFrame:IsShown(), NS.ViewAll(), NS.ViewGroup().id
    NOW = os.time({ year = 2026, month = 12, day = 20, hour = 19, min = 0, sec = 0 })
    local fg = NS.NewGroup("Folding")
    local function Run(y, m, d, h, drops)
        local r = NS.NewRun({ group = fg.id, inst = "Molten Core", map = 409, kind = "raid" })
        r.start = os.time({ year = y, month = m, day = d, hour = h, min = 0, sec = 0 })
        r.last = r.start
        for i = 1, drops or 0 do
            r.loot[i] = { item = 71000 + i, name = "Fold " .. i, q = 4, to = "Tester Mock", src = "trash", t = r.start }
        end
        return r
    end
    -- oldest first, as sessions are made
    local J = Run(2025, 8, 3, 20, 1)
    local I = Run(2026, 11, 14, 20)
    local G = Run(2026, 11, 28, 20)
    local H = Run(2026, 11, 28, 21)
    local D = Run(2026, 12, 12, 20, 1)
    local E = Run(2026, 12, 12, 22, 2)
    local F = Run(2026, 12, 13, 1) -- past midnight: still the night of the 12th
    local C = Run(2026, 12, 19, 20)
    local A = Run(2026, 12, 20, 18)
    local B = Run(2026, 12, 20, 18)
    local wasQuality = db.minQuality
    db.minQuality = 2
    db.groupDays = true
    NS.ShowHistory("loot")
    NS.SetViewGroup(fg.id)
    FlushTimers()
    local function Data() return (select(4, NS.HistoryState())) end
    local function Sel() return (select(2, NS.HistoryState())) end
    local function RowOf(item)
        for i, it in ipairs(Data()) do
            if it == item then return runList.rows[i], i end
        end
    end
    local function Head(key)
        for _, it in ipairs(Data()) do
            if it.fold == key then return it end
        end
    end
    local function Shape()
        local out = {}
        for i, it in ipairs(Data()) do
            out[i] = it.summary and "S" or it.fold and ((it.open and "-" or "+") .. it.fold) or it == A and "A" or it == B and "B" or it == C and "C"
                or it == D and "D" or it == E and "E" or it == F and "F" or it == G and "G" or it == H and "H" or it == I and "I" or it == J and "J" or "?"
        end
        return table.concat(out, " ")
    end
    Check(Shape() == "S -d:2026-12-20 B A +d:2026-12-19 +d:2026-12-12 +m:2026-11 +y:2025",
        "fold: today's sessions are under an open day line; older nights, months and years are closed (" .. Shape() .. ")")
    local lone = Head("d:2026-12-19")
    Check(lone and lone.n == 1 and lone.level == "day" and not lone.open and RowOf(lone).line:find("|cffffd100+|r ", 1, true) and RowOf(lone).line:find("19 Dec", 1, true)
        and RowOf(lone).line:find("1 session|r", 1, true) and RowOf(lone).foldBack:IsShown() and RowOf(C) == nil,
        "fold: a night with one session has a day line like the others (" .. RowOf(lone).line .. ")")
    RowOf(lone):Click("LeftButton")
    FlushTimers()
    Check(Shape() == "S -d:2026-12-20 B A -d:2026-12-19 C +d:2026-12-12 +m:2026-11 +y:2025", "fold: and opens to its session (" .. Shape() .. ")")
    RowOf(lone):Click("LeftButton")
    FlushTimers()
    local today, old, month, year = Head("d:2026-12-20"), Head("d:2026-12-12"), Head("m:2026-11"), Head("y:2025")
    Check(today.n == 2 and today.open and old.n == 3 and old.drops == 3 and not old.open and month.n == 3 and year.n == 1 and year.drops == 1
        and today.draft and old.level == "day" and month.level == "month" and year.level == "year",
        "fold: a line counts its sessions and their loot; a session past midnight is the evening's")
    local line = RowOf(today).line
    Check(line:find("|cffffd100-|r ", 1, true) and line:find("20 Dec", 1, true) and line:find("2 sessions", 1, true) and RowOf(today).foldBack:IsShown()
        and not RowOf(A).foldBack:IsShown() and RowOf(old).line:find("|cffffd100+|r ", 1, true) and RowOf(old).line:find("12 Dec", 1, true)
        and RowOf(month).line:find("Nov 2026", 1, true) and RowOf(year).line:find("2025", 1, true) and RowOf(year).line:find("1 session|r", 1, true),
        "fold: a line shows + or -, its date, its sessions and its loot (" .. line .. ")")
    TIP = {}
    RowOf(old):GetScript("OnEnter")(RowOf(old))
    Check(table.concat(TIP, "|"):find("Saturday 12 December 2026|3 sessions, 3 loot|Click to expand.", 1, true), "fold: its tooltip (" .. table.concat(TIP, "|") .. ")")
    TIP = nil
    -- a click opens a line, and what is shown on the right stays
    RowOf(A):Click("LeftButton")
    FlushTimers()
    RowOf(old):Click("LeftButton")
    FlushTimers()
    Check(Shape() == "S -d:2026-12-20 B A +d:2026-12-19 -d:2026-12-12 F E D +m:2026-11 +y:2025" and Sel() == A and NS.FoldState("d:2026-12-12") == false
        and runList.selected == A, "fold: a click opens a day; the session shown stays (" .. Shape() .. ")")
    RowOf(today):Click("LeftButton")
    FlushTimers()
    Check(Shape() == "S +d:2026-12-20 +d:2026-12-19 -d:2026-12-12 F E D +m:2026-11 +y:2025" and Sel() == A and NS.FoldState("d:2026-12-20") == true
        and select(5, NS.HistoryState()):IsShown(), "fold: today's line can be closed; the session picked is still on the right (" .. Shape() .. ")")
    RowOf(month):Click("LeftButton")
    RowOf(year):Click("RightButton")
    FlushTimers()
    Check(Shape() == "S +d:2026-12-20 +d:2026-12-19 -d:2026-12-12 F E D -m:2026-11 +d:2026-11-28 +d:2026-11-14 -y:2025 +m:2025-08",
        "fold: a month opens to its nights, a year to its months (" .. Shape() .. ")")
    RowOf(Head("m:2025-08")):Click("LeftButton")
    RowOf(Head("d:2026-11-28")):Click("LeftButton")
    FlushTimers()
    RowOf(Head("d:2026-11-14")):Click("LeftButton")
    RowOf(Head("d:2025-08-03")):Click("LeftButton")
    FlushTimers()
    Check(Shape() == "S +d:2026-12-20 +d:2026-12-19 -d:2026-12-12 F E D -m:2026-11 -d:2026-11-28 H G -d:2026-11-14 I -y:2025 -m:2025-08 -d:2025-08-03 J",
        "fold: all the way down to the sessions (" .. Shape() .. ")")
    -- picking sessions still works under the lines
    RowOf(F):Click("LeftButton")
    FlushTimers()
    Check(Sel() == F and #(select(8, NS.HistoryState())) == 1, "fold: a session under a line is picked like any other")
    -- a new day: yesterday's line is closed unless it was opened by hand
    NOW = os.time({ year = 2026, month = 12, day = 21, hour = 19, min = 0, sec = 0 })
    LootLedgerCharDB.fold = nil
    NS.RefreshHistory()
    FlushTimers()
    Check(Shape() == "S +d:2026-12-20 +d:2026-12-19 +d:2026-12-12 +m:2026-11 +y:2025", "fold: the next day, yesterday's sessions are closed too (" .. Shape() .. ")")
    -- next month: December is a month line
    NOW = os.time({ year = 2027, month = 1, day = 2, hour = 19, min = 0, sec = 0 })
    NS.RefreshHistory()
    FlushTimers()
    Check(Shape() == "S +y:2026 +y:2025" and Head("y:2026").n == 9, "fold: in a new year, last year is one line (" .. Shape() .. ")")
    -- switched off: one line per session
    NOW = os.time({ year = 2026, month = 12, day = 20, hour = 19, min = 0, sec = 0 })
    db.groupDays = false
    NS.RefreshHistory()
    FlushTimers()
    Check(Shape() == "S B A C F E D H G I J", "fold: switched off in the settings, the list is one line per session (" .. Shape() .. ")")
    NS.DeleteGroup(fg.id)
    LootLedgerCharDB.fold = nil
    db.minQuality = wasQuality
    NOW = wasNow
    NS.SetViewGroup(wasView)
    NS.SetViewAll(wasAll)
    FlushTimers()
    NS.RefreshHistory()
    if not wasShown then LootLedgerFrame:Hide() end
end)()

-- two groups side by side, and players moved between them
;(function()
    local wasShown = LootLedgerFrame and LootLedgerFrame:IsShown()
    local wasView, wasAll = NS.ViewGroup(), NS.ViewAll()
    local a, b = NS.NewGroup("Cmp A"), NS.NewGroup("Cmp B")
    NS.SetGroupSize(a, 10)
    NS.SetGroupSize(b, 10)
    NS.AddMember(a, "Ana Alpha", "WARRIOR")
    NS.AddMember(a, "Abe Alpha", "PRIEST")
    NS.AddMember(a, "Ada Alpha", "MAGE")
    NS.AddMember(b, "Bo Beta", "ROGUE")
    NS.AddMember(b, "Bea Beta", "DRUID")
    NS.PlaceMember(a, "Ana Alpha", 1)
    NS.PlaceMember(a, "Abe Alpha", 2)
    NS.PlaceMember(b, "Bo Beta", 1)
    a.roles = { ["Ana Alpha"] = "tank" }
    a.de = "Abe Alpha"
    -- the move itself
    local ok, other = NS.MoveMember(a, b, "Ada Alpha")
    Check(ok == true and other == nil and a.members["Ada Alpha"] == nil and b.members["Ada Alpha"] == "MAGE" and a.former["Ada Alpha"] == "MAGE"
        and NS.SlotOf(b, "Ada Alpha") == nil, "move: a member goes to the other group's bench with their class, and stays in the first one's history")
    ok, other = NS.MoveMember(a, b, "Ana Alpha", 1)
    Check(ok == true and other == "Bo Beta" and b.slots[1] == "Ana Alpha" and a.slots[1] == "Bo Beta" and a.members["Bo Beta"] == "ROGUE"
        and b.members["Bo Beta"] == nil and b.roles["Ana Alpha"] == "tank" and a.roles["Ana Alpha"] == nil and not (b.former and b.former["Ana Alpha"]),
        "move: onto a taken slot the two swap groups and places, and the role goes along")
    local no, why = NS.MoveMember(a, b, "Nobody Here")
    Check(no == false and why == nil and NS.MoveMember(a, a, "Abe Alpha") == false, "move: nobody by that name, or the same group, moves nothing")
    NS.AddMember(a, "Bea Beta", "DRUID")
    no, why = NS.MoveMember(a, b, "Bea Beta")
    Check(no == false and why == "there" and a.members["Bea Beta"] == "DRUID" and b.members["Bea Beta"] == "DRUID", "move: a player both groups have stays where they are")
    NS.PlaceMember(b, "Bea Beta", 2)
    ok, other = NS.MoveMember(a, b, "Bo Beta", 2)
    Check(ok == true and other == nil and b.slots[2] == "Bo Beta" and NS.SlotOf(b, "Bea Beta") == nil and b.members["Bea Beta"] == "DRUID"
        and a.members["Bea Beta"] == "DRUID", "move: one who is in both groups isn't swapped across, they go to the bench")
    NS.RemoveMember(a, "Bea Beta")
    FlushTimers()

    -- the view
    NS.ShowMembers(a)
    FlushTimers()
    local parts = select(6, NS.MembersState())
    Check(parts.compare ~= nil and parts.compare:IsVisible() and not NS.CompareShown() and NS.CompareState() == nil, "compare: the Groups tab has a Compare groups button")
    TIP = {}
    parts.compare:GetScript("OnEnter")(parts.compare)
    Check(table.concat(TIP, " | "):find("side by side", 1, true), "compare: with a tooltip")
    TIP = nil
    parts.compare:Click("LeftButton")
    FlushTimers()
    local pane, sides = NS.CompareState()
    Check(NS.CompareShown() and pane:IsVisible() and sides[1].g == a and sides[2].g ~= nil and sides[2].g ~= a and not parts.list:IsVisible()
        and not parts.pick:IsVisible(), "compare: it shows two groups in place of the group's own page")
    NS.ShowCompare(a, b)
    FlushTimers()
    local L, R = sides[1], sides[2]
    Check(L.g == a and R.g == b and db.compare[1] == a.id and db.compare[2] == b.id and L.dd.text:GetText():find("Cmp A", 1, true)
        and R.dd.text:GetText():find("Cmp B", 1, true), "compare: the two groups asked for, each named over its side")
    Check(L.boxes[1]:IsShown() and L.boxes[2]:IsShown() and L.boxes[3] == nil and L.slots[2].text:GetText():find("Abe Alpha", 1, true)
        and L.slots[1].text:GetText():find("empty", 1, true) and R.slots[1].text:GetText():find("Ana Alpha", 1, true) and R.slots[2].name == "Bo Beta"
        and R.boxes[1].count:GetText() == "2/5" and R.boxes[1].title:GetText() == "Group 1", "compare: each side has its group's layout")
    Check(#R.list.data == 2 and R.list.data[1].name == "Ada Alpha" and R.list.rows[1].text:GetText():find("Ada Alpha", 1, true)
        and R.benchHead:GetText() == "Bench  |cff8888882|r" and #L.list.data == 0 and L.count:GetText() == "1 members, 1 in the layout"
        and R.count:GetText() == "4 members, 2 in the layout", "compare: and its bench, with the counts (" .. tostring(R.count:GetText()) .. ")")
    Check(R.roles:GetText():find("In the layout, 2 of 10", 1, true) and R.classes:GetText():find("Warrior|r 1", 1, true)
        and R.classes:GetText():find("Rogue|r 1", 1, true) and R.buffs.text:GetText():find("%d+/%d+"),
        "compare: roles, classes and what it brings, counted like on the group's page (" .. tostring(R.buffs.text:GetText()) .. ")")
    TIP = {}
    R.buffs:GetScript("OnEnter")(R.buffs)
    Check(TIP[1] == "Cmp B" and #TIP >= 3, "compare: hovering what it brings lists what is missing (" .. #TIP .. " lines)")
    TIP = {}
    R.slots[1]:GetScript("OnEnter")(R.slots[1])
    Check(TIP[1] and TIP[1]:find("Ana Alpha", 1, true) and table.concat(TIP, " | "):find("in either group", 1, true), "compare: a player's tooltip says where they can be dragged")
    TIP = nil

    local function Over(f, on) rawset(f, "IsMouseOver", on and function() return true end or nil) end
    local function Drag(from, onto)
        from:GetScript("OnDragStart")(from)
        if onto then Over(onto, true) end
        from:GetScript("OnDragStop")(from)
        if onto then Over(onto, false) end
        FlushTimers()
    end
    PRINTED = {}
    Drag(L.slots[2], R.slots[3])
    Check(b.slots[3] == "Abe Alpha" and b.members["Abe Alpha"] == "PRIEST" and a.members["Abe Alpha"] == nil and a.de == nil
        and R.slots[3].name == "Abe Alpha" and L.slots[2].name == nil and table.concat(PRINTED, " | "):find("moved to Cmp B.", 1, true),
        "compare: dragged onto a free slot of the other group, the player moves there (" .. table.concat(PRINTED, " | ") .. ")")
    Drag(R.list.rows[1], L.frame)
    Check(a.members["Ada Alpha"] == "MAGE" and b.members["Ada Alpha"] == nil and NS.SlotOf(a, "Ada Alpha") == nil and #L.list.data == 1
        and L.list.data[1].name == "Ada Alpha" and #R.list.data == 1, "compare: dropped anywhere else on the other group, they go to its bench")
    PRINTED = {}
    Drag(L.list.rows[1], R.slots[1])
    Check(b.slots[1] == "Ada Alpha" and a.members["Ana Alpha"] == "WARRIOR" and b.members["Ana Alpha"] == nil and NS.SlotOf(a, "Ana Alpha") == nil
        and a.roles["Ana Alpha"] == "tank" and table.concat(PRINTED, " | "):find("Ana Alpha|r to Cmp A.", 1, true),
        "compare: dropped on a taken slot, the two swap groups (" .. table.concat(PRINTED, " | ") .. ")")
    Drag(L.list.rows[1], L.slots[4])
    Check(a.slots[4] == "Ana Alpha" and L.slots[4].name == "Ana Alpha" and #L.list.data == 0, "compare: inside a group, the bench to a slot places them")
    Drag(L.slots[4], L.frame)
    Check(a.slots[4] == "Ana Alpha", "compare: dropped on their own group away from a slot or the bench, nothing happens")
    Drag(L.slots[4], L.list)
    Check(NS.SlotOf(a, "Ana Alpha") == nil and #L.list.data == 1 and a.members["Ana Alpha"] == "WARRIOR", "compare: a slot to their own bench takes them out of the layout")
    Drag(R.slots[1], nil)
    Check(b.slots[1] == "Ada Alpha", "compare: let go over nothing, nothing happens")
    -- a copy: in both groups afterwards
    ok, other = NS.CopyMember(a, b, "Ana Alpha")
    Check(ok == true and a.members["Ana Alpha"] == "WARRIOR" and b.members["Ana Alpha"] == "WARRIOR" and a.roles["Ana Alpha"] == "tank"
        and b.roles["Ana Alpha"] == "tank" and NS.SlotOf(b, "Ana Alpha") == nil and not (a.former and a.former["Ana Alpha"] and a.members["Ana Alpha"] == nil),
        "copy: a member is added to the other group too, with class and role, and stays in the first")
    no, why = NS.CopyMember(a, b, "Ana Alpha")
    Check(no == false and why == "there" and NS.CopyMember(a, b, "Nobody Here") == false and NS.CopyMember(a, a, "Ana Alpha") == false,
        "copy: not twice, not nobody, not into the same group")
    a.specs = a.specs or {}
    a.specs["Ana Alpha"] = { "one", "two" }
    NS.RemoveMember(b, "Ana Alpha")
    NS.CopyMember(a, b, "Ana Alpha", 1)
    Check(b.slots[1] == "Ana Alpha" and NS.SlotOf(b, "Ada Alpha") == nil and b.members["Ada Alpha"] == "MAGE" and a.members["Ada Alpha"] == nil
        and b.specs["Ana Alpha"] ~= a.specs["Ana Alpha"] and b.specs["Ana Alpha"][2] == "two",
        "copy: onto a taken slot, whoever stood there goes to that group's bench; a spec pair is the copy's own")
    a.specs["Ana Alpha"] = nil
    NS.RemoveMember(b, "Ana Alpha")
    NS.PlaceMember(b, "Ada Alpha", 1)
    FlushTimers()
    local wasCtrl = IsControlKeyDown
    IsControlKeyDown = function() return true end
    PRINTED = {}
    Drag(L.list.rows[1], R.slots[4])
    Check(b.slots[4] == "Ana Alpha" and a.members["Ana Alpha"] == "WARRIOR" and #L.list.data == 1 and R.slots[4].name == "Ana Alpha"
        and table.concat(PRINTED, " | "):find("copied to Cmp B.", 1, true), "compare: dropped with Ctrl held, the player is copied (" .. table.concat(PRINTED, " | ") .. ")")
    PRINTED = {}
    Drag(L.list.rows[1], R.slots[5])
    Check(b.slots[5] == nil and table.concat(PRINTED, " | "):find("is already in Cmp B", 1, true), "compare: one who is in both groups already isn't copied again")
    IsControlKeyDown = wasCtrl
    NS.RemoveMember(b, "Ana Alpha")
    FlushTimers()
    TIP = {}
    L.list.rows[1]:GetScript("OnEnter")(L.list.rows[1])
    Check(table.concat(TIP, " | "):find("Ctrl-drag to the other group to copy.", 1, true), "compare: the tooltip says how to copy")
    TIP = nil
    -- the menus
    L.list.rows[1]:Click("LeftButton")
    Check(FindMenu():IsShown() and #FindMenu().data == 3 and FindMenu().data[1].label == "Move to Cmp B" and FindMenu().data[2].label == "Copy to Cmp B"
        and FindMenu().data[3].value == "place", "compare: a click on a player has Move to and Copy to the other group")
    FindMenu().onPick("place")
    FlushTimers()
    Check(a.slots[1] == "Ana Alpha", "compare: or puts them in the first free slot")
    L.slots[1]:Click("RightButton")
    Check(FindMenu().data[3].value == "unplace", "compare: a placed one can be taken out of the layout")
    FindMenu().onPick("copy")
    FlushTimers()
    Check(b.members["Ana Alpha"] == "WARRIOR" and a.slots[1] == "Ana Alpha" and NS.SlotOf(b, "Ana Alpha") == nil, "compare: Copy to puts them on the other group's bench as well")
    NS.RemoveMember(b, "Ana Alpha")
    FlushTimers()
    L.slots[1]:Click("RightButton")
    FindMenu().onPick("move")
    FlushTimers()
    Check(b.members["Ana Alpha"] == "WARRIOR" and a.members["Ana Alpha"] == nil and NS.SlotOf(b, "Ana Alpha") == nil and b.roles["Ana Alpha"] == "tank",
        "compare: Move to sends them to the other group's bench")
    R.slots[5]:Click("LeftButton")
    local names = {}
    for i, it in ipairs(FindMenu().data) do names[i] = it.value end
    Check(table.concat(names, ","):find("Ana Alpha", 1, true) and table.concat(names, ","):find("Bea Beta", 1, true), "compare: an empty slot lists that group's bench")
    FindMenu().onPick("Ana Alpha")
    FlushTimers()
    Check(b.slots[5] == "Ana Alpha" and R.slots[5].name == "Ana Alpha", "compare: and a pick places them")
    Check(Count(a.members) == 0 and L.roles:GetText() == "" and L.buffs.text:GetText() == "" and L.count:GetText() == "0 members, 0 in the layout",
        "compare: a group with nobody left is an empty layout")
    -- a new member, typed over a bench: onto that group's bench
    local function TypeIn(box, text)
        box:SetText(text)
        box:GetScript("OnTextChanged")(box)
        return select(4, NS.MembersState())
    end
    Check(L.add ~= nil and R.add ~= nil and L.add:IsVisible() and L.add.hint:IsShown() and L.add.hint:GetText() == "Add a player",
        "compare: over each bench is a box to add a player")
    local sugs = TypeIn(L.add, "mira")
    local who = sugs[1] and sugs[1].name
    Check(parts.sugPop:IsShown() and who ~= nil and not L.add.hint:IsShown() and (parts.sugPop:GetPoint(1)) == "TOPLEFT"
        and select(2, parts.sugPop:GetPoint(1)) == L.add, "compare: typing there lists the names that fit, under that box (" .. tostring(who) .. ")")
    parts.sugList.rows[1]:Click("LeftButton")
    FlushTimers()
    Check(who and a.members[who] ~= nil and b.members[who] == nil and NS.SlotOf(a, who) == nil and #L.list.data == 1 and L.list.data[1].name == who
        and L.add:GetText() == "" and not parts.sugPop:IsShown(), "compare: a pick adds them to that group, on its bench")
    sugs = TypeIn(R.add, "mira")
    Check(sugs[1] and sugs[1].name == who and (parts.sugPop:GetPoint(1)) == "TOPRIGHT" and select(2, parts.sugPop:GetPoint(1)) == R.add,
        "compare: the right group's box lists them for that group, opening to the left")
    R.add:GetScript("OnEnterPressed")(R.add)
    FlushTimers()
    Check(who and b.members[who] ~= nil and NS.SlotOf(b, who) == nil and R.add:GetText() == "", "compare: Enter adds the one name left to the right group")
    WHO = {}
    WHOQ = nil
    TypeIn(L.add, "zzyx")
    L.add:GetScript("OnEnterPressed")(L.add)
    Check(WHOQ == "zzyx" and parts.sugPop:IsShown() and parts.sugPop.note:GetText() == "Looking up with /who...", "compare: an unknown name is looked up with /who from there too")
    FireEvent("WHO_LIST_UPDATE")
    Check(parts.sugPop.note:GetText():find("found nobody online", 1, true) and a.members["Zzyx"] == nil, "compare: and the answer shows under that box")
    L.add:GetScript("OnEnterPressed")(L.add)
    FlushTimers()
    Check(a.members["Zzyx"] == false and a.unsure["Zzyx"] and b.members["Zzyx"] == nil and L.add:GetText() == "", "compare: Enter again keeps the name as typed, in that group")
    NS.RemoveMember(a, "Zzyx")
    FlushTimers()
    -- the group the other side shows: the two change sides
    L.dd:Click("LeftButton")
    FindMenu().onPick(b.id)
    FlushTimers()
    Check(L.g == b and R.g == a and db.compare[1] == b.id and db.compare[2] == a.id and L.slots[5].name == "Ana Alpha", "compare: picking the other side's group swaps the sides")
    -- closing it
    pane.close:Click("LeftButton")
    FlushTimers()
    Check(not NS.CompareShown() and not pane:IsVisible() and parts.list:IsVisible() and parts.pick:IsVisible() and select(2, NS.MembersState()) == b,
        "compare: Close compare goes back to the left group's page")
    local pbox = select(5, NS.MembersState())
    pbox:SetText("zq")
    pbox:GetScript("OnTextChanged")(pbox)
    Check(parts.sugPop:IsShown() and select(2, parts.sugPop:GetPoint(1)) == pbox and (parts.sugPop:GetPoint(1)) == "TOPLEFT",
        "compare: back on the page, its own box has the matches again")
    pbox:GetScript("OnEscapePressed")(pbox)
    -- a group deleted while it is compared
    NS.ShowCompare(a, b)
    FlushTimers()
    NS.DeleteGroup(b.id)
    FlushTimers()
    Check(NS.CompareShown() and sides[1].g == a and sides[2].g ~= nil and sides[2].g ~= b and sides[2].g ~= a, "compare: a deleted group's side takes another group")
    NS.CloseCompare()
    NS.DeleteGroup(a.id)
    db.compare = nil
    FlushTimers()
    NS.SetViewGroup(wasView.id)
    NS.SetViewAll(wasAll)
    FlushTimers()
    if not wasShown then LootLedgerFrame:Hide() end
end)()

-- the pinned list's roll lines: what each player has had this phase, by raid group
;(function()
    local wasPinned, wasCount = LootLedgerDB.masterPinShown, LootLedgerDB.countOffSpec
    local ga, gb, gc = NS.NewGroup("Hist A"), NS.NewGroup("Hist B"), NS.NewGroup("Hist C")
    ga.phases = { { name = "Phase 1", t = 0 }, { name = "Phase 2", t = NOW - 5 * 86400 } }
    local seq = 0
    local function Drop(name, who, more)
        seq = seq + 1
        local e = { item = 72000 + seq, name = name, q = 4, n = 1, to = who, cls = "MAGE", how = "roll", src = "trash" }
        for k, v in pairs(more or {}) do e[k] = v end
        return e
    end
    local function Run(g, ago, drops)
        local r = NS.NewRun({ group = g.id, inst = "Hist Hall", kind = "raid" })
        r.start = NOW - ago
        r.last = r.start
        for i, e in ipairs(drops) do
            e.t = r.start + i
            r.loot[i] = e
        end
        return r
    end
    local runs = {
        Run(ga, 10 * 86400, { Drop("Old Phase Staff", "Hista One") }),
        Run(ga, 3 * 86400, { Drop("Ember Robe", "Hista One"), Drop("Ash Wand", "Hista One", { spec = "os" }), Drop("Dusted Ring", "Hista One", { tag = "de" }),
            Drop("Sack of Trash", "Hista One", { tag = "bank" }), Drop("Other Hat", "Hista Two") }),
        Run(ga, 2 * 86400, { Drop("Cinder Belt", "Hista One") }),
        Run(gb, 4 * 86400, { Drop("Tide Cloak", "Hista One") }),
    }
    -- who was at which session
    runs[1].roster = { ["Hista One"] = "MAGE", ["Hista Two"] = "MAGE" }
    runs[2].roster = { ["Hista One"] = "MAGE" }
    runs[3].roster = { ["Hista One"] = "MAGE", ["Hista Two"] = false }
    runs[4].roster = { ["Hista Two"] = "MAGE" }
    NS.Changed()
    FlushTimers()
    local function At(name, g)
        for i, a in ipairs(NS.Attendance(name)) do
            if a.g == g then return a, i end
        end
    end
    local function Piece(text, i)
        local n = 0
        for part in (text or ""):gmatch("[^+]+") do
            n = n + 1
            if n == i then return part end
        end
    end
    local oa, ia = At("Hista One", ga)
    local ob, ib = At("Hista One", gb)
    Check(oa and ob and ib == ia + 1 and oa.n == 2 and oa.of == 2 and oa.all == 3 and oa.allOf == 3 and oa.was[1] == true and oa.was[2] == true
        and oa.phase == "Phase 2" and oa.last == runs[3].start and ob.n == 0 and ob.of == 1 and ob.all == 0 and ob.was[1] == false and ob.last == nil,
        "sessions: a player's sessions of each raid group's phase that is on, and of every phase, by who is in the roster")
    local ta, tb = At("Hista Two", ga), At("Hista Two", gb)
    Check(ta.n == 1 and ta.of == 2 and ta.was[1] == false and ta.was[2] == true and ta.all == 2 and tb.n == 1 and tb.of == 1
        and At("Hista One", gc) == nil and #NS.Attendance("Hista Two") == #NS.Attendance("Hista Nobody"),
        "sessions: each player their own, a group for everybody in the same place; a group with no session isn't listed")
    local text, any = NS.AttendText("Hista One")
    local none, noneAny = NS.AttendText("Hista Nobody")
    Check(Piece(text, ia) == "2" and Piece(text, ib) == "0" and any == true and Piece(none, ia) == "0" and Piece(none, ib) == "0" and noneAny == false,
        "sessions: as numbers with a plus between them, a number for each group (" .. tostring(text) .. ")")
    local sets = NS.PhaseLoot("Hista One")
    Check(#sets == 2 and sets[1].g == ga and sets[1].phase == "Phase 2" and sets[1].n == 3 and #sets[1].loot == 3 and sets[1].loot[1].e.name == "Ember Robe"
        and sets[1].loot[3].e.name == "Cinder Belt" and sets[2].g == gb and sets[2].n == 1 and sets[2].phase == "Phase 1",
        "phase loot: a player's loot of each raid group's phase that is on, most first; not an earlier phase's, nor what was disenchanted or is the trash holder's")
    Check(#NS.PhaseLoot("Hista Two") == 1 and #NS.PhaseLoot("Hista Nobody") == 0, "phase loot: each player their own; none is none")
    NS.SetCountsOffSpec(false)
    FlushTimers()
    sets = NS.PhaseLoot("Hista One")
    Check(sets[1].n == 2 and #sets[1].loot == 3, "phase loot: off spec is listed, and counted only while it counts")
    -- on a roll's line of the pinned list
    local held = Drop("Roll Me Blade", NS.Me())
    held.t = NOW - 30
    runs[3].loot[#runs[3].loot + 1] = held
    local p = NS.ListFromLog(runs[3], held)
    p.rolls = { { name = "Hista One", pick = "Main spec", n = 91, hi = 100 }, { name = "Hista Nobody", pick = "Main spec", n = 40, hi = 100 } }
    p.open = true
    NS.ShowMasterPin(true)
    NS.RefreshMasterPin()
    local pinWin, pl = NS.MasterPin()
    local function Line(name)
        for i, x in ipairs(pl.data) do
            if x.of == p and x.r and x.r.name == name then return pl.rows[i] end
        end
    end
    local one, nobody = Line("Hista One"), Line("Hista Nobody")
    local cells = one.parts.hist
    Check(pinWin:GetWidth() == 1040 + 36 and #cells == 2 and cells[1]:IsShown() and cells[1].name:GetText() == "Hist A" and cells[1].count:GetText() == "2 loot"
        and cells[2]:IsShown() and cells[2].name:GetText() == "Hist B" and cells[2].count:GetText() == "1 loot" and one.parts.histNote:GetText() == "",
        "pin: a roll's line names the raid groups the player has loot from, with the count under each")
    Check(not nobody.parts.hist[1]:IsShown() and not nobody.parts.hist[2]:IsShown() and nobody.parts.histNote:GetText():find("no loot this phase", 1, true),
        "pin: a player with none says so")
    local itemRow
    for i, x in ipairs(pl.data) do
        if x == p then itemRow = pl.rows[i] end
    end
    Check(itemRow and not itemRow.parts.hist[1]:IsShown() and itemRow.parts.histNote:GetText() == "", "pin: the item's own line has no such cells")
    -- the sessions they were at, left of those
    local att, natt = one.parts.att, nobody.parts.att
    Check(att:IsShown() and att.name:GetText() == "Sessions" and att.count:GetText() == text and natt:IsShown() and natt.count:GetText() == "|cffff8040" .. none .. "|r"
        and not itemRow.parts.att:IsShown(), "pin: a roll's line has the sessions the player was at; orange for one who was at none; not on the item's line")
    TIP = {}
    att:GetScript("OnEnter")(att)
    local atip = table.concat(TIP, " | ")
    local tick, cross = "ReadyCheck-Ready:12|t", "ReadyCheck-NotReady:12|t"
    Check(TIP[1]:find("Hista One", 1, true) and TIP[2] == "Sessions attended" and atip:find("Hist A = 2 of 2 | ", 1, true)
        and atip:find(tick .. "|TInterface\\RaidFrame\\" .. tick .. " | Phase 2. All phases: 3 of 3.", 1, true)
        and atip:find("Hist B = 0 of 1 | |TInterface\\RaidFrame\\" .. cross, 1, true) and atip:find("A mark for each session, oldest first.", 1, true)
        and atip:find("Last session: " .. date("%d %b", runs[3].start) .. ", Hist A", 1, true) and not atip:find("Not in any session", 1, true),
        "pin: hovering the sessions lists them by group, a mark for each (" .. atip .. ")")
    TIP = {}
    natt:GetScript("OnEnter")(natt)
    atip = table.concat(TIP, " | ")
    Check(atip:find("Hist A = 0 of 2", 1, true) and atip:find("Not in any session logged here.", 1, true) and not atip:find("Last session", 1, true),
        "pin: and says so for a player who was at none (" .. atip .. ")")
    TIP = nil
    -- the Loot master tab's list of rolls has them after the roll
    local _, mlist, mrolls = NS.MasterState()
    if mlist then
        mlist.selected = p
        NS.RefreshMaster()
        local row, nrow
        for i, r in ipairs(mrolls.data) do
            if r.name == "Hista One" then row = mrolls.rows[i] end
            if r.name == "Hista Nobody" then nrow = mrolls.rows[i] end
        end
        TIP = {}
        if row then row:GetScript("OnEnter")(row) end
        atip = table.concat(TIP, " | ")
        TIP = nil
        Check(row and nrow and row.text:GetText():find("|cff999999(" .. text .. ")|r", 1, true) and nrow.text:GetText():find("|cffff8040(" .. none .. ")|r", 1, true)
            and atip:find("Hista One", 1, true) and atip:find("Hist A = 2 of 2", 1, true) and atip:find("Click to name the winner.", 1, true),
            "tab: a roll has the sessions after it, and the same list on hovering it (" .. atip .. ")")
    end
    -- a session more counts at once
    runs[4].roster["Hista One"] = "MAGE"
    NS.Changed()
    FlushTimers()
    NS.RefreshMasterPin()
    Check(Piece(Line("Hista One").parts.att.count:GetText(), ib) == "1", "pin: the numbers follow the sessions' rosters")
    runs[4].roster["Hista One"] = nil
    NS.Changed()
    FlushTimers()
    NS.RefreshMasterPin()
    TIP = {}
    cells[1]:GetScript("OnEnter")(cells[1])
    local tip = table.concat(TIP, " | ")
    Check(TIP[1]:find("Hista One", 1, true) and TIP[2] == "Hist A = Phase 2" and TIP[3]:find("item 72007", 1, true) and TIP[4]:find("item 72003", 1, true)
        and TIP[4]:find("off spec", 1, true) and TIP[5]:find("item 72002", 1, true) and not TIP[5]:find("off spec", 1, true)
        and tip:find("2 of them counted: off spec isn't.", 1, true)
        and not tip:find("72001", 1, true) and not tip:find("72004", 1, true) and not tip:find("72005", 1, true) and not tip:find("72008", 1, true),
        "pin: hovering a group shows that loot, the newest first (" .. tip .. ")")
    TIP = nil
    NS.SetCountsOffSpec(true)
    FlushTimers()
    Check(Line("Hista One").parts.hist[1].count:GetText() == "3 loot", "pin: the count follows Count off spec")
    -- more groups than cells: the rest share the last one
    runs[#runs + 1] = Run(gc, 86400, { Drop("Gale Boots", "Hista One") })
    FlushTimers()
    NS.RefreshMasterPin()
    cells = Line("Hista One").parts.hist
    TIP = {}
    cells[2]:GetScript("OnEnter")(cells[2])
    tip = table.concat(TIP, " | ")
    Check(cells[1].name:GetText() == "Hist A" and cells[2].name:GetText() == "2 other groups" and cells[2].count:GetText() == "2 loot"
        and tip:find("Hist B = Phase 1", 1, true) and tip:find("item 72008", 1, true) and tip:find("Hist C = Phase 1", 1, true) and tip:find("item 72010", 1, true)
        and not tip:find("Hist A", 1, true),
        "pin: with more groups than fit, the last cell is the others together (" .. tip .. ")")
    TIP = nil
    -- a click on a cell is a click on the line
    cells[1]:Click("LeftButton")
    FlushTimers()
    Check(p.winner == "Hista One" and held.to == "Hista One", "pin: a click on a group's cell names the winner, as anywhere on the line")
    -- as it was
    for i, y in ipairs(NS.Pending()) do
        if y == p then table.remove(NS.Pending(), i) break end
    end
    for _, r in ipairs(runs) do NS.DeleteRun(r) end
    NS.DeleteGroup(ga.id)
    NS.DeleteGroup(gb.id)
    NS.DeleteGroup(gc.id)
    LootLedgerDB.countOffSpec = wasCount
    NS.ShowMasterPin(wasPinned and true or false)
    NS.Changed()
    FlushTimers()
    Check(#NS.PhaseLoot("Hista One") == 0, "phase loot: gone with its sessions")
    Check(At("Hista One", ga) == nil and At("Hista One", gb) == nil, "sessions: gone with them too")
    SENT, SAID, PRINTED = {}, {}, {}
end)()

---------------------------------------------------------
--  A session sent to another LootLedger user (Share.lua)
---------------------------------------------------------
;(function()
    local wasChat, wasInsert, wasActive, wasOpen, wasShift = C_ChatInfo, ChatEdit_InsertLink, ChatEdit_GetActiveWindow, ChatFrame_OpenChat, IsShiftKeyDown
    local wasGroupDays = LootLedgerDB.groupDays
    LootLedgerDB.groupDays = false
    local MAIL, RESULTS, LOCKED = {}, {}, false
    C_ChatInfo = {
        SendAddonMessage = function(prefix, msg, channel, to)
            local res = table.remove(RESULTS, 1)
            if res == nil or res == 0 then MAIL[#MAIL + 1] = { prefix = prefix, msg = msg, channel = channel, to = to } end
            return res
        end,
        RegisterAddonMessagePrefix = function() end,
        InChatMessagingLockdown = function() return LOCKED end,
    }
    local TYPED, ACTIVE, OPENED = {}, nil, {}
    function ChatEdit_GetActiveWindow() return ACTIVE end
    function ChatEdit_InsertLink(text)
        if not ACTIVE then return false end
        TYPED[#TYPED + 1] = text
        return true
    end
    function ChatFrame_OpenChat(text) OPENED[#OPENED + 1] = text end
    local function From(who, msg) FireEvent("CHAT_MSG_ADDON", "LootLedgerShare", msg, "WHISPER", who) end
    local function Printed(text)
        for _, line in ipairs(PRINTED) do
            if line:find(text, 1, true) then return true end
        end
        return false
    end

    -- a raid night to send
    NOW = NOW + 86400
    local g = NS.NewGroup("Share Team")
    local run = NS.NewRun({ group = g.id, inst = "Hyjal Summit", map = 2981, kind = "raid" })
    run.roster = { ["Ann One"] = "MAGE", ["Bea Two"] = "PRIEST", ["Cid Three"] = false, [NS.Me()] = "DRUID" }
    run.bosses[1] = { id = 3337, name = "Bandalar, Summit Guardian", t = NOW + 600 }
    run.bosses[2] = { name = "Old Gloomlurker", t = NOW + 1200, lone = true, npc = 250070, rare = true }
    run.note = "second group"
    run.lock, run.reset, run.guids = 777, NOW + 9999, { ["Creature-0-1-2981-1-250081-00"] = 1 }
    local won = { t = NOW + 610, item = 278215, link = "|cnIQ4:|Hitem:278215::::::::60:1484:::::::::|h[Drape of the Black Thorn]|h|r", q = 4, n = 1,
        to = "Ann One", cls = "MAGE", how = "roll", roll = 88, pick = "Main spec", src = "boss", boss = 1, pid = 44,
        rolls = { { name = "Ann One", pick = "Main spec", n = 88 }, { name = "Bea Two", pick = "Off spec", n = 97 } }, passed = { "Cid Three", "Dee Four" } }
    local sent = { t = NOW + 1210, item = 278205, link = L(4, 278205, "Longwatch Handguards"), q = 4, n = 1, to = "Bea Two", cls = "PRIEST",
        how = "ml", src = "boss", boss = 2, tag = "de", moved = "Ann One", hand = true, spec = "os" }
    local mat = { t = NOW + 1300, item = 14344, link = "|cff0070dd|Hitem:14344:0:0:0:0:0:-5:77:60:1484|h[Large Brilliant Shard]|h|r", q = 3, n = 3,
        to = "Bea Two", cls = "PRIEST", how = "loot", src = "trash", gear = false, mob = "Summit Watcher" }
    run.loot = { won, sent, mat }
    for i = 1, 40 do
        run.loot[#run.loot + 1] = { t = NOW + 1300 + i, item = 14047, link = L(1, 14047, "Runecloth"), q = 1, n = 1 + i % 3,
            to = i % 2 == 0 and "Ann One" or "Cid Three", how = "loot", src = "trash" }
    end
    run.last = NOW + 1400
    NS.Changed()
    FlushTimers()

    -- written out and read back
    local text = NS.PackRun(run)
    local copy, why = NS.UnpackRun(text)
    Check(type(text) == "string" and not text:find("[|\n]") and copy ~= nil and why == nil, "share: a session is written as one line of plain fields and read back")
    Check(copy.inst == "Hyjal Summit" and copy.map == 2981 and copy.kind == "raid" and copy.start == run.start and copy.last == run.last
        and copy.note == "second group" and copy.tag == "Share Team" and copy.char == NS.Me(), "share: the session's own facts come through, with the group tag it had")
    Check(copy.reset == nil and next(copy.guids) == nil and copy.id == nil and copy.group == nil and copy.share == nil,
        "share: what belongs to the sender's own game stays behind (session number, group, reset time)")
    Check(copy.lock == 777, "share: the raid's lockout number comes along, to tell the same raid by")
    Check(copy.roster["Ann One"] == "MAGE" and copy.roster["Cid Three"] == false and copy.roster["Dee Four"] == nil and copy.roster[NS.Me()] == "DRUID",
        "share: the roster with its classes; somebody who only passed is not in it")
    Check(#copy.bosses == 2 and copy.bosses[1].id == 3337 and copy.bosses[1].name == "Bandalar, Summit Guardian" and copy.bosses[1].t == NOW + 600
        and copy.bosses[2].lone == true and copy.bosses[2].npc == 250070 and copy.bosses[2].rare == true and copy.bosses[2].id == nil, "share: the kills")
    local c1, c2, c3 = copy.loot[1], copy.loot[2], copy.loot[3]
    Check(#copy.loot == 43 and c1.item == 278215 and c1.to == "Ann One" and c1.cls == "MAGE" and c1.how == "roll" and c1.roll == 88 and c1.pick == "Main spec"
        and c1.src == "boss" and c1.boss == 1 and c1.t == NOW + 610 and c1.q == 4 and c1.n == 1 and c1.pid == nil, "share: a drop, who got it and how")
    Check(#c1.rolls == 2 and c1.rolls[2].name == "Bea Two" and c1.rolls[2].pick == "Off spec" and c1.rolls[2].n == 97
        and #c1.passed == 2 and c1.passed[2] == "Dee Four", "share: the rolls and passes of a drop")
    Check(c1.spec == "ms" and c2.spec == "os", "share: main spec or off spec is sent as it counted for the sender")
    Check(c2.tag == "de" and c2.moved == "Ann One" and c2.hand == true and c2.boss == 2 and c2.how == "ml", "share: marks set by hand")
    Check(c3.gear == false and c3.n == 3 and c3.src == "trash" and c3.boss == nil and c3.mob == "Summit Watcher", "share: trash, counts, and what is not gear")
    Check(c1.link == "|cffa335ee|Hitem:278215:::::::|h[Drape of the Black Thorn]|h|r" and NS.ItemName(c1) == "Drape of the Black Thorn",
        "share: the link is built again from the item's number, quality and name (" .. tostring(c1.link) .. ")")
    Check(c3.link == "|cff0070dd|Hitem:14344:0:0:0:0:0:-5:77|h[Large Brilliant Shard]|h|r", "share: a suffix stays, the looter's level does not (" .. tostring(c3.link) .. ")")
    Check(#text < 1400, "share: 43 drops are about a kilobyte (" .. #text .. ")")

    -- what can't be trusted
    Check(NS.UnpackRun("hello") == nil and NS.UnpackRun(text:sub(1, #text - 20)) == nil and NS.UnpackRun(nil) == nil and NS.UnpackRun("") == nil,
        "share: anything that is not a whole session is refused")
    local newer = text:gsub("^LLS\t2\t", "LLS\t3\t")
    Check(select(2, NS.UnpackRun(newer)) == "newer", "share: one written by a later LootLedger says so")
    run.lock = nil
    local older = NS.UnpackRun((NS.PackRun(run):gsub("^LLS\t2\t", "LLS\t1\t")))
    run.lock = 777
    Check(older ~= nil and older.lock == nil and #older.loot == 43, "share: one written by 0.88.0, without the lockout number, is still read")
    local nasty = NS.UnpackRun((text:gsub("Drape of the Black Thorn", "Drape|TInterface\\Icons\\x:999|t")))
    Check(nasty ~= nil and not nasty.loot[1].link:find("|T", 1, true) and select(2, nasty.loot[1].link:gsub("|", "")) == 5,
        "share: escape codes in what was sent are taken out")
    local toks = {}
    for part in (text .. "\t"):gmatch("(.-)\t") do toks[#toks + 1] = part end
    toks[#toks - 2] = "999" -- the last drop is its fields, t, item, to, how, n
    Check(NS.UnpackRun(table.concat(toks, "\t")) == nil, "share: a drop naming a player who is not in the list is refused")

    -- the link
    local link = NS.RunLinkText(run)
    local key = run.share
    Check(type(key) == "string" and #key == 8 and link == "[LootLedger: Hyjal Summit, " .. date("%d %b %H:%M", run.start) .. " - " .. key .. "]"
        and NS.RunLinkText(run) == link, "share: a session's chat text names it and carries its key, the same each time (" .. link .. ")")
    Check(NS.LinkRun(run, true) == false and #TYPED == 0 and #OPENED == 0, "share: a shift-click with no chat line open links nothing")
    Check(NS.LinkRun(run) == true and #OPENED == 1 and OPENED[1] == link, "share: Link in chat opens a chat line with it")
    ACTIVE = {}
    Check(NS.LinkRun(run, true) == true and TYPED[1] == link, "share: with a chat line open it goes into that line")
    TYPED = {}

    -- from the sessions list
    NOW = NOW + 7200
    local other = NS.NewRun({ group = g.id, inst = "Stratholme", map = 329, kind = "party" })
    NS.ShowHistory("loot")
    NS.SetViewGroup(g.id)
    FlushTimers()
    local _, _, _, hruns = NS.HistoryState()
    local runList
    for _, f in ipairs(ALL_FRAMES()) do
        if rawget(f, "data") == hruns and rawget(f, "rows") then runList = f end
    end
    local row = {}
    for i, r in ipairs(hruns) do row[r] = runList.rows[i] end
    row[other]:Click("LeftButton")
    FlushTimers()
    IsShiftKeyDown = function() return true end
    row[run]:Click("LeftButton")
    FlushTimers()
    Check(TYPED[1] == link and select(2, NS.HistoryState()) == other and #select(8, NS.HistoryState()) == 1,
        "share: Shift-click on a session while typing in chat links it, and selects nothing")
    ACTIVE, TYPED = nil, {}
    row[run]:Click("LeftButton")
    FlushTimers()
    Check(#TYPED == 0 and #select(8, NS.HistoryState()) == 2, "share: with no chat line open, Shift-click selects as before")
    IsShiftKeyDown = wasShift
    row[run]:Click("LeftButton")
    FlushTimers()
    row[run]:Click("RightButton")
    FlushTimers()
    local hasLink = false
    for _, item in ipairs(FindMenu().data) do
        if item.value == "link" and item.label == "Link in chat" then hasLink = true end
    end
    OPENED = {}
    FindMenu().onPick("link")
    Check(hasLink and OPENED[1] == link, "share: Link in chat is in a session's menu")
    OPENED = {}
    NS.linkButton:GetScript("OnClick")(NS.linkButton)
    Check(OPENED[1] == link, "share: and a button under the session")

    -- in a chat line
    local shown = { NS.ShareFilter(nil, "CHAT_MSG_RAID", "last night: " .. link .. " have a look", "Alice Dawn", "x") }
    Check(shown[1] == false and shown[2] == "last night: |Haddon:LootLedger:share:Alice_Dawn:" .. key .. "|h|cff66ccff[LootLedger: Hyjal Summit, "
        .. date("%d %b %H:%M", run.start) .. "]|r|h have a look" and shown[3] == "Alice Dawn" and shown[4] == "x",
        "share: in chat the text is drawn as a link that names who wrote the line (" .. tostring(shown[2]) .. ")")
    Check(select("#", NS.ShareFilter(nil, "CHAT_MSG_RAID", "nothing here", "Alice Dawn")) == 1
        and select("#", NS.ShareFilter(nil, "CHAT_MSG_RAID", "[LootLedger: half", "Alice Dawn")) == 1, "share: other chat lines are left alone")
    local mine = select(2, NS.ShareFilter(nil, "CHAT_MSG_WHISPER_INFORM", link, "Alice Dawn"))
    Check(mine:find("share:.:" .. key, 1, true) ~= nil, "share: a whisper I sent is my line, not the other player's")

    -- a click: the session is asked for
    PRINTED = {}
    NS.ShareLinkClicked("addon:LootLedger:share:Alice_Dawn:" .. key, shown[2])
    local win, ask = NS.ShareState()
    Check(win == LootLedgerImport and win:IsShown() and ask.state == "wait" and ask.name == "Alice Dawn" and not win.grid:IsShown() and not win.import:IsShown()
        and win.status:GetText():find("Asking Alice Dawn", 1, true) and win.head:GetText():find("Hyjal Summit", 1, true),
        "share: a click opens the window, which says who is being asked")
    FlushTimers()
    Check(#MAIL == 1 and MAIL[1].prefix == "LootLedgerShare" and MAIL[1].channel == "WHISPER" and MAIL[1].to == "Alice Dawn" and MAIL[1].msg == "1\tQ\t" .. key,
        "share: the request is a whisper between the addons to whoever wrote the line")
    Check(ask.state == "wait", "share: still waiting a moment later")

    -- the other side: somebody asks me
    MAIL = {}
    From("Carl-Hill", "1\tQ\t" .. key)
    FlushTimers()
    local whole, okSize, okTo = {}, true, true
    for i, m in ipairs(MAIL) do
        local k, at, n, data = m.msg:match("^1\tD\t(%w+)\t(%d+)\t(%d+)\t(.*)$")
        if #m.msg > 255 or k ~= key or tonumber(at) ~= i or tonumber(n) ~= #MAIL then okSize = false end
        if m.to ~= "Carl-Hill" or m.channel ~= "WHISPER" then okTo = false end
        whole[i] = data or ""
    end
    Check(#MAIL >= 4 and okSize and okTo and table.concat(whole) == NS.PackRun(run) and Printed("to Carl Hill"),
        "share: asked with its key, the session goes back in numbered pieces that fit a message (" .. #MAIL .. " pieces)")
    local pieces = MAIL
    MAIL = {}
    From("Carl-Hill", "1\tQ\tnosuchkey")
    FlushTimers()
    Check(#MAIL == 1 and MAIL[1].msg == "1\tN\tnosuchkey", "share: a key no session has gets a no")
    MAIL = {}
    RESULTS = { 3 }
    From("Carl-Hill", "1\tQ\tnosuchkey")
    FlushTimers()
    Check(#MAIL == 1 and #RESULTS == 0, "share: a message the game holds back for going too fast is sent again")
    MAIL = {}

    -- the pieces arrive
    From("Mallory-Bad", pieces[1].msg)
    Check(ask.got == 0, "share: pieces from anybody but the player asked are ignored")
    From("Alice-Dawn", pieces[2].msg)
    Check(ask.got == 1 and ask.state == "wait" and win.status:GetText() == ("Receiving: 1 of %d"):format(#pieces), "share: the window counts the pieces")
    From("Alice-Dawn", pieces[2].msg)
    Check(ask.got == 1, "share: a piece twice counts once")
    for i, m in ipairs(pieces) do
        if i ~= 2 then From("Alice-Dawn", m.msg) end
    end
    local got = ask.run
    Check(ask.state == "ready" and got ~= nil and #got.loot == 43 and got.draft == true and win.grid:IsShown() and win.grid.run == got
        and win.import:IsShown() and not win.again:IsShown(),
        "share: all in, in any order: the session is shown as a grid to look over")
    Check(win.info:GetText():find("2 bosses", 1, true) and win.info:GetText():find("4 players", 1, true) and win.info:GetText():find("Share Team", 1, true)
        and win.head:GetText():find("Alice Dawn", 1, true), "share: with its bosses, drops, players and the tag it had (" .. win.info:GetText() .. ")")
    Check(ask.group == g.id and win.tag.text:GetText() == "Share Team", "share: a group of mine with the same name is offered as its tag")
    -- it is a raid I have a session of myself: merging is what is offered
    Check(ask.mode == "merge" and win.mode:IsShown() and win.mode.text:GetText():find("Merge into my session", 1, true) and win.import:GetText() == "Merge"
        and not win.tag:IsShown() and not win.keep:IsShown(), "merge: a raid I have a session of is offered as a merge into it")
    Check(win.warn:GetText():find("The same raid as your session", 1, true) and win.warn:GetText():find("the same lockout", 1, true)
        and win.warn:GetText():find("adds 0 drops and 0 kills; 43 are the same in both; 0 are written down differently.", 1, true),
        "merge: the window says what tells it is the same raid and what merging would do (" .. win.warn:GetText() .. ")")
    win.mode:GetScript("OnClick")(win.mode)
    Check(#FindMenu().data == 2 and FindMenu().data[2].value == "new", "merge: or it can be a session of its own")
    FindMenu().onPick("new")
    Check(ask.mode == "new" and win.import:GetText() == "Import" and win.tag:IsShown() and win.warn:GetText():find("its loot counts twice", 1, true),
        "merge: as a session of its own the window warns that the loot counts twice")
    local before = #NS.AllRuns()
    Check(before == #LootLedgerDB.runs and got.id == nil and not Printed("imported"), "share: nothing is in the loot history yet")

    -- import
    ask.group = NS.PICKUP
    win.tag:Refresh()
    PRINTED = {}
    local new = NS.ShareImport()
    FlushTimers()
    Check(new ~= nil and #NS.AllRuns() == before + 1 and new.from.who == "Alice Dawn" and new.from.key == key and new.from.tag == "Share Team"
        and new.closed == true and new.draft == nil and new.tag == nil and new.id ~= run.id and new.group == NS.PICKUP and #new.loot == 43,
        "share: Import puts it in the loot history as a closed session, under the tag picked")
    Check(new.lock == nil and new.from.lock == 777 and NS.UnpackRun(NS.PackRun(new)).lock == 777 and #run.loot == 43 and run.merged == nil,
        "share: its lockout number is kept apart from where my own sessions have theirs, and goes along when it is sent on")
    Check(not win:IsShown() and select(2, NS.HistoryState()) == new and NS.TabShown("loot") and Printed("imported: 43 drops, no group tag"),
        "share: and the loot history opens on it")
    local at, atOwn
    for i, r in ipairs(NS.AllRuns()) do
        if r == new then at = i end
        if r == other then atOwn = i end
    end
    Check(at < atOwn, "share: it sits in the list by its own date, not as the newest")
    Check(NS.CurrentRun() ~= new, "share: nothing is recorded into it")

    -- its line says where it came from
    local _, _, _, runs2 = NS.HistoryState()
    local tipRow
    for i, r in ipairs(runs2) do
        if r == new then tipRow = runList.rows[i] end
    end
    TIP = {}
    tipRow:GetScript("OnEnter")(tipRow)
    local tip = table.concat(TIP, " | ")
    TIP = nil
    Check(tip:find("Imported from Alice Dawn", 1, true) ~= nil and tip:find("Shift-click while typing in chat", 1, true) ~= nil, "share: a session's tooltip says who it was imported from")
    Check(tipRow.cells.date:GetText():find("66ccff", 1, true) ~= nil and not row[run].cells.date:GetText():find("66ccff", 1, true),
        "share: an imported session's date is blue in the list (" .. tostring(tipRow.cells.date:GetText()) .. ")")

    -- again: the copy is replaced
    NS.ShareLinkClicked("addon:LootLedger:share:Alice_Dawn:" .. key)
    FlushTimers()
    win, ask = NS.ShareState()
    for _, m in ipairs(pieces) do From("Alice-Dawn", m.msg) end
    Check(ask.state == "ready" and win.warn:GetText():find("Imported before", 1, true) and win.import:GetText() == "Import again",
        "share: a session imported before says so")
    ask.group = g.id
    local id = new.id
    local again = NS.ShareImport()
    FlushTimers()
    Check(#NS.AllRuns() == before + 1 and again.id == id and again.group == g.id and again ~= new and Printed("imported again"),
        "share: importing it again replaces the earlier copy")
    MAIL = {}

    -- merging: the copy is gone, and my own session is what somebody who left early would have
    NS.DeleteRun(again)
    local me = NS.Me()
    local function Arrive()
        NS.ShareLinkClicked("addon:LootLedger:share:Alice_Dawn:" .. key)
        FlushTimers()
        win, ask = NS.ShareState()
        for _, m in ipairs(pieces) do From("Alice-Dawn", m.msg) end
        MAIL = {}
        return ask
    end
    table.remove(run.bosses, 2)
    table.remove(run.loot, 2)                       -- the drop of the boss I missed
    for _ = 1, 10 do table.remove(run.loot) end     -- and the last of the trash
    local seen = run.loot[1]                        -- the loot master took it: that is all a raider saw
    seen.to, seen.cls, seen.how, seen.roll, seen.pick, seen.rolls, seen.passed = me, "DRUID", "ml", nil, nil, nil, nil
    NS.Changed()
    FlushTimers()
    Arrive()
    Check(ask.state == "ready" and ask.mode == "merge" and ask.match == run and ask.matchWhy == "lock", "merge: the same lockout number is the same raid")
    Check(win.warn:GetText():find("adds 11 drops and 1 kill; 31 are the same in both; 1 is written down differently (hover for which).", 1, true) ~= nil
        and win.keep:IsShown() and win.keep.text:GetText() == "mine", "merge: what would be added, what is in both and what differs (" .. win.warn:GetText() .. ")")
    TIP = {}
    win.warnTip:GetScript("OnEnter")(win.warnTip)
    local differ = table.concat(TIP, " | ")
    TIP = nil
    Check(differ:find("who got it", 1, true) and differ:find("mine: " .. me, 1, true) and differ:find("theirs: Ann One", 1, true),
        "merge: hovering lists the drops written down differently (" .. differ .. ")")
    local before2 = #NS.AllRuns()
    PRINTED = {}
    local into = NS.ShareImport()
    FlushTimers()
    local sorted, added = true, 0
    for i, e in ipairs(run.loot) do
        if i > 1 and e.t < run.loot[i - 1].t then sorted = false end
        if e.via == "Alice Dawn" and e.vk == key then added = added + 1 end
    end
    Check(into == run and #NS.AllRuns() == before2 and #run.loot == 43 and added == 11 and sorted and select(2, NS.HistoryState()) == run,
        "merge: the missing drops are added to my session, in among mine by time; no session is added")
    Check(#run.bosses == 2 and run.bosses[2].name == "Old Gloomlurker" and run.bosses[2].via == "Alice Dawn" and run.loot[2].boss == 2
        and run.loot[2].src == "boss" and run.loot[2].tag == "de" and run.loot[2].via == "Alice Dawn", "merge: a kill I missed is added, with its drops under it")
    Check(seen.to == me and seen.how == "ml" and seen.rolls == nil and seen.mine == nil and seen.via == nil, "merge: a drop both have stays as I had it")
    Check(#run.merged == 1 and run.merged[1].who == "Alice Dawn" and run.merged[1].added == 11 and run.merged[1].changed == 0 and run.merged[1].kills == 1
        and Printed("merged into your session: 11 drops and 1 kill added, 0 drops changed"), "merge: the session remembers what was merged in, and chat says it")
    Check(run.lock == 777 and run.from == nil and run.closed == nil and run.char == me, "merge: it is still my own session")

    -- seen in the list and on the drops
    NS.ShowRun(run)
    FlushTimers()
    local _, _, _, runs3 = NS.HistoryState()
    local myRow
    for i, r in ipairs(runs3) do
        if r == run then myRow = runList.rows[i] end
    end
    TIP = {}
    myRow:GetScript("OnEnter")(myRow)
    tip = table.concat(TIP, " | ")
    TIP = nil
    Check(tip:find("Merged in from Alice Dawn", 1, true) and tip:find("11 drops added, 0 changed", 1, true), "merge: the session's tooltip says what was merged in")

    -- merging the same again adds nothing
    Arrive()
    Check(ask.mode == "merge" and win.warn:GetText():find("Merged in before", 1, true) and win.warn:GetText():find("adds 0 drops and 0 kills; 42 are the same", 1, true),
        "merge: the same session again has nothing new (" .. win.warn:GetText() .. ")")
    win:Hide()

    -- taken out again
    myRow:Click("RightButton")
    FlushTimers()
    local undo
    for _, item in ipairs(FindMenu().data) do
        if item.value == "unmerge:1" then undo = item.label end
    end
    ACCEPT_POPUPS = true
    FindMenu().onPick("unmerge:1")
    ACCEPT_POPUPS = false
    FlushTimers()
    Check(undo == "Undo the merge from Alice Dawn" and #run.loot == 32 and #run.bosses == 1 and run.merged == nil and seen.to == me,
        "merge: Undo the merge takes out what it added")

    -- theirs kept where they differ
    Arrive()
    win.keep:GetScript("OnClick")(win.keep)
    FindMenu().onPick("theirs")
    Check(ask.keep == "theirs" and win.keep.text:GetText() == "theirs", "merge: where they differ, theirs can be kept")
    NS.ShareImport()
    FlushTimers()
    Check(seen.to == "Ann One" and seen.cls == "MAGE" and seen.how == "roll" and seen.roll == 88 and seen.pick == "Main spec" and #seen.rolls == 2
        and seen.boss == 1 and seen.mine ~= nil and seen.mine.to == me and seen.mine.how == "ml" and seen.mine.rolls == false and seen.pid == 44,
        "merge: with theirs kept, a drop both have becomes as they wrote it down, and what it was is kept")
    Check(run.merged[1].changed == 1 and #run.loot == 43, "merge: and the rest is added as before")
    NS.UnmergeRun(run, 1)
    FlushTimers()
    Check(seen.to == me and seen.cls == "DRUID" and seen.how == "ml" and seen.roll == nil and seen.rolls == nil and seen.mine == nil and #run.loot == 32
        and #run.bosses == 1, "merge: undone, the drop is back to how I had it")

    -- a kill that has a drop of mine under it by now stays
    Arrive()
    NS.ShareImport()
    FlushTimers()
    run.loot[1].boss = 2
    NS.UnmergeRun(run, 1)
    Check(#run.bosses == 2 and run.loot[1].boss == 2 and #run.loot == 32, "merge: undone, an added kill stays when a drop of mine was put under it since")
    run.loot[1].boss = 1
    table.remove(run.bosses, 2)

    -- what is not the same raid
    run.lock = 778
    Arrive()
    Check(ask.match == nil and ask.mode == "new" and not win.mode:IsShown() and win.warn:GetText() == "" and win.tag:IsShown() and win.import:GetText() == "Import",
        "merge: another lockout number is another raid, whatever else is alike")
    win:Hide()
    run.lock = nil
    Arrive()
    Check(ask.match == run and ask.matchWhy == "kills" and win.warn:GetText():find("a boss died at the same moment in both", 1, true),
        "merge: without a lockout number on one side, a shared player and a kill at the same moment say so")
    win:Hide()
    local kill = table.remove(run.bosses, 1)
    Arrive()
    Check(ask.match == run and ask.matchWhy == "drops", "merge: or the same drop to the same player at the same moment")
    win:Hide()
    local wasRoster = run.roster
    run.roster = { ["Zed Nobody"] = "ROGUE" }
    Arrive()
    Check(ask.match == nil and ask.mode == "new", "merge: with no player in both it is not the same raid")
    win:Hide()
    run.roster, run.bosses[1], run.lock = wasRoster, kill, 777

    -- my session is the one being recorded: not now
    local wasCurrent = NS.CurrentRun
    NS.CurrentRun = function() return run end
    Arrive()
    Check(ask.match == run and ask.mode == "new" and not win.mode:IsShown() and win.warn:GetText():find("being recorded now", 1, true),
        "merge: nothing is merged into the session being recorded")
    NS.CurrentRun = wasCurrent
    win:Hide()

    -- a dungeon is never merged
    run.kind = "party"
    Arrive()
    Check(ask.match == nil and ask.mode == "new" and not win.mode:IsShown() and win.warn:GetText() == "", "merge: a dungeon is always a session of its own")
    win:Hide()
    run.kind = "raid"
    again = run -- nothing left to delete under that name

    -- no answer
    NS.ShareLinkClicked("addon:LootLedger:share:Dana-Fox:zzz99")
    FlushTimers()
    win, ask = NS.ShareState()
    NS.ShareTick()
    Check(ask.state == "wait" and MAIL[1].to == "Dana-Fox", "share: waiting for an answer")
    Wait(25)
    NS.ShareTick()
    Check(ask.state == "fail" and win.status:GetText():find("No answer from Dana Fox", 1, true) and win.again:IsShown() and not win.import:IsShown(),
        "share: no answer in 20 seconds says so, with a way to ask again")
    From("Dana-Fox", "1\tD\tzzz99\t1\t2\tLLS")
    Check(ask.state == "wait" and ask.got == 1 and win.status:GetText() == "Receiving: 1 of 2" and not win.again:IsShown(),
        "share: pieces that come after all are taken (the sender was held up)")
    Wait(25)
    NS.ShareTick()
    Check(ask.state == "fail" and win.status:GetText():find("stopped sending after 1 of 2", 1, true), "share: a session that stops half way says so")
    MAIL = {}
    win.again:GetScript("OnClick")(win.again)
    FlushTimers()
    Check(ask.state == "wait" and ask.got == 0 and #MAIL == 1 and MAIL[1].msg == "1\tQ\tzzz99", "share: Ask again asks again, from the start")
    From("Dana-Fox", "1\tD\tzzz99\t1\t1\tnot a session")
    Check(ask.state == "fail" and win.status:GetText():find("could not be read", 1, true), "share: something that is not a session says so")
    win.again:GetScript("OnClick")(win.again)
    FlushTimers()
    From("Dana-Fox", "1\tN\tzzz99")
    Check(ask.state == "fail" and win.status:GetText():find("no longer has that session", 1, true), "share: a no from the other side says so")
    win:Hide()

    -- my own link, and a boss fight
    MAIL = {}
    NS.ShareLinkClicked("addon:LootLedger:share:.:" .. key)
    FlushTimers()
    Check(#MAIL == 0 and select(2, NS.HistoryState()) == run and not win:IsShown(), "share: my own link opens my own session")
    LOCKED = true
    PRINTED = {}
    NS.ShareLinkClicked("addon:LootLedger:share:Erin_Gale:abc")
    FlushTimers()
    Check(#MAIL == 0 and Printed("boss fight") and not win:IsShown(), "share: during a boss fight nothing can be asked, and it says so")
    LOCKED = false

    -- a whole phase in one link
    do
        local me = NS.Me()
        local function Pieces(k)
            MAIL = {}
            From("Carl-Hill", "1\tQ\t" .. k)
            FlushTimers()
            local got = MAIL
            MAIL = {}
            return got
        end
        local function Feed(who, list)
            for _, m in ipairs(list) do From(who, m.msg) end
        end
        ACTIVE, TYPED, OPENED = nil, {}, {}
        IsShiftKeyDown = function() return false end
        local ptext = NS.PhaseLinkText(g, 1)
        local pkey = NS.Phases(g)[1].share
        Check(type(pkey) == "string" and #pkey == 8 and pkey ~= key and ptext == "[LootLedger: Share Team, Phase 1, 2 sessions - " .. pkey .. "]"
            and NS.PhaseLinkText(g, 1) == ptext, "phase: a phase's chat text names the group and phase and carries a key of its own (" .. tostring(ptext) .. ")")
        local _, shownLine = NS.ShareFilter(nil, "CHAT_MSG_RAID", "here " .. ptext, "Alice Dawn")
        Check(type(shownLine) == "string" and shownLine:find("|Haddon:LootLedger:share:Alice_Dawn:" .. pkey .. "|h", 1, true) ~= nil,
            "phase: in chat it becomes a link like a session's")
        local allText = NS.PhaseLinkText(g, nil)
        Check(allText:find("Share Team, all phases, 2 sessions", 1, true) and g.share ~= nil and g.share ~= pkey, "phase: all phases together have a link too")
        NS.StartPhase(g)
        PRINTED = {}
        Check(NS.PhaseLinkText(g, 2) == nil and NS.LinkPhase(g, 2) == false and Printed("no sessions") and #OPENED == 0, "phase: a phase with no session links nothing, and says so")
        NS.UndoPhase(g)

        -- from the Summary line
        NS.ShowHistory("loot")
        NS.SetViewGroup(g.id, true)
        FlushTimers()
        local _, _, _, list = NS.HistoryState()
        local sumRow
        for i, r in ipairs(list) do
            if r.summary then sumRow = runList.rows[i] end
        end
        sumRow:Click("LeftButton")
        FlushTimers()
        Check(select(2, NS.HistoryState()).summary == true, "phase: (the Summary line is picked)")
        NS.linkButton:GetScript("OnClick")(NS.linkButton)
        Check(#OPENED == 1 and OPENED[1] == ptext, "phase: Link in chat with the Summary picked links the phase it shows")
        ACTIVE = {}
        IsShiftKeyDown = function() return true end
        sumRow:Click("LeftButton")
        FlushTimers()
        Check(#TYPED == 1 and TYPED[1] == ptext, "phase: a shift-click on the Summary line puts the phase's link in the chat line")
        IsShiftKeyDown = function() return false end
        ACTIVE = nil
        TIP = {}
        sumRow:GetScript("OnEnter")(sumRow)
        local sumTip = table.concat(TIP, " | ")
        TIP = nil
        Check(sumTip:find("Shift-click while typing in chat to link the phase", 1, true) ~= nil, "phase: the Summary line's tooltip says so")

        -- asked for: the list of its sessions goes back
        PRINTED = {}
        local listPieces = Pieces(pkey)
        local whole = {}
        for i, m in ipairs(listPieces) do whole[i] = m.msg:match("^1\tD\t%w+\t%d+\t%d+\t(.*)$") end
        local phase = NS.UnpackPhase(table.concat(whole))
        Check(phase ~= nil and phase.group == "Share Team" and phase.phase == "Phase 1" and #phase.runs == 2 and Printed("the session list of Share Team, Phase 1 to Carl Hill"),
            "phase: asked with its key, the phase goes back as the list of its sessions")
        Check(phase.runs[1].key == key and phase.runs[1].name == "Hyjal Summit" and phase.runs[1].kind == "raid" and phase.runs[1].drops == 32
            and phase.runs[1].kills == 1 and phase.runs[1].lock == 777 and phase.runs[1].start == run.start
            and phase.runs[2].key == other.share and phase.runs[2].kind == "party" and phase.runs[2].lock == nil,
            "phase: each session with its own key, date, size and lockout number")
        Check(NS.UnpackPhase("hello") == nil and select(2, NS.UnpackPhase((table.concat(whole):gsub("^LLP\t2\t", "LLP\t3\t")))) == "newer"
            and NS.UnpackRun(table.concat(whole)) == nil, "phase: anything else is refused, and a later LootLedger's says so")
        local runPieces, otherPieces = Pieces(key), Pieces(other.share)

        -- my own session of that raid is five drops short of theirs
        for _ = 1, 5 do table.remove(run.loot) end
        other.loot[1] = { t = other.start + 60, item = 14047, link = L(1, 14047, "Runecloth"), q = 1, n = 2, to = me, how = "loot", src = "trash" }
        otherPieces = Pieces(other.share)
        listPieces = Pieces(pkey)
        NS.Changed()
        FlushTimers()

        -- a click on somebody's phase link
        local before = #NS.AllRuns()
        NS.ShareLinkClicked("addon:LootLedger:share:Alice_Dawn:" .. pkey, "[LootLedger: Share Team, Phase 1, 2 sessions]")
        FlushTimers()
        win, ask = NS.ShareState()
        Check(ask.state == "wait" and #MAIL == 1 and MAIL[1].msg == "1\tQ\t" .. pkey and win.status:GetText():find("Asking Alice Dawn", 1, true), "phase: a click asks for the list")
        MAIL = {}
        Feed("Alice-Dawn", listPieces)
        local rows = win.list.rows
        Check(ask.state == "phase" and win.list:IsShown() and not win.grid:IsShown() and #win.list.data == 2 and win.head:GetText():find("Share Team, Phase 1", 1, true)
            and win.info:GetText():find("2 sessions, 28 drops", 1, true), "phase: the window lists its sessions (" .. win.info:GetText() .. ")")
        Check(rows[1].cells.name:GetText() == "Hyjal Summit" and rows[1].cells.kind:GetText() == "Raid" and rows[1].cells.drops:GetText() == "27 drops"
            and rows[1].cells.status:GetText():find("merges into it", 1, true) and rows[1].cells.tick:IsShown(),
            "phase: a raid I have a session of is ticked, to be merged into it (" .. tostring(rows[1].cells.status:GetText()) .. ")")
        Check(rows[2].cells.kind:GetText() == "Dungeon" and rows[2].cells.status:GetText() == "new" and rows[2].cells.tick:IsShown(),
            "phase: a dungeon is ticked as a session of its own, whether I ran it too or not")
        Check(win.import:GetText() == "Import 2" and win.import:IsEnabled() and win.keep:IsShown() and win.tag:IsShown() and ask.group == g.id
            and not win.mode:IsShown() and win.warn:GetText():find("merged into it", 1, true), "phase: Import counts the ticked ones; the tag is the group of the same name")
        run.lock = nil
        win.all:GetScript("OnClick")(win.all)
        Check(rows[1].cells.status:GetText():find("may be a raid you have", 1, true) and win.keep:IsShown(),
            "phase: with no lockout number on my side, a raid of mine there at the same time may be it")
        run.lock = 778
        win.all:GetScript("OnClick")(win.all)
        Check(rows[1].cells.status:GetText() == "new" and not win.keep:IsShown() and win.warn:GetText() == "", "phase: another lockout number is another raid")
        run.lock = 777
        win.all:GetScript("OnClick")(win.all)
        rows[1]:Click("LeftButton")
        Check(ask.phase.runs[1].on == false and not rows[1].cells.tick:IsShown() and win.import:GetText() == "Import 1" and not win.keep:IsShown(),
            "phase: a click unticks a session")
        win.none:GetScript("OnClick")(win.none)
        Check(win.import:GetText() == "Import 0" and not win.import:IsEnabled(), "phase: None unticks all, and there is nothing to import")
        win.all:GetScript("OnClick")(win.all)
        Check(win.import:GetText() == "Import 2" and win.import:IsEnabled(), "phase: All ticks all")

        -- one of them looked over first
        rows[2]:Click("RightButton")
        FlushTimers()
        local _, look = NS.ShareState()
        Check(look ~= ask and look.state == "wait" and #MAIL == 1 and MAIL[1].msg == "1\tQ\t" .. other.share and MAIL[1].to == "Alice Dawn"
            and not win.list:IsShown() and win.back:IsShown(), "phase: a right-click asks for that session, to look it over")
        MAIL = {}
        Feed("Alice-Dawn", otherPieces)
        Check(look.state == "ready" and win.grid:IsShown() and win.import:GetText() == "Import" and look.group == g.id and win.back:IsShown()
            and win.warn:GetText() == "", "phase: it is shown like a session linked by itself")
        win.back:GetScript("OnClick")(win.back)
        Check(select(2, NS.ShareState()) == ask and win.list:IsShown() and not win.grid:IsShown() and not win.back:IsShown() and #NS.AllRuns() == before,
            "phase: Back to the list leaves it as it was")

        -- the ticked ones, one after another
        PRINTED = {}
        win.import:GetScript("OnClick")(win.import)
        FlushTimers()
        Check(ask.busy ~= nil and #MAIL == 1 and MAIL[1].msg == "1\tQ\t" .. key and win.import:GetText() == "Importing..." and not win.import:IsEnabled()
            and rows[1].cells.status:GetText():find("asking", 1, true) and rows[2].cells.status:GetText():find("waiting", 1, true),
            "phase: Import asks for the first ticked session; the rest wait")
        rows[2]:Click("LeftButton")
        Check(ask.phase.runs[2].on == true, "phase: nothing can be unticked while it runs")
        MAIL = {}
        From("Alice-Dawn", runPieces[1].msg)
        Check(rows[1].cells.status:GetText():find("receiving: 1 of " .. #runPieces, 1, true) ~= nil, "phase: its line says how far it is")
        for i = 2, #runPieces do From("Alice-Dawn", runPieces[i].msg) end
        FlushTimers()
        Check(#run.loot == 32 and run.merged ~= nil and #run.merged == 1 and run.merged[1].who == "Alice Dawn" and run.merged[1].key == key and run.merged[1].added == 5
            and rows[1].cells.status:GetText():find("merged: 5 added, 0 changed", 1, true) and #NS.AllRuns() == before,
            "phase: the raid is merged into my session of it (" .. tostring(rows[1].cells.status:GetText()) .. ")")
        Check(#MAIL == 1 and MAIL[1].msg == "1\tQ\t" .. other.share, "phase: then the next one is asked for")
        MAIL = {}
        Feed("Alice-Dawn", otherPieces)
        FlushTimers()
        local new
        for _, r in ipairs(NS.AllRuns()) do
            if r.from and r.from.key == other.share then new = r end
        end
        Check(#NS.AllRuns() == before + 1 and new ~= nil and new ~= other and new.from.who == "Alice Dawn" and new.group == g.id and new.closed == true and #new.loot == 1
            and other.merged == nil, "phase: the dungeon is imported as a session of its own, under the tag picked")
        Check(ask.busy == nil and ask.state == "phase" and win:IsShown() and win.list:IsShown() and win.import:GetText() == "Import 0"
            and rows[2].cells.status:GetText():find("imported", 1, true) and not rows[2].cells.tick:IsShown()
            and Printed("Share Team, Phase 1 from Alice Dawn: 1 imported, 1 merged, 0 failed."), "phase: done, the list says what became of each, and chat sums it up")
        win:Hide()

        -- the same link again: nothing in it is new
        NS.ShareLinkClicked("addon:LootLedger:share:Alice_Dawn:" .. pkey)
        FlushTimers()
        win, ask = NS.ShareState()
        Check(ask.state == "wait" and #MAIL == 1 and MAIL[1].msg == "1\tQ\t" .. pkey, "phase: a click on the link later asks for the list afresh")
        MAIL = {}
        Feed("Alice-Dawn", listPieces)
        rows = win.list.rows
        Check(ask.state == "phase" and rows[1].cells.status:GetText():find("merged before", 1, true) and not rows[1].cells.tick:IsShown()
            and rows[2].cells.status:GetText():find("imported before", 1, true) and not rows[2].cells.tick:IsShown() and win.import:GetText() == "Import 0",
            "phase: what was imported or merged before is not ticked again")

        -- nobody answers
        win.all:GetScript("OnClick")(win.all)
        PRINTED = {}
        win.import:GetScript("OnClick")(win.import)
        FlushTimers()
        MAIL = {}
        Wait(25)
        NS.ShareTick()
        FlushTimers()
        Check(ask.busy == nil and #MAIL == 0 and rows[1].cells.status:GetText():find("no answer", 1, true) and rows[2].cells.status:GetText():find("not asked", 1, true)
            and Printed("0 imported, 0 merged, 2 failed."), "phase: with no answer for one, the rest are not waited for")
        win:Hide()

        -- my own phase link
        MAIL = {}
        NS.ShareLinkClicked("addon:LootLedger:share:.:" .. pkey)
        FlushTimers()
        Check(#MAIL == 0 and not win:IsShown() and NS.ViewGroup() == g, "phase: my own phase link opens that group")

        NS.UnmergeRun(run, 1)
        NS.DeleteRun(new)
    end

    -- as it was
    NS.DeleteRun(again)
    NS.DeleteRun(other)
    NS.DeleteRun(run)
    NS.DeleteGroup(g.id)
    LootLedgerDB.groupDays = wasGroupDays
    C_ChatInfo, ChatEdit_InsertLink, ChatEdit_GetActiveWindow, ChatFrame_OpenChat, IsShiftKeyDown = wasChat, wasInsert, wasActive, wasOpen, wasShift
    LootLedgerFrame:Hide()
    NS.Changed()
    FlushTimers()
    PRINTED = {}
end)()

---------------------------------------------------------
--  Groups tab: the status column says online or offline
---------------------------------------------------------
;(function()
    local wasRaid, wasGrouped, wasParty1, wasConnected = RAID, GROUPED, UNITS.party1, UnitIsConnected
    RAID, GROUPED, UNITS.party1 = false, true, PEOPLE[2]
    UnitIsConnected = nil
    local g = NS.NewGroup("Online Team")
    NS.AddMember(g, NS.Me(), "HUNTER")
    NS.AddMember(g, "Bob Stonefist", "WARRIOR")
    NS.AddMember(g, "Mira Ashgrove", "MAGE")
    NS.AddMember(g, "Ivo Brandt", "ROGUE")
    NS.AddMember(g, "Dunmar Vale")
    NS.AddMember(g, "Zed Nobody", "PRIEST")
    NS.AddMember(g, "Typo Name", nil, true)
    for i, name in ipairs({ NS.Me(), "Bob Stonefist", "Mira Ashgrove", "Ivo Brandt", "Zed Nobody", "Typo Name" }) do NS.PlaceMember(g, name, i) end
    NS.ShowMembers(g)
    FlushTimers()
    -- the status bar on a slot of the layout: its key, nil when there is none
    local function Slot(n)
        local _, _, _, _, _, more = NS.MembersState()
        local b = more.slots[n]
        return b and b.status and b.status:IsShown() and b.statusKey or nil
    end
    local function State(name)
        local _, _, data, _, _, more = NS.MembersState()
        for i, r in ipairs(data) do
            if r.name == name then return more.list.rows[i].state:GetText() end
        end
    end
    Check(State(NS.Me()) == "|cff40ff40online|r" and State("Bob Stonefist") == "|cff40ff40online|r", "online: in my group is green (" .. tostring(State("Bob Stonefist")) .. ")")
    Check(State("Mira Ashgrove") == "|cffff4040online|r", "online: online and not in the group is red (" .. tostring(State("Mira Ashgrove")) .. ")")
    Check(State("Ivo Brandt") == "|cff888888offline|r" and State("Dunmar Vale") == "|cff888888offline|r", "online: offline in the guild or on the friends list is grey")
    Check(State("Zed Nobody") == "|cff888888unknown|r", "online: somebody the game says nothing about is unknown, in grey")
    Check(State("Typo Name") == "|cffffa030placeholder|r", "online: a name typed by hand and not found yet is a placeholder, and says so")
    Check(Slot(1) == "in" and Slot(2) == "in", "online: a slot of somebody in my group has a green bar (" .. tostring(Slot(2)) .. ")")
    Check(Slot(3) == "on", "online: online and not in the group, a red one (" .. tostring(Slot(3)) .. ")")
    Check(Slot(4) == "off" and Slot(5) == "unknown", "online: offline or not known, a grey one (" .. tostring(Slot(4)) .. ", " .. tostring(Slot(5)) .. ")")
    do
        local _, _, _, _, _, more = NS.MembersState()
        Check(Slot(6) == nil and more.slots[6].holdMark:IsShown() and Slot(7) == nil, "online: a placeholder's slot is orange with no bar, an empty slot has none")
        TIP = {}
        more.slots[3]:GetScript("OnEnter")(more.slots[3])
        Check(table.concat(TIP, " | "):find("Online, not in the group", 1, true), "online: a slot's tooltip says it in words (" .. table.concat(TIP, " | ") .. ")")
        Check(NS.GroupStatus(g)["Mira Ashgrove"] == "on" and NS.GroupStatus(g)["Typo Name"] == "hold" and NS.GroupStatus(g)[NS.Me()] == "in",
            "online: the same reading for a page without member rows")
    end

    -- somebody in the group drops out of the game
    UnitIsConnected = function(unit) return unit ~= "party1" end
    FireEvent("UNIT_CONNECTION", "party1", false)
    FlushTimers()
    Check(State("Bob Stonefist") == "|cff40ff40offline|r" and State(NS.Me()) == "|cff40ff40online|r", "online: a group member who disconnects reads offline, still green")
    Check(Slot(2) == "away" and Slot(1) == "in", "online: and their slot's bar goes dark green (" .. tostring(Slot(2)) .. ")")
    UnitIsConnected = nil

    -- the guild list answers with somebody back online
    GUILD[3][2] = true
    FireEvent("GUILD_ROSTER_UPDATE")
    FlushTimers()
    Check(State("Ivo Brandt") == "|cffff4040online|r" and State("Bob Stonefist") == "|cff40ff40online|r", "online: a fresh guild list repaints it")
    Check(Slot(4) == "on" and Slot(2) == "in", "online: the slots' bars with it (" .. tostring(Slot(4)) .. ")")
    -- the compare view's slots carry the same bars
    do
        local g2 = NS.NewGroup("Online Other")
        NS.AddMember(g2, "Mira Ashgrove", "MAGE")
        NS.AddMember(g2, "Dunmar Vale")
        NS.PlaceMember(g2, "Mira Ashgrove", 1)
        NS.PlaceMember(g2, "Dunmar Vale", 2)
        NS.ShowCompare(g, g2)
        FlushTimers()
        local _, sides = NS.CompareState()
        local L, R = sides[1], sides[2]
        Check(L.slots[1].statusKey == "in" and L.slots[4].statusKey == "on" and L.slots[1].status:IsShown()
            and R.slots[1].statusKey == "on" and R.slots[2].statusKey == "off" and not (R.slots[3].status and R.slots[3].status:IsShown()),
            "online: Compare groups has the bars on both groups' slots (" .. tostring(L.slots[4].statusKey) .. ", " .. tostring(R.slots[2].statusKey) .. ")")
        TIP = {}
        R.slots[2]:GetScript("OnEnter")(R.slots[2])
        Check(table.concat(TIP, " | "):find("Offline", 1, true), "online: and its tooltip says it (" .. table.concat(TIP, " | ") .. ")")
        GUILD[3][2] = false
        FireEvent("GUILD_ROSTER_UPDATE")
        FlushTimers()
        Check(L.slots[4].statusKey == "off", "online: a fresh guild list repaints the compare view too (" .. tostring(L.slots[4].statusKey) .. ")")
        NS.CloseCompare()
        NS.DeleteGroup(g2.id)
        FlushTimers()
    end
    GUILD[3][2] = false

    RAID, GROUPED, UNITS.party1, UnitIsConnected = wasRaid, wasGrouped, wasParty1, wasConnected
    NS.DeleteGroup(g.id)
    LootLedgerFrame:Hide()
    NS.Changed()
    FlushTimers()
    PRINTED = {}
end)()

---------------------------------------------------------
--  Placeholders: a name on a group's list with no character behind it
---------------------------------------------------------
;(function()
    local wasRaid, wasGrouped, wasParty1 = RAID, GROUPED, UNITS.party1
    RAID, GROUPED, UNITS.party1 = false, false, nil
    NS.ReadRoster()
    local g = NS.NewGroup("Holding Team")
    NS.AddMember(g, "Mira Ashgrove", "MAGE")
    local name = NS.AddPlaceholder(g, "  Second   healer\n")
    Check(name == "Second healer" and g.members[name] == false and NS.IsPlaceholder(g, name) and not NS.IsPlaceholder(g, "Mira Ashgrove"),
        "placeholder: a name goes on the list with no character behind it (" .. tostring(name) .. ")")
    local no, have = NS.AddPlaceholder(g, "second HEALER")
    Check(no == nil and have == "Second healer" and NS.AddPlaceholder(g, "mira ashgrove") == nil, "placeholder: not a name the list has already")
    Check(NS.AddPlaceholder(g, "Off-tank") == "Off-tank" and NS.AddPlaceholder(g, "   ") == nil and NS.AddPlaceholder(NS.ActiveGroup().pickup and NS.ActiveGroup() or g, "") == nil,
        "placeholder: the name is kept as it was typed, and nothing is no name")
    NS.RemoveMember(g, "Off-tank")
    Check(g.members["Off-tank"] == nil and not (g.former and g.former["Off-tank"] ~= nil) and not NS.IsPlaceholder(g, "Off-tank"),
        "placeholder: taken off the list, it leaves no former member behind")

    -- its class is picked by hand, and gives it specs
    Check(NS.SetMemberClass(g, name, "PRIEST") and g.members[name] == "PRIEST" and not NS.SetMemberClass(g, "Mira Ashgrove", "ROGUE")
        and g.members["Mira Ashgrove"] == "MAGE", "placeholder: its class can be picked; a character's can't")
    NS.SetSpec(g, name, "holy")
    Check(NS.Specs(g, name) and NS.Specs(g, name).key == "holy" and NS.RaidRole(g, name) == "heal", "placeholder: with a class it has specs, and a role from them")
    NS.SetMemberClass(g, name, "DRUID")
    Check(g.members[name] == "DRUID" and NS.Specs(g, name) == nil, "placeholder: another class, and the spec of the old one is gone")
    NS.SetMemberClass(g, name, nil)
    Check(g.members[name] == false and NS.IsPlaceholder(g, name), "placeholder: and no class again")

    -- the summary lists players
    local listed = false
    for _, p in ipairs(NS.PhaseSummary(g)) do
        if p.name == name then listed = true end
    end
    Check(not listed, "placeholder: the phase summary leaves it out")

    -- on the page: a fill behind its line and its slot
    NS.PlaceMember(g, name, 2)
    NS.PlaceMember(g, "Mira Ashgrove", 1)
    NS.ShowMembers(g)
    FlushTimers()
    local _, _, data, _, box, parts = NS.MembersState()
    local function Row(who)
        _, _, data = NS.MembersState()
        for i, r in ipairs(data) do
            if r.name == who then return parts.list.rows[i] end
        end
    end
    local function Marked(f) return (f and f.holdMark and f.holdMark:IsShown()) and true or false end
    Check(Marked(Row(name)) and not Marked(Row("Mira Ashgrove")) and Row(name).state:GetText() == "|cffffa030placeholder|r",
        "placeholder: its line of the member list has a fill behind it and says placeholder")
    Check(parts.slots[2].name == name and Marked(parts.slots[2]) and not Marked(parts.slots[1]) and not Marked(parts.slots[3]),
        "placeholder: so has its slot of the layout")
    TIP = {}
    Row(name):GetScript("OnEnter")(Row(name))
    Check(table.concat(TIP, " | "):find("Placeholder: no character behind this name yet.", 1, true)
        and table.concat(TIP, " | "):find("Click to set the class and spec", 1, true), "placeholder: the tooltip says what it is")
    TIP = nil

    -- its menu: the class first, then what the class gives
    Row(name):Click("LeftButton")
    local d = FindMenu().data
    Check(d[1].value == "class" and d[1].label:find("not set", 1, true) and d[1].line and d[2].value == "role:tank",
        "placeholder: the menu starts with its class, and has the roles while it has none")
    FindMenu().onPick("class")
    d = FindMenu().data
    local tokens = {}
    for _, item in ipairs(d) do tokens[item.value] = item.label end
    Check(FindMenu():IsShown() and tokens.PRIEST and tokens.PRIEST:find("|c" .. NS.ClassColor("PRIEST"), 1, true) and tokens.WARRIOR and d[#d].value == "" and d[#d].label == "No class",
        "placeholder: the classes to pick from, each in its colour, and none")
    FindMenu().onPick("PRIEST")
    d = FindMenu().data
    Check(g.members[name] == "PRIEST" and FindMenu():IsShown() and d[1].value == "class" and d[1].label:find("Priest", 1, true)
        and d[2].value == "role:spec:discipline" and d[3].value == "role:spec:holy",
        "placeholder: a class picked, the menu is back with that class's specs")
    FindMenu().onPick("role:spec:holy")
    FlushTimers()
    Check(NS.Specs(g, name).key == "holy" and parts.slots[2].role:GetText() == NS.RaidRoleText(g, name) and Marked(Row(name)),
        "placeholder: and the spec is set like any player's")

    -- told who it is: the Add box asks, and the player picked takes its place
    Row(name):Click("RightButton")
    local has = {}
    for _, item in ipairs(FindMenu().data) do has[item.value] = true end
    Check(has.is and has.invite and has.remove and has.unplace and not has.gear, "placeholder: right-click offers a character for it, and no inspect")
    FindMenu().onPick("is")
    Check(box.hint and box.hint:IsShown() and box.hint:GetText() == "|cffffa030Who is Second healer?|r", "placeholder: the Add box asks who it is")
    box:SetText("kargan")
    box:GetScript("OnTextChanged")(box)
    Check(parts.sugList.data[1] and parts.sugList.data[1].name == "Kargan Holt" and not box.hint:IsShown(), "placeholder: a name typed there is looked for as usual")
    parts.sugList.rows[1]:Click("LeftButton")
    FlushTimers()
    Check(g.members["Kargan Holt"] == "WARRIOR" and g.members[name] == nil and not NS.IsPlaceholder(g, "Kargan Holt") and g.slots[2] == "Kargan Holt"
        and NS.Specs(g, "Kargan Holt") == nil and not Marked(parts.slots[2]) and not Marked(Row("Kargan Holt")) and box.hint:GetText() == "",
        "placeholder: the player picked has its slot; the spec of the class it had by hand is gone")
    Check(table.concat(PRINTED, " | "):find("Holding Team: 'Second healer' is Kargan Holt.", 1, true), "placeholder: and chat says who it turned out to be")

    -- the line under the matches adds one straight away
    box:SetText("ghost")
    box:GetScript("OnTextChanged")(box)
    Check(parts.sugPop:IsShown() and parts.sugPop.hold:IsShown() and parts.sugPop.hold.name == "Ghost" and parts.sugPop.note:IsShown()
        and parts.sugPop:GetHeight() == 46, "placeholder: with no match, the note and the line that adds it are both there")
    parts.sugPop.hold:Click("LeftButton")
    FlushTimers()
    Check(NS.IsPlaceholder(g, "Ghost") and box:GetText() == "" and not parts.sugPop:IsShown() and Marked(Row("Ghost")), "placeholder: a click on the line adds it")
    box:SetText("ghost")
    box:GetScript("OnTextChanged")(box)
    Check(not parts.sugPop.hold:IsShown(), "placeholder: a name the list has isn't offered again")
    box:SetText("")
    box:GetScript("OnTextChanged")(box)

    -- asked who it is and answered with a name nobody has: it goes by that name
    Row("Ghost"):Click("RightButton")
    FindMenu().onPick("is")
    box:SetText("phantom")
    box:GetScript("OnTextChanged")(box)
    parts.sugPop.hold:Click("LeftButton")
    FlushTimers()
    Check(NS.IsPlaceholder(g, "Phantom") and g.members["Ghost"] == nil and g.members["Phantom"] == false and box.hint:GetText() == "",
        "placeholder: another made-up name renames it, a placeholder still")
    Row("Phantom"):Click("RightButton")
    FindMenu().onPick("is")
    box:GetScript("OnEscapePressed")(box)
    Check(box.hint:GetText() == "" and NS.IsPlaceholder(g, "Phantom"), "placeholder: Escape stops asking")
    NS.AddMember(g, "Ivo Brandt", "ROGUE")
    Check(g.members["Ivo Brandt"] == "ROGUE" and NS.IsPlaceholder(g, "Phantom"), "placeholder: and the next player added is just added")

    -- Invite all leaves it out
    ;(function()
        local run, keep, n = NS.GroupRun(), g.slots, #INVITED
        g.slots = {}
        local missing, held = NS.MissingMembers(g)
        PRINTED = {}
        local sent = NS.InviteGroup(g)
        local asked = {}
        for i = n + 1, #INVITED do asked[INVITED[i]] = true end
        Check(held == 1 and sent == #missing and sent == #NS.MemberNames(g) - 1 and #INVITED == n + sent
            and asked["Mira Ashgrove"] and asked["Ivo Brandt"] and not asked["Phantom"],
            "placeholder: Invite all leaves it out (" .. sent .. " of " .. #NS.MemberNames(g) .. ")")
        Check(table.concat(PRINTED, " | "):find(sent .. " invited. 1 placeholder not invited.", 1, true),
            "placeholder: and chat says so (" .. table.concat(PRINTED, " | ") .. ")")
        NS.PlaceMember(g, "Phantom", 1)
        PRINTED = {}
        Check(NS.InviteGroup(g) == 0 and #INVITED == n + sent
            and table.concat(PRINTED, " | "):find("Holding Team: nobody to invite. 1 placeholder not invited.", 1, true),
            "placeholder: with only placeholders in the layout nobody is invited (" .. table.concat(PRINTED, " | ") .. ")")
        local button = select(6, NS.MembersState()).invite
        TIP = {}
        button:GetScript("OnEnter")(button)
        Check(table.concat(TIP, " | "):find("Placeholders are not invited.", 1, true), "placeholder: the Invite all button says so too")
        TIP = nil
        g.slots = keep
        if run then NS.StartGroupRun(run.id) else NS.EndGroupRun() end
    end)()

    -- the compare view marks it too
    local other = NS.NewGroup("Other Team")
    NS.PlaceMember(g, "Phantom", 3)
    NS.AddPlaceholder(g, "Benched one")
    NS.ShowCompare(g, other)
    FlushTimers()
    local _, sides = NS.CompareState()
    local side = sides[1].g == g and sides[1] or sides[2]
    local benchMarked = false
    for i, item in ipairs(side.list.data) do
        if item.name == "Benched one" then benchMarked = Marked(side.list.rows[i]) end
    end
    Check(Marked(side.boxes[1].slots[3]) and not Marked(side.boxes[1].slots[1]) and benchMarked, "placeholder: the compare view has the fill on its slot and its bench line")
    NS.CloseCompare()
    FlushTimers()

    -- a player by that name joins: it is them, with their class
    NS.AddPlaceholder(g, "Bob")
    NS.SetMemberClass(g, "Bob", "PRIEST")
    NS.SetSpec(g, "Bob", "shadow")
    GROUPED, UNITS.party1 = true, PEOPLE[2]
    NS.ReadRoster()
    NS.ResolveMembers()
    Check(g.members["Bob Stonefist"] == "WARRIOR" and g.members["Bob"] == nil and not NS.IsPlaceholder(g, "Bob Stonefist") and NS.Specs(g, "Bob Stonefist") == nil,
        "placeholder: when a player by that name joins the group it is them, with their own class")

    RAID, GROUPED, UNITS.party1 = wasRaid, wasGrouped, wasParty1
    NS.ReadRoster()
    NS.DeleteGroup(other.id)
    NS.DeleteGroup(g.id)
    LootLedgerFrame:Hide()
    NS.Changed()
    FlushTimers()
    PRINTED = {}
end)()

---------------------------------------------------------
--  The loot to hand out is a character's own list
---------------------------------------------------------
;(function()
    local mine = NS.Pending()
    Check(LootLedgerCharDB.pending == mine and LootLedgerDB.pending == nil, "hand-out list: it is kept with the character")
    -- what a version before this left in the account's list
    local runs, n = LootLedgerDB.runs, #mine
    runs[#runs + 1] = { id = 990001, char = "Other Alt", loot = { { pid = 990011 } } }
    runs[#runs + 1] = { id = 990002, char = NS.Me(), loot = { { pid = 990012 } } }
    LootLedgerDB.pending = { { id = 990011, item = 1 }, { id = 990012, item = 2 }, { id = 990013, item = 3 } }
    NS.pendingClaimed = nil
    mine = NS.Pending()
    Check(#mine == n + 2 and mine[n + 1].id == 990012 and mine[n + 2].id == 990013, "hand-out list: this character takes over its own items and those of nobody")
    Check(#LootLedgerDB.pending == 1 and LootLedgerDB.pending[1].id == 990011, "hand-out list: another character's wait for that character")
    table.remove(mine)
    table.remove(mine)
    table.remove(runs)
    table.remove(runs)
    LootLedgerDB.pending = nil
    Check(#NS.Pending() == n and NS.pendingClaimed, "hand-out list: and it is asked about once")
end)()

---------------------------------------------------------
--  What is kept between redraws, and what is redrawn: nothing on screen is stale
---------------------------------------------------------
;(function()
    local wasNow, wasClock, wasRaid, wasGrouped, wasParty, wasQuality = NOW, CLOCK, RAID, GROUPED, { UNITS.party1, UNITS.party2, UNITS.party3 }, db.minQuality
    local wasAll, wasView, wasDays, wasSaved, wasFollow = NS.ViewAll(), NS.ViewGroup().id, db.groupDays, SAVED, db.recipeFollow
    NOW, CLOCK = NOW + 30 * 86400, CLOCK + 30 * 86400
    RAID, GROUPED, UNITS.party1, UNITS.party2, UNITS.party3 = false, true, PEOPLE[2], PEOPLE[3], PEOPLE[4]
    db.minQuality, db.groupDays, db.recipeFollow = 2, false, true
    FireEvent("GROUP_ROSTER_UPDATE")
    FlushTimers()
    -- how often fn asks for everything to be redrawn, or calls another function of NS
    local function Calls(fn, name)
        name = name or "Changed"
        local real, n = NS[name], 0
        NS[name] = function(...)
            n = n + 1
            return real(...)
        end
        fn()
        NS[name] = real
        FlushTimers()
        return n
    end
    local function Tab(key)
        for _, b in ipairs(NS.TabButtons()) do
            if b.key == key then b:Click("LeftButton") end
        end
        FlushTimers()
    end
    local function RowOf(r)
        for i, x in ipairs(runList.data) do
            if x == r then return runList.rows[i] end
        end
    end
    local function Loot(r) return RowOf(r).cells.count:GetText() end
    local function Grey(n) return "Bob receives loot: " .. L(1, 2589 + n, "Cloth " .. n) .. "." end

    -- drops under the quality shown
    Enter({ name = "Quiet Keep", kind = "party", map = 9901 })
    local r = NS.CurrentRun()
    NS.SetViewAll(false)
    NS.SetViewGroup(NS.PICKUP)
    NS.ShowRun(r)
    FlushTimers()
    Check(r.prov and Calls(function() Chat(Grey(1)) end) > 0 and not r.prov, "redraw: a session's first drop redraws, hidden or not: the session is certain now")
    Check(Calls(function() Chat(Grey(2)) end) == 0 and #r.loot == 2 and Loot(r) == "|cff8888880|r", "redraw: another hidden drop is recorded and redraws nothing")
    Check(Calls(function() Chat("Bob receives loot: " .. L(4, 16800, "Arcanist Boots") .. ".") end) > 0 and Loot(r) == "|cff8888881|r",
        "redraw: a drop that is shown does (" .. Loot(r) .. ")")
    NS.SetIgnored(16801, true, "Ignored Boots")
    FlushTimers()
    Check(Calls(function() Chat("Bob receives loot: " .. L(4, 16801, "Ignored Boots") .. ".") end) == 0 and Loot(r) == "|cff8888881|r", "redraw: an ignored one doesn't")
    NS.SetIgnored(16801, false)
    FlushTimers()
    Check(Loot(r) == "|cff8888882|r", "redraw: and counts once it isn't ignored any more")
    NS.ToggleRecentLoot()
    local rw, rl = NS.RecentLoot()
    local function When()
        for i, x in ipairs(rl.data) do
            if x.head and x.head.run == r then return rl.rows[i].when:GetText() end
        end
    end
    local at = When()
    Wait(600)
    Check(Calls(function() Chat(Grey(3)) end) == 0 and at ~= nil and When() == date("%H:%M", NOW) and When() ~= at,
        "redraw: the small loot history has the time of the latest drop, a hidden one too (" .. tostring(at) .. ", " .. tostring(When()) .. ")")
    rw:Hide()
    Wait(12 * 3600)
    Check(Calls(function() Chat(Grey(4)) end) > 0 and Calls(function() Chat(Grey(5)) end) == 0, "redraw: the first drop of another night redraws once")

    -- another tab in front: the page is drawn when it is back
    Tab("master")
    Chat("Bob receives loot: " .. L(4, 16802, "Arcanist Belt") .. ".")
    Tab("loot")
    Check(Loot(r) == "|cff8888883|r", "redraw: what dropped while another tab was up is there on the way back (" .. Loot(r) .. ")")
    Tab("settings")
    Chat("Bob receives loot: " .. L(4, 16803, "Arcanist Gloves") .. ".")
    LootLedgerFrame:Hide()
    Chat("Bob receives loot: " .. L(4, 16804, "Arcanist Robe") .. ".")
    NS.ShowHistory("loot")
    Check(Loot(r) == "|cff8888885|r", "redraw: and when the window is opened on it again (" .. Loot(r) .. ")")
    Tab("groups")
    Chat("Bob receives loot: " .. L(4, 16805, "Felheart Gloves") .. ".")
    NS.ShowRun(r)
    Check(Loot(r) == "|cff8888886|r" and select(2, NS.HistoryState()) == r, "redraw: and when a session is opened from elsewhere")
    LootLedgerFrame:Hide()
    Check(Calls(function() NS.ShowHistory("loot") end, "StatusText") == 1, "redraw: opening the window draws the page once")

    -- the quality shown, picked on the Loot tab, for what the pinned list says of a player
    local raid = NS.NewGroup("Quiet Raid")
    local rr = NS.NewRun({ group = raid.id, inst = "Quiet Hall", map = 9902, kind = "raid" })
    rr.loot[1] = { t = NOW, item = 16900, link = L(3, 16900, "Blue Ring"), q = 3, n = 1, to = "Quiet One", how = "loot", src = "trash" }
    rr.loot[2] = { t = NOW + 1, item = 16901, link = L(4, 16901, "Purple Ring"), q = 4, n = 1, to = "Quiet One", how = "loot", src = "trash" }
    NS.Changed()
    FlushTimers()
    local before = NS.PhaseLoot("Quiet One")[1].n
    qualityDD:Click()
    FindMenu().onPick(4)
    FlushTimers()
    Check(before == 2 and NS.PhaseLoot("Quiet One")[1].n == 1, "redraw: a quality picked on the Loot tab counts for the players' phase loot as well")
    db.minQuality = 2

    -- a day line opened or closed
    db.groupDays = true
    NS.ShowRun(rr)
    FlushTimers()
    local day
    for i, x in ipairs(runList.data) do
        if x.fold then day = runList.rows[i] end
    end
    local open = day.item.open
    Check(Calls(function() day:Click("LeftButton") end) == 0 and day.item.open == not open and RowOf(rr) == nil, "redraw: a click on a day line redraws the list alone")
    day:Click("LeftButton")
    db.groupDays = false

    -- the summary: opening a player's line adds nothing up again, a new drop does
    NS.ShowHistory("loot")
    NS.SetViewGroup(raid.id)
    FlushTimers()
    runList.rows[1]:Click("LeftButton")
    FlushTimers()
    local pane = select(7, NS.HistoryState())
    Check(select(2, NS.HistoryState()).summary and #pane.list.data == 1 and pane.list.rows[1].kept:GetText():find("2", 1, true) ~= nil, "summary: (a player with two drops)")
    Check(Calls(function() pane.list.rows[1]:Click("LeftButton") end, "PhaseSummary") == 0 and #pane.list.data == 3, "summary: a player's line opens without adding the phase up again")
    Check(Calls(function() pane.heads.runs:Click("LeftButton") end, "PhaseSummary") == 0 and pane.heads.runs.text:GetText():find(" v", 1, true) ~= nil,
        "summary: and so does another order")
    pane.heads.role:Click("LeftButton")
    NS.AddEntry(rr, { item = 16902, link = L(4, 16902, "Second Ring"), q = 4, to = "Quiet One", how = "loot", src = "trash" })
    FlushTimers()
    Check(#pane.list.data == 4 and pane.list.rows[1].kept:GetText():find("3", 1, true) ~= nil, "summary: a new drop is added up")
    pane.list.rows[1]:Click("LeftButton")
    LootLedgerFrame:Hide()

    -- how many drops of a session are shown
    local function Truth(x)
        local n = 0
        for _, e in ipairs(x.loot) do
            if NS.Shown(e) then n = n + 1 end
        end
        return n
    end
    local function Counts(n) return NS.ShownCount(rr) == n and Truth(rr) == n end
    Check(Counts(3) and Counts(3), "count: the drops shown")
    db.minQuality = 4
    Check(Counts(2), "count: follows the quality shown")
    db.minQuality = 2
    NS.SetIgnored(16901, true, "Purple Ring")
    Check(Counts(2), "count: follows an item being ignored")
    NS.SetIgnored(16901, false)
    Check(Counts(3), "count: and not any more")
    -- out of the middle and in before the end between two looks: as many drops as before, and the same last one
    NS.DeleteEntry(rr, rr.loot[2])
    local last = rr.loot[2]
    -- (its time is before both of those left)
    NS.MergeRun(rr, { kind = "raid", inst = "Quiet Hall", map = 9902, start = NOW, bosses = {}, roster = {}, loot = {
        { t = NOW - 10, item = 2589, link = L(1, 2589, "Linen Cloth"), q = 1, n = 1, to = "Quiet Two", how = "loot" } } }, "Alice Dawn", "quietkey", "mine")
    Check(#rr.loot == 3 and rr.loot[3] == last and Counts(2), "count: follows a delete from the middle and a merge into it (" .. NS.ShownCount(rr) .. ")")
    NS.UnmergeRun(rr, 1)
    table.insert(rr.loot, 2, { t = NOW, item = 16903, q = 4, n = 1, to = "Quiet One", how = "loot", src = "trash" })
    Check(#rr.loot == 3 and rr.loot[3] == last and Counts(3), "count: and the merge taken out again")
    local realInfo = GetItemInfo
    local bare = { t = NOW + 5, item = 16904, n = 1, to = "Quiet One", how = "gargul", src = "trash" }
    NS.AddEntry(rr, bare)
    local unknown = Counts(3)
    GetItemInfo = function(id) return "Late Ring", L(4, 16904, "Late Ring"), 4 end
    NS.ItemLink(bare)
    GetItemInfo = realInfo
    Check(unknown and bare.q == 4 and Counts(4), "count: follows a quality the game only knew later")
    NS.GargulAward({ gl = "quiet-1", item = 16905, link = L(4, 16905, "Awarded Ring"), to = "Bob Stonefist", by = NS.Me() })
    local gr
    for _, x in ipairs(NS.AllRuns()) do
        for _, e in ipairs(x.loot) do
            if e.gl == "quiet-1" then gr = x end
        end
    end
    local n = gr and NS.ShownCount(gr)
    NS.GargulUnaward("quiet-1")
    Check(gr and NS.ShownCount(gr) == n - 1 and Truth(gr) == n - 1, "count: follows a Gargul award taken back")

    -- the squares by the names, without a redraw of everything
    NS.ShowRun(r)
    FlushTimers()
    local grid = select(5, NS.HistoryState())
    db.view = "grid"
    NS.RefreshHistory()
    local mark
    for _, row in ipairs(grid.rows) do
        if row:IsShown() and row.who.name == "Bob Stonefist" then mark = row.scan end
    end
    local wasGear = db.gear["Bob Stonefist"]
    db.gear["Bob Stonefist"] = nil
    Check(mark and Calls(NS.GearUIRefresh) == 0 and mark.state == nil, "scan: (Bob isn't inspected yet)")
    db.gear["Bob Stonefist"] = { t = NOW }
    Check(Calls(NS.GearUIRefresh) == 0 and mark.state == "today" and mark:IsShown(), "scan: his square turns green when the inspect is in, and nothing else is redrawn")
    db.gear["Bob Stonefist"] = wasGear
    LootLedgerFrame:Hide()

    -- the lockout, which the game tells again and again
    SAVED = { { "Quiet Hall", 4711, 5000 } }
    Enter({ name = "Quiet Hall", kind = "raid", map = 9902 })
    local lr = NS.CurrentRun()
    lr.lock, lr.prov = nil, true
    Check(Calls(function() FireEvent("UPDATE_INSTANCE_INFO") end) == 1 and lr.lock == 4711 and not lr.prov, "redraw: a lockout that is new redraws")
    lr.reset = nil
    Check(Calls(function() FireEvent("UPDATE_INSTANCE_INFO") end) == 0 and lr.reset == NOW + 5000, "redraw: told again it doesn't; the reset time is kept up to date")
    NS.DeleteRun(lr)
    SAVED = wasSaved
    Enter(nil)

    -- a name from a roll line, as the group has the player
    local function Who(name) return (NS.RollParse(name .. " rolls 5 (1-100)")) end
    Check(Calls(function() Check(Who("Bob") == "Bob Stonefist" and Who("Zed Nobody") == "Zed Nobody", "name: a first name is the group member's; a whole name stays as it is") end, "ReadRoster") == 0,
        "name: neither reads the group again")
    UNITS.party3 = { "Newt", "Fresh", "MAGE" } -- the game hasn't said yet that the group changed
    Check(Who("Newt") == "Newt Fresh", "name: somebody who isn't in the group as last read is looked for again")
    UNITS.party3 = { "Bob", "Other", "MAGE" }
    FireEvent("GROUP_ROSTER_UPDATE")
    FlushTimers()
    Check(Who("Bob") == "Bob" and Who("Nobody") == "Nobody", "name: two of that name, or none: left as it came")

    -- the calendar's list of instances is made when it is opened
    NS.ShowCalendar(raid.id)
    FlushTimers()
    local _, _, _, _, parts = NS.CalendarState()
    -- (plans from before there were types ask for the list themselves, to tell theirs)
    local wasPlans = db.plans
    db.plans = {}
    local asks = Calls(function() NS.Changed() FlushTimers() end, "InstancesOf")
    db.plans = wasPlans
    Check(parts.inst:IsVisible() and asks == 0, "calendar: a redraw doesn't ask for every instance there is (" .. asks .. ")")
    parts.inst:Click("LeftButton")
    FindMenu().onPick(false)
    FlushTimers()
    Check(parts.inst.text:GetText() == "|cffffd100Placeholder|r", "calendar: nothing picked is a placeholder")
    parts.inst:Click("LeftButton")
    local pick = FindMenu().data[2]
    if pick then
        FindMenu().onPick(pick.value)
        FlushTimers()
    end
    Check(pick and parts.inst.text:GetText() == pick.label, "calendar: the one picked is named (" .. tostring(parts.inst.text:GetText()) .. ")")
    LootLedgerFrame:Hide()

    -- the buffs a group brings: drawn again for another spec or player, and for nothing else
    NS.AddMember(raid, "Quiet One", "WARRIOR")
    NS.SetSpec(raid, "Quiet One", "arms")
    NS.ShowMembers(raid)
    FlushTimers()
    Check(Calls(function() NS.Changed() FlushTimers() end, "BuffSummary") == 0, "buffs: the same players with the same specs aren't added up again")
    Check(Calls(function() NS.SetSpec(raid, "Quiet One", "fury") FlushTimers() end, "BuffSummary") == 1, "buffs: another spec is, with the same role too")
    Check(Calls(function() NS.AddMember(raid, "Quiet Two", "MAGE") FlushTimers() end, "BuffSummary") == 1, "buffs: and another player")
    LootLedgerFrame:Hide()

    -- a roll type's colour from the picker, which gives an opacity with it
    NS.ShowHistory("settings")
    FlushTimers()
    local swatch
    for _, f in ipairs(ALL_FRAMES()) do
        if not swatch and rawget(f, "swatch") and rawget(f, "num") then swatch = f.swatch end
    end
    local realPick, col = NS.UI.PickColor, NS.RollTypeRows()[1].color
    local cr, cg, cb = col.r, col.g, col.b
    NS.UI.PickColor = function(_, done) done({ r = 0.25, g = 0.5, b = 0.75, a = 0.5 }) end
    swatch:Click("LeftButton")
    NS.UI.PickColor = realPick
    FlushTimers()
    col = NS.RollTypeRows()[1].color
    Check(col.r == 0.25 and col.b == 0.75 and col.a == nil and db.rollTypes[1].color.a == nil, "kinds: a colour picked is kept without the picker's opacity")
    col.r, col.g, col.b = cr, cg, cb
    LootLedgerFrame:Hide()

    -- asked twice for a session that is on its way
    local asked = NS.CurrentRun() or r
    asked.share = "quietaa1"
    local function Ask(key) FireEvent("CHAT_MSG_ADDON", "LootLedgerShare", "1\tQ\t" .. key, "WHISPER", "Quiet-Asker") end
    Check(Calls(function() Ask("quietaa1") Ask("quietaa1") end, "PackRun") == 1, "share: asked again while it is being sent, a session isn't packed again")
    Check(Calls(function() Ask("quietzz9") end, "PackRun") == 0, "share: nor is anything for a key that is nobody's")

    NS.DeleteRun(rr)
    NS.DeleteRun(r)
    NS.DeleteGroup(raid.id)
    RAID, GROUPED, UNITS.party1, UNITS.party2, UNITS.party3 = wasRaid, wasGrouped, wasParty[1], wasParty[2], wasParty[3]
    NOW, CLOCK, db.minQuality, db.groupDays, db.recipeFollow = wasNow, wasClock, wasQuality, wasDays, wasFollow
    FireEvent("GROUP_ROSTER_UPDATE")
    NS.SetViewGroup(wasView)
    NS.SetViewAll(wasAll)
    NS.Changed()
    FlushTimers()
    PRINTED = {}
end)()

---------------------------------------------------------
--  Loot decisions between the ledgers of a group (Sync.lua)
---------------------------------------------------------
;(function()
    local wasRaid, wasGrouped, wasNow, wasClock = RAID, GROUPED, NOW, CLOCK
    local wasChat, wasAsk = db.chat, db.masterAsk
    local wasMethod, wasUnit, wasLead, wasAssist, wasInfo = GetLootMethod, UnitIsUnit, UnitIsGroupLeader, UnitIsGroupAssistant, C_ChatInfo
    local wasRun, pick = NS.GroupRun(), NS.Group(NS.PICKUP)
    local wasDe, wasBank = pick.de, pick.bank
    -- the sessions of the checks before this are a day old: not looked at here
    NOW, CLOCK = NOW + 24 * 3600, CLOCK + 24 * 3600
    local SENT = {}
    local LEADER, ASSIST, MASTER = "raid2", {}, nil
    local function U(unit) return unit == "player" and "raid1" or unit end
    function UnitIsGroupLeader(unit) return U(unit) == LEADER end
    function UnitIsGroupAssistant(unit) return ASSIST[U(unit)] or false end
    function UnitIsUnit(a, b) return U(a) == U(b) end
    function GetLootMethod()
        if not MASTER then return "group" end
        return "master", MASTER == "raid1" and 0 or nil, tonumber(MASTER:match("%d+"))
    end
    C_ChatInfo = { SendAddonMessage = function(prefix, msg, channel) SENT[#SENT + 1] = prefix .. "/" .. channel .. "/" .. msg end,
        RegisterAddonMessagePrefix = function() end }
    db.chat, db.masterAsk = false, false
    RAID, GROUPED = true, true
    FireEvent("GROUP_ROSTER_UPDATE")
    FlushTimers()

    local me, bob, alice, tessa = NS.Me(), "Bob Stonefist", "Alice Dawn", "Tessa Quill"
    local run = NS.NewRun({ inst = "Sync Raid", map = 99931, kind = "raid" })
    run.bosses[1] = { id = 99301, name = "Sync Boss", t = NOW }
    -- a drop as it is written down from the pick-up line in chat
    local function Drop(item, name, to, boss)
        local e = NS.AddEntry(run, { item = item, link = L(4, item, name), q = 4, n = 1, to = to, how = "ml",
            src = boss and "boss" or "trash", boss = boss, tag = false })
        e.tag = nil
        NS.SyncSeen(run, e, "fresh")
        return e
    end
    -- the sync messages sent since SENT was emptied, each as its fields
    local function Msgs(kind)
        local list = {}
        for _, line in ipairs(SENT) do
            local body = line:match("^LootLedgerSync/RAID/(.*)$")
            if body then
                local f = {}
                for part in (body .. "\t"):gmatch("(.-)\t") do f[#f + 1] = part end
                if not kind or f[2] == kind then list[#list + 1] = f end
            end
        end
        return list
    end
    local function Flush()
        for _ = 1, 6 do FlushTimers() end
    end
    local function Go()
        NS.Changed()
        Flush()
    end
    local function Hear(from, ...)
        FireEvent("CHAT_MSG_ADDON", "LootLedgerSync", table.concat({ "1", ... }, "\t"), "RAID", from)
        Flush()
    end
    local function Of(item)
        local found, n = nil, 0
        for _, e in ipairs(run.loot) do
            if e.item == item then found, n = e, n + 1 end
        end
        return found, n
    end
    local function Printed() return table.concat(PRINTED, " | ") end

    -- sending: this player is the master looter
    db.sync = true
    MASTER = "raid1"
    local a = Drop(99311, "Sync Blade", me, 1)
    local b = Drop(99312, "Sync Token", me, 1)
    local c = Drop(99312, "Sync Token", me, 1)
    Go()
    Check(#Msgs() == 0 and select(3, NS.SyncState()) == true, "sync: how the drops are when it starts is not sent")
    NS.MoveToPlayer(run, a, bob)
    Go()
    local m = Msgs("A")
    Check(#m == 1 and m[1][1] == "1" and #(a.sy or "") == 6 and m[1][3] == a.sy and m[1][4] == "99311" and m[1][5] == tostring(a.t)
        and m[1][6] == bob and m[1][7] == "ml" and m[1][8] == "" and m[1][10] == "" and m[1][11] == "4" and m[1][12] == "99301"
        and m[1][13] == a.link, "sync: a drop given to a player goes to the group: item, time, who, boss and link (" .. tostring(SENT[#SENT]) .. ")")
    SENT = {}
    Go()
    Check(#Msgs() == 0, "sync: and it is not sent again while nothing changes")
    b.to, b.cls, b.how, b.roll, b.pick = alice, "MAGE", "roll", 87, "Main spec"
    c.tag = "de"
    NS.SetOffSpec(c, true)
    Go()
    m = Msgs("A")
    Check(#m == 2 and m[1][3] == b.sy and m[1][6] == alice and m[1][7] == "roll" and m[1][8] == "87" and m[1][9] == "Main spec" and m[1][11] == "4",
        "sync: a roll's winner goes with the roll and what it was for (" .. tostring(SENT[1]) .. ")")
    Check(#m == 2 and m[2][3] == c.sy and c.sy ~= b.sy and m[2][6] == me and m[2][10] == "de" and m[2][11] == "4o",
        "sync: a mark and off spec go too; two of one item have a key each (" .. tostring(SENT[2]) .. ")")
    SENT = {}
    NS.MoveEntry(run, a, { trash = true })
    Go()
    m = Msgs("A")
    Check(#m == 1 and m[1][3] == a.sy and m[1][11] == "4h" and m[1][12] == "0", "sync: a drop put under Trash by hand says where it is (" .. tostring(SENT[1]) .. ")")

    -- only the master looter, the leader and a raid's assistants send
    MASTER = "raid2"
    SENT = {}
    NS.MoveToPlayer(run, a, tessa)
    Go()
    Check(#Msgs() == 0 and select(3, NS.SyncState()) == false, "sync: a player who is none of those sends nothing")
    ASSIST.raid1 = true
    Go()
    Check(#Msgs() == 0, "sync: made an assistant, what they changed before stays theirs")
    NS.MoveToPlayer(run, a, bob)
    Go()
    Check(#Msgs("A") == 1 and Msgs("A")[1][6] == bob, "sync: what an assistant changes is sent")
    db.sync = false
    NS.MoveToPlayer(run, a, alice)
    Go()
    Check(#Msgs("A") == 1, "sync: with the setting off nothing is sent")
    db.sync = true
    ASSIST.raid1 = nil
    Go()

    -- taking: this player decides nothing, Bob is the master looter and the leader
    local d = Drop(99321, "Sync Helm", bob, 1)
    Go()
    db.chat = true
    PRINTED = {}
    local at = tostring(NOW + 2)
    Hear("Bob-Stonefist", "A", "kaaaa1", "99321", at, alice, "roll", "91", "Main spec", "", "4", "99301", d.link)
    Check(d.to == alice and d.cls == "MAGE" and d.how == "roll" and d.roll == 91 and d.pick == "Main spec" and d.sy == "kaaaa1" and d.sby == bob,
        "sync: the loot master's decision is put on this ledger's drop of that item")
    Check(Printed():find("Bob Stonefist's ledger: ", 1, true) and Printed():find("to Alice Dawn (Main spec roll 91)", 1, true),
        "sync: and chat says so (" .. Printed() .. ")")
    -- several at once are one chat line
    PRINTED = {}
    for i = 1, 4 do
        FireEvent("CHAT_MSG_ADDON", "LootLedgerSync", table.concat({ "1", "A", "kaaaa1", "99321", at, i % 2 == 1 and tessa or alice,
            "roll", "91", "Main spec", "", "4", "99301" }, "\t"), "RAID", "Bob-Stonefist")
    end
    Flush()
    Check(d.to == alice and #PRINTED == 1 and Printed() == "|cffffd100LootLedger:|r 4 loot decisions synced from Bob Stonefist's ledger.",
        "sync: several decisions at once are one chat line (" .. Printed() .. ")")
    db.chat = false
    local n = #run.loot
    Hear("Bob-Stonefist", "A", "kaaaa1", "99321", at, bob, "ml", "", "", "", "4", "99301")
    Check(d.to == bob and d.cls == "WARRIOR" and d.how == "ml" and d.roll == nil and d.pick == nil and #run.loot == n, "sync: taken back, it is the loot master's again")
    Hear("Bob-Stonefist", "A", "kaaaa1", "99321", at, bob, "ml", "", "", "", "4u", "99301")
    Check(d.to == bob and d.held == true and NS.IsHeld(d) and #run.loot == n, "sync: held by the loot master and not handed out, it is unassigned here too")
    Hear("Bob-Stonefist", "A", "kaaaa1", "99321", at, bob, "ml", "", "", "", "4", "99301")
    Check(d.held == nil and not NS.IsHeld(d), "sync: and the loot master's own once their ledger says so")
    Hear("Tessa-Quill", "A", "kaaaa1", "99321", at, tessa, "ml", "", "", "", "4", "99301")
    Check(d.to == bob, "sync: a player who doesn't decide is not listened to")
    ASSIST.raid4 = true
    Hear("Tessa-Quill", "A", "kaaaa1", "99321", at, tessa, "ml", "", "", "de", "4o", "99301")
    Check(d.to == tessa and d.tag == "de" and NS.IsOffSpec(d) and d.sby == tessa, "sync: an assistant is; the mark and off spec come with it")
    ASSIST.raid4 = nil
    db.sync = false
    Hear("Bob-Stonefist", "A", "kaaaa1", "99321", at, bob, "ml", "", "", "", "4", "99301")
    Check(d.to == tessa, "sync: with the setting off nothing is taken")
    db.sync = true

    -- two of one item: a key takes one drop each
    local x, y = Drop(99322, "Sync Shard", bob, 1), Drop(99322, "Sync Shard", bob, 1)
    n = #run.loot
    Hear("Bob-Stonefist", "A", "kbbbb1", "99322", tostring(NOW), alice, "ml", "", "", "", "4", "99301")
    Hear("Bob-Stonefist", "A", "kbbbb2", "99322", tostring(NOW), tessa, "ml", "", "", "", "4", "99301")
    Check(((x.to == alice and y.to == tessa) or (x.to == tessa and y.to == alice)) and x.sy ~= y.sy and #run.loot == n,
        "sync: two of one item each get their own decision")
    Hear("Bob-Stonefist", "A", "kbbbb3", "99322", tostring(NOW), alice, "ml", "", "", "", "4", "99301")
    Check(#run.loot == n, "sync: a second name for a drop that already says the same is nothing new")
    local twin = x.to == alice and x or y
    Check(twin.sya == "kbbbb3" and twin.sy ~= "kbbbb3", "sync: the drop keeps the second name beside its own")
    Hear("Bob-Stonefist", "A", "kbbbb3", "99322", tostring(NOW), bob, "ml", "", "", "", "4", "99301")
    Check(twin.to == bob and #run.loot == n and (twin == x and y or x).to == tessa, "sync: and what comes under that name later is for that drop, not a new one")

    -- a drop this ledger never saw
    local ring = L(4, 99323, "Sync Ring")
    Hear("Bob-Stonefist", "A", "kcccc1", "99323", tostring(NOW - 30), alice, "roll", "55", "Off spec", "", "4o", "99301", ring)
    local made, count = Of(99323)
    Check(count == 1 and made.to == alice and made.cls == "MAGE" and made.how == "roll" and made.roll == 55 and made.src == "boss" and made.boss == 1
        and made.link == ring and made.q == 4 and made.t == NOW - 30 and made.sy == "kcccc1" and made.sby == bob and NS.IsOffSpec(made)
        and made.tag == nil, "sync: a drop this ledger never saw is written down from the message")
    Check(run.loot[1] == made and #run.loot == n + 1, "sync: in among the others by its time")
    Hear("Bob-Stonefist", "A", "kcccc1", "99323", tostring(NOW - 30), alice, "roll", "55", "Off spec", "", "4o", "99301", ring)
    Check(select(2, Of(99323)) == 1, "sync: heard again, it is not written down twice")

    -- what isn't as it should be is left alone
    n = #run.loot
    Hear("Bob-Stonefist", "A", "kdddd1", "99324", tostring(NOW), alice, "bogus", "", "", "", "4", "0")
    Hear("Bob-Stonefist", "A", "kd|dd1", "99324", tostring(NOW), alice, "ml", "", "", "", "4", "0")
    Hear("Bob-Stonefist", "A", "kdddd2", "99324", tostring(NOW), "", "ml", "", "", "", "4", "0")
    Hear("Bob-Stonefist", "A", "kdddd2", "99324", tostring(NOW - 30 * 86400), alice, "ml", "", "", "", "4", "0")
    Hear("Bob-Stonefist", "2", "A", "kdddd2", "99324", tostring(NOW), alice, "ml", "", "", "", "4", "0")
    Check(#run.loot == n and NS.syncError == nil, "sync: a message that isn't as it should be changes nothing (" .. tostring(NS.syncError) .. ")")
    Hear("Bob-Stonefist", "A", "kdddd3", "99324", tostring(NOW), alice, "ml", "", "", "", "3", "0", "|TInterface\\Icons\\x:0|t|Hitem:99324|h[x]|h")
    made = Of(99324)
    Check(made and made.link == nil and made.q == 3 and made.src == "trash" and made.to == alice, "sync: a link that is more than an item link is left out")

    -- put under a boss by hand over there
    local z = Drop(99325, "Sync Cloak", bob)
    Hear("Bob-Stonefist", "A", "keeee1", "99325", tostring(NOW), bob, "ml", "", "", "", "4h", "99301")
    Check(z.src == "boss" and z.boss == 1 and z.hand == true and z.to == bob, "sync: a drop the loot master put under a boss is moved there")

    -- the rolls of the loot master's roll, as this player's chat had them
    if NS.RollSession() == nil then
        local w = Drop(99326, "Sync Staff", bob, 1)
        FireEvent("CHAT_MSG_ADDON", "LootLedger", "1\tS\t7.1\t99326\t20\t" .. w.link, "RAID", "Bob-Stonefist")
        FireEvent("CHAT_MSG_SYSTEM", "Alice-Dawn rolls 64 (1-100)")
        FireEvent("CHAT_MSG_SYSTEM", "Tessa-Quill rolls 20 (1-100)")
        FireEvent("CHAT_MSG_ADDON", "LootLedger", "1\tE\t7.1", "RAID", "Bob-Stonefist")
        Flush()
        Hear("Bob-Stonefist", "A", "kffff1", "99326", tostring(NOW), alice, "roll", "64", "Main spec", "", "4", "99301")
        Check(w.to == alice and type(w.rolls) == "table" and #w.rolls == 2 and w.rolls[1].name == alice and w.rolls[1].n == 64
            and w.rolls[2].name == tessa, "sync: the rolls this player saw go on the drop with the winner")
    else
        Check(false, "sync: a roll was left open by the checks before")
    end

    -- catching up: a player who doesn't decide asks
    SENT, PRINTED = {}, {}
    local asked = NS.SyncNow()
    Flush()
    Check(asked == true and #Msgs("H") == 1 and #Msgs("A") == 0 and Printed():find("asked the loot master", 1, true),
        "sync: /ll sync asks the loot master for a player who doesn't decide (" .. Printed() .. ")")
    SENT = {}
    CLOCK = CLOCK + 60
    RAID, GROUPED = false, false
    FireEvent("GROUP_ROSTER_UPDATE")
    Flush()
    Check(#Msgs() == 0, "sync: outside a group nothing is asked")
    RAID, GROUPED = true, true
    FireEvent("GROUP_ROSTER_UPDATE")
    Flush()
    Check(#Msgs("H") == 1, "sync: joining a group asks")
    FireEvent("PLAYER_ENTERING_WORLD")
    Flush()
    Check(#Msgs("H") == 1, "sync: and not again within half a minute")

    -- the master looter answers with everything decided
    MASTER = "raid1"
    Go()
    local old = Drop(99327, "Sync Legs", me, 1)
    old.pid, old.to, old.cls = 99999, alice, "MAGE" -- handed out by a version before this one: it has no key
    NS.SyncSeen(run, old)
    Go()
    SENT = {}
    FireEvent("CHAT_MSG_ADDON", "LootLedgerSync", "1\tH", "RAID", "Bob-Stonefist")
    FireEvent("CHAT_MSG_ADDON", "LootLedgerSync", "1\tH", "RAID", "Alice-Dawn")
    Flush()
    local keys, twice = {}, false
    for _, f in ipairs(Msgs("A")) do
        if keys[f[3]] then twice = true end
        keys[f[3]] = f
    end
    Check(keys[a.sy] and keys[b.sy] and keys[c.sy] and keys.kaaaa1 and keys.kcccc1 and not twice,
        "sync: asked, the master looter sends every decided drop again, once for two asks at the same moment (" .. #Msgs("A") .. ")")
    Check(old.sy ~= nil and keys[old.sy] and keys[old.sy][6] == alice, "sync: with the ones handed out before this version")
    local plain = Drop(99328, "Sync Dust", me, 1)
    SENT, PRINTED = {}, {}
    NS.SyncNow()
    Flush()
    keys = {}
    for _, f in ipairs(Msgs("A")) do keys[f[3]] = f end
    Check(plain.sy == nil and keys[a.sy] and #Msgs("H") == 0 and Printed():find("sending " .. #Msgs("A") .. " loot decisions", 1, true),
        "sync: /ll sync sends them for the master looter, and not a drop nothing was decided about (" .. Printed() .. ")")

    -- nobody else answers while there is a master looter
    MASTER = "raid2"
    ASSIST.raid1 = true
    Go()
    SENT = {}
    Hear("Alice-Dawn", "H")
    Check(#Msgs("A") == 0, "sync: an assistant doesn't answer for the master looter")
    ASSIST.raid1 = nil
    MASTER, LEADER = nil, "raid1"
    Go()
    SENT = {}
    Hear("Alice-Dawn", "H")
    Check(#Msgs("A") > 0, "sync: with no master looter the leader answers")

    -- end to end: picked up as the master looter in a raid, handed out from the Loot master list
    MASTER, LEADER = "raid1", "raid2"
    local wasPinned = db.masterPinShown
    Enter({ name = "Sync Depths", kind = "raid", map = 99932 })
    Go()
    SENT = {}
    local crown = L(4, 99331, "Sync Crown")
    Chat("You receive loot: " .. crown .. ".")
    Flush()
    local live = NS.CurrentRun()
    local got = live and live.loot[#live.loot]
    local p
    for _, item in ipairs(NS.Pending()) do
        if item.item == 99331 then p = item end
    end
    Check(got ~= nil and got.item == 99331 and got.to == me and got.how == "ml" and p ~= nil and got.pid == p.id and #Msgs("A") == 0,
        "sync: a pick-up is in everybody's chat and is not sent")
    Check(got ~= nil and got.held == true and NS.MasterLooterName() == me, "sync: what I took as master looter is unassigned (" .. tostring(NS.MasterLooterName()) .. ")")
    if p then
        NS.RollAward(p, bob, { roll = 77, pick = "Main spec" })
        Flush()
        m = Msgs("A")
        Check(#m == 1 and m[1][3] == got.sy and m[1][4] == "99331" and m[1][6] == bob and m[1][7] == "roll" and m[1][8] == "77"
            and m[1][9] == "Main spec" and m[1][13] == crown, "sync: the winner named on the Loot master list goes to the group (" .. tostring(SENT[1]) .. ")")
        SENT = {}
        NS.RollUnaward(p)
        Flush()
        m = Msgs("A")
        Check(#m == 1 and m[1][3] == got.sy and m[1][6] == me and m[1][7] == "ml" and m[1][8] == "", "sync: and so does taking the decision back (" .. tostring(SENT[1]) .. ")")
        Check(#m == 1 and tostring(m[1][11]):find("u", 1, true) ~= nil and got.held == true, "sync: which is sent as unassigned (" .. tostring(m[1] and m[1][11]) .. ")")
        NS.RollAward(p, me, {}) -- it is where it goes: off the list
        Flush()
    end
    if live then NS.DeleteRun(live) end
    Enter(nil)
    if NS.MasterPin() and not wasPinned then NS.ShowMasterPin(false) end
    db.masterPinShown = wasPinned
    Check(NS.syncError == nil and NS.captureError == nil and NS.rollError == nil,
        "sync: nothing threw (" .. tostring(NS.syncError or NS.captureError or NS.rollError) .. ")")

    NS.DeleteRun(run)
    NS.heardRolls = nil
    db.sync, db.chat, db.masterAsk = false, wasChat, wasAsk
    GetLootMethod, UnitIsUnit, UnitIsGroupLeader, UnitIsGroupAssistant, C_ChatInfo = wasMethod, wasUnit, wasLead, wasAssist, wasInfo
    RAID, GROUPED, NOW, CLOCK = wasRaid, wasGrouped, wasNow, wasClock
    FireEvent("GROUP_ROSTER_UPDATE")
    pick.de, pick.bank = wasDe, wasBank
    if wasRun and NS.GroupRun() ~= wasRun then NS.StartGroupRun(wasRun.id) end
    NS.Changed()
    FlushTimers()
    PRINTED = {}
end)()

---------------------------------------------------------
--  Unassigned: what the master looter holds to be handed out
---------------------------------------------------------
;(function()
    local wasAll, wasGroup, wasQuality, wasView = NS.ViewAll(), NS.ViewGroup(), db.minQuality, db.view
    db.minQuality, db.view = 2, "grid"
    local g = NS.NewGroup("Held Team")
    NS.AddMember(g, "Lee Master", "WARRIOR")
    NS.AddMember(g, "Ann One", "MAGE")
    local function Link(id, name) return ("|cffa335ee|Hitem:%d::::::::|h[%s]|h|r"):format(id, name) end
    local run = NS.NewRun({ group = g.id, inst = "Molten Core", kind = "raid" })
    run.bosses[1] = { id = 9001, name = "Ragnaros", t = NOW - 200 }
    run.roster = { ["Lee Master"] = "WARRIOR", ["Ann One"] = "MAGE" }
    local kept = { item = 47001, link = Link(47001, "Kept Blade"), q = 4, to = "Lee Master", cls = "WARRIOR", src = "boss", boss = 1, t = NOW - 100, how = "ml" }
    local wait = { item = 47002, link = Link(47002, "Waiting Robe"), q = 4, to = "Lee Master", cls = "WARRIOR", src = "boss", boss = 1, t = NOW - 90, how = "ml", held = true }
    local dust = { item = 47003, link = Link(47003, "Dusted Ring"), q = 4, to = "Lee Master", cls = "WARRIOR", src = "boss", boss = 1, t = NOW - 80, how = "ml", held = true, tag = "de" }
    local won = { item = 47004, link = Link(47004, "Won Staff"), q = 4, to = "Ann One", cls = "MAGE", src = "boss", boss = 1, t = NOW - 70, how = "roll", roll = 77, pick = "Main spec" }
    run.loot[1], run.loot[2], run.loot[3], run.loot[4] = kept, wait, dust, won
    NS.Changed()
    FlushTimers()
    local function Lee()
        local people, _, _, sent, held = NS.PhaseSummary(g, #NS.Phases(g))
        for _, p in ipairs(people) do
            if p.name == "Lee Master" then return p, held, sent end
        end
        return nil, held, sent
    end

    Check(NS.IsHeld(wait) and not NS.IsHeld(kept) and not NS.IsHeld(won) and not NS.IsHeld(dust),
        "held: a drop the master looter holds to hand out; one marked for the disenchanter isn't")
    Check(NS.HowText(wait) == "Unassigned" and NS.HowText(kept) == "Master loot", "held: it reads Unassigned (" .. NS.HowText(wait) .. ")")
    local lee, held, sent = Lee()
    Check(lee ~= nil and lee.kept == 1 and lee.all == 1 and #lee.loot == 1 and lee.loot[1].e == kept,
        "held: it isn't in the master looter's count (" .. tostring(lee and lee.kept) .. ")")
    Check(held ~= nil and #held.loot == 1 and held.loot[1].e == wait and held.loot[1].run == run and sent.de == 1,
        "held: the summary's numbers have it apart, like what was disenchanted")
    local mine = NS.PhaseLoot("Lee Master")
    Check(#mine == 1 and mine[1].n == 1 and #mine[1].loot == 1 and mine[1].loot[1].e == kept, "held: nor in what the roll lines count for them")

    -- searching
    local found = NS.SearchPeople("lee", { run }, { g })
    Check(#found == 1 and #found[1].loot == 1 and found[1].loot[1].e == kept, "held: a player found by name has their own loot under them, not what they hold")
    found = NS.SearchLoot("unassigned", { run })
    Check(#found == 1 and found[1].e == wait and #NS.SearchLoot("lee", { run }) == 3, "held: found by the word, and by who is holding it")
    found = NS.SearchLoot("warrior", { run })
    Check(#found == 1 and found[1].e == kept, "held: not by the holder's class")

    -- the summary
    NS.ShowHistory("loot")
    NS.SetViewGroup(g.id)
    FlushTimers()
    local frame, _, _, _, grid, _, summary = NS.HistoryState()
    Check(summary:IsShown(), "held: the group's summary is up")
    local at
    for i, row in ipairs(summary.list.data) do
        if row.held then at = i end
    end
    Check(at ~= nil and #summary.list.data[at].held.loot == 1 and summary.list.data[at + 1] and summary.list.data[at + 1].sent ~= nil,
        "held: the summary has an Unassigned line under the players, over Disenchanted")
    if at then
        local line = summary.list.rows[at]
        Check(line.text:GetText():find("Unassigned", 1, true) and line.text:GetText():find("+", 1, true) and line.note:GetText():find("1 drop not handed out yet", 1, true),
            "held: it says how many (" .. tostring(line.note:GetText()) .. ")")
        TIP = {}
        line:GetScript("OnEnter")(line)
        Check(TIP[1] and TIP[1]:find("Unassigned", 1, true) and TIP[3] == "Click to list the drops.", "held: its tooltip (" .. table.concat(TIP, " | ") .. ")")
        TIP = nil
        line:Click("LeftButton")
        FlushTimers()
        local under = summary.list.data[at + 1]
        Check(under and under.e == wait and summary.list.rows[at + 1].note:GetText():find("held by", 1, true)
            and summary.list.rows[at + 1].note:GetText():find("Lee Master", 1, true) and summary.list.data[at + 2].sent ~= nil,
            "held: clicked, it lists the drops with who holds each (" .. tostring(summary.list.rows[at + 1].note:GetText()) .. ")")
        line:Click("LeftButton")
        FlushTimers()
        Check(summary.list.data[at + 1].sent ~= nil, "held: and folds again")
    end

    -- the grid of the session
    local row
    for i, r in ipairs(frame.runList.data) do
        if r == run then row = i end
    end
    if row then frame.runList.rows[row]:Click("LeftButton") end
    FlushTimers()
    local n, byName = #grid.people, {}
    for i, p in ipairs(grid.people) do byName[p.name] = p end
    Check(row ~= nil and grid:IsShown() and n == 4 and grid.people[3].name == "Unassigned" and grid.people[3].held and grid.people[3].sent == 1
        and grid.people[3].first and grid.people[4].name == "Disenchanted" and not grid.people[4].first,
        "held: the grid has an Unassigned line over Disenchanted (" .. n .. ")")
    Check(byName["Lee Master"] ~= nil and byName["Lee Master"].kept == 1 and byName["Ann One"].kept == 1, "held: and it isn't in the master looter's count there")

    -- by hand, from the drop's menu
    local function MenuLine(e)
        NS.UI.CloseMenu()
        NS.EntryMenu(run, e)
        local m = FindMenu()
        for i, item in ipairs(m.data) do
            if item.value == "held" then return m, i, item.label end
        end
        return m, nil, nil
    end
    local m, line, label = MenuLine(wait)
    Check(line ~= nil and label == "Mark as Lee Master's loot" and select(3, MenuLine(kept)) == "Mark as unassigned" and select(2, MenuLine(dust)) == nil,
        "held: a drop's menu says which it is; a marked drop has no such line (" .. tostring(label) .. ")")
    m, line = MenuLine(wait)
    m.rows[line]:Click("LeftButton")
    FlushTimers()
    Check(wait.held == nil and not NS.IsHeld(wait) and (Lee()).kept == 2 and #select(2, Lee()).loot == 0, "held: marked as the holder's loot, it counts as theirs")
    m, line = MenuLine(wait)
    m.rows[line]:Click("LeftButton")
    FlushTimers()
    Check(wait.held == true and (Lee()).kept == 1 and #select(2, Lee()).loot == 1, "held: and marked as unassigned again, it doesn't")
    NS.UI.CloseMenu()
    Check(NS.MoveToPlayer(run, wait, "Ann One") and wait.to == "Ann One" and wait.held == nil and not NS.IsHeld(wait),
        "held: given to a player by hand, it is theirs")
    wait.to, wait.cls, wait.moved, wait.held = "Lee Master", "WARRIOR", nil, true
    dust.tag = nil
    Check(NS.IsHeld(dust), "held: a mark taken off again leaves it unassigned")
    dust.tag = "de"

    -- shared with another player
    local copy, why = NS.UnpackRun(NS.PackRun(run))
    Check(copy ~= nil and why == nil and #copy.loot == 4 and copy.loot[2].held == true and copy.loot[1].held == nil and copy.loot[3].held == nil
        and copy.loot[3].tag == "de" and copy.loot[4].held == nil, "held: a shared session keeps it (" .. tostring(why) .. ")")
    kept.held, wait.held = nil, nil
    Check(not NS.PackRun(run):find("\t16777216\t", 1, true), "held: a session with nothing unassigned is written as before")
    wait.held = true

    NS.DeleteRun(run)
    NS.DeleteGroup(g.id)
    db.minQuality, db.view = wasQuality, wasView
    if wasAll then NS.SetViewAll(true) else NS.SetViewGroup(wasGroup.id) end
    NS.Changed()
    FlushTimers()
    PRINTED = {}
end)()

---------------------------------------------------------
--  Loot history: searching the loot
---------------------------------------------------------
;(function()
    local wasAll, wasGroup, wasQuality, wasView = NS.ViewAll(), NS.ViewGroup(), db.minQuality, db.view
    db.minQuality, db.view = 2, "grid"
    local g, g2 = NS.NewGroup("Search Team"), NS.NewGroup("Search Other")
    local function Link(id, name) return ("|cffa335ee|Hitem:%d::::::::|h[%s]|h|r"):format(id, name) end
    local a = NS.NewRun({ group = g.id, inst = "Molten Core", kind = "raid" })
    a.bosses[1] = { id = 9001, name = "Ragnaros", t = NOW - 200 }
    local blade = { item = 46001, link = Link(46001, "Thunder Blade"), q = 4, to = "Ann One", cls = "MAGE", src = "boss", boss = 1, t = NOW - 100, how = "roll", pick = "Main spec", roll = 88 }
    local ring = { item = 46002, link = Link(46002, "Band of Flame"), q = 4, to = "Bob Stonefist", cls = "WARRIOR", src = "trash", t = NOW - 50, how = "ml", tag = "de" }
    local pebble = { item = 46003, link = Link(46003, "Thunder Pebble"), q = 1, to = "Ann One", cls = "MAGE", src = "trash", t = NOW - 10, how = "loot" }
    a.loot[1], a.loot[2], a.loot[3] = blade, ring, pebble
    local b = NS.NewRun({ group = g2.id, inst = "Blackwing Lair", kind = "raid" })
    local cloak = { item = 46004, link = Link(46004, "Thunder Cloak"), q = 4, n = 2, to = "Zed Nobody", cls = "PRIEST", src = "trash", t = NOW - 5, how = "ml" }
    local sabatons = { item = 46005, link = Link(46005, "Sabatons of Dawn"), q = 4, to = "Cara Two", cls = "PALADIN", src = "trash", t = NOW - 300, how = "ml" }
    local token = { item = 46006, link = Link(46006, "Corrupted Helm of the Harbinger"), q = 4, to = "Dee Three", cls = "WARLOCK", src = "trash", t = NOW - 400, how = "ml" }
    local box = { item = 46007, link = Link(46007, "Strange Box"), q = 4, to = "Dee Three", cls = "WARLOCK", src = "trash", t = NOW - 450, how = "ml" }
    local late = { item = 46008, link = Link(46008, "Corrupted Sandals of the Warden"), q = 4, to = "Eli Four", cls = "HUNTER", src = "trash", t = NOW - 500, how = "ml" }
    b.loot[1], b.loot[2], b.loot[3], b.loot[4], b.loot[5] = cloak, sabatons, token, box, late
    -- the tooltips the game has for the last three; the third only later
    local wasTip, wasAllowed, wasInfo = C_TooltipInfo, ITEM_CLASSES_ALLOWED, GetItemInfo
    ITEM_CLASSES_ALLOWED = "Classes: %s"
    local TIP_OF = {
        [46006] = { "Corrupted Helm of the Harbinger", "Binds when picked up", "|cffff2020Classes: Warrior, Shaman, Warlock|r", "Requires Level 60" },
        [46007] = { "Strange Box", "Binds when picked up" },
        [46008] = { "Corrupted Sandals of the Warden", "Binds when picked up", "Classes: Hunter, Mage, Druid" },
    }
    local LOADED = { [46006] = true, [46007] = true }
    C_TooltipInfo = { GetItemByID = function(id)
        local out = { lines = {} }
        for _, text in ipairs(LOADED[id] and TIP_OF[id] or {}) do out.lines[#out.lines + 1] = { leftText = text } end
        return out
    end }
    GetItemInfo = function(id)
        if TIP_OF[id] then return LOADED[id] and TIP_OF[id][1] or nil end
        return wasInfo(id)
    end
    -- what the game says each of them is
    local wasInstant, wasCloak, wasFeet, wasFinger, was2H = GetItemInfoInstant, INVTYPE_CLOAK, INVTYPE_FEET, INVTYPE_FINGER, INVTYPE_2HWEAPON
    INVTYPE_CLOAK, INVTYPE_FEET, INVTYPE_FINGER, INVTYPE_2HWEAPON = "Back", "Feet", "Finger", "Two-Hand"
    local IS = {
        [46001] = { "Weapon", "Staves", "INVTYPE_2HWEAPON", 2, 10 }, [46002] = { "Armor", "Miscellaneous", "INVTYPE_FINGER", 4, 0 },
        [46003] = { "Trade Goods", "Enchanting", "", 7, 12 }, [46004] = { "Armor", "Cloth", "INVTYPE_CLOAK", 4, 1 },
        [46005] = { "Armor", "Plate", "INVTYPE_FEET", 4, 4 },
        [46006] = { "Miscellaneous", "Junk", "", 15, 0 }, [46007] = { "Miscellaneous", "Junk", "", 15, 0 },
        [46008] = { "Miscellaneous", "Junk", "", 15, 0 }, [46009] = { "Miscellaneous", "Junk", "", 15, 0 },
    }
    GetItemInfoInstant = function(id)
        local x = IS[id]
        if not x then return wasInstant(id) end
        return id, x[1], x[2], x[3], "icon", x[4], x[5]
    end
    NS.ShowHistory("loot")
    NS.SetViewGroup(g.id)
    FlushTimers()
    local st = NS.SearchState()
    local frame, _, _, _, grid, _, summary = NS.HistoryState()
    local function Type(text)
        st.box:SetText(text)
        st.box:GetScript("OnTextChanged")(st.box)
        FlushTimers()
        return st.pane.list.data
    end
    local function Names(rows)
        local out = {}
        for _, r in ipairs(rows) do
            out[#out + 1] = (r.e and NS.ItemName(r.e)) or (r.p and ("<" .. r.p.name .. ">")) or ("[" .. tostring(r.head) .. "]")
        end
        return table.concat(out, ", ")
    end
    Check(st.box ~= nil and st.box:IsVisible() and not st.pane:IsShown() and not st.clear:IsShown() and st.box.hint:IsShown() and summary:IsShown(),
        "search: the Loot history tab has a search box, and nothing changes while it is empty")
    TIP = {}
    st.box:GetScript("OnEnter")(st.box)
    Check(TIP[1] == "Search loot" and #TIP == 4, "search: the box has a tooltip (" .. table.concat(TIP, " | ") .. ")")
    TIP = nil

    local rows = Type("thunder")
    Check(st.text == "thunder" and st.pane:IsShown() and st.clear:IsShown() and not summary:IsShown() and not grid:IsShown() and not st.box.hint:IsShown(),
        "search: typing lists what is found in place of the summary or session")
    Check(#rows == 1 and rows[1].e == blade and rows[1].run == a, "search: by a part of the item's name, in the sessions the list shows (" .. Names(rows) .. ")")
    Check(st.pane.head:GetText():find("|cffffffff1|r drop found in Search Team", 1, true) and st.pane.head:GetText():find("1 more hidden", 1, true)
        and not st.pane.none:IsShown(), "search: the line over it says how many, where, and how many Show quality hides (" .. tostring(st.pane.head:GetText()) .. ")")
    local row = st.pane.list.rows[1]
    Check(row.text:GetText():find("Thunder Blade", 1, true) and row.from:GetText():find("Molten Core, Ragnaros", 1, true)
        and not row.from:GetText():find("Search Team", 1, true)
        and row.note:GetText():find("Ann One", 1, true) and row.note:GetText():find(NS.ClassColor("MAGE"), 1, true) and row.note:GetText():find("88", 1, true),
        "search: a line has the item, the day and where it dropped, who has it and how (" .. tostring(row.from:GetText()) .. " / " .. tostring(row.note:GetText()) .. ")")

    Check(#Type("RAGNAROS ann") == 1 and #Type("ragnaros bob") == 0, "search: any case, and every word has to match")
    Check(st.pane.none:IsShown() and st.pane.none:GetText() == 'Nothing found for "ragnaros bob".' and st.pane.head:GetText():find("|cffffffff0|r drops found", 1, true),
        "search: nothing found says so (" .. tostring(st.pane.none:GetText()) .. ")")
    rows = Type("bob")
    Check(#rows == 1 and rows[1].e == ring and st.pane.list.rows[1].note:GetText():find("Disenchant", 1, true), "search: by who has it (" .. Names(rows) .. ")")
    Check(#Type("disenchant") == 1 and #Type("main spec") == 1 and Type("main spec")[1].e == blade, "search: by its mark, or what the roll was for")
    rows = Type("molten")
    Check(#rows == 2 and rows[1].e == ring and rows[2].e == blade, "search: by the instance, newest first (" .. Names(rows) .. ")")
    Check(#Type("search team") == 2 and Type("   ") and st.text == "" and not st.pane:IsShown() and summary:IsShown(), "search: by the group's name; spaces alone search for nothing")

    -- every group
    NS.SetViewAll(true)
    FlushTimers()
    rows = Type("thunder")
    Check(#rows == 2 and rows[1].e == cloak and rows[2].e == blade and st.pane.head:GetText():find("found in every group", 1, true),
        "search: under All it looks in every group's sessions (" .. Names(rows) .. ")")
    Check(st.pane.list.rows[1].from:GetText():find("Search Other", 1, true) and st.pane.list.rows[1].text:GetText():find(" x2", 1, true),
        "search: and a line names its group (" .. tostring(st.pane.list.rows[1].from:GetText()) .. ")")
    -- by what the item is
    -- in this check's own two sessions: under All the earlier checks' sessions are listed too
    local function Finds(text, ...)
        local rows = NS.SearchLoot(text, { a, b })
        local want = { ... }
        if #rows ~= #want then return false end
        for i, e in ipairs(want) do
            if rows[i].e ~= e then return false end
        end
        return true
    end
    Check(Finds("back", cloak) and Finds("feet", sabatons) and Finds("Two-Hand", blade) and Finds("finger", ring),
        "kind: a drop is found by the game's name for its slot (" .. Names(Type("back")) .. ")")
    Check(Finds("cape", cloak) and Finds("boot", sabatons) and Finds("boots", sabatons) and Finds("ring", ring) and Finds("2h", blade),
        "kind: and by the other names people use for it (" .. Names(Type("cape")) .. " / " .. Names(Type("boot")) .. ")")
    Check(Finds("plate", sabatons) and Finds("cloth", cloak) and Finds("weapon", blade) and Finds("armor", cloak, ring, sabatons) and Finds("staff", blade),
        "kind: by its kind and type, a staff by that word (" .. Names(Type("armor")) .. ")")
    Check(Finds("cloth zed", cloak) and Finds("cape bob") and Finds("molten ring", ring) and Finds("chest"),
        "kind: together with any other word, and nothing for a slot nothing dropped for")
    Check(#NS.SearchLoot("enchanting", { a, b }) == 0 and select(2, NS.SearchLoot("enchanting", { a, b })) == 1,
        "kind: what Show quality hides is counted for these too")
    Check(#Type("cape zed") == 1 and st.pane.list.data[1].e == cloak, "kind: typed in the box, it lists them (" .. Names(st.pane.list.data) .. ")")
    Check(NS.ItemKindText(nil) == "" and NS.ItemKindText(46004):find("back cloak cape", 1, true) and NS.ItemKindText(46003) == "enchanting\ntrade goods",
        "kind: an item's words, none for an item without an ID (" .. NS.ItemKindText(46003):gsub("\n", " / ") .. ")")
    do
        local wasGet = GetItemInfoInstant
        GetItemInfoInstant = function() error("no item data") end
        Check(NS.ItemKindText(46999) == "", "kind: an item the game can't place has none, without an error")
        GetItemInfoInstant = wasGet
    end
    -- tier tokens: Miscellaneous items only some classes can use
    Check(Finds("token", token) and Finds("tier", token) and Finds("teir", token) and Finds("TOKEN helm", token),
        "token: a Miscellaneous item with a Classes line is found by token and tier (" .. NS.ItemKindText(46006):gsub("\n", " / ") .. ")")
    Check(Finds("token warlock", token) and Finds("token dee", token) and Finds("token druid") and Finds("token priest"),
        "token: and by the classes it is for")
    Check(not NS.ItemKindText(46007):find("token", 1, true) and Finds("junk", token, box, late) and Finds("miscellaneous box", box),
        "token: a Miscellaneous item for every class is no token (" .. NS.ItemKindText(46007):gsub("\n", " / ") .. ")")
    LOADED[46008] = true
    Check(Finds("token", token, late) and Finds("token druid", late) and NS.ItemKindText(46008):find("hunter, mage, druid", 1, true),
        "token: one the game had no tooltip for yet is found once it has")
    do
        local wasTips = C_TooltipInfo
        C_TooltipInfo = nil
        local ok, text = pcall(NS.ItemKindText, 46009)
        C_TooltipInfo = wasTips
        Check(ok and type(text) == "string" and not text:find("token", 1, true), "token: no tooltip to read is no error (" .. tostring(text) .. ")")
    end
    Check(#Type("token") >= 2 and st.pane.list.data[1].e == token, "token: typed in the box, it lists them (" .. Names(st.pane.list.data) .. ")")
    -- by the class of who has it
    Check(Finds("priest", cloak) and Finds("PRIEST cape", cloak) and Finds("priest boots"),
        "class: a drop is found by the class of who has it, with any other word")
    Check(Finds("paladin", sabatons) and Finds("paladin cara", sabatons), "class: a class the game has no name for goes by its own word")
    Check(Finds("warrior", token) and Finds("mage", blade, late) and Finds("mage thunder", blade),
        "class: a class word finds what that class has and the tokens it can use (" .. Names(NS.SearchLoot("warrior", { a, b })) .. ")")
    Check(Finds("bob", ring) and Finds("warrior ring"), "class: a disenchanted drop is nobody's loot: its holder's name finds it, their class doesn't")
    Check(select(2, NS.SearchLoot("mage", { a, b })) == 1, "class: what Show quality hides is counted for these too")
    do
        local wasFemale = LOCALIZED_CLASS_NAMES_FEMALE
        LOCALIZED_CLASS_NAMES_FEMALE = { PRIEST = "Priestess", MAGE = "Mage" }
        Check(Finds("priestess", cloak) and Finds("priest", cloak) and Finds("mage", blade, late), "class: by either form of its name, where the game has two")
        LOCALIZED_CLASS_NAMES_FEMALE = wasFemale
        cloak.cls = nil
        local ok, rows = pcall(NS.SearchLoot, "priest", { a, b })
        Check(ok and #rows == 0 and Finds("zed", cloak), "class: a drop with no class saved is found by the rest, without an error")
        cloak.cls = "PRIEST"
    end
    Check(#Type("paladin dawn") == 1 and st.pane.list.data[1].e == sabatons, "class: typed in the box, it lists them (" .. Names(st.pane.list.data) .. ")")
    -- words that name players list the players, their loot under each
    do
        NS.AddMember(g, "Ann One", "MAGE")
        NS.AddMember(g, "Mia Nolan", "MAGE")
        NS.AddMember(g, "Maybe Mage", "MAGE", true)
        NS.SetViewGroup(g.id)
        FlushTimers()
        local function People(text, runs, groups)
            local out = {}
            for _, p in ipairs(NS.SearchPeople(text, runs, groups)) do out[#out + 1] = p.name .. ":" .. #p.loot end
            return table.concat(out, ", ")
        end
        Check(People("mage", { a, b }, { g, g2 }) == "Ann One:1, Mia Nolan:0", "people: a class finds its players, one without loot too, no placeholder ("
            .. People("mage", { a, b }, { g, g2 }) .. ")")
        Check(People("ann", { a, b }, { g, g2 }) == "Ann One:1" and People("MIA mage", { a }, { g }) == "Mia Nolan:0" and People("mia priest", { a }, { g }) == ""
            and People("", { a }, { g }) == "", "people: a name finds them, every word has to match the name or the class")
        Check(People("priest", { a, b }, { g, g2 }) == "Zed Nobody:1" and People("war", { a, b }, {}) == "Dee Three:2",
            "people: whoever has loot is a player, on a member list or not; a disenchanter isn't for what they were handed ("
            .. People("war", { a, b }, {}) .. ")")
        local rows = Type("mage")
        Check(#rows == 3 and rows[1].p and rows[1].p.name == "Ann One" and rows[2].e == blade and rows[2].sub and rows[3].p and rows[3].p.name == "Mia Nolan",
            "people: typed in the box, each player is a line with their loot under it (" .. Names(rows) .. ")")
        Check(st.pane.head:GetText():find("|cffffffff2|r players, |cffffffff1|r drop found in Search Team", 1, true) and st.pane.head:GetText():find("1 more hidden", 1, true)
            and not st.pane.none:IsShown(), "people: the line over it counts the players and the drops (" .. tostring(st.pane.head:GetText()) .. ")")
        local r1, r2, r3 = st.pane.list.rows[1], st.pane.list.rows[2], st.pane.list.rows[3]
        Check(r1.text:GetText():find("Ann One", 1, true) and r1.text:GetText():find(NS.ClassColor("MAGE"), 1, true) and r1.text:GetText():find("-", 1, true)
            and r1.from:GetText():find("Mage", 1, true) and r1.from:GetText():find("|cffffffff1|r drop", 1, true) and r1.note:GetText() == "",
            "people: a player's line has the name in the class colour, the class and how many drops (" .. tostring(r1.text:GetText()) .. " / " .. tostring(r1.from:GetText()) .. ")")
        Check(r3.from:GetText():find("no loot", 1, true) and not r2.note:GetText():find("Ann One", 1, true) and r2.note:GetText():find("88", 1, true)
            and r2.text:GetText():find("Thunder Blade", 1, true), "people: one without loot says so; a drop under its player doesn't repeat the name ("
            .. tostring(r2.note:GetText()) .. ")")
        TIP = {}
        r1:GetScript("OnEnter")(r1)
        Check(TIP[1] and TIP[1]:find("Ann One", 1, true) and TIP[2] == "Click to fold." and #TIP == 2, "people: a player's line has a tooltip (" .. table.concat(TIP, " | ") .. ")")
        r1:Click("LeftButton")
        FlushTimers()
        rows = st.pane.list.data
        TIP = {}
        r1:GetScript("OnEnter")(r1)
        Check(#rows == 2 and rows[2].p and rows[2].p.name == "Mia Nolan" and r1.text:GetText():find("+", 1, true) and TIP[2] == "Click to list the drops."
            and st.pane.head:GetText():find("|cffffffff1|r drop found", 1, true), "people: clicking a player folds their loot away (" .. Names(rows) .. ")")
        r1:Click("LeftButton")
        st.pane.list.rows[3]:Click("LeftButton")
        FlushTimers()
        TIP = {}
        st.pane.list.rows[3]:GetScript("OnEnter")(st.pane.list.rows[3])
        Check(#st.pane.list.data == 3 and st.pane.list.data[2].e == blade and #TIP == 1, "people: and lists it again; one without loot has nothing to fold")
        TIP = nil
        st.pane.list.rows[2]:Click("LeftButton")
        FlushTimers()
        Check(select(2, NS.HistoryState()) == a and st.at == blade and st.pane.list.selected and st.pane.list.selected.e == blade and #st.pane.list.data == 3,
            "people: clicking a drop under a player picks its session")
        -- a drop the words find some other way: a token for mages a warrior holds
        local spare = { item = 46008, link = Link(46008, "Corrupted Sandals of the Warden"), q = 4, to = "Bob Stonefist", cls = "WARRIOR", src = "trash", t = NOW - 20, how = "ml" }
        a.loot[#a.loot + 1] = spare
        NS.Changed()
        FlushTimers()
        rows = Type("mage")
        Check(#rows == 5 and rows[3].p and rows[4].head == "Other drops" and rows[4].n == 1 and rows[5].e == spare and not rows[5].sub
            and st.pane.head:GetText():find("|cffffffff2|r players, |cffffffff2|r drops found", 1, true),
            "people: what is found any other way follows under Other drops (" .. Names(rows) .. ")")
        Check(st.pane.list.rows[4].text:GetText():find("Other drops", 1, true) and st.pane.list.rows[5].note:GetText():find("Bob Stonefist", 1, true),
            "people: its heading, and those lines name who has them")
        st.pane.list.rows[4]:Click("LeftButton")
        st.pane.list.rows[4]:GetScript("OnEnter")(st.pane.list.rows[4])
        Check(#st.pane.list.data == 5, "people: the heading does nothing when clicked")
        table.remove(a.loot)
        NS.Changed()
        FlushTimers()
        rows = Type("ann")
        Check(#rows == 2 and rows[1].p and rows[1].p.name == "Ann One" and rows[2].e == blade, "people: a name lists that player (" .. Names(rows) .. ")")
        rows = Type("mage thunder")
        Check(#rows == 1 and rows[1].e == blade and not rows[1].sub and st.pane.list.rows[1].note:GetText():find("Ann One", 1, true),
            "people: with a word that names no player it is the drops alone (" .. Names(rows) .. ")")
        rows = Type("bob")
        Check(#rows == 1 and rows[1].e == ring, "people: a disenchanter is found as before, by what they were handed (" .. Names(rows) .. ")")
        r1:Click("LeftButton")
        Type("mage")
        st.pane.list.rows[1]:Click("LeftButton")
        FlushTimers()
        Type("")
        Check(next(st.shut) == nil and #Type("mage") == 3, "people: ending the search lists everybody's loot again")
        NS.SetViewAll(true)
        FlushTimers()
        rows = Type("mia")
        Check(#rows == 1 and rows[1].p.name == "Mia Nolan" and st.pane.head:GetText():find("|cffffffff1|r player, |cffffffff0|r drops found in every group", 1, true),
            "people: under All it reads every group's members (" .. tostring(st.pane.head:GetText()) .. ")")
    end
    Type("thunder")
    st.pane.list.rows[2]:Click("LeftButton")
    FlushTimers()
    Check(select(2, NS.HistoryState()) == a and st.pane:IsShown() and st.at == blade and st.pane.list.selected and st.pane.list.selected.e == blade,
        "search: clicking a drop picks its session on the left, the results stay")
    do
        local wasShift, wasInsert, linked = IsShiftKeyDown, ChatEdit_InsertLink, nil
        IsShiftKeyDown = function() return true end
        ChatEdit_InsertLink = function(text) linked = text end
        st.pane.list.rows[1]:Click("LeftButton")
        IsShiftKeyDown, ChatEdit_InsertLink = wasShift, wasInsert
        Check(type(linked) == "string" and linked:find("Thunder Cloak", 1, true) and select(2, NS.HistoryState()) == a, "search: Shift-click links the drop")
    end
    st.pane.list.rows[1]:GetScript("OnEnter")(st.pane.list.rows[1])
    st.pane.list.rows[1]:GetScript("OnLeave")(st.pane.list.rows[1])
    Check(NS.entryTipError == nil, "search: a drop's tooltip opens")

    -- the quality shown
    db.minQuality = 0
    NS.Changed()
    FlushTimers()
    rows = st.pane.list.data
    Check(#rows == 3 and rows[2].e == pebble and not st.pane.head:GetText():find("hidden", 1, true), "search: it follows Show quality (" .. Names(rows) .. ")")
    -- a drop handed to somebody else while the results are up
    NS.MoveToPlayer(a, pebble, "Zed Nobody")
    FlushTimers()
    rows = Type("zed")
    Check(#rows >= 3 and rows[1].p and rows[1].p.name == "Zed Nobody" and rows[2].e == cloak and rows[3].e == pebble and (rows[4] == nil or rows[4].p),
        "search: and what changes in the log (" .. Names(rows) .. ")")
    db.minQuality = 2

    -- ending it
    st.clear:Click("LeftButton")
    FlushTimers()
    Check(st.text == "" and st.box:GetText() == "" and not st.pane:IsShown() and not st.clear:IsShown() and grid:IsShown()
        and select(2, NS.HistoryState()) == a, "search: Clear ends it, on the session of the drop clicked last")
    Type("thunder")
    st.box:GetScript("OnEscapePressed")(st.box)
    FlushTimers()
    Check(st.text == "" and not st.pane:IsShown(), "search: Esc in the box ends it")
    Type("thunder")
    do
        local at
        for i, r in ipairs(frame.runList.data) do
            if r == b then at = i end
        end
        Check(at ~= nil, "search: the sessions are still listed on the left")
        if at then frame.runList.rows[at]:Click("LeftButton") end
        FlushTimers()
        Check(st.text == "" and not st.pane:IsShown() and select(2, NS.HistoryState()) == b and grid:IsShown(), "search: picking a session ends it and shows the session")
    end
    Type("thunder")
    LootLedgerFrame:Hide()
    Check(st.text == "" and st.box:GetText() == "", "search: closing the window ends it")
    Check(#NS.SearchLoot("thunder", { a, b }) == 2 and select(2, NS.SearchLoot("thunder", { a })) == 1 and #NS.SearchLoot("", { a }) == 0,
        "search: the lookup itself, for any list of sessions")

    NS.DeleteRun(a)
    NS.DeleteRun(b)
    NS.DeleteGroup(g.id)
    NS.DeleteGroup(g2.id)
    GetItemInfoInstant, INVTYPE_CLOAK, INVTYPE_FEET, INVTYPE_FINGER, INVTYPE_2HWEAPON = wasInstant, wasCloak, wasFeet, wasFinger, was2H
    C_TooltipInfo, ITEM_CLASSES_ALLOWED, GetItemInfo = wasTip, wasAllowed, wasInfo
    db.minQuality, db.view = wasQuality, wasView
    if wasAll then NS.SetViewAll(true) else NS.SetViewGroup(wasGroup.id) end
    NS.Changed()
    FlushTimers()
    PRINTED = {}
end)()

if LOOK == "none" and OUT_DIR then
    local out = {}
    local function Ser(v, depth)
        if type(v) == "table" then
            out[#out + 1] = "{\n"
            local n = #v
            for i = 1, n do
                Ser(v[i], depth + 1)
                out[#out + 1] = ", -- [" .. i .. "]\n"
            end
            for k, val in pairs(v) do
                if not (type(k) == "number" and k >= 1 and k <= n and k % 1 == 0) then
                    out[#out + 1] = (type(k) == "number") and ("[" .. k .. "] = ") or ("[" .. ("%q"):format(k) .. "] = ")
                    Ser(val, depth + 1)
                    out[#out + 1] = ",\n"
                end
            end
            out[#out + 1] = "}"
        elseif type(v) == "string" then
            out[#out + 1] = ("%q"):format(v)
        else
            out[#out + 1] = tostring(v)
        end
    end
    out[#out + 1] = "\nLootLedgerDB = "
    Ser(db, 0)
    out[#out + 1] = "\n"
    local fh = assert(io.open(OUT_DIR .. "/LootLedger.lua", "wb"))
    fh:write(table.concat(out))
    fh:close()
end

Say(fails == 0 and "  all passed" or ("  " .. fails .. " FAILED"))
FAILS = fails
