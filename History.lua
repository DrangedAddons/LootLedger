---------------------------------------------------------
--  LootLedger - main window
--  Author: Dranged
---------------------------------------------------------
-- Tabs across the top: "Loot history" (this file), "Raid groups" (the group
-- editor, Members.lua) and "Raid calendar" (Calendar.lua). Each tab has a page below the tab row; one is shown at a time.
--
-- Loot history. Top: the group whose history is shown ("Pick-up runs" or a raid group), the
-- buttons to make and edit raid groups, invite one and start or end its run,
-- and the group's two roles. Left: that group's sessions, newest first, with
-- the group you are in right now on top while you aren't inside yet. Right: the picked session, as a
-- grid of players by bosses (Grid.lua) or as a list by boss, one line per drop.
-- A raid group's list starts with "Summary": its members, their loot totals for
-- the phase and its next planned raid (Summary.lua). That is what it opens on.
-- Under it comes the group's next raid from the calendar ("next", or "now" once
-- it has started): picked, it shows the group's members as that raid's roster.
local ADDON, NS = ...
local UI = NS.UI

local frame, runList, lootList, grid, statusText, emptyText, runsLabel
local summary
local TABS = {
    { key = "groups", label = "Groups" },
    { key = "loot", label = "Loot history" },
    { key = "master", label = "Loot master" },
    { key = "calendar", label = "Raid calendar" },
    -- right: at the far end of the row, apart from the tabs that are about a run
    { key = "settings", label = "Settings", right = true },
}
local TAB_W, TAB_H = 150, 26
local tabButtons, pages, tab = {}, {}, "groups"
local summaryRows = {} -- the "Summary" line of each raid group's session list, by group id
local runHeads = {}    -- the names over the sessions list's columns

-- Not a session: the first line of a raid group's list. It carries draft = true
-- so that everything that acts on a real session leaves it alone.
local function SummaryRow(g)
    local row = summaryRows[g.id]
    if not row then
        row = { draft = true, summary = true, group = g.id, start = 0, bosses = {}, loot = {}, roster = {} }
        summaryRows[g.id] = row
    end
    row.inst = g.name
    return row
end

-- A raid from the calendar as a line of the session list. Like the summary it
-- is no session (draft = true). Its roster is the group's member list, so the
-- grid shows who is meant to come. There are up to two per raid group: its raid
-- that is on now or comes next (always), and one opened from the calendar that
-- has no session of its own (`focus`, until the window is closed).
local planRows, focusRow, focus = {}, nil, nil

local function FillPlanRow(row, g, occ)
    local now = NS.Now()
    row.group, row.occ, row.inst, row.start = g.id, occ, NS.PlanLabel(occ.plan), occ.t
    row.now = occ.t <= now and occ.t + NS.PLAN_LASTS > now
    row.past = occ.t + NS.PLAN_LASTS <= now
    for name in pairs(row.roster) do row.roster[name] = nil end
    for name, cls in pairs(NS.Members(g)) do row.roster[name] = cls end
    return row
end

local function PlanRow(g)
    local occ = NS.NextRaid(g.id)
    if not occ then return nil end
    local row = planRows[g.id]
    if not row then
        row = { draft = true, planned = true, isNext = true, bosses = {}, loot = {}, roster = {} }
        planRows[g.id] = row
    end
    return FillPlanRow(row, g, occ)
end

-- The line for the raid opened from the calendar, when it is this group's, is
-- still planned, and isn't the line the group has anyway.
local function FocusRow(g, nextRow)
    if not focus or focus.plan.group ~= g.id or not NS.PlanStands(focus.plan, focus.day) then return nil end
    if nextRow and nextRow.occ.plan == focus.plan and nextRow.occ.day == focus.day then return nil end
    focusRow = focusRow or { draft = true, planned = true, bosses = {}, loot = {}, roster = {} }
    return FillPlanRow(focusRow, g, focus)
end
local listHeads = {}
local selected  -- the run shown on the right

