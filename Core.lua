---------------------------------------------------------
--  LootLedger - saved data, raid groups, runs, entries
--  Author: Dranged
---------------------------------------------------------
-- What is saved (LootLedgerDB, account-wide so every character sees the history):
--   groups  { id, name, de = disenchanter, bank = trash loot holder }
--   runs    one per copy of an instance (a session): { id, group, inst, map, kind, char,
--             start, last, lock, reset = raid lockout, prov, closed (iid: old data, not used),
--             roster = { [name] = class }, bosses = { { id, name, t } },
--             guids = { [guid] = boss index }, loot = { entry } }
--           A session combined from several instances also has
--             also = { { inst, map } } (the further instances), and what came from
--             those says so: a boss's inst and map, a trash entry's inst.
--   entry   { t, item, link, q, n, to, cls, how, roll, src = "boss" | "trash", boss = index,
--             mob, tag = "de" | "bank", guess, wait, note, gl = Gargul checksum, from,
--             hand = moved to its boss or to trash by hand (History.lua),
--             moved = who had it before it was given to another player by hand,
--             os = Gargul awarded it as off spec, spec = "ms" | "os" said by hand }
-- LootLedgerDB.pickup is the built-in group for pick-up runs (id 0): { id, name, de, bank }.
-- LootLedgerDB.gear is what players were last seen wearing: { [name] = { t, [slot] = link } } (Rolls.lua).
-- A group: { id, name, de, bank, members = { [name] = class }, kind = "dungeon" (a raid
-- when left out), size = raid size, slots = { [slot] = name } }.
-- LootLedgerCharDB.run is the raid group whose run this character has on (nil =
-- pick-up), LootLedgerCharDB.view the group the window shows. Its session list
-- is every group's ("All") unless .viewAll is false: one group was picked.
local ADDON, NS = ...

local issecret = issecretvalue or function() return false end
local function Plain(v)
    if issecret(v) then return nil end
    return v
end
NS.Plain = Plain

local DEFAULTS = {
    theme = "auto",
    minimap = { hide = false },
    minQuality = 2,     -- lowest item quality shown (2 = green); everything is recorded
    recipeFollow = true, -- recipes are shown by minQuality like everything else
    recipeQuality = 0,  -- with recipeFollow off: the lowest quality of recipe shown
    memberSort = "role",  -- the Groups tab's member list: "role" (then main spec), "name" or "party"
    lootDB = true,      -- ask the loot databases which boss an unseen drop is from
    portraits = true,   -- the grid heads a boss's column with its face instead of its name
    calendarArt = true, -- the calendar shows a raid's loading screen behind its day, and its icon
    groupDays = true,   -- the sessions list folds into day, month and year lines (History.lua)
    howMark = "icon",   -- how a loot icon says how it was won: "icon" (dice, coin, bag) or "color" (a square)
    -- the players' order in the grid and in a raid group's summary: role, name, class, party, most, least (Grid.lua).
    -- summarySort, when set, is one of the summary's own on top of that: runs, de, bank (Summary.lua)
    gridSort = "role",
    dungeons = true,    -- record 5-player dungeons as well as raids
    chat = true,        -- one chat line per recorded drop
    sync = true,        -- loot decisions go to and come from the group's other LootLedgers (Sync.lua)
    gargulDE = true,    -- keep Gargul's disenchanter and ours the same
    rollTime = 20,      -- seconds a roll started from the Loot master tab stays open
    rollAnnounce = true, -- rolls and winners are said in group chat
    rollCountdown = 5,   -- group chat counts each of a roll's last seconds from here; 0 = not at all
    deathStart = 1000,   -- the number a death roll starts from, as last set
    rollTakeAll = true, -- as master looter, every item of a corpse goes to this character first
    masterPinAuto = true, -- the pinned list of loot to hand out opens when an item lands on it
    masterAsk = true, -- the setup window opens when this character becomes the master looter
    gearScan = true,  -- in a raid group's session, each player of the group is inspected once a day (Rolls.lua)
    view = "grid",      -- history window: "grid" (players by bosses) or "list" (drops by boss)
}

local db, cdb

-- Files loaded after this one add a function here; each runs once the saved data is ready.
NS.onLoad = {}

function NS.Print(msg)
    print("|cffffd100LootLedger:|r " .. tostring(msg))
end

function NS.Now() return (GetServerTime and GetServerTime()) or time() end

