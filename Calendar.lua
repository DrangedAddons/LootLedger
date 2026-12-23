---------------------------------------------------------
--  LootLedger - raid calendar
--  Author: Dranged
---------------------------------------------------------
-- The "Raid calendar" tab of the main window (History.lua makes the tabs and
-- asks for this page). A month of days on the left, each showing the events
-- planned on it. Click a day and its events are listed on the right, above a
-- form that is ready to add a new one. Click an event, in a day or in that
-- list, and it is selected: the form shows its details to change, with Remove,
-- "Open group" (the Groups tab on its raid group) and "Open in Loot history"
-- (what was recorded for it, or its roster while it is still to come:
-- NS.OpenPlanned, History.lua). "Add event", by the day's name, goes back to a
-- new event on the day. The form: raid group, type (dungeon, raid, PvP,
-- other), which one of that type or a placeholder, a note, start time, repeat.
-- A change to a repeating event asks which dates it is for: that one, that one
-- and the later ones, or all of them.
-- The plans themselves live in Plan.lua.
local ADDON, NS = ...
local UI = NS.UI

local CELL_W, CELL_H, LINES = 124, 90, 3
local PANEL_X, PANEL_W = 7 * CELL_W + 16, 320

local frame, cells, monthText, dayTitle, dayList, hint, menuAnchor
local groupDD, kindDD, instDD, whichLabel, noteEdit, hourDD, minDD, repeatDD, saveButton, addButton, removeButton, openButton, groupButton, formTitle
local shownY, shownM -- the month on screen
local picked         -- the day picked (a day number)
local editing        -- the event of that day that is selected: { plan, day, t }; nil while adding a new one
-- inst false: a placeholder. kind nil until the form is first used.
local form = { group = false, kind = nil, inst = false, note = "", hh = 20, mm = 0, every = 7 }

local function Refresh() end -- set below

local function FirstGroup()
    local view = NS.ViewGroup()
    if not view.pickup then return view.id end
    local g = NS.Groups()[1]
    return g and g.id or false
end

local function NewForm(groupId)
    editing = nil
    if groupId and NS.Group(groupId) and not NS.Group(groupId).pickup then
        form.group = groupId
    elseif not (form.group and NS.Group(form.group)) then
        form.group = FirstGroup()
    end
    -- the type and the pick carry over from the last raid planned; the note doesn't
    if not form.kind then
        form.kind = NS.PlanKindLabel(NS.db.lastKind) and NS.db.lastKind or "raid"
        form.inst = form.kind ~= "other" and NS.db.lastInst or false
    end
    form.note = ""
end

local function Edit(occ)
    local p = occ.plan
    editing = occ
    form.group, form.hh, form.mm, form.every = p.group, p.hh, p.mm, p.every or 0
    form.kind, form.inst, form.note = NS.PlanKind(p), p.inst or false, p.note or ""
end

-- A raid's group, on the Groups tab.
local function OpenGroup(occ)
    local g = occ and occ.plan and NS.Group(occ.plan.group)
    if g and not g.pickup then NS.ShowMembers(g) end
end

local function PlanLine(occ, withGroup)
    local p = occ.plan
    local g = NS.Group(p.group)
    local on = occ.t <= NS.Now() and occ.t + NS.PLAN_LASTS > NS.Now()
    local line = ("%s%s|r  %s"):format(on and "|cff40ff40" or "|cffffd100", date("%H:%M", occ.t), NS.PlanLabel(p, withGroup))
    if withGroup then
        line = line .. ("  |cff888888%s, %s|r"):format(g and g.name or "?", NS.RepeatText(p))
    end
    return line
end

local function CellTip(self)
    if not self.day then return end
    local plans = NS.DayPlans(self.day)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine(NS.DayText(self.day, "%A %d %B %Y"))
    for _, occ in ipairs(plans) do
        local g = NS.Group(occ.plan.group)
        GameTooltip:AddDoubleLine(date("%H:%M", occ.t) .. "  " .. NS.PlanLabel(occ.plan, true),
            (g and g.name or "?") .. ", " .. NS.RepeatText(occ.plan), 1, 1, 1, 0.7, 0.7, 0.7)
    end
    if #plans == 0 then GameTooltip:AddLine("Nothing planned", 0.6, 0.6, 0.6) end
    GameTooltip:AddLine("Click to select day.", 0.6, 0.6, 0.6)
    GameTooltip:Show()
end

