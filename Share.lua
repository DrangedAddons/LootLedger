---------------------------------------------------------
--  LootLedger - sending a session to another LootLedger user
--  Author: Dranged
---------------------------------------------------------
-- A session is linked in chat as plain text, "[LootLedger: <name> - <key>]",
-- which is all a chat line can carry. Whoever has LootLedger sees it as a link.
-- A click asks the player who wrote it for the session in a whisper between the
-- two addons; it comes back in pieces, is read with every value checked, and is
-- shown in a window to look over. Import puts it in the loot history.
--
-- A session can only be asked for by its key (run.share), and it has one only
-- once its owner has linked it.
--
-- A phase is linked the same way. Its key (on the phase, or on the group for
-- all phases) is answered with the list of its sessions, each with its own
-- key; the ones the other player ticks are then asked for one after another.
--
-- Messages (prefix LootLedgerShare, whispered, tab-separated, first field the
-- version):
--   1 Q key            send me that session, or that phase's list
--   1 N key            I don't have it (any more)
--   1 D key i n data   piece i of n
--
-- An imported session is a run like any other, with
--   from = { who, key, t, tag, lock }   who sent it, their key for it, when it
--                                 was imported, the group it was tagged with
--                                 there, the raid's lockout number
-- and it is closed: nothing is recorded into it. A raid this player has a
-- session of already can be merged into that session instead (NS.MergeRun).
local ADDON, NS = ...
local UI = NS.UI
local Plain = NS.Plain
local issecret = issecretvalue or function() return false end

local PREFIX = "LootLedgerShare"
local PROTO = "1"
local FORMAT = 2            -- how a session is written out; a reader refuses a later one
                            -- (2: the lockout number, to tell the same raid by)
local CHUNK = 220           -- bytes of a session in one message (a message holds 255)
local SEND_EVERY = 0.35     -- seconds between messages
local SEND_SLOW = 1.2       -- once the game has said "too fast"
local SLOW_FOR = 30
local ASK_WAIT = 20         -- seconds without a piece before giving up
local MAX_PARTS = 600
local MAX_JOBS = 8          -- sessions being sent at once
local GRID_W, GRID_ROWS = 900, 12
local LINK_HEX = "66ccff"

local floor = math.floor

local function After(secs, fn)
    if C_Timer and C_Timer.After then C_Timer.After(secs, fn) else fn() end
end

local function Lockdown()
    local fn = C_ChatInfo and C_ChatInfo.InChatMessagingLockdown
    if type(fn) ~= "function" then return false end
    local ok, on = pcall(fn)
    return ok and Plain(on) == true
end

---------------------------------------------------------
--  SECTION: A session as text
---------------------------------------------------------
-- One long line of fields with a tab between them. A record is a number saying
-- which of its fields follow (a bit each, in the order below) and then those
-- fields; a list is its length and then its records. Players and items are
-- written once, in tables ahead of the drops, and named by their place there;
-- so is text that many drops have the same of (how it was won, the loot list
-- it was found in).
--
-- Field kinds:
--   n  whole number          s  text (third value: longest allowed)
--   b  true when present     f  false when present
--   p  a player              i  an item
--   t  text from the table   L  a list of records     P  a list of players
local RUN = {
    { "inst", "s", 80 }, { "map", "n" }, { "kind", "s", 12 }, { "start", "n" }, { "last", "n" },
    { "char", "s", 60 }, { "note", "s", 60 }, { "tag", "s", 60 }, { "test", "b" }, { "lock", "n" },
}
local ALSO = { { "inst", "s", 80 }, { "map", "n" } }
local NAME = { { "name", "s", 60 }, { "cls", "s", 20 }, { "r", "b" } }
local ITEM = { { "id", "n" }, { "q", "n" }, { "name", "s", 100 }, { "x", "s", 160 } }
local TEXT = { { "s", "s", 80 } }
local BOSS = {
    { "name", "s", 80 }, { "id", "n" }, { "t", "n" }, { "inst", "s", 80 }, { "map", "n" },
    { "lone", "b" }, { "npc", "n" }, { "rare", "b" },
}
local ROLL = { { "name", "p" }, { "n", "n" }, { "pick", "t" } }
local ENTRY = {
    { "t", "n" }, { "item", "i" }, { "to", "p" }, { "how", "t" }, { "boss", "n" }, { "n", "n" },
    { "roll", "n" }, { "pick", "t" }, { "tag", "s", 8 }, { "spec", "s", 4 }, { "gear", "f" },
    { "recipe", "b" }, { "guess", "b" }, { "db", "t" }, { "mob", "t" }, { "src", "s", 8 },
    { "moved", "p" }, { "os", "b" }, { "hand", "b" }, { "wait", "b" }, { "inst", "t" },
    { "note", "s", 80 }, { "rolls", "L", ROLL }, { "passed", "P" },
    -- since 0.102: a reader older than that refuses a session that has one
    { "held", "b" },
}
local LIMIT = { also = 20, names = 600, items = 5000, texts = 2000, bosses = 300, loot = 6000, list = 120, sessions = 400 }
-- A phase: what it is, and its sessions by their keys
local PHASE = { { "group", "s", 60 }, { "phase", "s", 60 }, { "from", "n" }, { "to", "n" } }
local PSESSION = {
    { "key", "s", 12 }, { "name", "s", 160 }, { "start", "n" }, { "kind", "s", 12 }, { "drops", "n" }, { "kills", "n" },
    { "lock", "n" }, { "map", "n" }, { "last", "n" }, { "inst", "s", 80 },
}

-- Text as it may be sent and shown: no escape codes, nothing unprintable.
local function Clean(s, max)
    if type(s) ~= "string" then return nil end
    s = s:gsub("[%c|]", " ")
    s = s:gsub("^%s+", "")
    s = s:gsub("%s+$", "")
    if max and #s > max then s = s:sub(1, max) end
    return s ~= "" and s or nil
end

local function Whole(v)
    if type(v) ~= "number" or v ~= v or v > 1e12 or v < -1e12 then return nil end
    return floor(v + 0.5)
end

-- Writing
local function NameIndex(w, name)
    name = Clean(name, 60)
    if not name then return nil end
    local i = w.nameAt[name]
    if not i then
        i = #w.names + 1
        w.names[i] = { name = name }
        w.nameAt[name] = i
    end
    return i
end

local function TextIndex(w, text)
    text = Clean(text, 80)
    if not text then return nil end
    local i = w.textAt[text]
    if not i then
        i = #w.texts + 1
        w.texts[i] = { s = text }
        w.textAt[text] = i
    end
    return i
end

