---------------------------------------------------------
--  LootLedger - tonight's loot in a small window
--  Author: Dranged
---------------------------------------------------------
-- The pinned list's "Loot history" button opens this: a short list of what
-- has dropped tonight for the group being recorded for, newest first, with
-- who got each drop and how. It reads the sessions' own log, so it is the
-- same for every loot method: master loot, group loot, need before greed.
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
local QUESTION = "Interface\\Icons\\INV_Misc_QuestionMark"

-- Tonight's drops (NS.Night) of the group being recorded for, newest first:
-- { e = the entry, run = its session, p = the loot master's list item while it
-- is still on that list }. Second: how many more the quality setting hides.
local function Rows()
    local night, gid = NS.Night(), NS.ActiveGroup().id
    local held = {}
    for _, p in ipairs(NS.Pending and NS.Pending() or {}) do held[p.id] = p end
    local rows, hidden = {}, 0
    for _, run in ipairs(NS.Runs(gid)) do
        for _, e in ipairs(run.loot or {}) do
            if type(e.t) == "number" and NS.Night(e.t) == night then
                if NS.Shown(e) then
                    rows[#rows + 1] = { e = e, run = run, p = e.pid and held[e.pid] or nil, i = #rows }
                else
                    hidden = hidden + 1
                end
            end
        end
    end
    table.sort(rows, function(a, b)
        if a.e.t ~= b.e.t then return a.e.t > b.e.t end
        return a.i > b.i
    end)
    return rows, hidden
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
        row:SetScript("OnEnter", function(self)
            if self.item then NS.EntryTip(self, self.item.run, self.item.e) end
        end)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    local e, p = item.e, item.p
    local label = NS.ItemLink(e)
    if (e.n or 1) > 1 then label = label .. " x" .. e.n end
    UI.RenderRow(row, label, NS.ItemIcon(e.item) or QUESTION)
    row.text:ClearAllPoints()
    row.text:SetPoint("LEFT", row.icon, "RIGHT", 4, 0)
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

local function Height(n) return 44 + 16 + n * ROW_H + 4 end

local function Build()
    win = UI.Window({ name = "LootLedgerRecent", title = "Loot tonight", width = W, height = Height(1) })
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
        if mouse == "RightButton" then
            NS.EntryMenu(item.run, item.e)
        elseif IsShiftKeyDown and IsShiftKeyDown() then
            NS.InsertLink(item.e)
        end
    end)
    list:SetPoint("TOPLEFT", 0, 0)
    win.empty = UI.Text(list, "Nothing looted tonight.", "GameFontDisable")
    win.empty:SetPoint("CENTER", 0, 0)
    win:SetScript("OnShow", function(self)
        NS.ApplyTheme(self)
        NS.RefreshRecentLoot()
    end)
end

function NS.RefreshRecentLoot()
    if not (win and win:IsShown()) then return end
    local rows, hidden = Rows()
    local n = math.max(1, math.min(ROWS, #rows))
    win.quality:Refresh()
    list:SetData(rows)
    list:SetVisibleRows(n)
    win:SetHeight(Height(n))
    win.nsTitle:SetText(#rows > 0 and ("Loot tonight (%d)"):format(#rows) or "Loot tonight")
    win.empty:SetText(hidden > 0 and "Nothing of this quality tonight." or "Nothing looted tonight.")
    win.empty:SetShown(#rows == 0)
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