local function Step(months)
    shownM = shownM + months
    while shownM > 12 do shownM, shownY = shownM - 12, shownY + 1 end
    while shownM < 1 do shownM, shownY = shownM + 12, shownY - 1 end
    Refresh()
end

local function ShowMonthOf(day)
    local y, m = NS.DayDate(day)
    shownY, shownM = y, m
end

-- What is typed in the note box counts even while the cursor is still in it:
-- a click on a button doesn't always take the cursor out first.
local function Commit()
    if noteEdit:HasFocus() then
        form.note = strtrim(noteEdit:GetText() or "")
        noteEdit:ClearFocus()
    end
end

-- A repeating raid: which of its dates a change or a removal is for.
local function AskWhich(occ, onPick)
    local day = NS.DayText(occ.day, "%d %b")
    UI.OpenMenu(menuAnchor, {
        { value = "one", label = "Only " .. day },
        { value = "later", label = day .. " and every date after it" },
        { value = "all", label = "Every date of this event" },
    }, nil, onPick)
end

local function Save()
    Commit()
    local g = form.group and NS.Group(form.group)
    if not g then
        NS.Print("make a raid group first (New raid group in the main window), then plan its raids.")
        return
    end
    local group, hh, mm, every = form.group, form.hh, form.mm, form.every
    local what = { kind = form.kind, inst = form.inst or nil, note = form.note }
    if not editing then
        local p = NS.AddPlan(group, what, picked, hh, mm, every)
        if p then
            form.note = "" -- the type and the pick stay for the next one; the note was this one's
            NS.Print(("%s: %s on %s at %02d:%02d, %s."):format(g.name, NS.PlanLabel(p, true), NS.DayText(picked, "%a %d %b"),
                p.hh, p.mm, NS.RepeatText(p)))
        end
    elseif (editing.plan.every or 0) == 0 then
        NS.EditPlan(editing.plan, group, what, hh, mm, every)
    else
        local occ = editing
        AskWhich(occ, function(v)
            local p
            if v == "one" then
                p = NS.EditPlanDay(occ.plan, occ.day, group, what, hh, mm)
            elseif v == "later" then
                p = NS.EditPlanFrom(occ.plan, occ.day, group, what, hh, mm, every)
            elseif NS.EditPlan(occ.plan, group, what, hh, mm, every, occ.day) then
                p = occ.plan
            end
            -- the date may be a plan of its own now: the form follows it
            if p then Edit({ plan = p, day = occ.day, t = NS.PlanTime(p, occ.day) }) end
            Refresh()
        end)
        return
    end
    Refresh()
end

local function Remove()
    if not editing then return end
    local occ = editing
    if (occ.plan.every or 0) == 0 then
        NS.RemovePlan(occ.plan)
        NewForm()
        Refresh()
        return
    end
    AskWhich(occ, function(v)
        if v == "one" then
            NS.SkipPlanDay(occ.plan, occ.day)
        elseif v == "later" then
            NS.EndPlan(occ.plan, occ.day)
        else
            NS.RemovePlan(occ.plan)
        end
        NewForm()
        Refresh()
    end)
end

-- Picks a day: its events are listed and the form is ready to add a new one.
-- occ: the event of that day to select instead.
local function PickDay(day, occ)
    picked = day
    if occ then Edit(occ) else NewForm() end
    Refresh()
end

local function Tip(widget, text)
    widget:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine(text)
        GameTooltip:Show()
    end)
    widget:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

