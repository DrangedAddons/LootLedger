---------------------------------------------------------
--  LootLedger - loot history in a small window
--  Author: Dranged
---------------------------------------------------------
-- The pinned list's "Loot history" button opens this: what has dropped in the
-- last week for the group being recorded for, newest first, with who got each
-- drop and how. It reads the sessions' own log, so it is the same for every
-- loot method: master loot, group loot, need before greed.
-- Each instance of a session has a header line with its name and how many
-- drops it has. A click on the header collapses it to that one line, a
-- shift-click does all of them. Instances from before tonight start collapsed.
-- A drop still on the loot master's list says so. /ll loot opens it too.
-- The dropdown in its title bar is the Loot tab's "Show quality": one setting,
-- changed from either place.
-- The same tooltip and right-click menu as the Loot tab's list.
local ADDON, NS = ...
local UI = NS.UI

local win, list
local W, ROW_H, ROWS = 600, 20, 14
local LIST_W = W - 36
local COL_ITEM, COL_WHO = 236, 140
local SPAN = 7 * 86400 -- how far back it goes
local QUESTION = "Interface\\Icons\\INV_Misc_QuestionMark"
local PLUS, MINUS = "Interface\\Buttons\\UI-PlusButton-Up", "Interface\\Buttons\\UI-MinusButton-Up"

-- Which headers the user collapsed (true) or opened (false) by hand:
-- db.recentFold[run id .. ":" .. instance]. The rest go by their age.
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

