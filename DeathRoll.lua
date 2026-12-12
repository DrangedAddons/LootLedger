-- LootLedger: death roll
--
-- A game for two. The first player rolls 1 to the starting number. From then
-- on each rolls 1 to whatever the last roll landed on, turn about. Whoever
-- rolls 1 loses.
--
-- Set up from the pinned list's "Death roll" button (or /ll deathroll): the two
-- players, out of the party or raid, and the number to start from. LootLedger
-- then says the rules in group chat, picks who goes first, reads the /rolls,
-- points out a roll that doesn't count (the wrong number, the wrong player)
-- and names the winner. A roll that counts gets no line of its own: the
-- game's own "rolls 337 (1-344)" line is there for everyone already. Whose
-- turn it is shows in the window.
--
-- A wager is optional: gold, silver and copper, said with the rules and again
-- with the result as what the loser owes the winner. It is words only: the
-- players pay each other themselves.
--
-- It reads and says, nothing more: the players type their own /roll, the way
-- the game is played without an addon. Its lines follow the "Say rolls and
-- winners in group chat" setting; with that off it still keeps track, in its
-- window.
--
-- A game lives until it ends, is cancelled or the UI is reloaded.
--
-- Unverified in the game: all of it.
local ADDON, NS = ...
local UI = NS.UI

local MIN_START, MAX_START = 2, 1000000 -- /roll goes no higher
local MARK = "{rt8}"                     -- the skull raid marker
local LIST_ROWS = 8

local db
local game -- { a, b, start, max = what the next roll is out of, turn, wager = copper, 0 for none,
            --   rolls = { { name, n, hi } }, over, winner, loser, cancelled }
local win
local pick = { a = "", b = "", g = 0, s = 0, c = 0 } -- the players, and the wager's gold, silver and copper

function NS.DeathRoll() return game end

local function Running() return (game and not game.over) and true or false end

local function Say(text)
    if NS.GroupSay then NS.GroupSay(text) end
end

local function Colored(name)
    return "|c" .. NS.ClassColor(NS.ReadRoster()[name] or nil) .. name .. "|r"
end

