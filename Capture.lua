---------------------------------------------------------
--  LootLedger - reading the game: instance, bosses, loot, rolls
--  Author: Dranged
---------------------------------------------------------
-- Where each fact comes from:
--   who got an item ........ the "receives loot" chat line (CHAT_MSG_LOOT)
--   won by roll, and the
--   roll itself ............ the roll lines in the same chat event
--   master looted .......... a "receives loot" line while the loot method is master
--                            loot and the item is at or above the loot threshold
--   boss or trash .......... the corpse an item sat on (GetLootSourceInfo, when this
--                            character opens it): its creature against Dungeon
--                            Journal's bosses, its name against the session's kills.
--                            An item nobody showed us on a corpse goes by the loot
--                            lists (Lookup.lua), then by the clock: rare or better
--                            within 3 minutes of a boss kill counts as that boss's,
--                            and is marked as a guess.
--   which copy of the
--   instance this is ....... nothing the game gives says: see "a new copy" below
-- The combat log is closed to addons on Forever, so kills come from
-- ENCOUNTER_START / ENCOUNTER_END / BOSS_KILL. UNIT_DIED is listened to as well,
-- but on Forever it has only ever reported players: the 17 sessions saved up to
-- 2026-12-14 hold no creature's death. So a boss's corpse is not known by its
-- death, and is recognised when it is opened (BossCorpse).
local ADDON, NS = ...
local Plain = NS.Plain

local db
local where         -- { map, inst, kind, lock, reset } while inside a recorded instance
local run           -- the session being written to; opened on zoning in
local enc           -- the encounter in progress: { id, name, guids }
local lastEnd       -- the last boss kill: { clock, boss = index, known, looted }
local pend = {}     -- itemID -> sightings waiting for someone to receive the item
local seen = {}     -- corpse:item:n keys already turned into a sighting
local rolls = {}    -- itemID -> { [name] = { n, kind } }
local encHint = {}  -- itemID -> encounter ID, from the game's loot history

local RAID_GAP = 16 * 3600      -- a raid run with no known lockout continues within this
local DUNGEON_GAP = 30 * 60     -- a dungeon run continues within this
local BOSS_WINDOW = 180         -- seconds after a kill that unseen rare+ drops count as the boss's

local function Clock() return GetTime and GetTime() or 0 end

-- A creature's GUID, as against a player's, a pet's or a chest's.
local function IsCreature(guid)
    local kind = type(guid) == "string" and guid:match("^(%a+)%-")
    return kind == "Creature" or kind == "Vehicle"
end

---------------------------------------------------------
--  SECTION: Sessions
---------------------------------------------------------
-- A session (a "run" in the saved data) is one copy of an instance.
--   zoning in ...... the session opens at once, with the group as it stands.
--                    The newest session of that instance is continued if it is
--                    recent enough (half an hour for a dungeon)
--   a new copy ..... the game's "has been reset" message closes the session,
--                    and so does a boss of it being up again
--   raids .......... the saved lockout ties the evenings of one lockout together
-- The game gives an addon nothing that names the copy of an instance. Elsewhere
-- a creature's GUID does: its server and zone fields are the same for every
-- creature of one copy. On WoW Forever those two fields are different for every
-- creature (seen in Blackrock Spire, 2026-12-06), and treating a different pair
-- as a fresh copy split one run in two after a reload. They are not read any more.
local function ForgetSightings()
    for k in pairs(pend) do pend[k] = nil end
    for k in pairs(seen) do seen[k] = nil end
    lastEnd = nil
end

local function Empty(r) return #r.bosses == 0 and #r.loot == 0 end

local function Mine(r)
    return r.group == NS.ActiveGroup().id and r.map == where.map and r.char == NS.Me() and not r.test
end

local function Say(text)
    if db.chat then NS.Print(text) end
end

-- Everyone who was in the group at any point of the session: name -> class.
local function NoteRoster()
    if not run then return end
    run.roster = run.roster or {}
    for name, class in pairs(NS.Roster()) do
        run.roster[name] = class or run.roster[name] or false
    end
end

-- By what identifies the instance: the raid lockout.
local function FindByKey()
    local runs = NS.AllRuns()
    for i = #runs, 1, -1 do
        local r = runs[i]
        if Mine(r) and not r.closed then
            if where.kind == "raid" and where.lock and r.lock == where.lock then return r end
        end
    end
end

-- Before that is known: the newest session of this instance, if it is recent.
local function FindByTime()
    local now = NS.Now()
    local runs = NS.AllRuns()
    for i = #runs, 1, -1 do
        local r = runs[i]
        if Mine(r) then
            if r.closed then return nil end
            if where.lock and r.lock and r.lock ~= where.lock then return nil end
            if where.kind == "raid" and r.reset then return (r.reset > now) and r or nil end
            local gap = (where.kind == "raid") and RAID_GAP or DUNGEON_GAP
            return (now - (r.last or 0) < gap) and r or nil
        end
    end
end

local function StartRun()
    run = NS.NewRun({ inst = where.inst, map = where.map, kind = where.kind, lock = where.lock, reset = where.reset })
    -- provisional until the lockout is known or something is written
    run.prov = (not where.lock) or nil
    NoteRoster()
    return run
end

local function PeekRun() return run end

local function EnsureRun()
    if run then return run end
    if not where then return nil end
    return StartRun()
end

-- Picks the session for the instance just entered.
local function OpenSession()
    run = FindByKey() or FindByTime()
    if run then
        run.guids = run.guids or {}
        NoteRoster()
        Say(("%s: continuing the session from %s (%d drops)."):format(where.inst, date("%H:%M", run.start), NS.ShownCount(run)))
    else
        StartRun()
        local n = 0
        for _ in pairs(run.roster) do n = n + 1 end
        local g = NS.ActiveGroup()
        Say(("%s: session started %s, %d in the group."):format(where.inst,
            g.pickup and "as a pick-up run" or ("for " .. g.name), n))
    end
    NS.Changed()