---------------------------------------------------------
--  SECTION: Days, months and years in the sessions list
---------------------------------------------------------
-- The sessions of one night fold into a day line, a night with one session
-- too, so that every night reads the same (a night is NS.Night's: a raid that
-- runs past midnight stays on the evening's date). Everything before this month folds into a line for its
-- month, and everything before this year into a line for its year, with the
-- months inside. A click on such a line opens or closes it. Today's line
-- starts out open and every other one closed; a line opened or closed by hand
-- stays that way (NS.FoldState).
-- A line is no session: like the summary it carries draft = true, so that
-- everything that acts on a real session leaves it alone. fold: its key
-- ("d:2026-12-06", "m:2026-11", "y:2025"). n and drops: the sessions under it
-- and the loot shown in them. open: how it stands.
-- The summary, the planned raids and the current group stay above them all.
local foldRows = {}

local function FoldOpen(key, level, today)
    local closed = NS.FoldState(key)
    if closed ~= nil then return not closed end
    return level == "day" and key == "d:" .. today
end

-- The lines a session is under, outermost first: { key, level }.
local function FoldChain(run, today)
    local d = NS.Night(run.start)
    local chain = {}
    if d:sub(1, 4) ~= today:sub(1, 4) then chain[#chain + 1] = { "y:" .. d:sub(1, 4), "year" } end
    if d:sub(1, 7) ~= today:sub(1, 7) then chain[#chain + 1] = { "m:" .. d:sub(1, 7), "month" } end
    chain[#chain + 1] = { "d:" .. d, "day" }
    return chain
end

local FOLD_LABEL = { day = "%d %b", month = "%b %Y", year = "%Y" }
local FOLD_TITLE = { day = "%A %d %B %Y", month = "%B %Y", year = "%Y" }

-- The list as it is drawn: the sessions under a closed line left out.
local function FoldRuns(runs)
    if NS.db.groupDays == false then return runs end
    local today = NS.Night()
    local chainOf, stats = {}, {}
    for _, r in ipairs(runs) do
        if not r.draft then
            local chain = FoldChain(r, today)
            chainOf[r] = chain
            local drops = NS.ShownCount(r)
            for _, c in ipairs(chain) do
                -- t: a time inside the night, for the line's date
                local st = stats[c[1]] or { n = 0, drops = 0, t = (r.start or 0) - 6 * 3600 }
                stats[c[1]] = st
                st.n, st.drops = st.n + 1, st.drops + drops
            end
        end
    end
    local out, seen = {}, {}
    for _, r in ipairs(runs) do
        local visible = true
        for _, c in ipairs(chainOf[r] or {}) do
            local key, level = c[1], c[2]
            local open = FoldOpen(key, level, today)
            if visible and not seen[key] then
                seen[key] = true
                local h = foldRows[key]
                if not h then
                    h = { fold = key, level = level, draft = true, bosses = {}, loot = {}, roster = {} }
                    foldRows[key] = h
                end
                local st = stats[key]
                h.n, h.drops, h.start, h.open = st.n, st.drops, st.t, open
                h.label, h.inst = date(FOLD_LABEL[level], st.t), date(FOLD_TITLE[level], st.t)
                out[#out + 1] = h
            end
            visible = visible and open
        end
        if visible then out[#out + 1] = r end
    end
    return out
end

-- Opens the lines a session is under, for one that is picked from elsewhere
-- (the calendar, the run being recorded) and has to be on screen.
local function Reveal(run)
    if not run or run.draft or NS.db.groupDays == false then return end
    local today = NS.Night()
    for _, c in ipairs(FoldChain(run, today)) do
        if not FoldOpen(c[1], c[2], today) then NS.SetFold(c[1], false, true) end
    end
end

local COL_ITEM, COL_WHO, COL_HOW = 320, 220, 280

function NS.ClassColor(cls)
    local c = cls and RAID_CLASS_COLORS and RAID_CLASS_COLORS[cls]
    if not c then return "ffffffff" end
    return c.colorStr or ("ff%02x%02x%02x"):format(c.r * 255, c.g * 255, c.b * 255)
end

local ClassColor = NS.ClassColor

function NS.ItemIcon(id)
    local get = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
    if type(get) ~= "function" then return nil end
    local ok, icon = pcall(get, id)
    return ok and icon or nil
end
local ItemIcon = NS.ItemIcon

function NS.InsertLink(e)
    local insert = ChatEdit_InsertLink or (ChatFrameUtil and ChatFrameUtil.InsertLink)
    if insert then pcall(insert, NS.ItemLink(e)) end
end

---------------------------------------------------------
--  SECTION: Menus at the cursor
---------------------------------------------------------
local anchor
local function AtCursor(width)
    anchor = anchor or CreateFrame("Frame", nil, UIParent)
    local x, y = GetCursorPosition()
    local scale = UIParent:GetEffectiveScale()
    anchor:ClearAllPoints()
    anchor:SetSize(width or 240, 1)
    anchor:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / scale, y / scale)
    return anchor
end

NS.AtCursor = AtCursor

---------------------------------------------------------
--  SECTION: Selecting sessions, and their menus
---------------------------------------------------------
-- A click selects one session. Shift-click selects every session from the last
-- one clicked to this one; Ctrl-click adds or takes away one. Right-click on a
-- selection of several opens a menu for all of them (combine, copy, move,
-- delete); on one session, that session's own menu.
-- picked: the sessions selected. anchor: where a Shift-click's range starts.
local picked, anchor = {}, nil

local function Pickable(r) return r ~= nil and not r.draft end

local function PickedCount()
    local n = 0
    for _ in pairs(picked) do n = n + 1 end
    return n
end

local function PickOnly(r)
    for k in pairs(picked) do picked[k] = nil end
    if Pickable(r) then picked[r] = true end
    anchor = Pickable(r) and r or nil
end

-- The sessions selected, oldest first.
local function PickedList()
    local list = {}
    for r in pairs(picked) do list[#list + 1] = r end
    table.sort(list, function(a, b)
        if (a.start or 0) ~= (b.start or 0) then return (a.start or 0) < (b.start or 0) end
        return (a.id or 0) < (b.id or 0)
    end)
    return list
end

-- A left click on a line of the session list, with the keys held.
local function PickClick(list, run)
    if Pickable(run) and IsShiftKeyDown() and anchor and anchor ~= run then
        local from, to
        for i, r in ipairs(list.data) do
            if r == anchor then from = i end
            if r == run then to = i end
        end
        if from and to then
            local start = anchor
            for k in pairs(picked) do picked[k] = nil end
            for i = math.min(from, to), math.max(from, to) do
                if Pickable(list.data[i]) then picked[list.data[i]] = true end
            end
            anchor = start
            return run
        end
    elseif Pickable(run) and IsControlKeyDown() and PickedCount() > 0 then
        if picked[run] and PickedCount() > 1 then
            picked[run] = nil
            -- taken away: show another of those still selected
            if selected == run then return PickedList()[1] end
            return selected
        end
        picked[run] = true
        anchor = run
        return run
    end
    PickOnly(run)
    return run
end

-- A session's note is typed in a small window of its own.
local noteWin
local function NoteWindow()
    if noteWin then return noteWin end
    local f = UI.Window({ name = "LootLedgerNote", title = "Session note", width = 440, height = 150 })
    f.label = UI.Text(f.body, "", "GameFontHighlightSmall")
    f.label:SetPoint("TOPLEFT", 0, 0)
    f.label:SetWidth(400)
    f.label:SetWordWrap(false)
    local function Save()
        local text = f.edit:GetText()
        for _, r in ipairs(f.runs or {}) do NS.SetRunNote(r, text) end
        f:Hide()
    end
    f.edit = CreateFrame("EditBox", "LootLedgerNoteEdit", f.body, "InputBoxTemplate")
    f.edit:SetSize(394, 20)
    f.edit:SetPoint("TOPLEFT", 6, -22)
    f.edit:SetAutoFocus(false)
    f.edit:SetMaxLetters(NS.NOTE_MAX)
    f.edit:SetScript("OnEnterPressed", Save)
    f.edit:SetScript("OnEscapePressed", function() f:Hide() end)
    f.cancel = UI.Button(f.body, "Cancel", 80, 22, function() f:Hide() end)
    f.cancel:SetPoint("BOTTOMRIGHT", 0, 0)
    f.save = UI.Button(f.body, "Save", 80, 22, Save)
    f.save:SetPoint("RIGHT", f.cancel, "LEFT", -8, 0)
    f.hint = UI.Text(f.body, "Empty removes the note.", "GameFontDisableSmall")
    f.hint:SetPoint("BOTTOMLEFT", 0, 4)
    noteWin = f
    return f
end
function NS.NoteWindow() return noteWin end

-- Opens it for one session, or for several at once.
local function EditNote(runs)
    local f = NoteWindow()
    f.runs = runs
    local r = runs[1]
    f.label:SetText(#runs == 1 and ("%s, %s"):format(NS.RunName(r), date("%d %b %H:%M", r.start)) or ("%d sessions"):format(#runs))
    f.edit:SetText(r.note or "")
    f:Show()
    if f.Raise then f:Raise() end
    f.edit:SetFocus()
    f.edit:HighlightText()
end

-- Tags sessions with a group (the pick-up runs: with none). The window goes to
-- that group, so they stay on screen.
local function TagRuns(runs, id)
    local g = NS.Group(id)
    if not g then return end
    local n, last = 0, nil
    for _, r in ipairs(runs) do
        if r.group ~= id and not r.draft then
            NS.MoveRun(r, id)
            n, last = n + 1, r
        end
    end
    if n == 0 then return end
    NS.SetViewGroup(id, true)
    local what = g.pickup and "group tag removed" or ("tagged as " .. g.name)
    if n == 1 then
        NS.Print(("%s, %s: %s."):format(NS.RunName(last), date("%d %b %H:%M", last.start), what))
    else
        NS.Print(("%d sessions: %s."):format(n, what))
    end
end

-- The Summary line as a link: the phase the summary is showing (Share.lua).
function NS.LinkSummary(row, onlyOpen)
    local g = row and row.summary and NS.Group(row.group)
    if not g or g.pickup then return false end
    local index = #NS.Phases(g)
    if summary and summary.g == g then index = summary:PhaseShown() end
    return NS.LinkPhase(g, index, onlyOpen)
end

-- A session is tagged with a raid group, or with none: then it is a pick-up
-- run. It can have a note as well.
local function RunMenu(run)
    local items = { { value = "copy", label = "Copy this run as a table" }, { value = "link", label = "Link in chat" } }
    for _, g in ipairs(NS.AllGroups()) do
        if g.id ~= run.group and not g.pickup then items[#items + 1] = { value = g.id, label = "Tag as " .. g.name } end
    end
    if run.group ~= NS.PICKUP then items[#items + 1] = { value = NS.PICKUP, label = "Remove the group tag" } end
    items[#items + 1] = { value = "note", label = run.note and "Edit the note" or "Add a note" }
    if run.note then items[#items + 1] = { value = "nonote", label = "Remove the note" } end
    -- what was merged in from another player's session can be taken out again (Share.lua)
    for i, m in ipairs(run.merged or {}) do
        items[#items + 1] = { value = "unmerge:" .. i, label = "Undo the merge from " .. tostring(m.who) }
    end
    items[#items + 1] = { value = "delete", label = "Delete this run" }
    -- says how, when there is another session of this instance to combine it with
    for _, r in ipairs(NS.AllRuns()) do
        if r ~= run and r.group == run.group then
            items[#items + 1] = { value = "hint", label = "|cff888888Shift-click sessions to combine them|r" }
            break
        end
    end
    UI.OpenMenu(AtCursor(), items, nil, function(v)
        if v == "copy" then
            NS.ShowExport({ run }, nil, NS.RunName(run))
        elseif v == "link" then
            NS.LinkRun(run)
        elseif v == "note" then
            EditNote({ run })
        elseif v == "nonote" then
            NS.SetRunNote(run, nil)
        elseif v == "delete" then
            NS.Confirm(("Delete the %s run from %s and its %d drops? This can't be undone."):format(
                NS.RunName(run), date("%d %b", run.start), #run.loot), function() NS.DeleteRun(run) end)
        elseif type(v) == "string" and v:find("^unmerge:") then
            local index = tonumber(v:match("%d+"))
            local m = run.merged and run.merged[index]
            if m then
                NS.Confirm(("Take out what was merged in from %s? %d drops go, %d go back to how you had them."):format(
                    tostring(m.who), m.added or 0, m.changed or 0), function()
                    if run.merged and run.merged[index] == m then NS.UnmergeRun(run, index) end
                end)
            end
        elseif v ~= "hint" then
            TagRuns({ run }, v)
        end
    end)
end

-- The menu for several sessions selected together.
local function MultiMenu()
    local list = PickedList()
    local n = #list
    if n < 2 then return end
    -- why they can't be combined, when they can't; names: their instances, each once
    local why, drops, names, seen = nil, 0, {}, {}
    for i, r in ipairs(list) do
        if r.group ~= list[1].group then
            why = "only sessions of one raid group"
        elseif i > 1 and not NS.CanCombine(list[1], r) then
            why = why or "not with the session being recorded"
        end
        drops = drops + #r.loot
        local name = NS.RunName(r)
        if not seen[name] then
            seen[name] = true
            names[#names + 1] = name
        end
    end
    local span = date("%d %b %H:%M", list[1].start) .. " to " .. date("%d %b %H:%M", list[n].start)
    local items = {}
    if not why then
        items[1] = { value = "combine", label = ("Combine these %d sessions into one"):format(n) }
    else
        items[1] = { value = "hint", label = "|cff888888Combine: " .. why .. "|r" }
    end
    items[#items + 1] = { value = "copy", label = ("Copy these %d as a table"):format(n) }
    local tagged = false
    for _, r in ipairs(list) do
        if r.group ~= NS.PICKUP then tagged = true end
    end
    for _, g in ipairs(NS.AllGroups()) do
        if not g.pickup then items[#items + 1] = { value = g.id, label = ("Tag these %d as %s"):format(n, g.name) } end
    end
    if tagged then items[#items + 1] = { value = NS.PICKUP, label = ("Remove the group tag from these %d"):format(n) } end
    items[#items + 1] = { value = "note", label = ("Note on these %d"):format(n) }
    items[#items + 1] = { value = "delete", label = ("Delete these %d sessions"):format(n) }
    UI.OpenMenu(AtCursor(), items, nil, function(v)
        if v == "combine" then
            NS.Confirm(("Make these %d sessions (%s, %s) one session? This can't be undone."):format(n, table.concat(names, " + "), span), function()
                local kept = list[1]
                for i = 2, n do kept = NS.CombineRuns(kept, list[i]) or kept end
                selected = kept
                PickOnly(kept)
                NS.RefreshHistory()
            end)
        elseif v == "copy" then
            NS.ShowExport(list, nil, n .. " sessions")
        elseif v == "note" then
            EditNote(list)
        elseif v == "delete" then
            NS.Confirm(("Delete these %d sessions (%s) and their %d drops? This can't be undone."):format(n, span, drops), function()
                for _, r in ipairs(list) do NS.DeleteRun(r) end
            end)
        elseif v ~= "hint" then
            TagRuns(list, v)
        end
    end)
end

-- Which boss a drop is under is the corpses' and the loot lists' to say
-- (Capture.lua). For the drop they get wrong there is a fallback by hand: the
-- session's kills in the order of its columns, then the trash of each instance
-- it holds. { value, label, index = run.bosses index | trash = true, inst }
function NS.MoveTargets(run)
    local items = {}
    local cols, several = NS.Columns(run)
    for _, col in ipairs(cols) do
        if col.trash then
            items[#items + 1] = { value = "t" .. (col.inst or ""), trash = true, inst = col.inst,
                label = several and ("Trash: " .. (col.inst or "?")) or "Trash" }
        elseif col.index and not col.missing then
            items[#items + 1] = { value = "b" .. col.index, index = col.index, label = col.name or "Boss" }
        end
    end
    return items
end

-- The target a drop is under now, as MoveTargets values it.
function NS.MoveValue(run, e)
    if e.src == "boss" then return "b" .. tostring(e.boss) end
    return "t" .. (e.inst or run.inst or "")
end

-- A drop moved by hand stays where it was put (e.hand): the loot lists are
-- not asked about it again. What it was seen on (e.mob) is kept.
function NS.MoveEntry(run, e, target)
    if target.trash then
        e.src, e.boss = "trash", nil
        e.inst = (target.inst and target.inst ~= run.inst) and target.inst or nil
    else
        if not run.bosses[target.index] then return false end
        e.src, e.boss, e.inst = "boss", target.index, nil
    end
    e.guess, e.db, e.hand = nil, nil, true
    NS.Changed()
    return true
end

-- Who a drop can be given to by hand: everyone who was in the session, and
-- whoever holds a drop of it, by name. { value = name, label = the name in its
-- class colour }
function NS.MovePlayers(run, e)
    local cls = {}
    for name, class in pairs(run.roster or {}) do cls[name] = class or false end
    for _, x in ipairs(run.loot or {}) do
        -- what was sent to be disenchanted can be under a name that is nobody's
        if x.to and cls[x.to] == nil and (x.tag ~= "de" or x == e) then cls[x.to] = x.cls or false end
    end
    local names = {}
    for name in pairs(cls) do names[#names + 1] = name end
    table.sort(names)
    local items = {}
    for i, name in ipairs(names) do
        items[i] = { value = name, label = "|c" .. ClassColor(cls[name] or nil) .. name .. "|r" }
    end
    return items
end

-- Gives a drop to another player of the session. How it was got (the roll,
-- the master looter) stays as it was recorded, and so does who had it first
-- (e.moved), until it is given back to them. Its mark is worked out again for
-- the new holder: the trash holder's and the disenchanter's are theirs alone.
function NS.MoveToPlayer(run, e, name)
    if type(name) ~= "string" or name == "" or name == e.to then return false end
    local first = e.moved or e.to
    e.moved = (first ~= name) and first or nil
    local class = (run.roster or {})[name] or NS.ClassOf(name)
    if not class then
        for _, x in ipairs(run.loot or {}) do
            if x.to == name and x.cls then class = x.cls break end
        end
    end
    e.to, e.cls = name, class or nil
    e.held = nil -- given to somebody: no longer waiting to be handed out
    e.tag = NS.TagFor(run, e)
    -- one the loot master still has on the list to hand out (Rolls.lua)
    if NS.RollMoved then NS.RollMoved(e, name) end
    NS.Changed()
    return true
end

function NS.EntryMenu(run, e)
    local items = {
        { value = "de", label = e.tag == "de" and "Not for disenchanting" or "Mark as disenchanted" },
        { value = "bank", label = e.tag == "bank" and "Not held by the trash holder" or "Mark as held by the trash holder" },
        { value = "spec", label = NS.IsOffSpec(e) and "Mark as main spec" or "Mark as off spec" },
    }
    -- waiting with whoever has it to be handed out, or theirs
    if e.tag == nil and e.to then
        items[#items + 1] = { value = "held", label = NS.IsHeld(e) and ("Mark as " .. e.to .. "'s loot") or "Mark as unassigned" }
    end
    -- only with somewhere to move it: a session with no kill has its trash alone
    if not run.draft and #(run.bosses or {}) > 0 then
        items[#items + 1] = { value = "move", label = "Move to boss" }
    end
    -- and only with somebody else to give it to
    local players = NS.MovePlayers(run, e)
    if #players > 1 then
        items[#items + 1] = { value = "who", label = "Move to player" }
    end
    -- to be decided again: back on the loot master's list, or that and its roll started
    if not run.draft and NS.RollFromLog then
        items[#items + 1] = { value = "pool", label = "Put back on the Loot master list" }
        items[#items + 1] = { value = "roll", label = "Re-roll this item" }
    end
    items[#items + 1] = { value = "ignore", label = "Ignore this item from now on" }
    items[#items + 1] = { value = "delete", label = "Delete this drop" }
    UI.OpenMenu(AtCursor(), items, nil, function(v)
        if v == "roll" then
            NS.RollFromLog(run, e)
            return
        elseif v == "pool" then
            local _, was = NS.ListFromLog(run, e)
            NS.Print(NS.ItemLink(e) .. (was and " is on the Loot master list already." or " is back on the Loot master list."))
            return
        elseif v == "move" then
            local targets = NS.MoveTargets(run)
            UI.OpenMenu(AtCursor(), targets, NS.MoveValue(run, e), function(to)
                for _, t in ipairs(targets) do
                    if t.value == to then NS.MoveEntry(run, e, t) end
                end
            end)
            return
        elseif v == "spec" then
            NS.SetOffSpec(e, not NS.IsOffSpec(e))
            return
        elseif v == "who" then
            UI.OpenMenu(AtCursor(), players, e.to, function(name) NS.MoveToPlayer(run, e, name) end)
            return
        elseif v == "ignore" then
            NS.SetIgnored(e.item, true, NS.ItemName(e))
            NS.Print(NS.ItemLink(e) .. " is ignored from now on: still recorded, never shown. Settings lists the ignored items.")
            return
        elseif v == "held" then
            e.held = (not NS.IsHeld(e)) or nil
        elseif v == "de" or v == "bank" then
            e.tag = (e.tag ~= v) and v or nil
        elseif v == "delete" then
            NS.Confirm(("Delete %s (%s) from the log? This can't be undone."):format(NS.ItemName(e), e.to or "?"),
                function() NS.DeleteEntry(run, e) end)
            return
        else
            return
        end
        NS.Changed()
    end)
end

---------------------------------------------------------
--  SECTION: Rows
---------------------------------------------------------
-- The sessions list is in columns: date, time, instance, drops, and the tag:
-- the raid group the session is tagged with, and its note.
local RUN_W = 370
local RUN_X = { date = 6, time = 54, inst = 96, count = 222, tag = 256 }
local RUN_COL = { date = 46, time = 40, inst = 124, count = 26, tag = RUN_W - 12 - 256 - 4 }
NS.RUN_COLS = { x = RUN_X, w = RUN_COL }
local NOTE_HEX = "|cff9fc5e8"

local function RunCells(row)
    if row.cells then return row.cells end
    local c = {}
    for key, x in pairs(RUN_X) do
        local fs = UI.Text(row, "", key == "tag" and "GameFontHighlightSmall" or "GameFontHighlight")
        fs:SetPoint("LEFT", row, "LEFT", x, 0)
        fs:SetWidth(RUN_COL[key])
        fs:SetWordWrap(false)
        fs:SetJustifyH(key == "count" and "RIGHT" or "LEFT")
        c[key] = fs
    end
    row.cells = c
    return c
end

-- wide: the first cell runs over the time's column too ("Summary", "now")
local function SetRunRow(row, day, time, inst, count, tag, wide)
    UI.RenderRow(row, "")
    local c = RunCells(row)
    c.date:SetWidth(wide and (RUN_X.inst - RUN_X.date - 4) or RUN_COL.date)
    c.date:SetText(day or "")
    c.time:SetText(time or "")
    c.inst:SetText(inst or "")
    c.count:SetText(count or "")
    c.tag:SetText(tag or "")
    -- the whole line, as one text
    local parts = {}
    for _, v in ipairs({ day or "", time or "", inst or "", count or "", tag or "" }) do
        if v ~= "" then parts[#parts + 1] = tostring(v) end
    end
    row.line = table.concat(parts, "  ")
end

-- What a session's tag column says: its raid group in gold, then its note.
function NS.RunTagText(run)
    local g = run.group ~= NS.PICKUP and NS.Group(run.group)
    local out = g and ("|cffffd100" .. g.name .. "|r") or ""
    if run.note then out = out .. (out ~= "" and "  " or "") .. NOTE_HEX .. run.note .. "|r" end
    return out
end

local function RenderRun(row, run)
    -- a day, month or year line: lit, with + or - in front
    if not row.foldBack then
        row.foldBack = row:CreateTexture(nil, "BACKGROUND")
        row.foldBack:SetAllPoints()
        row.foldBack:SetColorTexture(1, 1, 1, 0.05)
    end
    row.foldBack:SetShown(run.fold ~= nil)
    if run.fold then
        SetRunRow(row, (run.open and "|cffffd100-|r " or "|cffffd100+|r ") .. "|cffffd100" .. run.label .. "|r", nil,
            ("|cff888888%d session%s|r"):format(run.n, run.n == 1 and "" or "s"), "|cff888888" .. run.drops .. "|r", nil, true)
    elseif run.summary then
        local g = NS.Group(run.group)
        local phases = g and NS.Phases(g) or {}
        SetRunRow(row, "|cffffd100Summary|r", nil, "|cff888888" .. (phases[#phases] and phases[#phases].name or "") .. "|r", nil, nil, true)
    elseif run.planned then
        local tag = run.now and "|cff40ff40now|r" or run.isNext and "|cffffd100next|r" or run.past and "|cff888888missed|r"
            or "|cffffd100planned|r"
        SetRunRow(row, "|cffbbbbbb" .. date("%d %b", run.start) .. "|r", "|cffbbbbbb" .. date("%H:%M", run.start) .. "|r", run.inst, nil, tag)
    elseif run.draft then
        local n = 0
        for _ in pairs(run.roster) do n = n + 1 end
        SetRunRow(row, "|cff40ff40now|r", nil, "Current group", "|cff888888" .. n .. "|r", nil, true)
    else
        -- the session being recorded has its date in green
        -- and one imported from another player in the blue of its link
        local hex = NS.CurrentRun() == run and "|cff40ff40" or run.from and "|cff66ccff" or "|cffbbbbbb"
        SetRunRow(row, hex .. date("%d %b", run.start) .. "|r", hex .. date("%H:%M", run.start) .. "|r", NS.RunName(run),
            "|cff888888" .. NS.ShownCount(run) .. "|r", NS.RunTagText(run))
    end
    -- one of several selected together (the one shown has the list's own mark)
    if not row.multi then
        row.multi = row:CreateTexture(nil, "BACKGROUND")
        row.multi:SetAllPoints()
    end
    local ar, ag, ab = NS.AccentColor()
    row.multi:SetColorTexture(ar, ag, ab, 0.16)
    row.multi:SetShown(picked[run] == true and run ~= selected and PickedCount() > 1)
    if not row.llTip then
        row.llTip = true
        row:SetScript("OnEnter", function(self)
            local r = self.item
            if not r then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine(r.also and NS.RunName(r) or r.inst)
            if r.fold then
                GameTooltip:AddLine(("%d session%s, %d loot"):format(r.n, r.n == 1 and "" or "s", r.drops), 1, 1, 1)
                GameTooltip:AddLine(r.open and "Click to collapse." or "Click to expand.", 0.6, 0.6, 0.6)
                GameTooltip:Show()
                return
            end
            if r.summary then
                GameTooltip:AddLine("The group's members with what each has", 1, 1, 1)
                GameTooltip:AddLine("been given this phase, and its next raid.", 1, 1, 1)
                GameTooltip:AddLine("Shift-click while typing in chat to link the phase", 0.6, 0.6, 0.6)
                GameTooltip:Show()
                return
            end
            if r.planned then
                local p = r.occ.plan
                GameTooltip:AddLine(date("%A %d %B %Y, %H:%M", r.start), 1, 1, 1)
                GameTooltip:AddLine("Planned in the calendar, " .. NS.RepeatText(p), 1, 1, 1)
                if p.note and p.inst then GameTooltip:AddLine(p.note, 0.6, 0.6, 0.6) end
                if r.now then
                    GameTooltip:AddLine("On now", 0.25, 1, 0.25)
                elseif r.past then
                    GameTooltip:AddLine("Nothing was recorded for this one.", 1, 0.5, 0.25)
                else
                    local days = r.occ.day - NS.DayOf()
                    GameTooltip:AddLine(days == 0 and "Today" or days == 1 and "Tomorrow" or ("In %d days"):format(days), 1, 0.82, 0)
                end
                if not r.past then
                    GameTooltip:AddLine("Shows the group's members. Recording starts", 0.6, 0.6, 0.6)
                    GameTooltip:AddLine("when you start the group's run and zone in.", 0.6, 0.6, 0.6)
                end
                GameTooltip:AddLine("Right-click to open it in the calendar", 0.6, 0.6, 0.6)
                GameTooltip:Show()
                return
            end
            if r.draft then
                GameTooltip:AddLine("The group you are in. Nothing is saved until", 1, 1, 1)
                GameTooltip:AddLine("you enter a dungeon or raid.", 1, 1, 1)
                GameTooltip:Show()
                return
            end
            GameTooltip:AddLine(date("%A %d %B %Y, %H:%M", r.start), 1, 1, 1)
            local rg = r.group ~= NS.PICKUP and NS.Group(r.group)
            GameTooltip:AddLine(rg and ("Tagged: " .. rg.name) or "No group tag: a pick-up run", rg and 1 or 0.6, rg and 0.82 or 0.6, rg and 0 or 0.6)
            if r.note then GameTooltip:AddLine("Note: " .. r.note, 0.62, 0.77, 0.91, true) end
            local n = NS.ShownCount(r)
            GameTooltip:AddLine(("%d bosses, %d drops"):format(#r.bosses, n), 1, 1, 1)
            if #r.loot > n then
                GameTooltip:AddLine(("%d more recorded below the quality shown"):format(#r.loot - n), 0.6, 0.6, 0.6)
            end
            if NS.CurrentRun() == r then GameTooltip:AddLine("Being recorded now", 0.25, 1, 0.25) end
            if r.prov then
                GameTooltip:AddLine("Open, not locked in yet", 1, 0.5, 0.25)
            elseif r.lock then
                GameTooltip:AddLine("Lockout " .. r.lock, 0.6, 0.6, 0.6)
            end
            if r.char then GameTooltip:AddLine("Recorded on " .. r.char, 0.6, 0.6, 0.6) end
            if r.from then
                GameTooltip:AddLine(("Imported from %s, %s"):format(tostring(r.from.who), date("%d %b %Y", r.from.t or r.start)), 0.4, 0.8, 1)
            end
            for _, m in ipairs(r.merged or {}) do
                GameTooltip:AddLine(("Merged in from %s, %s: %d drops added, %d changed"):format(tostring(m.who), date("%d %b %Y", m.t or r.start),
                    m.added or 0, m.changed or 0), 0.4, 0.8, 1)
            end
            GameTooltip:AddLine("Right-click for options", 0.6, 0.6, 0.6)
            GameTooltip:AddLine("Shift-click while typing in chat to link it", 0.6, 0.6, 0.6)
            GameTooltip:AddLine("Shift-click another to select them all,", 0.6, 0.6, 0.6)
            GameTooltip:AddLine("Ctrl-click to add one: then right-click", 0.6, 0.6, 0.6)
            GameTooltip:Show()
        end)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
end

-- A drop's tooltip is two boxes. LootLedger's own, first: who got it and how,
-- where it dropped, and the loot master's roll when there was one. Under it
-- the item's tooltip (GameTooltip), which the game and other addons fill as
-- they do anywhere. Ours sits on top of that one, or to its left when there is
-- no room above it.
local entryTip
local TIP_PAD, TIP_GAP = 10, 24
local function EntryTipFrame()
    if entryTip then return entryTip end
    local f = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
    UI.Backdrop(f, 0.04, 0.04, 0.05, 0.97)
    f:SetFrameStrata("TOOLTIP")
    f:SetFrameLevel(50)
    f.left, f.right, f.lines = {}, {}, {}
    f:Hide()

    -- lines: { left, right, r, g, b }; the first is the heading
    function f:Fill(lines)
        self.lines = lines
        local y, wide = TIP_PAD, 0
        for i = 1, math.max(#lines, #self.left) do
            local line = lines[i]
            local l, r = self.left[i], self.right[i]
            if line and not l then
                local font = i == 1 and "GameTooltipHeaderText" or "GameTooltipText"
                l, r = UI.Text(self, "", font), UI.Text(self, "", font)
                r:SetJustifyH("RIGHT")
                self.left[i], self.right[i] = l, r
            end
            if l then
                l:SetShown(line ~= nil)
                r:SetShown(line ~= nil and line[2] ~= nil)
            end
            if line then
                l:ClearAllPoints()
                l:SetPoint("TOPLEFT", TIP_PAD, -y)
                l:SetText(line[1])
                l:SetTextColor(line[3] or 1, line[4] or 1, line[5] or 1)
                local w = l:GetStringWidth() or 0
                if line[2] then
                    r:ClearAllPoints()
                    r:SetPoint("TOPRIGHT", -TIP_PAD, -y)
                    r:SetText(line[2])
                    w = w + TIP_GAP + (r:GetStringWidth() or 0)
                end
                wide = math.max(wide, w)
                y = y + (i == 1 and 20 or 15)
            end
        end
        self.wide = math.max(200, wide + TIP_PAD * 2)
        self:SetHeight(y + TIP_PAD - 2)
    end

    -- On top of the item's tooltip and as wide as it; left of it when the top
    -- of the screen is in the way.
    function f:Place()
        local tip = GameTooltip
        local ok, above = pcall(function()
            local top = tip:GetTop()
            if not top then return true end
            return UIParent:GetTop() * UIParent:GetEffectiveScale() - top * tip:GetEffectiveScale()
                >= (self:GetHeight() + 2) * self:GetEffectiveScale()
        end)
        if not ok then above = true end
        local w = self.wide
        if above then w = math.max(w, tip:GetWidth() or 0) end
        if self:GetWidth() ~= w then self:SetWidth(w) end
        if above == self.above then return end
        self.above = above
        self:ClearAllPoints()
        if above then
            self:SetPoint("BOTTOMLEFT", tip, "TOPLEFT", 0, 2)
        else
            self:SetPoint("TOPRIGHT", tip, "TOPLEFT", -2, 0)
        end
    end

    -- gone with the item's tooltip, or when that one moves on to something else
    f:SetScript("OnUpdate", function(self)
        if not GameTooltip:IsShown() or (GameTooltip.GetOwner and GameTooltip:GetOwner() ~= self.owner) then
            self:Hide()
            return
        end
        self:Place()
    end)
    entryTip = f
    return f
end
function NS.EntryTipState() return entryTip end

-- stack: the grid's, when the icon stands for several drops of the item; e is
-- then the latest of them.
function NS.EntryTip(owner, run, e, stack)
    -- the item, as the game shows it
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    local link = NS.ItemLink(e)
    local shown = link:find("|H", 1, true) and pcall(GameTooltip.SetHyperlink, GameTooltip, link)
    if not shown then GameTooltip:AddLine(NS.ItemName(e)) end
    GameTooltip:Show()

    -- and over it, what LootLedger knows of this drop
    local lines = {}
    local function Add(left, right, r, g, b) lines[#lines + 1] = { left, right, r, g, b } end
    if NS.IsHeld(e) then
        Add(("Unassigned: held by |c%s%s|r"):format(ClassColor(e.cls), e.to or "?"))
    else
        Add(("|c%s%s|r: %s"):format(ClassColor(e.cls), e.to or "?", NS.HowText(e)))
    end
    local drops = stack and #stack.list or 1
    if drops > 1 then
        local count = stack.n == drops and (drops .. " drops") or ("%d in %d drops"):format(stack.n, drops)
        local from, to = date("%H:%M", stack.list[1].t), date("%H:%M", e.t)
        Add(("%s, %s, %s"):format(NS.SourceText(run, e), count, from == to and to or (from .. " to " .. to)))
    else
        Add(("%s, %s"):format(NS.SourceText(run, e), date("%H:%M", e.t)))
    end
    if e.tag then Add("Marked: " .. NS.TAG[e.tag], nil, 1, 0.82, 0) end
    if e.spec then
        Add((e.spec == "os" and "Off spec" or "Main spec") .. ", set by hand.", nil, 0.4, 0.65, 1)
    elseif NS.IsOffSpec(e) and not NS.HowText(e):lower():find("off spec", 1, true)
        and not (type(e.note) == "string" and e.note:find("off spec", 1, true)) then
        Add("Off spec.", nil, 0.4, 0.65, 1)
    end
    if e.from then Add("Picked up by " .. e.from .. ", then awarded through Gargul", nil, 0.6, 0.6, 0.6) end
    if e.sby then Add("Synced from " .. e.sby .. ".", nil, 0.6, 0.6, 0.6) end
    if e.note then Add(e.note, nil, 0.6, 0.6, 0.6) end
    if e.wait then Add("Won, but no pick-up seen yet", nil, 0.6, 0.6, 0.6) end
    if e.via then Add("Merged in from " .. tostring(e.via) .. "'s session.", nil, 0.4, 0.8, 1) end
    if e.mine then Add("Changed to " .. tostring(e.mine.who) .. "'s version in a merge.", nil, 0.4, 0.8, 1) end
    if e.moved then
        Add(("Moved by hand from |c%s%s|r."):format(ClassColor((run.roster or {})[e.moved] or nil), e.moved), nil, 0.6, 0.6, 0.6)
    end
    if e.hand then
        Add(e.src == "boss" and "Moved to its boss by hand." or "Moved to Trash by hand.", nil, 0.6, 0.6, 0.6)
    elseif e.db then
        Add(e.guess and ("Several bosses killed here drop this (" .. e.db .. "); filed under the last one killed.")
            or ((e.src == "boss" and "Boss" or "Trash") .. " from " .. e.db .. "'s loot list."), nil, 0.6, 0.6, 0.6)
    elseif e.guess then
        Add("Boss by timing: this character never saw the corpse it was on.", nil, 1, 0.5, 0.25)
    end
    local rolls, passed = nil, nil
    if NS.RollHistory then rolls, passed = NS.RollHistory(e) end
    if rolls then
        Add(" ")
        Add("Rolls", nil, 1, 0.82, 0)
        for _, r in ipairs(rolls) do Add(r[1], r[2]) end
        if passed then Add(passed, nil, 0.6, 0.6, 0.6) end
        Add(" ")
    end
    Add("|cffffd100Shift-click|r to link   |cffffd100Right-click|r for options", nil, 0.6, 0.6, 0.6)
    if drops > 1 then Add("Options apply to the latest drop.", nil, 0.6, 0.6, 0.6) end

    local f = EntryTipFrame()
    f.owner, f.above = owner, nil
    f:Fill(lines)
    f:Place()
    f:Show()
end

local function LootTip(self)
    local e = self.item and self.item.e
    if e and selected then NS.EntryTip(self, selected, e) end
end

local function RenderLoot(row, item)
    if not row.who then
        row.who = UI.Text(row, "")
        row.who:SetPoint("LEFT", row, "LEFT", 28 + COL_ITEM, 0)
        row.who:SetWidth(COL_WHO)
        row.who:SetWordWrap(false)
        row.how = UI.Text(row, "")
        row.how:SetPoint("LEFT", row.who, "RIGHT", 6, 0)
        row.how:SetWidth(COL_HOW)
        row.how:SetWordWrap(false)
        row.when = UI.Text(row, "", "GameFontDisableSmall")
        row.when:SetPoint("RIGHT", row, "RIGHT", -6, 0)
        row:SetScript("OnEnter", LootTip)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    row.text:ClearAllPoints()
    row.text:SetPoint("LEFT", row.icon, "RIGHT", 4, 0)
    local e = item.e
    if e then
        local label = NS.ItemLink(e)
        if (e.n or 1) > 1 then label = label .. " x" .. e.n end
        UI.RenderRow(row, label, ItemIcon(e.item) or "Interface\\Icons\\INV_Misc_QuestionMark")
        row.text:SetWidth(COL_ITEM)
        row.who:SetText("|c" .. ClassColor(e.cls) .. (e.to or "?") .. "|r")
        local how = NS.HowText(e)
        if e.tag then how = how .. "  |cffffd100" .. NS.TAG[e.tag] .. "|r" end
        if e.wait then how = how .. "  |cff888888(not looted yet)|r" end
        if e.guess then how = how .. "  |cffff8040?|r" end
        row.how:SetText(how)
        row.when:SetText(date("%H:%M", e.t))
        return
    end
    row.who:SetText("")
    row.how:SetText("")
    row.when:SetText("")
    local s = item.head
    if s then
        UI.RenderRow(row, s.boss and s.boss.name or "Trash loot")
        row.text:SetFontObject(GameFontNormal)
        row.text:SetWidth(COL_ITEM + COL_WHO)
        if s.boss then
            row.how:SetText("|cff888888" .. #s.loot .. (#s.loot == 1 and " drop" or " drops") .. "|r")
            row.when:SetText(date("%H:%M", s.boss.t))
        end
    else
        UI.RenderRow(row, "|cff888888     nothing recorded|r")
        row.text:SetWidth(COL_ITEM + COL_WHO)
    end
end

local function OnLootClick(_, item, mouse)
    local e = item.e
    if not (e and selected) then return end
    if mouse == "RightButton" then
        NS.EntryMenu(selected, e)
    elseif IsShiftKeyDown() then
        NS.InsertLink(e)
    end
end

---------------------------------------------------------
--  SECTION: Searching the loot
---------------------------------------------------------
-- What is typed in the search box. While there is any, the right side lists
-- what it finds in the sessions the left side lists: the players it names
-- (by name or class), each with their loot under them, then the drops found
-- any other way, newest first.
-- .text: the words; .box, .clear, .pane: its parts; .at: the drop clicked last;
-- .shut[name]: a found player whose loot is folded away.
local search = { text = "", shut = {} }

-- Text without its colour codes.
local function Bare(text)
    return (tostring(text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end

-- A class by the names the game writes it with ("WARLOCK" > "Warlock"; both
-- forms where a language has two), for the search; "" for none. Second: the
-- one name to show for it.
function search.Class(cls)
    if type(cls) ~= "string" or cls == "" then return "", "" end
    local male = type(LOCALIZED_CLASS_NAMES_MALE) == "table" and LOCALIZED_CLASS_NAMES_MALE[cls]
    local female = type(LOCALIZED_CLASS_NAMES_FEMALE) == "table" and LOCALIZED_CLASS_NAMES_FEMALE[cls]
    local text = type(male) == "string" and male or cls
    local shown = type(male) == "string" and male or (cls:sub(1, 1) .. cls:sub(2):lower())
    if type(female) == "string" and female ~= male then text = text .. " " .. female end
    return text, shown
end

-- Finds players. text: words, in any order and any case; a player is found
-- when each is part of their name or their class. groups: the raid groups
-- whose member lists are read (a placeholder is no player, as in the summary);
-- runs: the sessions whose loot is theirs. Whoever has loot in those sessions
-- is a player too, on a member list or not. What was disenchanted, or is held
-- by the master looter to be handed out, is nobody's loot, and what Show
-- quality or the ignore list hides is left out.
-- Returns { name, cls, member, loot = { { e, run, t, sub = true } } }, by
-- name, each one's loot newest first.
function NS.SearchPeople(text, runs, groups)
    local words, out = {}, {}
    for w in tostring(text or ""):lower():gmatch("%S+") do words[#words + 1] = w end
    if #words == 0 then return out end
    local by, everyone, count = {}, {}, 0
    local function Person(name, cls, member)
        local p = by[name]
        if not p then
            p = { name = name, loot = {} }
            by[name] = p
            everyone[#everyone + 1] = p
        end
        if cls and not p.cls then p.cls = cls end
        if member then p.member = true end
        return p
    end
    for _, g in ipairs(groups or {}) do
        if not g.pickup then
            for name, cls in pairs(NS.Members(g)) do
                if not NS.IsPlaceholder(g, name) then Person(name, cls or nil, true) end
            end
        end
    end
    for _, run in ipairs(runs) do
        if not run.draft and run.loot then
            for _, e in ipairs(run.loot) do
                if e.to and e.tag ~= "de" and not NS.IsHeld(e) and NS.Shown(e) then
                    local p = Person(e.to, e.cls)
                    count = count + 1
                    p.loot[#p.loot + 1] = { e = e, run = run, t = e.t or run.start or 0, at = count, sub = true }
                end
            end
        end
    end
    for _, p in ipairs(everyone) do
        p.cls = p.cls or NS.ClassOf(p.name) or nil
        local hay = (p.name .. "\n" .. search.Class(p.cls)):lower()
        local hit = true
        for _, w in ipairs(words) do
            if not hay:find(w, 1, true) then
                hit = false
                break
            end
        end
        if hit then
            table.sort(p.loot, function(a, b)
                if a.t ~= b.t then return a.t > b.t end
                return a.at < b.at
            end)
            out[#out + 1] = p
        end
    end
    table.sort(out, function(a, b)
        if a.name:lower() ~= b.name:lower() then return a.name:lower() < b.name:lower() end
        return a.name < b.name
    end)
    return out
end

-- Finds drops. text: words, in any order and any case; a drop is found when
-- each is part of its item's name, what the item is (its slot, kind and type:
-- NS.ItemKindText), who has it or their class, its instance or boss, how it
-- was given, its marks or its group's name. What was disenchanted is nobody's
-- loot: its holder's name finds it, their class doesn't. runs: the sessions
-- to look in.
-- Returns the rows, newest first, and how many more were found that Show
-- quality or the ignore list hides.
function NS.SearchLoot(text, runs)
    local words = {}
    for w in tostring(text or ""):lower():gmatch("%S+") do words[#words + 1] = w end
    local rows, hidden = {}, 0
    if #words == 0 then return rows, hidden end
    for _, run in ipairs(runs) do
        if not run.draft and run.loot then
            local g = NS.Group(run.group)
            local head = "\n" .. (run.inst or "") .. "\n" .. (g and g.name or "")
            for _, e in ipairs(run.loot) do
                local hay = (NS.ItemName(e) .. "\n" .. (e.to or "") .. "\n" .. search.Class((e.tag ~= "de" and not NS.IsHeld(e)) and e.cls or nil) .. "\n" .. Bare(NS.SourceText(run, e)) .. "\n" .. Bare(NS.HowText(e))
                    .. "\n" .. (e.tag and NS.TAG[e.tag] or "") .. "\n" .. (NS.IsOffSpec(e) and "off spec" or "") .. head):lower()
                    .. "\n" .. NS.ItemKindText(e.item)
                local hit = true
                for _, w in ipairs(words) do
                    if not hay:find(w, 1, true) then
                        hit = false
                        break
                    end
                end
                if hit and NS.Shown(e) then
                    rows[#rows + 1] = { e = e, run = run, t = e.t or run.start or 0, at = #rows }
                elseif hit then
                    hidden = hidden + 1
                end
            end
        end
    end
    table.sort(rows, function(a, b)
        if a.t ~= b.t then return a.t > b.t end
        return a.at < b.at
    end)
    return rows, hidden
end

local FOUND_ITEM, FOUND_FROM = 290, 330

local function RenderFound(row, item)
    if not row.from then
        row.from = UI.Text(row, "")
        row.from:SetPoint("LEFT", row, "LEFT", 36 + FOUND_ITEM, 0)
        row.from:SetWidth(FOUND_FROM)
        row.from:SetJustifyH("LEFT")
        row.from:SetWordWrap(false)
        row.note = UI.Text(row, "")
        row.note:SetPoint("LEFT", row, "LEFT", 44 + FOUND_ITEM + FOUND_FROM, 0)
        row.note:SetPoint("RIGHT", row, "RIGHT", -6, 0)
        row.note:SetJustifyH("LEFT")
        row.note:SetWordWrap(false)
        row:SetScript("OnEnter", function(self)
            local it = self.item
            if it and it.e then
                NS.EntryTip(self, it.run, it.e)
            elseif it and it.p then
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:AddLine("|c" .. ClassColor(it.p.cls) .. it.p.name .. "|r")
                if #it.p.loot > 0 then
                    GameTooltip:AddLine(search.shut[it.p.name] and "Click to list the drops." or "Click to fold.", 0.6, 0.6, 0.6)
                end
                GameTooltip:Show()
            end
        end)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    row.text:ClearAllPoints()
    row.text:SetPoint("LEFT", row.icon, "RIGHT", 4, 0)
    -- a drop listed under its player stands further in
    row.icon:ClearAllPoints()
    row.icon:SetPoint("LEFT", item.sub and 24 or 2, 0)
    if item.p then
        -- a player the words name: class, and how much is listed under them
        local p, n = item.p, #item.p.loot
        local mark = n == 0 and "|cff555555-|r  " or (search.shut[p.name] and "|cffffd100+|r  " or "|cffffd100-|r  ")
        UI.RenderRow(row, mark .. "|c" .. ClassColor(p.cls) .. p.name .. "|r")
        row.text:SetWidth(FOUND_ITEM)
        local _, class = search.Class(p.cls)
        row.from:SetText(("|cffbbbbbb%s|r%s%s"):format(class, class ~= "" and "   " or "",
            n > 0 and ("|cffffffff%d|r drop%s"):format(n, n == 1 and "" or "s") or "|cff888888no loot|r"))
        row.note:SetText(p.member and "" or "|cff888888not on a member list|r")
        return
    elseif item.head then
        UI.RenderRow(row, ("|cffffd100%s|r  |cffbbbbbb%d|r"):format(item.head, item.n))
        row.text:SetWidth(FOUND_ITEM)
        row.from:SetText("")
        row.note:SetText("")
        return
    end
    local e, run = item.e, item.run
    local label = NS.ItemLink(e)
    if (e.n or 1) > 1 then label = label .. " x" .. e.n end
    UI.RenderRow(row, label, ItemIcon(e.item) or "Interface\\Icons\\INV_Misc_QuestionMark")
    row.text:SetWidth(FOUND_ITEM - (item.sub and 22 or 0))
    -- the day (with its year when that isn't this one), the group under "All", where it dropped
    local day = date(date("%Y", item.t) == date("%Y", NS.Now()) and "%d %b" or "%d %b %Y", item.t)
    local g = NS.ViewAll() and NS.Group(run.group) or nil
    row.from:SetText(("|cffbbbbbb%s|r  %s%s, %s"):format(day, g and not g.pickup and ("|cffffd100" .. g.name .. "|r  ") or "",
        run.inst or "?", NS.SourceText(run, e)))
    -- under its player the name is on the line above
    local how = item.sub and NS.HowText(e) or ("|c%s%s|r  %s"):format(ClassColor(e.cls), e.to or "?", NS.HowText(e))
    if NS.IsOffSpec(e) and not how:lower():find("off spec", 1, true) then how = how .. "  |cff66a6ffoff spec|r" end
    if e.tag then how = how .. "  |cffffd100" .. NS.TAG[e.tag] .. "|r" end
    row.note:SetText(how)
end

-- The words to search for. quiet: nothing is drawn again (the caller does).
function search.Set(text, quiet)
    text = strtrim(text or "")
    if text == search.text then return end
    search.text = text
    if text == "" then search.at, search.shut = nil, {} end
    if not quiet then NS.RefreshHistory() end
end

-- Empties the box and ends the search.
function search.Clear(quiet)
    if search.box then
        search.box:SetText("")
        search.box:ClearFocus()
        search.box.hint:Show()
    end
    search.Set("", quiet)
end

-- Draws what the words find. runs: the sessions listed on the left. Words
-- that name players (a name, a class) list those players, each with their
-- loot under them; the drops found any other way follow under "Other drops".
-- With no player found it is the drops alone.
function search.Fill(runs, all, view)
    local pane = search.pane
    local found, hidden = NS.SearchLoot(search.text, runs)
    local people = NS.SearchPeople(search.text, runs, all and NS.Groups() or { view })
    local rows, drops = found, #found
    if #people > 0 then
        local under = {}
        rows, drops = {}, 0
        for _, p in ipairs(people) do
            rows[#rows + 1] = { p = p }
            drops = drops + #p.loot
            for _, x in ipairs(p.loot) do
                under[x.e] = true
                if not search.shut[p.name] then rows[#rows + 1] = x end
            end
        end
        local rest = {}
        for _, row in ipairs(found) do
            if not under[row.e] then rest[#rest + 1] = row end
        end
        if #rest > 0 then
            rows[#rows + 1] = { head = "Other drops", n = #rest }
            for _, row in ipairs(rest) do rows[#rows + 1] = row end
            drops = drops + #rest
        end
    end
    pane.list.selected = nil
    for _, row in ipairs(rows) do
        if row.e and row.e == search.at then pane.list.selected = row end
    end
    pane.list:SetData(rows)
    pane.head:SetText(("%s|cffffffff%d|r drop%s found in %s%s"):format(
        #people > 0 and ("|cffffffff%d|r player%s, "):format(#people, #people == 1 and "" or "s") or "",
        drops, drops == 1 and "" or "s", all and "every group" or view.name,
        hidden > 0 and ("   |cff888888%d more hidden by Show quality or the ignore list|r"):format(hidden) or ""))
    pane.none:SetText(('Nothing found for "%s".'):format(search.text))
    pane.none:SetShown(#rows == 0)
end

-- The box on the page's first row, and the list that takes the right side.
function search.Build(body, runs)
    local label = UI.Text(body, "Search", "GameFontNormalSmall")
    label:SetPoint("TOPLEFT", 300, -5)
    local box = CreateFrame("EditBox", "LootLedgerSearch", body, "InputBoxTemplate")
    box:SetSize(220, 20)
    box:SetPoint("TOPLEFT", 356, -1)
    box:SetAutoFocus(false)
    box:SetMaxLetters(60)
    box.hint = UI.Text(box, "item, slot, player, class or boss", "GameFontDisableSmall")
    box.hint:SetPoint("LEFT", 2, 0)
    box:SetScript("OnTextChanged", function(self)
        self.hint:SetShown((self:GetText() or "") == "")
        -- once the typing pauses: every drop of every listed session is read for it
        search.typed = (search.typed or 0) + 1
        local turn = search.typed
        C_Timer.After(0.15, function()
            if turn == search.typed then search.Set(self:GetText()) end
        end)
    end)
    box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    box:SetScript("OnEscapePressed", function() search.Clear() end)
    box:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:AddLine("Search loot")
        GameTooltip:AddLine("Finds drops by item, slot or type, boss or instance.", 1, 1, 1)
        GameTooltip:AddLine("A name or class lists those players and their loot.", 1, 1, 1)
        GameTooltip:AddLine("Looks in the sessions listed under Show.", 1, 1, 1)
        GameTooltip:Show()
    end)
    box:SetScript("OnLeave", function() GameTooltip:Hide() end)
    search.box = box
    search.clear = UI.Button(body, "Clear", 54, 22, function() search.Clear() end)
    search.clear:SetPoint("LEFT", box, "RIGHT", 8, 0)
    search.clear:Hide()

    local pane = CreateFrame("Frame", nil, body)
    pane:SetSize(946, 460)
    pane:SetPoint("TOPLEFT", runs, "TOPRIGHT", 8, 0)
    pane.head = UI.Text(pane, "", "GameFontNormalSmall")
    pane.head:SetPoint("TOPLEFT", 4, -3)
    pane.list = UI.List(pane, 946, 20, 22, RenderFound, function(_, item, mouse)
        if item.p then
            -- a player's line folds their loot away, or lists it again
            if mouse ~= "RightButton" and #item.p.loot > 0 then
                search.shut[item.p.name] = (not search.shut[item.p.name]) or nil
                NS.RefreshHistory()
            end
            return
        elseif not item.e then
            return
        end
        if mouse == "RightButton" then
            NS.EntryMenu(item.run, item.e)
        elseif IsShiftKeyDown() then
            NS.InsertLink(item.e)
        else
            -- its session is picked on the left: the one to land on when the search is cleared
            search.at = item.e
            PickOnly(item.run)
            selected = item.run
            Reveal(item.run)
            NS.RefreshHistory()
        end
    end)
    pane.list:SetPoint("TOPLEFT", 0, -20)
    pane.none = UI.Text(pane, "", "GameFontDisable")
    pane.none:SetPoint("CENTER", pane.list, "CENTER")
    pane:Hide()
    search.pane = pane
end

-- For the tests: the search's parts.
function NS.SearchState() return search end

---------------------------------------------------------
--  SECTION: Building the window
---------------------------------------------------------
-- Shows one tab's page and marks its tab: white text on a lighter back with a
-- line in the accent colour under it; the others are grey.
local function ShowTab(key)
    tab = pages[key] and key or "groups"
    local ar, ag, ab = NS.AccentColor()
    for _, b in ipairs(tabButtons) do
        local on = b.key == tab
        b.line:SetColorTexture(ar, ag, ab, 1)
        b.line:SetShown(on)
        b.back:SetShown(on)
        if on then b.text:SetTextColor(1, 1, 1) else b.text:SetTextColor(0.6, 0.6, 0.6) end
        pages[b.key]:SetShown(on)
    end
end

local function BuildTabs(shell)
    for i, def in ipairs(TABS) do
        local b = CreateFrame("Button", nil, shell)
        b.key = def.key
        b:SetSize(TAB_W, TAB_H)
        if def.right then
            b:SetPoint("TOPRIGHT", 0, 0)
        else
            b:SetPoint("TOPLEFT", (i - 1) * (TAB_W + 4), 0)
        end
        b.back = b:CreateTexture(nil, "BACKGROUND")
        b.back:SetAllPoints()
        b.back:SetColorTexture(1, 1, 1, 0.06)
        b.line = b:CreateTexture(nil, "ARTWORK")
        b.line:SetHeight(2)
        b.line:SetPoint("BOTTOMLEFT", 0, 0)
        b.line:SetPoint("BOTTOMRIGHT", 0, 0)
        b.text = UI.Text(b, def.label, "GameFontNormal")
        b.text:SetPoint("CENTER", 0, 1)
        local hover = b:CreateTexture(nil, "HIGHLIGHT")
        hover:SetAllPoints()
        hover:SetColorTexture(1, 1, 1, 0.08)
        b:SetScript("OnClick", function(self)
            -- the raid group the loot history shows goes along to the other tabs
            local g = NS.ViewGroup()
            if self.key == "calendar" then
                NS.ShowCalendar(not g.pickup and g.id or nil)
            elseif self.key == "groups" then
                NS.ShowMembers(not g.pickup and g or nil)
            else
                ShowTab(self.key)
                NS.RefreshHistory()
            end
        end)
        tabButtons[i] = b
    end
    local rule = shell:CreateTexture(nil, "ARTWORK")
    rule:SetColorTexture(0.25, 0.25, 0.28, 1)
    rule:SetHeight(1)
    rule:SetPoint("TOPLEFT", 0, -TAB_H)
    rule:SetPoint("TOPRIGHT", 0, -TAB_H)
end

local function Build()
    frame = UI.Window({ name = "LootLedgerFrame", title = "LootLedger", width = 1360, height = 696 })
    BuildTabs(frame.body)
    local function Page(made)
        local page = made or CreateFrame("Frame", nil, frame.body)
        page:ClearAllPoints()
        page:SetPoint("TOPLEFT", frame.body, "TOPLEFT", 0, -TAB_H - 10)
        page:SetPoint("BOTTOMRIGHT", frame.body, "BOTTOMRIGHT", 0, 0)
        return page
    end
    pages.loot = Page()
    pages.groups = Page(NS.MembersPage(frame.body))
    pages.calendar = Page(NS.CalendarPage(frame.body))
    pages.master = Page(NS.MasterPage(frame.body))
    pages.settings = Page(NS.ConfigPage(frame.body))
    -- everything below is the loot history page
    local body = pages.loot

    -- Row 1: which group's history, and the raid group buttons
    local label = UI.Text(body, "Show", "GameFontNormalSmall")
    label:SetPoint("TOPLEFT", 0, -5)
    -- "All" lists every group's sessions together
    local groupDD = UI.Dropdown(body, 190, function()
        local items = { { value = "all", label = ("All  (%d)"):format(#NS.AllRuns()) } }
        for _, g in ipairs(NS.AllGroups()) do
            items[#items + 1] = { value = g.id, label = ("%s  (%d)"):format(g.name, NS.RunCount(g.id)) }
        end
        return items
    end, function() return NS.ViewAll() and "all" or NS.ViewGroup().id end, function(v)
        if v == "all" then NS.SetViewAll(true) else NS.SetViewGroup(v) end
    end)
    groupDD:SetPoint("TOPLEFT", 84, 0)

    -- making, editing, inviting and running a group are on the Groups tab
    local viewDD = UI.Dropdown(body, 210, function()
        return { { value = "grid", label = "Players by boss (grid)" }, { value = "list", label = "Drops by boss (list)" } }
    end, function() return NS.db.view end, function(v)
        NS.db.view = v
        NS.RefreshHistory()
    end)
    viewDD:SetPoint("TOPRIGHT", 0, 0)
    local viewLabel = UI.Text(body, "View", "GameFontNormalSmall")
    viewLabel:SetPoint("RIGHT", viewDD, "LEFT", -10, 0)

    -- Row 2. The disenchanter and the trash holder are a group's: set on the Groups tab.
    -- The lowest item quality shown. Lower ones are recorded all the same.
    local qualityLabel = UI.Text(body, "Show quality", "GameFontNormalSmall")
    qualityLabel:SetPoint("TOPLEFT", 0, -35)
    local qualityDD = UI.Dropdown(body, 140, function()
        local items = {}
        for q = 0, 4 do
            items[#items + 1] = { value = q, label = "|cff" .. NS.QUALITY_HEX[q] .. NS.QUALITY[q] .. "|r" }
        end
        return items
    end, function() return NS.db.minQuality end, function(v)
        NS.db.minQuality = v
        NS.Changed() -- more than this page goes by it (NS.PhaseLoot, Recent.lua)
    end)
    qualityDD:SetPoint("TOPLEFT", 84, -30)
    qualityDD:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:AddLine("Lowest item quality shown")
        GameTooltip:AddLine("Every drop is recorded whatever its quality.", 1, 1, 1)
        GameTooltip:AddLine("Lower qualities are only hidden, here and in the", 1, 1, 1)
        GameTooltip:AddLine("spreadsheet.", 1, 1, 1)
        GameTooltip:Show()
    end)
    qualityDD:SetScript("OnLeave", function() GameTooltip:Hide() end)

    -- Recipes go by the quality shown. Unticked, they have a lowest quality of
    -- their own, picked in a dropdown that is only there then.
    local recipeLabel = UI.Text(body, "Show recipes from", "GameFontNormalSmall")
    recipeLabel:SetPoint("TOPLEFT", 506, -35)
    local recipeDD = UI.Dropdown(body, 140, function()
        local items = {}
        for q = 0, 4 do
            items[#items + 1] = { value = q, label = "|cff" .. NS.QUALITY_HEX[q] .. NS.QUALITY[q] .. "|r" }
        end
        return items
    end, function() return NS.db.recipeQuality or 0 end, function(v)
        NS.db.recipeQuality = v
        NS.Changed()
    end)
    recipeDD:SetPoint("LEFT", recipeLabel, "RIGHT", 10, 0)
    local function RecipeRow()
        local own = NS.db.recipeFollow == false
        recipeLabel:SetShown(own)
        recipeDD:SetShown(own)
    end
    local recipeCheck = UI.Check(body, "Recipes follow the quality setting", function() return NS.db.recipeFollow ~= false end, function(v)
        NS.db.recipeFollow = v and true or false
        RecipeRow()
        NS.Changed()
    end)
    recipeCheck:SetPoint("TOPLEFT", 244, -29)
    RecipeRow()
    frame.recipeFollow, frame.recipeLabel, frame.recipeDD = recipeCheck, recipeLabel, recipeDD

    -- Lists
    runsLabel = UI.Text(body, "Sessions", "GameFontNormalSmall")
    runsLabel:SetPoint("TOPLEFT", 4, -66)
    -- the columns' names, over the list
    local function RunHead(text, key, justify)
        local fs = UI.Text(body, text, "GameFontDisableSmall")
        fs:SetPoint("TOPLEFT", 2 + RUN_X[key], -68)
        fs:SetWidth(RUN_COL[key])
        fs:SetJustifyH(justify or "LEFT")
        runHeads[key] = fs
    end
    runsLabel:ClearAllPoints()
    runsLabel:SetPoint("TOPLEFT", 4, -52)
    RunHead("Date", "date")
    RunHead("Time", "time")
    RunHead("Instance", "inst")
    RunHead("Loot", "count", "RIGHT")
    RunHead("Tag", "tag")
    runList = UI.List(body, RUN_W, 20, 23, RenderRun, function(list, run, mouse)
        -- a day, month or year line: opened or closed; what is shown on the right stays
        if run.fold then
            list.selected = selected
            -- quiet: nothing but this list depends on it
            NS.SetFold(run.fold, run.open, true)
            NS.RefreshHistory()
            return
        end
        -- right-click on one of several selected: the menu for all of them
        if mouse == "RightButton" and picked[run] and PickedCount() > 1 then
            MultiMenu()
            return
        end
        if mouse == "RightButton" then
            PickOnly(run)
        elseif IsShiftKeyDown() and (NS.LinkSummary(run, true) or NS.LinkRun(run, true)) then
            -- a chat line is being typed: the link of the session, or of the phase, goes in it
            list.selected = selected
            return
        else
            run = PickClick(list, run) or run
        end
        -- a session picked by hand: it is what the right side shows, not a search
        search.Clear(true)
        selected = run
        list.selected = run
        NS.RefreshHistory()
        if mouse == "RightButton" and run.planned then
            UI.OpenMenu(AtCursor(), { { value = "open", label = "Open in the calendar" } }, nil, function()
                NS.ShowCalendar(run.group, run.occ.day)
            end)
        elseif mouse == "RightButton" and not run.draft then
            RunMenu(run)
        end
    end)
    runList:SetPoint("TOPLEFT", 0, -82)

    lootList = UI.List(body, 946, 20, 23, RenderLoot, OnLootClick)
    lootList:SetPoint("TOPLEFT", runList, "TOPRIGHT", 8, 0)
    local function Head(text, x)
        local fs = UI.Text(body, text, "GameFontNormalSmall")
        fs:SetPoint("BOTTOMLEFT", lootList, "TOPLEFT", x, 4)
        listHeads[#listHeads + 1] = fs
        return fs
    end
    Head("Item", 28)
    Head("Received by", 30 + COL_ITEM)
    Head("How", 36 + COL_ITEM + COL_WHO)
    local timeHead = UI.Text(body, "Time", "GameFontNormalSmall")
    timeHead:SetPoint("BOTTOMRIGHT", lootList, "TOPRIGHT", -16, 4)
    listHeads[#listHeads + 1] = timeHead

    grid = NS.Grid(body, 946, 18)
    grid:SetPoint("TOPLEFT", runList, "TOPRIGHT", 8, 0)

    summary = NS.SummaryPane(body, 946, 470)
    summary:SetPoint("TOPLEFT", runList, "TOPRIGHT", 8, 0)
    summary:Hide()

    search.Build(body, runList)
    frame.runList = runList

    emptyText = UI.Text(body, "Nothing recorded here yet.\n\n"
        .. "A session opens when you enter a dungeon or raid. It is a pick-up run unless\n"
        .. "a raid group's run was started first (Groups tab, Start group run).\n"
        .. "|cffffd100/ll test|r adds a sample run to look at.", "GameFontDisable")
    emptyText:SetPoint("CENTER", lootList, "CENTER")
    emptyText:SetJustifyH("CENTER")

    -- Bottom bar
    statusText = UI.Text(body, "", "GameFontHighlightSmall")
    statusText:SetPoint("BOTTOMLEFT", 2, 6)
    local night = UI.Button(body, "Copy night", 100, 24, function()
        if not selected or selected.draft then return end
        local key = NS.Night(selected.start)
        local runs = {}
        for _, r in ipairs(NS.Runs(selected.group)) do table.insert(runs, 1, r) end -- oldest first
        NS.ShowExport(runs, key, NS.Group(selected.group).name .. ", night of " .. key)
    end)
    night:SetPoint("BOTTOMRIGHT", 0, 0)
    local copy = UI.Button(body, "Copy run", 90, 24, function()
        if selected and not selected.draft then NS.ShowExport({ selected }, nil, selected.inst) end
    end)
    copy:SetPoint("RIGHT", night, "LEFT", -8, 0)
    -- an inspect of everyone in the party or raid (Gear.lua)
    local scan = NS.ScanButton(body, 100)
    scan:SetPoint("RIGHT", copy, "LEFT", -8, 0)
    -- the session as a link another LootLedger user can import from (Share.lua)
    do
        local link = UI.Button(body, "Link in chat", 100, 24, function()
            if selected and selected.summary then
                NS.LinkSummary(selected)
            elseif selected and not selected.draft then
                NS.LinkRun(selected)
            end
        end)
        link:SetPoint("RIGHT", scan, "LEFT", -8, 0)
        link:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:AddLine("Click to link this session in chat.")
            GameTooltip:AddLine("With the Summary picked: the phase it shows.", 1, 1, 1)
            GameTooltip:AddLine("A LootLedger user clicks the link to import it.", 1, 1, 1)
            GameTooltip:Show()
        end)
        link:SetScript("OnLeave", function() GameTooltip:Hide() end)
        NS.linkButton = link
    end

    frame:HookScript("OnShow", function()
        ShowTab(tab) -- the accent colour follows the look
        NS.RefreshHistory()
    end)
    frame:HookScript("OnHide", function()
        focus = nil
        search.Clear(true)
    end)
end

function NS.RefreshHistory()
    if not (frame and frame:IsShown()) then return end
    -- "All": every group's sessions, newest first. A group's summary and its
    -- planned raids are lines of that group's own list only.
    local all = NS.ViewAll()
    local view = NS.ViewGroup()
    local runs = NS.Runs(not all and view.id or nil)
    local draft = NS.DraftRun()
    if draft and (all or draft.group == view.id) then table.insert(runs, 1, draft) end
    if not all and not view.pickup then
        local planned = PlanRow(view)
        local opened = FocusRow(view, planned)
        if opened then table.insert(runs, 1, opened) end
        if planned then table.insert(runs, 1, planned) end
        table.insert(runs, 1, SummaryRow(view))
    end
    local keep = false
    for _, r in ipairs(runs) do
        if r == selected then keep = true end
    end
    if not keep then selected = runs[1] end
    -- under "All" the window's group is the picked session's
    if all then
        if selected then NS.FollowGroup(selected.group) end
        view = NS.ViewGroup()
    end
    -- the selection of several: only sessions still listed, and always the one shown
    local listed = {}
    for _, r in ipairs(runs) do listed[r] = true end
    for r in pairs(picked) do
        if not listed[r] then picked[r] = nil end
    end
    if anchor and not listed[anchor] then anchor = nil end
    if not (picked[selected] and PickedCount() > 1) then PickOnly(selected) end
    -- Another tab is showing: which session is picked is settled, for the group
    -- the other tabs start from. The page itself is drawn when its tab is back:
    -- everything that shows a tab calls this after it (ShowTab's callers).
    if tab ~= "loot" then return end
    local many = PickedCount()
    runsLabel:SetText(many > 1 and ("Sessions  |cffffd100%d selected|r |cff888888(right-click)|r"):format(many) or "Sessions")
    runList.selected = selected
    runList:SetData(FoldRuns(runs))

    -- words in the search box: what they find takes the right side
    local found = search.text ~= ""
    search.pane:SetShown(found)
    search.clear:SetShown(found)
    local asSummary = not found and selected ~= nil and selected.summary == true
    -- a planned raid has no drops to list: it is always the grid, for its roster
    local asGrid = not found and not asSummary and (NS.db.view ~= "list" or selected ~= nil and selected.planned == true)
    summary:SetShown(asSummary)
    lootList:SetShown(not found and not asSummary and not asGrid)
    grid:SetShown(asGrid)
    for _, fs in ipairs(listHeads) do fs:SetShown(not found and not asSummary and not asGrid) end
    if found then
        search.Fill(NS.Runs(not all and view.id or nil), all, view)
    elseif asSummary then
        summary:SetGroup(view)
    elseif asGrid then
        grid:SetRun(selected)
    else
        local rows = {}
        if selected then
            for _, s in ipairs(NS.Sections(selected)) do
                rows[#rows + 1] = { head = s }
                for _, e in ipairs(s.loot) do rows[#rows + 1] = { e = e } end
                if #s.loot == 0 then rows[#rows + 1] = { none = true } end
            end
        end
        lootList:SetData(rows)
    end
    emptyText:SetShown(#runs == 0 and not found)
    statusText:SetText(NS.StatusText())
end

-- The tab the window opens on when none is asked for: Loot history inside a
-- dungeon or raid, Groups anywhere else.
local function HomeTab()
    local ok, inside, kind = pcall(IsInInstance)
    inside, kind = ok and NS.Plain(inside), ok and NS.Plain(kind)
    if inside and (kind == "party" or kind == "raid") then return "loot" end
    return "groups"
end

-- which: the tab to open on ("loot", "groups", "calendar", "master" or "settings"). Left out: HomeTab's
-- when the window was closed, else whatever tab is showing.
function NS.ShowHistory(which)
    if not NS.db then return end
    if not frame then Build() end
    if which or not frame:IsShown() then ShowTab(which or HomeTab()) end
    if NS.PullDisenchanter then NS.PullDisenchanter() end
    -- opened while something is going on: show the group that is being recorded for
    if not frame:IsShown() and (NS.CurrentRun() or NS.DraftRun()) then
        local live = NS.CurrentRun()
        NS.SetViewGroup(live and live.group or NS.ActiveGroup().id, true)
        if live then
            selected = live -- mid-run: the session, not the group's summary
            Reveal(live)
        end
    end
    -- showing it draws it (its OnShow)
    if frame:IsShown() then NS.RefreshHistory() else frame:Show() end
end

-- From the calendar: the page of one planned raid. One that has started and has
-- a recorded session opens on that session. Any other opens on its line in the
-- group's list, with the members as its roster, ready to invite and start.
-- occ = { plan, day, t } as NS.DayPlans gives them.
function NS.OpenPlanned(occ)
    local g = occ and occ.plan and NS.Group(occ.plan.group)
    if not g or g.pickup then return end
    NS.ShowHistory("loot")
    NS.SetViewGroup(g.id)
    local session = occ.t <= NS.Now() and NS.PlanSession(occ) or nil
    if session then
        selected = session
        Reveal(session)
    else
        focus = occ
        local nextRow = PlanRow(g)
        selected = FocusRow(g, nextRow) or nextRow
    end
    NS.RefreshHistory()
end

-- The loot history on one session, wherever it is filed.
function NS.ShowRun(run)
    if not run or run.draft then return end
    NS.ShowHistory("loot")
    NS.SetViewGroup(run.group, true)
    PickOnly(run)
    selected = run
    Reveal(run)
    NS.RefreshHistory()
end

function NS.ToggleHistory()
    if frame and frame:IsShown() then frame:Hide() else NS.ShowHistory() end
end

function NS.TabButtons() return tabButtons end
function NS.HistoryPage() return pages.loot end

function NS.TabShown(key)
    return frame ~= nil and frame:IsShown() and tab == key
end

-- For the tests: the run on screen and the rows drawn for it.
function NS.RunHeads() return runHeads end

function NS.HistoryState()
    return frame, selected, lootList and lootList.data, runList and runList.data, grid, nil, summary, PickedList(), runsLabel
end

NS.OnChange(function()
    if frame and frame:IsShown() then
        NS.RefreshHistory()
        UI.RefreshAll()
    end
end)
