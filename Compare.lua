---------------------------------------------------------
--  LootLedger - Groups tab: two groups side by side
--  Author: Dranged
---------------------------------------------------------
-- "Compare groups" on the Groups tab puts two groups next to each other: each
-- with its layout, its bench and how it is made up (roles, classes, what it
-- brings). A player is dragged onto a slot or a bench of either group. Within
-- a group that is the layout's own placing. Onto the other group it moves the
-- player there, with their class and spec (NS.MoveMember); dropped on a taken
-- slot, the two players swap groups. A player who leaves a group stays in its
-- history, as anybody removed from it does. With Ctrl held when letting go the
-- player is copied instead (NS.CopyMember): in both groups afterwards.
-- Over each bench is a box that adds a player to that group, the same box as
-- on the group's own page (NS.AddBox): they land on that bench.
-- The left group's bench is at the far left and the right group's at the far
-- right, so the two layouts are next to each other in the middle.
local ADDON, NS = ...
local UI = NS.UI

local HALF_W, HALF_GAP = 655, 14
local BOX_W, BOX_GAP, HEAD_H = 201, 10, 18
local BENCH_W, BENCH_ROWS, BENCH_ROW_H = 200, 22, 18
local SIDES_Y = -30  -- under the pane's own bar
local BOXES_Y = -88  -- in a side: under its group, its counts and its three lines

local pane
local sides = {}      -- [1] the left one, [2] the right one
local comparing = false

local drag     -- the player in hand: { side, name }
local dragTag  -- their name, following the cursor
local dragged  -- true for the rest of the frame a drag ended in: that release is no click

local function Other(side) return sides[3 - side.n] end

---------------------------------------------------------
--  SECTION: Moving a player
---------------------------------------------------------
local function Colored(g, name)
    return "|c" .. NS.ClassColor(NS.Members(g)[name] or nil) .. name .. "|r"
end

local function CtrlDown() return (IsControlKeyDown and IsControlKeyDown()) and true or false end

-- To the other group; slot: where in its layout, or nil for its bench. copy:
-- they stay in this one too.
local function Move(from, name, to, slot, copy)
    if not (from.g and to.g) then return end
    local label = Colored(from.g, name)
    local ok, other
    if copy then ok, other = NS.CopyMember(from.g, to.g, name, slot) else ok, other = NS.MoveMember(from.g, to.g, name, slot) end
    if not ok then
        if other == "there" then NS.Print(("%s is already in %s."):format(label, to.g.name)) end
        return
    end
    if copy then
        NS.Print(("%s copied to %s."):format(label, to.g.name))
    elseif other then
        NS.Print(("%s moved to %s, %s to %s."):format(label, to.g.name, Colored(from.g, other), from.g.name))
    else
        NS.Print(("%s moved to %s."):format(label, to.g.name))
    end
end

local function PlaceFirstFree(g, name)
    local slots = NS.GroupSlots(g)
    for free = 1, NS.GroupSize(g) do
        if slots[free] == nil then
            NS.PlaceMember(g, name, free)
            return
        end
    end
    NS.Print("every slot is taken. Drag them onto a slot to swap.")
end