-- What of an item link says which item it is: everything after its number
-- (enchant, gems, suffix, and the bonus numbers a "of the Monkey" item has its
-- stats in), without the level and spec of whoever looted it (the 8th and 9th).
local function LinkExtra(link)
    local str = type(link) == "string" and link:match("|Hitem:%d+:([%d:%-]*)") or nil
    if not str then return nil end
    local f, n = {}, 0
    for part in (str .. ":"):gmatch("([^:]*):") do
        n = n + 1
        f[n] = (n == 8 or n == 9) and "" or part
    end
    local x = table.concat(f, ":"):gsub(":+$", "")
    return (x ~= "" and #x <= 160) and x or nil
end

local function ItemIndex(w, e)
    local id = Whole(e.item)
    if not id then return nil end
    local x = LinkExtra(e.link)
    local key = id .. ":" .. (x or "")
    local i = w.itemAt[key]
    if not i then
        local name = type(e.link) == "string" and e.link:match("|h%[(.-)%]|h") or nil
        i = #w.items + 1
        w.items[i] = { id = id, q = e.q or NS.Quality(e.link), name = name, x = x }
        w.itemAt[key] = i
    end
    return i
end

local PutRecord
local function PutValue(w, out, f, v)
    local kind = f[2]
    if kind == "b" then
        return v == true
    elseif kind == "f" then
        return v == false
    elseif kind == "n" or kind == "i" then
        v = Whole(v)
        if not v then return false end
        out[#out + 1] = ("%d"):format(v)
    elseif kind == "s" then
        v = Clean(v, f[3])
        if not v then return false end
        out[#out + 1] = v
    elseif kind == "p" or kind == "t" then
        if kind == "p" then v = NameIndex(w, v) else v = TextIndex(w, v) end
        if not v then return false end
        out[#out + 1] = ("%d"):format(v)
    elseif kind == "L" then
        if type(v) ~= "table" or #v == 0 then return false end
        local n = math.min(#v, LIMIT.list)
        out[#out + 1] = ("%d"):format(n)
        for i = 1, n do PutRecord(w, out, f[3], type(v[i]) == "table" and v[i] or {}) end
    elseif kind == "P" then
        if type(v) ~= "table" or #v == 0 then return false end
        local at = {}
        for i = 1, math.min(#v, LIMIT.list) do at[#at + 1] = NameIndex(w, v[i]) end
        if #at == 0 then return false end
        out[#out + 1] = ("%d"):format(#at)
        for _, i in ipairs(at) do out[#out + 1] = ("%d"):format(i) end
    end
    return true
end

function PutRecord(w, out, spec, rec)
    local mask, vals = 0, {}
    for i, f in ipairs(spec) do
        if PutValue(w, vals, f, rec[f[1]]) then mask = mask + 2 ^ (i - 1) end
    end
    out[#out + 1] = ("%d"):format(mask)
    for _, v in ipairs(vals) do out[#out + 1] = v end
end

local function PutList(w, out, spec, list, max)
    local n = math.min(#list, max)
    out[#out + 1] = ("%d"):format(n)
    for i = 1, n do PutRecord(w, out, spec, list[i]) end
end

-- Main spec or off spec as it counts for the sender: what a roll type means is
-- each player's own setting, so the answer is sent, not the question.
local function SpecOf(e)
    if e.spec == "ms" or e.spec == "os" then return e.spec end
    if e.pick or e.os or e.note then return NS.IsOffSpec(e) and "os" or "ms" end
    return nil
end

function NS.PackRun(run)
    local w = { names = {}, nameAt = {}, items = {}, itemAt = {}, texts = {}, textAt = {} }
    local start = Whole(run.start) or 0
    -- the drops first: they say which players and items there are
    local loot = {}
    for _, e in ipairs(run.loot or {}) do
        local item = ItemIndex(w, e)
        if item then
            local boss = Whole(e.boss)
            local src = e.src
            if (boss and src == "boss") or (not boss and src == "trash") then src = nil end
            loot[#loot + 1] = {
                t = (Whole(e.t) or start) - start, item = item, to = e.to, how = e.how, boss = boss,
                n = e.n ~= 1 and e.n or nil, roll = e.roll, pick = e.pick, tag = e.tag, spec = SpecOf(e),
                gear = e.gear, recipe = e.recipe, guess = e.guess, db = e.db, mob = e.mob, src = src,
                moved = e.moved, os = e.os, hand = e.hand, wait = e.wait, inst = e.inst, note = e.note,
                rolls = e.rolls, passed = e.passed, held = NS.IsHeld(e) or nil,
            }
            local at = NameIndex(w, e.to)
            if at and e.cls then w.names[at].cls = w.names[at].cls or e.cls end
        end
    end
    for name, cls in pairs(run.roster or {}) do
        local at = NameIndex(w, name)
        if at then
            w.names[at].r = true
            if cls then w.names[at].cls = cls end
        end
    end
    local g = run.group ~= NS.PICKUP and NS.Group(run.group) or nil
    local out = { "LLS", ("%d"):format(FORMAT) }
    PutRecord(w, out, RUN, {
        inst = run.inst, map = run.map, kind = run.kind, start = start, last = run.last, char = run.char,
        note = run.note, tag = g and g.name or nil, test = run.test and true or nil,
        lock = run.lock or (run.from and run.from.lock) or nil,
    })
    local body = {}
    PutList(w, body, BOSS, run.bosses or {}, LIMIT.bosses)
    PutList(w, body, ENTRY, loot, LIMIT.loot)
    -- the tables are complete only now, and go in front
    PutList(w, out, ALSO, run.also or {}, LIMIT.also)
    PutList(w, out, NAME, w.names, LIMIT.names)
    PutList(w, out, ITEM, w.items, LIMIT.items)
    PutList(w, out, TEXT, w.texts, LIMIT.texts)
    for _, tok in ipairs(body) do out[#out + 1] = tok end
    return table.concat(out, "\t")
end

-- Reading. Anything not as it should be stops it: Bad() is caught in UnpackRun.
local function Bad(why) error(why or "bad", 0) end

local function Next(r)
    r.i = r.i + 1
    local tok = r.tok[r.i]
    if tok == nil then Bad("short") end
    return tok
end

local function NextNumber(r)
    local v = tonumber(Next(r))
    v = v and Whole(v)
    if not v then Bad("number") end
    return v
end

local function Count(r, max)
    local n = NextNumber(r)
    if n < 0 or n > max then Bad("count") end
    return n
end

local GetRecord
local function GetValue(r, f)
    local kind = f[2]
    if kind == "b" then
        return true
    elseif kind == "f" then
        return false
    elseif kind == "n" then
        return NextNumber(r)
    elseif kind == "s" then
        return Clean(Next(r), f[3])
    elseif kind == "p" then
        local who = r.names[NextNumber(r)]
        if not who then Bad("player") end
        return who.name
    elseif kind == "i" then
        local item = r.items[NextNumber(r)]
        if not item then Bad("item") end
        return item
    elseif kind == "t" then
        local text = r.texts[NextNumber(r)]
        if not text then Bad("text") end
        return text.s
    elseif kind == "L" then
        local list = {}
        for i = 1, Count(r, LIMIT.list) do list[i] = GetRecord(r, f[3]) end
        return list
    elseif kind == "P" then
        local list = {}
        for i = 1, Count(r, LIMIT.list) do
            local who = r.names[NextNumber(r)]
            if not who then Bad("player") end
            list[i] = who.name
        end
        return list
    end
end

function GetRecord(r, spec)
    local mask = NextNumber(r)
    if mask < 0 or mask >= 2 ^ #spec then Bad("fields") end
    local rec = {}
    for i, f in ipairs(spec) do
        if floor(mask / 2 ^ (i - 1)) % 2 == 1 then rec[f[1]] = GetValue(r, f) end
    end
    return rec
end

local function GetList(r, spec, max)
    local list = {}
    for i = 1, Count(r, max) do list[i] = GetRecord(r, spec) end
    return list
end

local TAGS = { de = true, bank = true }
local SPECS = { ms = true, os = true }

-- A link built from the checked parts. What the sender's own link said is
-- never shown as it came.
local function BuildLink(item)
    if not item.name then return nil end
    local f, n = {}, 0
    for part in ((item.x or "") .. ":"):gmatch("([^:]*):") do
        n = n + 1
        f[n] = part
    end
    for i = n + 1, 7 do f[i] = "" end
    return ("|cff%s|Hitem:%d:%s|h[%s]|h|r"):format(NS.QUALITY_HEX[item.q] or "ffffff", item.id, table.concat(f, ":"), item.name)
end

local function Read(text)
    local r = { tok = {}, i = 0, names = {}, items = {}, texts = {} }
    for part in (text .. "\t"):gmatch("(.-)\t") do r.tok[#r.tok + 1] = part end
    if Next(r) ~= "LLS" then Bad("not a session") end
    local version = NextNumber(r)
    if version > FORMAT then Bad("newer") end
    local head = GetRecord(r, RUN)
    if not head.inst or not head.start or head.start <= 0 then Bad("no instance") end
    local also = GetList(r, ALSO, LIMIT.also)
    r.names = GetList(r, NAME, LIMIT.names)
    local classOf, roster = {}, {}
    for _, who in ipairs(r.names) do
        if not who.name then Bad("name") end
        local cls = who.cls and who.cls:match("^%u+$") or nil
        classOf[who.name] = cls
        if who.r then roster[who.name] = cls or false end
    end
    r.items = GetList(r, ITEM, LIMIT.items)
    for _, item in ipairs(r.items) do
        if not item.id or item.id <= 0 then Bad("item") end
        item.q = (item.q and item.q >= 0 and item.q <= 7) and item.q or 1
        if item.x and not item.x:match("^[%d:%-]+$") then item.x = nil end
        item.link = BuildLink(item)
    end
    r.texts = GetList(r, TEXT, LIMIT.texts)
    local bosses = GetList(r, BOSS, LIMIT.bosses)
    for _, b in ipairs(bosses) do
        b.name = b.name or "?"
        b.t = b.t or head.start
    end
    local loot = GetList(r, ENTRY, LIMIT.loot)
    for _, e in ipairs(loot) do
        local item = e.item
        if not item then Bad("drop") end
        e.item, e.link, e.q = item.id, item.link, item.q
        e.t = head.start + (e.t or 0)
        e.n = (e.n and e.n >= 1 and e.n <= 100000) and e.n or 1
        e.cls = e.to and classOf[e.to] or nil
        e.how = (e.how and e.how:match("^%l+$")) or "loot"
        if not (e.boss and bosses[e.boss]) then e.boss = nil end
        e.src = e.boss and (e.src == "trash" and "trash" or "boss") or "trash"
        if e.src == "trash" then e.boss = nil end
        if not TAGS[e.tag] then e.tag = nil end
        e.held = (e.held and not e.tag) and true or nil
        if not SPECS[e.spec] then e.spec = nil end
        for _, roll in ipairs(e.rolls or {}) do
            if not roll.name then Bad("roll") end
            roll.n, roll.pick = roll.n or 0, roll.pick or "roll"
        end
    end
    for i = #also, 1, -1 do
        if not also[i].inst then table.remove(also, i) end
    end
    return {
        inst = head.inst, map = head.map, kind = head.kind and head.kind:match("^%l+$") or "party", char = head.char,
        start = head.start, last = math.max(head.last or head.start, head.start), note = head.note,
        test = head.test, tag = head.tag, lock = head.lock, also = #also > 0 and also or nil,
        roster = roster, bosses = bosses, loot = loot, guids = {},
    }
end

-- The session a text holds, or nil and why not ("newer": written by a later
-- LootLedger than this one).
function NS.UnpackRun(text)
    if type(text) ~= "string" then return nil, "bad" end
    local ok, run = pcall(Read, text)
    if ok and type(run) == "table" then return run end
    return nil, run == "newer" and "newer" or "bad"
end

---------------------------------------------------------
--  SECTION: The link
---------------------------------------------------------
local function NewKey()
    local taken = {}
    for _, r in ipairs(NS.AllRuns()) do
        if r.share then taken[r.share] = true end
    end
    for _, g in ipairs(NS.Groups()) do
        if g.share then taken[g.share] = true end
        for _, p in ipairs(g.phases or {}) do
            if p.share then taken[p.share] = true end
        end
    end
    local key
    repeat
        key = ""
        for _ = 1, 8 do
            local n = math.random(1, 36)
            key = key .. ("abcdefghijklmnopqrstuvwxyz0123456789"):sub(n, n)
        end
    until not taken[key]
    return key
end

local function RunTitle(run)
    local title = ("%s, %s"):format(NS.RunName(run), date("%d %b %H:%M", run.start))
    return (title:gsub("[%[%]|%c]", " "))
end

-- What goes in the chat line. A session has its key from the first time it is
-- linked; from then on it is handed to whoever asks with that key.
function NS.RunLinkText(run)
    if not run or run.draft then return nil end
    run.share = run.share or NewKey()
    return ("[LootLedger: %s - %s]"):format(RunTitle(run), run.share)
end

local function ActiveChat()
    local fn = ChatEdit_GetActiveWindow or (ChatFrameUtil and ChatFrameUtil.GetActiveWindow)
    if type(fn) ~= "function" then return nil end
    local ok, box = pcall(fn)
    return ok and box or nil
end

-- A group's sessions in one phase (index nil: in all of them), oldest first.
function NS.PhaseSessions(g, index)
    local out = {}
    for _, r in ipairs(NS.PhaseRuns(g, index)) do
        if not r.test and not r.draft then out[#out + 1] = r end
    end
    return out
end

local function PhaseName(g, index)
    local p = index and NS.Phases(g)[index]
    return p and p.name or "all phases"
end

-- A phase as text: the list of its sessions. Each gets its key here, so that
-- it can be asked for.
function NS.PackPhase(g, index)
    local phases = NS.Phases(g)
    local w = { names = {}, nameAt = {}, items = {}, itemAt = {}, texts = {}, textAt = {} }
    local out = { "LLP", ("%d"):format(FORMAT) }
    PutRecord(w, out, PHASE, { group = g.name, phase = PhaseName(g, index),
        from = index and phases[index] and phases[index].t or nil, to = index and phases[index + 1] and phases[index + 1].t or nil })
    local list = {}
    for _, r in ipairs(NS.PhaseSessions(g, index)) do
        r.share = r.share or NewKey()
        list[#list + 1] = { key = r.share, name = NS.RunName(r), start = r.start, kind = r.kind, drops = #r.loot, kills = #r.bosses,
            lock = r.lock or (r.from and r.from.lock) or nil, map = r.map, last = r.last, inst = r.inst }
    end
    PutList(w, out, PSESSION, list, LIMIT.sessions)
    return table.concat(out, "\t")
end

local function ReadPhase(text)
    local r = { tok = {}, i = 0, names = {}, items = {}, texts = {} }
    for part in (text .. "\t"):gmatch("(.-)\t") do r.tok[#r.tok + 1] = part end
    if Next(r) ~= "LLP" then Bad("not a phase") end
    if NextNumber(r) > FORMAT then Bad("newer") end
    local head = GetRecord(r, PHASE)
    local runs = GetList(r, PSESSION, LIMIT.sessions)
    for _, x in ipairs(runs) do
        if not (x.key and x.key:match("^%w+$") and x.start and x.start > 0) then Bad("session") end
        x.name, x.kind = x.name or "?", x.kind == "raid" and "raid" or "party"
        x.drops, x.kills = x.drops or 0, x.kills or 0
    end
    return { group = head.group or "?", phase = head.phase or "?", from = head.from, to = head.to, runs = runs }
end

-- The phase a text holds, or nil and why not.
function NS.UnpackPhase(text)
    if type(text) ~= "string" then return nil, "bad" end
    local ok, phase = pcall(ReadPhase, text)
    if ok and type(phase) == "table" then return phase end
    return nil, phase == "newer" and "newer" or "bad"
end

-- What goes in the chat line for a phase; nil when it has no session.
function NS.PhaseLinkText(g, index)
    local n = #NS.PhaseSessions(g, index)
    if n == 0 then return nil end
    local holder = index and NS.Phases(g)[index] or g
    holder.share = holder.share or NewKey()
    local title = ("%s, %s, %d session%s"):format(g.name, PhaseName(g, index), n, n == 1 and "" or "s")
    return ("[LootLedger: %s - %s]"):format((title:gsub("[%[%]|%c]", " ")), holder.share)
end

local InsertText

-- Puts a session's link in the chat line being typed. onlyOpen: only when one
-- is being typed (a shift-click); otherwise a chat line is opened for it.
-- True when it went in.
function NS.LinkRun(run, onlyOpen)
    if not run or run.draft then return false end
    if onlyOpen and not ActiveChat() then return false end
    return InsertText(NS.RunLinkText(run), onlyOpen)
end

-- The same for a group's phase (index nil: all its phases).
function NS.LinkPhase(g, index, onlyOpen)
    if not g or g.pickup then return false end
    if onlyOpen and not ActiveChat() then return false end
    local text = NS.PhaseLinkText(g, index)
    if not text then
        NS.Print(("%s has no sessions in %s to link."):format(g.name, PhaseName(g, index)))
        return false
    end
    return InsertText(text, onlyOpen)
end

function InsertText(text, onlyOpen)
    local insert = ChatEdit_InsertLink or (ChatFrameUtil and ChatFrameUtil.InsertLink)
    if type(insert) == "function" then
        local ok, done = pcall(insert, text)
        if ok and done then return true end
    end
    if onlyOpen then return false end
    local open = ChatFrame_OpenChat or (ChatFrameUtil and ChatFrameUtil.OpenChat)
    if type(open) ~= "function" then return false end
    return (pcall(open, text))
end

-- In a chat line the text becomes a link for whoever has LootLedger. The link
-- carries who wrote the line: that is who is asked for the session.
local FILTERED = {
    "CHAT_MSG_SAY", "CHAT_MSG_YELL", "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER", "CHAT_MSG_RAID",
    "CHAT_MSG_RAID_LEADER", "CHAT_MSG_RAID_WARNING", "CHAT_MSG_INSTANCE_CHAT", "CHAT_MSG_INSTANCE_CHAT_LEADER",
    "CHAT_MSG_GUILD", "CHAT_MSG_OFFICER", "CHAT_MSG_WHISPER", "CHAT_MSG_WHISPER_INFORM", "CHAT_MSG_CHANNEL",
}

function NS.ShareFilter(_, event, msg, author, ...)
    if issecret(msg) or issecret(author) or type(msg) ~= "string" or type(author) ~= "string" then return false end
    if not msg:find("[LootLedger: ", 1, true) then return false end
    -- a whisper I sent names the player it went to; the line is mine
    local who = event == "CHAT_MSG_WHISPER_INFORM" and "." or author:gsub("[%s:|]", "_")
    local changed = false
    local out = msg:gsub("%[LootLedger: ([^%]|]-) %- (%w+)%]", function(title, key)
        changed = true
        return ("|Haddon:%s:share:%s:%s|h|cff%s[LootLedger: %s]|r|h"):format(ADDON, who, key, LINK_HEX, title)
    end)
    if not changed then return false end
    return false, out, author, ...
end

local function OnLink(link, text)
    if type(link) ~= "string" or issecret(link) then return end
    local who, key = link:match("^addon:" .. ADDON .. ":share:([^:]+):(%w+)")
    if not who then return end
    if who == "." then
        who = NS.Me()
    else
        who = who:gsub("_", " ")
    end
    local title = (type(text) == "string" and not issecret(text)) and text:match("%[LootLedger: (.-)%]") or nil
    NS.ShareAsk(who, key, Clean(title, 100))
end
NS.ShareLinkClicked = OnLink

---------------------------------------------------------
--  SECTION: Sending
---------------------------------------------------------
local out, pumping, slowUntil = {}, false, 0
local jobs, jobCount = {}, 0

-- "ok", "slow" (the game's own limit on addon messages: wait and send it
-- again) or "fail".
local function Result(ok, ...)
    if not ok then return "fail" end
    local n = select("#", ...)
    local v = n > 0 and select(n, ...) or true
    if v == nil or v == true or v == 0 then return "ok" end
    local throttle = Enum and Enum.SendAddonMessageResult and Enum.SendAddonMessageResult.AddonMessageThrottle or 3
    return v == throttle and "slow" or "fail"
end

local function RawSend(text, to)
    local fn = (C_ChatInfo and C_ChatInfo.SendAddonMessage) or SendAddonMessage
    if type(fn) ~= "function" then return "fail" end
    return Result(pcall(fn, PREFIX, text, "WHISPER", to))
end

local function DropJob(job)
    for i = #out, 1, -1 do
        if out[i].job == job then table.remove(out, i) end
    end
    if job and jobs[job] then
        jobs[job] = nil
        jobCount = jobCount - 1
    end
end

local function Pump()
    pumping = false
    local m = out[1]
    if not m then return end
    local wait = SEND_EVERY
    if Lockdown() then
        -- a boss fight: the game sends nothing for addons until it is over
        wait = 2
        m.held = (m.held or 0) + wait
        if m.held > 600 then DropJob(m.job) end
    else
        local res = RawSend(m.text, m.to)
        if res == "ok" then
            table.remove(out, 1)
            if m.last then DropJob(m.job) end
        elseif res == "slow" then
            slowUntil = NS.Now() + SLOW_FOR
        else
            m.tries = (m.tries or 0) + 1
            if m.tries >= 3 then
                if m.job then DropJob(m.job) else table.remove(out, 1) end
            end
            wait = SEND_SLOW
        end
        if NS.Now() < slowUntil then wait = SEND_SLOW end
    end
    if out[1] then
        pumping = true
        After(wait, Pump)
    end
end

local function Queue(to, text, job, last)
    out[#out + 1] = { to = to, text = text, job = job, last = last }
    if not pumping then
        pumping = true
        After(0, Pump)
    end
end

-- Cut where a letter ends: a name with an accent is two or more bytes.
local function Pieces(text)
    local parts, at, len = {}, 1, #text
    while at <= len do
        local stop = math.min(at + CHUNK - 1, len)
        if stop < len then
            while stop > at do
                local b = text:byte(stop + 1)
                if b < 128 or b >= 192 then break end
                stop = stop - 1
            end
        end
        parts[#parts + 1] = text:sub(at, stop)
        at = stop + 1
    end
    return parts
end

local function RunWithKey(key)
    for _, r in ipairs(NS.AllRuns()) do
        if r.share == key then return r end
    end
end

-- Somebody clicked a link of mine.
local function PhaseWithKey(key)
    for _, g in ipairs(NS.Groups()) do
        if g.share == key then return g, nil end
        for i, p in ipairs(g.phases or {}) do
            if p.share == key then return g, i end
        end
    end
end

local function Answer(sender, key)
    local run = RunWithKey(key)
    local g, index
    if not run then g, index = PhaseWithKey(key) end
    if not (run or g) then
        Queue(sender, table.concat({ PROTO, "N", key }, "\t"))
        return
    end
    -- asked again while it is on its way, or too many at once: not packed for nothing
    local job = sender .. "\t" .. key
    if jobs[job] or jobCount >= MAX_JOBS then return end
    local text, title
    if run then
        text, title = NS.PackRun(run), RunTitle(run)
    else
        text, title = NS.PackPhase(g, index), ("the session list of %s, %s"):format(g.name, PhaseName(g, index))
    end
    local parts = Pieces(text)
    if #parts > MAX_PARTS then
        Queue(sender, table.concat({ PROTO, "N", key }, "\t"))
        return
    end
    jobs[job] = true
    jobCount = jobCount + 1
    for i, data in ipairs(parts) do
        Queue(sender, table.concat({ PROTO, "D", key, i, #parts, data }, "\t"), job, i == #parts)
    end
    NS.Print(("Sending %s to %s."):format(title, NS.Name(sender) or sender))
end

---------------------------------------------------------
--  SECTION: The same raid twice
---------------------------------------------------------
-- A raid that was sent can be one this player has a session of already: their
-- own recording of it, or one imported from somebody else. Then it can be
-- merged into that session. Dungeons are never merged: each is its own session.
local KILL_NEAR = 15    -- seconds apart two recordings of one kill can be
local DROP_NEAR = 60    -- and of one drop, inside a raid known to be the same

-- The game's number for the raid's lockout: everyone saved to one copy of a
-- raid has the same.
local function LockOf(r) return r.lock or (r.from and r.from.lock) or nil end

local function SameBoss(a, b)
    if a.id and b.id then return a.id == b.id end
    return a.name ~= nil and a.name == b.name
end

-- Whether two sessions are recordings of one raid, and what says so: "lock"
-- (the same lockout number), "kills" (a player in both, and a boss that died
-- at the same moment in both) or "drops" (a player in both, and the same item
-- to the same player at the same moment). Two different lockout numbers are
-- two raids, whatever else is alike.
function NS.SameRaid(mine, theirs)
    if mine.kind ~= "raid" or theirs.kind ~= "raid" or mine.also or theirs.also or mine.test or mine.draft then return false end
    if mine.map and theirs.map then
        if mine.map ~= theirs.map then return false end
    elseif mine.inst ~= theirs.inst then
        return false
    end
    local a, b = LockOf(mine), LockOf(theirs)
    if a and b then return a == b and "lock" or false end
    local shared = false
    for name in pairs(mine.roster or {}) do
        if (theirs.roster or {})[name] ~= nil then
            shared = true
            break
        end
    end
    if not shared then return false end
    for _, x in ipairs(theirs.bosses or {}) do
        for _, y in ipairs(mine.bosses or {}) do
            if SameBoss(x, y) and math.abs((x.t or 0) - (y.t or 0)) <= KILL_NEAR then return "kills" end
        end
    end
    local at = {}
    for _, e in ipairs(mine.loot or {}) do
        if e.item and e.to then
            local key = e.item .. "\t" .. e.to
            at[key] = at[key] or {}
            at[key][#at[key] + 1] = e.t or 0
        end
    end
    for _, d in ipairs(theirs.loot or {}) do
        for _, t in ipairs(at[(d.item or 0) .. "\t" .. (d.to or "")] or {}) do
            if math.abs(t - (d.t or 0)) <= KILL_NEAR then return "drops" end
        end
    end
    return false
end

-- What of a drop is taken from the other recording when theirs is kept.
local TAKE = { "to", "cls", "how", "roll", "pick", "rolls", "passed", "tag", "spec", "moved", "os", "note", "wait",
    "src", "boss", "hand", "guess", "db", "mob", "held" }

-- How one drop is written down differently in the two: who got it, how it was
-- won, its mark, main or off spec, the boss it is under. nil: the same.
local function Differs(e, d, bossAt)
    if e.to ~= d.to then return "who" end
    if (e.how or "loot") ~= (d.how or "loot") or e.pick ~= d.pick or e.roll ~= d.roll then return "how" end
    if NS.IsHeld(e) ~= NS.IsHeld(d) then return "how" end
    if e.tag ~= d.tag then return "mark" end
    if NS.IsOffSpec(e) ~= NS.IsOffSpec(d) then return "spec" end
    if (e.src == "boss" and e.boss or 0) ~= (d.boss and bossAt[d.boss] or 0) then return "boss" end
    return nil
end

-- What merging a sent session into one of mine would do, without doing it:
--   add      its drops that mine doesn't have
--   same     how many are in both, written down the same
--   differ   { { mine = entry, theirs = entry, what } }: in both, not the same
--   bosses   its kills that mine doesn't have
--   bossAt   [its boss index] = the index that boss has, or will have, in mine
--   names    the players mine doesn't have
-- Drops are paired by item and time, the same player first.
function NS.MergePlan(mine, theirs)
    local plan = { add = {}, same = 0, differ = {}, bosses = {}, bossAt = {}, names = {} }
    for i, b in ipairs(theirs.bosses or {}) do
        local at
        for j, y in ipairs(mine.bosses or {}) do
            if SameBoss(b, y) then
                at = j
                break
            end
        end
        if not at then
            plan.bosses[#plan.bosses + 1] = b
            at = #mine.bosses + #plan.bosses
        end
        plan.bossAt[i] = at
    end
    local byItem, used = {}, {}
    for _, e in ipairs(mine.loot or {}) do
        if e.item then
            byItem[e.item] = byItem[e.item] or {}
            byItem[e.item][#byItem[e.item] + 1] = e
        end
    end
    local function Nearest(d, sameWho)
        local best, gap
        for _, e in ipairs(byItem[d.item] or {}) do
            if not used[e] and (not sameWho or e.to == d.to) then
                local g = math.abs((e.t or 0) - (d.t or 0))
                if g <= DROP_NEAR and (not gap or g < gap) then best, gap = e, g end
            end
        end
        return best
    end
    local function Pair(e, d)
        used[e] = true
        local what = Differs(e, d, plan.bossAt)
        if what then
            plan.differ[#plan.differ + 1] = { mine = e, theirs = d, what = what }
        else
            plan.same = plan.same + 1
        end
    end
    local left = {}
    for _, d in ipairs(theirs.loot or {}) do
        local e = Nearest(d, true)
        if e then Pair(e, d) else left[#left + 1] = d end
    end
    for _, d in ipairs(left) do
        local e = Nearest(d, false)
        if e then Pair(e, d) else plan.add[#plan.add + 1] = d end
    end
    for name in pairs(theirs.roster or {}) do
        if (mine.roster or {})[name] == nil then plan.names[#plan.names + 1] = name end
    end
    table.sort(plan.names)
    return plan
end

-- Merges a sent session into one of mine. What mine lacks is added: drops,
-- kills, players. A drop both have but differently stays as mine has it, or
-- with keep = "theirs" becomes as theirs has it. Everything added or changed
-- is marked, so the merge can be taken out again:
--   entry.via, entry.vk     added from this player's session with this key
--   entry.mine              what a changed drop said before ({ who, vk, ... })
--   boss.via, boss.vk       a kill that was added
--   run.merged              { { who, key, t, added, changed, kills, names } }
function NS.MergeRun(mine, theirs, who, key, keep)
    -- another player's record: not this one's decisions to send round (Sync.lua)
    if NS.SyncReset then NS.SyncReset() end
    local plan = NS.MergePlan(mine, theirs)
    for _, b in ipairs(plan.bosses) do
        b.via, b.vk = who, key
        mine.bosses[#mine.bosses + 1] = b
    end
    local function Place(d)
        d.boss = d.boss and plan.bossAt[d.boss] or nil
        d.src = d.boss and "boss" or "trash"
    end
    table.sort(plan.add, function(a, b) return (a.t or 0) < (b.t or 0) end)
    for _, d in ipairs(plan.add) do
        Place(d)
        d.via, d.vk = who, key
        if NS.IsRecipe(d) then d.recipe = true end
        -- in among mine by its time
        local at = #mine.loot + 1
        for i = #mine.loot, 1, -1 do
            if (mine.loot[i].t or 0) <= (d.t or 0) then break end
            at = i
        end
        table.insert(mine.loot, at, d)
    end
    local changed = 0
    if keep == "theirs" then
        for _, x in ipairs(plan.differ) do
            local e, d = x.mine, x.theirs
            Place(d)
            if not e.mine then
                local was = { who = who, vk = key }
                for _, f in ipairs(TAKE) do
                    if e[f] ~= nil then was[f] = e[f] else was[f] = false end
                end
                e.mine = was
            end
            for _, f in ipairs(TAKE) do e[f] = d[f] end
            changed = changed + 1
        end
    end
    mine.roster = mine.roster or {}
    for _, name in ipairs(plan.names) do mine.roster[name] = theirs.roster[name] end
    for name, cls in pairs(theirs.roster or {}) do
        if cls and mine.roster[name] == false then mine.roster[name] = cls end
    end
    mine.merged = mine.merged or {}
    local m = { who = who, key = key, t = NS.Now(), added = #plan.add, changed = changed, kills = #plan.bosses, names = plan.names }
    mine.merged[#mine.merged + 1] = m
    NS.LootEdited()
    NS.Changed()
    return m, plan
end

-- Takes a merge out again: what it added goes, what it changed is as it was.
-- A kill it added stays when a drop has since been put under it by hand.
function NS.UnmergeRun(run, index)
    if NS.SyncReset then NS.SyncReset() end
    local m = run.merged and run.merged[index]
    if not m then return false end
    for i = #run.loot, 1, -1 do
        local e = run.loot[i]
        if e.via == m.who and e.vk == m.key then
            table.remove(run.loot, i)
        elseif e.mine and e.mine.who == m.who and e.mine.vk == m.key then
            for _, f in ipairs(TAKE) do
                local was = e.mine[f]
                if was == false then e[f] = nil else e[f] = was end
            end
            e.mine = nil
        end
    end
    local held = {}
    for _, e in ipairs(run.loot) do
        if e.boss then held[e.boss] = true end
    end
    local now, bosses = {}, {}
    for i, b in ipairs(run.bosses) do
        if b.via == m.who and b.vk == m.key and not held[i] then
            now[i] = false
        else
            bosses[#bosses + 1] = b
            now[i] = #bosses
        end
    end
    run.bosses = bosses
    for _, e in ipairs(run.loot) do
        if e.boss then e.boss = now[e.boss] or nil end
    end
    for guid, i in pairs(run.guids or {}) do
        run.guids[guid] = now[i] or nil
    end
    local has = {}
    for _, e in ipairs(run.loot) do
        if e.to then has[e.to] = true end
    end
    for _, name in ipairs(m.names or {}) do
        if not has[name] then run.roster[name] = nil end
    end
    table.remove(run.merged, index)
    if #run.merged == 0 then run.merged = nil end
    NS.LootEdited()
    NS.Changed()
    return true
end

---------------------------------------------------------
--  SECTION: Asking, and the window to look it over in
---------------------------------------------------------
local win
local asks = {}     -- key -> { from, name, key, parts, got, n, state, why, run, group, mode, keep }
local shown         -- the one in the window
-- A phase's ask has state "phase" and .phase = { group, phase, runs = { session } }.
-- Each session of the list: { key, name, start, kind, drops, kills, lock, map,
-- on = ticked, plan, done = what became of it, result }. One being fetched for
-- it is an ask of its own with .parent (the phase's ask) and .entry (its line);
-- .auto when it is imported as soon as it is in, without being looked at.

local Render
local AutoFailed

-- late: nothing came in time. What did come is kept: the other side may only
-- be held up (a boss fight stops every addon message), and goes on after it.
local function Fail(ask, why, late)
    if ask.state ~= "wait" then return end
    ask.state, ask.why, ask.late = "fail", why, late or nil
    if not late then ask.parts, ask.got = {}, 0 end
    if shown == ask then Render() end
    if ask.auto and ask.parent then AutoFailed(ask, late) end
end

local function Clock() return (GetTime and GetTime()) or NS.Now() end

-- Gives up on what has had nothing come for a while.
function NS.ShareTick()
    local now = Clock()
    for _, ask in pairs(asks) do
        if ask.state == "wait" and now - (ask.at or now) >= ASK_WAIT then
            if ask.got == 0 then
                Fail(ask, ("No answer from %s. They may be offline, in a boss fight, or on a LootLedger older than 0.88."):format(ask.name), true)
            else
                Fail(ask, ("%s stopped sending after %d of %d pieces."):format(ask.name, ask.got, ask.n or 0), true)
            end
        end
    end
end

local function Watch(ask)
    ask.at = Clock()
    After(ASK_WAIT + 0.5, NS.ShareTick)
end

local function Send(ask)
    ask.state, ask.why, ask.run, ask.late = "wait", nil, nil, nil
    ask.parts, ask.got, ask.n = {}, 0, nil
    Queue(ask.from, table.concat({ PROTO, "Q", ask.key }, "\t"))
    Watch(ask)
end

-- An earlier import of the same session as a session of its own.
local function Earlier(ask)
    for _, r in ipairs(NS.AllRuns()) do
        if r.from and r.from.key == ask.key and r.from.who == ask.name then return r end
    end
end

-- A session of mine that is the same raid: my own recording before one that
-- was imported, the lockout number before anything else that says so.
local RANK = { lock = 3, kills = 2, drops = 1 }
local function Match(run)
    local best, bestWhy, bestScore
    for _, r in ipairs(NS.AllRuns()) do
        local why = NS.SameRaid(r, run)
        if why then
            local score = (r.from and 0 or 10) + RANK[why]
            if not bestScore or score > bestScore then best, bestWhy, bestScore = r, why, score end
        end
    end
    return best, bestWhy
end

-- How it can be imported, the first being what is offered.
local function Modes(ask)
    if ask.earlier then
        return { { value = "replace", label = "Replace the copy imported " .. date("%d %b", ask.earlier.from.t or ask.earlier.start) } }
    end
    local items = {}
    if ask.match and NS.CurrentRun() ~= ask.match then
        items[1] = { value = "merge", label = ("Merge into %s, %s"):format(
            ask.match.from and ("the one from " .. tostring(ask.match.from.who)) or "my session", date("%d %b %H:%M", ask.match.start)) }
    end
    items[#items + 1] = { value = "new", label = "A session of its own" }
    return items
end

-- Settles how a session that has arrived is imported: ask.earlier, ask.match
-- and ask.mode (what was picked, when it is still on offer).
local function Decide(ask)
    ask.earlier = Earlier(ask)
    ask.match, ask.matchWhy = nil, nil
    if not ask.earlier then ask.match, ask.matchWhy = Match(ask.run) end
    local modes, mode = Modes(ask), nil
    for _, item in ipairs(modes) do
        if item.value == ask.mode then mode = ask.mode end
    end
    ask.mode = mode or modes[1].value
    return modes
end

-- What importing one session of a phase's list would be, going by the list
-- alone: "replace" (imported before), "again" (merged before), "merge" (a raid
-- with the lockout number of one of mine), "maybe" (a raid of mine in the same
-- place at the same time, with no lockout number on one side to settle it: the
-- kills and drops do, once it is here) or "new".
local function PlanOf(ask, x)
    for _, r in ipairs(NS.AllRuns()) do
        if r.from and r.from.key == x.key and r.from.who == ask.name then return "replace" end
    end
    local plan = "new"
    for _, r in ipairs(NS.AllRuns()) do
        for _, m in ipairs(r.merged or {}) do
            if m.who == ask.name and m.key == x.key then return "again" end
        end
        local place
        if r.map and x.map then place = r.map == x.map else place = r.inst == x.inst end
        if x.kind == "raid" and r.kind == "raid" and not r.test and not r.also and place then
            local lock = LockOf(r)
            if lock and x.lock then
                if lock == x.lock then plan = "merge" end
            elseif plan == "new" and x.start <= (r.last or r.start) and r.start <= (x.last or x.start) then
                plan = "maybe"
            end
        end
    end
    return plan
end

local PLAN_TEXT = {
    new = "new", merge = "|cffffb040a raid you have: merges into it|r", maybe = "|cffffb040may be a raid you have: merges if it is|r",
    again = "|cff888888merged before|r", replace = "|cff888888imported before|r",
}

local KEEP = { { value = "mine", label = "mine" }, { value = "theirs", label = "theirs" } }

local function TagItems()
    local items = { { value = NS.PICKUP, label = "No group tag" } }
    for _, g in ipairs(NS.Groups()) do items[#items + 1] = { value = g.id, label = g.name } end
    return items
end

local function Colored(name, cls)
    return "|c" .. NS.ClassColor(cls) .. name .. "|r"
end

local function People(run)
    local n = 0
    for _ in pairs(run.roster) do n = n + 1 end
    return n
end

local WHY = { lock = "the same lockout", kills = "a boss died at the same moment in both", drops = "the same drops at the same moment in both" }
local WHAT = { who = "who got it", how = "how it was won", mark = "its mark", spec = "main or off spec", boss = "the boss it is under" }

local function Plural(n, one, many) return ("%d %s"):format(n, n == 1 and one or many) end

-- A phase: its sessions with a tick box each.
local function RenderPhase(f, ask)
    local phase = ask.phase
    f.grid:Hide()
    f.status:Hide()
    f.again:Hide()
    f.mode:Hide()
    f.modeLabel:Hide()
    f.back:Hide()
    f.list:Show()
    f.all:Show()
    f.none:Show()
    f.tag:Show()
    f.tagLabel:Show()
    local drops, ticked, merges = 0, 0, false
    for _, x in ipairs(phase.runs) do
        if not x.done then x.plan = PlanOf(ask, x) end
        drops = drops + x.drops
        if x.on then
            ticked = ticked + 1
            if x.plan == "merge" or x.plan == "maybe" or x.plan == "again" then merges = true end
        end
    end
    f.head:SetText(("%s sent: |cffffffff%s, %s|r"):format(Colored(ask.name, nil), phase.group, phase.phase))
    f.info:SetText(("%d sessions, %d drops. Tick the ones to import. Right-click one to look it over first."):format(#phase.runs, drops))
    f.warn:SetText(merges and "|cffffb040A raid you have a session of yourself is merged into it: what you lack is added. Undo is in that session's right-click menu.|r" or "")
    f.plan = nil
    f.keep:SetShown(merges)
    f.keepLabel:SetShown(merges)
    f.import:Show()
    f.import:SetText(ask.busy and "Importing..." or ("Import %d"):format(ticked))
    f.import:SetEnabled(not ask.busy and ticked > 0)
    f.list.selected = nil
    f.list:SetData(phase.runs)
    f.tag:Refresh()
    f.keep:Refresh()
end

function Render()
    local f, ask = win, shown
    if not (f and ask) then return end
    if ask.state == "phase" then
        RenderPhase(f, ask)
        return
    end
    f.list:Hide()
    f.all:Hide()
    f.none:Hide()
    f.back:SetShown(ask.parent ~= nil and ask.parent.state == "phase")
    f.import:SetEnabled(true)
    local run = ask.state == "ready" and ask.run or nil
    f.grid:SetShown(run ~= nil)
    f.status:SetShown(run == nil)
    f.import:SetShown(run ~= nil)
    f.again:SetShown(ask.state == "fail")
    f.info:SetText("")
    f.warn:SetText("")
    f.plan = nil
    if not run then
        f.tag:Hide()
        f.tagLabel:Hide()
        f.mode:Hide()
        f.modeLabel:Hide()
        f.keep:Hide()
        f.keepLabel:Hide()
        f.head:SetText(("From %s%s"):format(ask.name, ask.title and (": " .. ask.title) or ""))
        if ask.state == "fail" then
            f.status:SetText("|cffff8040" .. (ask.why or "It didn't arrive.") .. "|r")
        elseif ask.got > 0 then
            f.status:SetText(("Receiving: %d of %d"):format(ask.got, ask.n or 0))
        else
            f.status:SetText(("Asking %s for the session..."):format(ask.name))
        end
        return
    end
    run.group = ask.group
    f.head:SetText(("%s sent: |cffffffff%s, %s|r"):format(Colored(ask.name, run.roster[ask.name] or nil), NS.RunName(run),
        date("%A %d %B %Y, %H:%M", run.start)))
    local drops = NS.ShownCount(run)
    local info = ("%d bosses, %d drops, %d players."):format(#run.bosses, drops, People(run))
    if #run.loot > drops then info = info .. (" %d more drops below the quality shown."):format(#run.loot - drops) end
    if run.tag then info = info .. (" Tagged |cffffd100%s|r there."):format(run.tag) end
    if run.char then info = info .. (" Recorded on %s."):format(run.char) end
    f.info:SetText(info)

    -- what it can be imported as
    local modes = Decide(ask)
    local mode, match = ask.mode, ask.match
    local whose = match and (match.from and ("the session from " .. tostring(match.from.who)) or "your session") or nil
    local warn
    if mode == "replace" then
        warn = ("Imported before, on %s. Importing again replaces that copy."):format(date("%d %b", ask.earlier.from.t or ask.earlier.start))
    elseif mode == "merge" then
        local plan = NS.MergePlan(match, run)
        f.plan = plan
        local before
        for _, m in ipairs(match.merged or {}) do
            if m.who == ask.name and m.key == ask.key then before = m end
        end
        warn = ("%sThe same raid as %s of %s (%s). Merging adds %s and %s; %s the same in both; %s written down differently%s"):format(
            before and ("Merged in before, on " .. date("%d %b", before.t) .. ". ") or "", whose, date("%d %b %H:%M", match.start), WHY[ask.matchWhy],
            Plural(#plan.add, "drop", "drops"), Plural(#plan.bosses, "kill", "kills"), Plural(plan.same, "is", "are"),
            Plural(#plan.differ, "is", "are"), #plan.differ > 0 and " (hover for which)." or ".")
    elseif match and NS.CurrentRun() == match then
        warn = "Your session of this raid is being recorded now. It can be merged once you are out of the raid. As a session of its own its loot counts twice."
    elseif match then
        warn = ("The same raid as %s of %s (%s). As a session of its own its loot counts twice."):format(whose, date("%d %b %H:%M", match.start), WHY[ask.matchWhy])
    end
    f.warn:SetText(warn and ("|cffffb040" .. warn .. "|r") or "")
    f.import:SetText(mode == "replace" and "Import again" or mode == "merge" and "Merge" or "Import")
    local several = #modes > 1
    f.mode:SetShown(several)
    f.modeLabel:SetShown(several)
    local differs = mode == "merge" and #f.plan.differ > 0
    f.keep:SetShown(differs)
    f.keepLabel:SetShown(differs)
    f.tag:SetShown(mode ~= "merge")
    f.tagLabel:SetShown(mode ~= "merge")
    f.mode:Refresh()
    f.keep:Refresh()
    f.tag:Refresh()
    f.grid:SetRun(run)
end

-- The drops the two sessions have differently, in the warning's tooltip.
local function PlanTip(self)
    local plan = win and win.plan
    if not (plan and #plan.differ > 0) then return end
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:AddLine("Written down differently")
    for i, x in ipairs(plan.differ) do
        if i > 20 then
            GameTooltip:AddLine(("and %d more"):format(#plan.differ - 20), 0.6, 0.6, 0.6)
            break
        end
        GameTooltip:AddLine(("%s: %s"):format(NS.ItemLink(x.mine), WHAT[x.what]), 1, 1, 1)
        GameTooltip:AddDoubleLine(("  mine: %s, %s"):format(tostring(x.mine.to or "?"), NS.HowText(x.mine)),
            ("theirs: %s, %s"):format(tostring(x.theirs.to or "?"), NS.HowText(x.theirs)), 0.7, 0.7, 0.7, 0.7, 0.7, 0.7)
    end
    GameTooltip:Show()
end

local Step, Look

-- A line of a phase's list.
local function SessionCells(row)
    if row.cells then return row.cells end
    local c = {}
    local function Cell(x, w, font)
        local fs = UI.Text(row, "", font or "GameFontHighlight")
        fs:SetPoint("LEFT", row, "LEFT", x, 0)
        fs:SetWidth(w)
        fs:SetWordWrap(false)
        return fs
    end
    c.box = row:CreateTexture(nil, "ARTWORK")
    c.box:SetSize(18, 18)
    c.box:SetPoint("LEFT", 2, 0)
    c.box:SetTexture("Interface\\Buttons\\UI-CheckBox-Up")
    c.tick = row:CreateTexture(nil, "OVERLAY")
    c.tick:SetSize(18, 18)
    c.tick:SetPoint("LEFT", 2, 0)
    c.tick:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
    c.date = Cell(26, 100)
    c.name = Cell(130, 260)
    c.kind = Cell(396, 64)
    c.drops = Cell(464, 70)
    c.status = Cell(540, GRID_W - 540 - 20, "GameFontHighlightSmall")
    row:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("Click to tick.")
        GameTooltip:AddLine("Right-click to look it over.", 1, 1, 1)
        GameTooltip:Show()
    end)
    row:SetScript("OnLeave", function() GameTooltip:Hide() end)
    row.cells = c
    return c
end

local RESULT_HEX = { imported = "|cff40ff40", merged = "|cff40ff40", failed = "|cffff5555" }

local function RenderSession(row, x)
    UI.RenderRow(row, "")
    local c = SessionCells(row)
    c.tick:SetShown(x.on == true)
    c.date:SetText(date("%d %b %H:%M", x.start))
    c.name:SetText(x.name)
    c.kind:SetText(x.kind == "raid" and "Raid" or "Dungeon")
    c.drops:SetText(("%d drops"):format(x.drops))
    if x.done then
        c.status:SetText((RESULT_HEX[x.result] or "|cffffffff") .. x.done .. "|r")
    else
        c.status:SetText(PLAN_TEXT[x.plan] or "")
    end
end

local function Window()
    if win then return win end
    local f = UI.Window({ name = "LootLedgerImport", title = "Session from another player", width = GRID_W + 36, height = 400 })
    f.head = UI.Text(f.body, "", "GameFontNormal")
    f.head:SetPoint("TOPLEFT", 0, 0)
    f.head:SetWidth(GRID_W - 150)
    f.head:SetWordWrap(false)
    f.info = UI.Text(f.body, "", "GameFontHighlightSmall")
    f.info:SetPoint("TOPLEFT", 0, -18)
    f.info:SetWidth(GRID_W)
    f.info:SetWordWrap(false)
    -- two lines: what importing it does when it is a raid this player has already
    f.warn = UI.Text(f.body, "", "GameFontHighlightSmall")
    f.warn:SetPoint("TOPLEFT", 0, -34)
    f.warn:SetWidth(GRID_W)
    f.warn:SetHeight(26)
    f.warn:SetJustifyV("TOP")
    f.warn:SetWordWrap(true)
    f.warnTip = CreateFrame("Frame", nil, f.body)
    f.warnTip:SetPoint("TOPLEFT", 0, -34)
    f.warnTip:SetSize(GRID_W, 26)
    f.warnTip:EnableMouse(true)
    f.warnTip:SetScript("OnEnter", PlanTip)
    f.warnTip:SetScript("OnLeave", function() GameTooltip:Hide() end)
    -- the session as the loot history draws it; nothing in it can be changed here
    f.grid = NS.Grid(f.body, GRID_W, GRID_ROWS)
    f.grid:SetPoint("TOPLEFT", 0, -86)
    f.status = UI.Text(f.body, "", "GameFontHighlight")
    f.status:SetPoint("CENTER", f.grid, "CENTER")
    f.status:SetWidth(GRID_W - 80)
    f.status:SetJustifyH("CENTER")
    f.close = UI.Button(f.body, "Close", 90, 24, function() f:Hide() end)
    f.close:SetPoint("BOTTOMRIGHT", 0, 0)
    f.import = UI.Button(f.body, "Import", 120, 24, function() NS.ShareImport() end)
    f.import:SetPoint("RIGHT", f.close, "LEFT", -8, 0)
    f.again = UI.Button(f.body, "Ask again", 120, 24, function()
        if shown and shown.state == "fail" then
            Send(shown)
            Render()
        end
    end)
    f.again:SetPoint("RIGHT", f.close, "LEFT", -8, 0)
    f.tag = UI.Dropdown(f.body, 220, TagItems, function()
        return shown and shown.group or NS.PICKUP
    end, function(v)
        if shown then shown.group = v end
        Render()
    end)
    f.tag:SetPoint("RIGHT", f.import, "LEFT", -16, 0)
    f.tagLabel = UI.Text(f.body, "Tag it as", "GameFontNormalSmall")
    f.tagLabel:SetPoint("RIGHT", f.tag, "LEFT", -8, 0)
    -- a raid this player has already: merged into it, or a session of its own
    f.modeLabel = UI.Text(f.body, "Import as", "GameFontNormalSmall")
    f.modeLabel:SetPoint("BOTTOMLEFT", 0, 6)
    f.mode = UI.Dropdown(f.body, 250, function()
        return shown and Modes(shown) or {}
    end, function()
        return shown and shown.mode or "new"
    end, function(v)
        if shown then shown.mode = v end
        Render()
    end)
    f.mode:SetPoint("LEFT", f.modeLabel, "RIGHT", 8, 0)
    f.keepLabel = UI.Text(f.body, "Where they differ keep", "GameFontNormalSmall")
    f.keepLabel:SetPoint("LEFT", f.mode, "RIGHT", 16, 0)
    f.keep = UI.Dropdown(f.body, 90, function() return KEEP end, function()
        return shown and shown.keep or "mine"
    end, function(v)
        if shown then shown.keep = v end
        Render()
    end)
    f.keep:SetPoint("LEFT", f.keepLabel, "RIGHT", 8, 0)
    -- a phase: its sessions, where the grid is for one session
    f.list = UI.List(f.body, GRID_W, 20, math.floor((f.grid:GetHeight() - 4) / 20), RenderSession, function(list, x, mouse)
        list.selected = nil
        local ask = shown
        if not (ask and ask.state == "phase") or ask.busy then
            list:Update()
            return
        end
        if mouse == "RightButton" then
            Look(ask, x)
            return
        end
        x.on = not x.on
        if x.on then x.done, x.result = nil, nil end
        Render()
    end)
    f.list:SetPoint("TOPLEFT", 0, -86)
    f.list:Hide()
    local function TickAll(on)
        local ask = shown
        if not (ask and ask.state == "phase") or ask.busy then return end
        for _, x in ipairs(ask.phase.runs) do
            x.on = on
            if on then x.done, x.result = nil, nil end
        end
        Render()
    end
    f.all = UI.Button(f.body, "All", 50, 24, function() TickAll(true) end)
    f.all:SetPoint("BOTTOMLEFT", 0, 0)
    f.none = UI.Button(f.body, "None", 50, 24, function() TickAll(false) end)
    f.none:SetPoint("LEFT", f.all, "RIGHT", 6, 0)
    f.back = UI.Button(f.body, "Back to the list", 140, 22, function()
        local ask = shown
        if ask and ask.parent and Look then Look(ask.parent) end
    end)
    f.back:SetPoint("TOPRIGHT", 0, 4)
    f.back:Hide()
    f:SetHeight(44 + 86 + f.grid:GetHeight() + 14 + 24 + 16)
    if NS.NoteThemeFonts then NS.NoteThemeFonts() end
    win = f
    return f
end

local function Show(ask)
    local f = Window()
    shown = ask
    f:Show()
    if f.Raise then f:Raise() end
    Render()
end

-- A click on a session's link: who wrote the line, and the key in it.
function NS.ShareAsk(from, key, title)
    if type(from) ~= "string" or type(key) ~= "string" or not NS.db then return end
    local name = NS.Name(from) or from
    if name == NS.Me() then
        local run = RunWithKey(key)
        local g = not run and PhaseWithKey(key) or nil
        if run and NS.ShowRun then
            NS.ShowRun(run)
        elseif g then
            NS.ShowHistory("loot")
            NS.SetViewGroup(g.id, true)
        else
            NS.Print("That link is your own, and the session it was for is gone.")
        end
        return
    end
    local ask = asks[key]
    -- (a phase's list is asked for afresh, unless it is being imported: it may have grown)
    if ask and ask.name == name and (ask.state == "wait" or ask.state == "ready" or (ask.state == "phase" and ask.busy)) then
        Show(ask.auto and ask.parent or ask)
        return
    end
    if Lockdown() then
        NS.Print("The game sends nothing between addons during a boss fight. Click the link again after it.")
        return
    end
    ask = { from = from, name = name, key = key, title = title }
    asks[key] = ask
    Send(ask)
    Show(ask)
end

local function Part(sender, key, i, n, data)
    local ask = asks[key]
    if not ask or NS.Name(sender) ~= ask.name then return end
    if not (i and n) or n < 1 or n > MAX_PARTS or i < 1 or i > n or (ask.n and ask.n ~= n) then return end
    -- given up on, and here it comes after all
    if ask.state == "fail" and ask.late then ask.state, ask.why, ask.late = "wait", nil, nil end
    if ask.state ~= "wait" then return end
    ask.n = n
    if ask.parts[i] then return end
    ask.parts[i] = data
    ask.got = ask.got + 1
    if ask.got < n then
        Watch(ask)
        if ask.auto and ask.entry then
            ask.entry.done = ("receiving: %d of %d"):format(ask.got, n)
            -- only that line's text: what each session would be imported as is the same
            if shown == ask.parent and win then win.list:Update() end
        end
        if shown == ask then Render() end
        return
    end
    local text = table.concat(ask.parts)
    ask.parts = {}
    if text:sub(1, 4) == "LLP\t" then
        local phase, bad = NS.UnpackPhase(text)
        if not phase or ask.parent then
            Fail(ask, bad == "newer" and ("%s has a newer LootLedger. Update yours to read this."):format(ask.name)
                or ("What %s sent could not be read."):format(ask.name))
            return
        end
        local g = NS.GroupNamed(phase.group)
        ask.state, ask.phase, ask.group, ask.keep = "phase", phase, g and g.id or NS.PICKUP, "mine"
        -- ticked to begin with: what is new here
        for _, x in ipairs(phase.runs) do
            x.plan = PlanOf(ask, x)
            x.on = x.plan == "new" or x.plan == "merge" or x.plan == "maybe"
        end
        if shown == ask then Render() end
        return
    end
    local run, why = NS.UnpackRun(text)
    if not run then
        Fail(ask, why == "newer" and ("%s has a newer LootLedger. Update yours to read this session."):format(ask.name)
            or ("What %s sent could not be read."):format(ask.name))
        return
    end
    run.draft = true -- until it is imported: nothing on it can be changed
    local g = run.tag and NS.GroupNamed(run.tag) or nil
    ask.state, ask.run, ask.group = "ready", run, g and g.id or NS.PICKUP
    ask.mode, ask.keep = nil, "mine"
    if ask.parent then ask.group, ask.keep = ask.parent.group, ask.parent.keep end
    if ask.auto then
        NS.ShareAuto(ask)
    elseif shown == ask then
        Render()
    end
end

local function OnAddon(prefix, text, _, sender)
    prefix, text, sender = Plain(prefix), Plain(text), Plain(sender)
    if prefix ~= PREFIX or type(text) ~= "string" or type(sender) ~= "string" or not NS.db then return end
    local proto, kind, key, rest = text:match("^(%d+)\t(%u)\t(%w+)\t?(.*)$")
    if proto ~= PROTO then return end
    if kind == "Q" then
        Answer(sender, key)
    elseif kind == "N" then
        local ask = asks[key]
        if ask and NS.Name(sender) == ask.name then
            Fail(ask, ("%s no longer has that session."):format(ask.name))
        end
    elseif kind == "D" then
        local i, n, data = rest:match("^(%d+)\t(%d+)\t(.*)$")
        Part(sender, key, tonumber(i), tonumber(n), data)
    end
end

---------------------------------------------------------
--  SECTION: Importing
---------------------------------------------------------
-- Puts a session that was sent into the loot history as a session of its own,
-- tagged with a group of the player's (the pick-up runs: with none). One
-- imported before from the same player is replaced. Returns the session, and
-- whether it replaced one.
function NS.ImportRun(run, who, key, groupId)
    local db = NS.db
    if not NS.Group(groupId) then groupId = NS.PICKUP end
    local old
    for i, r in ipairs(db.runs) do
        if r.from and r.from.key == key and r.from.who == who then
            old = r
            table.remove(db.runs, i)
            break
        end
    end
    run.draft = nil
    run.id = old and old.id or db.nextRun
    if not old then db.nextRun = db.nextRun + 1 end
    run.group, run.closed, run.guids = groupId, true, {}
    -- the lockout number is kept to tell the same raid by, away from where a
    -- session of this player's own has it
    run.from = { who = who, key = key, t = NS.Now(), tag = run.tag, lock = run.lock }
    run.tag, run.lock = nil, nil
    for _, e in ipairs(run.loot) do
        if NS.IsRecipe(e) then e.recipe = true end
    end
    -- the list is in the order of the array: it goes in by its date
    local at = #db.runs + 1
    for i, r in ipairs(db.runs) do
        if (r.start or 0) > run.start then
            at = i
            break
        end
    end
    table.insert(db.runs, at, run)
    if old and NS.RunDeleted then NS.RunDeleted(old) end
    NS.Changed()
    return run, old ~= nil
end

-- Does what the window offers for a session that has arrived (ask.mode).
-- Returns the session it is in now, a few words for a list, and "merged" or
-- "imported". quiet: no chat line.
local function Apply(ask, quiet)
    local sent, title = ask.run, RunTitle(ask.run)
    local run, word, result
    if ask.mode == "merge" and ask.match and NS.CurrentRun() ~= ask.match then
        run = ask.match
        local m = NS.MergeRun(run, sent, ask.name, ask.key, ask.keep)
        word, result = ("merged: %d added, %d changed"):format(m.added, m.changed), "merged"
        if not quiet then
            NS.Print(("%s from %s merged into %s: %s and %s added, %s changed to theirs."):format(title, ask.name,
                run.from and ("the session from " .. tostring(run.from.who)) or "your session",
                Plural(m.added, "drop", "drops"), Plural(m.kills, "kill", "kills"), Plural(m.changed, "drop", "drops")))
        end
    else
        local again
        run, again = NS.ImportRun(sent, ask.name, ask.key, ask.group)
        word, result = again and "imported again" or "imported", "imported"
        if not quiet then
            local g = NS.Group(run.group)
            NS.Print(("%s from %s %s: %d drops, %s."):format(title, ask.name, word, #run.loot,
                (g and not g.pickup) and ("tagged as " .. g.name) or "no group tag"))
        end
    end
    ask.state, ask.run = "done", nil
    asks[ask.key] = nil
    return run, word, result
end

-- A phase's ticked sessions are fetched and imported one after another.
local function Finish(parent)
    parent.busy, parent.queue = nil, nil
    local n = { imported = 0, merged = 0, failed = 0 }
    for _, x in ipairs(parent.phase.runs) do
        if x.result and x.batch then
            n[x.result] = (n[x.result] or 0) + 1
            x.batch = nil
        end
    end
    NS.Print(("%s, %s from %s: %d imported, %d merged, %d failed."):format(parent.phase.group, parent.phase.phase, parent.name,
        n.imported, n.merged, n.failed))
    if shown == parent then Render() end
end

function Step(parent)
    local x = table.remove(parent.queue, 1)
    if not x then
        Finish(parent)
        return
    end
    local child = { from = parent.from, name = parent.name, key = x.key, parent = parent, entry = x, auto = true, title = x.name }
    asks[x.key] = child
    parent.busy = child
    x.done, x.result = "asking", nil
    Send(child)
    if shown == parent then Render() end
end

-- One of them is in: imported as the window would offer it. A raid whose
-- session here is being recorded right now is left for later.
function NS.ShareAuto(child)
    local parent, x = child.parent, child.entry
    Decide(child)
    if child.match and NS.CurrentRun() == child.match then
        x.done, x.result = "left: your session of it is being recorded", "failed"
        child.state, child.run = "done", nil
        asks[child.key] = nil
    else
        -- one imported before stays under the tag it has now
        if child.earlier then child.group = child.earlier.group end
        local _, word, result = Apply(child, true)
        x.done, x.result = word, result
    end
    x.on = false
    if parent.busy == child then
        Step(parent)
    elseif shown == parent then
        Render()
    end
end

function AutoFailed(child, late)
    local parent, x = child.parent, child.entry
    local silent = late and child.got == 0
    x.done, x.result = silent and "no answer" or "failed", "failed"
    if parent.busy ~= child then return end
    -- nobody there: the rest would each wait as long
    if silent then
        for _, rest in ipairs(parent.queue) do rest.done, rest.result = "not asked", "failed" end
        parent.queue = {}
    end
    Step(parent)
end

-- One session of a phase's list, to look over before importing it; with no
-- session given, back to the list.
function Look(parent, x)
    if not x then
        Show(parent)
        return
    end
    if parent.busy then return end
    local child = asks[x.key]
    if not (child and child.parent == parent and not child.auto and (child.state == "wait" or child.state == "ready")) then
        child = { from = parent.from, name = parent.name, key = x.key, parent = parent, entry = x, title = x.name }
        asks[x.key] = child
        Send(child)
    end
    Show(child)
end

-- The Import button. One session: a session of its own, or merged into the
-- same raid. A phase: every ticked session, one after another.
function NS.ShareImport()
    local ask = shown
    if not ask then return end
    if ask.state == "phase" then
        if ask.busy then return end
        ask.queue = {}
        for _, x in ipairs(ask.phase.runs) do
            if x.on then
                x.batch = true
                x.done, x.result = "waiting", nil
                ask.queue[#ask.queue + 1] = x
            end
        end
        if #ask.queue > 0 then Step(ask) end
        return
    end
    if not (ask.state == "ready" and ask.run) then return end
    local parent, x = ask.parent, ask.entry
    local run, word, result = Apply(ask)
    if parent and parent.state == "phase" then
        if x then x.done, x.result, x.on = word, result, false end
        Show(parent)
        return run
    end
    shown = nil
    if win then win:Hide() end
    if NS.ShowRun then NS.ShowRun(run) end
    return run
end

-- For the tests.
function NS.ShareState() return win, shown, asks, out end

---------------------------------------------------------
--  SECTION: Events
---------------------------------------------------------
local ev = CreateFrame("Frame")
ev:SetScript("OnEvent", function(_, event, ...)
    if event ~= "CHAT_MSG_ADDON" then return end
    local ok, err = pcall(OnAddon, ...)
    if not ok then NS.shareError = tostring(err) end
end)

NS.onLoad[#NS.onLoad + 1] = function()
    pcall(ev.RegisterEvent, ev, "CHAT_MSG_ADDON")
    local reg = (C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix) or RegisterAddonMessagePrefix
    if type(reg) == "function" then pcall(reg, PREFIX) end
    local add = ChatFrame_AddMessageEventFilter or (ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter)
    if type(add) == "function" then
        for _, event in ipairs(FILTERED) do pcall(add, event, NS.ShareFilter) end
    end
    -- |Haddon:LootLedger:...|h links come back through EventRegistry's SetItemRef
    if EventRegistry and EventRegistry.RegisterCallback then
        pcall(EventRegistry.RegisterCallback, EventRegistry, "SetItemRef", function(_, link, text) OnLink(link, text) end)
    elseif hooksecurefunc and SetItemRef then
        pcall(hooksecurefunc, "SetItemRef", OnLink)
    end
end
