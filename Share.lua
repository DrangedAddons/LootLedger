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
-- Messages (prefix LootLedgerShare, whispered, tab-separated, first field the
-- version):
--   1 Q key            send me that session
--   1 N key            I don't have it (any more)
--   1 D key i n data   piece i of n
--
-- An imported session is a run like any other, with
--   from = { who, key, t, tag }   who sent it, their key for it, when it was
--                                 imported, the group it was tagged with there
-- and it is closed: nothing is recorded into it.
local ADDON, NS = ...
local UI = NS.UI
local Plain = NS.Plain
local issecret = issecretvalue or function() return false end

local PREFIX = "LootLedgerShare"
local PROTO = "1"
local FORMAT = 1            -- how a session is written out; a reader refuses a later one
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
    { "char", "s", 60 }, { "note", "s", 60 }, { "tag", "s", 60 }, { "test", "b" },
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
}
local LIMIT = { also = 20, names = 600, items = 5000, texts = 2000, bosses = 300, loot = 6000, list = 120 }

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
                rolls = e.rolls, passed = e.passed,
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
        test = head.test, tag = head.tag, also = #also > 0 and also or nil,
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

-- Puts a session's link in the chat line being typed. onlyOpen: only when one
-- is being typed (a shift-click); otherwise a chat line is opened for it.
-- True when it went in.
function NS.LinkRun(run, onlyOpen)
    if not run or run.draft then return false end
    if onlyOpen and not ActiveChat() then return false end
    local text = NS.RunLinkText(run)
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
local function Answer(sender, key)
    local run = RunWithKey(key)
    if not run then
        Queue(sender, table.concat({ PROTO, "N", key }, "\t"))
        return
    end
    local job = sender .. "\t" .. key
    if jobs[job] or jobCount >= MAX_JOBS then return end
    local parts = Pieces(NS.PackRun(run))
    if #parts > MAX_PARTS then
        Queue(sender, table.concat({ PROTO, "N", key }, "\t"))
        return
    end
    jobs[job] = true
    jobCount = jobCount + 1
    for i, data in ipairs(parts) do
        Queue(sender, table.concat({ PROTO, "D", key, i, #parts, data }, "\t"), job, i == #parts)
    end
    NS.Print(("Sending %s to %s."):format(RunTitle(run), NS.Name(sender) or sender))
end

---------------------------------------------------------
--  SECTION: Asking, and the window to look it over in
---------------------------------------------------------
local win
local asks = {}     -- key -> { from, name, key, parts, got, n, state, why, run }
local shown         -- the one in the window

local Render

-- late: nothing came in time. What did come is kept: the other side may only
-- be held up (a boss fight stops every addon message), and goes on after it.
local function Fail(ask, why, late)
    if ask.state ~= "wait" then return end
    ask.state, ask.why, ask.late = "fail", why, late or nil
    if not late then ask.parts, ask.got = {}, 0 end
    if shown == ask then Render() end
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

-- An earlier import of the same session, and a session of the player's own
-- that covers the same raid.
local function Earlier(ask)
    for _, r in ipairs(NS.AllRuns()) do
        if r.from and r.from.key == ask.key and r.from.who == ask.name then return r end
    end
end

local function OwnCopy(run)
    local last = run.last or run.start
    for _, r in ipairs(NS.AllRuns()) do
        if not r.from and not r.test and r.inst == run.inst
            and r.start <= last + 600 and (r.last or r.start) >= run.start - 600 then
            for name in pairs(r.roster or {}) do
                if run.roster[name] ~= nil then return r end
            end
        end
    end
end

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

function Render()
    local f, ask = win, shown
    if not (f and ask) then return end
    local run = ask.state == "ready" and ask.run or nil
    f.grid:SetShown(run ~= nil)
    f.status:SetShown(run == nil)
    f.tag:SetShown(run ~= nil)
    f.tagLabel:SetShown(run ~= nil)
    f.import:SetShown(run ~= nil)
    f.again:SetShown(ask.state == "fail")
    f.info:SetText("")
    f.warn:SetText("")
    if not run then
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
    local earlier, own = Earlier(ask), OwnCopy(run)
    if earlier then
        f.warn:SetText(("|cffffb040Imported before, on %s. Importing again replaces that copy.|r"):format(date("%d %b", earlier.from.t or earlier.start)))
    elseif own then
        f.warn:SetText(("|cffffb040You have your own session of this: %s, %s. Importing adds a second one, and its loot counts twice.|r"):format(
            NS.RunName(own), date("%d %b %H:%M", own.start)))
    end
    f.import:SetText(earlier and "Import again" or "Import")
    f.tag:Refresh()
    f.grid:SetRun(run)
end

local function Window()
    if win then return win end
    local f = UI.Window({ name = "LootLedgerImport", title = "Session from another player", width = GRID_W + 36, height = 400 })
    f.head = UI.Text(f.body, "", "GameFontNormal")
    f.head:SetPoint("TOPLEFT", 0, 0)
    f.head:SetWidth(GRID_W)
    f.head:SetWordWrap(false)
    f.info = UI.Text(f.body, "", "GameFontHighlightSmall")
    f.info:SetPoint("TOPLEFT", 0, -18)
    f.info:SetWidth(GRID_W)
    f.info:SetWordWrap(false)
    f.warn = UI.Text(f.body, "", "GameFontHighlightSmall")
    f.warn:SetPoint("TOPLEFT", 0, -34)
    f.warn:SetWidth(GRID_W)
    f.warn:SetWordWrap(false)
    -- the session as the loot history draws it; nothing in it can be changed here
    f.grid = NS.Grid(f.body, GRID_W, GRID_ROWS)
    f.grid:SetPoint("TOPLEFT", 0, -72)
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
    f:SetHeight(44 + 72 + f.grid:GetHeight() + 14 + 24 + 16)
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
        if run and NS.ShowRun then
            NS.ShowRun(run)
        else
            NS.Print("That link is your own, and the session it was for is gone.")
        end
        return
    end
    local ask = asks[key]
    if ask and ask.name == name and (ask.state == "wait" or ask.state == "ready") then
        Show(ask)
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
        if shown == ask then Render() end
        return
    end
    local run, why = NS.UnpackRun(table.concat(ask.parts))
    ask.parts = {}
    if not run then
        Fail(ask, why == "newer" and ("%s has a newer LootLedger. Update yours to read this session."):format(ask.name)
            or ("What %s sent could not be read."):format(ask.name))
        return
    end
    run.draft = true -- until it is imported: nothing on it can be changed
    local g = run.tag and NS.GroupNamed(run.tag) or nil
    ask.state, ask.run, ask.group = "ready", run, g and g.id or NS.PICKUP
    if shown == ask then Render() end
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
-- Puts a session that was sent into the loot history, tagged with a group of
-- the player's own (the pick-up runs: with none). One imported before from the
-- same player is replaced. Returns the session, and whether it replaced one.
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
    run.from = { who = who, key = key, t = NS.Now(), tag = run.tag }
    run.tag = nil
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

-- The Import button.
function NS.ShareImport()
    local ask = shown
    if not (ask and ask.state == "ready" and ask.run) then return end
    local run, again = NS.ImportRun(ask.run, ask.name, ask.key, ask.group)
    ask.state, ask.run = "done", nil
    asks[ask.key] = nil
    shown = nil
    if win then win:Hide() end
    local g = NS.Group(run.group)
    NS.Print(("%s from %s %s: %d drops, %s."):format(RunTitle(run), ask.name, again and "imported again" or "imported", #run.loot,
        (g and not g.pickup) and ("tagged as " .. g.name) or "no group tag"))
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