end

local function CloseRun(r)
    r.closed = true
    if run == r then run = nil end
    ForgetSightings()
    NS.Changed()
end

function NS.CurrentRun() return run end

-- For things that happen outside the instance (a Gargul award traded in town):
-- the session in progress, or this group's last one if it is recent.
function NS.RecentRun()
    if where then return EnsureRun() end
    local gid, now = NS.ActiveGroup().id, NS.Now()
    local runs = NS.AllRuns()
    for i = #runs, 1, -1 do
        local r = runs[i]
        if r.group == gid and not r.test then
            return (now - (r.last or 0) < 6 * 3600) and r or nil
        end
    end
end

-- A raid group was deleted, and its sessions with it.
function NS.GroupDeleted()
    if run and not NS.Group(run.group) then
        run = nil
        ForgetSightings()
        if where then OpenSession() end
    end
end

-- Folds one session into another: bosses by encounter, drops and corpses
-- re-pointed at them. When the two are of different instances, what comes in
-- says which it is from (a boss's inst and map, a trash drop's inst), and the
-- session lists the instance (also): the grid brackets each one's columns.
local function Merge(from, into)
    local map = {}
    local function InstOf(r, x) return x.inst or r.inst end
    if from.inst ~= into.inst or from.also then
        local have = { [into.inst or ""] = true }
        for _, a in ipairs(into.also or {}) do have[a.inst or ""] = true end
        local function Also(inst, m)
            if have[inst or ""] then return end
            have[inst or ""] = true
            into.also = into.also or {}
            into.also[#into.also + 1] = { inst = inst, map = m }
        end
        Also(from.inst, from.map)
        for _, a in ipairs(from.also or {}) do Also(a.inst, a.map) end
        for _, b in ipairs(from.bosses) do
            if not b.inst then b.inst, b.map = from.inst, from.map end
            if b.inst == into.inst then b.inst, b.map = nil, nil end
        end
        for _, e in ipairs(from.loot) do
            if e.src ~= "boss" then
                local inst = e.inst or from.inst
                e.inst = inst ~= into.inst and inst or nil
            end
        end
    end
    for i, b in ipairs(from.bosses) do
        local at
        for j, x in ipairs(into.bosses) do
            if InstOf(into, x) == InstOf(into, b) and ((b.id and x.id == b.id) or (not b.id and not x.id and x.name == b.name)) then at = j end
        end
        if not at then
            into.bosses[#into.bosses + 1] = b
            at = #into.bosses
        end
        map[i] = at
    end
    into.guids = into.guids or {}
    for guid, i in pairs(from.guids or {}) do into.guids[guid] = map[i] or i end
    for _, e in ipairs(from.loot) do
        if e.boss then e.boss = map[e.boss] or e.boss end
        into.loot[#into.loot + 1] = e
    end
    into.roster = into.roster or {}
    for name, class in pairs(from.roster or {}) do
        into.roster[name] = class or into.roster[name] or false
    end
    for _, list in pairs(pend) do
        for _, p in ipairs(list) do
            if p.boss then p.boss = map[p.boss] or p.boss end
        end
    end
    if lastEnd and lastEnd.boss then lastEnd.boss = map[lastEnd.boss] or lastEnd.boss end
    into.last, into.prov = math.max(into.last or 0, from.last or 0), nil
end

-- Two sessions become one, by hand from the window: the later one is folded
-- into the earlier one. A boss both have is one column. Returns the session
-- that is left.
-- They can be of different instances, unless one of them is the session being
-- recorded: what is recorded next would have no instance of its own to go under.
function NS.CanCombine(a, b)
    if not (a and b) or a == b or a.draft or b.draft then return false end
    if (a.inst ~= b.inst or a.also or b.also) and (a == run or b == run) then return false end
    return true
end

function NS.CombineRuns(a, b)
    if not NS.CanCombine(a, b) then return nil end
    local into, from = a, b
    if (b.start or 0) < (a.start or 0) then into, from = b, a end
    Merge(from, into)
    into.start = math.min(into.start or from.start or 0, from.start or into.start or 0)
    into.closed = from.closed -- the later one says whether it is still going
    into.lock, into.reset = into.lock or from.lock, into.reset or from.reset
    if run == from then run = into end
    NS.DeleteRun(from)
    NS.Changed()
    return into
end

-- A raid group's run was started by hand while standing in an instance: the
-- session open here becomes that group's. If the group already has a session
-- of this lockout, or a recent one of this instance, the two become one.
function NS.AdoptRun()
    if not where then return end
    local gid = NS.ActiveGroup().id
    local old = run
    if old and old.group == gid then return end
    -- the group's own session of this lockout, or its recent one of this instance:
    -- the one that zoning in for the group would have continued
    local match = FindByKey() or FindByTime()
    if match and match ~= old then
        run = match
        run.guids = run.guids or {}
        if old then
            if not Empty(old) then Merge(old, match) end
            NS.DeleteRun(old)
        end
    elseif old then
        old.group = gid
    end
    NoteRoster()
    NS.Changed()
end

function NS.RunDeleted(r)
    if run == r then
        run = nil
        ForgetSightings()
    end
end

-- In a party or raid but not inside yet: the group as it stands, shown in the
-- window as "Current group". Nothing is saved until an instance is entered.
local draft
function NS.DraftRun()
    if where then return nil end
    if not ((IsInRaid and IsInRaid()) or (IsInGroup and IsInGroup())) then return nil end
    draft = draft or { draft = true, inst = "Current group", bosses = {}, loot = {}, roster = {} }
    draft.group, draft.start = NS.ActiveGroup().id, NS.Now()
    draft.inst = NS.GroupRun() and ("Current group: " .. NS.GroupRun().name) or "Current group"
    for k in pairs(draft.roster) do draft.roster[k] = nil end
    for name, class in pairs(NS.ReadRoster()) do draft.roster[name] = class end
    return draft
end

local function ReadLock()
    if not (where and where.kind == "raid" and GetNumSavedInstances and GetSavedInstanceInfo) then return end
    local okN, n = pcall(GetNumSavedInstances)
    n = okN and Plain(n)
    if type(n) ~= "number" then return end
    for i = 1, n do
        local ok, name, id, reset, _, locked = pcall(GetSavedInstanceInfo, i)
        if ok and Plain(name) == where.inst and Plain(locked) and type(Plain(reset)) == "number" and reset > 0 then
            where.lock, where.reset = Plain(id), NS.Now() + reset
            if run and (not run.lock or run.lock == where.lock) then
                -- the game tells this often: a redraw only for what it didn't say before
                local news = run.lock ~= where.lock or run.prov
                run.lock, run.reset, run.prov = where.lock, where.reset, nil
                if news then NS.Changed() end
            end
            return
        end
    end
end

local function CheckInstance()
    local okI, inside, kind = pcall(IsInInstance)
    inside, kind = okI and Plain(inside), okI and Plain(kind)
    local track = inside and (kind == "raid" or (kind == "party" and db.dungeons))
    if not track then
        if where then
            local old = run
            where, run, enc = nil, nil, nil
            if old then
                if old.prov and Empty(old) then
                    NS.DeleteRun(old) -- zoned in and out again with nothing seen
                else
                    old.last = NS.Now()
                end
            end
            ForgetSightings()
            if NS.CheckGrouped then NS.CheckGrouped() end
            NS.Changed()
        end
        return
    end
    local ok, name, _, _, _, _, _, _, map = pcall(GetInstanceInfo)
    name, map = ok and Plain(name), ok and tonumber(Plain(map))
    if type(name) ~= "string" or not map then return end
    if where and where.map == map and where.kind == kind then return end
    where = { map = map, inst = name, kind = kind, entered = NS.Now() }
    run, enc = nil, nil
    ForgetSightings()
    NS.ReadRoster()
    if kind == "raid" and RequestRaidInfo then pcall(RequestRaidInfo) end
    ReadLock()
    OpenSession()
end
NS.CheckInstance = CheckInstance

function NS.StatusText()
    if not where then
        local okI, inside, kind = pcall(IsInInstance)
        if okI and Plain(inside) and Plain(kind) == "party" and not db.dungeons then
            return "Not recording: 5-player dungeons are switched off in the settings."
        end
        local g = NS.GroupRun()
        local as = g and (" for " .. g.name) or " as a pick-up run"
        if NS.DraftRun() then return "In a group. A session opens" .. as .. " when you enter a dungeon or raid." end
        return "Not in a dungeon or raid. A session opens" .. as .. " when you enter one."
    end
    local g = (run and NS.Group(run.group)) or NS.ActiveGroup()
    local text = "Recording " .. where.inst .. (g.pickup and " as a pick-up run" or (" for " .. g.name))
    if run then
        text = text .. (": %d drops, %d bosses"):format(NS.ShownCount(run), #run.bosses)
        if run.prov then text = text .. ". Open, not locked in yet (nothing killed or looted)" end
    end
    return text .. "."
end

---------------------------------------------------------
--  SECTION: Bosses
---------------------------------------------------------
-- A boss of the session is up again: the instance was reset, and what follows
-- is a new session. Nobody tells a group member about a reset, so the old
-- session will have carried on since zoning back in. Whatever was written down
-- since then (trash on the way to this boss, bosses skipped the first time) is
-- the new copy's and moves over to the new session.
-- at: the index in r.bosses of the boss that is up again.
local function Restart(r, at)
    local since = where and where.entered
    local was = r.bosses[at]
    CloseRun(r)
    -- only when that boss died before this visit: otherwise nothing separates the two
    if not (since and was and (was.t or 0) < since) then return end
    local first -- the first boss killed in this visit; bosses are in kill order
    for i, b in ipairs(r.bosses) do
        if not first and (b.t or 0) >= since then first = i end
    end
    local moving = first ~= nil
    for _, e in ipairs(r.loot) do
        if (e.t or 0) >= since then moving = true end
    end
    if not moving then return end
    local new = StartRun()
    new.guids = new.guids or {}
    local shift = first and (first - 1) or 0
    if first then
        for i = first, #r.bosses do new.bosses[#new.bosses + 1] = r.bosses[i] end
        for i = #r.bosses, first, -1 do r.bosses[i] = nil end
        for guid, i in pairs(r.guids or {}) do
            if i >= first then
                new.guids[guid], r.guids[guid] = i - shift, nil
            end
        end
    end
    local kept = {}
    for _, e in ipairs(r.loot) do
        if (e.t or 0) >= since then
            if e.boss and first and e.boss >= first then
                e.boss = e.boss - shift
            elseif e.boss then
                -- pinned to a boss of the old copy: it can only be this copy's trash
                e.boss, e.src = nil, "trash"
            end
            new.loot[#new.loot + 1] = e
        else
            kept[#kept + 1] = e
        end
    end
    r.loot = kept
    r.last = math.min(r.last or since, since)
    new.start, new.prov = since, nil
    Say(("%s: the instance was reset, so a new session was started from when you came back in (%d drops moved to it)."):format(
        where.inst, #new.loot))
end

local function OnEncounterStart(id, name)
    id, name = tonumber(Plain(id)), Plain(name)
    if not where or not id then return end
    -- The same boss again means the instance was reset: what follows is a new run.
    local r = PeekRun()
    if r then
        for i, b in ipairs(r.bosses) do
            if b.id == id then Restart(r, i) break end
        end
    end
    enc = { id = id, name = type(name) == "string" and name or nil, guids = {} }
    for i = 1, 5 do
        local ok, guid = pcall(UnitGUID, "boss" .. i)
        guid = ok and Plain(guid)
        if type(guid) == "string" then
            enc.guids[guid] = true
            -- a rare spawn: the grid puts the silver dragon around its portrait
            local okC, class = pcall(UnitClassification, "boss" .. i)
            class = okC and Plain(class)
            if class == "rare" or class == "rareelite" then enc.rare = true end
        end
    end
end

local function OnBossDown(id, name)
    id, name = tonumber(Plain(id)), Plain(name)
    if not where or not id then return end
    local r = EnsureRun()
    local idx
    for i, b in ipairs(r.bosses) do
        if b.id == id then idx = i end
    end
    if idx then
        -- ENCOUNTER_END and BOSS_KILL both report the one kill
        if lastEnd and lastEnd.boss == idx and Clock() - lastEnd.clock < 30 then return end
        Restart(r, idx)
        r = EnsureRun()
    end
    r.bosses[#r.bosses + 1] = { id = id, t = NS.Now(), rare = (enc and enc.id == id and enc.rare) or nil,
        name = (type(name) == "string" and name) or (enc and enc.id == id and enc.name) or ("Boss " .. id) }
    idx = #r.bosses
    local known = false
    if enc and enc.id == id then
        for guid in pairs(enc.guids) do
            r.guids[guid] = idx
            known = true
        end
    end
    lastEnd = { clock = Clock(), boss = idx, known = known }
    enc = nil
    r.last, r.prov = NS.Now(), nil
    if where.kind == "raid" and RequestRaidInfo then pcall(RequestRaidInfo) end
    NS.Changed()
end

-- A boss the game has no encounter for (one summoned for a quest, a rare
-- spawn): Dungeon Journal lists its creature, and that creature's death is the
-- kill. Two creatures that are one boss there (Jarien and Sothos) are one
-- kill, and so is the same creature dying again.
local function LoneDeath(guid)
    local npc = NS.NpcOf(guid)
    if not npc or (run and run.guids[guid]) then return end
    local name, rare = NS.LoneBoss(npc)
    if not name then return end
    local r = EnsureRun()
    if not r then return end
    local idx
    for i, b in ipairs(r.bosses) do
        if b.lone and b.name == name then idx = i end
    end
    if not idx then
        r.bosses[#r.bosses + 1] = { npc = npc, lone = true, t = NS.Now(), rare = rare or nil, name = name }
        idx = #r.bosses
        r.last, r.prov = NS.Now(), nil
    end
    r.guids[guid] = idx
    lastEnd = { clock = Clock(), boss = idx, known = true }
    NS.Changed()
end

-- Only a creature's death counts. A player's is reported too, and used to be
-- taken for "the boss's death was seen": after a fight somebody died in, the
-- boss's own corpse then passed for trash.
local function OnDied(guid)
    guid = Plain(guid)
    if not where or not IsCreature(guid) then return end
    if enc then
        enc.guids[guid] = true
    elseif lastEnd and run and Clock() - lastEnd.clock < 3 then
        -- the death can be reported just after the encounter's end
        run.guids[guid] = lastEnd.boss
        lastEnd.known = true
    else
        LoneDeath(guid)
    end
end

---------------------------------------------------------
--  SECTION: Sightings (what dropped where)
---------------------------------------------------------
local function AddPending(id, p)
    local list = pend[id]
    if not list then
        list = {}
        pend[id] = list
    end
    -- One drop is seen twice by whoever opens the corpse: in the loot window and
    -- as the roll that starts with it. The loot window's reading wins.
    for _, old in ipairs(list) do
        if p.clock - old.clock < 5 and old.exact ~= p.exact then
            if p.exact then
                old.src, old.boss, old.mob, old.guess, old.exact = p.src, p.boss, p.mob, p.guess, true
            end
            return
        end
    end
    list[#list + 1] = p
end

local function TakePending(id)
    local list = pend[id]
    if not list then return nil end
    local now = Clock()
    while list[1] and now - list[1].clock > 3 * 3600 do table.remove(list, 1) end
    return table.remove(list, 1)
end

local function NameOf(guid)
    for _, unit in ipairs({ "target", "mouseover" }) do
        local ok, g = pcall(UnitGUID, unit)
        if ok and Plain(g) == guid then
            local okN, name = pcall(UnitName, unit)
            name = okN and Plain(name)
            if type(name) == "string" and name ~= "" then return name end
        end
    end
end

-- A boss's corpse, told by the corpse itself: the session's kill it is.
--   1. Dungeon Journal lists its creature under a boss, and the session has a
--      kill of that boss: by the Journal's encounter table or by name, a title
--      after a comma aside ("Bandalar, Summit Guardian" is the Journal's "Bandalar")
--   2. the corpse has the name of a kill (name: it is the target or under the mouse)
--   3. the Journal's name for the boss is no fight of the game's: the newest
--      kill the Journal has no boss for is that fight under the game's name
--   4. there is no such kill: a boss the game has no encounter for, and opening
--      its corpse is the kill (LoneDeath)
-- The corpse is then kept for the kill (run.guids), which also tells the loot
-- lists and the portrait which creature the kill was.
local function BossCorpse(r, guid, name)
    if not IsCreature(guid) then return nil end
    local idx, unnamed = NS.BossOfCreature(r, NS.NpcOf(guid))
    idx = idx or NS.BossNamed(r, name)
    if not idx and unnamed then idx = NS.UnlistedKill(r) end
    if idx then
        r.guids[guid] = idx
        return idx
    end
    if unnamed then
        LoneDeath(guid)
        return r.guids[guid]
    end
    return nil
end

-- "boss", index, nil, guess  or  "trash", nil, mob name
local function Classify(guids)
    local r = PeekRun()
    local mob, kind
    for _, guid in ipairs(guids) do
        local idx = r and r.guids[guid]
        -- part of a boss's fight (Gyth, for Rend), when its death wasn't seen during it
        if not idx and r then idx = NS.PartOfBoss(r, NS.NpcOf(guid)) end
        local name = NameOf(guid)
        if not idx and r then idx = BossCorpse(r, guid, name) end
        if idx then
            if lastEnd and lastEnd.boss == idx then lastEnd.looted = true end
            return "boss", idx
        end
        kind = kind or guid:match("^(%a+)")
        mob = mob or name
    end
    if lastEnd then
        local age = Clock() - lastEnd.clock
        -- a chest that appears instead of a corpse
        if kind == "GameObject" and age <= 300 and not lastEnd.looted then
            return "boss", lastEnd.boss, nil, true
        end
        -- no death was reported for that boss, so its corpse can't be told apart
        if not lastEnd.known and age <= 120 then
            return "boss", lastEnd.boss, nil, true
        end
    end
    return "trash", nil, mob
end

local function OnLootWindow()
    if not where or not (GetNumLootItems and GetLootSlotLink) then return end
    local okN, n = pcall(GetNumLootItems)
    n = okN and Plain(n)
    if type(n) ~= "number" then return end
    local ordinal = {}
    for slot = 1, n do
        local okL, link = pcall(GetLootSlotLink, slot)
        link = okL and Plain(link)
        local id = NS.ItemID(link)
        if id then
            local quality
            if GetLootSlotInfo then
                local okQ, _, _, _, _, q = pcall(GetLootSlotInfo, slot)
                quality = okQ and Plain(q)
            end
            if type(quality) ~= "number" then quality = NS.Quality(link) end
            do
                local guids = {}
                if GetLootSourceInfo then
                    local res = { pcall(GetLootSourceInfo, slot) }
                    if res[1] then
                        for i = 2, #res, 2 do
                            local guid = Plain(res[i])
                            if type(guid) == "string" then guids[#guids + 1] = guid end
                        end
                    end
                end
                local fresh = true
                if guids[1] then
                    local base = guids[1] .. ":" .. id
                    ordinal[base] = (ordinal[base] or 0) + 1
                    local key = base .. ":" .. ordinal[base]
                    fresh = not seen[key]
                    seen[key] = true
                else
                    local list = pend[id]
                    local last = list and list[#list]
                    fresh = not (last and Clock() - last.clock < 30)
                end
                if fresh then
                    local src, boss, mob, guess = Classify(guids)
                    AddPending(id, { clock = Clock(), src = src, boss = boss, mob = mob, guess = guess, exact = true })
                end
            end
        end
    end
end

local function BossByClock(quality)
    return lastEnd and Clock() - lastEnd.clock <= BOSS_WINDOW and (quality or 0) >= 3
end

local function OnRollStart(rollID)
    if not where or not GetLootRollItemLink then return end
    local ok, link = pcall(GetLootRollItemLink, rollID)
    link = ok and Plain(link)
    local id = NS.ItemID(link)
    if not id then return end
    local p = { clock = Clock(), src = "trash", exact = false }
    if BossByClock(NS.Quality(link)) then p.src, p.boss, p.guess = "boss", lastEnd.boss, true end
    AddPending(id, p)
end

-- Where a drop came from, most certain first:
--   the boss corpse it was seen on; the game's own loot history; a loot database
--   (Lookup.lua); the corpse it was seen on when that wasn't a known boss; the clock.
local function Source(e)
    local p = TakePending(e.item)
    if p and p.src == "boss" and not p.guess then
        e.src, e.boss, e.mob = p.src, p.boss, p.mob
        return
    end
    local hint = encHint[e.item]
    if hint and run then
        for i, b in ipairs(run.bosses) do
            if b.id == hint then
                e.src, e.boss = "boss", i
                return
            end
        end
    end
    local kind, index, from, several = NS.LookUp(run, e.item)
    if kind == "boss" then
        e.src, e.boss, e.db, e.guess = "boss", index, from, several
        return
    elseif kind == "trash" then
        e.src, e.db, e.mob = "trash", from, p and p.src == "trash" and p.mob or nil
        return
    end
    if p then
        e.src, e.boss, e.mob, e.guess = p.src, p.boss, p.mob, p.guess or nil
        return
    end
    if BossByClock(e.q) then
        e.src, e.boss, e.guess = "boss", lastEnd.boss, true
    else
        e.src = "trash"
    end
end

-- Drops under Trash that no loot list put there are looked up again: by the
-- name of the corpse they were seen on, then in the loot lists. What can have
-- changed since they were written down is the matching (a fight's title) or a
-- loot list. Only a boss that was dead by then takes a drop, and never as one
-- of several that could have dropped it. A drop moved by hand is left alone.
local function Refile(r)
    local n = 0
    -- Both go by the session's kills and the loot lists, and nothing here changes
    -- those: each item and each name is looked up once. false: looked up, no boss.
    local byItem, byMob = {}, {}
    local function OfItem(id)
        if byItem[id] == nil then
            local kind, i, source, several = NS.LookUp(r, id)
            byItem[id] = kind == "boss" and not several and { i, source } or false
        end
        return byItem[id]
    end
    local function OfMob(name)
        if byMob[name] == nil then byMob[name] = NS.BossNamed(r, name) or false end
        return byMob[name] or nil
    end
    for _, e in ipairs(r.loot) do
        if e.src == "trash" and not e.db and not e.inst and not e.hand and e.item then
            local index, from = e.mob and OfMob(e.mob) or nil, nil
            if not index then
                local hit = OfItem(e.item)
                if hit then index, from = hit[1], hit[2] end
            end
            local b = index and r.bosses[index]
            if b and not b.inst and (b.t or 0) <= (e.t or 0) then
                e.src, e.boss, e.db, e.mob = "boss", index, from, nil
                n = n + 1
            end
        end
    end
    return n
end

-- At login and reload, for the sessions of the last 16 hours.
function NS.RefileRecent()
    local now, n = NS.Now(), 0
    for _, r in ipairs(NS.AllRuns()) do
        if not r.test and not r.from and (r == run or now - (r.last or r.start or 0) < RAID_GAP) then n = n + Refile(r) end
    end
    if n > 0 then
        Say(("%d drop%s moved from Trash to the boss: the loot lists were read again."):format(n, n == 1 and "" or "s"))
        NS.Changed()
    end
    return n
end

-- For a drop another ledger told this one about (Sync.lua): where it is from.
function NS.SyncSource(r, e)
    if where and r == run then Source(e) else e.src = "trash" end
end

local function OnHistoryDrop(encounterID, lootListID)
    local get = C_LootHistory and C_LootHistory.GetSortedInfoForDrop
    if type(get) ~= "function" then return end
    local ok, info = pcall(get, encounterID, lootListID)
    if not ok or type(info) ~= "table" then return end
    local id = NS.ItemID(Plain(info.itemHyperlink))
    encounterID = tonumber(Plain(encounterID))
    if id and encounterID and encounterID > 0 then encHint[id] = encounterID end
end

---------------------------------------------------------
--  SECTION: Who got it
---------------------------------------------------------
local function IsMasterLoot(quality)
    local method
    if GetLootMethod then
        local ok, m = pcall(GetLootMethod)
        method = ok and Plain(m)
    elseif C_PartyInfo and C_PartyInfo.GetLootMethod then
        local ok, m = pcall(C_PartyInfo.GetLootMethod)
        method = ok and Plain(m)
    end
    if not (method == "master" or method == 2) then return false end
    local threshold = 2
    if GetLootThreshold then
        local ok, t = pcall(GetLootThreshold)
        t = ok and Plain(t)
        if type(t) == "number" then threshold = t end
    end
    return quality >= threshold
end

-- Whether that player is the group's master looter.
local function IsMaster(name)
    if name == NS.Me() then return NS.IAmLootMaster ~= nil and NS.IAmLootMaster() end
    return NS.MasterLooterName ~= nil and NS.MasterLooterName() == name
end

local function FindWaiting(r, id, name)
    for i = #r.loot, 1, -1 do
        local e = r.loot[i]
        if e.item == id and e.to == name and e.wait then return e end
    end
end

local function OnReceive(name, link, count)
    local id, quality = NS.ItemID(link), NS.Quality(link)
    if not id then return end
    local r
    if where then r = PeekRun() else r = NS.RecentRun() end
    -- a roll win or a Gargul award already wrote this drop down
    local waiting = r and FindWaiting(r, id, name)
    if waiting then
        waiting.wait = nil
        waiting.link = waiting.link or link
        NS.Changed()
        return
    end
    if not where then return end
    r = EnsureRun()
    local e = { item = id, link = link, q = quality, n = count or 1, to = name,
        how = IsMasterLoot(quality) and "ml" or "loot" }
    -- under master loot, what the master looter takes is held to be handed
    -- out: nobody's loot yet (NS.IsHeld)
    if e.how == "ml" and IsMaster(name) then e.held = true end
    Source(e)
    NS.AddEntry(r, e)
    -- the master looter's own: onto the list of what is to be handed out (Rolls.lua)
    if NS.NoteMasterLoot then NS.NoteMasterLoot(r, e) end
    -- marked for the disenchanter or the trash holder: the mark says what it is
    if e.tag then e.held = nil end
    -- a pick-up is in everybody's chat: nothing to tell the other ledgers (Sync.lua)
    if NS.SyncSeen then NS.SyncSeen(r, e, "fresh") end
end

local function OnWon(name, link, kind, number)
    local id, quality = NS.ItemID(link), NS.Quality(link)
    if not id or not where then return end
    local r = EnsureRun()
    local rolled = rolls[id] and rolls[id][name]
    kind = kind or (rolled and rolled.kind) or "roll"
    number = number or (rolled and rolled.n)
    rolls[id] = nil
    -- the pick-up line can come first
    local now = NS.Now()
    for i = #r.loot, 1, -1 do
        local e = r.loot[i]
        if now - (e.t or 0) > 60 then break end
        if e.item == id and e.to == name and (e.how == "loot" or e.how == "ml") and not e.gl then
            e.how, e.roll, e.held = kind, number, nil
            if NS.SyncSeen then NS.SyncSeen(r, e, "update") end
            NS.Changed()
            return
        end
    end
    local e = { item = id, link = link, q = quality, n = 1, to = name, how = kind, roll = number, wait = true }
    Source(e)
    NS.AddEntry(r, e)
    if NS.SyncSeen then NS.SyncSeen(r, e, "fresh") end
end

---------------------------------------------------------
--  SECTION: Loot chat
---------------------------------------------------------
-- The game's own message formats ("%s receives loot: %s.") turned into Lua
-- patterns, so this works in any client language.
local function Compile(fmt, isMe, kind)
    if type(fmt) ~= "string" or fmt == "" then return nil end
    fmt = fmt:gsub("^|HlootHistory:%%d|h.-|h:?%s*", "")
    local out, kinds, i = { "^" }, {}, 1
    while i <= #fmt do
        local a, b, k = fmt:find("^%%%d*%$?([sd])", i)
        if a then
            kinds[#kinds + 1] = k
            out[#out + 1] = (k == "d") and "(%d+)" or "(.-)"
            i = b + 1
        else
            local c = fmt:sub(i, i)
            out[#out + 1] = c:match("%w") and c or ("%" .. c)
            i = i + 1
        end
    end
    out[#out + 1] = "$"
    return { pat = table.concat(out), kinds = kinds, me = isMe, kind = kind }
end

local LINK_MARK = "\001"

-- The message has its item link swapped for LINK_MARK first, so a pattern only
-- matches when one of its %s slots is exactly the link.
local function Match(p, text)
    local caps = { text:match(p.pat) }
    if #caps == 0 then return nil end
    local out, gotLink = { me = p.me, kind = p.kind }, false
    for i, c in ipairs(caps) do
        if p.kinds[i] == "d" then
            out.n = out.n or tonumber(c)
        elseif c == LINK_MARK then
            gotLink = true
        else
            out.name = c
        end
    end
    return gotLink and out or nil
end

local P
local function Patterns()
    if P then return P end
    P = { receive = {}, won = {}, rolled = {} }
    local function Add(list, key, isMe, kind)
        local p = Compile(_G[key], isMe, kind)
        if p then list[#list + 1] = p end
    end
    Add(P.receive, "LOOT_ITEM_SELF_MULTIPLE", true)
    Add(P.receive, "LOOT_ITEM_SELF", true)
    Add(P.receive, "LOOT_ITEM_MULTIPLE")
    Add(P.receive, "LOOT_ITEM")
    for _, k in ipairs({ { "NEED", "need" }, { "GREED", "greed" }, { "DE", "dis" } }) do
        Add(P.won, "LOOT_ROLL_YOU_WON_NO_SPAM_" .. k[1], true, k[2])
        Add(P.won, "LOOT_ROLL_WON_NO_SPAM_" .. k[1], false, k[2])
    end
    Add(P.won, "LOOT_ROLL_YOU_WON", true)
    Add(P.won, "LOOT_ROLL_WON")
    Add(P.rolled, "LOOT_ROLL_ROLLED_NEED_ROLE_BONUS", false, "need")
    Add(P.rolled, "LOOT_ROLL_ROLLED_NEED", false, "need")
    Add(P.rolled, "LOOT_ROLL_ROLLED_GREED", false, "greed")
    Add(P.rolled, "LOOT_ROLL_ROLLED_DE", false, "dis")
    P.reset = Compile(_G.INSTANCE_RESET_SUCCESS or "%s has been reset.")
    return P
end

local function First(list, text)
    for _, p in ipairs(list) do
        local m = Match(p, text)
        if m then return m end
    end
end

local function Who(m)
    if m.me or not m.name or m.name == "" then return NS.Me() end
    return NS.Resolve(m.name)
end

local function OnLootChat(text)
    text = Plain(text)
    if type(text) ~= "string" then return end
    local link = text:match("|c[^|]+|Hitem:.-|h.-|h|r") or text:match("|Hitem:.-|h.-|h")
    if not link then return end
    local s, e = text:find(link, 1, true)
    local bare = text:sub(1, s - 1) .. LINK_MARK .. text:sub(e + 1)
    bare = bare:gsub("^|HlootHistory:%d+|h.-|h:?%s*", "")
    local p = Patterns()

    local m = First(p.rolled, bare)
    if m then
        local id, name = NS.ItemID(link), Who(m)
        if id and name and m.n then
            rolls[id] = rolls[id] or {}
            rolls[id][name] = { n = m.n, kind = m.kind }
        end
        return
    end
    m = First(p.won, bare)
    if m then
        OnWon(Who(m), link, m.kind, m.n)
        return
    end
    m = First(p.receive, bare)
    if m then OnReceive(Who(m), link, m.n) end
end

local function OnSystemChat(text)
    text = Plain(text)
    if type(text) ~= "string" then return end
    local name = text:match(Patterns().reset.pat)
    if not name then return end
    local runs = NS.AllRuns()
    for i = #runs, 1, -1 do
        local r = runs[i]
        if r.inst == name and not r.test then
            if not r.closed then CloseRun(r) end
            return
        end
    end
end

---------------------------------------------------------
--  SECTION: Gargul awards
---------------------------------------------------------
-- a: { gl = checksum, item, link, to, by, roll, note, de, received, os = off spec }
-- An award is the same drop as a pick-up already in the log (the winner's own,
-- or the master looter's who then hands it over), so it rewrites that entry.
function NS.GargulAward(a)
    local r = NS.RecentRun()
    if not r then return end
    local now = NS.Now()
    -- somebody else's award, which Gargul told this addon about: theirs to tell
    -- the other ledgers (Sync.lua)
    local learned = not (a.by == NS.Me() or (a.by == nil and NS.IAmLootMaster ~= nil and NS.IAmLootMaster()))
    local e
    for _, x in ipairs(r.loot) do
        if x.gl == a.gl then e = x end
    end
    if not e then
        for i = #r.loot, 1, -1 do
            local x = r.loot[i]
            if x.item == a.item and not x.gl and x.to == a.to and now - (x.t or 0) < 4 * 3600 then
                e = x
                break
            end
        end
    end
    if not e then
        local me = NS.Me()
        for i = #r.loot, 1, -1 do
            local x = r.loot[i]
            if x.item == a.item and not x.gl and (x.to == a.by or x.to == me) and now - (x.t or 0) < 4 * 3600 then
                e = x
                e.from, e.was, e.wasRoll, e.wasTag = x.to, x.how, x.roll, x.tag or false
                e.wasHeld = x.held
                e.wait = nil
                break
            end
        end
    end
    if e then
        -- given to another player by hand since this award (History.lua): that
        -- stands until Gargul names somebody else
        if not (e.moved and e.moved == a.to and e.gl == a.gl) then
            e.to, e.cls = a.to, NS.ClassOf(a.to) or (e.to == a.to and e.cls) or nil
            e.moved = nil
        end
        e.how, e.roll, e.gl, e.note = "gargul", a.roll or e.roll, a.gl, a.note
        e.held = nil -- awarded: no longer waiting with the master looter
        e.os = a.os and true or nil
        e.tag = a.de and "de" or NS.TagFor(r, e)
        if db.chat then
            NS.Print(("Gargul: %s to %s%s"):format(NS.ItemLink(e), e.to, e.tag == "de" and " (disenchant)" or ""))
        end
        if learned and NS.SyncSeen then NS.SyncSeen(r, e) end
        NS.Changed()
        return
    end
    e = { item = a.item, link = a.link, q = a.link and NS.Quality(a.link) or nil, n = 1, to = a.to,
        how = "gargul", roll = a.roll, gl = a.gl, note = a.note, wait = (not a.received) or nil,
        os = a.os and true or nil }
    if a.de then e.tag = "de" end
    if where then Source(e) else e.src = "trash" end
    NS.AddEntry(r, e)
    if learned and NS.SyncSeen then NS.SyncSeen(r, e) end
end

function NS.GargulUnaward(checksum)
    for _, r in ipairs(NS.AllRuns()) do
        for i, e in ipairs(r.loot) do
            if e.gl == checksum then
                if e.from then
                    e.to, e.how, e.roll, e.tag = e.from, e.was, e.wasRoll, e.wasTag or nil
                    e.cls, e.moved = NS.ClassOf(e.to), nil
                    e.held, e.wasHeld = e.wasHeld, nil
                    e.from, e.was, e.wasRoll, e.wasTag, e.gl, e.note, e.os = nil, nil, nil, nil, nil, nil, nil
                    -- an award the other ledgers were never told of here: nor is its end
                    if not e.sy and NS.SyncSeen then NS.SyncSeen(r, e) end
                else
                    table.remove(r.loot, i)
                    NS.LootEdited()
                end
                NS.Changed()
                return
            end
        end
    end
end

---------------------------------------------------------
--  SECTION: Events
---------------------------------------------------------
-- A raid group's run ends with the group: once the player is in no party or
-- raid and not inside, the next session is a pick-up run again. The pick-up
-- roles belonged to that group of people too.
local wasGrouped
local function Grouped()
    return ((IsInRaid and IsInRaid()) or (IsInGroup and IsInGroup())) and true or false
end
local function CheckGrouped(atLogin)
    if Grouped() then
        wasGrouped = true
        return
    end
    if not (wasGrouped or atLogin) then return end
    if where then return end -- still inside: looked at again on the way out
    wasGrouped = false
    local pick = NS.Group(NS.PICKUP)
    pick.de, pick.bank = nil, nil
    NS.EndGroupRun("you are no longer in a group")
end
NS.CheckGrouped = CheckGrouped

local loggedIn
local handlers = {
    PLAYER_ENTERING_WORLD = function()
        CheckInstance()
        C_Timer.After(2, CheckInstance)
        if not loggedIn then
            loggedIn = true
            -- logged in outside any group: a run left on from last time is over
            C_Timer.After(8, function() CheckGrouped(true) end)
        end
    end,
    ZONE_CHANGED_NEW_AREA = function() CheckInstance() end,
    UPDATE_INSTANCE_INFO = function() ReadLock() end,
    GROUP_ROSTER_UPDATE = function()
        NS.ReadRoster()
        if where then NoteRoster() end
        if NS.PullDisenchanter then NS.PullDisenchanter() end
        CheckGrouped()
        NS.ResolveMembers()
        if NS.InviteStep then NS.InviteStep() end
        NS.Changed()
    end,
    ENCOUNTER_START = function(id, name) OnEncounterStart(id, name) end,
    ENCOUNTER_END = function(id, name, _, _, success)
        success = Plain(success)
        if success == 1 or success == true then
            OnBossDown(id, name)
        else
            enc = nil
        end
    end,
    BOSS_KILL = function(id, name) OnBossDown(id, name) end,
    UNIT_DIED = function(guid) OnDied(guid) end,
    PARTY_KILL = function(_, target) OnDied(target) end,
    LOOT_READY = function() OnLootWindow() end,
    LOOT_OPENED = function() OnLootWindow() end,
    START_LOOT_ROLL = function(rollID) OnRollStart(rollID) end,
    CHAT_MSG_LOOT = function(text) OnLootChat(text) end,
    CHAT_MSG_SYSTEM = function(text) OnSystemChat(text) end,
    LOOT_HISTORY_UPDATE_DROP = function(encounterID, lootListID) OnHistoryDrop(encounterID, lootListID) end,
}

local ev = CreateFrame("Frame")
ev:SetScript("OnEvent", function(_, event, ...)
    local fn = handlers[event]
    if not fn then return end
    -- A read the game refuses mid-fight must not throw an error at the player.
    local ok, err = pcall(fn, ...)
    if not ok then NS.captureError = event .. ": " .. tostring(err) end
end)

NS.onLoad[#NS.onLoad + 1] = function()
    db = NS.db
    for event in pairs(handlers) do
        pcall(ev.RegisterEvent, ev, event) -- an event this client doesn't have is skipped
    end
    NS.ReadRoster()
    CheckInstance()
    -- once the loot lists of the other addons are there to be read
    C_Timer.After(5, NS.RefileRecent)
end
