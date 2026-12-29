---------------------------------------------------------
--  LootLedger - loot master: items to hand out, rolls, trades
--  Author: Dranged
---------------------------------------------------------
-- For a master looter who takes the loot and hands it out afterwards.
--
-- The list. What this character loots as the group's master looter is put on
-- a list (this character's, see Items) and stays there until it is handed out. Each item can
-- be rolled for, given to a winner picked from the rolls, given to anyone by
-- hand, or sent to the group's disenchanter; then traded. The list is the
-- "Loot master" tab of the main window, and a small window of its own that
-- stays on screen (the pinned list), with the same actions on each item.
--
-- A roll. The loot master starts one for an item; one roll is open at a time,
-- because the game's roll message doesn't say what it is for. Players roll
-- with the game's own /roll and a number that says what for: /roll 100 for
-- main spec and /roll 99 for off spec to begin with. The loot master sets
-- the numbers and what they stand for (the Settings tab). What is rolled
-- comes from the server and is in everyone's chat, so nobody's addon
-- decides it. A player who has LootLedger gets a window with the item and
-- a button for each that does the /roll for them (or say they pass); a player who
-- doesn't types /roll, told how by a line in group chat. The loot master's
-- side reads the rolls from the system messages.
-- Nothing is decided by the roll: the loot master names the winner.
--
-- Between addons, by addon message to the party or raid, fields split by tabs:
--   1  T  session  100=Main spec;99=Off spec what each /roll stands for, before S
--   1  S  session  itemID  seconds  link     a roll opened
--   1  G  session  i  n  link                the sender's i-th of n items worn where the item goes
--   1  E  session                            it closed
--   1  P  session  pass                      the sender passes
-- The first field is the version of this format.
--
-- The log. The item was written down as the loot master's when it was looted
-- (Capture.lua); the entry carries the list item's id (e.pid). Naming a
-- winner moves the entry to that player: how = "roll" with the number and
-- pick (what the roll stood for), or "ml" for one given by hand, and the tag "de" only
-- for one sent to the disenchanter. So what the disenchanter won for
-- themself and what they hold to disenchant are told apart.
--
-- Unverified in the game: all of it. The game calls used here are the ones
-- Gargul uses on Forever for the same things (RandomRoll, GiveMasterLoot,
-- InitiateTrade, UseContainerItem into the trade window, the trade time line
-- of an item's tooltip).
local ADDON, NS = ...
local UI = NS.UI
local Plain = NS.Plain

local PREFIX, PROTO = "LootLedger", "1"
local TYPE_MAX = 6 -- how many kinds of roll there can be
NS.ROLL_TYPE_MAX = TYPE_MAX
local TRADE_WINDOW = 2 * 3600 -- how long the game lets a bound drop be traded on, when its tooltip can't be read
local TEST_SECS = 12
local OLD_PICK = { ms = { "Main spec", 100 }, os = { "Off spec", 99 } } -- how 0.32 and 0.33 wrote a roll's kind
NS.ROLL_TIMES = { 10, 15, 20, 30, 45, 60 }
NS.ROLL_COUNTS = { 0, 3, 5, 10 } -- where the countdown in group chat can start; 0 = no countdown

local db
local session        -- the roll that is open, or nil
local page, list, rollList, statusText, detailTitle, detailInfo
local popup

local function Clock() return GetTime and GetTime() or 0 end
local function InRaid() return (IsInRaid and IsInRaid()) and true or false end
local function Grouped() return (InRaid() or (IsInGroup and IsInGroup())) and true or false end
local function After(delay, fn)
    if C_Timer and C_Timer.After then C_Timer.After(delay, fn) else fn() end
end

local function Refresh()
    if page and page:IsVisible() then NS.RefreshMaster() end
    if NS.RefreshMasterPin then NS.RefreshMasterPin() end
end

---------------------------------------------------------
--  SECTION: What a /roll means
---------------------------------------------------------
-- db.rollTypes = { { max = 100, label = "Main spec" }, ... }: the numbers
-- players roll with (/roll 100, /roll 99) and what each stands for. They are
-- the loot master's: the roll window on the other players' screens gets them
-- with the roll. Their order is their priority: any roll of a type higher up
-- is over every roll of a type below it. A /roll with a number that isn't
-- listed isn't counted. Each has a colour (color = { r, g, b }), which marks
-- the loot won on it in the grid and its rolls in the pinned list. And each
-- is for main spec loot or for off spec loot (off = true): the group summary
-- can leave off spec loot out of a player's count (NS.IsOffSpec in Core.lua).
-- The colours roll types start with, by their place.
local TYPE_COLORS = { { 1, 0.55, 0.1 }, { 0.4, 0.65, 1 }, { 0.75, 0.5, 1 }, { 1, 1, 1 }, { 1, 0.35, 0.35 }, { 0.3, 0.85, 0.7 } }
local function ColorAt(i)
    local c = TYPE_COLORS[(i - 1) % #TYPE_COLORS + 1]
    return { r = c[1], g = c[2], b = c[3] }
end

local function DefaultTypes()
    return { { max = 100, label = "Main spec", color = ColorAt(1), off = false },
        { max = 99, label = "Off spec", color = ColorAt(2), off = true } }
end

-- A roll type saved before it was asked which it is: off spec when that is its name.
local function OffByName(label)
    local name = label:lower():gsub("[%s%-]", "")
    return name == "offspec" or name == "os"
end

local function CleanLabel(text)
    if type(text) ~= "string" then return nil end
    text = text:gsub("[|;=%c]", ""):gsub("^%s+", ""):gsub("%s+$", "")
    if text == "" then return nil end
    return text:sub(1, 18)
end

local function CleanColor(c, i)
    if type(c) == "table" and type(c.r) == "number" and type(c.g) == "number" and type(c.b) == "number" then
        local function In(v) return math.max(0, math.min(1, v)) end
        return { r = In(c.r), g = In(c.g), b = In(c.b) }
    end
    return ColorAt(i)
end

local function ValidMax(n)
    return type(n) == "number" and n % 1 == 0 and n >= 2 and n <= 9999
end

-- The list as it is kept, first priority first, with whatever can't be used
-- taken out.
-- It is asked for with every drop that was rolled for, so a list that has been
-- gone through once is taken as it is (NS.rollTypesOK): what changes one below
-- checks what it writes. Another table, or another number of lines, is gone
-- through again.
local function Stored()
    local kept = db.rollTypes
    if kept and kept == NS.rollTypesOK and #kept == NS.rollTypesN then return kept end
    local out, seen = {}, {}
    for _, t in ipairs(type(db.rollTypes) == "table" and db.rollTypes or {}) do
        local max = type(t) == "table" and tonumber(t.max) or nil
        local label = type(t) == "table" and CleanLabel(t.label) or nil
        if ValidMax(max) and label and not seen[max] and #out < TYPE_MAX then
            seen[max] = true
            local off = t.off
            if off == nil then off = OffByName(label) end
            out[#out + 1] = { max = max, label = label, color = CleanColor(t.color, #out + 1), off = off and true or false }
        end
    end
    if #out == 0 then out = DefaultTypes() end
    db.rollTypes = out
    NS.rollTypesOK, NS.rollTypesN = out, #out
    return out
end

-- For the settings: the list itself.
function NS.RollTypeRows() return Stored() end

-- For a roll: first priority first.
function NS.RollTypes()
    local out = {}
    for i, t in ipairs(Stored()) do out[i] = { max = t.max, label = t.label, color = t.color, off = t.off } end
    return out
end

local function TypeLabel(types, max)
    for _, t in ipairs(types or {}) do
        if t.max == max then return t.label end
    end
    return nil
end

-- What a log entry's pick says: the roll type's name ("ms" and "os" are how
-- 0.32 and 0.33 wrote it).
function NS.RollPickLabel(pick)
    local old = OLD_PICK[pick]
    return old and old[1] or pick
end

-- The roll type a drop was won on, as the settings have it now. Nil when it
-- wasn't won on a loot master's roll, or that type is no longer listed.
function NS.RollTypeOf(e)
    if not (db and e.how == "roll" and e.pick) then return nil end
    local label = NS.RollPickLabel(e.pick)
    for _, t in ipairs(Stored()) do
        if t.label == label then return t end
    end
    return nil
end

-- Changes line i: its number, its name, or both (nil = leave it). False and
-- the reason when it can't be.
function NS.SetRollType(i, max, label)
    local rows = Stored()
    local t = rows[i]
    if not t then return false end
    if max ~= nil and max ~= t.max then
        if not ValidMax(max) then return false, "a /roll number is a whole number from 2 to 9999." end
        local taken = TypeLabel(rows, max)
        if taken then return false, ("/roll %d already stands for %s."):format(max, taken) end
        t.max = max
    end
    if label ~= nil then
        label = CleanLabel(label)
        if not label then return false, "a roll type needs a name." end
        t.label = label
    end
    NS.Changed()
    return true
end

-- Whether line i is for off spec loot.
function NS.SetRollTypeOff(i, off)
    local t = Stored()[i]
    if not t then return false end
    t.off = off and true or false
    NS.Changed()
    return true
end

-- A new line at the bottom, on the number under the lowest there is.
function NS.AddRollType()
    local rows = Stored()
    if #rows >= TYPE_MAX then return false, ("there can be %d roll types at most."):format(TYPE_MAX) end
    local max = 10000
    for _, t in ipairs(rows) do max = math.min(max, t.max) end
    max = max - 1
    if max < 2 then return false, "there is no number left under the lowest one." end
    rows[#rows + 1] = { max = max, label = "New roll", color = ColorAt(#rows + 1), off = false }
    NS.Changed()
    return true
end

-- Moves a roll type to another place in the priority; the ones between move
-- one along. False when it is there already.
function NS.MoveRollTypeTo(i, place)
    local rows = Stored()
    place = math.max(1, math.min(#rows, math.floor(tonumber(place) or 0)))
    if not rows[i] or i == place then return false end
    table.insert(rows, place, table.remove(rows, i))
    NS.Changed()
    return true
end

function NS.RemoveRollType(i)
    local rows = Stored()
    if not rows[i] then return false end
    if #rows == 1 then return false, "a roll needs at least one roll type." end
    table.remove(rows, i)
    NS.Changed()
    return true
end

-- Back to main spec on 100 and off spec on 99.
function NS.ResetRollTypes()
    db.rollTypes = nil
    Stored()
    NS.Changed()
end

-- For the addon message: "100=Main spec;99=Off spec".
local function EncodeTypes(types)
    local parts = {}
    for i, t in ipairs(types) do parts[i] = t.max .. "=" .. t.label end
    return table.concat(parts, ";")
end

local function DecodeTypes(text)
    local out, seen = {}, {}
    for part in (tostring(text or "") .. ";"):gmatch("(.-);") do
        local max, label = part:match("^(%d+)=(.+)$")
        max, label = tonumber(max), CleanLabel(label)
        if ValidMax(max) and label and not seen[max] and #out < TYPE_MAX then
            seen[max] = true
            out[#out + 1] = { max = max, label = label }
        end
    end
    return #out > 0 and out or nil
end

---------------------------------------------------------
--  SECTION: Who is here
---------------------------------------------------------
-- A name as the game gives it in a roll or an addon message, as the name the
-- group has that player under: Forever's characters have two names, and not
-- every message carries both.
local function Resolve(raw)
    local name = NS.Name(raw)
    -- with both names there is nothing to find out
    if not name or name:find(" ", 1, true) then return name end
    -- who in this list it is; nil when nobody is
    local function In(roster)
        if roster[name] ~= nil then return name end
        local hit, n = nil, 0
        for full in pairs(roster) do
            if full:match("^(%S+)") == name then hit, n = full, n + 1 end
        end
        if n == 0 then return nil end
        return n == 1 and hit or name
    end
    -- the group as last read (GROUP_ROSTER_UPDATE keeps it up to date), and
    -- read again only for a name that isn't in it
    return In(NS.Roster()) or In(NS.ReadRoster()) or name
end

local function UnitOf(name)
    local function Is(unit) return NS.UnitFull(unit) == name end
    if Is("player") then return "player" end
    if InRaid() then
        for i = 1, 40 do
            if Is("raid" .. i) then return "raid" .. i end
        end
    else
        for i = 1, 4 do
            if Is("party" .. i) then return "party" .. i end
        end
    end
    return nil
end

-- Whether this character is the group's master looter.
function NS.IAmLootMaster()
    local fn = GetLootMethod or (C_PartyInfo and C_PartyInfo.GetLootMethod)
    if type(fn) ~= "function" then return false end
    local ok, method, partyMaster, raidMaster = pcall(fn)
    if not ok then return false end
    method, partyMaster, raidMaster = Plain(method), Plain(partyMaster), Plain(raidMaster)
    if not (method == "master" or method == 2) then return false end
    if partyMaster == 0 then return true end
    if type(raidMaster) == "number" and raidMaster > 0 and UnitIsUnit then
        local okU, same = pcall(UnitIsUnit, "raid" .. raidMaster, "player")
        return okU and Plain(same) and true or false
    end
    return false
end

---------------------------------------------------------
--  SECTION: The list
---------------------------------------------------------
-- An item of the list:
--   id, item, link, q, n, t = when it was looted, from = "Lucifron" or "Trash"
--   rolls  = { { name, pick, n } } of the last roll, best first; passed = { names }
--   winner, pick, roll, de, given   who it goes to and why
-- When it is given to someone, the rolls and the passes go on its log entry
-- too (e.rolls, e.passed): the loot's tooltip in the grid shows them.
--   test   a made-up one: nothing of it is sent, traded or logged
--   was    for a drop put on the list from the log (NS.RollFromLog): how the
--          log had it, put back when the decision is taken back
--   holder who has the item, when that isn't this character: the one group
--          loot gave it to. Once they have traded it back and it is in these
--          bags there is no holder any more (Holder), and the item is traded
--          out like any other of the list.
-- The list is this character's (LootLedgerCharDB): its items are in this
-- character's bags. Up to 0.91.1 it was one list for the account (db.pending),
-- and a second character saw the first one's items as "not in bags". What
-- that list still holds goes to the character it belongs to the first time
-- each logs in: the one whose session the drop is in. An item with no drop to
-- go by goes to the character that finds it.
function NS.ClaimPending(items)
    local me = NS.UnitFull("player")
    if not me then return end -- too early to say who this is
    NS.pendingClaimed = true
    local old = db.pending
    if type(old) ~= "table" then
        db.pending = nil
        return
    end
    local owner = {}
    for _, run in ipairs(NS.AllRuns()) do
        for _, e in ipairs(run.loot) do
            if e.pid then owner[e.pid] = run.char end
        end
    end
    local rest = {}
    for _, p in ipairs(old) do
        local who = owner[p.id]
        if who and who ~= me then rest[#rest + 1] = p else items[#items + 1] = p end
    end
    db.pending = #rest > 0 and rest or nil
end

local function Items()
    local own = NS.cdb
    local items = own.pending
    if type(items) ~= "table" then
        items = {}
        own.pending = items
    end
    if not NS.pendingClaimed then NS.ClaimPending(items) end
    if not own.heldMarked and NS.MarkHeld and NS.MarkHeld(items) then own.heldMarked = true end
    return items
end
function NS.Pending() return Items() end

local function AddItem(fields)
    db.pendingSeq = (db.pendingSeq or 0) + 1
    fields.id = db.pendingSeq
    fields.t = fields.t or NS.Now()
    local items = Items()
    items[#items + 1] = fields
    if list and not list.selected then list.selected = fields end
    NS.Changed()
    return fields
end

local function EntryOf(p)
    if p.test then return nil end
    local runs = NS.AllRuns()
    for i = #runs, 1, -1 do
        for _, e in ipairs(runs[i].loot) do
            if e.pid == p.id then return e, runs[i] end
        end
    end
    return nil
end

-- Up to 0.101 an item waiting on the list was written down as the loot
-- master's own loot. Once for each character: what is on the list and not
-- decided yet is held (NS.IsHeld). Returns false while it is too early to
-- say who this character is.
function NS.MarkHeld(items)
    local me = NS.UnitFull("player")
    if not me then return false end
    for _, p in ipairs(items) do
        if not (p.test or p.winner or p.was or p.holder) then
            local e = EntryOf(p)
            if e and e.to == me and e.how == "ml" then e.held = true end
        end
    end
    return true
end

local function Remove(p)
    local items = Items()
    for i, x in ipairs(items) do
        if x == p then table.remove(items, i) break end
    end
    if list and list.selected == p then list.selected = items[1] end
    NS.Changed()
end

-- From Capture.lua, right after a drop this character received was written down.
function NS.NoteMasterLoot(run, e)
    if not db or e.to ~= NS.Me() or e.how ~= "ml" or not NS.IAmLootMaster() then return end
    local p = AddItem({ item = e.item, link = e.link, q = e.q, n = e.n, t = e.t, from = NS.SourceText(run, e) })
    e.pid = p.id
    -- held to be handed out: not the disenchanter's until it is sent there
    if e.tag == "de" then e.tag = nil end
    if db.masterPinAuto and NS.ShowMasterPin then NS.ShowMasterPin(true) end
end

---------------------------------------------------------
--  SECTION: Bags and the trade time
---------------------------------------------------------
local function BagCall(name, ...)
    local fn = (C_Container and C_Container[name]) or _G[name]
    if type(fn) ~= "function" then return nil end
    local ok, a = pcall(fn, ...)
    return ok and Plain(a) or nil
end

-- The bag and slot of the nth item of this ID. skip = { "bag:slot" = true }.
local function FindInBags(itemID, skip)
    for bag = 0, 4 do
        local slots = BagCall("GetContainerNumSlots", bag)
        for slot = 1, type(slots) == "number" and slots or 0 do
            if BagCall("GetContainerItemID", bag, slot) == itemID and not (skip and skip[bag .. ":" .. slot]) then
                return bag, slot
            end
        end
    end
    return nil
end

local function CountInBags(itemID)
    local n = 0
    for bag = 0, 4 do
        local slots = BagCall("GetContainerNumSlots", bag)
        for slot = 1, type(slots) == "number" and slots or 0 do
            if BagCall("GetContainerItemID", bag, slot) == itemID then n = n + 1 end
        end
    end
    return n
end

-- Who has an item that was put on the list from the log, or nil when it is
-- this character's to trade. The holder gave it back when these bags hold one
-- more of it than the list's other items of that kind account for.
local function Holder(p)
    if not p.holder or p.test then return nil end
    local mine = 0
    for _, x in ipairs(Items()) do
        if x ~= p and x.item == p.item and not x.test and not x.holder then mine = mine + 1 end
    end
    if CountInBags(p.item) > mine then p.holder = nil end
    return p.holder
end

local scan
local function TipLines(bag, slot)
    local out = {}
    if C_TooltipInfo and C_TooltipInfo.GetBagItem then
        local ok, data = pcall(C_TooltipInfo.GetBagItem, bag, slot)
        if ok and type(data) == "table" and type(data.lines) == "table" then
            for _, line in ipairs(data.lines) do
                local text = type(line) == "table" and Plain(line.leftText)
                if type(text) == "string" then out[#out + 1] = text end
            end
            return out
        end
    end
    scan = scan or CreateFrame("GameTooltip", "LootLedgerScanTip", nil, "GameTooltipTemplate")
    local ok = pcall(function()
        scan:SetOwner(UIParent, "ANCHOR_NONE")
        scan:ClearLines()
        scan:SetBagItem(bag, slot)
    end)
    if not ok then return out end
    for i = 1, tonumber(scan:NumLines()) or 0 do
        local fs = _G["LootLedgerScanTipTextLeft" .. i]
        local text = fs and Plain(fs:GetText())
        if type(text) == "string" then out[#out + 1] = text end
    end
    return out
end

-- "1 hour 52 min" as seconds; nil when nothing in it reads as a time.
local function Seconds(text)
    local total, any = 0, false
    for n, unit in text:gmatch("(%d+)%s*(%a+)") do
        local per = ({ d = 86400, h = 3600, m = 60, s = 1 })[unit:sub(1, 1):lower()]
        if per then total, any = total + tonumber(n) * per, true end
    end
    return any and total or nil
end
NS.TradeSeconds = Seconds

local tradePattern
local function TradePattern()
    if tradePattern == nil then
        local fmt = rawget(_G, "BIND_TRADE_TIME_REMAINING")
        tradePattern = type(fmt) == "string"
            and fmt:gsub("[%^%$%(%)%.%[%]%*%+%-%?]", "%%%0"):gsub("%%s", "(.+)") or false
    end
    return tradePattern
end

-- How long the item can still be traded: seconds, and whether that was read
-- from the item itself (true) or is 2 hours from when it was looted (false).
-- nil when the item is in the bags and says nothing of a time: it isn't bound.
local left = {} -- id -> { at, secs, exact, inBags }
local function TradeLeft(p)
    if p.test then return math.max(0, (p.testLeft or TRADE_WINDOW) - (NS.Now() - p.t)), true, true end
    local c = left[p.id]
    if c and Clock() - c.at < 5 then return c.secs, c.exact, c.inBags end
    local secs, exact = math.max(0, p.t + TRADE_WINDOW - NS.Now()), false
    -- with somebody else: 2 hours from when it was looted is all there is to go by
    if Holder(p) then return secs, false, false end
    local bag, slot = FindInBags(p.item)
    if bag then
        local pattern, lines, found = TradePattern(), TipLines(bag, slot), false
        for _, line in ipairs(lines) do
            local rest = pattern and line:match(pattern)
            local s = rest and Seconds(rest)
            if s then secs, exact, found = s, true, true end
        end
        -- its tooltip was read and has no such line: it can be traded for good
        if pattern and not found and #lines > 0 then secs, exact = nil, true end
    end
    -- not kept while it isn't in the bags: a drop takes a moment to arrive there
    left[p.id] = bag and { at = Clock(), secs = secs, exact = exact, inBags = true } or nil
    return secs, exact, bag ~= nil
end

local function TimeText(p)
    local secs, exact, inBags = TradeLeft(p)
    if not inBags and not Holder(p) then return "|cff808080not in bags|r" end
    if not secs then return "|cff808080no limit|r" end
    local text
    if secs >= 3600 then
        text = ("%d h %02d m"):format(math.floor(secs / 3600), math.floor(secs % 3600 / 60))
    elseif secs >= 60 then
        text = ("%d m"):format(math.floor(secs / 60))
    else
        text = ("%d s"):format(secs)
    end
    if not exact then text = "~" .. text end
    local hex = secs < 600 and "ffff5555" or (secs < 1800 and "ffff9933" or "ffffffff")
    return "|c" .. hex .. text .. "|r"
end
NS.TradeTimeText = TimeText

---------------------------------------------------------
--  SECTION: Talking to the group
---------------------------------------------------------
local function Send(...)
    if not Grouped() then return end
    local fn = (C_ChatInfo and C_ChatInfo.SendAddonMessage) or SendAddonMessage
    if type(fn) ~= "function" then return end
    pcall(fn, PREFIX, table.concat({ PROTO, ... }, "\t"), InRaid() and "RAID" or "PARTY")
end

local function IAm(fn)
    if type(fn) ~= "function" then return false end
    local ok, v = pcall(fn, "player")
    return (ok and Plain(v)) and true or false
end

-- A raid warning is the raid leader's and the assistants' to send.
local function CanWarn()
    return InRaid() and (IAm(UnitIsGroupLeader) or IAm(UnitIsGroupAssistant))
end

-- warn: as a raid warning (its sound, the line across the screen) when this
-- character can send one; in group chat like the rest when it can't.
local function Announce(text, warn)
    if not (db.rollAnnounce and Grouped() and SendChatMessage) then return end
    local channel = InRaid() and "RAID" or "PARTY"
    if warn and CanWarn() then channel = "RAID_WARNING" end
    pcall(SendChatMessage, text, channel)
end

-- The raid marker tags as the chat window draws them, by the game's own call.
local function Icons(text)
    local fn = (C_ChatInfo and C_ChatInfo.ReplaceIconAndGroupExpressions) or ChatFrame_ReplaceIconAndGroupExpressions
    if type(fn) ~= "function" then return text end
    local ok, out = pcall(fn, text)
    return (ok and type(out) == "string") and out or text
end

-- The chat windows (tabs) set to show a kind of chat, "RAID" or
-- "RAID_WARNING", as each tab's own settings have it. The main one when that
-- can't be read.
local function ChatWindows(kind)
    local out = {}
    for i = 1, tonumber(NUM_CHAT_WINDOWS) or 10 do
        local frame = _G["ChatFrame" .. i]
        if type(frame) == "table" and frame.AddMessage then
            local groups = {}
            if type(GetChatWindowMessages) == "function" then
                pcall(function() groups = { GetChatWindowMessages(i) } end)
            end
            local has = false
            for _, list in ipairs({ groups, type(frame.messageTypeList) == "table" and frame.messageTypeList or {} }) do
                for _, group in ipairs(list) do
                    if group == kind then has = true end
                end
            end
            if has then out[#out + 1] = frame end
        end
    end
    if #out == 0 and DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then out[1] = DEFAULT_CHAT_FRAME end
    return out
end

-- A test roll's lines are sent nowhere. They are shown on this screen only,
-- the way a raid would get them: a line in raid chat's colour in every chat
-- tab that shows raid chat, and for a warning the raid warning frame and its
-- sound too.
local function Preview(text, warn)
    if not db.rollAnnounce then return end
    local kind = warn and "RAID_WARNING" or "RAID"
    local info = (type(ChatTypeInfo) == "table" and ChatTypeInfo[kind]) or (warn and { r = 1, g = 0.28, b = 0 } or { r = 1, g = 0.5, b = 0 })
    local shown = Icons(text)
    local line = ("[%s] [%s]: %s"):format(warn and "Raid Warning" or "Raid", NS.Me(), shown)
    for _, chat in ipairs(ChatWindows(kind)) do
        pcall(chat.AddMessage, chat, line, info.r, info.g, info.b)
    end
    if not warn then return end
    if RaidNotice_AddMessage and RaidWarningFrame then pcall(RaidNotice_AddMessage, RaidWarningFrame, shown, info) end
    if PlaySound and SOUNDKIT and SOUNDKIT.RAID_WARNING then pcall(PlaySound, SOUNDKIT.RAID_WARNING) end
end

-- A line of a roll: said to the group, or for a test roll shown here.
local function Say(s, text, warn)
    if s.test then Preview(text, warn) else Announce(text, warn) end
end

local function LinkOf(p)
    return NS.ItemLink({ item = p.item, link = p.link, q = p.q })
end

-- What group chat is told about a roll: a header line with the item, how to
-- roll, each of the last seconds, and a closing line with the highest roll.
-- Three of them are raid warnings, for the sound: the header, the first line
-- of the countdown and the closing line. Rows of dashes set the start and the
-- close apart from the rest of the chat.
-- Chat sent to other players can't carry colour. What it can carry is the
-- item's link and the raid marker tags ({rt1} is the star, {rt7} the cross),
-- which every player's chat window draws as the marker's icon.
local MARK_OPEN, MARK_CLOSED = "{rt1}", "{rt7}"
local CHAT_MAX = 250
local RULE = ("-"):rep(40)
NS.CHAT_RULE = RULE
NS.GroupSay = Announce -- the death roll's lines go the same way

function NS.RollCountItems()
    local out = {}
    for i, n in ipairs(NS.ROLL_COUNTS) do out[i] = { value = n, label = n == 0 and "Off" or (n .. " seconds") } end
    return out
end

local function AnnounceStart(s)
    local how = {}
    for i, t in ipairs(s.types) do how[i] = ("/roll %d for %s"):format(t.max, t.label) end
    Say(s, RULE)
    -- a test roll with the group (s.live) says so, for those without the addon
    Say(s, ("%s %sROLL: %s %s"):format(MARK_OPEN, s.live and "TEST " or "", s.link, MARK_OPEN), true)
    local text = ("%s. %d seconds to roll."):format(table.concat(how, ", "), s.secs)
    if #text <= CHAT_MAX then
        Say(s, text)
    else -- too long for one chat line
        Say(s, table.concat(how, ", ") .. ".")
        Say(s, ("%d seconds to roll."):format(s.secs))
    end
    Say(s, RULE)
end

local function AnnounceLeft(s, n, warn)
    Say(s, n == 1 and "1 second left to roll." or (n .. " seconds left to roll."), warn)
end

-- ranked: the rolls, best first. Players level at the top are all named.
local function AnnounceEnd(s, ranked)
    local top, result = ranked[1], "Nobody rolled."
    if top then
        local names = {}
        for _, r in ipairs(ranked) do
            if r.hi ~= top.hi or r.n ~= top.n then break end
            names[#names + 1] = r.name
        end
        result = ("%s: %s (%s, %d)."):format(#names > 1 and "Tie" or "Highest", table.concat(names, ", "), top.pick, top.n)
    end
    local head = ("%s %sROLL CLOSED: %s."):format(MARK_CLOSED, s.live and "TEST " or "", s.link)
    Say(s, RULE)
    if #head + 1 + #result <= CHAT_MAX then
        Say(s, head .. " " .. result, true)
    else
        Say(s, head, true)
        Say(s, result)
    end
    Say(s, RULE)
end

---------------------------------------------------------
--  SECTION: Naming who gets it
---------------------------------------------------------
local function Why(p)
    if p.de then return "to disenchant" end
    if p.roll then return ("%s, rolled %d"):format(p.pick or "roll", p.roll) end
    return "given by the loot master"
end

local function Done(p, how)
    Remove(p)
    NS.Print(("%s: %s%s."):format(LinkOf(p), how, p.test and " (test)" or ""))
end

-- opts: pick and roll for a roll's winner; de for the disenchanter; neither
-- for one given by hand.
function NS.RollAward(p, name, opts)
    opts = opts or {}
    if not name then return end
    p.winner, p.pick, p.roll, p.de = name, opts.pick, opts.roll, opts.de and true or nil
    p.open = nil -- decided: its rolls fold away
    local e, run = EntryOf(p)
    if e then
        e.to, e.cls, e.moved = name, NS.ClassOf(name), nil
        e.how, e.roll, e.pick = opts.roll and "roll" or "ml", opts.roll, opts.pick
        e.held = nil -- decided: it is somebody's now
        -- the roll it was decided on, for the loot's tooltip
        e.rolls, e.passed = nil, nil
        if type(p.rolls) == "table" and #p.rolls > 0 then
            e.rolls = {}
            for i, r in ipairs(p.rolls) do e.rolls[i] = { name = r.name, pick = r.pick, n = r.n } end
        end
        if type(p.passed) == "table" and #p.passed > 0 then
            e.passed = {}
            for i, name in ipairs(p.passed) do e.passed[i] = name end
        end
        -- "de" only when sent there; a trash drop for the trash holder keeps its mark
        e.tag = opts.de and "de" or (NS.TagFor(run, e) == "bank" and "bank" or nil)
    end
    local holder = Holder(p)
    if not p.test then
        if holder and holder ~= name then
            Announce(("%s goes to %s (%s). %s has it: please trade it."):format(LinkOf(p), name, Why(p), holder))
        else
            Announce(("%s goes to %s (%s)."):format(LinkOf(p), name, Why(p)))
        end
    end
    if name == (holder or NS.Me()) then
        -- it is where it goes: nothing left to hand out
        Done(p, name == NS.Me() and ("yours (" .. Why(p) .. ")") or ("stays with " .. name .. " (" .. Why(p) .. ")"))
    elseif holder then
        NS.Print(("%s goes to %s (%s). %s has it: they trade it, or give it back to you to trade."):format(LinkOf(p), name, Why(p), holder))
    else
        NS.Print(("%s goes to %s (%s). Trade it when you can."):format(LinkOf(p), name, Why(p)))
    end
    NS.Changed()
end

-- Takes the decision back: the item is the loot master's again.
function NS.RollUnaward(p)
    if not p.winner then return end
    p.winner, p.pick, p.roll, p.de = nil, nil, nil, nil
    local e, run = EntryOf(p)
    local w = p.was
    if e and w then
        -- put on the list from the log: as the log had it
        e.to, e.cls, e.moved = w.to, w.cls, w.moved
        e.how, e.roll, e.pick, e.tag = w.how, w.roll, w.pick, w.tag
        e.rolls, e.passed = w.rolls, w.passed
        e.held = w.held
    elseif e then
        e.to, e.cls, e.moved = NS.Me(), NS.ClassOf(NS.Me()), nil
        e.how, e.roll, e.pick = "ml", nil, nil
        e.held = true -- with the loot master to be handed out again
        e.rolls, e.passed = nil, nil
        e.tag = NS.TagFor(run, e) == "bank" and "bank" or nil
    end
    NS.Changed()
end

-- A drop of the log goes back on the list, from the drop's menu (History.lua):
-- one that group loot handed out, or one decided earlier, to be decided again
-- here (a roll, Give, the disenchanter). The pinned list opens with it. The
-- log keeps who has it until a winner is named, and then follows that.
-- Returns the list's item, and whether it was on the list already.
function NS.ListFromLog(run, e)
    if not (db and run and e and e.item) then return nil end
    local p, was
    for _, x in ipairs(Items()) do
        if e.pid and x.id == e.pid and not x.test then p, was = x, true break end
    end
    if not p then
        p = AddItem({ item = e.item, link = e.link, q = e.q, n = e.n, t = e.t, from = NS.SourceText(run, e),
            holder = (e.to and e.to ~= NS.Me()) and e.to or nil,
            was = { to = e.to, cls = e.cls, moved = e.moved, how = e.how, roll = e.roll, pick = e.pick, tag = e.tag,
                rolls = e.rolls, passed = e.passed, held = e.held } })
        e.pid = p.id
    end
    if list then list.selected = p end
    if NS.ShowMasterPin then NS.ShowMasterPin(true) end
    Refresh()
    return p, was or false
end

-- The same, and its roll starts at once.
function NS.RollFromLog(run, e)
    if not (db and run and e and e.item) then return false end
    if session then
        NS.Print("a roll is already open. End it first.")
        return false
    end
    if not Grouped() then
        NS.Print("you aren't in a group: a roll needs one.")
        return false
    end
    local p = NS.ListFromLog(run, e)
    return p and NS.StartRoll(p) or false
end

-- A drop on this list was given to a player by hand in the log (History.lua):
-- the list follows, with nothing said to the group. Given to the loot master,
-- it is undecided again.
function NS.RollMoved(e, name)
    if not e.pid then return end
    for _, p in ipairs(Items()) do
        if p.id == e.pid and not p.test then
            if name == (Holder(p) or NS.Me()) then
                p.winner, p.pick, p.roll, p.de = nil, nil, nil, nil
                -- held again, unless the log had it as that player's own
                if p.was then e.held = p.was.held else e.held = true end
            else
                p.winner, p.pick, p.roll, p.de = name, nil, nil, (e.tag == "de") or nil
                p.open = nil
            end
            return
        end
    end
end

-- Who an item's group sends things to for disenchanting.
local function DisenchanterFor(p)
    local _, run = EntryOf(p)
    local g = (run and NS.Group(run.group)) or NS.ActiveGroup()
    return g and g.de or nil
end

function NS.RollSendToDE(p)
    local name = DisenchanterFor(p)
    if not name and p.test then name = "Tessa Quillfeather" end
    if not name then
        NS.Print("this group has no disenchanter. Set one in a player's menu on the Groups tab.")
        return
    end
    NS.RollAward(p, name, { de = true })
end

---------------------------------------------------------
--  SECTION: What a player has on
---------------------------------------------------------
-- Next to a roll, the pinned list shows what that player wears where the item
-- would go, to judge the upgrade; a trade shows it for what is being handed
-- over. It is known in three ways:
--   the loot master's own gear is read directly;
--   a roller who has LootLedger sends theirs with the roll ("G"), and it is
--     kept on the item: p.gear[name] = the links, in the order of the slots;
--   anyone else is inspected, and all of what they wear is kept:
--     db.gear[name] = { t = when, [slot] = link }.
-- The game only allows an inspect of a player close by, and one at a time, so
-- it isn't done for every roll. During a raid group's session every player in
-- the party or raid is inspected once a day (NS.Night), one every few
-- seconds, out of combat and while this player's own inspect window is shut.
-- A roller who wasn't seen today is inspected for the roll, and the player a
-- trade is opened with is inspected again when a worn item goes in the window.
local SLOTS = {
    INVTYPE_HEAD = { 1 }, INVTYPE_NECK = { 2 }, INVTYPE_SHOULDER = { 3 }, INVTYPE_CHEST = { 5 }, INVTYPE_ROBE = { 5 },
    INVTYPE_WAIST = { 6 }, INVTYPE_LEGS = { 7 }, INVTYPE_FEET = { 8 }, INVTYPE_WRIST = { 9 }, INVTYPE_HAND = { 10 },
    INVTYPE_FINGER = { 11, 12 }, INVTYPE_TRINKET = { 13, 14 }, INVTYPE_CLOAK = { 15 },
    INVTYPE_WEAPON = { 16, 17 }, INVTYPE_2HWEAPON = { 16, 17 }, INVTYPE_WEAPONMAINHAND = { 16 },
    INVTYPE_WEAPONOFFHAND = { 17 }, INVTYPE_SHIELD = { 17 }, INVTYPE_HOLDABLE = { 17 },
    INVTYPE_RANGED = { 18 }, INVTYPE_RANGEDRIGHT = { 18 }, INVTYPE_THROWN = { 18 }, INVTYPE_RELIC = { 18 },
}
-- what an inspect keeps: every slot but the shirt and the tabard
local SCAN_SLOTS = { 1, 2, 3, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18 }
-- seconds: between two of the daily inspects, between two of a scan started
-- by hand, before a player who gave no answer is tried again, and how long
-- what a player wore is kept
local SCAN_EVERY, SCAN_FAST, SCAN_RETRY, SCAN_KEEP = 3, 1.5, 60, 30 * 86400

-- The inventory slots an item goes in; nil for one that isn't worn.
local function SlotsOf(itemID)
    local fn = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    if type(fn) ~= "function" or not itemID then return nil end
    local ok, _, _, _, loc = pcall(fn, itemID)
    loc = ok and Plain(loc)
    return type(loc) == "string" and SLOTS[loc] or nil
end

local gearIn = {} -- "G" messages that are still short of their n
-- The inspects. queue: the names to inspect next, asked for by a roll or a
-- trade; asked[name]: in that queue; soon[name]: a roll is giving their own
-- LootLedger a moment first; job: the inspect in progress { name, unit, guid,
-- reads, pass }; tried[name]: when (Clock) an inspect of them last got nothing.
-- pass: the scan started by hand, while it runs: { left = { [name] = true },
-- n = how many players it began with, got = how many were read, missed = { names } }.
local looks = { queue = {}, asked = {}, soon = {}, tried = {} }
local NextLook

local function Yes(fn, ...)
    if type(fn) ~= "function" then return false end
    local ok, v = pcall(fn, ...)
    return (ok and Plain(v)) and true or false
end

-- A time of today as the hour, an older one as the day.
local function When(t)
    if NS.Night(t) == NS.Night() then return date("%H:%M", t) end
    return date("%d %b", t)
end

-- One slot of a unit: its link. For an item the game knows but has no link
-- for yet: "item:ID" and true.
local function SlotLink(unit, slot)
    if type(GetInventoryItemLink) == "function" then
        local ok, link = pcall(GetInventoryItemLink, unit, slot)
        link = ok and Plain(link) or nil
        if type(link) == "string" and NS.ItemID(link) then return link end
    end
    if type(GetInventoryItemID) == "function" then
        local ok, id = pcall(GetInventoryItemID, unit, slot)
        id = ok and Plain(id) or nil
        if type(id) == "number" and id > 0 then return "item:" .. id, true end
    end
    return nil
end

-- What a unit has on in these slots: { [slot] = link }, and whether a link is
-- still to come.
local function ReadSlots(unit, slots)
    local got, short = {}, false
    for _, slot in ipairs(slots) do
        local link, bare = SlotLink(unit, slot)
        got[slot] = link
        if bare then short = true end
    end
    return got, short
end

-- The same as a list, in the order of the slots.
local function Worn(unit, slots)
    local got = ReadSlots(unit, slots)
    local list = {}
    for _, slot in ipairs(slots) do
        if got[slot] then list[#list + 1] = got[slot] end
    end
    return list
end

local function Scans()
    if type(db.gear) ~= "table" then db.gear = {} end
    return db.gear
end

-- What an inspect of name last read, or nil.
local function ScanOf(name)
    local scan = name and Scans()[name]
    return (type(scan) == "table" and type(scan.t) == "number") and scan or nil
end

local function SeenToday(name)
    local scan = ScanOf(name)
    return (scan and NS.Night(scan.t) == NS.Night()) and true or false
end

local function GearChanged()
    Refresh()
    if NS.TradeGearRefresh then NS.TradeGearRefresh() end
    if NS.GearUIRefresh then NS.GearUIRefresh() end
end

-- Sent with a roll, or the loot master's own: kept on the item.
local function StoreGear(p, name, links)
    p.gear = type(p.gear) == "table" and p.gear or {}
    p.gear[name] = links
    Refresh()
end

local function ForgetGear(p)
    p.gear = nil
end

-- "wait" while an inspect of name is on its way, else "none".
local function LookState(name)
    if looks.asked[name] or looks.soon[name] or (looks.job and looks.job.name == name) then return "wait" end
    return "none"
end

-- What name has on where the item goes: the links (none = nothing on) and
-- when they were read (nil for sent ones); "wait" or "none" when there is
-- nothing to show; nil when the item isn't one that is worn.
-- sent: the links their own LootLedger gave, when it did.
local function GearFor(itemID, name, sent)
    local slots = SlotsOf(itemID)
    if not slots then return nil end
    if sent then return sent end
    local scan = ScanOf(name)
    if not scan then return LookState(name) end
    local list = {}
    for _, slot in ipairs(slots) do
        if type(scan[slot]) == "string" then list[#list + 1] = scan[slot] end
    end
    return list, scan.t
end

-- For a roll's line.
local function GearOf(p, name)
    return GearFor(p.item, name, type(p.gear) == "table" and p.gear[name] or nil)
end

-- The unit to inspect name by: in the group, the other side of a trade, or the target.
local function LookUnit(name)
    local unit = UnitOf(name)
    if unit then return unit end
    if NS.UnitFull("NPC") == name then return "NPC" end
    if NS.UnitFull("target") == name then return "target" end
    return nil
end

local function CanLook(unit)
    return (unit and type(NotifyInspect) == "function" and Yes(UnitIsVisible, unit) and Yes(CanInspect, unit)) and true or false
end

-- Within inspect range, as far as the game says. When it doesn't say, the
-- inspect is tried.
local function Near(unit)
    if type(CheckInteractDistance) ~= "function" then return true end
    local ok, v = pcall(CheckInteractDistance, unit, 1)
    if not ok or (issecretvalue and issecretvalue(v)) then return true end
    return v and true or false
end

-- No inspect is started in combat, or while this player has the game's own
-- inspect window open: that one is theirs.
local function LookBlocked()
    if InCombatLockdown and InCombatLockdown() then return true end
    local f = rawget(_G, "InspectFrame")
    if type(f) ~= "table" or type(f.IsShown) ~= "function" then return false end
    local ok, shown = pcall(f.IsShown, f)
    return (ok and shown) and true or false
end

-- got: { [slot] = link }, or nil for an inspect that came to nothing.
local function LookDone(job, got)
    if looks.job ~= job then return end
    looks.job = nil
    if ClearInspectPlayer and not LookBlocked() then pcall(ClearInspectPlayer) end
    if got then
        got.t = NS.Now()
        Scans()[job.name] = got
        looks.tried[job.name] = nil
    else
        looks.tried[job.name] = Clock()
    end
    local pass = job.pass
    if pass then
        if got then pass.got = pass.got + 1 else pass.missed[#pass.missed + 1] = job.name end
    end
    GearChanged()
    NextLook()
end

-- The game has answered. A link it doesn't have yet (or nothing at all) is
-- read again a few times before what there is gets kept.
local function ReadLook(job)
    if looks.job ~= job then return end
    if NS.UnitFull(job.unit) ~= job.name then return LookDone(job, nil) end
    local got, short = ReadSlots(job.unit, SCAN_SLOTS)
    job.reads = (job.reads or 0) + 1
    if (short or next(got) == nil) and job.reads < 4 then
        return After(0.4, function() ReadLook(job) end)
    end
    LookDone(job, got)
end

-- pass: the scan by hand this inspect is part of, if it is.
local function StartLook(name, unit, pass)
    local ok, guid = pcall(UnitGUID, unit)
    local job = { name = name, unit = unit, guid = ok and Plain(guid) or nil, pass = pass }
    looks.job = job
    pcall(NotifyInspect, unit)
    -- no answer: out of range after all. Once it has answered, ReadLook ends it.
    After(3, function()
        if not job.reads then LookDone(job, nil) end
    end)
end

local function OnInspectReady(guid)
    local job = looks.job
    if not job or job.reads then return end
    guid = Plain(guid)
    if job.guid and guid and guid ~= job.guid then return end
    ReadLook(job)
end

-- The next inspect that was asked for.
function NextLook()
    if looks.job or LookBlocked() then return end
    local name = table.remove(looks.queue, 1)
    if not name then return end
    looks.asked[name] = nil
    local unit = LookUnit(name)
    if not CanLook(unit) then
        looks.tried[name] = Clock()
        GearChanged()
        return NextLook()
    end
    StartLook(name, unit)
end

-- Asks for an inspect of name, ahead of the daily ones.
-- fresh: even when they were inspected today.
local function WantLook(name, fresh)
    if not name or name == NS.Me() or looks.asked[name] or (looks.job and looks.job.name == name) then return end
    if not fresh and SeenToday(name) then return end
    looks.asked[name] = true
    looks.queue[#looks.queue + 1] = name
    NextLook()
end

-- A roll came in: what name has on where p goes, unless it is known.
-- test: a made-up player, who wears what this character does.
local function WantGear(p, name, test)
    local slots = SlotsOf(p.item)
    if not slots or (type(p.gear) == "table" and p.gear[name]) then return end
    if test or name == NS.Me() then return StoreGear(p, name, Worn("player", slots)) end
    if SeenToday(name) or looks.soon[name] then return end
    -- a moment for their own LootLedger to say; then an inspect
    looks.soon[name] = true
    After(2, function()
        looks.soon[name] = nil
        if not (type(p.gear) == "table" and p.gear[name]) then WantLook(name) end
        Refresh()
    end)
end

-- A roller's side: tells the loot master what this character has on there.
local function SendGear(s)
    local slots = SlotsOf(s.item)
    if not slots then return end
    local links = Worn("player", slots)
    if #links == 0 then return Send("G", s.sid, "0", "0") end
    for i, link in ipairs(links) do Send("G", s.sid, tostring(i), tostring(#links), link) end
end

-- The raid group whose session is on, when its players are to be inspected.
local function ScanGroup()
    if db.gearScan == false then return nil end
    local g = NS.GroupRun()
    local run = g and NS.CurrentRun and NS.CurrentRun()
    return (run and run.group == g.id) and g or nil
end

-- A scan by hand is over: what it got is said in chat.
local function PassDone(pass, stopped)
    looks.pass = nil
    local line = ("%s%d of %d players inspected."):format(stopped and "scan stopped: " or "", pass.got, pass.n)
    if #pass.missed > 0 then
        table.sort(pass.missed)
        local names = {}
        for i = 1, math.min(#pass.missed, 10) do
            names[i] = "|c" .. NS.ClassColor(NS.ClassOf(pass.missed[i]) or nil) .. pass.missed[i] .. "|r"
        end
        line = line .. " Not reached: " .. table.concat(names, ", ")
            .. (#pass.missed > 10 and (" and %d more"):format(#pass.missed - 10) or "") .. "."
    end
    NS.Print(line)
    GearChanged()
end

-- The next player of a scan by hand: one who can be reached now, the ones not
-- inspected today first. With nobody left to reach, it is over.
local function PassStep(pass)
    local raid = InRaid()
    local here, pick, pickUnit, pickSeen = {}, nil, nil, nil
    for i = 1, raid and 40 or 4 do
        local unit = (raid and "raid" or "party") .. i
        local name = NS.UnitFull(unit)
        if name and pass.left[name] then
            here[name] = true
            if CanLook(unit) and Near(unit) then
                local seen = SeenToday(name)
                if not pick or (pickSeen and not seen) then pick, pickUnit, pickSeen = name, unit, seen end
            end
        end
    end
    if pick then
        pass.left[pick] = nil
        return StartLook(pick, pickUnit, pass)
    end
    -- who has left the group meanwhile isn't missed
    for name in pairs(pass.left) do
        if here[name] then pass.missed[#pass.missed + 1] = name end
    end
    PassDone(pass)
end

-- Every so often: the inspects asked for first; then the scan by hand, if one
-- is on; else, in a raid group's session, one player of the party or raid who
-- wasn't inspected today.
function NS.GearScanTick()
    if looks.job then return end
    if #looks.queue > 0 then return NextLook() end
    local pass = looks.pass
    if pass and not Grouped() then return PassDone(pass, true) end
    if LookBlocked() or not Grouped() then return end
    if pass then return PassStep(pass) end
    if not ScanGroup() then return end
    local now, me = Clock(), NS.Me()
    local function Try(unit)
        local name = NS.UnitFull(unit)
        if not name or name == me or SeenToday(name) then return false end
        if looks.tried[name] and now - looks.tried[name] < SCAN_RETRY then return false end
        -- one who can't be reached now isn't counted as tried: they may walk up
        if not (CanLook(unit) and Near(unit)) then return false end
        StartLook(name, unit)
        return true
    end
    local raid = InRaid()
    for i = 1, raid and 40 or 4 do
        if Try((raid and "raid" or "party") .. i) then return end
    end
end

-- A scan by hand: everyone in the party or raid gets one inspect, whenever
-- they were last seen. It doesn't need a session.
function NS.GearScanStart()
    if looks.pass then return false end
    if not Grouped() then
        NS.Print("you aren't in a group: there is nobody to inspect.")
        return false
    end
    local left, n, me = {}, 0, NS.Me()
    for name in pairs(NS.ReadRoster()) do
        if name ~= me then left[name], n = true, n + 1 end
    end
    if n == 0 then return false end
    looks.pass = { left = left, n = n, got = 0, missed = {} }
    NS.Print(("inspecting %d players. Those out of range are skipped."):format(n))
    GearChanged()
    NS.GearScanTick()
    return true
end

function NS.GearScanStop()
    if looks.pass then PassDone(looks.pass, true) end
end

-- How many players a scan by hand still has to go; nil when none is on.
function NS.GearScanLeft()
    local pass = looks.pass
    if not pass then return nil end
    local n = (looks.job and looks.job.pass == pass) and 1 or 0
    for _ in pairs(pass.left) do n = n + 1 end
    return n
end

-- What an inspect of name last read: { t, [slot] = link }, or nil.
function NS.GearScan(name) return ScanOf(name) end

-- When name was last inspected, and whether that was today. Nil when never.
function NS.GearSeen(name)
    local scan = ScanOf(name)
    if not scan then return nil end
    return scan.t, SeenToday(name)
end

-- What this character has on now: { [slot] = link }.
function NS.GearOwn() return (ReadSlots("player", SCAN_SLOTS)) end

-- The unit name can be inspected by, or nil.
function NS.GearUnit(name) return LookUnit(name) end

-- Asks for an inspect of name now, whenever they were last seen.
function NS.GearLook(name) WantLook(name, true) end

-- "wait" while an inspect of name is on its way, "missed" for a little while
-- after one that got nothing.
function NS.GearLookState(name)
    if LookState(name) == "wait" then return "wait" end
    local at = looks.tried[name]
    return (at and Clock() - at < 20) and "missed" or nil
end

---------------------------------------------------------
--  SECTION: A roll
---------------------------------------------------------
-- session = { sid, item, link, by, secs, ends, open, mine = started here,
--   pid = the list item (loot master's side), test,
--   types = what each /roll stands for, best first: { { max, label } },
--   rolls = { name = { n, hi = the /roll number, pick = what that stands for } },
--   passed = { name = true },
--   chose = what this player clicked, myRoll }
function NS.RollSession() return session end

-- The rolls so far, best first: by the roll type's priority (main spec over
-- off spec), then what was rolled.
local function Ranked(s)
    local place = {}
    for i, t in ipairs(s.types) do place[t.max] = i end
    local out = {}
    for name, r in pairs(s.rolls) do out[#out + 1] = { name = name, pick = r.pick, hi = r.hi, n = r.n } end
    table.sort(out, function(a, b)
        local pa, pb = place[a.hi] or 99, place[b.hi] or 99
        if pa ~= pb then return pa < pb end
        if a.n ~= b.n then return a.n > b.n end
        return a.name < b.name
    end)
    return out
end

local function PassedList(s)
    local out = {}
    for name in pairs(s.passed) do
        if not s.rolls[name] then out[#out + 1] = name end
    end
    table.sort(out)
    return out
end

local function ItemOf(s)
    for _, p in ipairs(Items()) do
        if p.id == s.pid then return p end
    end
    return nil
end

local function Close(s, note)
    if session ~= s then return end
    s.open = false
    session = nil
    if s.mine then
        local p = ItemOf(s)
        local ranked = Ranked(s)
        if p then p.rolls, p.passed = ranked, PassedList(s) end
        if not s.test then Send("E", s.sid) end
        AnnounceEnd(s, ranked)
    elseif not s.test and not s.live and s.item then
        -- another loot master's roll, as this player's chat had it: put on the
        -- drop when their ledger says who got it (Sync.lua)
        NS.heardRolls = NS.heardRolls or {}
        NS.heardRolls[s.item] = { rolls = Ranked(s), t = NS.Now() }
    end
    if NS.RollPopupClosed then NS.RollPopupClosed(s, note) end
    NS.Changed()
    Refresh()
end

-- Ends the roll that was started here. The rolls are kept on the item.
function NS.EndRoll()
    if session and session.mine then Close(session) end
end

-- A /roll of 1 to hi: counted when hi is one of the roll's numbers.
local function Record(s, name, n, hi)
    local label = TypeLabel(s.types, hi)
    if not (name and label and s.open) or s.rolls[name] or s.passed[name] then return end
    s.rolls[name] = { n = n, hi = hi, pick = label }
    if name == NS.Me() then
        s.myRoll = s.rolls[name]
        -- rolled, by a button or by typing /roll: the roll window has done its job
        if NS.RollPopupAnswered then NS.RollPopupAnswered(s) end
    end
    -- what they have on where the item goes: asked for here, told from there
    if s.mine then
        local p = ItemOf(s)
        if p then WantGear(p, name, s.test) end
    elseif name == NS.Me() and not s.test then
        SendGear(s)
    end
    Refresh()
    if NS.RollPopupUpdate then NS.RollPopupUpdate() end
end

local function Open(s)
    s.types = s.types or NS.RollTypes()
    s.rolls, s.passed, s.open, s.ends = {}, {}, true, Clock() + s.secs
    session = s
    if NS.RollPopupShow then NS.RollPopupShow(s) end
    -- the loot master's chat counts the last seconds, unless the roll ended
    -- before; the first of them is a raid warning
    if s.mine then
        local from = math.min(tonumber(db.rollCountdown) or 5, s.secs - 1)
        for n = from, 1, -1 do
            After(s.secs - n, function()
                if session == s and s.open then AnnounceLeft(s, n, n == from) end
            end)
        end
    end
    -- the loot master's end closes it for everyone; a player's own end is for
    -- when that message never comes
    After(s.mine and s.secs or (s.secs + 5), function() Close(s) end)
    Refresh()
end

local SAMPLE = { { "Mira Ashgrove", "MAGE" }, { "Dunmar Vale", "WARLOCK" }, { "Kargan Holt", "WARRIOR" }, { "Ivo Brandt", "ROGUE" },
    { "Yara Stonewind", "SHAMAN" }, { "Tessa Quillfeather", "PRIEST" }, { "Selene Marsh", "MAGE" } }
NS.ROLL_SAMPLE = SAMPLE

-- Starts a roll for an item of the list (again, for one that was rolled).
-- A test item's roll is made up and stays on this screen. live: a test item
-- rolled with the group instead: sent and announced like a real roll, marked
-- as a test, so that the others' roll windows and /rolls can be tried. The
-- item is still a test item: nothing is recorded, announced or traded for it.
function NS.StartRoll(p, live)
    if session then
        NS.Print("a roll is already open. End it first.")
        return false
    end
    live = (live and p.test) and true or nil
    if live and not Grouped() then
        NS.Print("you aren't in a group: a test roll with the group needs one.")
        return false
    end
    if not p.test and not Grouped() then
        NS.Print("you aren't in a group. The test items show how a roll goes.")
        return false
    end
    if p.winner then NS.RollUnaward(p) end
    p.rolls, p.passed = nil, nil
    p.open = true -- the pinned list shows the rolls under the item
    ForgetGear(p)
    db.rollSeq = (db.rollSeq or 0) + 1
    local s = { sid = p.id .. "." .. db.rollSeq, item = p.item, link = LinkOf(p), by = NS.Me(), mine = true, pid = p.id,
        secs = (p.test and not live) and TEST_SECS or (tonumber(db.rollTime) or 20), test = (p.test and not live) or nil, live = live,
        types = NS.RollTypes() }
    p.sid = s.sid -- the players' gear for this roll comes back under its name
    if list then list.selected = p end
    p.top = s.types[1].max -- the first priority: its rolls are highlighted
    Open(s)
    if s.test then
        if db.rollAnnounce then NS.Print("test roll: its chat lines and raid warnings are shown to you only.") end
        AnnounceStart(s)
        -- made-up players roll over the next seconds; nothing is sent anywhere
        for i, who in ipairs(SAMPLE) do
            After(0.5 + i * 1.1, function()
                if session ~= s then return end
                local kind = math.random(1, 10)
                if kind <= 2 then
                    s.passed[who[1]] = true
                    Refresh()
                else
                    -- mostly the first kind, the others now and then
                    local t = s.types[1]
                    if kind > 7 and #s.types > 1 then t = s.types[math.random(2, #s.types)] end
                    Record(s, who[1], math.random(1, t.max), t.max)
                end
            end)
        end
    else
        Send("T", s.sid, EncodeTypes(s.types))
        if live then
            -- the seventh field marks it as a test for the players' windows;
            -- a version from before it reads the roll as any other
            Send("S", s.sid, tostring(s.item), tostring(s.secs), s.link, "test")
            NS.Print("test roll sent to your group. Nothing is handed out for it.")
        else
            Send("S", s.sid, tostring(s.item), tostring(s.secs), s.link)
        end
        AnnounceStart(s)
    end
    return true
end

-- What this player clicked in the roll window: a kind of roll, by its /roll
-- number, or "pass".
function NS.RollChoose(kind)
    local s = session
    if not (s and s.open) or s.chose then return end
    if kind ~= "pass" and not TypeLabel(s.types, kind) then return end
    s.chose = kind
    local me = NS.Me()
    if kind == "pass" then
        if s.mine then s.passed[me] = true else Send("P", s.sid, "pass") end
    elseif s.test then
        Record(s, me, math.random(1, kind), kind)
    elseif RandomRoll then
        pcall(RandomRoll, 1, kind)
    end
    Refresh()
    -- the answer is in: the window goes away. The roll shows in chat.
    if NS.RollPopupAnswered then NS.RollPopupAnswered(s) end
end

-- A made-up roll to look at: on the first test item that has no winner, with
-- the test items added when there are none. Made-up players roll on it, each
-- for one of the roll types set up; what they "have on" is this character's.
-- live: the same item rolled with the group (NS.StartRoll): the players in
-- it roll, not made-up ones.
function NS.RollSimulate(live)
    if session then
        NS.Print("a roll is already open. End it first.")
        return false
    end
    if live and not Grouped() then
        NS.Print("you aren't in a group: a test roll with the group needs one.")
        return false
    end
    -- one that is worn, when there is one: its rolls show what the players have on
    local function Pick()
        local first
        for _, p in ipairs(NS.Pending()) do
            if p.test and not p.winner then
                if SlotsOf(p.item) then return p end
                first = first or p
            end
        end
        return first
    end
    local p = Pick()
    if not p then
        NS.RollTest()
        p = Pick()
    end
    if not p then return false end
    NS.ShowMasterPin(true)
    return NS.StartRoll(p, live)
end

function NS.RollGroupTest() return NS.RollSimulate(true) end

-- "%s rolls %d (%d-%d)" as a pattern.
local rollPattern
local function RollPattern()
    if rollPattern == nil then
        local fmt = rawget(_G, "RANDOM_ROLL_RESULT")
        rollPattern = type(fmt) == "string"
            and ("^" .. fmt:gsub("[%^%$%(%)%.%[%]%*%+%-%?]", "%%%0"):gsub("%%s", "(.+)"):gsub("%%d", "(%%d+)") .. "$") or false
    end
    return rollPattern
end

-- A /roll line of system chat: who (as the group knows them), what they
-- rolled, and out of what. Nothing for any other line.
function NS.RollParse(text)
    text = Plain(text)
    local pattern = RollPattern()
    if not pattern or type(text) ~= "string" then return nil end
    local who, n, lo, hi = text:match(pattern)
    n, lo, hi = tonumber(n), tonumber(lo), tonumber(hi)
    if not (who and n and lo and hi) then return nil end
    return Resolve(who), n, lo, hi
end

local function OnSystem(text)
    local s = session
    text = Plain(text)
    if not (s and s.open and not s.test) or type(text) ~= "string" then return end
    local pattern = RollPattern()
    if not pattern then return end
    local who, n, lo, hi = text:match(pattern)
    n, lo, hi = tonumber(n), tonumber(lo), tonumber(hi)
    if not (who and n and lo == 1 and hi) then return end
    Record(s, Resolve(who), n, hi)
end

local heard -- the last "T": { sid, from, types }

local function OnAddon(prefix, text, _, sender)
    prefix, text, sender = Plain(prefix), Plain(text), Plain(sender)
    if prefix ~= PREFIX or type(text) ~= "string" then return end
    local f = {}
    for part in (text .. "\t"):gmatch("(.-)\t") do f[#f + 1] = part end
    if f[1] ~= PROTO then return end
    -- what only the loot master has a use for: the players' gear for an item of
    -- the list, and the passes of a roll started here
    if f[2] == "G" and #Items() == 0 then return end
    if f[2] == "P" and not (session and session.mine and session.sid == f[3]) then return end
    local from = Resolve(sender)
    if not from or from == NS.Me() then return end
    local kind, sid = f[2], f[3]
    if kind == "T" then
        heard = { sid = sid, from = from, types = DecodeTypes(f[4]) }
    elseif kind == "S" then
        local item, secs = tonumber(f[4]), tonumber(f[5])
        if session or not (item and secs) then return end
        -- the loot master's kinds of roll; without them, main spec and off spec
        local types = heard and heard.sid == sid and heard.from == from and heard.types or DefaultTypes()
        Open({ sid = sid, item = item, link = (f[6] and f[6] ~= "") and f[6] or nil, by = from, secs = math.max(5, math.min(120, secs)),
            types = types, live = f[7] == "test" or nil })
    elseif kind == "G" then
        -- for a roll that was started here: the item keeps the name of its
        -- last roll (p.sid). The number the name starts with isn't enough to
        -- go by: every loot master's list counts from 1.
        local i, n, link = tonumber(f[4]), tonumber(f[5]), f[6]
        local p
        for _, x in ipairs(Items()) do
            if x.sid ~= nil and x.sid == sid then p = x end
        end
        if not (p and i and n and n >= 0 and n <= 2 and i <= n) then return end
        if n == 0 then return StoreGear(p, from, {}) end
        if not (i >= 1 and type(link) == "string" and link:find("|Hitem:", 1, true) and NS.ItemID(link)) then return end
        local key = sid .. "\0" .. from
        gearIn[key] = gearIn[key] or {}
        gearIn[key][i] = link
        for k = 1, n do
            if not gearIn[key][k] then return end
        end
        local links = gearIn[key]
        gearIn[key] = nil
        StoreGear(p, from, links)
    elseif kind == "E" then
        if session and not session.mine and session.sid == sid then Close(session) end
    elseif kind == "P" then
        if session and session.mine and session.sid == sid and not session.rolls[from] then
            session.passed[from] = true
            Refresh()
        end
    end
end

---------------------------------------------------------
--  SECTION: Taking the loot as the loot master
---------------------------------------------------------
-- With the setting on, every item of a corpse that the master looter has to
-- hand out goes to the master looter's own bags, to be handed out from the
-- list. Items under the group's threshold are looted the usual way.
local function TakeAll()
    if not (db and db.rollTakeAll and GetNumLootItems and GetLootSlotInfo and GetMasterLootCandidate and GiveMasterLoot) then return end
    if not NS.IAmLootMaster() then return end
    local okN, n = pcall(GetNumLootItems)
    n = okN and Plain(n)
    if type(n) ~= "number" then return end
    local threshold = 2
    if GetLootThreshold then
        local ok, t = pcall(GetLootThreshold)
        t = ok and Plain(t)
        if type(t) == "number" then threshold = t end
    end
    local me, short = NS.Me(), UnitName and Plain((UnitName("player"))) or nil
    for slot = n, 1, -1 do
        local ok, _, _, _, _, quality = pcall(GetLootSlotInfo, slot)
        quality = ok and Plain(quality)
        if type(quality) == "number" and quality >= threshold then
            for index = 1, 40 do
                local okC, who = pcall(GetMasterLootCandidate, slot, index)
                who = okC and Plain(who)
                if type(who) == "string" and (who == short or Resolve(who) == me) then
                    pcall(GiveMasterLoot, slot, index)
                    break
                end
            end
        end
    end
end

---------------------------------------------------------
--  SECTION: Trading it out
---------------------------------------------------------
-- One table a trade, made when its window opens.
--   partner          who it is with (Partner: asked again while not known)
--   items, links     what is in this side of the window, as last read
--   accepted         the same, as it stood when this side accepted
--   open             the window is up; put: the list's items were put in
--   looked           the partner that was inspected for this trade
--   snap             item ID -> how many of it the bags held when it opened
--   gone             item ID -> how many of it were taken off the list for it
-- A finished trade is told two ways, and either is enough: the game's "Trade
-- complete." with what was in the window, and the bags, which hold less of an
-- item once the trade is over (looked at a few times after it closes).
local trade = { items = {}, links = {}, gone = {} }

-- Opens a trade with the item's winner; the item is put in when the window opens.
function NS.RollTrade(p)
    if not p.winner then return end
    if p.test then
        Done(p, "traded to " .. p.winner)
        return
    end
    local unit = UnitOf(p.winner)
    if not unit then
        NS.Print(p.winner .. " isn't in the group.")
        return
    end
    -- still with whoever got it: the trade opens, with nothing to put in yet
    local holder = Holder(p)
    if holder then NS.Print(("%s isn't in your bags: %s still has it."):format(LinkOf(p), holder)) end
    if not InitiateTrade then
        NS.Print("this game has no call for opening a trade; open it yourself and the item is put in.")
        return
    end
    pcall(InitiateTrade, unit)
end

-- Whether an item of the list goes into a trade with this player: theirs by
-- the list, or sent to be disenchanted and they are the disenchanter (one
-- that was sent there under another name, before the disenchanter changed,
-- goes along too).
local function GoesTo(p, partner)
    if p.test or Holder(p) then return false end
    if p.winner == partner then return true end
    return p.de == true and DisenchanterFor(p) == partner
end

-- The four the events call. What they are made of is in a block of its own:
-- this file's main chunk is at Lua's limit of 200 locals.
local OnTradeShow, ReadTrade, OnTradeDone, OnTradeClosed
do
local TRADE_SLOTS, PUT_EVERY = 6, 0.2

-- Who the trade is with. The game doesn't always have the name the moment the
-- window opens (a trade somebody else started): asked again until it does,
-- then from the name the trade window shows.
local function Partner()
    if trade.partner then return trade.partner end
    local name = NS.UnitFull("NPC")
    if not name then
        local fs = rawget(_G, "TradeFrameRecipientNameText")
        local ok, text = pcall(function() return fs and fs:GetText() end)
        text = ok and Plain(text) or nil
        if type(text) == "string" and text ~= "" then name = Resolve(text) end
    end
    trade.partner = name
    return name
end

local function BagCounts()
    local out = {}
    for bag = 0, 4 do
        local slots = BagCall("GetContainerNumSlots", bag)
        for slot = 1, type(slots) == "number" and slots or 0 do
            local id = BagCall("GetContainerItemID", bag, slot)
            if id then out[id] = (out[id] or 0) + 1 end
        end
    end
    return out
end

-- Everything of the list that goes to the partner is put in, up to the
-- window's six places. One after another, a moment apart: several put in at
-- the same instant and the game takes the first only. Once a trade.
local function PutIn()
    local t = trade
    if t.put or not t.open then return end
    local partner = Partner()
    if not partner then return end
    local use = (C_Container and C_Container.UseContainerItem) or UseContainerItem
    if type(use) ~= "function" then return end
    t.put = true
    local used, queue, more = {}, {}, 0
    for _, p in ipairs(Items()) do
        if GoesTo(p, partner) then
            local bag, slot = FindInBags(p.item, used)
            if bag and #queue < TRADE_SLOTS then
                used[bag .. ":" .. slot] = true
                queue[#queue + 1] = { bag, slot }
            elseif bag then
                more = more + 1
            end
        end
    end
    for i, at in ipairs(queue) do
        local function Put()
            -- not into a trade that was closed, or the next one
            if trade == t and t.open then pcall(use, at[1], at[2]) end
        end
        if i == 1 then Put() else After((i - 1) * PUT_EVERY, Put) end
    end
    if more > 0 then
        NS.Print(("%d more for %s than a trade holds: trade again for the rest."):format(more, partner))
    end
end

-- The list's item decided some other way than it was traded: the list and the
-- log follow the trade. A roll it was won on isn't the new holder's.
local function Reassign(p, name)
    p.winner = name
    if not p.de then p.pick, p.roll = nil, nil end
    local e = EntryOf(p)
    if e then
        e.to, e.cls, e.moved = name, NS.ClassOf(name), nil
        e.held = nil
        if not p.de then e.how, e.roll, e.pick = "ml", nil, nil end
    end
end

-- One of this item left in trade t: the list's item it was, off the list.
-- The one named for the partner first; then one sent to be disenchanted under
-- another name, one nobody was named for, and last one named for somebody
-- else: whoever was traded the item has it.
local function Settle(t, id)
    local partner = t.partner
    local function Find(test)
        -- the loot master's own before one that somebody else was holding
        for pass = 1, 2 do
            for _, p in ipairs(Items()) do
                if p.item == id and not p.test and ((pass == 1) == (p.holder == nil)) and test(p) then return p end
            end
        end
    end
    local hit, how
    if partner then
        hit = Find(function(p) return p.winner == partner end)
        if not hit then
            hit = Find(function(p) return p.de and p.winner ~= nil and DisenchanterFor(p) == partner end)
            if hit then Reassign(hit, partner) end
        end
        if not hit then
            hit = Find(function(p) return not p.winner end)
            if hit then
                hit.holder = nil
                NS.RollAward(hit, partner)
            end
        end
        if not hit then
            hit = Find(function(p) return p.winner ~= nil end)
            if hit then
                how = ("traded to %s, not %s as named"):format(partner, hit.winner)
                Reassign(hit, partner)
            end
        end
        how = how or ("traded to " .. partner)
    else
        -- nobody to name: it went to who it was named for
        hit = Find(function(p) return p.winner ~= nil end)
        how = hit and ("traded to " .. hit.winner)
    end
    if not hit then return false end
    hit.holder = nil
    Done(hit, how)
    t.gone[id] = (t.gone[id] or 0) + 1
    return true
end

-- What the bags hold less of than when the trade opened left in it.
local function CheckBags(t)
    if not t.snap then return end
    local now
    for _, p in ipairs(Items()) do
        local id = p.item
        if not p.test and t.snap[id] then
            now = now or BagCounts()
            local left = t.snap[id] - (now[id] or 0) - (t.gone[id] or 0)
            if left > 0 then Settle(t, id) end
        end
    end
end

-- The bags are looked at again for a while after a trade: what was traded
-- leaves them a moment later than the window closes. After the last look the
-- trade is over and done with: an item that leaves the bags later (sold,
-- disenchanted, mailed) didn't leave in it.
local BAG_CHECKS = { 0.3, 1, 3, 6 }
local function WatchBags(t)
    if t.watched then return end
    t.watched = true
    for i, wait in ipairs(BAG_CHECKS) do
        After(wait, function()
            if trade == t then CheckBags(t) end
            if i == #BAG_CHECKS then t.snap = nil end
        end)
    end
end

function OnTradeShow()
    -- the trade before this one: what left the bags in it is settled first
    CheckBags(trade)
    trade = { items = {}, links = {}, gone = {}, open = true, snap = BagCounts() }
    local t = trade
    Partner()
    PutIn()
    -- no name yet: once more when there is one
    for _, wait in ipairs({ 0.3, 1 }) do
        After(wait, function()
            if trade == t then PutIn() end
        end)
    end
end

-- mine: 1 when this side has accepted, 0 when it hasn't; nil for a change of
-- what is in the window.
function ReadTrade(mine)
    local t = trade
    if not t.open then return end
    Partner()
    PutIn()
    if not GetTradePlayerItemLink then return end
    local items, links = {}, {}
    for i = 1, 6 do
        local ok, link = pcall(GetTradePlayerItemLink, i)
        link = ok and Plain(link) or nil
        local id = NS.ItemID(link)
        if id then items[#items + 1], links[#links + 1] = id, link end
    end
    -- What was accepted is what is traded: kept as it stood then, whatever the
    -- window says while it empties. Taking the accept back lets go of it.
    if mine == 1 then
        t.accepted = t.accepted or items
    elseif mine == 0 then
        t.accepted = nil
    end
    t.items, t.links = items, links
end

-- The game said "Trade complete.".
function OnTradeDone()
    local t = trade
    if t.complete then return end
    t.complete = true
    Partner()
    for _, id in ipairs(t.accepted or t.items) do Settle(t, id) end
    CheckBags(t)
    WatchBags(t)
end

function OnTradeClosed()
    local t = trade
    if not t.open then return end
    t.open = nil
    Partner()
    CheckBags(t)
    WatchBags(t)
end
end

---------------------------------------------------------
--  SECTION: The roll window
---------------------------------------------------------
-- What a player sees when a roll opens: the item, the time left, and a button
-- for each kind of roll, then Pass. Above the middle of the screen, where it
-- isn't behind the unit frames. It closes when the player has answered (a
-- button, or a /roll typed in chat); left unanswered it stays until a few
-- seconds after the roll ends.
local BAR_W = 348

local function BuildPopup()
    popup = UI.Window({ name = "LootLedgerRoll", title = "Roll", width = 384, height = 190 })
    popup:ClearAllPoints()
    popup:SetPoint("CENTER", UIParent, "CENTER", 0, 220)
    local body = popup.body
    local icon = CreateFrame("Button", nil, body)
    icon:SetSize(40, 40)
    icon:SetPoint("TOPLEFT", 0, 0)
    icon.tex = icon:CreateTexture(nil, "ARTWORK")
    icon.tex:SetAllPoints()
    icon:SetScript("OnEnter", function(self)
        local s = popup.session
        if not s then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if not pcall(GameTooltip.SetHyperlink, GameTooltip, s.link or ("item:" .. s.item)) then GameTooltip:AddLine(s.link or "") end
        GameTooltip:Show()
    end)
    icon:SetScript("OnLeave", function() GameTooltip:Hide() end)
    popup.icon = icon
    popup.name = UI.Text(body, "", "GameFontNormalLarge")
    popup.name:SetPoint("TOPLEFT", icon, "TOPRIGHT", 10, -2)
    popup.name:SetPoint("RIGHT", body, "RIGHT", 0, 0)
    popup.name:SetWordWrap(false)
    -- Every line of the window ends at its right edge: a line that is too
    -- long is cut short there, never drawn past the frame.
    popup.by = UI.Text(body, "", "GameFontDisableSmall")
    popup.by:SetPoint("TOPLEFT", popup.name, "BOTTOMLEFT", 0, -4)
    popup.by:SetPoint("RIGHT", body, "RIGHT", 0, 0)
    popup.by:SetWordWrap(false)
    if popup.nsTitle then
        popup.nsTitle:SetWidth(384 - 2 * 48)
        popup.nsTitle:SetJustifyH("CENTER")
        popup.nsTitle:SetWordWrap(false)
    end

    local track = CreateFrame("Frame", nil, body)
    track:SetSize(BAR_W, 8)
    track:SetPoint("TOPLEFT", 0, -50)
    local back = track:CreateTexture(nil, "BACKGROUND")
    back:SetAllPoints()
    back:SetColorTexture(0.1, 0.1, 0.11, 1)
    popup.bar = track:CreateTexture(nil, "ARTWORK")
    popup.bar:SetPoint("TOPLEFT")
    popup.bar:SetPoint("BOTTOMLEFT")
    popup.bar:SetWidth(BAR_W)
    popup.timeText = UI.Text(body, "", "GameFontHighlightSmall")
    popup.timeText:SetPoint("TOPRIGHT", track, "BOTTOMRIGHT", 0, -3)
    popup.note = UI.Text(body, "", "GameFontHighlightSmall")
    popup.note:SetPoint("TOPLEFT", track, "BOTTOMLEFT", 0, -3)
    popup.note:SetWidth(BAR_W - 44)
    popup.note:SetJustifyH("LEFT")
    popup.note:SetWordWrap(true)
    if popup.note.SetMaxLines then popup.note:SetMaxLines(2) end
    -- a test roll says so in the title and here, on a grey line under the
    -- note: there is room for it between the bar and the buttons, and none
    -- beside the loot master's name
    popup.test = UI.Text(body, "", "GameFontDisableSmall")
    popup.test:SetPoint("TOPLEFT", popup.note, "BOTTOMLEFT", 0, -3)
    popup.test:SetPoint("RIGHT", body, "RIGHT", 0, 0)
    popup.test:SetWordWrap(false)

    -- The buttons: the kinds of roll, best first, then Pass. Three to a line;
    -- the window is as tall as its lines.
    popup.buttons = {}
    -- A button's label: one line, from the button's left edge to its right. A
    -- kind of roll is named by the loot master and can be longer than that;
    -- then it is cut short and the tooltip has all of it.
    local function FitLabel(b)
        local fs = b.GetFontString and b:GetFontString()
        if not fs then return end
        fs:ClearAllPoints()
        fs:SetPoint("LEFT", b, "LEFT", 6, 0)
        fs:SetPoint("RIGHT", b, "RIGHT", -6, 0)
        fs:SetJustifyH("CENTER")
        fs:SetWordWrap(false)
        if fs.SetMaxLines then fs:SetMaxLines(1) end
    end
    local function ButtonTip(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine(self.label or "")
        GameTooltip:AddLine(self.kind == "pass" and "Click to pass." or ("Click to roll 1-%s."):format(tostring(self.kind)), 1, 1, 1)
        GameTooltip:Show()
    end
    function popup:SetTypes(types)
        local defs = {}
        for i, t in ipairs(types) do defs[i] = { kind = t.max, text = t.label } end
        defs[#defs + 1] = { kind = "pass", text = "Pass" }
        local lines = math.ceil(#defs / 3)
        for i, def in ipairs(defs) do
            local b = self.buttons[i]
            if not b then
                b = UI.Button(body, def.text, 112, 26, function(btn) NS.RollChoose(btn.kind) end)
                b:SetScript("OnEnter", ButtonTip)
                b:SetScript("OnLeave", function() GameTooltip:Hide() end)
                self.buttons[i] = b
            end
            b.kind, b.label = def.kind, def.text
            b:SetText(def.text)
            FitLabel(b)
            b:ClearAllPoints()
            b:SetPoint("BOTTOMLEFT", ((i - 1) % 3) * 118, (lines - 1 - math.floor((i - 1) / 3)) * 30)
            b:Show()
        end
        for i = #defs + 1, #self.buttons do self.buttons[i]:Hide() end
        self.count = #defs
        self:SetHeight(190 + (lines - 1) * 30)
    end
    popup:SetScript("OnUpdate", function(self, elapsed)
        self.tick = (self.tick or 0) + (elapsed or 0)
        if self.tick < 0.1 then return end
        self.tick = 0
        NS.RollPopupUpdate()
    end)
end

function NS.RollPopupUpdate()
    if not (popup and popup:IsShown()) then return end
    local s = popup.session
    if not s then return end
    local open = s.open and session == s
    local remain = open and math.max(0, s.ends - Clock()) or 0
    local ar, ag, ab = NS.AccentColor()
    popup.bar:SetColorTexture(ar, ag, ab, 1)
    popup.bar:SetWidth(math.max(1, BAR_W * remain / s.secs))
    popup.bar:SetShown(open)
    popup.timeText:SetText(open and ("%d s"):format(math.ceil(remain)) or "")
    local note
    if s.myRoll then
        note = ("You rolled |cffffffff%d|r, %s."):format(s.myRoll.n, s.myRoll.pick)
    elseif s.chose == "pass" then
        note = "You passed."
    elseif s.chose then
        note = "Rolling..."
    elseif open then
        local how = {}
        for i, t in ipairs(s.types) do how[i] = "/roll " .. t.max end
        note = "Or type " .. table.concat(how, ", ") .. "."
    else
        note = "You didn't roll."
    end
    if not open then note = note .. " " .. (popup.closed or "The roll is closed.") end
    popup.note:SetText(note)
    for _, b in ipairs(popup.buttons) do
        local on = open and not s.chose
        b:SetEnabled(on)
        b:SetAlpha(on and 1 or 0.4)
    end
end

function NS.RollPopupShow(s)
    if not popup then BuildPopup() end
    popup.session, popup.closed = s, nil
    popup:SetTypes(s.types)
    local shown = { item = s.item, link = s.link }
    popup.icon.tex:SetTexture(NS.ItemIcon(s.item) or "Interface\\Icons\\INV_Misc_QuestionMark")
    popup.name:SetText(NS.ItemLink(shown))
    popup.by:SetText("Loot master: " .. (s.by or "?"))
    popup.test:SetText(s.test and "Test roll: nothing is sent." or s.live and "Test roll: nothing is handed out." or "")
    if popup.nsTitle then popup.nsTitle:SetText((s.test or s.live) and "Test roll" or "Roll") end
    popup:Show()
    NS.RollPopupUpdate()
end

-- This player rolled or passed: the window closes, with a button's tooltip.
function NS.RollPopupAnswered(s)
    if not (popup and popup.session == s and popup:IsShown()) then return end
    local owner = GameTooltip.GetOwner and GameTooltip:GetOwner()
    if owner and (owner == popup.icon or owner.kind ~= nil and owner:GetParent() == popup.body) then GameTooltip:Hide() end
    popup:Hide()
end

function NS.RollPopupClosed(s, note)
    if not (popup and popup.session == s) then return end
    popup.closed = note
    NS.RollPopupUpdate()
    After(4, function()
        if popup.session == s and session ~= s then popup:Hide() end
    end)
end

function NS.RollPopup() return popup end

---------------------------------------------------------
--  SECTION: The Loot master tab
---------------------------------------------------------
local LIST_W, ROW_H, ROWS, BTN = 984, 34, 13, 26
local PIN_W, PIN_ROW_H, PIN_ROWS, PIN_BTN = 1040, 28, 14, 24
local GEAR_W = 300 -- the right end of a roll's line: what that player has on
-- left of it: the raid groups the player has loot from this phase, a cell each
local HIST_W, HIST_CELL, HIST_CELLS = 200, 100, 2
-- left of those: the sessions the player was at, a number for each raid group
local ATT_W = 80
local TIME_W, GAP = 70, 4
-- An item's actions are buttons with one of the game's own icons, all of them
-- in this build's files: the dice and the red circle of the game's roll
-- window, its disenchant symbol, a handshake for the trade, a gift for giving
-- by hand. There is none for the winner: that is a click on a player's roll.
local ICON = {
    roll = "Interface\\Buttons\\UI-GroupLoot-Dice-Up",
    stop = "Interface\\Buttons\\UI-GroupLoot-Pass-Up",
    trade = "Interface\\Icons\\Achievement_Reputation_01",
    give = "Interface\\Icons\\INV_Misc_Gift_01",
    de = "Interface\\Buttons\\UI-GroupLoot-DE-Up",
}
NS.ROLL_ICON = ICON
-- left to right; the last is against the row's right end
local BUTTONS = { "roll", "trade", "de", "give" }
local LABEL = { roll = "Roll", trade = "Trade", give = "Give", de = "Disenchant" }

local function Colored(name)
    return "|c" .. NS.ClassColor(NS.ClassOf(name)) .. name .. "|r"
end

local function Rolling(p) return session ~= nil and session.mine and session.pid == p.id end

-- The rolls to show for an item: the open roll's so far, else the last one's.
local function RollsOf(p)
    if Rolling(p) then return Ranked(session), PassedList(session) end
    return p.rolls or {}, p.passed or {}
end

local function StateText(p)
    if p.winner then
        return ("%s  |cff999999%s|r"):format(Colored(p.winner), p.de and "disenchant" or (p.roll and ("%s %d"):format(p.pick or "roll", p.roll) or "given"))
    end
    local rolls, passed = RollsOf(p)
    if Rolling(p) then
        return ("|cffffd100Rolling, %d s|r  |cff999999%d rolled|r"):format(math.ceil(math.max(0, session.ends - Clock())), #rolls)
    end
    if #rolls > 0 then
        return ("Top: %s %d  |cff999999%d rolled|r"):format(Colored(rolls[1].name), rolls[1].n, #rolls)
    end
    if p.rolls then return ("|cff999999nobody rolled%s|r"):format(#passed > 0 and (", " .. #passed .. " passed") or "") end
    local holder = Holder(p)
    if holder then return Colored(holder) .. "  |cff999999has it|r" end
    return "|cff999999to hand out|r"
end
NS.RollStateText = StateText

local function HereNames()
    local names = {}
    for name in pairs(NS.ReadRoster()) do names[#names + 1] = name end
    table.sort(names)
    return names
end

local function GiveMenu(button, p)
    local items = {}
    local names = p.test and {} or HereNames()
    if p.test then
        names[1] = NS.Me()
        for _, who in ipairs(SAMPLE) do names[#names + 1] = who[1] end
    end
    for i, name in ipairs(names) do
        items[i] = { value = name, label = name == NS.Me() and (Colored(name) .. "  |cff999999(me)|r") or Colored(name) }
    end
    if #items == 0 then return end
    UI.OpenMenu(button, items, p.winner, function(name) NS.RollAward(p, name) end)
end

local ACTIONS = {
    roll = function(_, p)
        if Rolling(p) then NS.EndRoll() else NS.StartRoll(p) end
    end,
    trade = function(_, p) NS.RollTrade(p) end,
    give = GiveMenu,
    de = function(_, p) NS.RollSendToDE(p) end,
}
-- Short: what a click does, a line each.
local TIPS = {
    roll = { "Click to start roll.", "Click again to end roll early." },
    trade = { "Click to open trade with the winner." },
    de = { "Click to send to the disenchanter." },
    give = { "Click to give to a player, no roll." },
}

local function IconButton(parent, size, onClick)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(size, size)
    b.tex = b:CreateTexture(nil, "ARTWORK")
    b.tex:SetPoint("TOPLEFT", 1, -1)
    b.tex:SetPoint("BOTTOMRIGHT", -1, 1)
    local hover = b:CreateTexture(nil, "HIGHLIGHT")
    hover:SetAllPoints()
    hover:SetColorTexture(1, 1, 1, 0.2)
    b:SetScript("OnClick", onClick)
    -- its tooltip also while it can't be clicked
    if b.SetMotionScriptsWhileDisabled then b:SetMotionScriptsWhileDisabled(true) end
    function b:SetIcon(path)
        if self.iconOf == path then return end
        self.iconOf = path
        self.tex:SetTexture(path)
        -- an item's icon has a frame of its own round it: cut that off
        if path:find("\\Icons\\", 1, true) then self.tex:SetTexCoord(0.07, 0.93, 0.07, 0.93) else self.tex:SetTexCoord(0, 1, 0, 1) end
    end
    function b:SetActive(on)
        self.on = on and true or false
        self:SetEnabled(self.on)
        self.tex:SetDesaturated(not self.on)
        self:SetAlpha(self.on and 1 or 0.3)
    end
    return b
end

-- What a player has on, at the right end of their roll's line and next to a
-- trade: its icon and name, with the item's tooltip. Shift-click puts its link
-- in chat.
local function GearButton(row)
    local b = CreateFrame("Button", nil, row)
    b:SetHeight(20)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetSize(18, 18)
    b.icon:SetPoint("LEFT", 0, 0)
    b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    b.text = UI.Text(b, "", "GameFontHighlightSmall")
    b.text:SetPoint("LEFT", b.icon, "RIGHT", 4, 0)
    b.text:SetPoint("RIGHT", 0, 0)
    b.text:SetJustifyH("LEFT")
    b.text:SetWordWrap(false)
    b:SetScript("OnEnter", function(self)
        if not self.link then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if not pcall(GameTooltip.SetHyperlink, GameTooltip, self.link) then GameTooltip:AddLine(self.link) end
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(("Worn by %s"):format(self.who or "?") .. (self.seen and (", read " .. When(self.seen)) or ""), 0.6, 0.6, 0.6)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:SetScript("OnClick", function(self)
        if self.link and IsShiftKeyDown and IsShiftKeyDown() then NS.InsertLink({ item = NS.ItemID(self.link), link = self.link }) end
    end)
    b:Hide()
    return b
end

-- On a roll's line, what the player has had this phase: a raid group's name
-- with the loot from it under it, and that loot in the tooltip. sets: what
-- the cell stands for, one group or, in the last cell, all that didn't fit.
local function HistTip(self)
    if not self.sets then return end
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine("|c" .. NS.ClassColor(NS.ClassOf(self.who)) .. (self.who or "?") .. "|r")
    local room = 24
    for _, x in ipairs(self.sets) do
        GameTooltip:AddDoubleLine(x.g.name, x.phase, 1, 0.82, 0, 0.6, 0.6, 0.6)
        -- the newest first
        for i = #x.loot, 1, -1 do
            if room == 0 then
                GameTooltip:AddLine(("and %d more"):format(i), 0.6, 0.6, 0.6)
                break
            end
            room = room - 1
            local e, run = x.loot[i].e, x.loot[i].run
            GameTooltip:AddDoubleLine(NS.ItemLink(e) .. ((e.n or 1) > 1 and (" x" .. e.n) or ""),
                date("%d %b", e.t or run.start) .. (NS.IsOffSpec(e) and "  off spec" or ""), 1, 1, 1, 0.6, 0.6, 0.6)
        end
        if x.n ~= #x.loot then GameTooltip:AddLine(("%d of them counted: off spec isn't."):format(x.n), 0.6, 0.6, 0.6) end
    end
    GameTooltip:Show()
end

local function HistCell(row)
    local b = CreateFrame("Button", nil, row)
    b:SetSize(HIST_CELL - 6, 24)
    b.name = UI.Text(b, "", "GameFontNormalSmall")
    b.name:SetPoint("TOPLEFT", 0, 0)
    b.name:SetPoint("TOPRIGHT", 0, 0)
    b.name:SetJustifyH("LEFT")
    b.name:SetWordWrap(false)
    b.count = UI.Text(b, "", "GameFontHighlightSmall")
    b.count:SetPoint("BOTTOMLEFT", 0, 0)
    b:SetScript("OnEnter", HistTip)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    -- a click is the line's: it names the winner
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:SetScript("OnClick", function(_, button)
        local click = row:GetScript("OnClick")
        if click then click(row, button) end
    end)
    b:Hide()
    return b
end

-- name: nil clears the cells (a line that is no roll).
local function SetHist(parts, name)
    if not parts.hist then return end
    local sets = name and NS.PhaseLoot(name) or nil
    for i, b in ipairs(parts.hist) do
        local x = sets and sets[i]
        local shown
        if x and i == HIST_CELLS and #sets > HIST_CELLS then
            -- more groups than cells: the rest together
            shown = {}
            local n = 0
            for k = i, #sets do
                shown[#shown + 1] = sets[k]
                n = n + sets[k].n
            end
            b.name:SetText(("%d other groups"):format(#shown))
            b.count:SetText(("%d loot"):format(n))
        elseif x then
            shown = { x }
            b.name:SetText(x.g.name)
            b.count:SetText(("%d loot"):format(x.n))
        end
        b.sets, b.who = shown, name
        b:SetShown(shown ~= nil)
    end
    parts.histNote:SetText((sets and #sets == 0) and "|cff666666no loot this phase|r" or "")
end

---------------------------------------------------------
--  SECTION: Sessions a player was at, on a roll's line
---------------------------------------------------------
-- "1+3": the sessions a player was at in each raid group's phase that is on,
-- a number for each group in the groups' order (NS.Attendance). Nil with no
-- session logged for any raid group. The second value: false for a player who
-- is in no session of any phase.
function NS.AttendText(name)
    local list = NS.Attendance(name)
    if #list == 0 then return nil end
    local parts, any = {}, false
    for i, a in ipairs(list) do
        parts[i] = tostring(a.n)
        if a.all > 0 then any = true end
    end
    return table.concat(parts, "+"), any
end

-- The same in a tooltip's lines: for each group how many of its sessions, and
-- a mark for each session, oldest first: the game's ready check tick for one
-- they were at, its cross for one they missed. The newest twenty of them.
local ATT_MARK = { [true] = "|TInterface\\RaidFrame\\ReadyCheck-Ready:12|t", [false] = "|TInterface\\RaidFrame\\ReadyCheck-NotReady:12|t" }
local ATT_MARKS = 20
function NS.AttendTip(tip, name)
    local list = NS.Attendance(name)
    if #list == 0 then return false end
    tip:AddLine("Sessions attended", 1, 0.82, 0)
    local last, lastG
    for _, a in ipairs(list) do
        tip:AddDoubleLine(a.g.name, ("%d of %d"):format(a.n, a.of), 1, 1, 1, 1, 1, 1)
        if a.of > 0 then
            local marks = {}
            for i = math.max(1, a.of - ATT_MARKS + 1), a.of do marks[#marks + 1] = ATT_MARK[a.was[i]] end
            tip:AddLine(table.concat(marks) .. (a.of > ATT_MARKS and ("  |cff999999newest %d|r"):format(ATT_MARKS) or ""))
        end
        if a.allOf ~= a.of then tip:AddLine(("%s. All phases: %d of %d."):format(a.phase, a.all, a.allOf), 0.6, 0.6, 0.6) end
        if a.last and (not last or a.last > last) then last, lastG = a.last, a.g end
    end
    tip:AddLine("A mark for each session, oldest first.", 0.6, 0.6, 0.6)
    if last then
        tip:AddLine(("Last session: %s, %s"):format(date("%d %b", last), lastG.name), 0.6, 0.6, 0.6)
    else
        tip:AddLine("Not in any session logged here.", 1, 0.5, 0.25)
    end
    return true
end

local function AttendCellTip(self)
    if not self.who then return end
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine(Colored(self.who))
    NS.AttendTip(GameTooltip, self.who)
    GameTooltip:Show()
end

-- name: nil hides the cell (a line that is no roll). The numbers of a player
-- who is in no session at all are orange.
local function SetAttend(parts, name)
    local b = parts.att
    if not b then return end
    local text, any
    if name then text, any = NS.AttendText(name) end
    b.who = text and name or nil
    b:SetShown(text ~= nil)
    if text then b.count:SetText(any and text or ("|cffff8040" .. text .. "|r")) end
end

-- On the Loot master tab's list of rolls: the same on hovering a roll.
local function RollRowTip(self)
    local r = self.item
    if not (r and r.name) then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine(Colored(r.name))
    NS.AttendTip(GameTooltip, r.name)
    if not Rolling(r.p) then GameTooltip:AddLine("Click to name the winner.", 0.6, 0.6, 0.6) end
    GameTooltip:Show()
end

-- link: nil hides it. seen: when it was read, for the tooltip.
local function SetGear(b, link, who, seen)
    b.link, b.who, b.seen = link, who, seen
    b:SetShown(link ~= nil)
    if not link then return end
    b.icon:SetTexture(NS.ItemIcon(NS.ItemID(link)) or "Interface\\Icons\\INV_Misc_QuestionMark")
    -- one the game had no link for is "item:ID"
    b.text:SetText(link:find("|H", 1, true) and link or NS.ItemLink({ item = NS.ItemID(link) }))
end

---------------------------------------------------------
--  SECTION: What the other side of a trade has on
---------------------------------------------------------
-- A panel at the trade window's right, shown while a worn item is on this
-- side of it: for each such item, what the other player wears where it would
-- go. They are inspected once for the trade, when the first such item goes in.
local tradeGear
local TRADE_GEAR_W = 300

local function BuildTradeGear()
    local host = rawget(_G, "TradeFrame")
    host = (type(host) == "table" and host.GetObjectType) and host or nil
    local f = CreateFrame("Frame", nil, host or UIParent, "BackdropTemplate")
    UI.Backdrop(f)
    f:SetWidth(TRADE_GEAR_W)
    if host then
        f:SetPoint("TOPLEFT", host, "TOPRIGHT", 4, 0)
    else
        f:SetPoint("CENTER", UIParent, "CENTER", 420, 120)
    end
    f.title = UI.Text(f, "", "GameFontNormal")
    f.title:SetPoint("TOPLEFT", 10, -10)
    f.title:SetPoint("RIGHT", f, "RIGHT", -10, 0)
    f.title:SetWordWrap(false)
    f.when = UI.Text(f, "", "GameFontDisableSmall")
    f.when:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -3)
    f.when:SetPoint("RIGHT", f, "RIGHT", -10, 0)
    f.when:SetWordWrap(false)
    f.lines = {}
    f:Hide()
    tradeGear = f
end

local function TradeLine(f, i)
    local line = f.lines[i]
    if line then return line end
    line = { item = UI.Text(f, "", "GameFontHighlightSmall"), note = UI.Text(f, "", "GameFontDisableSmall"),
        gear = { GearButton(f), GearButton(f) } }
    line.item:SetWidth(TRADE_GEAR_W - 20)
    line.item:SetJustifyH("LEFT")
    line.item:SetWordWrap(false)
    f.lines[i] = line
    return line
end

function NS.TradeGearRefresh()
    local partner = trade.open and trade.partner or nil
    local shown = {}
    if partner and partner ~= NS.Me() then
        for i, id in ipairs(trade.items) do
            if SlotsOf(id) then shown[#shown + 1] = { item = id, link = trade.links[i] } end
        end
    end
    if #shown == 0 then
        if tradeGear then tradeGear:Hide() end
        return
    end
    if trade.looked ~= partner then
        trade.looked = partner
        WantLook(partner, true)
    end
    if not tradeGear then BuildTradeGear() end
    local f = tradeGear
    local scan = ScanOf(partner)
    f.title:SetText(Colored(partner) .. " has on")
    f.when:SetText(LookState(partner) == "wait" and "Inspecting..."
        or (scan and ("Read " .. When(scan.t)) or "Couldn't be inspected: not close enough."))
    local y = -46
    for i, x in ipairs(shown) do
        local line = TradeLine(f, i)
        line.item:ClearAllPoints()
        line.item:SetPoint("TOPLEFT", 10, y)
        line.item:SetText("For " .. NS.ItemLink(x))
        line.item:Show()
        y = y - 18
        local got, seen = GearFor(x.item, partner)
        local links = type(got) == "table" and got or nil
        for k, b in ipairs(line.gear) do
            local link = links and links[k]
            SetGear(b, link, partner, seen)
            if link then
                b:ClearAllPoints()
                b:SetPoint("TOPLEFT", 18, y)
                b:SetWidth(TRADE_GEAR_W - 28)
                y = y - 22
            end
        end
        local word = ""
        if links and #links == 0 then
            word = "nothing on"
        elseif got == "wait" then
            word = "..."
        elseif not links then
            word = "not seen"
        end
        line.note:ClearAllPoints()
        line.note:SetPoint("TOPLEFT", 18, y - 2)
        line.note:SetText(word)
        line.note:SetShown(word ~= "")
        if word ~= "" then y = y - 18 end
        y = y - 6
    end
    for i = #shown + 1, #f.lines do
        local line = f.lines[i]
        line.item:Hide()
        line.note:Hide()
        for _, b in ipairs(line.gear) do b:Hide() end
    end
    f:SetHeight(-y + 4)
    f:Show()
end

-- For the tests: the panel, once it has been shown.
function NS.TradeGear() return tradeGear end

local function RowParts(row)
    if row.parts then return row.parts end
    local owner = row:GetParent()
    local parts = { buttons = {} }
    -- behind a roll of the first priority, in its roll type's colour
    parts.glow = row:CreateTexture(nil, "BACKGROUND")
    parts.glow:SetAllPoints()
    parts.glow:Hide()
    if owner.inline then
        parts.gear = { GearButton(row), GearButton(row) }
        parts.gearNote = UI.Text(row, "", "GameFontDisableSmall")
        parts.gearNote:SetPoint("LEFT", row, "RIGHT", -GEAR_W, 0)
        parts.hist = {}
        for i = 1, HIST_CELLS do
            parts.hist[i] = HistCell(row)
            parts.hist[i]:SetPoint("LEFT", row, "RIGHT", -GEAR_W - HIST_W + (i - 1) * HIST_CELL, 0)
        end
        parts.histNote = UI.Text(row, "", "GameFontDisableSmall")
        parts.histNote:SetPoint("LEFT", row, "RIGHT", -GEAR_W - HIST_W, 0)
        parts.att = HistCell(row)
        parts.att:SetSize(ATT_W - 6, 24)
        parts.att:SetPoint("LEFT", row, "RIGHT", -GEAR_W - HIST_W - ATT_W, 0)
        parts.att.name:SetText("Sessions")
        parts.att:SetScript("OnEnter", AttendCellTip)
    end
    row.text:ClearAllPoints()
    row.text:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
    row.text:SetWidth(owner.nameW)
    -- Laid out from the right: the buttons, the trade time against them, and
    -- the state in what is left after the name. Nothing can run under the
    -- buttons, however wide the list is.
    local x = 2
    for i = #BUTTONS, 1, -1 do
        local key = BUTTONS[i]
        local b = IconButton(row, owner.btn, function(self)
            if row.item and self.on then ACTIONS[key](self, row.item) end
        end)
        b.key, b.label = key, LABEL[key]
        b:SetIcon(ICON[key])
        b:SetPoint("RIGHT", row, "RIGHT", -x, 0)
        b:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:AddLine(self.label)
            for _, line in ipairs(TIPS[key]) do GameTooltip:AddLine(line, 1, 1, 1) end
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        x = x + owner.btn + GAP
        parts.buttons[key] = b
    end
    parts.time = UI.Text(row, "", "GameFontHighlightSmall")
    parts.time:SetPoint("RIGHT", parts.buttons[BUTTONS[1]], "LEFT", -8, 0)
    parts.time:SetWidth(TIME_W)
    parts.time:SetJustifyH("RIGHT")
    parts.time:SetWordWrap(false)
    parts.state = UI.Text(row, "", "GameFontHighlightSmall")
    parts.state:SetPoint("LEFT", row.text, "RIGHT", 6, 0)
    parts.state:SetPoint("RIGHT", parts.time, "LEFT", -4, 0)
    parts.state:SetJustifyH("LEFT")
    parts.state:SetWordWrap(false)
    row:SetScript("OnEnter", function(self)
        local p = self.item
        if not p then return end
        if p.of then -- a roll under its item
            if p.r then
                GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
                GameTooltip:AddLine(("%s: %s %d"):format(p.r.name, p.r.pick, p.r.n))
                if not Rolling(p.of) then GameTooltip:AddLine("Click to make them the winner", 0.6, 0.6, 0.6) end
                if GearOf(p.of, p.r.name) == "none" then
                    GameTooltip:AddLine("What they have on couldn't be read: they aren't close enough to inspect, and don't have LootLedger to say it.",
                        0.6, 0.6, 0.6, true)
                end
                GameTooltip:Show()
            end
            return
        end
        GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
        if not pcall(GameTooltip.SetHyperlink, GameTooltip, p.link or ("item:" .. p.item)) then GameTooltip:AddLine(LinkOf(p)) end
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(("From %s, looted %s"):format(p.from or "?", date("%H:%M", p.t)), 0.6, 0.6, 0.6)
        if Holder(p) then GameTooltip:AddLine(("%s has it. Trade works once it is in your bags."):format(p.holder), 0.6, 0.6, 0.6) end
        if p.winner then GameTooltip:AddLine(("Goes to %s (%s)"):format(p.winner, Why(p)), 1, 0.82, 0) end
        -- the rolls, for where there is no list of them next to it
        local rolls, passed = RollsOf(p)
        for i = 1, math.min(#rolls, 10) do
            GameTooltip:AddLine(("%s  %s %d"):format(Colored(rolls[i].name), rolls[i].pick, rolls[i].n), 1, 1, 1)
        end
        if #rolls > 10 then GameTooltip:AddLine(("and %d more"):format(#rolls - 10), 0.6, 0.6, 0.6) end
        if #passed > 0 then GameTooltip:AddLine(("%d passed"):format(#passed), 0.6, 0.6, 0.6) end
        GameTooltip:AddLine(owner.inline and "Click to show or hide its rolls, right-click for more" or "Right-click for more", 0.6, 0.6, 0.6)
        GameTooltip:Show()
    end)
    row:SetScript("OnLeave", function() GameTooltip:Hide() end)
    row.parts = parts
    return parts
end

local function Hex(c)
    return ("|cff%02x%02x%02x"):format(math.floor(c.r * 255 + 0.5), math.floor(c.g * 255 + 0.5), math.floor(c.b * 255 + 0.5))
end
local NO_TYPE = { r = 0.69, g = 0.69, b = 0.69 } -- a roll type that is no longer listed

-- A line under an item of the pinned list: one player's roll, or a note when
-- there is none. x = { of = the item, r = the roll, i = its place, best = of
-- the first priority, color = its roll type's } or { of, note }. The roll type
-- is in its colour; a roll of the first priority has that colour faintly
-- behind the whole line. At the right end, what the player has on; left of
-- that, the raid groups they have loot from this phase; left of those, the
-- sessions they were at, a number for each raid group.
local function RenderRoll(row, parts, x)
    for _, b in pairs(parts.buttons) do b:Hide() end
    parts.time:SetText("")
    parts.state:SetPoint("RIGHT", row, "RIGHT", -GEAR_W - (parts.hist and (HIST_W + ATT_W) or 0) - 8, 0)
    local r = x.r
    SetHist(parts, r and r.name or nil)
    SetAttend(parts, r and r.name or nil)
    local links, word, seen
    if r then
        local c = x.color or NO_TYPE
        local g = NS.ActiveGroup()
        local spec = g and NS.Specs(g, r.name)
        UI.RenderRow(row, ("|cff888888%d.|r  %s%s"):format(x.i, spec and (NS.SpecIcon(spec, 14) .. " ") or "", Colored(r.name)))
        parts.state:SetText(("%s%s|r   |cffffffff%d|r%s"):format(Hex(c), r.pick, r.n, x.of.winner == r.name and "   |cff40ff40winner|r" or ""))
        parts.glow:SetColorTexture(c.r, c.g, c.b, 0.13)
        parts.glow:SetShown(x.best and true or false)
        local got
        got, seen = GearOf(x.of, r.name)
        if type(got) == "table" then
            links = got
            if #links == 0 then links, word = nil, "|cff888888nothing on|r" end
        elseif got == "wait" then
            word = "|cff888888...|r"
        elseif got then
            word = "|cff666666not seen|r"
        end
    else
        UI.RenderRow(row, "|cff888888" .. x.note .. "|r")
        parts.state:SetText("")
        parts.glow:Hide()
    end
    if parts.gear then
        for i, b in ipairs(parts.gear) do
            local link = links and links[i]
            SetGear(b, link, r and r.name, seen)
            if link then
                b:ClearAllPoints()
                b:SetPoint("LEFT", row, "RIGHT", -GEAR_W + (i - 1) * (GEAR_W / 2), 0)
                b:SetWidth((#links > 1 and GEAR_W / 2 or GEAR_W) - 6)
            end
        end
        parts.gearNote:SetText(word or "")
    end
    -- under the item's name, not under its icon
    row.icon:SetWidth(row:GetHeight() - 4)
end

-- For the loot's tooltip: the roll a drop was decided on, best first, as
-- { left, right } lines; then who passed. Nil when there was no roll.
function NS.RollHistory(e)
    if type(e.rolls) ~= "table" or #e.rolls == 0 then return nil end
    local colors = {}
    for _, t in ipairs(NS.RollTypes()) do colors[t.label] = t.color end
    local out = {}
    for i, r in ipairs(e.rolls) do
        local label = NS.RollPickLabel(r.pick) or "?"
        out[i] = {
            ("|cff888888%d.|r  %s%s"):format(i, Colored(r.name), r.name == (e.moved or e.to) and "  |cff40ff40won|r" or ""),
            ("%s%s|r   |cffffffff%d|r"):format(Hex(colors[label] or NO_TYPE), label, r.n or 0),
        }
    end
    local passed
    if type(e.passed) == "table" and #e.passed > 0 then passed = "Passed: " .. table.concat(e.passed, ", ") end
    return out, passed
end

local function RenderItem(row, p)
    local parts = RowParts(row)
    if p.of then return RenderRoll(row, parts, p) end
    SetAttend(parts, nil)
    for _, b in pairs(parts.buttons) do b:Show() end
    parts.glow:Hide()
    parts.state:SetPoint("RIGHT", parts.time, "LEFT", -4, 0)
    if parts.gear then
        for _, b in ipairs(parts.gear) do b:Hide() end
        parts.gearNote:SetText("")
    end
    SetHist(parts, nil)
    -- in the pinned list: whether its rolls are shown under it
    local fold = ""
    if row:GetParent().inline and (p.rolls or (session ~= nil and session.mine and session.pid == p.id)) then
        fold = p.open and "|cffffd100-|r " or "|cffffd100+|r "
    end
    UI.RenderRow(row, fold .. LinkOf(p) .. ((p.n or 1) > 1 and (" x" .. p.n) or "") .. (p.test and "  |cff999999test|r" or ""),
        NS.ItemIcon(p.item) or "Interface\\Icons\\INV_Misc_QuestionMark")
    parts.state:SetText(StateText(p))
    parts.time:SetText(TimeText(p))
    local rolling, b = Rolling(p), parts.buttons
    b.roll:SetIcon(rolling and ICON.stop or ICON.roll)
    b.roll.label = rolling and "End roll" or ((p.rolls or p.winner) and "Re-roll" or "Roll")
    b.roll:SetActive(rolling or session == nil)
    b.trade:SetActive(p.winner ~= nil and not rolling)
    b.give:SetActive(not rolling)
    b.de:SetActive(not rolling)
end

local function RowMenu(row, p)
    local items = {}
    if p.winner then items[#items + 1] = { value = "clear", label = "Take the decision back" } end
    -- a test item can be rolled with the group, to try it with real players
    if p.test and not p.winner and not Rolling(p) then items[#items + 1] = { value = "live", label = "Test roll with the group" } end
    items[#items + 1] = { value = "remove", label = "Remove from this list" }
    UI.OpenMenu(row, items, nil, function(v)
        if v == "live" then
            NS.StartRoll(p, true)
        elseif v == "clear" then
            NS.RollUnaward(p)
        elseif v == "remove" then
            if Rolling(p) then NS.EndRoll() end
            Remove(p)
        end
    end)
end

local TEST_ITEMS = {
    -- quality, item, name, where from, looted this many seconds ago
    { 4, 16800, "Arcanist Boots", "Lucifron", 300 },
    { 4, 17073, "Earthshaker", "Magmadar", 5700 },      -- 25 minutes left to trade
    { 4, 18878, "Sorcerous Dagger", "Gehennas", 6700 }, -- 8 minutes left
    { 3, 17011, "Lava Core", "Trash: Lava Annihilator", 60 },
}

-- Puts made-up items on the list, to see how it looks and try a roll alone.
function NS.RollTest()
    local now = NS.Now()
    for _, t in ipairs(TEST_ITEMS) do
        AddItem({ item = t[2], q = t[1], n = 1, from = t[4], t = now - t[5], test = true, testLeft = TRADE_WINDOW,
            link = ("|cff%s|Hitem:%d::::::::60:::::|h[%s]|h|r"):format(NS.QUALITY_HEX[t[1]], t[2], t[3]) })
    end
    Refresh()
end

function NS.RollTestClear()
    if session and (session.test or session.live) then NS.EndRoll() end
    local items = Items()
    for i = #items, 1, -1 do
        if items[i].test then table.remove(items, i) end
    end
    if list then list.selected = items[1] end
    NS.Changed()
    Refresh()
end

-- A list of the items with their actions: the tab's, and the pinned one.
-- inline: the pinned list, where an item's rolls are lines under it. A click
-- on the item shows or hides them; a click on a roll names the winner.
local function MakeList(parent, width, rowH, rows, nameW, btn, inline)
    local l = UI.List(parent, width, rowH, rows, RenderItem, function(self, p, mouse)
        if p.of then
            if p.r and mouse ~= "RightButton" and not Rolling(p.of) then
                NS.RollAward(p.of, p.r.name, { pick = p.r.pick, roll = p.r.n })
            end
            return
        end
        if not inline then self.selected = p end
        if mouse == "RightButton" then
            local anchor = self
            for _, row in ipairs(self.rows) do
                if row.item == p then anchor = row end
            end
            RowMenu(anchor, p)
        elseif inline and (p.rolls or Rolling(p)) then
            p.open = (not p.open) or nil
        end
        Refresh()
    end)
    l.nameW, l.btn, l.inline = nameW, btn, inline
    return l
end

local pinButton

function NS.RefreshMaster()
    if not page then return end
    local items = Items()
    list:SetData(items)
    local master = NS.IAmLootMaster()
    statusText:SetText(master and "You are the loot master. What you loot is listed here until it is handed out."
        or (Grouped() and "You are not this group's loot master. The list fills when you are."
            or "Not in a group. The Settings tab has test items to try it with."))
    page.empty:SetShown(#items == 0)
    pinButton:SetText(db.masterPinShown and "Unpin the list" or "Pin the list")
    -- the rolls of the item picked
    local p = list.selected
    local rows = {}
    if p then
        local rolls, passed = RollsOf(p)
        for _, r in ipairs(rolls) do rows[#rows + 1] = { p = p, name = r.name, pick = r.pick, n = r.n } end
        for _, name in ipairs(passed) do rows[#rows + 1] = { p = p, name = name, passed = true } end
        detailTitle:SetText(LinkOf(p))
        detailInfo:SetText(#rows == 0 and (Rolling(p) and "Waiting for rolls." or "No rolls for this item yet.")
            or (Rolling(p) and "Rolls so far. Click a player once it has ended." or "Click a player to make them the winner."))
    else
        detailTitle:SetText("")
        detailInfo:SetText("Pick an item on the left to see its rolls.")
    end
    rollList:SetData(rows)
end

local function Build(parent)
    page = CreateFrame("Frame", nil, parent)
    statusText = UI.Text(page, "", "GameFontHighlight")
    statusText:SetPoint("TOPLEFT", 0, -4)

    local timeDD = UI.Dropdown(page, 90, function()
        local out = {}
        for i, s in ipairs(NS.ROLL_TIMES) do out[i] = { value = s, label = s .. " seconds" } end
        return out
    end, function() return tonumber(db.rollTime) or 20 end, function(v) db.rollTime = v end)
    local countDD = UI.Dropdown(page, 90, NS.RollCountItems, function() return tonumber(db.rollCountdown) or 5 end,
        function(v) db.rollCountdown = v end)
    countDD:SetPoint("TOPRIGHT", 0, 0)
    local countLabel = UI.Text(page, "Count down from", "GameFontNormalSmall")
    countLabel:SetPoint("RIGHT", countDD, "LEFT", -8, 0)
    page.count = countDD
    timeDD:SetPoint("RIGHT", countLabel, "LEFT", -18, 0)
    local timeLabel = UI.Text(page, "A roll lasts", "GameFontNormalSmall")
    timeLabel:SetPoint("RIGHT", timeDD, "LEFT", -8, 0)
    pinButton = UI.Button(page, "Pin the list", 120, 22, function() NS.ShowMasterPin() end)
    pinButton:SetPoint("RIGHT", timeLabel, "LEFT", -18, 0)
    -- the line at the left ends where the controls begin
    statusText:SetPoint("RIGHT", pinButton, "LEFT", -12, 0)
    statusText:SetWordWrap(false)
    pinButton:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:AddLine("Pinned list")
        GameTooltip:AddLine("The same list in a small window of its own that stays on screen, with every item's actions. Drag it where you want it; Esc doesn't close it. /ll pin does the same.",
            1, 1, 1, true)
        GameTooltip:Show()
    end)
    pinButton:SetScript("OnLeave", function() GameTooltip:Hide() end)

    local announce = UI.Check(page, "Say rolls and winners in group chat", function() return db.rollAnnounce end,
        function(v) db.rollAnnounce = v end)
    announce:SetPoint("TOPLEFT", 0, -28)
    local take = UI.Check(page, "As loot master, take every item myself when I open a corpse", function() return db.rollTakeAll end,
        function(v) db.rollTakeAll = v end)
    take:SetPoint("TOPLEFT", 300, -28)
    local auto = UI.Check(page, "Open the pinned list when loot arrives", function() return db.masterPinAuto end,
        function(v) db.masterPinAuto = v end)
    auto:SetPoint("TOPLEFT", 790, -28)
    local scan = UI.Check(page, "Inspect the group once a day", function() return db.gearScan ~= false end,
        function(v) db.gearScan = v end)
    scan:SetPoint("TOPLEFT", 1080, -28)

    list = MakeList(page, LIST_W, ROW_H, ROWS, 280, BTN)
    list:SetPoint("TOPLEFT", 0, -58)
    page.empty = UI.Text(list, "Nothing to hand out.", "GameFontDisable")
    page.empty:SetPoint("CENTER", 0, 0)

    detailTitle = UI.Text(page, "", "GameFontNormalLarge")
    detailTitle:SetPoint("TOPLEFT", list, "TOPRIGHT", 12, 0)
    detailTitle:SetPoint("RIGHT", page, "RIGHT", 0, 0)
    detailTitle:SetWordWrap(false)
    detailInfo = UI.Text(page, "", "GameFontDisableSmall")
    detailInfo:SetPoint("TOPLEFT", detailTitle, "BOTTOMLEFT", 0, -6)
    detailInfo:SetPoint("RIGHT", page, "RIGHT", 0, 0)
    detailInfo:SetWordWrap(false)
    rollList = UI.List(page, 328, 20, 20, function(row, r)
        local label
        if r.passed then
            label = ("|cff808080%s  passed|r"):format(r.name)
        else
            local g = NS.ActiveGroup()
            local spec = g and NS.Specs(g, r.name)
            label = ("%s%s  |cff999999%s|r  |cffffffff%d|r"):format(spec and (NS.SpecIcon(spec, 14) .. " ") or "", Colored(r.name), r.pick, r.n)
            -- the sessions they were at, a number for each raid group
            local att, any = NS.AttendText(r.name)
            if att then label = label .. ("  %s(%s)|r"):format(any and "|cff999999" or "|cffff8040", att) end
        end
        if r.p.winner == r.name then label = label .. "  |cff40ff40winner|r" end
        UI.RenderRow(row, label)
        if not row.attTip then
            row.attTip = true
            row:SetScript("OnEnter", RollRowTip)
            row:SetScript("OnLeave", function() GameTooltip:Hide() end)
        end
    end, function(_, r)
        if Rolling(r.p) then return end
        if r.passed then NS.RollAward(r.p, r.name) else NS.RollAward(r.p, r.name, { pick = r.pick, roll = r.n }) end
    end)
    rollList:SetPoint("TOPLEFT", list, "TOPRIGHT", 12, -44)

    local hint = UI.Text(page, "Test items and a made-up roll: Settings tab, Testing.", "GameFontDisableSmall")
    hint:SetPoint("BOTTOMLEFT", 0, 4)

    -- the countdowns and trade times move on their own
    page:SetScript("OnUpdate", function(self, elapsed)
        self.tick = (self.tick or 0) + (elapsed or 0)
        if self.tick < 0.5 then return end
        self.tick = 0
        list:Update()
    end)
    page:SetScript("OnShow", function() NS.RefreshMaster() end)
    return page
end

-- The page, for the main window's tab.
function NS.MasterPage(parent)
    return page or Build(parent)
end

-- For the tests: the page's parts.
function NS.MasterState()
    return page, list, rollList, { status = statusText, title = detailTitle, info = detailInfo, pin = pinButton }
end

---------------------------------------------------------
--  SECTION: The pinned list
---------------------------------------------------------
-- The same list in a window of its own, for a loot master who doesn't want
-- the main window open: it stays where it is put, through /reload too, and
-- Esc doesn't close it (it has no name for the game to close it by). As tall
-- as its lines, up to fourteen; more scroll. With nothing to hand out it is
-- its title bar alone: the three buttons, a line that says so and the X
-- (pin.compact). An item's rolls open under it
-- when a roll is started: a line for each player who rolled, with what they
-- rolled for, the number and what they have on, best first. Players who passed or didn't roll
-- aren't listed. A click on the item folds them away or opens them again; a
-- click on a roll names the winner, which folds them away too.
local pin, pinList

local function PinHeight(n) return 44 + 16 + n * PIN_ROW_H + 4 end
local PIN_BAR_H = 44 -- with nothing to hand out: the title bar

local function PinRows()
    local rows, types = {}, NS.RollTypes()
    local colors = {}
    for _, t in ipairs(types) do colors[t.label] = t.color end
    for _, p in ipairs(Items()) do
        rows[#rows + 1] = p
        if p.open and (p.rolls or Rolling(p)) then
            local rolls = RollsOf(p)
            local top = p.top or types[1].max
            for i, r in ipairs(rolls) do rows[#rows + 1] = { of = p, r = r, i = i, best = r.hi == top, color = colors[r.pick] } end
            if #rolls == 0 then rows[#rows + 1] = { of = p, note = Rolling(p) and "Waiting for rolls." or "Nobody rolled." } end
        end
    end
    return rows
end

local function BuildPin()
    pin = UI.Window({ title = "Loot to hand out", width = PIN_W + 36, height = PinHeight(1) })
    pin:SetFrameStrata("MEDIUM")
    pin:ClearAllPoints()
    local at = db.masterPin
    if type(at) == "table" and tonumber(at.x) and tonumber(at.y) then
        pin:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", at.x, at.y)
    else
        pin:SetPoint("TOP", UIParent, "CENTER", 0, 420)
    end
    -- by its top left corner, so it grows downwards as items are added
    pin:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local x, y = self:GetLeft(), self:GetTop()
        if x and y then
            db.masterPin = { x = x, y = y }
            self:ClearAllPoints()
            self:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, y)
        end
    end)
    pin.close:SetScript("OnClick", function() NS.ShowMasterPin(false) end)
    local full = UI.Button(pin, "Full list", 80, 20, function() NS.ShowHistory("master") end)
    full:SetPoint("TOPLEFT", 14, -12)
    pin.full = full
    local death = UI.Button(pin, "Death roll", 90, 20, function()
        if NS.ShowDeathRoll then NS.ShowDeathRoll() end
    end)
    death:SetPoint("LEFT", full, "RIGHT", 6, 0)
    death:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Click to set up a death roll.")
        GameTooltip:Show()
    end)
    death:SetScript("OnLeave", function() GameTooltip:Hide() end)
    pin.death = death
    -- the loot history in a small window under this one (Recent.lua)
    local history = UI.Button(pin, "Loot history", 90, 20, function()
        if NS.ToggleRecentLoot then NS.ToggleRecentLoot(pin) end
    end)
    history:SetPoint("LEFT", death, "RIGHT", 6, 0)
    history:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Click to show loot history.")
        GameTooltip:Show()
    end)
    history:SetScript("OnLeave", function() GameTooltip:Hide() end)
    pin.history = history
    -- Who the Disenchant button sends an item to: the disenchanter of the
    -- group being recorded for. Changed here as on the Loot history tab.
    local de = UI.Dropdown(pin, 170, function() return NS.RoleItems(NS.ActiveGroup(), "de") end,
        function() return NS.ActiveGroup().de or "" end,
        function(v) NS.SetRole("de", v ~= "" and v or nil, nil, NS.ActiveGroup()) end)
    de:SetPoint("TOPRIGHT", -44, -11)
    de:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Disenchanter")
        GameTooltip:AddLine(("An item's Disenchant button sends it to this player. It is the disenchanter of %s, the group being recorded for.")
            :format(NS.ActiveGroup().name or "the pick-up runs"), 1, 1, 1, true)
        GameTooltip:Show()
    end)
    de:SetScript("OnLeave", function() GameTooltip:Hide() end)
    local deLabel = UI.Text(pin, "Disenchanter", "GameFontNormalSmall")
    deLabel:SetPoint("RIGHT", de, "LEFT", -8, 0)
    pin.de, pin.deLabel = de, deLabel
    pinList = MakeList(pin.body, PIN_W, PIN_ROW_H, PIN_ROWS, 200, PIN_BTN, true)
    pinList:SetPoint("TOPLEFT", 0, 0)
    -- instead of the list while there is nothing on it: in the title bar, after the buttons
    pin.empty = UI.Text(pin, "Nothing to hand out.", "GameFontDisable")
    pin.empty:SetPoint("LEFT", history, "RIGHT", 10, 0)
    pin.empty:Hide()
    pin:SetScript("OnUpdate", function(self, elapsed)
        self.tick = (self.tick or 0) + (elapsed or 0)
        if self.tick < 0.5 then return end
        self.tick = 0
        pinList:Update()
    end)
    pin:SetScript("OnShow", function(self)
        NS.ApplyTheme(self)
        NS.RefreshMasterPin()
    end)
    -- what popped out of it goes with it
    pin:SetScript("OnHide", function()
        if NS.HideRecentLoot then NS.HideRecentLoot() end
    end)
end

function NS.RefreshMasterPin()
    if not (pin and pin:IsShown()) then return end
    local rows = PinRows()
    local n = math.max(1, math.min(PIN_ROWS, #rows))
    local none = #rows == 0
    pinList:SetData(rows)
    -- it draws the rows again: only for another number of them
    if pinList.visible ~= n then pinList:SetVisibleRows(n) end
    pin.de:Refresh()
    -- Nothing to hand out: the title bar alone, as wide as its buttons, the line
    -- that says so and the X. The title, the disenchanter and the list come
    -- back with the first item.
    pin.compact = none
    if none then
        local text = math.max(120, math.ceil(pin.empty:GetStringWidth() or 0))
        pin:SetSize(14 + 80 + 6 + 90 + 6 + 90 + 10 + text + 10 + 38, PIN_BAR_H)
    else
        pin:SetSize(PIN_W + 36, PinHeight(n))
    end
    pinList:SetShown(not none)
    pin.nsTitle:SetShown(not none)
    pin.de:SetShown(not none)
    pin.deLabel:SetShown(not none)
    pin.empty:SetShown(none)
end

-- on: true to show, false to hide, nil to switch.
function NS.ShowMasterPin(on)
    if not db then return end
    if on == nil then on = not (pin ~= nil and pin:IsShown()) end
    db.masterPinShown = on and true or false
    if on then
        if not pin then BuildPin() end
        pin:Show()
        NS.RefreshMasterPin()
    elseif pin then
        pin:Hide()
    end
    if page and page:IsVisible() then NS.RefreshMaster() end
end

function NS.MasterPin() return pin, pinList end

---------------------------------------------------------
--  SECTION: The master looter's setup
---------------------------------------------------------
-- When this character becomes the master looter a window asks for what
-- matters from then on: the raid group the session is tagged with, its
-- disenchanter and trash holder, the quality the game hands to the master
-- looter, and how a roll goes. All of them are the settings found elsewhere;
-- this only puts them in front at the right moment.
-- The group tag waits for Done (setup.pick): Done starts the session, which is
-- the picked group's run, or a pick-up run. Closing the window drops the pick.
local setup
local setupWaiting -- became master looter in combat: asked once it is over
local wasMaster    -- nil until looked at once: nothing is asked for how things stood at login

local function Threshold()
    if type(GetLootThreshold) ~= "function" then return nil end
    local ok, t = pcall(GetLootThreshold)
    t = ok and Plain(t)
    return type(t) == "number" and t or nil
end

local function CanSetThreshold()
    return type(SetLootThreshold) == "function" and Yes(UnitIsGroupLeader, "player") and NS.IAmLootMaster()
end

-- The group picked in the window; until one is, the one being recorded for.
local function SetupGroup()
    return (setup and setup.pick and NS.Group(setup.pick)) or NS.ActiveGroup()
end

local function RefreshSetup()
    if not (setup and setup:IsShown()) then return end
    local master = NS.IAmLootMaster()
    setup.intro:SetText(master and "You are the master looter. Set these, then Done starts the session."
        or "|cffffd100Test:|r you aren't the master looter. These are your real settings.")
    for _, w in ipairs(setup.widgets) do w:Refresh() end
    setup.threshold:SetActive(CanSetThreshold())
    setup.thresholdNote:SetShown(not CanSetThreshold())
end

local function BuildSetup()
    local f = UI.Window({ name = "LootLedgerSetup", title = "Master loot setup", width = 500, height = 404 })
    local body = f.body
    f.widgets = {}
    f.intro = UI.Text(body, "", "GameFontHighlight")
    f.intro:SetPoint("TOPLEFT", 0, 0)
    f.intro:SetWidth(500 - 36)
    f.intro:SetWordWrap(true)
    if f.intro.SetMaxLines then f.intro:SetMaxLines(2) end
    local y = -32
    local function Row(label, widget, tip)
        local fs = UI.Text(body, label, "GameFontNormalSmall")
        fs:SetPoint("TOPLEFT", 0, y - 5)
        widget:SetPoint("TOPLEFT", 170, y)
        if widget.SetMotionScriptsWhileDisabled then widget:SetMotionScriptsWhileDisabled(true) end
        widget:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine(label)
            GameTooltip:AddLine(tip, 1, 1, 1, true)
            GameTooltip:Show()
        end)
        widget:SetScript("OnLeave", function() GameTooltip:Hide() end)
        f.widgets[#f.widgets + 1] = widget
        y = y - 30
        return widget
    end
    f.group = Row("Session's group tag", UI.Dropdown(body, 250, function()
        local items = { { value = NS.PICKUP, label = "No group (pick-up run)" } }
        for _, g in ipairs(NS.Groups()) do items[#items + 1] = { value = g.id, label = g.name } end
        return items
    end, function() return SetupGroup().id end, function(v)
        f.pick = v
        RefreshSetup()
    end), "The raid group this run is recorded for. Set when you click Done.")
    f.de = Row("Disenchanter", UI.Dropdown(body, 250, function() return NS.RoleItems(SetupGroup(), "de") end,
        function() return SetupGroup().de or "" end,
        function(v) NS.SetRole("de", v ~= "" and v or nil, nil, SetupGroup()) end), "Gets what you send to be disenchanted.")
    f.bank = Row("Trash holder", UI.Dropdown(body, 250, function() return NS.RoleItems(SetupGroup(), "bank") end,
        function() return SetupGroup().bank or "" end,
        function(v) NS.SetRole("bank", v ~= "" and v or nil, nil, SetupGroup()) end), "Holds the trash drops.")
    f.threshold = Row("Master loot from", UI.Dropdown(body, 250, function()
        local items = {}
        for q = 2, 4 do items[#items + 1] = { value = q, label = "|cff" .. NS.QUALITY_HEX[q] .. NS.QUALITY[q] .. "|r" } end
        return items
    end, function() return Threshold() or 2 end, function(v)
        if CanSetThreshold() then pcall(SetLootThreshold, v) end
    end), "The game's loot threshold: items of this quality and up go to the master looter. Leader only.")
    f.thresholdNote = UI.Text(body, "leader only", "GameFontDisableSmall")
    f.thresholdNote:SetPoint("LEFT", f.threshold, "RIGHT", 6, 0)
    f.time = Row("A roll lasts", UI.Dropdown(body, 250, function()
        local out = {}
        for i, secs in ipairs(NS.ROLL_TIMES) do out[i] = { value = secs, label = secs .. " seconds" } end
        return out
    end, function() return tonumber(db.rollTime) or 20 end, function(v) db.rollTime = v end), "How long players have to roll.")
    f.count = Row("Count down from", UI.Dropdown(body, 250, NS.RollCountItems, function() return tonumber(db.rollCountdown) or 5 end,
        function(v) db.rollCountdown = v end), "Group chat counts each of a roll's last seconds, starting here.")
    local function Tick(text, get, set)
        local c = UI.Check(body, text, get, set)
        c:SetPoint("TOPLEFT", 0, y)
        f.widgets[#f.widgets + 1] = c
        y = y - 26
        return c
    end
    y = y - 4
    f.announce = Tick("Say rolls and winners in group chat", function() return db.rollAnnounce end, function(v) db.rollAnnounce = v end)
    f.take = Tick("Take every item myself when I open a corpse", function() return db.rollTakeAll end, function(v) db.rollTakeAll = v end)
    f.ask = Tick("Show this window when I become master looter", function() return db.masterAsk ~= false end, function(v) db.masterAsk = v end)
    -- Done starts the session: the picked group's run, or a pick-up run
    f.done = UI.Button(body, "Done", 90, 22, function()
        local g = SetupGroup()
        f:Hide()
        if g.pickup then
            NS.EndGroupRun()
        elseif NS.GroupRun() ~= g then
            NS.StartGroupRun(g.id)
        end
    end)
    f.done:SetPoint("BOTTOMRIGHT", 0, 0)
    f.done:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Click to start the session.")
        GameTooltip:Show()
    end)
    f.done:SetScript("OnLeave", function() GameTooltip:Hide() end)
    f:SetScript("OnShow", function(self)
        NS.ApplyTheme(self)
        RefreshSetup()
    end)
    setup = f
end

-- Opens it. From the Settings tab's test button it opens whoever the master looter is.
function NS.ShowMasterSetup()
    if not db then return end
    if not setup then BuildSetup() end
    -- opened afresh, the tag starts at the group being recorded for
    if not setup.pick or not setup:IsShown() then setup.pick = NS.ActiveGroup().id end
    setup:Show()
    if setup.Raise then setup:Raise() end
    RefreshSetup()
end

function NS.MasterSetup() return setup end

-- Looked at whenever the loot method or the group changes.
local function CheckMaster()
    local now = NS.IAmLootMaster()
    if wasMaster == false and now and db.masterAsk ~= false then
        if InCombatLockdown and InCombatLockdown() then setupWaiting = true else NS.ShowMasterSetup() end
    end
    if not now then setupWaiting = nil end
    wasMaster = now
    RefreshSetup()
end

NS.OnChange(function()
    Refresh()
    RefreshSetup()
end)

---------------------------------------------------------
--  SECTION: Events
---------------------------------------------------------
local handlers = {
    CHAT_MSG_SYSTEM = function(text) OnSystem(text) end,
    CHAT_MSG_ADDON = function(...) OnAddon(...) end,
    INSPECT_READY = function(guid) OnInspectReady(guid) end,
    LOOT_OPENED = function() TakeAll() end,
    TRADE_SHOW = function()
        OnTradeShow()
        NS.TradeGearRefresh()
    end,
    TRADE_PLAYER_ITEM_CHANGED = function()
        ReadTrade()
        NS.TradeGearRefresh()
    end,
    TRADE_ACCEPT_UPDATE = function(mine)
        mine = Plain(mine)
        ReadTrade((mine == 1 or mine == true) and 1 or 0)
    end,
    TRADE_CLOSED = function()
        OnTradeClosed()
        NS.TradeGearRefresh()
    end,
    UI_INFO_MESSAGE = function(_, msg)
        local done = rawget(_G, "ERR_TRADE_COMPLETE")
        if done and Plain(msg) == done then OnTradeDone() end
    end,
    GROUP_ROSTER_UPDATE = function()
        Refresh()
        CheckMaster()
    end,
    PARTY_LOOT_METHOD_CHANGED = function()
        Refresh()
        CheckMaster()
    end,
    PLAYER_REGEN_ENABLED = function()
        NextLook()
        if setupWaiting then
            setupWaiting = nil
            if NS.IAmLootMaster() then NS.ShowMasterSetup() end
        end
    end,
}

local ev = CreateFrame("Frame")
ev:SetScript("OnEvent", function(_, event, ...)
    local fn = handlers[event]
    if not fn then return end
    local ok, err = pcall(fn, ...)
    if not ok then NS.rollError = event .. ": " .. tostring(err) end
end)
-- the inspects, a few seconds apart
ev:SetScript("OnUpdate", function(self, elapsed)
    self.tick = (self.tick or 0) + (elapsed or 0)
    if self.tick < (looks.pass and SCAN_FAST or SCAN_EVERY) then return end
    self.tick = 0
    if not db then return end
    local ok, err = pcall(NS.GearScanTick)
    if not ok then NS.rollError = "inspect: " .. tostring(err) end
end)

NS.onLoad[#NS.onLoad + 1] = function()
    db = NS.db
    -- 0.32 and 0.33 wrote a roll's kind as "ms" or "os". This character's
    -- list, and what another character has yet to take over.
    for _, items in ipairs({ Items(), type(db.pending) == "table" and db.pending or {} }) do
        for _, p in ipairs(items) do
            if OLD_PICK[p.pick] then p.pick = OLD_PICK[p.pick][1] end
            for _, r in ipairs(type(p.rolls) == "table" and p.rolls or {}) do
                local old = OLD_PICK[r.pick]
                if old then r.pick, r.hi = old[1], old[2] end
                r.hi, r.pick = r.hi or 0, r.pick or "roll"
            end
        end
    end
    -- what a player wore a month ago says nothing
    local now = NS.Now()
    for name, scan in pairs(Scans()) do
        if type(scan) ~= "table" or type(scan.t) ~= "number" or now - scan.t > SCAN_KEEP then db.gear[name] = nil end
    end
    for event in pairs(handlers) do pcall(ev.RegisterEvent, ev, event) end
    -- how things stand at login is not a change
    After(3, function()
        if wasMaster == nil then wasMaster = NS.IAmLootMaster() end
    end)
    local reg = (C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix) or RegisterAddonMessagePrefix
    if type(reg) == "function" then pcall(reg, PREFIX) end
    -- pinned last time: back where it was
    if db.masterPinShown then After(1, function() NS.ShowMasterPin(true) end) end
end
