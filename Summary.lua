---------------------------------------------------------
--  LootLedger - a raid group's loot summary
--  Author: Dranged
---------------------------------------------------------
-- What a raid group shows first: every member with a running total of what
-- they got over a phase, and the group's raid that is on now or comes next.
-- Click a player to list their drops; right-click to set their role (tank,
-- healer, melee, ranged). "Order players by" or a click on a column's heading
-- sorts them. A phase runs
-- until "New phase" is pressed; older phases stay in the dropdown. The sums
-- come from Plan.lua. "Combine" counts other raid groups' loot along, for the
-- same players over the same dates. Main spec loot and off spec loot have a
-- column each. Loot is what counts: both, or the main spec loot alone when
-- "Count off spec" is unticked. What was sent to be disenchanted is nobody's
-- loot: it has a line of its own under the players, not the disenchanter's.
local ADDON, NS = ...
local UI = NS.UI

local COL_NAME, COL_ROLE, COL_RUNS, COL_KEPT, COL_MS, COL_OS, COL_DE, COL_BANK = 28, 204, 300, 376, 436, 510, 580, 674
local ROLE_W = 94 -- room for two roles and the disenchanter: "Tank/Heal DE"
local COL_NOTE = 746
local OS_HEX = "|cff66a6ff"

-- The players' order. The grid's "Order players by" (db.gridSort) counts here
-- too, so a session and the summary list the players the same way. Three more
-- are this list's own (db.summarySort): by a column the grid doesn't have.
local OWN = {
    { value = "runs", label = "Most sessions" },
    { value = "ms", label = "Most main spec" },
    { value = "os", label = "Most off spec" },
    { value = "bank", label = "Most held" },
}
local isOwn = {}
for _, sort in ipairs(OWN) do isOwn[sort.value] = true end
local function SortMode()
    if isOwn[NS.db.summarySort] then return NS.db.summarySort end
    return NS.GridSortMode()
end
local function SetSort(v)
    if isOwn[v] then
        NS.db.summarySort = v
    else
        NS.db.summarySort, NS.db.gridSort = nil, v
    end
end
-- The heading each order belongs to (by class and by party have none), and
-- what a click on a heading sorts by.
local HEAD_OF = { name = "name", role = "role", most = "kept", least = "kept", runs = "runs", ms = "ms", os = "os", bank = "bank" }
local SENT_KEY = "\001de" -- the Disenchanted line, in s.open; no player has this name
local HELD_KEY = "\001held" -- the Unassigned line

