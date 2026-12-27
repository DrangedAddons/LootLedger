---------------------------------------------------------
--  LootLedger - settings tab, launcher, Options page
--  Author: Dranged
---------------------------------------------------------
local ADDON, NS = ...
local UI = NS.UI
local ICON = "Interface\\Icons\\INV_Misc_Book_09"
NS.ICON = ICON

-- The settings are a tab of the main window (History.lua): this builds its
-- page. The settings down the left, what to know about spreadsheets and about
-- boss or trash on the right.
local frame
local ABOUT_X = 500

local function Build(parent)
    local db = NS.db
    frame = CreateFrame("Frame", nil, parent)
    local body = frame

    local y = -4
    local function Row(widget, step)
        widget:SetPoint("TOPLEFT", 0, y)
        y = y - (step or 28)
        return widget
    end

    Row(UI.Check(body, "Record 5-player dungeons as well as raids", function() return db.dungeons end,
        function(v)
            db.dungeons = v
            NS.CheckInstance()
        end))
    Row(UI.Check(body, "Print a chat line for each drop written down", function() return db.chat end,
        function(v) db.chat = v end))
    Row(UI.Check(body, "Sync loot decisions with the group's other LootLedgers", function() return db.sync ~= false end,
        function(v) db.sync = v end))
    if NS.HasGargul() then
        Row(UI.Check(body, "Keep Gargul's disenchanter and this one the same", function() return db.gargulDE end,
            function(v) db.gargulDE = v end))
    end
    Row(UI.Check(body, "Show boss portraits above the grid's columns", function() return db.portraits end,
        function(v)
            db.portraits = v
            NS.Changed()
        end))
    Row(UI.Check(body, "Show raid and dungeon art on the calendar", function() return db.calendarArt end,
        function(v)
            db.calendarArt = v
            NS.Changed()
        end), 32)
    Row(UI.Check(body, "Fold the sessions list into days, months and years", function() return db.groupDays ~= false end,
        function(v)
            db.groupDays = v
            NS.Changed()
        end), 32)
    Row(UI.Text(body, "How a loot icon shows the way it was won (its bottom right corner)", "GameFontNormalSmall"), 16)
    Row(UI.Dropdown(body, 240, function()
        return {
            { value = "icon", label = "Icons: dice, coin, bag" },
            { value = "color", label = "Colours: a small square" },
        }
    end, function() return db.howMark == "color" and "color" or "icon" end, function(v)
        db.howMark = v
        NS.Changed()
    end), 34)
    Row(UI.Check(body, "Use loot databases to tell which boss a drop is from", function() return db.lootDB end,
        function(v) db.lootDB = v end), 22)
    local sources = Row(UI.Text(body, "", "GameFontDisableSmall"), 30)
    sources:SetWidth(400)
    sources:SetWordWrap(true)
    sources:SetText("Asked in this order: Dungeon Journal, Questie, ItemTree (" .. NS.LootSourcesText() .. "). "
        .. "Only for drops your character didn't see on the corpse.")
    y = y - 8

    Row(UI.Text(body, "Ignored items (pick one to show it again)", "GameFontNormalSmall"), 16)
    Row(UI.Dropdown(body, 240, function()
        local items = {}
        for id, name in pairs(NS.Ignored()) do items[#items + 1] = { value = id, label = tostring(name) } end
        table.sort(items, function(a, b) return a.label < b.label end)
        table.insert(items, 1, { value = 0, label = (#items == 0) and "(none: right-click a drop to ignore it)"
            or ("(" .. #items .. " ignored)") })
        return items
    end, function() return 0 end, function(v)
        if v ~= 0 then NS.SetIgnored(v, false) end
    end), 36)

    if NS.HasEllesmere() then
        Row(UI.Text(body, "Window look", "GameFontNormalSmall"), 16)
        Row(UI.Dropdown(body, 240, function()
            local items = {}
            for _, o in ipairs(NS.LookOptions()) do items[#items + 1] = { value = o.value, label = o.text } end
            return items
        end, function() return db.theme end, function(v) NS.SetLook(v) end), 34)
    end

    Row(UI.Check(body, "Show minimap button", function() return not db.minimap.hide end,
        function(v) UI.SetLauncherShown(db.minimap, v) end), 36)

    local heading = UI.Text(body, "Good to know", "GameFontNormal")
    heading:SetPoint("TOPLEFT", ABOUT_X, -4)
    local about = UI.Text(body, "Spreadsheets: the game writes addon data to disk only on /reload or when you log "
        .. "out. After that, run |cffffd100Make spreadsheets.bat|r in Interface\\AddOns\\LootLedger\\tools. It "
        .. "writes one formatted .xlsx per raid group and night into Documents\\LootLedger.\n\n"
        .. "Boss or trash is read from the corpse when this character opens it. A drop it never saw on a corpse "
        .. "is placed by the loot databases, and failing that by timing, marked with a |cffff8040?|r.",
        "GameFontDisableSmall")
    about:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -8)
    about:SetWidth(440)
    about:SetWordWrap(true)
    about:SetJustifyH("LEFT")

    -- What a /roll means, for the rolls held as loot master (Rolls.lua): a line
    -- for each roll type, first priority at the top: its /roll number, its
    -- name and its colour.
    local rollHead = UI.Text(body, "What a /roll means", "GameFontNormal")
    rollHead:SetPoint("TOPLEFT", about, "BOTTOMLEFT", 0, -24)
    local rollNote = UI.Text(body, "For the rolls you hold as loot master. Each line is a number players roll with and what it "
        .. "stands for. Priority is the order of the lines: any roll of a type higher up beats every roll of a type "
        .. "below it. A /roll with a number that isn't listed here isn't counted. The colour marks the loot won on it. "
        .. "Untick Main spec for a roll that is for off spec loot: the group summary can leave that out of a player's count.",
        "GameFontDisableSmall")
    rollNote:SetPoint("TOPLEFT", rollHead, "BOTTOMLEFT", 0, -8)
    rollNote:SetWidth(460)
    rollNote:SetWordWrap(true)
    rollNote:SetJustifyH("LEFT")

    local X_GRIP, X_SLASH, X_NUM, X_IS, X_LABEL, X_COLOR, X_MAIN, X_REMOVE = 22, 66, 106, 160, 182, 344, 392, 456
    local function ColHead(text, x)
        local fs = UI.Text(body, text, "GameFontNormalSmall")
        fs:SetPoint("TOPLEFT", rollNote, "BOTTOMLEFT", x, -10)
        return fs
    end
    ColHead("Priority", 0)
    ColHead("/roll", X_NUM - 4)
    ColHead("Roll type", X_LABEL - 4)
    ColHead("Colour", X_COLOR - 8)
    ColHead("Main spec", X_MAIN - 4)

    local NO_COLOR = { r = 1, g = 1, b = 1 }
    local rollRows, addType, resetType = {}, nil, nil
    -- A line is dragged by its handle to its place in the priority. drag.at:
    -- the line in hand, nil when there is none.
    local ROW_STEP = 26
    local drag = CreateFrame("Frame", nil, body)
    local function RefreshTypes()
        local types = NS.RollTypeRows()
        local last
        for i, row in ipairs(rollRows) do
            local t = types[i]
            row:SetShown(t ~= nil)
            if t then
                row.pri:SetText(tostring(i))
                row.num:Refresh()
                row.label:Refresh()
                row.swatch:Refresh()
                row.main:Refresh()
                local ar, ag, ab = NS.AccentColor()
                row.sel:SetColorTexture(ar, ag, ab, 0.25)
                row.sel:SetShown(drag.at == i)
                -- one line alone has nowhere to go
                row.grip.on = #types > 1
                row.grip:SetAlpha(row.grip.on and 1 or 0.3)
                row.remove:SetEnabled(#types > 1)
                row.remove:SetAlpha(#types > 1 and 1 or 0.4)
                last = row
            end
        end
        addType:ClearAllPoints()
        addType:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, -10)
        addType:SetEnabled(#types < NS.ROLL_TYPE_MAX)
        addType:SetAlpha(#types < NS.ROLL_TYPE_MAX and 1 or 0.4)
    end
    -- what a change answered: said in chat when it couldn't be made
    local function Try(ok, why)
        if not ok and why then NS.Print(why) end
        RefreshTypes()
    end
    function drag:Start(i)
        if not NS.RollTypeRows()[i] then return end
        -- a number or a name being typed is saved to its own line first
        for _, row in ipairs(rollRows) do
            row.num:ClearFocus()
            row.label:ClearFocus()
        end
        self.at = i
        GameTooltip:Hide()
        RefreshTypes()
    end
    -- the line in hand goes to the place the cursor is over
    function drag:Over(place)
        if not self.at then return end
        place = math.max(1, math.min(#NS.RollTypeRows(), math.floor(tonumber(place) or 0)))
        if NS.MoveRollTypeTo(self.at, place) then
            self.at = place
            RefreshTypes()
        end
    end
    function drag:End()
        if not self.at then return end
        self.at = nil
        RefreshTypes()
    end
    drag:SetScript("OnUpdate", function(self)
        if not self.at then return end
        if IsMouseButtonDown and not IsMouseButtonDown("LeftButton") then return self:End() end
        local _, y = GetCursorPosition()
        local top = rollRows[1]:GetTop()
        if not (y and top) then return end
        y = y / (rollRows[1]:GetEffectiveScale() or 1)
        self:Over(math.floor((top - y) / ROW_STEP) + 1)
    end)
    drag:SetScript("OnHide", function(self) self.at = nil end)
    -- A line's handle: three short lines, as in the Groups tab's list of groups.
    local function Grip(row, i)
        local grip = CreateFrame("Button", nil, row)
        grip:SetSize(24, 22)
        grip.lines = {}
        for k = 1, 3 do
            local t = grip:CreateTexture(nil, "ARTWORK")
            t:SetSize(10, 1)
            t:SetPoint("CENTER", 0, (2 - k) * 4)
            grip.lines[k] = t
        end
        function grip:Tint(v)
            for _, t in ipairs(self.lines) do t:SetColorTexture(v, v, v, 1) end
        end
        grip:Tint(0.55)
        grip:SetScript("OnEnter", function(self)
            self:Tint(1)
            if drag.at then return end
            GameTooltip:SetOwner(self, "ANCHOR_LEFT")
            GameTooltip:AddLine("Drag to reorder.", 1, 1, 1)
            GameTooltip:Show()
        end)
        grip:SetScript("OnLeave", function(self)
            self:Tint(0.55)
            GameTooltip:Hide()
        end)
        grip:SetScript("OnMouseDown", function(self)
            if self.on then drag:Start(i) end
        end)
        grip:SetScript("OnMouseUp", function() drag:End() end)
        return grip
    end
    for i = 1, NS.ROLL_TYPE_MAX do
        local row = CreateFrame("Frame", nil, body)
        row:SetSize(540, 24)
        row:SetPoint("TOPLEFT", rollNote, "BOTTOMLEFT", 0, -28 - (i - 1) * ROW_STEP)
        -- the line in hand is lit
        row.sel = row:CreateTexture(nil, "BACKGROUND")
        row.sel:SetAllPoints()
        row.sel:Hide()
        row.pri = UI.Text(row, "", "GameFontHighlight")
        row.pri:SetPoint("LEFT", 4, 0)
        row.grip = Grip(row, i)
        row.grip:SetPoint("LEFT", X_GRIP, 0)
        local slash = UI.Text(row, "/roll", "GameFontHighlight")
        slash:SetPoint("LEFT", X_SLASH, 0)
        row.num = UI.Edit(row, 44, true, function()
            local t = NS.RollTypeRows()[i]
            return t and t.max or ""
        end, function(v) Try(NS.SetRollType(i, v, nil)) end)
        row.num:SetMaxLetters(4)
        row.num:SetPoint("LEFT", X_NUM, 0)
        local is = UI.Text(row, "is", "GameFontDisableSmall")
        is:SetPoint("LEFT", X_IS, 0)
        row.label = UI.Edit(row, 148, false, function()
            local t = NS.RollTypeRows()[i]
            return t and t.label or ""
        end, function(v) Try(NS.SetRollType(i, nil, v)) end)
        row.label:SetMaxLetters(18)
        row.label:SetPoint("LEFT", X_LABEL, 0)
        row.swatch = UI.Swatch(row, function()
            local t = NS.RollTypeRows()[i]
            -- the colour picker gives an opacity too: a roll type's colour has none
            if t then t.color.a = nil end
            return t and t.color or NO_COLOR
        end, function() NS.Changed() end)
        row.swatch:SetPoint("LEFT", X_COLOR, 0)
        -- ticked: loot won on it is main spec loot; unticked: off spec
        row.main = UI.Check(row, "", function()
            local t = NS.RollTypeRows()[i]
            return t and not t.off
        end, function(on) Try(NS.SetRollTypeOff(i, not on)) end)
        row.main:SetPoint("LEFT", X_MAIN + 14, 0)
        row.main:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:AddLine("Unticked: loot won on this roll is off spec loot.", 1, 1, 1)
            GameTooltip:Show()
        end)
        row.main:SetScript("OnLeave", function() GameTooltip:Hide() end)
        row.remove = UI.Button(row, "Remove", 70, 20, function() Try(NS.RemoveRollType(i)) end)
        row.remove:SetPoint("LEFT", X_REMOVE, 0)
        rollRows[i] = row
    end
    addType = UI.Button(body, "Add Roll Type", 120, 22, function() Try(NS.AddRollType()) end)
    resetType = UI.Button(body, "Reset to default", 130, 22, function()
        NS.ResetRollTypes()
        RefreshTypes()
    end)
    resetType:SetPoint("LEFT", addType, "RIGHT", 8, 0)
    resetType:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Main spec on /roll 100 and Off spec on /roll 99, as it began.", 1, 1, 1)
        GameTooltip:Show()
    end)
    resetType:SetScript("OnLeave", function() GameTooltip:Hide() end)
    -- Testing: everything made up, in one place.
    local TEST_X = 1000
    local testHead = UI.Text(body, "Testing", "GameFontNormal")
    testHead:SetPoint("TOPLEFT", TEST_X, -4)
    local testNote = UI.Text(body, "Made-up data to try things alone. None of it is sent to anyone, traded or counted as real loot.",
        "GameFontDisableSmall")
    testNote:SetPoint("TOPLEFT", testHead, "BOTTOMLEFT", 0, -8)
    testNote:SetWidth(300)
    testNote:SetWordWrap(true)
    testNote:SetJustifyH("LEFT")
    local tests, testCount = {}, 0
    local function TestButton(key, text, tip, onClick)
        local b = UI.Button(body, text, 220, 22, onClick)
        b:SetPoint("TOPLEFT", testNote, "BOTTOMLEFT", 0, -12 - testCount * 28)
        b:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine(text)
            GameTooltip:AddLine(tip, 1, 1, 1)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        testCount = testCount + 1
        tests[key] = b
    end
    TestButton("sample", "Add a sample run", "Click to add a made-up session.", function()
        NS.AddSample()
        NS.ShowHistory("loot")
    end)
    TestButton("sampleClear", "Remove sample runs", "Click to remove the made-up sessions.", function()
        NS.Print(NS.ClearSamples() .. " sample run(s) removed.")
    end)
    TestButton("items", "Add test items", "Click to put made-up items on the Loot master list.", function()
        NS.ShowHistory("master")
        NS.RollTest()
    end)
    TestButton("simulate", "Simulate a roll", "Click to roll a test item with made-up players.", function()
        NS.ShowHistory("master")
        NS.RollSimulate()
    end)
    TestButton("groupRoll", "Test roll with group", "Click to roll a test item with your group.", function()
        NS.ShowHistory("master")
        NS.RollGroupTest()
    end)
    TestButton("itemsClear", "Remove test items", "Click to take the made-up items off the list.", function() NS.RollTestClear() end)
    TestButton("setup", "Show master loot setup", "Click to open the master looter's setup window.", function() NS.ShowMasterSetup() end)
    local simulate = tests.simulate
    frame.tests = tests
    frame.rollRows, frame.addType, frame.resetType, frame.simulate = rollRows, addType, resetType, simulate
    frame.typeDrag = drag

    -- shown again: the lists (ignored items) may have changed meanwhile
    frame:SetScript("OnShow", function()
        UI.RefreshAll()
        RefreshTypes()
    end)
    RefreshTypes()
    return frame
end

-- The page itself, for the main window's tab.
function NS.ConfigPage(parent)
    return frame or Build(parent)
end

-- Opens the main window on the Settings tab.
function NS.ShowConfig()
    if not NS.db then return end
    NS.ShowHistory("settings")
end

function LootLedger_OnCompartmentClick()
    NS.ToggleHistory()
end

UI.RegisterSettingsPage(ICON, "/ll config", NS.ShowConfig)

local loader = CreateFrame("Frame")
loader:RegisterEvent("PLAYER_LOGIN")
loader:SetScript("OnEvent", function()
    if not NS.db then return end
    UI.Launcher({
        icon = ICON,
        db = NS.db.minimap,
        onLeft = NS.ToggleHistory,
        onRight = NS.ShowConfig,
        lines = { "Who got which drop, by boss and trash, per raid group" },
    })
end)
