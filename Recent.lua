---------------------------------------------------------
--  LootLedger - loot history in a small window
--  Author: Dranged
---------------------------------------------------------
-- The pinned list's "Loot history" button opens this: what has dropped for
-- the group being recorded for, newest first, with who got each drop and how.
-- It reads the sessions' own log, so it is the same for every loot method:
-- master loot, group loot, need before greed. /ll loot opens it too.
--
-- Today's loot only, unless "Show all" is ticked (db.recentAll). With all of
-- it, the sessions are under lines for their day, month and year as in the
-- main window's sessions list: a day line for every night, a
-- month line for everything before this month, a year line for everything
-- before this year. Today's line starts open, the others closed.
--
-- Two views (db.recentView), as on the Loot tab:
--   list  A header line for each instance of a session on each night, its
--         drops under it. A click on the header collapses it to that line,
--         a shift-click does all of them. Before tonight they start collapsed.
--   grid  One line per session and, under the lines, the players by bosses
--         grid (Grid.lua) of the session picked: the newest, until a line is
--         clicked. The grid is of the whole session, as in the main window.
--
-- A drop still on the loot master's list says so. The dropdown in the title
-- bar is the Loot tab's "Show quality": one setting, changed from either
-- place. The same tooltip and right-click menu as the Loot tab's list.
local ADDON, NS = ...
local UI = NS.UI

local win, list
local grids = {} -- by how many rows: made when first needed
local W_LIST, W_GRID, ROW_H = 600, 796, 20
local ROWS, PICK_ROWS = 14, 4   -- the most lines on screen: as a list, and over the grid
local STRIP = 28                -- the view and Show all, over the lines
local GRID_GAP = 22             -- between the lines and the grid: its legend is in it
local GRID_SMALL, GRID_BIG = 6, 12
local COL_ITEM, COL_WHO = 236, 140
local INDENT = 12               -- per day, month or year line a line is under
local QUESTION = "Interface\\Icons\\INV_Misc_QuestionMark"
local PLUS, MINUS = "Interface\\Buttons\\UI-PlusButton-Up", "Interface\\Buttons\\UI-MinusButton-Up"
local DATE_LABEL = { day = "%A %d %B", month = "%B %Y", year = "%Y" }

local function AsGrid() return NS.db.recentView == "grid" end
local function ShowAll() return NS.db.recentAll == true end

-- What was collapsed (true) or opened (false) by hand. A session's header:
-- db.recentFold[run id .. ":" .. instance .. ":" .. night]. A date line:
-- "d:2026-12-06", "m:2026-11", "y:2025". The rest go by their age.
local function Folds()
    NS.db.recentFold = type(NS.db.recentFold) == "table" and NS.db.recentFold or {}
    return NS.db.recentFold
end

-- The instance a drop is from: a session that went on into another instance
-- says so on the boss or on the trash drop (Capture.lua, Merge).
local function InstOf(run, e)
    if e.src == "boss" then
        local b = run.bosses and run.bosses[e.boss or 0]
        if b and b.inst then return b.inst end
    end
    return e.inst or run.inst or "?"
end