local function QualityNote(p)
    local parts = {}
    for q = 5, 0, -1 do
        local n = p.q[q]
        if n then parts[#parts + 1] = ("|cff%s%d %s|r"):format(NS.QUALITY_HEX[q] or "ffffff", n, (NS.QUALITY[q] or "other"):lower()) end
    end
    return table.concat(parts, "  ")
end

function NS.SummaryPane(parent, width, height)
    local s = CreateFrame("Frame", nil, parent)
    s:SetSize(width, height)
    s.open = {} -- players whose drops are listed, by "group id:name"

    local function Key(name) return (s.g and s.g.id or 0) .. ":" .. name end

    -- which phase: the newest unless an older one (or all of them) was picked
    local function PhaseIndex()
        local phases = NS.Phases(s.g)
        if s.phase == 0 then return nil, phases end
        if not s.phase or s.phase > #phases then s.phase = nil end
        return s.phase or #phases, phases
    end

    -- (the window refreshes every dropdown it has, also while this pane has no group yet)
    local phaseDD = UI.Dropdown(s, 220, function()
        if not s.g then return {} end
        local phases = NS.Phases(s.g)
        local items = {}
        for i = #phases, 1, -1 do
            items[#items + 1] = { value = i, label = ("%s  |cff888888%s|r"):format(phases[i].name, NS.PhaseSpan(s.g, i)) }
        end
        if #phases > 1 then items[#items + 1] = { value = 0, label = "All phases" } end
        return items
    end, function()
        if not s.g then return "" end
        local index = PhaseIndex()
        return index or 0
    end, function(v)
        s.phase = v
        s:Refresh()
    end)
    phaseDD:SetPoint("TOPLEFT", 0, 0)
    s.phaseDD = phaseDD

    -- The addon can't know when a phase starts: the player says so here.
    local newPhase = UI.Button(s, "New phase", 96, 22, function(self)
        local g = s.g
        local phases = NS.Phases(g)
        local items = { { value = "start", label = ("Start Phase %d now"):format(#phases + 1) } }
        if #phases > 1 then
            items[#items + 1] = { value = "undo", label = ("Undo %s: count it with %s again"):format(
                phases[#phases].name, phases[#phases - 1].name) }
        end
        UI.OpenMenu(self, items, nil, function(v)
            s.phase = nil -- follow the newest phase again
            if v == "start" then
                local p = NS.StartPhase(g)
                NS.Print(("%s: %s started. The summary counts from now; earlier phases are in its dropdown."):format(g.name, p.name))
            else
                NS.UndoPhase(g)
            end
        end)
    end)
    newPhase:SetPoint("LEFT", phaseDD, "RIGHT", 6, 0)
    newPhase:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:AddLine("Start a new phase")
        GameTooltip:AddLine("The totals start again from zero for sessions", 1, 1, 1)
        GameTooltip:AddLine("recorded from now on. Nothing is deleted: the", 1, 1, 1)
        GameTooltip:AddLine("earlier phases stay in the dropdown.", 1, 1, 1)
        GameTooltip:Show()
    end)
    newPhase:SetScript("OnLeave", function() GameTooltip:Hide() end)
    s.newPhase = newPhase

    local expand = UI.Button(s, "Expand all", 96, 22, function()
        local any = false
        for _, row in ipairs(s.people or {}) do
            if not s.open[Key(row.name)] then any = true end
        end
        if s.sent and not s.open[Key(SENT_KEY)] then any = true end
        if s.held and not s.open[Key(HELD_KEY)] then any = true end
        for _, row in ipairs(s.people or {}) do s.open[Key(row.name)] = any or nil end
        if s.sent then s.open[Key(SENT_KEY)] = any or nil end
        if s.held then s.open[Key(HELD_KEY)] = any or nil end
        s:Layout()
    end)
    expand:SetPoint("LEFT", newPhase, "RIGHT", 6, 0)
    s.expand = expand

    -- Other raid groups counted along: a 10-man and a 20-man of the same people,
    -- say. Each pick in the menu switches one group on or off.
    local combine = UI.Button(s, "Combine", 130, 22, function(self)
        local g = s.g
        local items = {}
        for _, og in ipairs(NS.Groups()) do
            if og ~= g then
                local on = g.also and g.also[og.id]
                items[#items + 1] = { value = og.id, label = (on and "|cff40ff40counted|r  " or "|cff888888add|r  ") .. og.name }
            end
        end
        if #items == 0 then
            NS.Print("there is no other raid group to combine with yet.")
            return
        end
        if #NS.AlsoGroups(g) > 0 then items[#items + 1] = { value = "none", label = "Only this group" } end
        UI.OpenMenu(self, items, nil, function(v)
            if v == "none" then
                g.also = nil
                NS.Changed()
            else
                NS.SetAlso(g, v, not (g.also and g.also[v]))
            end
        end)
    end)
    combine:SetPoint("LEFT", expand, "RIGHT", 6, 0)
    combine:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:AddLine("Count other raid groups too")
        GameTooltip:AddLine("Adds what the players listed here were given in", 1, 1, 1)
        GameTooltip:AddLine("the raid groups you pick, over the same dates as", 1, 1, 1)
        GameTooltip:AddLine("the phase shown. For a 10-man and a 20-man of", 1, 1, 1)
        GameTooltip:AddLine("mostly the same people.", 1, 1, 1)
        GameTooltip:Show()
    end)
    combine:SetScript("OnLeave", function() GameTooltip:Hide() end)
    s.combine = combine

    -- The players' order: where the grid has it, over the top right corner.
    s.sort = UI.Dropdown(s, 150, function()
        local items = {}
        for _, sort in ipairs(NS.GRID_SORTS) do items[#items + 1] = sort end
        for _, sort in ipairs(OWN) do items[#items + 1] = sort end
        return items
    end, SortMode, function(v)
        SetSort(v)
        s:Layout()
    end)
    s.sort:SetPoint("BOTTOMRIGHT", s, "TOPRIGHT", 0, 3)
    local sortLabel = UI.Text(s, "Order players by", "GameFontNormalSmall")
    sortLabel:SetPoint("RIGHT", s.sort, "LEFT", -8, 0)

    -- Off spec loot is always listed; ticked, it is in the Loot column as well.
    s.countOS = UI.Check(s, "Count off spec", NS.CountsOffSpec, function(on)
        NS.SetCountsOffSpec(on)
        s:Refresh()
    end)
    s.countOS:SetPoint("LEFT", combine, "RIGHT", 10, 0)
    s.countOS:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:AddLine("Ticked: Loot is main spec plus off spec. Unticked: Loot is main spec only.", 1, 1, 1)
        GameTooltip:Show()
    end)
    s.countOS:SetScript("OnLeave", function() GameTooltip:Hide() end)

    s.next = UI.Text(s, "", "GameFontHighlight")
    s.next:SetPoint("LEFT", s.countOS.label, "RIGHT", 14, 0)
    s.next:SetPoint("RIGHT", s, "RIGHT", 0, 0)
    s.next:SetJustifyH("RIGHT")
    s.next:SetWordWrap(false)

    -- the headings are buttons: click one to sort by it
    s.heads = {}
    local function Head(key, text, x, w, left)
        local b = CreateFrame("Button", nil, s)
        b.key, b.label = key, text
        b:SetSize(w, 16)
        b:SetPoint("TOPLEFT", x, -29)
        b.text = UI.Text(b, text, "GameFontNormalSmall")
        if left then b.text:SetPoint("LEFT", 0, 0) else b.text:SetPoint("CENTER", 0, 0) end
        -- Kept: most first, and least first on a second click
        b:SetScript("OnClick", function(self)
            SetSort(self.key == "kept" and (SortMode() == "most" and "least" or "most") or self.key)
            s:Layout()
        end)
        b:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:AddLine("Sort by " .. self.label:lower())
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        s.heads[key] = b
        return b
    end
    Head("name", "Player", COL_NAME, 120, true)
    Head("role", "Role", COL_ROLE, ROLE_W)
    Head("runs", "Sessions", COL_RUNS, 70)
    Head("kept", "Loot", COL_KEPT, 56)
    Head("ms", "Main spec", COL_MS, 70)
    Head("os", "Off spec", COL_OS, 66)
    -- the Disenchanted line's alone: nothing to sort the players by
    local deHead = Head("de", "Disenchanted", COL_DE, 90)
    deHead:SetScript("OnClick", nil)
    deHead:SetScript("OnEnter", nil)
    deHead:SetScript("OnLeave", nil)
    Head("bank", "Held", COL_BANK, 64)
    s.count = UI.Text(s, "", "GameFontDisableSmall")
    s.count:SetPoint("TOPRIGHT", -16, -31)

    local function Cell(row, x, w)
        local fs = UI.Text(row, "")
        fs:SetPoint("LEFT", row, "LEFT", x, 0)
        fs:SetWidth(w)
        fs:SetJustifyH("CENTER")
        fs:SetWordWrap(false)
        return fs
    end
    local function Num(n) return n > 0 and tostring(n) or "|cff555555-|r" end

    local function Render(row, item)
        if row.divider then row.divider:Hide() end
        if row.tint then row.tint:Hide() end
        if not row.runs then
            -- a faint wash behind an off spec drop, so it stands out in a player's list
            row.tint = row:CreateTexture(nil, "BACKGROUND")
            row.tint:SetPoint("TOPLEFT", 20, 0)
            row.tint:SetPoint("BOTTOMRIGHT", 0, 0)
            row.tint:SetColorTexture(0.4, 0.65, 1, 0.16)
            row.tint:Hide()
            row.role = Cell(row, COL_ROLE, ROLE_W)
            row.runs = Cell(row, COL_RUNS, 70)
            row.kept = Cell(row, COL_KEPT, 56)
            row.ms = Cell(row, COL_MS, 70)
            row.os = Cell(row, COL_OS, 66)
            row.de = Cell(row, COL_DE, 90)
            row.bank = Cell(row, COL_BANK, 64)
            row.note = UI.Text(row, "")
            row.note:SetPoint("LEFT", row, "LEFT", COL_NOTE, 0)
            row.note:SetPoint("RIGHT", row, "RIGHT", -6, 0)
            row.note:SetJustifyH("LEFT")
            row.note:SetWordWrap(false)
            -- a line over the first player of each role, when sorted by role
            row.divider = row:CreateTexture(nil, "ARTWORK")
            row.divider:SetHeight(1)
            row.divider:SetPoint("TOPLEFT", 2, 0)
            row.divider:SetPoint("TOPRIGHT", -2, 0)
            row.from = UI.Text(row, "")
            row.from:SetPoint("LEFT", row, "LEFT", COL_RUNS + 40, 0)
            row.from:SetWidth(COL_NOTE - COL_RUNS - 50)
            row.from:SetJustifyH("LEFT")
            row.from:SetWordWrap(false)
            row:SetScript("OnEnter", function(self)
                local it = self.item
                if not it then return end
                if it.e then
                    NS.EntryTip(self, it.run, it.e)
                elseif it.mat then
                    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                    local link = NS.ItemLink(it.mat.e)
                    local shown = link:find("|H", 1, true) and pcall(GameTooltip.SetHyperlink, GameTooltip, link)
                    if not shown then GameTooltip:AddLine(NS.ItemName(it.mat.e)) end
                    GameTooltip:AddLine("Click to list the drops.", 0.6, 0.6, 0.6)
                    GameTooltip:Show()
                elseif it.p then
                    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                    GameTooltip:AddLine("|c" .. NS.ClassColor(it.p.cls) .. it.p.name .. "|r")
                    if not it.p.member then
                        GameTooltip:AddLine(it.p.former and "Removed from this group's member list" or "Not on this group's member list", 0.6, 0.6, 0.6)
                    end
                    local loot = ("%d loot"):format(it.p.all)
                    if it.p.os > 0 then
                        loot = ("%d loot (%d main spec, %d off spec%s)"):format(it.p.all, it.p.all - it.p.os, it.p.os,
                            NS.CountsOffSpec() and "" or ": not counted")
                    end
                    GameTooltip:AddLine(("%s, %d held as trash holder"):format(loot, it.p.bank), 1, 1, 1)
                    for _, og in ipairs(s.others or {}) do
                        if og == s.others[1] then GameTooltip:AddDoubleLine(s.g.name, it.p.own .. " loot", 0.7, 0.7, 0.7, 1, 1, 1) end
                        GameTooltip:AddDoubleLine(og.name, (it.p.from[og.id] or 0) .. " loot", 0.7, 0.7, 0.7, 1, 1, 1)
                    end
                    local quality = QualityNote(it.p)
                    if quality ~= "" then GameTooltip:AddLine(quality) end
                    for _, line in ipairs(NS.RaidRoleLines(s.g, it.p.name)) do GameTooltip:AddLine(line, 1, 0.82, 0) end
                    GameTooltip:AddLine("Click to list the drops, right-click to set the roles", 0.6, 0.6, 0.6)
                    GameTooltip:Show()
                elseif it.part then
                    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                    GameTooltip:AddLine("|cffffd100" .. it.part .. "|r")
                    GameTooltip:AddLine(it.shut and "Click to list them." or "Click to fold.", 0.6, 0.6, 0.6)
                    GameTooltip:Show()
                elseif it.held then
                    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                    GameTooltip:AddLine("|cffffd100Unassigned|r")
                    GameTooltip:AddLine("Looted by the master looter, not handed out yet.", 1, 1, 1)
                    GameTooltip:AddLine("Click to list the drops.", 0.6, 0.6, 0.6)
                    GameTooltip:Show()
                elseif it.sent then
                    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                    GameTooltip:AddLine("|cffffd100Disenchanted|r")
                    GameTooltip:AddLine(("%d gear, %d material%s"):format(it.sent.de, it.sent.mats, it.sent.mats == 1 and "" or "s"), 1, 1, 1)
                    GameTooltip:AddLine("Click to list the drops.", 0.6, 0.6, 0.6)
                    GameTooltip:Show()
                end
            end)
            row:SetScript("OnLeave", function() GameTooltip:Hide() end)
        end
        row.text:ClearAllPoints()
        row.text:SetPoint("LEFT", row.icon, "RIGHT", 4, 0)
        row.icon:ClearAllPoints()
        local p, e = item.p, item.e
        if item.held then
            -- what the master looter still has to hand out, under the players
            row.icon:SetPoint("LEFT", 2, 0)
            UI.RenderRow(row, (s.open[Key(HELD_KEY)] and "|cffffd100-|r  " or "|cffffd100+|r  ") .. "|cffffd100Unassigned|r")
            row.text:SetWidth(COL_ROLE - 34)
            local ar, ag, ab = NS.AccentColor()
            row.divider:SetColorTexture(ar, ag, ab, 0.7)
            row.divider:Show()
            row.role:SetText("")
            row.runs:SetText("")
            row.kept:SetText("")
            row.ms:SetText("")
            row.os:SetText("")
            row.de:SetText("")
            row.bank:SetText("")
            local n = #item.held.loot
            row.note:SetText(("|cffbbbbbb%d drop%s not handed out yet|r"):format(n, n == 1 and "" or "s"))
            row.from:SetText("")
            return
        end
        if item.sent then
            -- what was sent to be disenchanted, under the players
            row.icon:SetPoint("LEFT", 2, 0)
            UI.RenderRow(row, (s.open[Key(SENT_KEY)] and "|cffffd100-|r  " or "|cffffd100+|r  ") .. "|cffffd100Disenchanted|r")
            row.text:SetWidth(COL_ROLE - 34)
            local ar, ag, ab = NS.AccentColor()
            row.divider:SetColorTexture(ar, ag, ab, 0.7)
            row.divider:Show()
            row.role:SetText("")
            row.runs:SetText("")
            row.kept:SetText("")
            row.ms:SetText("")
            row.os:SetText("")
            row.de:SetText(Num(item.sent.de))
            row.bank:SetText("")
            local mats = item.sent.mats
            row.note:SetText(mats > 0 and ("|cffbbbbbb%d material%s|r"):format(mats, mats == 1 and "" or "s") or "")
            row.from:SetText("")
            return
        end
        if p then
            row.icon:SetPoint("LEFT", 2, 0)
            local label = (s.open[Key(p.name)] and "|cffffd100-|r  " or "|cffffd100+|r  ")
                .. "|c" .. NS.ClassColor(p.cls) .. p.name .. "|r"
            if not p.member then label = label .. (p.former and "  |cff888888removed|r" or "  |cff888888not a member|r") end
            if s.g.bank == p.name then label = label .. "  |cffffd100trash|r" end
            UI.RenderRow(row, label)
            row.text:SetWidth(COL_ROLE - 34)
            row.role:SetText(NS.RaidRoleText(s.g, p.name))
            local ar, ag, ab = NS.AccentColor()
            row.divider:SetColorTexture(ar, ag, ab, 0.7)
            row.divider:SetShown(item.first and true or false)
            row.runs:SetText(Num(p.runs))
            row.kept:SetText(p.kept > 0 and ("|cffffffff" .. p.kept .. "|r") or "|cff555555-|r")
            row.ms:SetText(Num(p.ms))
            -- greyed while it isn't part of Loot
            row.os:SetText(p.os > 0 and ((NS.CountsOffSpec() and OS_HEX or "|cff5f7fa8") .. p.os .. "|r") or "|cff555555-|r")
            row.de:SetText(Num(p.de))
            row.bank:SetText(Num(p.bank))
            -- combined: how the total splits over the groups; else what quality it was
            if s.others and #s.others > 0 then
                local parts = { ("|cffbbbbbb%s|r %d"):format(s.g.name, p.own) }
                for _, og in ipairs(s.others) do
                    parts[#parts + 1] = ("|cffbbbbbb%s|r %d"):format(og.name, p.from[og.id] or 0)
                end
                row.note:SetText(table.concat(parts, "   "))
            else
                row.note:SetText(QualityNote(p))
            end
            row.from:SetText("")
            return
        end
        row.role:SetText("")
        row.runs:SetText("")
        row.kept:SetText("")
        row.ms:SetText("")
        row.os:SetText("")
        row.de:SetText("")
        row.bank:SetText("")
        -- a drop listed under its material stands further in
        row.icon:SetPoint("LEFT", item.sub and 40 or 24, 0)
        if item.mat then
            -- every drop of one material on one line, with how many in all
            local mat = item.mat
            UI.RenderRow(row, (s.open[Key("\002" .. tostring(mat.id))] and "|cffffd100-|r  " or "|cffffd100+|r  ")
                .. NS.ItemLink(mat.e) .. " x" .. mat.n, NS.ItemIcon(mat.e.item) or "Interface\\Icons\\INV_Misc_QuestionMark")
            row.text:SetWidth(COL_RUNS - 18)
            local d0, d1 = date("%d %b", mat.t0), date("%d %b", mat.t1)
            row.from:SetText(("|cffbbbbbb%d drop%s, %s|r"):format(#mat.drops, #mat.drops == 1 and "" or "s", d0 == d1 and d0 or (d0 .. " to " .. d1)))
            -- who holds them
            row.note:SetText(mat.people == 1 and ("|c%s%s|r"):format(NS.ClassColor(mat.cls), mat.to)
                or ("|cffbbbbbb%d players|r"):format(mat.people))
        elseif e then
            local label = NS.ItemLink(e)
            if (e.n or 1) > 1 then label = label .. " x" .. e.n end
            UI.RenderRow(row, label, NS.ItemIcon(e.item) or "Interface\\Icons\\INV_Misc_QuestionMark")
            row.text:SetWidth(COL_RUNS - (item.sub and 34 or 18))
            row.from:SetText(("|cffbbbbbb%s|r  %s%s, %s"):format(date("%d %b", e.t or item.run.start),
                item.group and ("|cffffd100" .. item.group.name .. "|r  ") or "", item.run.inst, NS.SourceText(item.run, e)))
            local how = NS.HowText(e)
            -- which it is, where the line doesn't say so already
            if NS.IsHeld(e) then
                -- under Unassigned: who is holding it
                how = ("|cffbbbbbbheld by|r |c%s%s|r"):format(NS.ClassColor(e.cls), e.to or "?")
            elseif e.tag == "de" then
                -- under Disenchanted: who it was handed to
                how = ("|c%s%s|r  %s"):format(NS.ClassColor(e.cls), e.to or "?", how)
            elseif NS.IsOffSpec(e) then
                if not how:lower():find("off spec", 1, true) then how = how .. "  " .. OS_HEX .. "off spec|r" end
            elseif e.spec == "ms" then
                how = how .. "  |cffbbbbbbmain spec|r"
            end
            if e.tag and e.tag ~= "de" then how = how .. "  |cffffd100" .. NS.TAG[e.tag] .. "|r" end
            row.note:SetText(how)
            if not e.tag and NS.IsOffSpec(e) then row.tint:Show() end
        elseif item.part then
            -- under Disenchanted: the gear, then what came out of it
            UI.RenderRow(row, ("|cffffd100%s|r  |cffffd100%s|r  |cffbbbbbb%d|r"):format(item.shut and "+" or "-", item.part, item.n))
            row.text:SetWidth(COL_RUNS)
            row.from:SetText("")
            row.note:SetText("")
        else
            UI.RenderRow(row, "|cff888888nothing in this phase|r")
            row.text:SetWidth(COL_RUNS)
            row.from:SetText("")
            row.note:SetText("")
        end
    end

    local rows = math.floor((height - 46 - 4) / 20)
    s.list = UI.List(s, width, 20, rows, Render, function(_, item, mouse)
        if item.p and mouse == "RightButton" then
            local g, name = s.g, item.p.name
            UI.OpenMenu(NS.AtCursor(), NS.RaidRoleMenu({}, g, name), nil, function(v) NS.PickRaidRole(g, name, v) end)
        elseif item.p then
            local key = Key(item.p.name)
            s.open[key] = (not s.open[key]) or nil
            s:Layout()
        elseif item.held then
            local key = Key(HELD_KEY)
            s.open[key] = (not s.open[key]) or nil
            s:Layout()
        elseif item.sent then
            local key = Key(SENT_KEY)
            s.open[key] = (not s.open[key]) or nil
            s:Layout()
        elseif item.part then
            -- open unless folded: the key says folded
            local key = Key("\003" .. item.part)
            s.open[key] = (not s.open[key]) or nil
            s:Layout()
        elseif item.mat then
            if IsShiftKeyDown() then
                NS.InsertLink(item.mat.e)
            elseif mouse ~= "RightButton" then
                local key = Key("\002" .. tostring(item.mat.id))
                s.open[key] = (not s.open[key]) or nil
                s:Layout()
            end
        elseif item.e then
            if mouse == "RightButton" then
                NS.EntryMenu(item.run, item.e)
            elseif IsShiftKeyDown() then
                NS.InsertLink(item.e)
            end
        end
    end)
    s.list:SetPoint("TOPLEFT", 0, -46)

    s.empty = UI.Text(s, "This raid group has no members yet.\n\nAdd them on the Groups tab.", "GameFontDisable")
    s.empty:SetPoint("CENTER", s.list, "CENTER")
    s.empty:SetJustifyH("CENTER")

    function s:SetGroup(g)
        if self.g ~= g then self.phase = nil end
        self.g = g
        self:Refresh()
    end

    -- The phase on screen: its place in the group's phases, nil for all of them.
    function s:PhaseShown()
        if not self.g then return nil end
        return (PhaseIndex())
    end

    -- Adds the phase up again, every drop of it, and draws it. For whatever
    -- changes what is counted: the group, the phase, off spec, any new data.
    function s:Refresh()
        local g = self.g
        if not g then return end
        local people, sessions, others, sent, held = NS.PhaseSummary(g, (PhaseIndex()))
        self.sums = { people = people, sessions = sessions, sent = sent, held = held }
        self.others = others
        self:Layout()
    end

    -- Draws the sums there are: enough when only the order changed, or which
    -- lines are open.
    function s:Layout()
        local g, sums = self.g, self.sums
        if not (g and sums) then return end
        local people, sessions, others, sent = sums.people, sums.sessions, self.others, sums.sent
        self.countOS:Refresh()
        combine:SetText(#others == 0 and "Combine" or ("Combined: +" .. #others))
        -- the order: that, then the name. A column's numbers: most first.
        local sort = SortMode()
        local slotOf = sort == "party" and not g.pickup and select(2, NS.GroupSlots(g)) or {}
        local key, block = {}, {}
        for _, p in ipairs(people) do
            if sort == "role" then
                key[p] = NS.RaidRoleRank(p.role)
                block[p] = p.role or ""
            elseif sort == "class" then
                key[p] = NS.ClassSortKey(p.cls)
                block[p] = p.cls or ""
            elseif sort == "party" then
                local slot = slotOf[p.name]
                key[p] = slot or 999
                block[p] = slot and math.ceil(slot / 5) or 0
            elseif sort == "most" then
                key[p] = -p.kept
            elseif sort == "least" then
                key[p] = p.kept
            elseif sort == "name" then
                key[p] = 0
            else
                key[p] = -(p[sort] or 0)
            end
        end
        table.sort(people, function(a, b)
            if key[a] ~= key[b] then return key[a] < key[b] end
            return a.name:lower() < b.name:lower()
        end)
        for at, head in pairs(self.heads) do
            head.text:SetText(at == HEAD_OF[sort] and ("|cffffffff" .. head.label .. (sort == "least" and " ^" or " v") .. "|r") or head.label)
        end
        self.sort:Refresh()
        self.people = people
        local rows, drops, aside, allOpen = {}, 0, 0, #people > 0
        for i, p in ipairs(people) do
            rows[#rows + 1] = { p = p, first = i > 1 and block[people[i - 1]] ~= block[p] or nil }
            drops = drops + p.kept
            aside = aside + (p.all - p.kept)
            if self.open[Key(p.name)] then
                for i = #p.loot, 1, -1 do -- newest first
                    rows[#rows + 1] = { e = p.loot[i].e, run = p.loot[i].run, group = p.loot[i].group }
                end
                if #p.loot == 0 then rows[#rows + 1] = { none = true } end
            else
                allOpen = false
            end
        end
        -- what the master looter still has to hand out: one line under the players
        local held = sums.held
        self.held = held and #held.loot > 0 and held or nil
        if self.held then
            rows[#rows + 1] = { held = held }
            if self.open[Key(HELD_KEY)] then
                for i = #held.loot, 1, -1 do -- newest first
                    rows[#rows + 1] = { e = held.loot[i].e, run = held.loot[i].run }
                end
            else
                allOpen = false
            end
        end
        -- what was sent to be disenchanted: one line under the players
        self.sent = sent and #sent.loot > 0 and sent or nil
        if self.sent then
            rows[#rows + 1] = { sent = sent }
            if self.open[Key(SENT_KEY)] then
                -- the gear that was disenchanted, then what came out of it; newest first in each
                for _, part in ipairs({ { false, "Gear", sent.de }, { true, "Materials", sent.mats } }) do
                    -- a click on a heading folds what is under it
                    local shut = self.open[Key("\003" .. part[2])]
                    if part[3] > 0 and not part[1] then
                        rows[#rows + 1] = { part = part[2], n = part[3], shut = shut }
                        for i = #sent.loot, 1, -1 do
                            local x = sent.loot[i]
                            if not x.mat and not shut then rows[#rows + 1] = { e = x.e, run = x.run, group = x.group } end
                        end
                    elseif part[3] > 0 then
                        -- like materials on one line with their total, whichever day or
                        -- boss they came from; a click on the line lists its drops
                        rows[#rows + 1] = { part = part[2], n = part[3], shut = shut }
                        local by, mats = {}, {}
                        for _, x in ipairs(sent.loot) do
                            if x.mat then
                                local e = x.e
                                local id = e.item or NS.ItemName(e)
                                local t = e.t or x.run.start or 0
                                local mat = by[id]
                                if not mat then
                                    mat = { id = id, e = e, n = 0, drops = {}, name = tostring(NS.ItemName(e)), t0 = t, t1 = t,
                                        to = e.to or "?", cls = e.cls, people = 1, seen = { [e.to or "?"] = true } }
                                    by[id] = mat
                                    mats[#mats + 1] = mat
                                end
                                mat.n = mat.n + (e.n or 1)
                                mat.drops[#mat.drops + 1] = { e = e, run = x.run, group = x.group, t = t, at = #mat.drops }
                                if t < mat.t0 then mat.t0 = t end
                                if t >= mat.t1 then mat.t1, mat.e = t, e end -- the newest drop's link
                                if not mat.seen[e.to or "?"] then
                                    mat.seen[e.to or "?"] = true
                                    mat.people = mat.people + 1
                                end
                            end
                        end
                        -- the most of first
                        table.sort(mats, function(a, b)
                            if a.n ~= b.n then return a.n > b.n end
                            return a.name:lower() < b.name:lower()
                        end)
                        for _, mat in ipairs(shut and {} or mats) do
                            rows[#rows + 1] = { mat = mat }
                            if self.open[Key("\002" .. tostring(mat.id))] then
                                -- newest first
                                table.sort(mat.drops, function(a, b)
                                    if a.t ~= b.t then return a.t > b.t end
                                    return a.at > b.at
                                end)
                                for _, x in ipairs(mat.drops) do rows[#rows + 1] = { e = x.e, run = x.run, group = x.group, sub = true } end
                            end
                        end
                    end
                end
            else
                allOpen = false
            end
        end
        self.list:SetData(rows)
        self.empty:SetShown(#people == 0)
        self.count:SetText(("%d session%s, %d loot"):format(sessions, sessions == 1 and "" or "s", drops)
            .. (aside > 0 and (", %d off spec not counted"):format(aside) or "")
            .. (#others > 0 and ", other groups counted" or ""))
        self.next:SetText(NS.NextRaidText(g.id))
        expand:SetText(allOpen and "Collapse all" or "Expand all")
        phaseDD:Refresh()
    end

    return s
end