local function Build(parent)
    frame = CreateFrame("Frame", nil, parent)
    frame:Hide()
    local body = frame

    -- the month and the buttons that move through it
    local prev = UI.Button(body, "<", 26, 22, function() Step(-1) end)
    prev:SetPoint("TOPLEFT", 0, 0)
    monthText = UI.Text(body, "", "GameFontNormalLarge")
    monthText:SetPoint("LEFT", prev, "RIGHT", 8, 0)
    monthText:SetWidth(220)
    monthText:SetJustifyH("CENTER")
    local nxt = UI.Button(body, ">", 26, 22, function() Step(1) end)
    nxt:SetPoint("LEFT", monthText, "RIGHT", 8, 0)
    local today = UI.Button(body, "Today", 80, 22, function()
        picked = NS.DayOf()
        ShowMonthOf(picked)
        NewForm()
        Refresh()
    end)
    today:SetPoint("LEFT", nxt, "RIGHT", 14, 0)

    for c = 1, 7 do
        local head = UI.Text(body, date("%A", NS.DayTime(3 + c)), "GameFontNormalSmall") -- day 4 was a Monday
        head:SetPoint("TOPLEFT", (c - 1) * CELL_W, -32)
        head:SetWidth(CELL_W)
        head:SetJustifyH("CENTER")
    end

    cells = {}
    for i = 1, 42 do
        local cell = CreateFrame("Button", nil, body, "BackdropTemplate")
        cell:SetSize(CELL_W - 2, CELL_H - 2)
        cell:SetPoint("TOPLEFT", ((i - 1) % 7) * CELL_W, -48 - math.floor((i - 1) / 7) * CELL_H)
        UI.Backdrop(cell, 0.06, 0.06, 0.07, 0.95)
        -- the day's raid as a picture behind it: the instance's loading screen, dimmed
        cell.art = cell:CreateTexture(nil, "BORDER")
        cell.art:SetPoint("TOPLEFT", 1, -1)
        cell.art:SetPoint("BOTTOMRIGHT", -1, 1)
        cell.art:Hide()
        cell.num = UI.Text(cell, "", "GameFontNormalSmall")
        cell.num:SetPoint("TOPLEFT", 5, -4)
        -- each event of the day is a line to click: it selects that event
        cell.lines = {}
        for k = 1, LINES do
            local line = CreateFrame("Button", nil, cell)
            line:SetSize(CELL_W - 10, 15)
            line:SetPoint("TOPLEFT", 4, -5 - k * 15)
            -- marks the selected event
            line.sel = line:CreateTexture(nil, "BACKGROUND")
            line.sel:SetAllPoints()
            line.sel:Hide()
            line.icon = line:CreateTexture(nil, "ARTWORK")
            line.icon:SetSize(13, 13)
            line.icon:SetPoint("LEFT", 0, 0)
            line.icon:Hide()
            line.text = UI.Text(line, "", "GameFontHighlightSmall")
            line.text:SetPoint("LEFT", 1, 0)
            line.text:SetWidth(CELL_W - 12)
            line.text:SetJustifyH("LEFT")
            line.text:SetWordWrap(false)
            local hover = line:CreateTexture(nil, "HIGHLIGHT")
            hover:SetAllPoints()
            hover:SetColorTexture(1, 1, 1, 0.12)
            line:RegisterForClicks("LeftButtonUp", "RightButtonUp")
            line:SetScript("OnClick", function(self)
                if self.occ then PickDay(self.occ.day, self.occ) end
            end)
            line:SetScript("OnEnter", function(self)
                local occ = self.occ
                if not occ then return end
                local g = NS.Group(occ.plan.group)
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:AddLine(NS.PlanLabel(occ.plan, true))
                GameTooltip:AddLine(date("%A %d %B, %H:%M", occ.t) .. "  " .. (g and g.name or ""), 1, 1, 1)
                GameTooltip:AddLine("Click to select event.", 0.6, 0.6, 0.6)
                GameTooltip:Show()
            end)
            line:SetScript("OnLeave", function() GameTooltip:Hide() end)
            line:Hide()
            cell.lines[k] = line
        end
        cell.more = UI.Text(cell, "", "GameFontDisableSmall")
        cell.more:SetPoint("BOTTOMRIGHT", -5, 4)
        cell:SetScript("OnClick", function(self) PickDay(self.day) end)
        cell:SetScript("OnEnter", CellTip)
        cell:SetScript("OnLeave", function() GameTooltip:Hide() end)
        cells[i] = cell
    end

    -- the picked day: its name, the button for a new event on it, its events, and the form
    dayTitle = UI.Text(body, "", "GameFontNormal")
    dayTitle:SetPoint("TOPLEFT", PANEL_X, -4)
    dayTitle:SetWidth(PANEL_W - 104)
    dayTitle:SetJustifyH("LEFT")
    dayTitle:SetWordWrap(false)
    addButton = UI.Button(body, "Add event", 96, 22, function()
        NewForm()
        Refresh()
    end)
    addButton:SetPoint("TOPRIGHT", body, "TOPLEFT", PANEL_X + PANEL_W, 0)
    Tip(addButton, "Click to start a new event on this day.")
    dayList = UI.List(body, PANEL_W, 20, 5, function(row, occ)
        -- the icon the day's square has for this event, in front of its line
        local icon, crop, _
        if NS.db.calendarArt then _, icon, _, crop = NS.PlanArt(occ.plan) end
        UI.RenderRow(row, PlanLine(occ, true), icon)
        if crop then row.icon:SetTexCoord(crop[1], crop[2], crop[3], crop[4]) else row.icon:SetTexCoord(0, 1, 0, 1) end
        row.iconOf = icon
    end, function(_, occ)
        -- as in a day's square: a click selects the event
        Edit(occ)
        Refresh()
    end)
    dayList:SetPoint("TOPLEFT", PANEL_X, -26)
    -- what the form below is for: a new event, or the selected one
    formTitle = UI.Text(body, "", "GameFontHighlight")
    formTitle:SetPoint("TOPLEFT", PANEL_X, -140)
    formTitle:SetWidth(PANEL_W)
    formTitle:SetJustifyH("LEFT")
    formTitle:SetWordWrap(false)

    local function Label(text, y)
        local fs = UI.Text(body, text, "GameFontNormalSmall")
        fs:SetPoint("TOPLEFT", PANEL_X, y - 5)
        return fs
    end
    local FIELD_X, FIELD_W = PANEL_X + 112, PANEL_W - 112

    Label("Raid group", -166)
    groupDD = UI.Dropdown(body, FIELD_W, function()
        local items = {}
        for _, g in ipairs(NS.Groups()) do items[#items + 1] = { value = g.id, label = g.name } end
        if #items == 0 then items[1] = { value = false, label = "(make a raid group first)" } end
        return items
    end, function() return form.group end, function(v) form.group = v end)
    groupDD:SetPoint("TOPLEFT", FIELD_X, -166)

    -- What: a type, then which one of that type. "Placeholder" keeps the slot
    -- for something not decided, or not in the lists yet.
    Label("Type", -196)
    kindDD = UI.Dropdown(body, FIELD_W, function() return NS.PLAN_KINDS end, function() return form.kind end, function(v)
        if v ~= form.kind then form.kind, form.inst = v, false end
        Refresh()
    end)
    kindDD:SetPoint("TOPLEFT", FIELD_X, -196)

    whichLabel = Label("Raid", -226)
    instDD = UI.Dropdown(body, FIELD_W, function()
        local items, listed = { { value = false, label = "|cffffd100Placeholder|r" } }, not form.inst
        for _, name in ipairs(NS.InstancesOf(form.kind)) do
            items[#items + 1] = { value = name, label = name }
            if name == form.inst then listed = true end
        end
        -- one planned before that the lists no longer have
        if not listed then items[#items + 1] = { value = form.inst, label = form.inst } end
        return items
    end, function() return form.inst or false end, function(v) form.inst = v or false end)
    instDD:SetPoint("TOPLEFT", FIELD_X, -226)
    -- Every line of it says its own name, so what is picked can be shown without
    -- the list. The list asks the group finder for all there is, and the window
    -- refreshes its dropdowns with every change: it is made on opening only.
    function instDD:Refresh()
        self.text:SetText(form.inst or "|cffffd100Placeholder|r")
    end
    instDD:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Placeholder")
        GameTooltip:AddLine("Keeps the slot when it isn't decided yet, or", 1, 1, 1)
        GameTooltip:AddLine("when what you want isn't in this list. Say", 1, 1, 1)
        GameTooltip:AddLine("what it is in the note.", 1, 1, 1)
        GameTooltip:Show()
    end)
    instDD:SetScript("OnLeave", function() GameTooltip:Hide() end)

    Label("Note", -256)
    noteEdit = UI.Edit(body, FIELD_W - 8, false, function() return form.note or "" end, function(v) form.note = strtrim(v) end)
    noteEdit.allowEmpty = true
    noteEdit:SetPoint("TOPLEFT", FIELD_X + 6, -257)

    Label("Starts at", -286)
    hourDD = UI.Dropdown(body, 64, function()
        local items = {}
        for h = 0, 23 do items[#items + 1] = { value = h, label = ("%02d"):format(h) } end
        return items
    end, function() return form.hh end, function(v) form.hh = v end)
    hourDD:SetPoint("TOPLEFT", FIELD_X, -286)
    local colon = UI.Text(body, ":", "GameFontHighlight")
    colon:SetPoint("LEFT", hourDD, "RIGHT", 6, 0)
    minDD = UI.Dropdown(body, 64, function()
        local items, listed = {}, false
        for m = 0, 45, 15 do
            items[#items + 1] = { value = m, label = ("%02d"):format(m) }
            if m == form.mm then listed = true end
        end
        if not listed then items[#items + 1] = { value = form.mm, label = ("%02d"):format(form.mm) } end
        return items
    end, function() return form.mm end, function(v) form.mm = v end)
    minDD:SetPoint("LEFT", colon, "RIGHT", 6, 0)
    local clock = UI.Text(body, "local time", "GameFontDisableSmall")
    clock:SetPoint("LEFT", minDD, "RIGHT", 8, 0)

    Label("Repeats", -316)
    repeatDD = UI.Dropdown(body, FIELD_W, function() return NS.REPEATS end,
        function() return form.every end, function(v) form.every = v end)
    repeatDD:SetPoint("TOPLEFT", FIELD_X, -316)

    saveButton = UI.Button(body, "Add to calendar", 140, 24, Save)
    saveButton:SetPoint("TOPLEFT", PANEL_X, -354)
    -- the "which dates" menu opens under the buttons, as wide as the panel
    menuAnchor = CreateFrame("Frame", nil, body)
    menuAnchor:SetSize(PANEL_W, 24)
    menuAnchor:SetPoint("TOPLEFT", PANEL_X, -354)
    removeButton = UI.Button(body, "Remove", 68, 24, Remove)
    removeButton:SetPoint("LEFT", saveButton, "RIGHT", 6, 0)
    -- the selected event: over to its raid group, or to its page in the loot history
    groupButton = UI.Button(body, "Open group", 120, 24, function()
        if editing then OpenGroup(editing) end
    end)
    groupButton:SetPoint("TOPLEFT", saveButton, "BOTTOMLEFT", 0, -6)
    Tip(groupButton, "Click to open this event's group on the Groups tab.")
    openButton = UI.Button(body, "Open in Loot history", 180, 24, function()
        if editing then NS.OpenPlanned(editing) end
    end)
    openButton:SetPoint("LEFT", groupButton, "RIGHT", 6, 0)
    Tip(openButton, "Click to open this event in Loot history.")

    hint = UI.Text(body, "", "GameFontDisableSmall")
    hint:SetPoint("TOPLEFT", PANEL_X, -420)
    hint:SetWidth(PANEL_W)
    hint:SetJustifyH("LEFT")
    hint:SetWordWrap(true)

    local note = UI.Text(body, "This calendar is your own: nobody else in the raid sees it, and nothing is "
        .. "sent to the game's calendar. A raid group's summary in the main window "
        .. "shows its raid that is on now, or the next one.", "GameFontDisableSmall")
    note:SetPoint("BOTTOMLEFT", PANEL_X, 2)
    note:SetWidth(PANEL_W)
    note:SetJustifyH("LEFT")
    note:SetWordWrap(true)

    -- shown by its tab: start on today the first time
    frame:SetScript("OnShow", function()
        if not picked then
            picked = NS.DayOf()
            local y, m = NS.DayDate(picked)
            shownY, shownM = y, m
            NewForm()
        end
        Refresh()
    end)
    return frame
end

Refresh = function()
    if not (frame and frame:IsVisible() and picked) then return end
    local today = NS.DayOf()
    monthText:SetText(date("%B %Y", NS.DayTime(NS.DayNum(shownY, shownM, 1))))
    local first = NS.DayNum(shownY, shownM, 1)
    local start = first - (NS.Weekday(first) - 1)
    local ar, ag, ab = NS.AccentColor()
    -- the lists are rebuilt each time: find the selected event again
    local picks = NS.DayPlans(picked)
    local again
    if editing then
        for _, occ in ipairs(picks) do
            if occ.plan == editing.plan then again = occ end
        end
    end
    editing = again
    for i, cell in ipairs(cells) do
        local day = start + i - 1
        local _, m, d = NS.DayDate(day)
        local inMonth = m == shownM
        cell.day = day
        cell.num:SetText((day == today and "|cff40ff40" or inMonth and "|cffffffff" or "|cff666666") .. d .. "|r")
        cell:SetBackdropColor(0.06, 0.06, 0.07, inMonth and 0.95 or 0.5)
        if day == picked then
            cell:SetBackdropBorderColor(ar, ag, ab, 1)
        elseif day == today then
            cell:SetBackdropBorderColor(0.25, 1, 0.25, 0.7)
        else
            cell:SetBackdropBorderColor(0.25, 0.25, 0.28, 1)
        end
        local plans = NS.DayPlans(day)
        local shown = (#plans > LINES) and LINES - 1 or #plans
        local art = NS.db.calendarArt
        local behind, wide -- the picture behind the day: the first of its raids that has one
        for k, line in ipairs(cell.lines) do
            line.occ = (k <= shown) and plans[k] or nil
            line.text:SetText(line.occ and PlanLine(line.occ) or "")
            local icon, crop
            if line.occ and art then
                local bg, own, isWide, part = NS.PlanArt(line.occ.plan)
                icon, crop = own, part
                if bg and not behind then behind, wide = bg, isWide end
            end
            -- iconOf, artOf: what the texture is showing, so it is only set when it changes
            if icon and line.iconOf ~= icon then
                line.icon:SetTexture(icon)
                line.iconOf = icon
            end
            -- an icon cut out of a picture shows the middle of it
            if icon and crop then
                line.icon:SetTexCoord(crop[1], crop[2], crop[3], crop[4])
            elseif icon then
                line.icon:SetTexCoord(0, 1, 0, 1)
            end
            local selected = line.occ ~= nil and editing ~= nil and day == picked and line.occ.plan == editing.plan
            if selected then line.sel:SetColorTexture(ar, ag, ab, 0.3) end
            line.sel:SetShown(selected)
            line.icon:SetShown(icon ~= nil)
            line.text:SetPoint("LEFT", icon and 16 or 1, 0)
            line.text:SetWidth(CELL_W - 12 - (icon and 15 or 0))
            line:SetAlpha(inMonth and 1 or 0.5)
            line:SetShown(line.occ ~= nil)
        end
        if behind then
            if cell.artOf ~= behind then
                cell.art:SetTexture(behind)
                cell.artOf = behind
            end
            -- a wide picture keeps its middle: the cell is narrower than it
            if wide then cell.art:SetTexCoord(0.11, 0.89, 0, 1) else cell.art:SetTexCoord(0, 1, 0, 1) end
            cell.art:SetAlpha(inMonth and 0.45 or 0.2)
        end
        cell.art:SetShown(behind ~= nil)
        cell.more:SetText(#plans > shown and ("+" .. (#plans - shown) .. " more") or "")
        cell.count = #plans
    end

    dayTitle:SetText(NS.DayText(picked, "%A %d %B %Y"))
    dayList.selected = editing
    dayList:SetData(picks)

    if not (form.group and NS.Group(form.group)) then form.group = FirstGroup() end
    formTitle:SetText(editing and ("Selected: " .. PlanLine(editing)) or "New event")
    saveButton:SetText(editing and "Save changes" or "Add to calendar")
    removeButton:SetShown(editing ~= nil)
    groupButton:SetShown(editing ~= nil)
    openButton:SetShown(editing ~= nil)
    if editing and (editing.plan.every or 0) > 0 then
        hint:SetText("This event repeats. Save changes asks which dates the change is for: only "
            .. NS.DayText(editing.day, "%d %b") .. ", that date and the later ones, or every date. Remove asks the same.")
    elseif editing then
        hint:SetText("Change the details above, then Save changes. Add event starts a new one on this day.")
    else
        hint:SetText("Adds it on " .. NS.DayText(picked, "%A %d %B") .. ". Pick Placeholder to keep the slot when it isn't "
            .. "decided or isn't in the list. Click an event to select it.")
    end
    groupDD:Refresh()
    kindDD:Refresh()
    whichLabel:SetText(form.kind == "pvp" and "Battleground" or NS.PlanKindLabel(form.kind) or "")
    whichLabel:SetShown(form.kind ~= "other")
    instDD:SetShown(form.kind ~= "other")
    instDD:Refresh()
    noteEdit:Refresh()
    hourDD:Refresh()
    minDD:Refresh()
    repeatDD:Refresh()
end

-- The page itself, for the main window's tab.
function NS.CalendarPage(parent)
    return frame or Build(parent)
end

-- Opens the main window on the calendar. groupId: the raid group to plan for.
-- day: the day to open on (the one picked before, else today).
function NS.ShowCalendar(groupId, day)
    if not NS.db then return end
    picked = day or picked or NS.DayOf()
    ShowMonthOf(picked)
    NewForm(groupId)
    NS.ShowHistory("calendar")
    Refresh()
end

function NS.ToggleCalendar(groupId)
    if NS.TabShown("calendar") then NS.ToggleHistory() else NS.ShowCalendar(groupId) end
end

-- For the tests.
function NS.CalendarState()
    return frame, cells, dayList, form, {
        group = groupDD, kind = kindDD, inst = instDD, which = whichLabel, note = noteEdit, hour = hourDD, min = minDD, every = repeatDD,
        save = saveButton, add = addButton, remove = removeButton, open = openButton, members = groupButton, head = formTitle,
        month = monthText, title = dayTitle,
    }, editing
end

NS.OnChange(function()
    if frame and frame:IsVisible() then Refresh() end
end)
