---------------------------------------------------------
--  LootLedger - loot decisions between the ledgers of a group
--  Author: Dranged
---------------------------------------------------------
-- Every ledger in a group writes down the same pick-ups: the "receives loot"
-- line is in everyone's chat. Who the loot master then gives an item to is
-- only in the loot master's ledger, so everybody else's shows the loot master
-- as having taken everything. This sends those decisions to the group.
--
-- Whose decisions are sent, and taken: the group's master looter, its leader
-- and a raid's assistants. Anybody else's changes stay in their own ledger.
--
-- What is sent: a drop, whenever it is no longer as it was last sent or as
-- everybody saw it: who has it, how (roll, number, what the roll was for), its
-- mark (disenchant, trash holder), main or off spec, and the boss it was put
-- under by hand. It is found by comparing after every change (Scan), so every
-- way of changing a drop is covered: the Loot master list, a drop's menu in
-- the loot history, a Gargul award made here. Deleting a drop is not sent.
--
-- Which drop it is: the sender gives a drop a key (e.sy) the first time. A
-- ledger that hears a key for the first time takes its own drop of that item
-- written down within five minutes of the sender's, and keeps the key on it.
-- The pick-up line reaches everybody at the same moment and NS.Now is the
-- server's clock, so the two times are a second or two apart. Two of one item
-- from one corpse are told apart by their keys: a key takes a drop that has
-- none yet. When two ledgers have named the same drop, the second name is
-- kept beside the first (e.sya). With no drop of that item and time at all
-- (out of range, joined later) it is written down from the message.
--
-- Catching up: a ledger asks (H) at login, on entering an instance and on
-- joining the group, and /ll sync asks by hand. The master looter answers by
-- sending every decided drop of the sessions of the last 16 hours again; with
-- no master looter the leader does. Nobody else answers: a ledger that missed
-- a message would send what it has, over what is right.
--
-- Messages (prefix LootLedgerSync, to the party or raid, tab-separated, the
-- first field the version of this format):
--   1  A  key  item  t  to  how  roll  pick  tag  flags  boss  link
--         flags: the item's quality as a digit, "o" off spec, "h" put under
--                its boss by hand, "u" held by the master looter and not
--                handed out yet (NS.IsHeld; a ledger older than 0.102 never
--                sends it and doesn't read it)
--         boss:  the encounter's number, "=Name" for a kill that has none,
--                "0" trash, empty when not known
--         link:  left out when the message would be too long with it
--   1  H                                         send me what was decided
--
-- A drop changed by a message carries who sent it (e.sby), for its tooltip.
--
-- Unverified in the game: all of it.
local ADDON, NS = ...
local Plain = NS.Plain

local PREFIX, PROTO = "LootLedgerSync", "1"
local SEND_EVERY = 0.4      -- seconds between messages
local SEND_SLOW = 1.2       -- once the game has said "too fast"
local SLOW_FOR = 30
local MAX_BYTES = 250       -- a message holds 255
local MATCH = 300           -- seconds between the sender's time for a drop and this ledger's
local RECENT = 16 * 3600    -- the sessions that are compared and sent again
local ASK_EVERY = 30        -- seconds between two asks that weren't made by hand
local RESEND_EVERY = 60     -- seconds between two answers
local HOWS = { loot = true, ml = true, need = true, greed = true, dis = true, roll = true, gargul = true }
local TAGS = { de = true, bank = true }
local KEY_CHARS = "0123456789abcdefghijklmnopqrstuvwxyz"

local floor = math.floor

local seen = setmetatable({}, { __mode = "k" }) -- drop -> how it was last sent, or seen by everybody
local primed = false        -- the drops there are have been looked at once
local out, pumping, slowUntil = {}, false, 0
local lastAsk, lastResend, resend = -1e9, -1e9, nil
local wasGrouped

local function Clock() return GetTime and GetTime() or 0 end
local function After(secs, fn)
    if C_Timer and C_Timer.After then C_Timer.After(secs, fn) else fn() end
end
local function InRaid() return (IsInRaid and IsInRaid()) and true or false end
local function Grouped() return (InRaid() or (IsInGroup and IsInGroup())) and true or false end
local function On() return NS.db ~= nil and NS.db.sync ~= false end

local function Lockdown()
    local fn = C_ChatInfo and C_ChatInfo.InChatMessagingLockdown
    if type(fn) ~= "function" then return false end
    local ok, on = pcall(fn)
    return ok and Plain(on) == true
end

local function Flag(fn, unit)
    if type(fn) ~= "function" then return false end
    local ok, v = pcall(fn, unit)
    return (ok and Plain(v)) and true or false
end

---------------------------------------------------------
--  SECTION: Who decides
---------------------------------------------------------
local function UnitOf(name)
    if not name then return nil end
    if NS.UnitFull("player") == name then return "player" end
    local kind, n = "party", 4
    if InRaid() then kind, n = "raid", 40 end
    for i = 1, n do
        if NS.UnitFull(kind .. i) == name then return kind .. i end
    end
    return nil
end

-- The master looter's unit, when the group has one and the game says who.
local function MasterUnit()
    local fn = GetLootMethod or (C_PartyInfo and C_PartyInfo.GetLootMethod)
    if type(fn) ~= "function" then return nil end
    local ok, method, partyMaster, raidMaster = pcall(fn)
    if not ok then return nil end
    method, partyMaster, raidMaster = Plain(method), Plain(partyMaster), Plain(raidMaster)
    if not (method == "master" or method == 2) then return nil end
    if partyMaster == 0 then return "player" end
    if InRaid() then
        if type(raidMaster) == "number" and raidMaster > 0 then return "raid" .. raidMaster end
    elseif type(partyMaster) == "number" and partyMaster > 0 then
        return "party" .. partyMaster
    end
    return nil
end

local function SameUnit(a, b)
    if a == b then return true end
    if type(UnitIsUnit) ~= "function" then return false end
    local ok, same = pcall(UnitIsUnit, a, b)
    return (ok and Plain(same)) and true or false
end

-- Whether that player's decisions are the group's: the master looter, the
-- leader, a raid's assistant.
local function Decides(unit)
    if not unit then return false end
    if Flag(UnitIsGroupLeader, unit) then return true end
    if InRaid() and Flag(UnitIsGroupAssistant, unit) then return true end
    local master = MasterUnit()
    return master ~= nil and SameUnit(master, unit)
end

-- The master looter's name, for Capture.lua: what they take is held.
function NS.MasterLooterName()
    local unit = MasterUnit()
    return unit and NS.UnitFull(unit) or nil
end

-- Whether this ledger is the one that answers an ask.
local function Answers()
    local master = MasterUnit()
    if master then return SameUnit(master, "player") end
    return Flag(UnitIsGroupLeader, "player")
end

---------------------------------------------------------
--  SECTION: A drop as it is sent
---------------------------------------------------------
-- Text as it may be sent and shown: no escape codes, nothing unprintable.
local function Clean(s, max)
    if type(s) ~= "string" then return nil end
    s = s:gsub("[%c|]", " ")
    s = s:gsub("^%s+", "")
    s = s:gsub("%s+$", "")
    if max and #s > max then s = s:sub(1, max) end
    return s ~= "" and s or nil
end

-- An item link and nothing else, for that item.
local function GoodLink(link, item)
    if type(link) ~= "string" or #link > 200 then return nil end
    local body = link:match("^|c%x%x%x%x%x%x%x%x(|Hitem:[%d:%-]+|h%[[^|%]]+%]|h)|r$")
        or link:match("^|cnIQ%d:(|Hitem:[%d:%-]+|h%[[^|%]]+%]|h)|r$")
    if not body or NS.ItemID(link) ~= item then return nil end
    return link
end

local function NewKey()
    local s = ""
    for _ = 1, 6 do
        local n = math.random(1, #KEY_CHARS)
        s = s .. KEY_CHARS:sub(n, n)
    end
    return s
end

-- Where a drop is filed, in words every ledger of the raid has: its
-- encounter's number, or the kill's name.
local function BossKey(run, e)
    if e.src ~= "boss" then return "0" end
    local b = run.bosses and run.bosses[e.boss or 0]
    if not b or b.inst then return "" end
    if type(b.id) == "number" and b.id > 0 then return ("%d"):format(floor(b.id)) end
    local name = Clean(b.name, 40)
    return name and ("=" .. name) or ""
end

-- What of a drop is compared and sent.
local function Snap(run, e, s)
    s = s or {}
    s.to, s.how, s.roll, s.pick, s.tag = e.to, e.how or "loot", e.roll, e.pick, e.tag or nil
    s.off = NS.IsOffSpec(e)
    s.held = NS.IsHeld(e)
    s.at = e.hand and BossKey(run, e) or nil
    return s
end

local function Same(run, e, s)
    return s.to == e.to and s.how == (e.how or "loot") and s.roll == e.roll and s.pick == e.pick and s.tag == (e.tag or nil)
        and s.off == NS.IsOffSpec(e) and (s.held or false) == NS.IsHeld(e) and s.at == (e.hand and BossKey(run, e) or nil)
end

-- From Capture.lua, for a drop written down from what is in everybody's chat
-- (a pick-up, a roll of the game's) or from what another player decided (a
-- Gargul award of somebody else's): there is nothing to tell the group.
-- mode "fresh": a drop just written down. Its mark is this player's own
-- (their group's disenchanter or trash holder), which the others don't have,
-- so it counts as not sent yet. Only for the ledger that answers for the
-- group: an assistant with a trash holder of their own would otherwise send
-- theirs over what the master looter decides. "update": a drop in the log got
-- its roll.
function NS.SyncSeen(run, e, mode)
    if not (run and e) then return end
    local old = seen[e]
    local tag = old and old.tag or nil
    local s = Snap(run, e, old)
    if mode == "fresh" then
        if Answers() then s.tag = nil end
    elseif mode == "update" and old then
        s.tag = tag
    end
    seen[e] = s
end

-- Drops were put in or changed in bulk (a session merged in or taken out
-- again, Share.lua): how they are now is where the comparing starts from.
function NS.SyncReset() primed = false end

---------------------------------------------------------
--  SECTION: Sending
---------------------------------------------------------
-- "ok", "slow" (the game's own limit on addon messages) or "fail".
local function Result(ok, ...)
    if not ok then return "fail" end
    local n = select("#", ...)
    local v = n > 0 and select(n, ...) or true
    if v == nil or v == true or v == 0 then return "ok" end
    local throttle = Enum and Enum.SendAddonMessageResult and Enum.SendAddonMessageResult.AddonMessageThrottle or 3
    return v == throttle and "slow" or "fail"
end

local function RawSend(text)
    local fn = (C_ChatInfo and C_ChatInfo.SendAddonMessage) or SendAddonMessage
    if type(fn) ~= "function" then return "fail" end
    return Result(pcall(fn, PREFIX, text, InRaid() and "RAID" or "PARTY"))
end

local function Pump()
    pumping = false
    local m = out[1]
    if not m then return end
    if not Grouped() then
        -- nobody to tell any more
        for i = #out, 1, -1 do out[i] = nil end
        return
    end
    local wait = SEND_EVERY
    if Lockdown() then
        -- a boss fight: the game sends nothing for addons until it is over
        wait = 2
        m.held = (m.held or 0) + wait
        if m.held > 900 then table.remove(out, 1) end
    else
        local res = RawSend(m.text)
        if res == "ok" then
            table.remove(out, 1)
        elseif res == "slow" then
            slowUntil = NS.Now() + SLOW_FOR
        else
            m.tries = (m.tries or 0) + 1
            if m.tries >= 3 then table.remove(out, 1) end
            wait = SEND_SLOW
        end
        if NS.Now() < slowUntil then wait = SEND_SLOW end
    end
    if out[1] then
        pumping = true
        After(wait, Pump)
    end
end

-- One message waits for a drop at a time: a later one takes its place.
local function Queue(key, text)
    local at = #out + 1
    for i, m in ipairs(out) do
        if m.key == key then at = i break end
    end
    out[at] = { key = key, text = text }
    if not pumping then
        pumping = true
        After(0, Pump)
    end
end

local function Send(run, e)
    local to = Clean(e.to, 60)
    if type(e.item) ~= "number" or not to then return false end
    e.sy = e.sy or NewKey()
    local how = HOWS[e.how or "loot"] and (e.how or "loot") or "loot"
    local roll = tonumber(e.roll)
    local q = math.max(0, math.min(9, floor(tonumber(e.q) or 1)))
    local text = table.concat({ PROTO, "A", e.sy, ("%d"):format(floor(e.item)), ("%d"):format(floor(tonumber(e.t) or 0)), to, how,
        roll and ("%d"):format(floor(roll)) or "", Clean(e.pick, 24) or "", (e.tag and TAGS[e.tag]) and e.tag or "",
        q .. (NS.IsOffSpec(e) and "o" or "") .. (e.hand and "h" or "") .. (NS.IsHeld(e) and "u" or ""), BossKey(run, e) }, "\t")
    local link = GoodLink(e.link, e.item)
    if link and #text + 1 + #link <= MAX_BYTES then text = text .. "\t" .. link end
    Queue(e.sy, text)
    return true
end

-- The sessions that are compared, sent again and looked in for a drop: the one
-- being recorded and those of the last 16 hours. Not an imported one: that is
-- another player's record.
local function Runs()
    local list, now, cur = {}, NS.Now(), NS.CurrentRun and NS.CurrentRun() or nil
    for _, r in ipairs(NS.AllRuns()) do
        if not r.test and not r.from and (r == cur or now - (r.last or r.start or 0) < RECENT) then list[#list + 1] = r end
    end
    return list
end

-- After every change: what this player decided since the last look goes out.
-- The first look after becoming one of those who decide sends nothing: how the
-- drops are then is where the comparing starts from.
local function Scan()
    if not (On() and Grouped() and Decides("player")) then
        primed = false
        return
    end
    local first = not primed
    primed = true
    for _, run in ipairs(Runs()) do
        for _, e in ipairs(run.loot) do
            local s = seen[e]
            if first then
                seen[e] = Snap(run, e, s)
            elseif not s then
                -- written down here from something the others didn't see
                seen[e] = Snap(run, e)
                Send(run, e)
            elseif not Same(run, e, s) then
                Snap(run, e, s)
                Send(run, e)
            end
        end
    end
end

-- Whether a drop is one that was decided: it has been sent or heard of, or it
-- is no longer with whoever picked it up or as the game handed it out.
local function Decided(run, e)
    if e.sy or e.moved or e.pick or e.spec or e.hand then return true end
    return (e.pid or e.gl) and e.to ~= run.char or false
end

-- Everything decided, again. Returns how many drops that is.
local function Resend()
    if not (On() and Grouped() and Decides("player")) then return 0 end
    local n = 0
    for _, run in ipairs(Runs()) do
        for _, e in ipairs(run.loot) do
            if Decided(run, e) and Send(run, e) then
                seen[e] = Snap(run, e, seen[e])
                n = n + 1
            end
        end
    end
    lastResend = Clock()
    return n
end

local function Ask(byHand)
    if not (On() and Grouped()) then return false end
    local clock = Clock()
    if not byHand and clock - lastAsk < ASK_EVERY then return false end
    lastAsk = clock
    Queue("H", PROTO .. "\tH")
    return true
end

-- /ll sync
function NS.SyncNow()
    if not On() then
        NS.Print("syncing with the group's other LootLedgers is off (Settings).")
        return false
    end
    if not Grouped() then
        NS.Print("you aren't in a group.")
        return false
    end
    if Answers() then
        local n = Resend()
        NS.Print(n > 0 and ("sending %d loot decision%s to the group's LootLedgers."):format(n, n == 1 and "" or "s")
            or "no loot decisions to send yet.")
    else
        Ask(true)
        NS.Print("asked the loot master's LootLedger for the loot decisions.")
    end
    return true
end

---------------------------------------------------------
--  SECTION: Taking what another ledger decided
---------------------------------------------------------
-- The drop a message is about: the one that has its key; or this ledger's drop
-- of that item nearest in time that no key has been put on yet. Failing that,
-- a drop of that item and time that has another key: two ledgers named the
-- same drop. The one with that player on it, or the nearest in time, and the
-- second key is kept on it.
local function Find(key, item, t, to)
    local best, bestRun, gap
    local other, otherRun, otherGap, otherSame
    for _, run in ipairs(Runs()) do
        for _, e in ipairs(run.loot) do
            if e.item == item then
                if e.sy == key or e.sya == key then return run, e end
                local d = math.abs((e.t or 0) - t)
                if d <= MATCH then
                    if not e.sy then
                        if not gap or d < gap then best, bestRun, gap = e, run, d end
                    else
                        local same = e.to == to
                        if not other or (same and not otherSame) or (same == otherSame and d < otherGap) then
                            other, otherRun, otherGap, otherSame = e, run, d, same
                        end
                    end
                end
            end
        end
    end
    if best then return bestRun, best end
    if other then
        other.sya = key
        return otherRun, other
    end
    return nil
end

-- Files a drop where the sender has it. False when this session has no such kill.
local function PlaceAt(run, e, at)
    if at == "0" then
        e.src, e.boss, e.guess, e.db = "trash", nil, nil, nil
        return true
    end
    local id, name = tonumber(at), at:match("^=(.+)$")
    if not (id or name) then return false end
    for i, b in ipairs(run.bosses or {}) do
        if not b.inst and ((id and b.id == id) or (name and b.name == name)) then
            e.src, e.boss, e.inst, e.guess, e.db = "boss", i, nil, nil, nil
            return true
        end
    end
    return false
end

-- The session a drop this ledger never wrote down goes in: the one being
-- recorded, or the group's recent one, when the drop is of its time.
local function RunFor(t)
    local run = NS.RecentRun and NS.RecentRun() or nil
    if not run or run.test or run.from or run.closed then return nil end
    if t < (run.start or 0) - 600 or t > NS.Now() + 600 then return nil end
    return run
end

local function ClassFor(run, name)
    return NS.ClassOf(name) or (run.roster or {})[name] or nil
end

-- The rolls of the loot master's roll for that item, as this ledger read them
-- in chat (Rolls.lua keeps the last one of each item).
local function HeardRolls(item)
    local h = NS.heardRolls and NS.heardRolls[item]
    if not (h and NS.Now() - (h.t or 0) < 3600 and type(h.rolls) == "table" and #h.rolls > 0) then return nil end
    local list = {}
    for i, r in ipairs(h.rolls) do list[i] = { name = r.name, pick = r.pick, n = r.n } end
    return list
end

-- The chat line for a drop another ledger changed. A handful at once (a
-- ledger catching up on a whole evening) become one line.
local told = {}
local function Tell(from, line)
    told[#told + 1] = { from = from, line = line }
    if #told > 1 then return end
    After(2, function()
        local list = told
        told = {}
        if not (NS.db and NS.db.chat) then return end
        if #list <= 3 then
            for _, x in ipairs(list) do NS.Print(x.line) end
            return
        end
        local one = true
        for _, x in ipairs(list) do
            if x.from ~= list[1].from then one = false end
        end
        NS.Print(("%d loot decisions synced from %s."):format(#list, one and (list[1].from .. "'s ledger") or "the group's ledgers"))
    end)
end

local function Apply(from, f)
    local key, item, t = f[3], tonumber(f[4]), tonumber(f[5])
    if not (type(key) == "string" and key:match("^%w+$") and #key <= 12 and item and t and item > 0 and t > 0) then return end
    item, t = floor(item), floor(t)
    local to, how = Clean(f[6], 60), f[7]
    if not (to and HOWS[how]) then return end
    local roll = tonumber(f[8])
    roll = (roll and roll >= 0 and roll <= 1e6) and floor(roll) or nil
    local pick = Clean(f[9], 24)
    local tag = TAGS[f[10] or ""] and f[10] or nil
    local flags = f[11] or ""
    local q = tonumber(flags:match("^(%d)"))
    local off, hand = flags:find("o", 1, true) ~= nil, flags:find("h", 1, true) ~= nil
    local held = flags:find("u", 1, true) ~= nil
    local at = f[12] or ""
    local link = GoodLink(f[13], item)

    local run, e = Find(key, item, t, to)
    local made = false
    if not e then
        run = RunFor(t)
        if not run then return end
        -- a drop this ledger never saw picked up
        e = { item = item, link = link, q = link and NS.Quality(link) or q, n = 1, t = t, to = to, cls = ClassFor(run, to),
            how = how, roll = roll, pick = pick, tag = tag or false, sy = key, sby = from, held = held or nil }
        if not (at ~= "" and PlaceAt(run, e, at)) then NS.SyncSource(run, e) end
        e.hand = (hand and e.src ~= nil) and true or nil
        if how == "roll" then e.rolls = HeardRolls(item) end
        -- its chat line is the one below
        local chat = NS.db.chat
        NS.db.chat = false
        NS.AddEntry(run, e)
        NS.db.chat = chat
        if e.tag == false then e.tag = nil end
        -- in among the others by its time: what reads the newest drops stops at an old one
        local n = #run.loot
        if n > 1 and (run.loot[n - 1].t or 0) > t then
            table.remove(run.loot, n)
            local place = 1
            for i = n - 1, 1, -1 do
                if (run.loot[i].t or 0) <= t then place = i + 1 break end
            end
            table.insert(run.loot, place, e)
            NS.LootEdited()
        end
        made = true
    end
    local changed = made
    if not made then
        if e.to ~= to then
            e.to, e.cls, e.moved = to, ClassFor(run, to), nil
            -- one this player has on the list to hand out
            if NS.RollMoved then NS.RollMoved(e, to) end
            changed = true
        end
        if (e.how or "loot") ~= how or e.roll ~= roll or e.pick ~= pick then
            e.how, e.roll, e.pick = how, roll, pick
            e.rolls, e.passed = how == "roll" and HeardRolls(item) or nil, nil
            changed = true
        end
        if (e.tag or nil) ~= tag then
            e.tag = tag
            changed = true
        end
        -- handed out, or back with the master looter to be
        if (e.held == true) ~= held then
            e.held = held or nil
            changed = true
        end
        if hand and at ~= "" and at ~= BossKey(run, e) and PlaceAt(run, e, at) then
            e.hand = true
            changed = true
        end
        if link and not (type(e.link) == "string" and e.link:find("|H", 1, true)) then e.link, e.q = link, e.q or NS.Quality(link) end
    end
    if NS.IsOffSpec(e) ~= off then
        NS.SetOffSpec(e, off)
        changed = true
    end
    e.sy = e.sy or key
    -- as the sender has it: nothing here for this ledger to send
    seen[e] = Snap(run, e, seen[e])
    if not changed then return end
    e.sby = from
    if NS.db.chat and NS.Shown(e) then
        Tell(from, ("%s's ledger: %s to %s (%s%s)"):format(from, NS.ItemLink(e), e.to or "?", NS.HowText(e),
            e.tag and (", " .. NS.TAG[e.tag]:lower()) or ""))
    end
    NS.Changed()
end

-- Somebody asked for what was decided. Several asks within a moment (a raid
-- zoning in) get one answer, and no two answers come within a minute.
local function Asked()
    if resend or not (On() and Answers()) then return end
    local token = {}
    resend = token
    After(math.max(2, lastResend + RESEND_EVERY - Clock()), function()
        if resend ~= token then return end
        resend = nil
        if Answers() then Resend() end
    end)
end

local function OnAddon(prefix, text, _, sender)
    prefix, text, sender = Plain(prefix), Plain(text), Plain(sender)
    if prefix ~= PREFIX or type(text) ~= "string" or type(sender) ~= "string" or not On() then return end
    local f = {}
    for part in (text .. "\t"):gmatch("(.-)\t") do f[#f + 1] = part end
    if f[1] ~= PROTO then return end
    local from = NS.Resolve(sender)
    if not from or from == NS.Me() then return end
    if f[2] == "H" then
        Asked()
    elseif f[2] == "A" then
        -- only from those whose decisions are the group's
        if Decides(UnitOf(from)) then Apply(from, f) end
    end
end

-- For the tests.
function NS.SyncState() return out, seen, primed end

---------------------------------------------------------
--  SECTION: Events
---------------------------------------------------------
NS.OnChange(Scan)

local handlers = {
    CHAT_MSG_ADDON = function(...) OnAddon(...) end,
    -- login, a reload, the way into an instance
    PLAYER_ENTERING_WORLD = function()
        -- the first look, before anything is decided: a decision made ahead of
        -- it would count as where the comparing starts from, and not be sent
        After(2, Scan)
        After(8, function() Ask() end)
    end,
    -- made the master looter: the same
    PARTY_LOOT_METHOD_CHANGED = function() Scan() end,
    GROUP_ROSTER_UPDATE = function()
        local now = Grouped()
        if now and wasGrouped == false then After(5, function() Ask() end) end
        wasGrouped = now
    end,
}

local ev = CreateFrame("Frame")
ev:SetScript("OnEvent", function(_, event, ...)
    local fn = handlers[event]
    if not fn then return end
    local ok, err = pcall(fn, ...)
    if not ok then NS.syncError = event .. ": " .. tostring(err) end
end)

NS.onLoad[#NS.onLoad + 1] = function()
    for event in pairs(handlers) do pcall(ev.RegisterEvent, ev, event) end
    local reg = (C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix) or RegisterAddonMessagePrefix
    if type(reg) == "function" then pcall(reg, PREFIX) end
    wasGrouped = Grouped()
end