-- An amount of copper as "12g 50s 7c", the parts that are nothing left out.
-- colored: for this screen, the letters in the coins' colours.
local COINS = { { 10000, "g", "ffd100" }, { 100, "s", "c7c7cf" }, { 1, "c", "eda55f" } }
local function Money(copper, colored)
    local parts = {}
    for _, coin in ipairs(COINS) do
        local n = math.floor(copper / coin[1])
        copper = copper - n * coin[1]
        if n > 0 then parts[#parts + 1] = n .. (colored and ("|cff" .. coin[3] .. coin[2] .. "|r") or coin[2]) end
    end
    return table.concat(parts, " ")
end
NS.DeathRollMoney = Money

local RefreshWin

---------------------------------------------------------
--  SECTION: The game
---------------------------------------------------------
-- Why these two can't start from that number, or nil when they can.
function NS.DeathRollProblem(a, b, start)
    if Running() then return "A death roll is already going." end
    if not (a and a ~= "" and b and b ~= "") then return "Pick two players." end
    if a == b then return "Pick two different players." end
    local roster = NS.ReadRoster()
    if roster[a] == nil or roster[b] == nil then return "Both players have to be in your group." end
    start = tonumber(start)
    if not start or start ~= math.floor(start) or start < MIN_START or start > MAX_START then
        return "Start from a number between 2 and 1,000,000."
    end
    return nil
end

-- first: who rolls first; left out, one of the two at random.
-- wager: in copper; left out or 0, there is none.
function NS.DeathRollStart(a, b, start, first, wager)
    local why = NS.DeathRollProblem(a, b, start)
    if why then return false, why end
    start = tonumber(start)
    wager = math.max(0, math.floor(tonumber(wager) or 0))
    if first ~= a and first ~= b then first = math.random(2) == 1 and a or b end
    game = { a = a, b = b, start = start, max = start, turn = first, wager = wager, rolls = {} }
    Say(NS.CHAT_RULE)
    Say(("%s DEATH ROLL: %s vs %s, from %d %s"):format(MARK, a, b, start, MARK))
    Say("Take turns to /roll the number the last roll landed on. Whoever rolls 1 loses.")
    if wager > 0 then Say(("The wager is %s: the loser pays the winner."):format(Money(wager))) end
    Say(("%s goes first: /roll %d"):format(first, start))
    Say(NS.CHAT_RULE)
    RefreshWin()
    return true
end

function NS.DeathRollCancel()
    if not Running() then return false end
    game.over, game.cancelled = true, true
    Say(("%s DEATH ROLL: %s vs %s is off."):format(MARK, game.a, game.b))
    RefreshWin()
    return true
end

-- A /roll that the item being rolled on counts: not this game's business.
local function LootRoll(lo, hi)
    local s = NS.RollSession and NS.RollSession()
    if not (s and s.open and lo == 1) then return false end
    for _, t in ipairs(s.types or {}) do
        if t.max == hi then return true end
    end
    return false
end

local function OnRoll(who, n, lo, hi)
    local g = game
    if not Running() or (who ~= g.a and who ~= g.b) then return end
    local other = who == g.a and g.b or g.a
    if who == g.turn and lo == 1 and hi == g.max then
        g.rolls[#g.rolls + 1] = { name = who, n = n, hi = hi }
        if n == 1 then
            g.over, g.loser, g.winner = true, who, other
            Say(NS.CHAT_RULE)
            Say(("%s DEATH ROLL: %s rolled 1. %s wins! %s"):format(MARK, who, other, MARK))
            if g.wager > 0 then Say(("%s owes %s %s."):format(who, other, Money(g.wager))) end
            Say(NS.CHAT_RULE)
        else
            g.max, g.turn = n, other
        end
    elseif LootRoll(lo, hi) then
        return
    elseif who == g.turn then
        -- their turn, the wrong number
        Say(("%s, that was /roll %s and doesn't count. Roll again: /roll %d"):format(who, lo == 1 and tostring(hi) or (lo .. "-" .. hi), g.max))
    else
        Say(("%s, it's %s's turn, that roll doesn't count. %s: /roll %d"):format(who, other, other, g.max))
    end
    RefreshWin()
end

---------------------------------------------------------
--  SECTION: The window
---------------------------------------------------------
local function PlayerItems()
    local items = { { value = "", label = "(pick a player)" } }
    local roster, names = NS.ReadRoster(), {}
    for name in pairs(roster) do names[#names + 1] = name end
    table.sort(names, function(x, y)
        if x:lower() ~= y:lower() then return x:lower() < y:lower() end
        return x < y
    end)
    for _, name in ipairs(names) do
        items[#items + 1] = { value = name, label = "|c" .. NS.ClassColor(roster[name] or nil) .. name .. "|r" }
    end
    return items
end

local function StartNumber() return tonumber(db.deathStart) or 1000 end

local function Wager() return pick.g * 10000 + pick.s * 100 + pick.c end

local function RenderRoll(row, item)
    UI.RenderRow(row, ("|cff888888%d.|r  %s rolled |cffffffff%d|r  |cff888888(1-%d)|r"):format(item.i, Colored(item.name), item.n, item.hi))
end

function RefreshWin()
    if not (win and win:IsShown()) then return end
    local running = Running()
    if not running then
        -- someone who left the group is no longer picked
        local roster = NS.ReadRoster()
        for _, k in ipairs({ "a", "b" }) do
            if pick[k] ~= "" and roster[pick[k]] == nil then pick[k] = "" end
        end
    end
    for _, w in ipairs({ win.a, win.b, win.from, win.gold, win.silver, win.copper }) do
        w:Refresh()
        w:SetActive(not running)
    end
    local problem = not running and NS.DeathRollProblem(pick.a, pick.b, StartNumber()) or nil
    win.start:SetShown(not running)
    win.start:SetEnabled(not problem)
    win.cancel:SetShown(running)
    local g = game
    win.note:SetText(problem or (running and g.wager > 0 and ("Wager: |cffffffff" .. Money(g.wager, true) .. "|r")) or "")
    if running then
        win.status:SetText(("%s to roll: |cffffd100/roll %d|r"):format(Colored(g.turn), g.max))
    elseif g and g.cancelled then
        win.status:SetText("|cff888888Cancelled.|r")
    elseif g then
        win.status:SetText(("%s rolled 1. %s wins%s."):format(Colored(g.loser), Colored(g.winner),
            g.wager > 0 and (" |cffffffff" .. Money(g.wager, true) .. "|r") or ""))
    else
        win.status:SetText("")
    end
    -- the rolls, the newest on top
    local data = {}
    for i = #(g and g.rolls or {}), 1, -1 do
        local r = g.rolls[i]
        data[#data + 1] = { i = i, name = r.name, n = r.n, hi = r.hi }
    end
    win.list:SetData(data)
end

local function Tip(widget, text)
    widget:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine(text)
        GameTooltip:Show()
    end)
    widget:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

local function Build()
    local f = UI.Window({ name = "LootLedgerDeathRoll", title = "Death roll", width = 440, height = 460 })
    local body = f.body
    f.intro = UI.Text(body, "Two players take turns to /roll. Each rolls 1 to the number the last roll landed on. Whoever rolls 1 loses.",
        "GameFontHighlightSmall")
    f.intro:SetPoint("TOPLEFT", 0, 0)
    f.intro:SetWidth(404)
    f.intro:SetJustifyH("LEFT")
    if f.intro.SetWordWrap then f.intro:SetWordWrap(true) end
    local y = -40
    local function Row(label, widget)
        local fs = UI.Text(body, label, "GameFontNormalSmall")
        fs:SetPoint("TOPLEFT", 0, y - 5)
        widget:SetPoint("TOPLEFT", 110, y)
        y = y - 30
        return widget
    end
    local function Player(key)
        return UI.Dropdown(body, 230, PlayerItems, function() return Running() and game[key] or pick[key] end, function(v)
            pick[key] = v or ""
            RefreshWin()
        end)
    end
    f.a = Row("Player 1", Player("a"))
    f.b = Row("Player 2", Player("b"))
    f.from = Row("Start from", UI.Edit(body, 90, true, StartNumber, function(v)
        db.deathStart = math.max(MIN_START, math.min(MAX_START, v))
        RefreshWin()
    end))
    f.from:SetMaxLetters(7) -- up to 1,000,000
    -- the wager: a box each for gold, silver and copper; empty is none
    local function Coin(key, width, letters, unit, hex)
        local e = UI.Edit(body, width, false, function() return pick[key] > 0 and pick[key] or "" end, function(text)
            pick[key] = math.max(0, math.floor(tonumber(text) or 0))
            RefreshWin()
        end)
        e.allowEmpty = true
        e:SetNumeric(true)
        e:SetMaxLetters(letters)
        e.unit = UI.Text(body, "|cff" .. hex .. unit .. "|r", "GameFontHighlight")
        e.unit:SetPoint("LEFT", e, "RIGHT", 4, 0)
        return e
    end
    f.gold = Row("Wager (optional)", Coin("g", 60, 6, "g", "ffd100"))
    f.silver = Coin("s", 34, 2, "s", "c7c7cf")
    f.silver:SetPoint("LEFT", f.gold.unit, "RIGHT", 14, 0)
    f.copper = Coin("c", 34, 2, "c", "eda55f")
    f.copper:SetPoint("LEFT", f.silver.unit, "RIGHT", 14, 0)
    f.start = UI.Button(body, "Start", 110, 22, function()
        -- a number still being typed is taken first
        for _, box in ipairs({ f.from, f.gold, f.silver, f.copper }) do
            if box:HasFocus() then box:ClearFocus() end
        end
        NS.DeathRollStart(pick.a, pick.b, StartNumber(), nil, Wager())
        RefreshWin()
    end)
    f.start:SetPoint("TOPLEFT", 110, y - 4)
    if f.start.SetMotionScriptsWhileDisabled then f.start:SetMotionScriptsWhileDisabled(true) end
    Tip(f.start, "Click to start the death roll.")
    f.cancel = UI.Button(body, "Cancel game", 110, 22, function() NS.DeathRollCancel() end)
    f.cancel:SetPoint("TOPLEFT", 110, y - 4)
    Tip(f.cancel, "Click to cancel the death roll.")
    -- what is wrong, or the wager: from the button to the window's edge, two lines at most
    f.note = UI.Text(body, "", "GameFontDisableSmall")
    f.note:SetPoint("LEFT", f.start, "RIGHT", 10, 0)
    f.note:SetPoint("RIGHT", body, "RIGHT", 0, 0)
    f.note:SetWordWrap(true)
    if f.note.SetMaxLines then f.note:SetMaxLines(2) end
    y = y - 40
    f.status = UI.Text(body, "", "GameFontNormalLarge")
    f.status:SetPoint("TOPLEFT", 0, y)
    f.status:SetPoint("RIGHT", body, "RIGHT", 0, 0)
    f.status:SetWordWrap(false)
    y = y - 26
    f.list = UI.List(body, 404, 18, LIST_ROWS, RenderRoll)
    f.list:SetPoint("TOPLEFT", 0, y)
    f:SetScript("OnShow", function(self)
        NS.ApplyTheme(self)
        RefreshWin()
    end)
    win = f
end

function NS.ShowDeathRoll()
    if not db then return end
    if not win then Build() end
    win:Show()
    if win.Raise then win:Raise() end
    RefreshWin()
end

function NS.DeathRollWindow() return win end

---------------------------------------------------------
--  SECTION: Events
---------------------------------------------------------
local ev = CreateFrame("Frame")
ev:SetScript("OnEvent", function(_, event, text)
    if event == "GROUP_ROSTER_UPDATE" then
        pcall(RefreshWin)
    elseif Running() and NS.RollParse then
        local ok, who, n, lo, hi = pcall(NS.RollParse, text)
        if ok and who and n then
            local fine, err = pcall(OnRoll, who, n, lo, hi)
            if not fine then NS.rollError = "death roll: " .. tostring(err) end
        end
    end
end)

NS.onLoad[#NS.onLoad + 1] = function()
    db = NS.db
    pcall(ev.RegisterEvent, ev, "CHAT_MSG_SYSTEM")
    pcall(ev.RegisterEvent, ev, "GROUP_ROSTER_UPDATE")
end