-- Anything that shows saved data redraws when this runs (once per frame at most).
local listeners, queued = {}, false
function NS.OnChange(fn) listeners[#listeners + 1] = fn end
function NS.Changed()
    if queued then return end
    queued = true
    C_Timer.After(0, function()
        queued = false
        for _, fn in ipairs(listeners) do pcall(fn) end
    end)
end

---------------------------------------------------------
--  SECTION: Items
---------------------------------------------------------
NS.QUALITY = { [0] = "Poor", "Common", "Uncommon", "Rare", "Epic", "Legendary" }
NS.QUALITY_HEX = { [0] = "9d9d9d", "ffffff", "1eff00", "0070dd", "a335ee", "ff8000" }
local HEX_QUALITY = {}
for q, hex in pairs(NS.QUALITY_HEX) do HEX_QUALITY[hex] = q end

function NS.ItemID(link)
    return type(link) == "string" and tonumber(link:match("item:(%d+)")) or nil
end

local function ItemInfo(item)
    local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    if type(get) ~= "function" or not item then return nil end
    local ok, name, link, quality = pcall(get, item)
    if ok then return Plain(name), Plain(link), Plain(quality) end
end
NS.ItemInfo = ItemInfo

-- The link's own colour says the quality even when the item isn't cached yet.
function NS.Quality(link)
    if type(link) ~= "string" then return 1 end
    local q = link:match("|cnIQ(%d):")
    if q then return tonumber(q) end
    local hex = link:match("|c%x%x(%x%x%x%x%x%x)")
    if hex and HEX_QUALITY[hex:lower()] then return HEX_QUALITY[hex:lower()] end
    local _, _, quality = ItemInfo(link)
    return type(quality) == "number" and quality or 1
end

function NS.ItemName(e)
    local name = type(e.link) == "string" and e.link:match("|h%[(.-)%]|h")
    if name and name ~= "" then return name end
    name = ItemInfo(e.item)
    return name or ("item " .. tostring(e.item))
end

-- A clickable link for an entry; entries that came without one get the game's.
function NS.ItemLink(e)
    if type(e.link) == "string" and e.link:find("|H", 1, true) then return e.link end
    local _, link = ItemInfo(e.item)
    if link then
        if e.q == nil then NS.LootEdited() end
        e.link, e.q = link, e.q or NS.Quality(link)
        return link
    end
    return "|cff" .. (NS.QUALITY_HEX[e.q or 1] or "ffffff") .. "[" .. NS.ItemName(e) .. "]|r"
end

---------------------------------------------------------
--  SECTION: Player names
---------------------------------------------------------
-- Forever has no realms. A character is "First Last"; some functions and chat
-- lines write it "First-Last", and a server label can trail behind. Everything
-- stored here is "First Last".
local realmKey
local function IsRealm(s)
    if not realmKey then
        realmKey = (((GetRealmName and GetRealmName()) or ""):gsub("[%s%-]", "")):lower()
    end
    return realmKey ~= "" and ((s:gsub("[%s%-]", "")):lower()) == realmKey
end

function NS.Name(raw)
    raw = Plain(raw)
    if type(raw) ~= "string" then return nil end
    raw = strtrim(raw)
    if raw == "" then return nil end
    local head, tail = raw:match("^(.*)%-([^%-]+)$")
    if head and head ~= "" and IsRealm(tail) then raw = head end
    if not raw:find(" ", 1, true) then
        local first, last = raw:match("^([^%-]+)%-(.+)$")
        if first then raw = first .. " " .. last end
    end
    return raw
end

function NS.UnitFull(unit)
    local fn = UnitFullName or UnitName
    local ok, first, last = pcall(fn, unit)
    first, last = ok and Plain(first) or nil, ok and Plain(last) or nil
    if type(first) ~= "string" or first == "" then return nil end
    if type(last) == "string" and last ~= "" and not IsRealm(last) and not first:find("[ %-]") then
        return first .. " " .. last
    end
    return NS.Name(first)
end

local me
function NS.Me()
    me = me or NS.UnitFull("player")
    return me or "You"
end

-- Everyone in the group right now: full name -> class file ("MAGE").
local roster = {}
function NS.ReadRoster()
    for k in pairs(roster) do roster[k] = nil end
    local function Add(unit)
        local okE, exists = pcall(UnitExists, unit)
        if not (okE and Plain(exists)) then return end
        local name = NS.UnitFull(unit)
        if not name then return end
        local okC, _, class = pcall(UnitClass, unit)
        roster[name] = (okC and Plain(class)) or false
    end
    Add("player")
    if IsInRaid and IsInRaid() then
        for i = 1, 40 do Add("raid" .. i) end
    elseif IsInGroup and IsInGroup() then
        for i = 1, 4 do Add("party" .. i) end
    end
    return roster
end
function NS.Roster() return roster end

function NS.RosterNames()
    local out = {}
    for name in pairs(roster) do out[#out + 1] = name end
    table.sort(out)
    return out
end

-- A name from a chat line as the stored spelling. A lone first name becomes the
-- full name when exactly one group member has it.
function NS.Resolve(raw)
    local name = NS.Name(raw)
    if not name then return nil end
    if name == (_G.YOU or "You") then return NS.Me() end
    if roster[name] ~= nil or name:find(" ", 1, true) then return name end
    local found
    for full in pairs(roster) do
        if full:match("^(%S+)") == name then
            if found then return name end
            found = full
        end
    end
    return found or name
end

function NS.ClassOf(name)
    return name and roster[name] or nil
end

---------------------------------------------------------
--  SECTION: Raid groups
---------------------------------------------------------
-- Every session belongs to a group. "Pick-up runs" (id 0) is built in and is
-- where a session goes unless a raid group's run was started by hand. The raid
-- groups are the ones the player defines; each keeps a member list for invites.
local PICKUP = 0
NS.PICKUP = PICKUP

function NS.Groups() return db.groups end

-- Pick-up first, then the raid groups.
function NS.AllGroups()
    local out = { db.pickup }
    for _, g in ipairs(db.groups) do out[#out + 1] = g end
    return out
end

function NS.Group(id)
    if id == PICKUP then return db.pickup end
    for _, g in ipairs(db.groups) do
        if g.id == id then return g end
    end
end

-- The group being recorded for: the raid group whose run is on, else pick-up.
function NS.ActiveGroup()
    local g = cdb.run and NS.Group(cdb.run)
    if g and not g.pickup then return g end
    cdb.run = nil
    return db.pickup
end

-- The raid group whose run is on, or nil.
function NS.GroupRun()
    local g = NS.ActiveGroup()
    return (not g.pickup) and g or nil
end

-- The group whose history the window shows.
function NS.ViewGroup()
    local g = NS.Group(cdb.view)
    if not g then
        g = db.pickup
        cdb.view = PICKUP
    end
    return g
end

-- keepAll: leave "All" on when it is (the list stays every group's sessions).
function NS.SetViewGroup(id, keepAll)
    if not NS.Group(id) then return end
    local all = keepAll and NS.ViewAll() or false
    if cdb.view == id and NS.ViewAll() == all then return end
    cdb.view, cdb.viewAll = id, all
    NS.Changed()
end

-- "All": the session list holds every group's sessions. The group the window
-- shows (its roles, its buttons) is then the group of the session picked.
-- It is what the window shows until one group is picked.
function NS.ViewAll() return cdb.viewAll ~= false end

function NS.SetViewAll(on)
    on = on and true or false
    if NS.ViewAll() == on then return end
    cdb.viewAll = on
    NS.Changed()
end

-- The sessions list's day, month and year lines that were opened or closed by
-- hand, per character: true for closed, false for open, nil for never touched
-- (History.lua says how such a line starts out).
function NS.FoldState(key)
    return cdb.fold and cdb.fold[key]
end

-- quiet: no redraw; for a caller that redraws itself.
function NS.SetFold(key, closed, quiet)
    cdb.fold = cdb.fold or {}
    closed = closed and true or false
    if cdb.fold[key] == closed then return end
    cdb.fold[key] = closed
    if not quiet then NS.Changed() end
end

-- Follows the picked session without a redraw: for the window, while "All" is on.
function NS.FollowGroup(id)
    if NS.Group(id) then cdb.view = id end
end

-- From here on sessions are this raid group's, until the run is ended or the
-- player is no longer in a party or raid. A session already open in the
-- instance the player is standing in becomes the group's.
function NS.StartGroupRun(id)
    local g = NS.Group(id)
    if not g or g.pickup then return false end
    cdb.view = id
    if cdb.run == id then return true end
    cdb.run = id
    if NS.AdoptRun then NS.AdoptRun() end
    if g.de and NS.PushDisenchanter then NS.PushDisenchanter(g.de) end
    NS.Print(g.name .. " run started. Sessions are recorded for this group until you end it or leave the group.")
    NS.Changed()
    return true
end

function NS.EndGroupRun(why)
    local g = NS.GroupRun()
    if not g then return false end
    cdb.run = nil
    NS.Print(g.name .. " run ended" .. (why and (" (" .. why .. ")") or "") .. ". New sessions are pick-up runs again.")
    NS.Changed()
    return true
end

-- A raid group by what the player typed: its name, or the start of it.
function NS.FindGroup(text)
    text = strtrim(text or ""):lower()
    if text == "" then return nil end
    local found
    for _, g in ipairs(db.groups) do
        local name = g.name:lower()
        if name == text then return g end
        if name:sub(1, #text) == text then found = found or g end
    end
    return found
end

-- No two raid groups have the same name (capitals and spaces around it aside).
-- The group that has this name, other than the one with id `except`; else nil.
function NS.GroupNamed(name, except)
    name = type(name) == "string" and strtrim(name):lower() or ""
    if name == "" then return nil end
    for _, g in ipairs(db.groups) do
        if g.id ~= except and g.name:lower() == name then return g end
    end
end

-- A new group. A name that is taken gets a number after it.
function NS.NewGroup(name)
    local base = (type(name) == "string" and strtrim(name) ~= "") and strtrim(name) or ("Group " .. db.nextGroup)
    name = base
    local n = 1
    while NS.GroupNamed(name) do
        n = n + 1
        name = base .. " " .. n
    end
    local g = { id = db.nextGroup, name = name }
    db.nextGroup = db.nextGroup + 1
    db.groups[#db.groups + 1] = g
    NS.Changed()
    return g
end

-- Moves a group one place up (by = -1) or down (1) in the order every list of
-- groups shows them in. False at the end of the list.
function NS.MoveGroup(id, by)
    for i, g in ipairs(db.groups) do
        if g.id == id then
            local j = i + by
            if j < 1 or j > #db.groups then return false end
            db.groups[i], db.groups[j] = db.groups[j], g
            NS.Changed()
            return true
        end
    end
    return false
end

-- Puts a group at a place in that order (1 = first). False when it is there
-- already, or there is no such group.
function NS.MoveGroupTo(id, place)
    local n = #db.groups
    place = math.max(1, math.min(n, math.floor(tonumber(place) or 0)))
    for i, g in ipairs(db.groups) do
        if g.id == id then
            if i == place then return false end
            table.remove(db.groups, i)
            table.insert(db.groups, place, g)
            NS.Changed()
            return true
        end
    end
    return false
end

-- Where a group is in that order, and how many there are.
function NS.GroupPlace(id)
    for i, g in ipairs(db.groups) do
        if g.id == id then return i, #db.groups end
    end
    return nil, #db.groups
end

-- False when another group has the name already: nothing is changed.
function NS.RenameGroup(id, name)
    local g = NS.Group(id)
    name = type(name) == "string" and strtrim(name) or ""
    if not g or g.pickup or name == "" then return end
    local other = NS.GroupNamed(name, g.id)
    if other then
        NS.Print(('there is already a group named "%s". Pick another name.'):format(other.name))
        return false
    end
    if g.name == name then return true end
    g.name = name
    NS.Changed()
    return true
end

function NS.RunCount(groupId)
    local n = 0
    for _, r in ipairs(db.runs) do
        if r.group == groupId then n = n + 1 end
    end
    return n
end

-- Deletes a raid group and every session recorded for it.
function NS.DeleteGroup(id)
    local found
    for i, g in ipairs(db.groups) do
        if g.id == id then
            table.remove(db.groups, i)
            found = true
            break
        end
    end
    if not found then return false end
    for i = #db.runs, 1, -1 do
        if db.runs[i].group == id then table.remove(db.runs, i) end
    end
    if cdb.run == id then cdb.run = nil end
    if cdb.view == id then cdb.view = PICKUP end
    if NS.GroupDeleted then NS.GroupDeleted() end
    if NS.GroupPlansDeleted then NS.GroupPlansDeleted(id) end
    NS.Changed()
    return true
end

-- kind: "de" (disenchanter) or "bank" (holds the trash drops). name nil clears it.
-- group: whose role; the group being recorded for when left out.
function NS.SetRole(kind, name, fromGargul, group)
    local g = group or NS.ActiveGroup()
    name = name and NS.Resolve(name) or nil
    if g[kind] == name then return end
    g[kind] = name
    if kind == "de" and not fromGargul and g == NS.ActiveGroup() and NS.PushDisenchanter then
        NS.PushDisenchanter(name)
    end
    NS.Changed()
end

-- For a dropdown that names group g's disenchanter or trash holder: nobody,
-- the players here, the group's members, and whoever has the role now.
function NS.RoleItems(g, kind)
    local items = { { value = "", label = "(nobody)" } }
    -- everyone in the party or raid and on the group's list, once each, A to Z,
    -- each in their class's colour
    local cls, names = {}, {}
    local function Add(name, class)
        if cls[name] == nil then names[#names + 1] = name end
        cls[name] = cls[name] or class or false
    end
    for name, class in pairs(NS.ReadRoster()) do Add(name, class) end
    if not g.pickup then
        for name, class in pairs(NS.Members(g)) do Add(name, class) end
    end
    table.sort(names, function(x, y)
        if x:lower() ~= y:lower() then return x:lower() < y:lower() end
        return x < y
    end)
    for _, name in ipairs(names) do
        items[#items + 1] = { value = name, label = "|c" .. NS.ClassColor(cls[name] or nil) .. name .. "|r" }
    end
    local current = g[kind]
    if current and cls[current] == nil then
        items[#items + 1] = { value = current, label = current .. " |cff888888(not in the group)|r" }
    end
    return items
end

-- A raid group's member list: name -> class file, or false while unknown.
function NS.Members(g)
    g.members = g.members or {}
    return g.members
end

function NS.MemberNames(g)
    local out = {}
    for name in pairs(NS.Members(g)) do out[#out + 1] = name end
    table.sort(out, function(a, b) return a:lower() < b:lower() end)
    return out
end

-- unsure: typed by hand and not found anywhere yet: a placeholder, see
-- NS.AddPlaceholder.
function NS.AddMember(g, name, class, unsure)
    name = NS.Name(name)
    if not name or g.pickup then return nil end
    local m = NS.Members(g)
    m[name] = class or m[name] or (g.former and g.former[name]) or roster[name] or false
    if g.former then g.former[name] = nil end
    g.unsure = g.unsure or {}
    g.unsure[name] = (unsure and roster[name] == nil) or nil
    NS.Changed()
    return name
end

-- Who was taken off the list: name -> class file, or false. Their sessions
-- and loot are still this group's history, so the summary keeps listing them
-- (NS.PhaseSummary). Back on the list, they are members again.
function NS.Former(g) return g.former or {} end

function NS.RemoveMember(g, name)
    local m = NS.Members(g)
    -- a placeholder was never a player: it has no history to keep
    if m[name] ~= nil and not (g.unsure and g.unsure[name]) then
        g.former = g.former or {}
        g.former[name] = m[name] or false
    end
    m[name] = nil
    if g.unsure then g.unsure[name] = nil end
    if g.roles then g.roles[name] = nil end
    if g.specs then g.specs[name] = nil end
    for slot, who in pairs(g.slots or {}) do
        if who == name then g.slots[slot] = nil end
    end
    if g.de == name then g.de = nil end
    if g.bank == name then g.bank = nil end
    NS.Changed()
end

-- What a group keeps per member besides the class: it goes along when the
-- member moves to another group.
local PER_MEMBER = { "unsure", "roles", "specs" }

-- Moves a member to another group, with their class, spec and role. slot: where
-- in that group's layout (left out: its bench). Whoever stands there comes the
-- other way, into the place the first one had; a player who is in both groups
-- goes to the bench of the one they stood in instead.
-- The group they leave keeps them in its history, like anybody removed from it.
-- Returns true and the name that came the other way, or false, and "there"
-- when the other group has that player already.
function NS.MoveMember(from, to, name, slot)
    if not (from and to) or from == to or from.pickup or to.pickup then return false end
    local fm, tm = NS.Members(from), NS.Members(to)
    if fm[name] == nil then return false end
    if tm[name] ~= nil then return false, "there" end
    local _, at = NS.GroupSlots(from)
    local back = at[name]
    if type(slot) ~= "number" or slot < 1 or slot > NS.GroupSize(to) or slot % 1 ~= 0 then slot = nil end
    local other = slot and NS.GroupSlots(to)[slot] or nil
    if other and fm[other] ~= nil then other = nil end
    local function Carry(a, b, who)
        local cls, kept = NS.Members(a)[who], {}
        for _, key in ipairs(PER_MEMBER) do kept[key] = a[key] and a[key][who] end
        NS.RemoveMember(a, who)
        NS.Members(b)[who] = cls or false
        if b.former then b.former[who] = nil end
        for _, key in ipairs(PER_MEMBER) do
            if kept[key] ~= nil then
                b[key] = b[key] or {}
                b[key][who] = kept[key]
            end
        end
    end
    Carry(from, to, name)
    if other then Carry(to, from, other) end
    if slot then NS.GroupSlots(to)[slot] = name end
    if other and back then NS.GroupSlots(from)[back] = other end
    NS.Changed()
    return true, other
end

-- Adds a member of one group to another as well, with their class, spec and
-- role: they are in both afterwards. slot: where in the other group's layout
-- (left out: its bench); whoever stands there goes to that group's bench.
-- Returns true, or false, and "there" when the other group has them already.
function NS.CopyMember(from, to, name, slot)
    if not (from and to) or from == to or from.pickup or to.pickup then return false end
    local fm, tm = NS.Members(from), NS.Members(to)
    if fm[name] == nil then return false end
    if tm[name] ~= nil then return false, "there" end
    tm[name] = fm[name] or false
    if to.former then to.former[name] = nil end
    for _, key in ipairs(PER_MEMBER) do
        local v = from[key] and from[key][name]
        if v ~= nil then
            -- a main and a second spec are a table: the copy has its own
            if type(v) == "table" then
                local own = {}
                for k, x in pairs(v) do own[k] = x end
                v = own
            end
            to[key] = to[key] or {}
            to[key][name] = v
        end
    end
    if type(slot) == "number" then NS.PlaceMember(to, name, slot) end
    NS.Changed()
    return true
end

-- A placeholder is a name on the list with no character behind it: somebody
-- heard of and not found in the game yet, or a seat kept for "a second
-- healer". It is planned with like anybody else. Its class is picked by hand
-- (NS.SetMemberClass), which gives it that class's specs to pick from.
-- Saved as g.unsure[name]; the class where every member's is, in g.members.
-- It becomes a character when a player by that name joins the party or raid
-- (NS.ResolveMembers), or when it is told who it is (NS.ConfirmMember).
function NS.IsPlaceholder(g, name)
    return (g and name and g.unsure and g.unsure[name]) and true or false
end

-- The name as it is kept: no colour codes or line breaks, single spaces.
function NS.PlaceholderName(text)
    text = Plain(text)
    if type(text) ~= "string" then return nil end
    text = strtrim((text:gsub("[%c|]", " "):gsub("%s+", " ")))
    return text ~= "" and text or nil
end

-- Returns the name it is on the list under; or nil, and the member who has
-- that name already.
function NS.AddPlaceholder(g, text)
    local name = NS.PlaceholderName(text)
    if not name or not g or g.pickup then return nil end
    local m, low = NS.Members(g), name:lower()
    for have in pairs(m) do
        if have:lower() == low then return nil, have end
    end
    m[name] = (g.former and g.former[name]) or roster[name] or false
    if g.former then g.former[name] = nil end
    g.unsure = g.unsure or {}
    -- somebody in the party or raid right now is no placeholder
    g.unsure[name] = (roster[name] == nil) or nil
    NS.Changed()
    return name
end

-- A placeholder's class, picked by hand; nil for none. The specs it had were
-- the other class's.
function NS.SetMemberClass(g, name, class)
    if not NS.IsPlaceholder(g, name) or (class ~= nil and type(class) ~= "string") then return false end
    local m = NS.Members(g)
    if (m[name] or nil) == class then return true end
    m[name] = class or false
    if g.specs then g.specs[name] = nil end
    NS.Changed()
    return true
end

-- A name typed by hand turned out to be this character. hold: it goes by
-- another name and is a placeholder still.
function NS.ConfirmMember(g, typed, name, class, hold)
    local m = NS.Members(g)
    local old = m[typed]
    if typed ~= name then m[typed] = nil end
    m[name] = class or old or m[name] or false
    if g.unsure then g.unsure[typed], g.unsure[name] = nil, nil end
    if hold then
        g.unsure = g.unsure or {}
        g.unsure[name] = true
    end
    if g.former then g.former[name] = nil end
    for _, kind in ipairs({ "de", "bank" }) do
        if g[kind] == typed then g[kind] = name end
    end
    if g.roles and typed ~= name and g.roles[typed] then
        g.roles[name], g.roles[typed] = g.roles[name] or g.roles[typed], nil
    end
    if g.specs and typed ~= name and g.specs[typed] then
        g.specs[name], g.specs[typed] = g.specs[name] or g.specs[typed], nil
    end
    -- the class picked by hand was another one: so were the specs
    if old and class and class ~= old and g.specs then g.specs[name] = nil end
    for slot, who in pairs(g.slots or {}) do
        if who == typed then g.slots[slot] = name end
    end
    NS.Changed()
end

-- What a player does in a raid group: tank, healer, melee or ranged. A player
-- who is flexible has a second role as well (a healer who can tank). The first
-- is the main one: the lists sort and group by it.
-- The roles come from the player's specs, which are what is set by hand, per
-- group (the same player can tank in one and heal in another): a main spec and
-- maybe a second one, of their class's (NS.SPECS in Buffs.lua).
-- Saved as g.specs = { name = key }, or { name = { main, second } }.
-- A role can only be set as such for a player whose class isn't known, who has
-- no specs to pick from: g.roles = { name = key }, or { name = { main, second } }.
-- A role saved before specs were what is set still counts until the player is
-- given a spec.
-- Disenchanter is in the same menus as an extra: a player holds it on top of
-- their roles, or without one. It is the group's one disenchanter (g.de,
-- NS.SetRole), the same one the dropdown above the sessions and Gargul set, so
-- giving it to a player takes it from whoever had it.
-- icon = { file, its size, left, right, top, bottom }: the game's own round
-- role icons for tank, healer and damage. The game has one damage icon, so
-- melee has that one and ranged has a bow.
local ROLE_ICONS = "Interface\\LFGFrame\\UI-LFG-ICON-PORTRAITROLES"
NS.RAID_ROLES = {
    { key = "tank", label = "Tank", short = "Tank", plural = "Tanks", icon = { ROLE_ICONS, 64, 0, 19, 22, 41 } },
    { key = "heal", label = "Healer", short = "Heal", plural = "Healers", icon = { ROLE_ICONS, 64, 20, 39, 1, 20 } },
    { key = "melee", label = "Melee", short = "Melee", plural = "Melee", icon = { ROLE_ICONS, 64, 20, 39, 22, 41 } },
    { key = "ranged", label = "Ranged", short = "Ranged", plural = "Ranged",
        icon = { "Interface\\Icons\\INV_Weapon_Bow_07", 64, 5, 59, 5, 59 } },
}
local roleRank, roleLabel, roleShort, roleIcon = {}, {}, {}, {}
for i, r in ipairs(NS.RAID_ROLES) do
    roleRank[r.key], roleLabel[r.key], roleShort[r.key], roleIcon[r.key] = i, r.label, r.short, r.icon
end

-- A role's icon as text, to put in a line. "" for no role.
function NS.RoleIcon(key, size)
    local i = roleIcon[key]
    if not i then return "" end
    size = size or 14
    return ("|T%s:%d:%d:0:0:%d:%d:%d:%d:%d:%d|t"):format(i[1], size, size, i[2], i[2], i[3], i[4], i[5], i[6])
end

local function SpecDef(cls, key)
    for _, spec in ipairs(NS.SPECS[cls or ""] or {}) do
        if spec.key == key then return spec end
    end
end

-- A player's main spec and second spec, as their entries of NS.SPECS; nil for
-- what they don't have. One that isn't a spec of the class the player turned
-- out to be counts as none.
function NS.Specs(g, name)
    local saved = g.specs and g.specs[name]
    if not saved then return nil, nil end
    local cls = NS.Members(g)[name]
    local a, b = saved, nil
    if type(saved) == "table" then a, b = saved[1], saved[2] end
    local main = SpecDef(cls, a)
    local second = main and b ~= a and SpecDef(cls, b) or nil
    return main, second
end
-- The main one's key and name.
function NS.Spec(g, name)
    local main = NS.Specs(g, name)
    if main then return main.key, main.label end
end

-- A spec's icon as text, to put in a line.
function NS.SpecIcon(spec, size)
    if not (spec and spec.icon) then return "" end
    size = size or 14
    return ("|T%d:%d:%d:0:0:64:64:5:59:5:59|t"):format(spec.icon, size, size)
end

-- A player's main role and second role; nil for what they don't have. Their
-- specs' roles; without a spec, the roles saved as such.
function NS.RaidRoles(g, name)
    local spec, spec2 = NS.Specs(g, name)
    if spec then return spec.role, (spec2 and spec2.role ~= spec.role) and spec2.role or nil end
    local saved = g.roles and g.roles[name]
    if type(saved) == "string" then return roleRank[saved] and saved or nil, nil end
    if type(saved) ~= "table" then return nil, nil end
    local main = roleRank[saved[1]] and saved[1] or nil
    local second = main and saved[2] ~= main and roleRank[saved[2]] and saved[2] or nil
    return main, second
end
-- The main role: what the lists sort a player by.
function NS.RaidRole(g, name) return (NS.RaidRoles(g, name)) end
function NS.RaidRoleLabel(key) return roleLabel[key] end
-- Where a role sorts: tanks, healers, melee, ranged, then players without one.
function NS.RaidRoleRank(key) return roleRank[key] or (#NS.RAID_ROLES + 1) end

local function SaveRoles(g, name, main, second)
    g.roles = g.roles or {}
    g.roles[name] = (second and { main, second }) or main or nil
    NS.Changed()
end

-- With a spec the roles are the specs': any saved as such go.
local function SaveSpecs(g, name, main, second)
    g.specs = g.specs or {}
    g.specs[name] = (second and { main, second }) or main or nil
    if g.roles then g.roles[name] = nil end
    NS.Changed()
end

-- Sets the main spec; nil takes both specs off, and a role saved without one.
-- Picking the second spec as the main one swaps the two.
function NS.SetSpec(g, name, key)
    if not g or g.pickup or not name then return end
    if key ~= nil and not SpecDef(NS.Members(g)[name], key) then return end
    local main, second = NS.Specs(g, name)
    local keep = second and second.key or nil
    if key == nil then
        keep = nil
    elseif key == keep then
        keep = main.key
    end
    SaveSpecs(g, name, key, keep)
end

-- Sets the second spec of a player who has a main one. nil, or the second spec
-- they already have, takes it off.
function NS.SetSecondSpec(g, name, key)
    if not g or g.pickup or not name then return end
    if key ~= nil and not SpecDef(NS.Members(g)[name], key) then return end
    local main, second = NS.Specs(g, name)
    if not main or key == main.key then return end
    SaveSpecs(g, name, main.key, (second == nil or key ~= second.key) and key or nil)
end

-- Sets the main role; nil takes both roles off. Picking the second role as
-- the main one swaps the two.
function NS.SetRaidRole(g, name, key)
    if not g or g.pickup or not name then return end
    if key ~= nil and not roleRank[key] then return end
    if NS.Specs(g, name) then return end -- the spec says
    local main, second = NS.RaidRoles(g, name)
    if key == nil then
        second = nil
    elseif key == second then
        second = main
    end
    SaveRoles(g, name, key, second)
end

-- Sets the second role of a player who has a main one. nil, or the second role
-- they already have, takes it off.
function NS.SetSecondRole(g, name, key)
    if not g or g.pickup or not name then return end
    if key ~= nil and not roleRank[key] then return end
    if NS.Specs(g, name) then return end
    local main, second = NS.RaidRoles(g, name)
    if not main or key == main then return end
    SaveRoles(g, name, main, key ~= second and key or nil)
end

-- A player's two cells of a list, as icons: the main spec's and the offspec's.
-- A player without a spec has the icons of the roles saved for them. "" for
-- what they don't have. size2: the second one's size, when it is to be smaller.
function NS.SpecCells(g, name, size, size2)
    local spec, spec2 = NS.Specs(g, name)
    if spec then return NS.SpecIcon(spec, size), spec2 and NS.SpecIcon(spec2, size2 or size) or "" end
    local main, second = NS.RaidRoles(g, name)
    return NS.RoleIcon(main, size), second and NS.RoleIcon(second, size2 or size) or ""
end

-- Where a player's main spec sorts: their class, then the spec's place in the
-- class's list. nil without one.
function NS.SpecRank(g, name)
    local spec = NS.Specs(g, name)
    if not spec then return nil end
    local cls = NS.Members(g)[name]
    for i, s in ipairs(NS.SPECS[cls or ""] or {}) do
        if s == spec then return ("%s%02d"):format(cls, i) end
    end
end

-- The same in one text, for the lists with one column for it: "DE" for the
-- disenchanter first, then the main spec's icon and the offspec's smaller
-- after it. DE is in front so that the icons stay in line down a column that
-- is set to the right. A dash for nothing at all.
function NS.RaidRoleText(g, name)
    local main, off = NS.SpecCells(g, name, 15, 11)
    local text = main ~= "" and (main .. (off ~= "" and (" " .. off) or "")) or nil
    if g.de == name then text = "|cffffd100DE|r" .. (text and (" " .. text) or "") end
    return text or "|cff555555-|r"
end

-- The same for a tooltip: its lines, in full.
function NS.RaidRoleLines(g, name)
    local spec, spec2 = NS.Specs(g, name)
    local main, second = NS.RaidRoles(g, name)
    local lines = {}
    if spec then
        lines[#lines + 1] = ("Main: %s (%s)"):format(spec.label, roleLabel[spec.role])
        if spec2 then lines[#lines + 1] = ("Offspec: %s (%s)"):format(spec2.label, roleLabel[spec2.role]) end
    else
        if main then lines[#lines + 1] = "Role: " .. roleLabel[main] end
        if second then lines[#lines + 1] = "Second role: " .. roleLabel[second] end
    end
    if g.de == name then lines[#lines + 1] = "Disenchanter" end
    return lines
end

-- The spec lines of a menu, for a player whose class is known:
--   "Main: Protection" for each spec of the class, with the spec's icon and its
--     role's; the player's main one in green
--   "Offspec: Fury" for each other spec, once there is a main one; the one
--     they have in green, and picking that takes it off
--   "No spec", which takes both off
--   "Also: Disenchanter"
-- A player whose class isn't known has no specs to pick from, and gets the
-- roles themselves: "Role: Tank", "Second role: Healer", "No role".
-- A rule under a line of a menu, to set groups of lines apart: an item with
-- line = true has one drawn along the bottom of its row. The kit draws every
-- menu row through UI.RenderRow, so the rule is added there and the kit's own
-- file stays as it is. The last line of a list never has one.
do
    local UI = NS.UI
    local kitRow = UI.RenderRow
    function UI.RenderRow(row, ...)
        kitRow(row, ...)
        local item = row.item
        local want = type(item) == "table" and item.line == true
        if want then
            local list = row:GetParent()
            local data = list and list.data
            if type(data) == "table" and data[#data] == item then want = false end
        end
        if want and not row.rule then
            row.rule = row:CreateTexture(nil, "OVERLAY")
            row.rule:SetHeight(1)
            row.rule:SetPoint("BOTTOMLEFT", 2, 0)
            row.rule:SetPoint("BOTTOMRIGHT", -2, 0)
            row.rule:SetColorTexture(0.45, 0.45, 0.5, 0.9)
        end
        if row.rule then row.rule:SetShown(want) end
    end
end

-- The spec lines of a player's menu, in groups with a rule under each: the
-- specs, the second specs, then "No spec" and the disenchanter.
function NS.RaidRoleMenu(items, g, name)
    local specs = NS.SPECS[NS.Members(g)[name] or ""]
    local main, second = NS.RaidRoles(g, name)
    if specs then
        local spec, spec2 = NS.Specs(g, name)
        local function Label(s, what, on, off)
            return NS.SpecIcon(s, 14) .. " " .. (on and "|cff40ff40" or "") .. what .. ": " .. s.label .. (on and "|r" or "")
                .. " " .. NS.RoleIcon(s.role, 12) .. ((on and off) and "  |cff888888(click to take off)|r" or "")
        end
        for _, s in ipairs(specs) do
            items[#items + 1] = { value = "role:spec:" .. s.key, label = Label(s, "Main", spec == s) }
        end
        items[#items].line = true
        if spec then
            for _, s in ipairs(specs) do
                if s ~= spec then
                    items[#items + 1] = { value = "role:spec2:" .. s.key, label = Label(s, "Offspec", spec2 == s, true) }
                end
            end
            items[#items].line = true
        end
        -- also the way to take off a role saved before specs were what is set
        if spec or main then items[#items + 1] = { value = "role:spec:", label = "No spec" } end
    else
        for _, r in ipairs(NS.RAID_ROLES) do
            items[#items + 1] = { value = "role:" .. r.key,
                label = NS.RoleIcon(r.key, 14) .. " " .. (main == r.key and "|cff40ff40" or "") .. "Role: " .. r.label }
        end
        items[#items].line = true
        if main then
            for _, r in ipairs(NS.RAID_ROLES) do
                if r.key ~= main then
                    items[#items + 1] = { value = "role:2:" .. r.key, label = NS.RoleIcon(r.key, 14) .. " " .. (second == r.key
                        and ("|cff40ff40Second role: " .. r.label .. "|r  |cff888888(click to take off)|r") or ("Second role: " .. r.label)) }
                end
            end
            items[#items].line = true
            items[#items + 1] = { value = "role:", label = "No role" }
        end
    end
    items[#items + 1] = { value = "role:+de", line = true,
        label = g.de == name and "|cff40ff40Also: Disenchanter|r  |cff888888(click to take off)|r" or "Also: Disenchanter" }
    return items
end

-- Takes a pick from such a menu. True when it was a role line.
function NS.PickRaidRole(g, name, value)
    local key = type(value) == "string" and value:match("^role:(.*)$")
    if not key then return false end
    local spec, spec2 = key:match("^spec:(.*)$"), key:match("^spec2:(.*)$")
    if key == "+de" then
        NS.SetRole("de", g.de ~= name and name or nil, nil, g)
    elseif spec then
        NS.SetSpec(g, name, spec ~= "" and spec or nil)
    elseif spec2 then
        NS.SetSecondSpec(g, name, spec2)
    elseif key:sub(1, 2) == "2:" then
        NS.SetSecondRole(g, name, key:sub(3))
    else
        NS.SetRaidRole(g, name, key ~= "" and key or nil)
    end
    return true
end

-- Sorts rows that have .name and .role: by role, then by main spec for rows
-- that carry it (.spec, from NS.SpecRank; those without one after the rest),
-- then by name.
function NS.SortByRaidRole(rows)
    table.sort(rows, function(a, b)
        local ra, rb = NS.RaidRoleRank(a.role), NS.RaidRoleRank(b.role)
        if ra ~= rb then return ra < rb end
        local sa, sb = a.spec or "~", b.spec or "~"
        if sa ~= sb then return sa < sb end
        return a.name:lower() < b.name:lower()
    end)
end

---------------------------------------------------------
--  SECTION: A group's layout
---------------------------------------------------------
-- A group is for a dungeon (one party of five) or a raid (g.kind; a raid when
-- not said). A raid has a size (g.size): a multiple of five up to 40, so two to
-- eight parties. Not picked yet: the smallest that holds the member list.
-- g.slots = { [slot] = name }: who stands where. Slots 1-5 are party 1, 6-10
-- party 2, and so on. A member with no slot is on the bench.
NS.RAID_SIZES = { 10, 15, 20, 25, 30, 35, 40 }

function NS.GroupKind(g) return g.kind == "dungeon" and "dungeon" or "raid" end

function NS.GroupSize(g)
    if NS.GroupKind(g) == "dungeon" then return 5 end
    local size = tonumber(g.size)
    if not size then
        local n = 0
        for _ in pairs(NS.Members(g)) do n = n + 1 end
        size = math.ceil(n / 5) * 5
    end
    return math.max(10, math.min(40, size))
end

function NS.PartyCount(g) return NS.GroupSize(g) / 5 end

-- The slots, with whatever no longer fits taken out: a slot past the size, a
-- name that left the list, a name in a second slot. Second value: name -> slot.
function NS.GroupSlots(g)
    if type(g.slots) ~= "table" then g.slots = {} end
    local slots, size, members, at = g.slots, NS.GroupSize(g), NS.Members(g), {}
    for slot = 1, 40 do
        local name = slots[slot]
        if name ~= nil then
            if slot > size or members[name] == nil or at[name] then
                slots[slot] = nil
            else
                at[name] = slot
            end
        end
    end
    return slots, at
end

function NS.SlotOf(g, name)
    local _, at = NS.GroupSlots(g)
    return at[name]
end

function NS.PartyOf(g, name)
    local slot = NS.SlotOf(g, name)
    return slot and math.ceil(slot / 5) or nil
end

-- Puts a member in a slot. Whoever stood there swaps with them, or goes to the
-- bench when the member came from it.
function NS.PlaceMember(g, name, slot)
    if g.pickup or NS.Members(g)[name] == nil then return false end
    if type(slot) ~= "number" or slot < 1 or slot > NS.GroupSize(g) or slot % 1 ~= 0 then return false end
    local slots, at = NS.GroupSlots(g)
    local from, other = at[name], slots[slot]
    if other == name then return true end
    slots[slot] = name
    if from then slots[from] = other end
    NS.Changed()
    return true
end

-- Back to the bench.
function NS.Unplace(g, name)
    local slots, at = NS.GroupSlots(g)
    if not at[name] then return false end
    slots[at[name]] = nil
    NS.Changed()
    return true
end

function NS.ClearSlots(g)
    g.slots = {}
    NS.Changed()
end

-- Members on the bench, tanks first (the role order), then by name.
function NS.Bench(g)
    local _, at = NS.GroupSlots(g)
    local rows = {}
    for _, name in ipairs(NS.MemberNames(g)) do
        if not at[name] then rows[#rows + 1] = { name = name, role = NS.RaidRole(g, name) } end
    end
    NS.SortByRaidRole(rows)
    local out = {}
    for i, r in ipairs(rows) do out[i] = r.name end
    return out
end

-- Fills the empty slots from the bench, in that order. Returns how many were placed.
function NS.PlaceEveryone(g)
    local slots = NS.GroupSlots(g)
    local bench, n = NS.Bench(g), 0
    for slot = 1, NS.GroupSize(g) do
        if slots[slot] == nil and bench[n + 1] then
            n = n + 1
            slots[slot] = bench[n]
        end
    end
    if n > 0 then NS.Changed() end
    return n
end

-- kind: "dungeon" or "raid".
function NS.SetGroupKind(g, kind)
    kind = kind == "dungeon" and "dungeon" or nil
    if g.pickup or g.kind == kind then return end
    g.kind = kind
    NS.GroupSlots(g) -- a dungeon keeps the first party only
    NS.Changed()
end

function NS.SetGroupSize(g, size)
    size = tonumber(size)
    if g.pickup or not size or g.size == size then return end
    g.size = math.max(10, math.min(40, math.ceil(size / 5) * 5))
    NS.GroupSlots(g) -- whoever stood past the new size is on the bench
    NS.Changed()
end

-- The one name of the list that a typed name stands for: the same name in any
-- capitals, or a lone first name that only one of them has.
function NS.MatchName(typed, names)
    local want = typed:lower()
    local found, count = nil, 0
    for _, name in ipairs(names) do
        local low = name:lower()
        if low == want then return name end
        if not want:find(" ", 1, true) and low:match("^(%S+)") == want then
            found, count = name, count + 1
        end
    end
    return count == 1 and found or nil
end

-- Hand-typed names of every raid group against who is in the party or raid now.
function NS.ResolveMembers()
    local names
    for _, g in ipairs(db.groups) do
        for typed in pairs(g.unsure or {}) do
            names = names or NS.RosterNames()
            local name = NS.MatchName(typed, names)
            if name then
                NS.ConfirmMember(g, typed, name, roster[name] or nil)
                if name ~= typed then NS.Print(("%s: '%s' is %s."):format(g.name, typed, name)) end
            end
        end
    end
end

-- Everyone in the party or raid right now goes on the list.
function NS.AddCurrentGroup(g)
    if g.pickup then return 0 end
    local m, n = NS.Members(g), 0
    for name, class in pairs(NS.ReadRoster()) do
        if m[name] == nil then n = n + 1 end
        m[name] = class or m[name] or false
    end
    NS.Changed()
    return n
end

---------------------------------------------------------
--  SECTION: Runs and entries
---------------------------------------------------------
function NS.AllRuns() return db.runs end

-- A group's runs, newest first. groupId left out: every group's.
function NS.Runs(groupId)
    local out = {}
    for i = #db.runs, 1, -1 do
        if groupId == nil or db.runs[i].group == groupId then out[#out + 1] = db.runs[i] end
    end
    return out
end

function NS.NewRun(info)
    local now = NS.Now()
    local run = {
        id = db.nextRun, group = info.group or NS.ActiveGroup().id, char = NS.Me(),
        inst = info.inst, map = info.map, kind = info.kind, lock = info.lock, reset = info.reset,
        start = now, last = now, bosses = {}, guids = {}, loot = {}, roster = {}, test = info.test,
    }
    db.nextRun = db.nextRun + 1
    db.runs[#db.runs + 1] = run
    NS.Changed()
    return run
end

function NS.DeleteRun(run)
    for i, r in ipairs(db.runs) do
        if r == run then table.remove(db.runs, i) break end
    end
    if NS.RunDeleted then NS.RunDeleted(run) end
    NS.Changed()
end

-- Files a session under another group: a raid group, or the pick-up runs.
function NS.MoveRun(run, groupId)
    if not NS.Group(groupId) or run.group == groupId then return end
    run.group = groupId
    NS.Changed()
end

-- A line of the user's own on a session, to remember it by (run.note). Empty
-- takes it off.
NS.NOTE_MAX = 60
function NS.SetRunNote(run, text)
    if type(text) ~= "string" then text = "" end
    text = text:gsub("[|%c]", "")
    text = text:gsub("^%s+", "")
    text = text:gsub("%s+$", "")
    text = text:sub(1, NS.NOTE_MAX)
    local note = text ~= "" and text or nil
    if run.note == note then return end
    run.note = note
    NS.Changed()
end

-- The night an entry belongs to: a raid that runs past midnight stays on the
-- evening's date (the day turns over at 6 in the morning).
-- Asked for every drop and every session on each redraw, so the answers are
-- kept, by quarter of an hour: every time zone is a whole number of those off
-- UTC, so a date never changes inside one.
local nights = {}
function NS.Night(t)
    t = (t or NS.Now()) - 6 * 3600
    local at = math.floor(t / 900)
    local night = nights[at]
    if not night then
        night = date("%Y-%m-%d", t)
        nights[at] = night
    end
    return night
end

-- What a drop was marked as when it was recorded: trash drops that went to the
-- trash holder, and loot the master looter handed to the disenchanter.
function NS.TagFor(run, e)
    local g = NS.Group(run.group)
    if not g or not e.to then return nil end
    if g.bank and e.to == g.bank and e.src == "trash" then return "bank" end
    if g.de and e.to == g.de and e.how == "ml" then return "de" end
    return nil
end

NS.HOW = {
    need = "Need", greed = "Greed", dis = "Disenchant roll", roll = "Won roll",
    ml = "Master loot", gargul = "Gargul", loot = "Looted",
}
NS.TAG = { de = "Disenchant", bank = "Trash holder" }

-- Held (e.held): looted by the master looter under master loot and not handed
-- out yet. It is nobody's loot until a decision names somebody: a winner on
-- the Loot master list (Rolls.lua), another ledger's word (Sync.lua), a
-- Gargul award, or by hand from the drop's menu. Until then it is in no
-- player's count and is listed as "Unassigned", with who is holding it. A
-- mark (disenchant, trash holder) says what a drop is, so a marked drop
-- isn't held.
function NS.IsHeld(e) return e.held == true and e.tag == nil end

function NS.HowText(e)
    if NS.IsHeld(e) then return "Unassigned" end
    local text = NS.HOW[e.how or "loot"] or tostring(e.how)
    -- a roll held by the loot master (Rolls.lua): what it was for, as the loot
    -- master named that kind of roll ("ms" and "os" are how 0.32 wrote it)
    if e.how == "roll" and e.pick then
        text = (e.pick == "ms" and "Main spec" or e.pick == "os" and "Off spec" or tostring(e.pick)) .. " roll"
    end
    if e.roll then text = text .. " " .. e.roll end
    return text
end

-- Main spec loot or off spec loot. What says so, first one that does:
--   the mark set by hand on the drop (e.spec, from its right-click menu)
--   the roll type it was won on in a loot master's roll (Rolls.lua: a type is
--     main spec or off spec, as the settings have it now)
--   Gargul's award (e.os; awards written down before 0.72 say it in their note)
-- Everything else is main spec: the game's own rolls and plain loot don't say.
local function RecordedOff(e)
    if e.how == "roll" then
        local t = NS.RollTypeOf and NS.RollTypeOf(e)
        return (t and t.off) and true or false
    end
    if e.how == "gargul" then
        return (e.os or (type(e.note) == "string" and e.note:find("^off spec") ~= nil)) and true or false
    end
    return false
end

function NS.IsOffSpec(e)
    if e.spec == "os" then return true end
    if e.spec == "ms" then return false end
    return RecordedOff(e)
end

-- By hand. The mark is kept only where it says something else than the record.
function NS.SetOffSpec(e, on)
    on = on and true or false
    e.spec = (RecordedOff(e) ~= on) and (on and "os" or "ms") or nil
    NS.Changed()
end

-- Whether off spec loot counts as a player's loot (the Loot column of the
-- group summary and of the grid, and "Most loot"). It is always listed.
function NS.CountsOffSpec() return db.countOffSpec ~= false end
function NS.SetCountsOffSpec(on)
    if on then db.countOffSpec = nil else db.countOffSpec = false end
    NS.Changed()
end
function NS.Counts(e) return db.countOffSpec ~= false or not NS.IsOffSpec(e) end

function NS.SourceText(run, e)
    if e.src == "boss" then
        local b = run.bosses[e.boss or 0]
        return (b and b.name or "Boss") .. (e.guess and " ?" or "")
    end
    return e.mob and ("Trash: " .. e.mob) or "Trash"
end

-- An item's class number, or nil when the game can't place the item. An item
-- keeps its class, so the game is asked once for each.
local itemClass = {}
local function ItemClass(id)
    if not id then return nil end
    if itemClass[id] then return itemClass[id] end
    local get = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    if type(get) ~= "function" then return nil end
    local ok, _, _, _, _, _, class = pcall(get, id)
    if not ok or type(class) ~= "number" then return nil end
    itemClass[id] = class
    return class
end

-- Other words people use for what goes in a slot, for the search. The game's
-- own word for the slot ("Back"), the item's type ("Armor") and its kind
-- ("Cloth") come from the game and are added to these.
local SLOT_WORDS = {
    INVTYPE_HEAD = "head helm helmet hat", INVTYPE_NECK = "neck necklace amulet",
    INVTYPE_SHOULDER = "shoulder shoulders pauldrons", INVTYPE_CLOAK = "back cloak cape",
    INVTYPE_CHEST = "chest chestpiece body", INVTYPE_ROBE = "chest chestpiece body robe",
    INVTYPE_WRIST = "wrist wrists bracers bracer", INVTYPE_HAND = "hands gloves gauntlets",
    INVTYPE_WAIST = "waist belt", INVTYPE_LEGS = "legs pants leggings", INVTYPE_FEET = "feet boots shoes",
    INVTYPE_FINGER = "finger ring", INVTYPE_TRINKET = "trinket",
    INVTYPE_WEAPON = "weapon one-hand one hand 1h", INVTYPE_2HWEAPON = "weapon two-hand two hand 2h",
    INVTYPE_WEAPONMAINHAND = "weapon main hand mainhand mh 1h", INVTYPE_WEAPONOFFHAND = "weapon off hand offhand oh 1h",
    INVTYPE_SHIELD = "shield off hand offhand oh", INVTYPE_HOLDABLE = "off hand offhand oh held",
    INVTYPE_RANGED = "ranged", INVTYPE_RANGEDRIGHT = "ranged", INVTYPE_THROWN = "ranged thrown", INVTYPE_RELIC = "relic",
}

-- The left-hand lines of an item's tooltip, as text; {} while the game has none.
local kindTip
local function ItemTipLines(id)
    local out = {}
    if C_TooltipInfo and C_TooltipInfo.GetItemByID then
        local ok, data = pcall(C_TooltipInfo.GetItemByID, id)
        if ok and type(data) == "table" and type(data.lines) == "table" then
            for _, line in ipairs(data.lines) do
                local text = type(line) == "table" and Plain(line.leftText)
                if type(text) == "string" then out[#out + 1] = text end
            end
            if #out > 0 then return out end
        end
    end
    pcall(function()
        kindTip = kindTip or CreateFrame("GameTooltip", "LootLedgerKindTip", nil, "GameTooltipTemplate")
        kindTip:SetOwner(UIParent, "ANCHOR_NONE")
        kindTip:ClearLines()
        kindTip:SetHyperlink("item:" .. id)
        for i = 1, tonumber(kindTip:NumLines()) or 0 do
            local fs = _G["LootLedgerKindTipTextLeft" .. i]
            local text = fs and Plain(fs:GetText())
            if type(text) == "string" then out[#out + 1] = text end
        end
    end)
    return out
end

-- The classes an item is for, as its tooltip's "Classes: ..." line names them;
-- nil for an item without that line. loaded: whether the game had the tooltip.
local function ItemClasses(id)
    local fmt = rawget(_G, "ITEM_CLASSES_ALLOWED")
    local head, tail
    if type(fmt) == "string" then head, tail = fmt:match("^(.-)%%s(.*)$") end
    local lines = ItemTipLines(id)
    local loaded = #lines >= 2 and ItemInfo(id) ~= nil
    if not head or head == "" then return nil, loaded end
    for _, line in ipairs(lines) do
        line = line:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
        if line:sub(1, #head) == head and (tail == "" or line:sub(-#tail) == tail) then
            return line:sub(#head + 1, #line - #tail), true
        end
    end
    return nil, loaded
end

-- What an item is, in small letters, for the search: the slot it goes in under
-- every name above, its kind and its type. "" for one the game can't place. An
-- item keeps these, so the game is asked once for each.
-- A token: an item of the game's Miscellaneous type that only some classes can
-- use (a "Classes:" line in its tooltip), as the pieces handed in for tier
-- armour are. It is found by "token" and "tier", and by those classes' names.
-- Until the game has the item's tooltip, nothing is kept and it is asked again.
local itemKind = {}
function NS.ItemKindText(id)
    if not id then return "" end
    if itemKind[id] then return itemKind[id] end
    local get = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    if type(get) ~= "function" then return "" end
    local ok, _, kind, sub, loc, _, class, subclass = pcall(get, id)
    if not ok or type(class) ~= "number" then return "" end
    kind, sub, loc = Plain(kind), Plain(sub), Plain(loc)
    local parts = {}
    if type(loc) == "string" and loc ~= "" then
        local word = _G[loc] -- the game's own name for the slot
        if type(word) == "string" then parts[#parts + 1] = word end
        if SLOT_WORDS[loc] then parts[#parts + 1] = SLOT_WORDS[loc] end
    end
    if type(sub) == "string" then parts[#parts + 1] = sub end
    if type(kind) == "string" then parts[#parts + 1] = kind end
    -- the game's word for these is "Staves"
    if class == 2 and subclass == 10 then parts[#parts + 1] = "staff" end
    local settled = true
    if class == 15 then
        local classes, loaded = ItemClasses(id)
        if classes then
            parts[#parts + 1] = "token tier teir"
            parts[#parts + 1] = classes
        end
        settled = loaded
    end
    local text = table.concat(parts, "\n"):lower()
    if settled then itemKind[id] = text end
    return text
end

-- Recipes, patterns, plans and the like (item class 9).
function NS.IsRecipe(e)
    if e.recipe ~= nil then return e.recipe end
    return ItemClass(e.item) == 9
end

-- Weapons and armour (item classes 2 and 4): what can be disenchanted. Anything
-- else among the disenchanted drops is what came out of it. e.gear = false is
-- saved for what the game says is neither, so the spreadsheets know it too; an
-- item the game can't place counts as gear.
function NS.IsGear(e)
    if e.gear ~= nil then return e.gear end
    local class = ItemClass(e.item)
    if class and class ~= 2 and class ~= 4 then
        e.gear = false
        return false
    end
    return true
end

-- Items the player flagged to be ignored: item ID -> name. They are still
-- recorded, like everything, and never shown, announced or exported.
function NS.Ignored() return db.ignore end

function NS.SetIgnored(itemID, on, name)
    if not itemID then return end
    db.ignore[itemID] = on and (name or db.ignore[itemID] or ("item " .. itemID)) or nil
    NS.LootEdited()
    NS.Changed()
end

-- Every drop is recorded. What is shown, counted and exported is what reaches
-- the quality picked in the window, minus the items flagged to be ignored.
-- Recipes go by the same quality, unless the window's "Recipes follow the
-- quality setting" box is unticked: then they have a lowest quality of their
-- own. The game's recipe class has the class spell books in it too.
function NS.Shown(e)
    if db.ignore[e.item or 0] then return false end
    local floor = db.minQuality or 0
    if db.recipeFollow == false and NS.IsRecipe(e) then floor = db.recipeQuality or 0 end
    return (e.q or 1) >= floor
end

-- How many of a session's drops are shown. Asked for every session listed on
-- each redraw, so the count is kept until something it goes by is different: the
-- number of drops, the last one, the quality settings, or lootEdits. That one
-- goes up (NS.LootEdited) with whatever the others don't show: an item ignored,
-- a drop's quality learned, drops put in or taken out before the last one.
local counts = setmetatable({}, { __mode = "k" })
local lootEdits = 0
function NS.LootEdited() lootEdits = lootEdits + 1 end

function NS.ShownCount(run)
    local loot, c = run.loot, counts[run]
    local size = #loot
    if c and c.size == size and c.last == loot[size] and c.edits == lootEdits and c.quality == db.minQuality
        and c.follow == db.recipeFollow and c.recipes == db.recipeQuality then
        return c.n
    end
    local n = 0
    for _, e in ipairs(loot) do
        if NS.Shown(e) then n = n + 1 end
    end
    if not c then
        c = {}
        counts[run] = c
    end
    c.n, c.size, c.last, c.edits = n, size, loot[size], lootEdits
    c.quality, c.follow, c.recipes = db.minQuality, db.recipeFollow, db.recipeQuality
    return n
end

function NS.AddEntry(run, e)
    if NS.IsRecipe(e) then e.recipe = true end
    NS.IsGear(e)
    e.t = e.t or NS.Now()
    e.n = e.n or 1
    e.cls = e.cls or NS.ClassOf(e.to)
    if e.tag == nil then e.tag = NS.TagFor(run, e) end
    -- A drop that is hidden (its quality, or ignored) changes nothing on screen,
    -- and most drops are. Everything is redrawn for one that is shown, for the
    -- first of a session or of a night, and when it is what makes the session
    -- certain. The small loot history has the time of the latest drop, hidden
    -- or not, on its lines (Recent.lua).
    local before = run.loot[#run.loot]
    local redraw = NS.Shown(e) or not before or run.prov or NS.Night(before.t) ~= NS.Night(e.t)
    run.loot[#run.loot + 1] = e
    run.last, run.prov = NS.Now(), nil
    if db.chat and not run.test and NS.Shown(e) then
        NS.Print(("%s: %s to %s (%s%s)"):format(NS.SourceText(run, e), NS.ItemLink(e), e.to or "?",
            NS.HowText(e), e.tag and (", " .. NS.TAG[e.tag]:lower()) or ""))
    end
    if redraw then
        NS.Changed()
    elseif NS.RecentLootLater then
        NS.RecentLootLater()
    end
    return e
end

function NS.DeleteEntry(run, e)
    for i, x in ipairs(run.loot) do
        if x == e then table.remove(run.loot, i) break end
    end
    NS.LootEdited()
    NS.Changed()
end

---------------------------------------------------------
--  SECTION: Confirm box
---------------------------------------------------------
function NS.Confirm(text, fn)
    if not (StaticPopupDialogs and StaticPopup_Show) then return end
    StaticPopupDialogs.LOOTLEDGER_CONFIRM = StaticPopupDialogs.LOOTLEDGER_CONFIRM or {
        text = "%s", button1 = YES or "Yes", button2 = NO or "No",
        OnAccept = function(_, data) if type(data) == "function" then data() end end,
        timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
    }
    StaticPopup_Show("LOOTLEDGER_CONFIRM", text, nil, fn)
end

---------------------------------------------------------
--  SECTION: Sample run
---------------------------------------------------------
-- A made-up raid night, so the window and the spreadsheet can be looked at
-- before anything real has dropped.
local function Link(q, id, name)
    return ("|cff%s|Hitem:%d::::::::60:::::|h[%s]|h|r"):format(NS.QUALITY_HEX[q], id, name)
end

function NS.AddSample()
    local now = NS.Now()
    local g = NS.ViewGroup()
    local run = NS.NewRun({ inst = "Molten Core (sample)", map = 409, kind = "raid", test = true, group = g.id })
    run.start = now - 5400
    local de, bank = g.de or "Tessa Quillfeather", g.bank or "Borin Stonehand"
    run.bosses = {
        { id = 663, name = "Lucifron", t = now - 4800 },
        { id = 664, name = "Magmadar", t = now - 3900 },
        { id = 665, name = "Gehennas", t = now - 2700 },
    }
    local rows = {
        { -5300, 2, 7909, "Aquamarine", bank, "WARRIOR", "need", 96, "trash", nil, "Molten Giant" },
        { -5200, 4, 16802, "Arcanist Belt", "Mira Ashgrove", "MAGE", "need", 71, "trash", nil, "Firelord" },
        { -4780, 4, 16800, "Arcanist Boots", "Mira Ashgrove", "MAGE", "gargul", 88, "boss", 1 },
        { -4770, 4, 16805, "Felheart Gloves", "Dunmar Vale", "WARLOCK", "gargul", 64, "boss", 1 },
        { -4760, 4, 18870, "Helm of the Lifegiver", de, "PRIEST", "gargul", nil, "boss", 1 },
        { -4400, 3, 17011, "Lava Core", bank, "WARRIOR", "need", 100, "trash", nil, "Lava Annihilator" },
        { -3880, 4, 16796, "Arcanist Leggings", "Selene Marsh", "MAGE", "ml", nil, "boss", 2 },
        { -3870, 4, 17073, "Earthshaker", "Kargan Holt", "WARRIOR", "ml", nil, "boss", 2 },
        { -3860, 4, 18203, "Eskhandar's Right Claw", "Ivo Brandt", "ROGUE", "ml", nil, "boss", 2 },
        { -3100, 2, 7910, "Star Ruby", bank, "WARRIOR", "greed", 54, "trash", nil, "Ancient Core Hound" },
        { -2680, 4, 16839, "Earthfury Gauntlets", "Yara Stonewind", "SHAMAN", "need", 92, "boss", 3 },
        { -2670, 4, 16812, "Gloves of Prophecy", "Tessa Quillfeather", "PRIEST", "need", 45, "boss", 3 },
        { -2660, 4, 18878, "Sorcerous Dagger", de, "PRIEST", "ml", nil, "boss", 3 },
    }
    for _, r in ipairs(rows) do
        local e = { t = now + r[1], q = r[2], item = r[3], link = Link(r[2], r[3], r[4]), n = 1, to = r[5],
            cls = r[6], how = r[7], roll = r[8], src = r[9], boss = r[10], mob = r[11] }
        if r[5] == de and (r[7] == "ml" or (r[7] == "gargul" and not r[8])) then e.tag = "de" end
        if r[5] == bank and r[9] == "trash" then e.tag = "bank" end
        if e.tag == nil then e.tag = false end
        NS.AddEntry(run, e)
    end
    for _, e in ipairs(run.loot) do
        if e.tag == false then e.tag = nil end
        run.roster[e.to] = e.cls
    end
    -- a few who were there and got nothing
    for name, class in pairs({ ["Hale Corwin"] = "PALADIN", ["Odessa Pike"] = "HUNTER", ["Rurik Thane"] = "DRUID" }) do
        run.roster[name] = class
    end
    run.last = now - 2600
    return run
end

function NS.ClearSamples()
    local n = 0
    for i = #db.runs, 1, -1 do
        if db.runs[i].test then
            table.remove(db.runs, i)
            n = n + 1
        end
    end
    NS.Changed()
    return n
end

---------------------------------------------------------
--  SECTION: Slash command
---------------------------------------------------------
local function RoleCommand(kind, label, arg)
    if arg == "" then
        arg = NS.UnitFull("target")
        if not arg then
            local cur = NS.ActiveGroup()[kind]
            NS.Print(label .. " for " .. NS.ActiveGroup().name .. ": " .. (cur or "nobody")
                .. ". Target someone or add a name to set it, 'none' to clear.")
            return
        end
    end
    if arg:lower() == "none" then arg = nil end
    NS.SetRole(kind, arg)
    NS.Print(label .. " for " .. NS.ActiveGroup().name .. ": " .. (NS.ActiveGroup()[kind] or "nobody") .. ".")
end

SLASH_LOOTLEDGER1 = "/lootledger"
SLASH_LOOTLEDGER2 = "/ll"
SlashCmdList.LOOTLEDGER = function(msg)
    if not db then return end
    msg = strtrim(msg or "")
    local cmd, arg = msg:match("^(%S*)%s*(.-)$")
    cmd = (cmd or ""):lower()
    if cmd == "" then
        -- on another tab: over to the loot history instead of closing
        if NS.TabShown("calendar") or NS.TabShown("groups") or NS.TabShown("settings") then
            NS.ShowHistory("loot")
        else
            NS.ToggleHistory()
        end
    elseif cmd == "config" or cmd == "settings" then
        NS.ShowConfig()
    elseif cmd == "de" then
        RoleCommand("de", "Disenchanter", arg)
    elseif cmd == "bank" or cmd == "holder" then
        RoleCommand("bank", "Trash holder", arg)
    elseif cmd == "export" then
        NS.ShowExport()
    elseif cmd == "pin" or cmd == "master" then
        NS.ShowMasterPin()
    elseif cmd == "loot" or cmd == "tonight" then
        if NS.ToggleRecentLoot then NS.ToggleRecentLoot() end
    elseif cmd == "deathroll" or cmd == "dr" then
        if NS.ShowDeathRoll then NS.ShowDeathRoll() end
    elseif cmd == "calendar" or cmd == "cal" then
        NS.ToggleCalendar(not NS.ViewGroup().pickup and NS.ViewGroup().id or nil)
    elseif cmd == "test" then
        if arg:lower() == "clear" then
            NS.Print(NS.ClearSamples() .. " sample run(s) removed.")
        elseif arg:lower() == "roll" then
            -- a test item rolled with the group (Rolls.lua)
            if NS.RollGroupTest then NS.RollGroupTest() end
        else
            NS.AddSample()
            NS.Print("sample run added to " .. NS.ViewGroup().name .. ". |cffffd100/ll test clear|r removes it.")
            NS.ShowHistory("loot")
        end
    elseif cmd == "status" then
        NS.Print(NS.StatusText())
    elseif cmd == "start" or cmd == "invite" or cmd == "members" then
        local g = (arg ~= "" and NS.FindGroup(arg)) or (arg == "" and not NS.ViewGroup().pickup and NS.ViewGroup()) or nil
        if not g then
            local names = {}
            for _, x in ipairs(db.groups) do names[#names + 1] = x.name end
            NS.Print((arg ~= "" and ("no raid group called '" .. arg .. "'. ") or "which raid group? ")
                .. "|cffffd100/ll " .. cmd .. " <name>|r, one of: " .. (#names > 0 and table.concat(names, ", ") or "(none yet)") .. ".")
        elseif cmd == "start" then
            NS.StartGroupRun(g.id)
        elseif cmd == "invite" then
            NS.InviteGroup(g)
        else
            NS.ShowMembers(g)
        end
    elseif cmd == "sync" then
        -- the loot decisions, to or from the group's other LootLedgers (Sync.lua)
        if NS.SyncNow then NS.SyncNow() end
    elseif cmd == "stop" or cmd == "end" then
        if not NS.EndGroupRun() then NS.Print("no raid group's run is on; sessions are pick-up runs.") end
    else
        NS.Print("|cffffd100/ll|r history window   |cffffd100/ll config|r settings   "
            .. "|cffffd100/ll start [group]|r that raid group's run   |cffffd100/ll stop|r back to pick-up runs   "
            .. "|cffffd100/ll invite [group]|r invite its members   |cffffd100/ll members [group]|r   "
            .. "|cffffd100/ll calendar|r planned raids   |cffffd100/ll loot|r loot history   "
            .. "|cffffd100/ll de [name]|r disenchanter   |cffffd100/ll bank [name]|r trash holder   "
            .. "|cffffd100/ll sync|r loot decisions to or from the group   "
            .. "|cffffd100/ll export|r copy as a table   |cffffd100/ll status|r   |cffffd100/ll test|r sample run")
    end
end

---------------------------------------------------------
--  SECTION: Loading
---------------------------------------------------------
local ev = CreateFrame("Frame")
ev:RegisterEvent("ADDON_LOADED")
ev:SetScript("OnEvent", function(self, event, name)
    if name ~= ADDON then return end
    self:UnregisterEvent("ADDON_LOADED")
    LootLedgerDB = LootLedgerDB or {}
    db = LootLedgerDB
    for k, v in pairs(DEFAULTS) do
        if db[k] == nil then
            db[k] = type(v) == "table" and { hide = false } or v
        end
    end
    if type(db.groups) ~= "table" or #db.groups == 0 then
        db.groups = { { id = 1, name = "Group 1" }, { id = 2, name = "Group 2" } }
        db.nextGroup = 3
    end
    db.nextGroup = db.nextGroup or (#db.groups + 1)
    db.runs = type(db.runs) == "table" and db.runs or {}
    db.nextRun = db.nextRun or (#db.runs + 1)
    -- disenchanted drops saved before 0.76.0: which are gear, which what came out of it
    for _, r in ipairs(db.runs) do
        for _, e in ipairs(type(r.loot) == "table" and r.loot or {}) do
            if e.tag == "de" then NS.IsGear(e) end
        end
    end
    db.ignore = type(db.ignore) == "table" and db.ignore or {}
    db.pickup = type(db.pickup) == "table" and db.pickup or {}
    db.pickup.id, db.pickup.name, db.pickup.pickup = PICKUP, "Pick-up runs", true
    db.v = 2
    -- Up to 0.2.0 every session went to the first raid group, because there was
    -- nowhere else for it to go. Those weren't that group's runs: once, they are
    -- refiled as pick-up runs. Sessions in any other group were put there on purpose.
    if not db.refiled then
        db.refiled = true
        for _, r in ipairs(db.runs) do
            if r.group == 1 then r.group = PICKUP end
        end
    end
    LootLedgerCharDB = LootLedgerCharDB or {}
    cdb = LootLedgerCharDB
    cdb.group = nil -- up to 0.2.0: the group picked in the window, which was also recorded for
    if not NS.Group(cdb.view) then cdb.view = PICKUP end
    if cdb.run and (cdb.run == PICKUP or not NS.Group(cdb.run)) then cdb.run = nil end
    NS.db, NS.cdb = db, cdb
    for _, fn in ipairs(NS.onLoad) do fn() end
end)