-- What the lines are made from, the newest first:
-- { key, run, inst = its name, night, last = when its newest drop was,
--   tonight, folded, rows = { { e = the entry, run = its session, p = the
--   loot master's list item while it is still on that list } } newest first,
--   of the quality shown }.
-- perRun: one for each session (the grid's lines); else one for each
-- instance of a session on each night. all: every night; else tonight's.
local function Sections(perRun, all)
    local night, gid = NS.Night(), NS.ActiveGroup().id
    local held = {}
    for _, p in ipairs(NS.Pending and NS.Pending() or {}) do held[p.id] = p end
    local every, byKey = {}, {}
    for _, run in ipairs(NS.Runs(gid)) do
        for i, e in ipairs(run.loot or {}) do
            if type(e.t) == "number" then
                local key, inst
                if perRun then
                    key, inst = tostring(run.id), NS.RunName(run)
                else
                    inst = InstOf(run, e)
                    key = tostring(run.id) .. ":" .. inst .. ":" .. NS.Night(e.t)
                end
                local s = byKey[key]
                if not s then
                    s = { key = key, run = run, inst = inst, last = 0, rows = {} }
                    byKey[key] = s
                    every[#every + 1] = s
                end
                if e.t > s.last then s.last = e.t end
                if NS.Shown(e) then
                    s.rows[#s.rows + 1] = { e = e, run = run, p = e.pid and held[e.pid] or nil, i = i }
                end
            end
        end
    end
    local folds, secs = Folds(), {}
    for _, s in ipairs(every) do
        s.night = NS.Night(s.last)
        s.tonight = s.night == night
        if all or s.tonight then
            if folds[s.key] ~= nil then s.folded = folds[s.key] else s.folded = not s.tonight end
            table.sort(s.rows, function(a, b)
                if a.e.t ~= b.e.t then return a.e.t > b.e.t end
                return a.i > b.i
            end)
            secs[#secs + 1] = s
        end
    end
    table.sort(secs, function(a, b)
        if a.last ~= b.last then return a.last > b.last end
        if a.run.id ~= b.run.id then return (a.run.id or 0) > (b.run.id or 0) end
        return a.inst < b.inst
    end)
    return secs
end

local function DateOpen(key, level, today)
    local closed = Folds()[key]
    if closed ~= nil then return not closed end
    return level == "day" and key == "d:" .. today
end

-- The list's lines. A date line ({ date = { key, level, open, n, drops,
-- label } }), a header ({ head = section }) and, as a list and unless the
-- header is collapsed, its drops. depth: how many date lines it is under.
-- Sections with nothing of the quality shown are left out; second: whether
-- there was one. Third: the sections that are in, fourth: every date line's key.
local function Lines(secs, all, asGrid)
    local today = NS.Night()
    local live, hidden = {}, false
    for _, s in ipairs(secs) do
        if #s.rows > 0 then
            live[#live + 1] = s
        else
            hidden = true
        end
    end
    local chainOf, stats, keys = {}, {}, {}
    if all then
        for _, s in ipairs(live) do
            local d, chain = s.night, {}
            if d:sub(1, 4) ~= today:sub(1, 4) then chain[#chain + 1] = { "y:" .. d:sub(1, 4), "year" } end
            if d:sub(1, 7) ~= today:sub(1, 7) then chain[#chain + 1] = { "m:" .. d:sub(1, 7), "month" } end
            chain[#chain + 1] = { "d:" .. d, "day" }
            chainOf[s] = chain
            for _, c in ipairs(chain) do
                -- t: a time inside the night, for the line's date
                local st = stats[c[1]]
                if not st then
                    st = { n = 0, drops = 0, t = s.last - 6 * 3600 }
                    stats[c[1]] = st
                    keys[#keys + 1] = c[1]
                end
                st.n, st.drops = st.n + 1, st.drops + #s.rows
            end
        end
    end
    local rows, seen = {}, {}
    for _, s in ipairs(live) do
        local chain, visible = chainOf[s] or {}, true
        for depth, c in ipairs(chain) do
            local key, level = c[1], c[2]
            local open = DateOpen(key, level, today)
            if visible and not seen[key] then
                seen[key] = true
                local st = stats[key]
                rows[#rows + 1] = { depth = depth - 1, date = { key = key, level = level, open = open, n = st.n, drops = st.drops,
                    label = date(DATE_LABEL[level], st.t) } }
            end
            visible = visible and open
        end
        if visible then
            rows[#rows + 1] = { head = s, depth = #chain }
            if not asGrid and not s.folded then
                for _, r in ipairs(s.rows) do
                    r.depth = #chain
                    rows[#rows + 1] = r
                end
            end
        end
    end
    return rows, hidden, live, keys
end

local function RowTip(self)
    local item = self.item
    if not item then return end
    local d, s = item.date, item.head
    if not (d or s) then return NS.EntryTip(self, item.run, item.e) end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if d then
        GameTooltip:AddLine(d.label)
        GameTooltip:AddLine(d.open and "Click to collapse." or "Click to expand.", 1, 1, 1)
        GameTooltip:AddLine(d.open and "Shift-click to collapse all." or "Shift-click to expand all.", 1, 1, 1)
    elseif AsGrid() then
        GameTooltip:AddLine(s.inst)
        GameTooltip:AddLine("Click to show in the grid.", 1, 1, 1)
    else
        GameTooltip:AddLine(s.inst)
        GameTooltip:AddLine(s.folded and "Click to expand." or "Click to collapse.", 1, 1, 1)
        GameTooltip:AddLine(s.folded and "Shift-click to expand all." or "Shift-click to collapse all.", 1, 1, 1)
    end
    GameTooltip:Show()
end

local function Count(n, what) return n .. " " .. what .. (n == 1 and "" or "s") end

local function Render(row, item)
    if not row.who then
        row.who = UI.Text(row, "")
        row.who:SetPoint("LEFT", row, "LEFT", 28 + COL_ITEM, 0)
        row.who:SetWidth(COL_WHO)
        row.who:SetWordWrap(false)
        row.when = UI.Text(row, "", "GameFontDisableSmall")
        row.when:SetPoint("RIGHT", row, "RIGHT", -6, 0)
        row.how = UI.Text(row, "", "GameFontHighlightSmall")
        row.how:SetPoint("LEFT", row.who, "RIGHT", 6, 0)
        row.how:SetPoint("RIGHT", row.when, "LEFT", -6, 0)
        row.how:SetJustifyH("LEFT")
        row.how:SetWordWrap(false)
        -- a header's back and the line over it: the break between two instances
        -- (row.rule is taken: Core.lua's line under a menu row)
        row.band = row:CreateTexture(nil, "BACKGROUND")
        row.band:SetAllPoints()
        row.topline = row:CreateTexture(nil, "BORDER")
        row.topline:SetPoint("TOPLEFT", 0, 0)
        row.topline:SetPoint("TOPRIGHT", 0, 0)
        row.topline:SetHeight(1)
        row.topline:SetColorTexture(0.4, 0.4, 0.44, 1)
        row:SetScript("OnEnter", RowTip)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    -- what is under a date line starts further in
    local indent = (item.depth or 0) * INDENT
    row.icon:ClearAllPoints()
    row.icon:SetPoint("LEFT", 2 + indent, 0)
    row.text:ClearAllPoints()
    row.text:SetPoint("LEFT", row.icon, "RIGHT", 4, 0)
    local d, s = item.date, item.head
    row.band:SetShown(d ~= nil or s ~= nil)
    row.topline:SetShown(d ~= nil or s ~= nil)
    if d then
        row.band:SetColorTexture(1, 1, 1, 0.13)
        UI.RenderRow(row, d.label, d.open and MINUS or PLUS)
        row.text:SetFontObject(GameFontNormal)
        row.text:SetWidth(COL_ITEM + COL_WHO - indent)
        row.who:SetText("")
        row.how:SetText("|cffbbbbbb" .. Count(d.n, "session") .. ", " .. Count(d.drops, "drop") .. "|r")
        row.when:SetText("")
        return
    end
    if s then
        row.band:SetColorTexture(1, 1, 1, 0.07)
        -- over the grid a line is picked, not opened: no + or -
        UI.RenderRow(row, s.inst, not AsGrid() and (s.folded and PLUS or MINUS) or nil)
        row.text:SetFontObject(GameFontNormal)
        row.text:SetWidth(COL_ITEM + COL_WHO - indent)
        row.who:SetText("")
        row.how:SetText("|cffbbbbbb" .. Count(#s.rows, "drop") .. "|r")
        row.when:SetText(date(s.tonight and "%H:%M" or "%d %b", s.last))
        return
    end
    local e, p = item.e, item.p
    local label = NS.ItemLink(e)
    if (e.n or 1) > 1 then label = label .. " x" .. e.n end
    UI.RenderRow(row, label, NS.ItemIcon(e.item) or QUESTION)
    row.text:SetWidth(COL_ITEM - indent)
    if p and not p.winner and not p.was then
        -- with the loot master, nobody named yet
        row.who:SetText("|cff888888to hand out|r")
        row.how:SetText("")
    else
        row.who:SetText("|c" .. NS.ClassColor(e.cls) .. (e.to or "?") .. "|r")
        local how = NS.HowText(e)
        if e.tag then how = how .. "  |cffffd100" .. (NS.TAG[e.tag] or e.tag) .. "|r" end
        if p then how = how .. (p.winner and "  |cff888888(not traded yet)|r" or "  |cff888888(being rolled for again)|r") end
        if e.wait then how = how .. "  |cff888888(not looted yet)|r" end
        row.how:SetText(how)
    end
    row.when:SetText(date("%H:%M", e.t))
end

-- A click on a header collapses or opens it; with shift, all of them go the
-- way this one goes.
local function Fold(s, all)
    local folds, to = Folds(), not s.folded
    if all then
        for _, x in ipairs(win.secs or {}) do folds[x.key] = to end
    else
        folds[s.key] = to
    end
    NS.RefreshRecentLoot()
end

-- The same for a day, month or year line.
local function FoldDate(d, all)
    local folds, closed = Folds(), d.open
    if all then
        for _, key in ipairs(win.dateKeys or {}) do folds[key] = closed end
    else
        folds[d.key] = closed
    end
    NS.RefreshRecentLoot()
end

-- How many lines the grid of a session has: its players, one more for what
-- was sent to be disenchanted and one for what is held to be handed out.
local function People(run)
    local seen, n, sent, held = {}, 0, false, false
    local function Add(name)
        if not seen[name] then seen[name], n = true, n + 1 end
    end
    for name in pairs(run.roster or {}) do Add(name) end
    for _, e in ipairs(run.loot or {}) do
        if NS.Shown(e) then
            if e.tag == "de" then sent = true elseif NS.IsHeld(e) then held = true else Add(e.to or "?") end
        end
    end
    return n + (sent and 1 or 0) + (held and 1 or 0)
end

-- A grid's height is set when it is made, so there are two: a short one for
-- a dungeon group and a tall one for a raid, which scrolls past twelve.
local function GridFor(run)
    local size = People(run) <= GRID_SMALL and GRID_SMALL or GRID_BIG
    local g = grids[size]
    if not g then
        g = NS.Grid(win.body, W_GRID - 36, size)
        g:SetPoint("TOPLEFT", list, "BOTTOMLEFT", 0, -GRID_GAP)
        grids[size] = g
    end
    return g
end

local function Tip(frame, ...)
    local lines = { ... }
    frame:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        for i, line in ipairs(lines) do
            if i == 1 then GameTooltip:AddLine(line) else GameTooltip:AddLine(line, 1, 1, 1) end
        end
        GameTooltip:Show()
    end)
    frame:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

local function Build()
    -- the marks of sessions that are gone
    local folds, alive = Folds(), {}
    for _, run in ipairs(NS.Runs()) do alive[tostring(run.id)] = true end
    for key in pairs(folds) do
        local head = tostring(key):match("^(.-):") or ""
        if head ~= "d" and head ~= "m" and head ~= "y" and not alive[head] then folds[key] = nil end
    end

    win = UI.Window({ name = "LootLedgerRecent", title = "Loot history", width = W_LIST, height = 44 + 16 + STRIP + ROW_H + 4 })
    win:SetFrameStrata("MEDIUM")
    local full = UI.Button(win, "Full history", 100, 20, function() NS.ShowHistory("loot") end)
    full:SetPoint("TOPLEFT", 14, -12)
    Tip(full, "Click to open the Loot tab.")
    win.full = full
    -- the lowest quality shown: the Loot tab's setting
    local quality = UI.Dropdown(win, 120, function()
        local items = {}
        for q = 0, 4 do
            items[#items + 1] = { value = q, label = "|cff" .. NS.QUALITY_HEX[q] .. NS.QUALITY[q] .. "|r" }
        end
        return items
    end, function() return NS.db.minQuality end, function(v)
        NS.db.minQuality = v
        NS.Changed()
        NS.RefreshRecentLoot()
    end)
    quality:SetPoint("TOPRIGHT", -44, -11)
    Tip(quality, "Lowest item quality shown", "The same setting as on the Loot tab.")
    win.quality = quality
    -- the list, or the players by bosses grid
    local view = UI.Dropdown(win.body, 200, function()
        return { { value = "list", label = "Drops, newest first (list)" }, { value = "grid", label = "Players by boss (grid)" } }
    end, function() return AsGrid() and "grid" or "list" end, function(v)
        NS.db.recentView = v
        NS.RefreshRecentLoot()
    end)
    view:SetPoint("TOPLEFT", 0, 0)
    Tip(view, "View", "The list of drops, or the grid from the Loot tab.")
    win.view = view
    -- today's sessions, or every one
    local all = UI.Check(win.body, "Show all", ShowAll, function(on)
        NS.db.recentAll = on and true or nil
        NS.RefreshRecentLoot()
    end)
    all:SetPoint("LEFT", view, "RIGHT", 14, 0)
    Tip(all, "Show all", "Ticked: every session, under its day, month and year.", "Unticked: today's only.")
    win.all = all
    list = UI.List(win.body, W_LIST - 36, ROW_H, ROWS, Render, function(_, item, mouse)
        if item.date then
            if mouse == "LeftButton" then FoldDate(item.date, IsShiftKeyDown and IsShiftKeyDown()) end
        elseif item.head then
            if mouse ~= "LeftButton" then return end
            if AsGrid() then
                win.pick = item.head.run.id
                NS.RefreshRecentLoot()
            else
                Fold(item.head, IsShiftKeyDown and IsShiftKeyDown())
            end
        elseif mouse == "RightButton" then
            NS.EntryMenu(item.run, item.e)
        elseif IsShiftKeyDown and IsShiftKeyDown() then
            NS.InsertLink(item.e)
        end
    end)
    list:SetPoint("TOPLEFT", 0, -STRIP)
    win.empty = UI.Text(list, "", "GameFontDisable")
    win.empty:SetPoint("CENTER", 0, 0)
    win:SetScript("OnShow", function(self)
        NS.ApplyTheme(self)
        NS.RefreshRecentLoot()
    end)
end

function NS.RefreshRecentLoot()
    if not (win and win:IsShown()) then return end
    local asGrid, all = AsGrid(), ShowAll()
    win.secs = Sections(asGrid, all)
    local rows, hidden, live, keys = Lines(win.secs, all, asGrid)
    win.dateKeys = keys
    -- the grid's session: the one picked, or the newest
    local run
    if asGrid then
        for _, s in ipairs(live) do
            if s.run.id == win.pick then run = s.run end
        end
        run = run or (live[1] and live[1].run)
        win.pick = run and run.id or nil
    end
    list.selected = nil
    for _, r in ipairs(rows) do
        if run and r.head and r.head.run == run then list.selected = r end
    end
    local n = math.max(1, math.min(asGrid and PICK_ROWS or ROWS, #rows))
    local width = asGrid and W_GRID or W_LIST
    win.view:Refresh()
    win.all:Refresh()
    win.quality:Refresh()
    win:SetWidth(width)
    list:SetWidth(width - 36)
    list:SetData(rows)
    if list.visible ~= n then list:SetVisibleRows(n) end -- it draws the rows again
    local height = STRIP + n * ROW_H + 4
    local g = run and GridFor(run) or nil
    for _, other in pairs(grids) do other:SetShown(other == g) end
    if g then
        g:SetRun(run)
        height = height + GRID_GAP + g:GetHeight()
    end
    win.grid = g
    win:SetHeight(44 + 16 + height)
    win.empty:SetText((hidden and "Nothing of this quality" or "Nothing looted") .. (all and (hidden and "." or " yet.") or " today."))
    win.empty:SetShown(#rows == 0)
    -- the header under the cursor says what a click does now
    for _, row in ipairs(list.rows) do
        if row:IsShown() and row.item and (row.item.head or row.item.date) and GameTooltip:IsOwned(row) then RowTip(row) end
    end
end

-- For a drop that is recorded and not shown (NS.AddEntry): this window alone is
-- redrawn, once for all the drops of a moment.
local later
function NS.RecentLootLater()
    if later or not (win and win:IsShown()) then return end
    later = true
    C_Timer.After(0, function()
        later = nil
        NS.RefreshRecentLoot()
    end)
end

-- anchor: the window it pops out of (the pinned list). It goes under it, or
-- over it when there is no room below. Without one, the middle of the screen.
function NS.ToggleRecentLoot(anchor)
    if win and win:IsShown() then
        win:Hide()
        return
    end
    if not NS.db then return end
    if not win then Build() end
    win:ClearAllPoints()
    if anchor and anchor:IsShown() then
        -- as tall as it gets: the lines over the tall grid
        local tallest = 44 + 16 + STRIP + PICK_ROWS * ROW_H + 4 + GRID_GAP + 32 + GRID_BIG * 24 + 6
        local bottom = anchor:GetBottom()
        if type(bottom) == "number" and bottom < tallest + 8 then
            win:SetPoint("BOTTOMLEFT", anchor, "TOPLEFT", 0, 4)
        else
            win:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -4)
        end
    else
        win:SetPoint("CENTER", UIParent, "CENTER", 0, 120)
    end
    win:Show()
    NS.RefreshRecentLoot()
end

function NS.HideRecentLoot()
    if win then win:Hide() end
end

-- For the tests: the window and its list.
function NS.RecentLoot() return win, list end

NS.OnChange(function() NS.RefreshRecentLoot() end)