local function PlayerMenu(side, name, anchor)
    local g, other = side.g, Other(side)
    if not g then return end
    local items = {}
    if other.g then
        items[#items + 1] = { value = "move", label = "Move to " .. other.g.name }
        items[#items + 1] = { value = "copy", label = "Copy to " .. other.g.name }
    end
    if NS.SlotOf(g, name) then
        items[#items + 1] = { value = "unplace", label = "Take out of the layout" }
    else
        items[#items + 1] = { value = "place", label = "Put in the first free slot" }
    end
    UI.OpenMenu(anchor or NS.AtCursor(), items, nil, function(v)
        if side.g ~= g or NS.Members(g)[name] == nil then return end
        if v == "move" or v == "copy" then
            Move(side, name, other, nil, v == "copy")
        elseif v == "unplace" then
            NS.Unplace(g, name)
        elseif v == "place" then
            PlaceFirstFree(g, name)
        end
    end)
end

-- An empty slot: that group's bench to pick from.
local function BenchMenu(side, button)
    local g = side.g
    if not g then return end
    local items = {}
    for _, name in ipairs(NS.Bench(g)) do
        items[#items + 1] = { value = name, label = ("%s  |cff888888%s|r"):format(Colored(g, name), NS.RaidRoleText(g, name))
            .. (NS.IsPlaceholder(g, name) and "  |cffffa030placeholder|r" or "") }
    end
    if #items == 0 then items[1] = { value = "", label = "|cff888888Nobody on the bench|r" } end
    local slot = button.slot
    UI.OpenMenu(button, items, nil, function(v)
        if side.g == g and v ~= "" then NS.PlaceMember(g, v, slot) end
    end)
end

---------------------------------------------------------
--  SECTION: Dragging
---------------------------------------------------------
-- What the cursor is over: the side, and a slot's number, "bench" for its
-- bench list, or "side" for anywhere else on it.
local function DragTarget()
    for n = 1, 2 do
        local side = sides[n]
        if side and side.g then
            for slot = 1, NS.GroupSize(side.g) do
                local b = side.slots[slot]
                if b and b:IsVisible() and b:IsMouseOver() then return side, slot end
            end
            if side.list:IsMouseOver() then return side, "bench" end
            if side.frame:IsMouseOver() then return side, "side" end
        end
    end
    return nil
end

local function MarkTarget(side, target)
    for n = 1, 2 do
        local s = sides[n]
        if s then
            for slot, b in pairs(s.slots) do b.drop:SetShown(s == side and slot == target) end
            -- the bench takes a player of its own layout, or anybody of the other group
            local onBench = s == side and drag ~= nil and (target == "bench" or (target == "side" and drag.side ~= s))
            s.benchDrop:SetShown(onBench and true or false)
        end
    end
end

local function StartDrag(side, name)
    if not (side.g and name) then return end
    UI.CloseMenu()
    GameTooltip:Hide()
    if not dragTag then
        dragTag = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
        dragTag:SetFrameStrata("TOOLTIP")
        dragTag:SetSize(170, 22)
        dragTag:EnableMouse(false)
        UI.Backdrop(dragTag, 0.06, 0.06, 0.07, 0.95)
        dragTag.text = UI.Text(dragTag, "")
        dragTag.text:SetPoint("LEFT", 6, 0)
        dragTag.text:SetPoint("RIGHT", -6, 0)
        dragTag.text:SetWordWrap(false)
        NS.NoteThemeFonts(dragTag)
        dragTag:SetScript("OnUpdate", function(self)
            local x, y = GetCursorPosition()
            local scale = UIParent:GetEffectiveScale()
            self:ClearAllPoints()
            self:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / scale + 14, y / scale - 6)
            local side, target = DragTarget()
            MarkTarget(side, target)
            -- with Ctrl held over the other group: a copy
            local copy = CtrlDown() and drag ~= nil and side ~= nil and side ~= drag.side
            if copy ~= self.copy then
                self.copy = copy
                self.text:SetText(self.label .. (copy and "  |cff40ff40copy|r" or ""))
            end
        end)
    end
    drag = { side = side, name = name }
    dragTag.label, dragTag.copy = Colored(side.g, name), false
    dragTag.text:SetText(dragTag.label)
    dragTag:Show()
end

-- Let go. In their own group: onto a slot places them, onto the bench takes
-- them out of the layout. In the other group: onto a slot or anywhere else on
-- it moves them there, or copies them with Ctrl held.
local function EndDrag()
    local d = drag
    local side, target = DragTarget()
    drag = nil
    if dragTag then dragTag:Hide() end
    MarkTarget(nil)
    if not d then return end
    dragged = true
    C_Timer.After(0, function() dragged = nil end)
    local g = d.side.g
    if not (side and g) or NS.Members(g)[d.name] == nil then return end
    if side == d.side then
        if type(target) == "number" then
            NS.PlaceMember(g, d.name, target)
        elseif target == "bench" then
            NS.Unplace(g, d.name)
        end
    else
        Move(d.side, d.name, side, type(target) == "number" and target or nil, CtrlDown())
    end
end

local function PlayerTip(owner, side, name)
    local g = side.g
    if not g then return end
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    GameTooltip:AddLine(Colored(g, name))
    for _, line in ipairs(NS.RaidRoleLines(g, name)) do GameTooltip:AddLine(line, 1, 0.82, 0) end
    local s = owner.statusKey and NS.STATUS[owner.statusKey]
    if s then GameTooltip:AddLine(s[4], s[1], s[2], s[3]) end
    GameTooltip:AddLine("Drag to a slot or a bench, in either group.", 0.6, 0.6, 0.6)
    GameTooltip:AddLine("Ctrl-drag to the other group to copy.", 0.6, 0.6, 0.6)
    GameTooltip:AddLine("Click for more.", 0.6, 0.6, 0.6)
    GameTooltip:Show()
end

---------------------------------------------------------
--  SECTION: One side
---------------------------------------------------------
local function SlotButton(side, box, i)
    local b = CreateFrame("Button", nil, box)
    b.back = b:CreateTexture(nil, "BACKGROUND")
    b.back:SetAllPoints()
    b.back:SetColorTexture(1, 1, 1, i % 2 == 1 and 0.04 or 0.02)
    -- where a dragged player would land
    b.drop = b:CreateTexture(nil, "BORDER")
    b.drop:SetAllPoints()
    b.drop:Hide()
    local hover = b:CreateTexture(nil, "HIGHLIGHT")
    hover:SetAllPoints()
    hover:SetColorTexture(1, 1, 1, 0.08)
    b.text = UI.Text(b, "")
    b.text:SetPoint("LEFT", 6, 0)
    b.text:SetWidth(118)
    b.text:SetWordWrap(false)
    b.role = UI.Text(b, "", "GameFontHighlightSmall")
    b.role:SetPoint("RIGHT", -5, 0)
    b.role:SetWidth(66)
    b.role:SetJustifyH("RIGHT")
    b.role:SetWordWrap(false)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:RegisterForDrag("LeftButton")
    b:SetScript("OnClick", function(self, mouse)
        if dragged or drag then return end
        if self.name then
            PlayerMenu(side, self.name, self)
        elseif mouse ~= "RightButton" then
            BenchMenu(side, self)
        end
    end)
    b:SetScript("OnDragStart", function(self)
        if self.name then StartDrag(side, self.name) end
    end)
    b:SetScript("OnDragStop", EndDrag)
    b:SetScript("OnEnter", function(self)
        if drag then return end
        if self.name then return PlayerTip(self, side, self.name) end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("Empty slot")
        GameTooltip:AddLine("Click to pick a player from this group's bench.", 1, 1, 1)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return b
end

local function PartyBox(side, n)
    local box = CreateFrame("Frame", nil, side.frame, "BackdropTemplate")
    UI.Backdrop(box, 0.03, 0.03, 0.035, 0.95)
    box.title = UI.Text(box, "", "GameFontNormalSmall")
    box.title:SetPoint("TOPLEFT", 6, -4)
    box.count = UI.Text(box, "", "GameFontDisableSmall")
    box.count:SetPoint("TOPRIGHT", -6, -4)
    box.slots = {}
    for i = 1, 5 do
        local b = SlotButton(side, box, i)
        b.slot = (n - 1) * 5 + i
        box.slots[i] = b
        side.slots[b.slot] = b
    end
    NS.NoteThemeFonts(box) -- made after the window was themed
    return box
end

-- Two parties to a line. Up to three lines (a raid of 30) a slot is as tall as
-- on the group's own page; with four, a little lower so 40 players still fit.
local function PlaceBox(side, box, n, slotH)
    local boxH = HEAD_H + 5 * slotH + 6
    local col, line = (n - 1) % 2, math.floor((n - 1) / 2)
    box:SetSize(BOX_W, boxH)
    box:ClearAllPoints()
    box:SetPoint("TOPLEFT", side.frame, "TOPLEFT", side.boxesX + col * (BOX_W + BOX_GAP), BOXES_Y - line * (boxH + BOX_GAP))
    for i, b in ipairs(box.slots) do
        b:SetHeight(slotH)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", 2, -HEAD_H - 2 - (i - 1) * slotH)
        b:SetPoint("RIGHT", box, "RIGHT", -2, 0)
    end
end

local function RenderBench(row, item)
    if not row.role then
        row.role = UI.Text(row, "", "GameFontHighlightSmall")
        row.role:SetPoint("RIGHT", row, "RIGHT", -4, 0)
        row:RegisterForDrag("LeftButton")
        row:SetScript("OnDragStart", function(self)
            if self.item then StartDrag(self.item.side, self.item.name) end
        end)
        row:SetScript("OnDragStop", EndDrag)
        row:SetScript("OnEnter", function(self)
            if drag or not self.item then return end
            PlayerTip(self, self.item.side, self.item.name)
        end)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    UI.RenderRow(row, "|c" .. NS.ClassColor(item.cls) .. item.name .. "|r")
    -- a placeholder has a fill behind it here too
    NS.HoldMark(row, NS.IsPlaceholder(item.side.g, item.name))
    row.role:SetText(item.side.g and NS.RaidRoleText(item.side.g, item.name) or "")
end

-- Picks the group a side shows. The other side's group: the two change places.
local function Pick(side, g)
    if not g or g.pickup then return end
    local other = Other(side)
    if other.g == g then other.g = side.g end
    side.g = g
    NS.db.compare = { sides[1].g and sides[1].g.id or nil, sides[2].g and sides[2].g.id or nil }
    NS.RefreshCompare()
end

local function BuildSide(n)
    local side = { n = n, slots = {}, boxes = {} }
    sides[n] = side
    local f = CreateFrame("Frame", nil, pane)
    side.frame = f
    f:SetWidth(HALF_W)
    f:SetPoint("TOPLEFT", pane, "TOPLEFT", (n - 1) * (HALF_W + HALF_GAP), SIDES_Y)
    f:SetPoint("BOTTOMLEFT", pane, "BOTTOMLEFT", (n - 1) * (HALF_W + HALF_GAP), 0)
    -- the left group's bench is at the far left, the right group's at the far right
    side.benchX = n == 1 and 0 or (2 * BOX_W + BOX_GAP + 14)
    side.boxesX = n == 1 and (BENCH_W + 14) or 0

    side.dd = UI.Dropdown(f, 240, function()
        local items = {}
        for _, g in ipairs(NS.Groups()) do
            local count = 0
            for _ in pairs(NS.Members(g)) do count = count + 1 end
            items[#items + 1] = { value = g.id, label = ("%s  |cff888888%d|r"):format(g.name, count) }
        end
        return items
    end, function() return side.g and side.g.id or 0 end, function(v) Pick(side, NS.Group(v)) end)
    side.dd:SetPoint("TOPLEFT", 0, 0)
    side.count = UI.Text(f, "", "GameFontNormalSmall")
    side.count:SetPoint("LEFT", side.dd, "RIGHT", 12, 0)
    local function Line(y)
        local fs = UI.Text(f, "", "GameFontHighlightSmall")
        fs:SetPoint("TOPLEFT", 2, y)
        fs:SetWidth(HALF_W - 4)
        fs:SetJustifyH("LEFT")
        fs:SetWordWrap(false)
        return fs
    end
    side.roles = Line(-30)
    side.classes = Line(-46)
    -- what it brings, counted; hover for what is missing
    side.buffs = CreateFrame("Button", nil, f)
    side.buffs:SetPoint("TOPLEFT", 0, -60)
    side.buffs:SetSize(HALF_W, 16)
    side.buffs.text = UI.Text(side.buffs, "", "GameFontHighlightSmall")
    side.buffs.text:SetPoint("LEFT", 2, 0)
    side.buffs.text:SetWordWrap(false)
    side.buffs:SetScript("OnEnter", function(self)
        if not side.sections then return end
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT", 0, -2)
        GameTooltip:AddLine(side.g and side.g.name or "")
        for _, section in ipairs(side.sections) do
            if not section.count then
                local no, maybe = {}, {}
                for _, item in ipairs(section.items) do
                    if not item.covered then
                        if item.state == "no" then no[#no + 1] = item.name elseif item.state == "maybe" then maybe[#maybe + 1] = item.name end
                    end
                end
                GameTooltip:AddLine(section.title, 1, 0.82, 0)
                if #no > 0 then GameTooltip:AddLine("Missing: " .. table.concat(no, ", "), 1, 0.33, 0.33, true) end
                if #maybe > 0 then GameTooltip:AddLine("Depends on a spec: " .. table.concat(maybe, ", "), 1, 0.82, 0, true) end
                if #no + #maybe == 0 then GameTooltip:AddLine("Nothing missing.", 1, 1, 1) end
            end
        end
        GameTooltip:Show()
    end)
    side.buffs:SetScript("OnLeave", function() GameTooltip:Hide() end)

    side.benchHead = UI.Text(f, "", "GameFontNormalSmall")
    side.benchHead:SetPoint("TOPLEFT", side.benchX + 2, BOXES_Y)
    side.list = UI.List(f, BENCH_W, BENCH_ROW_H, BENCH_ROWS, RenderBench, function(_, item)
        if dragged or drag then return end
        PlayerMenu(side, item.name)
    end)
    side.list:SetPoint("TOPLEFT", side.benchX, BOXES_Y - 44)
    -- a new member for this group: they land on its bench
    side.add = NS.AddBox(f, function() return side.g end, nil, { hint = "Add a player", popRight = n == 2 })
    side.add:SetSize(BENCH_W - 10, 20)
    side.add:SetPoint("TOPLEFT", side.benchX + 8, BOXES_Y - 18)
    -- where a dragged player would land: the whole bench
    side.benchDrop = side.list:CreateTexture(nil, "BORDER")
    side.benchDrop:SetAllPoints()
    side.benchDrop:Hide()
    side.empty = UI.Text(f, "Pick a group.", "GameFontDisable")
    side.empty:SetPoint("TOPLEFT", 2, -34)
    return side
end

local function RefreshSide(side)
    local g = side.g
    side.dd:Refresh()
    local on = g ~= nil
    side.empty:SetShown(not on)
    for _, part in ipairs({ side.count, side.roles, side.classes, side.buffs, side.benchHead, side.list, side.add }) do part:SetShown(on) end
    if not on then
        for _, box in ipairs(side.boxes) do box:Hide() end
        side.sections = nil
        return
    end
    local members = NS.Members(g)
    local slots, at = NS.GroupSlots(g)
    local parties, dungeon = NS.PartyCount(g), NS.GroupKind(g) == "dungeon"
    local slotH = math.ceil(parties / 2) <= 3 and 20 or 16
    local status = NS.GroupStatus(g)
    local ar, ag, ab = NS.AccentColor()
    side.benchDrop:SetColorTexture(ar, ag, ab, 0.18)
    local placed = 0
    for n = 1, math.max(parties, #side.boxes) do
        local box = side.boxes[n]
        if n <= parties and not box then
            box = PartyBox(side, n)
            side.boxes[n] = box
        end
        if box then
            box:SetShown(n <= parties)
            if n <= parties then
                PlaceBox(side, box, n, slotH)
                local filled = 0
                for _, b in ipairs(box.slots) do
                    local name = slots[b.slot]
                    b.name = name
                    b.drop:SetColorTexture(ar, ag, ab, 0.3)
                    NS.HoldMark(b, NS.IsPlaceholder(g, name))
                    NS.StatusMark(b, name and status[name])
                    if name then
                        filled = filled + 1
                        b.text:SetText(Colored(g, name))
                        b.role:SetText(NS.RaidRoleText(g, name))
                    else
                        b.text:SetText("|cff555555empty|r")
                        b.role:SetText("")
                    end
                end
                placed = placed + filled
                box.title:SetText(dungeon and "Group" or ("Group " .. n))
                box.count:SetText(filled .. "/5")
            end
        end
    end
    local rows, bench = {}, {}
    for _, name in ipairs(NS.MemberNames(g)) do rows[#rows + 1] = { name = name, cls = members[name] or nil } end
    for _, name in ipairs(NS.Bench(g)) do bench[#bench + 1] = { name = name, cls = members[name] or nil, side = side } end
    side.list:SetData(bench)
    side.benchHead:SetText(("Bench  |cff888888%d|r"):format(#bench))
    side.count:SetText(("%d members, %d in the layout"):format(#rows, placed))
    -- how it is made up, counted the way the group's own page counts it
    local roleLine, classLine, players = NS.GroupMakeup(g, rows, placed, at)
    side.roles:SetText(roleLine)
    side.classes:SetText(classLine)
    side.sections = #players > 0 and NS.BuffSummary(players) or nil
    local parts = {}
    for _, section in ipairs(side.sections or {}) do
        if not section.count then
            local have, of = 0, #section.items - section.covered
            for _, item in ipairs(section.items) do
                if item.state == "yes" then have = have + 1 end
            end
            parts[#parts + 1] = ("|cffffd100%s|r %s%d/%d|r"):format(section.title, have >= of and "|cff40ff40" or "|cffffffff", have, of)
        end
    end
    side.buffs.text:SetText(table.concat(parts, "     "))
end

---------------------------------------------------------
--  SECTION: The pane
---------------------------------------------------------
local function Build(page)
    pane = CreateFrame("Frame", nil, page)
    pane:SetAllPoints(page)
    pane:Hide()
    pane.close = UI.Button(pane, "Close compare", 120, 22, function() NS.CloseCompare() end)
    pane.close:SetPoint("TOPLEFT", 0, 0)
    pane.hint = UI.Text(pane, "Drag a player onto a slot or the bench of either group. Dropped on a taken slot of the other group, the two swap groups. Hold Ctrl to copy instead. Type a name over a bench to add a player.",
        "GameFontDisableSmall")
    pane.hint:SetPoint("LEFT", pane.close, "RIGHT", 14, 0)
    BuildSide(1)
    BuildSide(2)
    -- a line between the two
    local rule = pane:CreateTexture(nil, "ARTWORK")
    rule:SetColorTexture(0.25, 0.25, 0.28, 1)
    rule:SetWidth(1)
    rule:SetPoint("TOP", pane, "TOPLEFT", HALF_W + HALF_GAP / 2, SIDES_Y)
    rule:SetPoint("BOTTOM", pane, "BOTTOMLEFT", HALF_W + HALF_GAP / 2, 0)
    pane:SetScript("OnHide", function()
        if drag then
            drag = nil
            if dragTag then dragTag:Hide() end
            MarkTarget(nil)
        end
    end)
    NS.NoteThemeFonts(pane)
    return pane
end

local function Usable(g) return g and not g.pickup and NS.Group(g.id) == g end

-- Drawn by the Groups tab (NS.RefreshMembers) whenever it is.
function NS.RefreshCompare()
    if not pane then return end
    if comparing then
        local groups = NS.Groups()
        -- a group that is gone (deleted): another takes its side
        for n = 1, 2 do
            local side = sides[n]
            if not Usable(side.g) then
                side.g = nil
                for _, g in ipairs(groups) do
                    if not side.g and g ~= Other(side).g then side.g = g end
                end
            end
        end
        if #groups < 2 then comparing = false end
    end
    pane:SetShown(comparing)
    if not comparing then return end
    RefreshSide(sides[1])
    RefreshSide(sides[2])
end

function NS.CompareShown() return comparing end

-- a: the left group (left out: the one compared last). b: the right one (left
-- out: the one compared with last, else the first other group of a's size,
-- else the first other group).
function NS.ShowCompare(a, b)
    local page = (NS.MembersState())
    if not page then return false end
    local groups = NS.Groups()
    if #groups < 2 then
        NS.Print("comparing takes two groups. New group makes another.")
        return false
    end
    if not pane then Build(page) end
    local saved = type(NS.db.compare) == "table" and NS.db.compare or {}
    if not Usable(a) then a = NS.Group(saved[1]) end
    if not Usable(a) then a = groups[1] end
    if not Usable(b) or b == a then b = NS.Group(saved[2]) end
    if not Usable(b) or b == a then
        b = nil
        for _, g in ipairs(groups) do
            if not b and g ~= a and NS.GroupSize(g) == NS.GroupSize(a) then b = g end
        end
        for _, g in ipairs(groups) do
            if not b and g ~= a then b = g end
        end
    end
    sides[1].g, sides[2].g = a, b
    NS.db.compare = { a.id, b.id }
    comparing = true
    NS.RefreshMembers()
    return true
end

-- Back to the group's own page, on the left group.
function NS.CloseCompare()
    if not comparing then return end
    comparing = false
    local g = sides[1] and sides[1].g
    if pane then pane:Hide() end
    if Usable(g) then NS.ShowMembers(g) else NS.RefreshMembers() end
end

-- For the tests: the pane and its two sides.
function NS.CompareState() return pane, sides end