-- The instances with a drop in the last week, the one looted in last first:
-- { key, run, inst, last = when its newest drop was, tonight, folded,
--   rows = { { e = the entry, run = its session, p = the loot master's list
--   item while it is still on that list } } newest first, of the quality
--   shown }.
local function Sections()
    local now = NS.Now()
    local night, cutoff, gid = NS.Night(now), now - SPAN, NS.ActiveGroup().id
    local held = {}
    for _, p in ipairs(NS.Pending and NS.Pending() or {}) do held[p.id] = p end
    local all, byKey = {}, {}
    for _, run in ipairs(NS.Runs(gid)) do
        for i, e in ipairs(run.loot or {}) do
            if type(e.t) == "number" then
                local inst = InstOf(run, e)
                local key = tostring(run.id) .. ":" .. inst
                local s = byKey[key]
                if not s then
                    s = { key = key, run = run, inst = inst, last = 0, rows = {} }
                    byKey[key] = s
                    all[#all + 1] = s
                end
                if e.t > s.last then s.last = e.t end
                if NS.Shown(e) then
                    s.rows[#s.rows + 1] = { e = e, run = run, p = e.pid and held[e.pid] or nil, i = i }
                end
            end
        end
    end
    local folds, secs = Folds(), {}
    for _, s in ipairs(all) do
        if s.last >= cutoff then
            s.tonight = NS.Night(s.last) == night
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

-- The list's lines: a header ({ head = section }) and, unless it is
-- collapsed, its drops. Instances with nothing of the quality shown are left
-- out; second: whether there was one.
local function Rows(secs)
    local rows, hidden = {}, false
    for _, s in ipairs(secs) do
        if #s.rows > 0 then
            rows[#rows + 1] = { head = s }
            if not s.folded then
                for _, r in ipairs(s.rows) do rows[#rows + 1] = r end
            end
        else
            hidden = true
        end
    end
    return rows, hidden
end

local function RowTip(self)
    local item = self.item
    if not item then return end
    local s = item.head
    if not s then return NS.EntryTip(self, item.run, item.e) end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine(s.inst)
    GameTooltip:AddLine(s.folded and "Click to expand." or "Click to collapse.", 1, 1, 1)
    GameTooltip:AddLine(s.folded and "Shift-click to expand all." or "Shift-click to collapse all.", 1, 1, 1)
    GameTooltip:Show()
end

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
        row.band:SetColorTexture(1, 1, 1, 0.07)
        row.topline = row:CreateTexture(nil, "BORDER")
        row.topline:SetPoint("TOPLEFT", 0, 0)
        row.topline:SetPoint("TOPRIGHT", 0, 0)
        row.topline:SetHeight(1)
        row.topline:SetColorTexture(0.4, 0.4, 0.44, 1)
        row:SetScript("OnEnter", RowTip)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    row.text:ClearAllPoints()
    row.text:SetPoint("LEFT", row.icon, "RIGHT", 4, 0)
    local s = item.head
    row.band:SetShown(s ~= nil)
    row.topline:SetShown(s ~= nil)
    if s then
        UI.RenderRow(row, s.inst, s.folded and PLUS or MINUS)
        row.text:SetFontObject(GameFontNormal)
        row.text:SetWidth(COL_ITEM + COL_WHO)
        row.who:SetText("")
        row.how:SetText("|cffbbbbbb" .. #s.rows .. (#s.rows == 1 and " drop" or " drops") .. "|r")
        row.when:SetText(date(s.tonight and "%H:%M" or "%d %b", s.last))
        return
    end
    local e, p = item.e, item.p
    local label = NS.ItemLink(e)
    if (e.n or 1) > 1 then label = label .. " x" .. e.n end
    UI.RenderRow(row, label, NS.ItemIcon(e.item) or QUESTION)
    row.text:SetWidth(COL_ITEM)
    if p and not p.winner then
        -- with the loot master, nobody named yet
        row.who:SetText("|cff888888to hand out|r")
        row.how:SetText("")
    else
        row.who:SetText("|c" .. NS.ClassColor(e.cls) .. (e.to or "?") .. "|r")
        local how = NS.HowText(e)
        if e.tag then how = how .. "  |cffffd100" .. (NS.TAG[e.tag] or e.tag) .. "|r" end
        if p then how = how .. "  |cff888888(not traded yet)|r" end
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

local function Height(n) return 44 + 16 + n * ROW_H + 4 end

local function Build()
    -- the marks of sessions that are gone or too old to be listed
    local folds, alive, cutoff = Folds(), {}, NS.Now() - SPAN - 86400
    for _, run in ipairs(NS.Runs()) do
        for _, e in ipairs(run.loot or {}) do
            if type(e.t) == "number" and e.t >= cutoff then
                alive[tostring(run.id)] = true
                break
            end
        end
    end
    for key in pairs(folds) do
        if not alive[tostring(key):match("^(.-):") or ""] then folds[key] = nil end
    end

    win = UI.Window({ name = "LootLedgerRecent", title = "Loot history", width = W, height = Height(1) })
    win:SetFrameStrata("MEDIUM")
    local full = UI.Button(win, "Full history", 100, 20, function() NS.ShowHistory("loot") end)
    full:SetPoint("TOPLEFT", 14, -12)
    full:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Click to open the Loot tab.")
        GameTooltip:Show()
    end)
    full:SetScript("OnLeave", function() GameTooltip:Hide() end)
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
    quality:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Lowest item quality shown")
        GameTooltip:AddLine("The same setting as on the Loot tab.", 1, 1, 1)
        GameTooltip:Show()
    end)
    quality:SetScript("OnLeave", function() GameTooltip:Hide() end)
    win.quality = quality
    list = UI.List(win.body, LIST_W, ROW_H, ROWS, Render, function(_, item, mouse)
        if item.head then
            if mouse == "LeftButton" then Fold(item.head, IsShiftKeyDown and IsShiftKeyDown()) end
        elseif mouse == "RightButton" then
            NS.EntryMenu(item.run, item.e)
        elseif IsShiftKeyDown and IsShiftKeyDown() then
            NS.InsertLink(item.e)
        end
    end)
    list:SetPoint("TOPLEFT", 0, 0)
    win.empty = UI.Text(list, "", "GameFontDisable")
    win.empty:SetPoint("CENTER", 0, 0)
    win:SetScript("OnShow", function(self)
        NS.ApplyTheme(self)
        NS.RefreshRecentLoot()
    end)
end

function NS.RefreshRecentLoot()
    if not (win and win:IsShown()) then return end
    win.secs = Sections()
    local rows, hidden = Rows(win.secs)
    local n = math.max(1, math.min(ROWS, #rows))
    win.quality:Refresh()
    list:SetData(rows)
    list:SetVisibleRows(n)
    win:SetHeight(Height(n))
    win.empty:SetText(hidden and "Nothing of this quality in the last 7 days." or "Nothing looted in the last 7 days.")
    win.empty:SetShown(#rows == 0)
    -- the header under the cursor says what a click does now
    for _, row in ipairs(list.rows) do
        if row:IsShown() and row.item and row.item.head and GameTooltip:IsOwned(row) then RowTip(row) end
    end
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
        local bottom = anchor:GetBottom()
        if type(bottom) == "number" and bottom < Height(ROWS) + 8 then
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
