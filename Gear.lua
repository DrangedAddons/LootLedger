---------------------------------------------------------
--  LootLedger - what players have on: scan button, marks, gear window
--  Author: Dranged
---------------------------------------------------------
-- Rolls.lua inspects players and keeps what they wear (db.gear). This file
-- puts that on screen outside the rolls:
--   the Scan gear button of the Groups and Loot tabs, which starts an inspect
--     of everyone in the party or raid by hand;
--   a small square by a player's name, green when they were inspected today
--     and amber when it was before today;
--   the gear window: a player's gear slot by slot, laid out like the
--     character window, at the main window's left. A click on a player in the
--     loot grid opens it, and so does Inspect in the Groups tab's right-click
--     menu. It says when the gear was read and has a Refresh button.
-- Unverified in the game: all of it, the 3D model most of all.
local ADDON, NS = ...
local UI = NS.UI

local buttons = {}
local marks = {} -- every square by a name there is, on screen or not
local win

---------------------------------------------------------
--  SECTION: When a player was inspected
---------------------------------------------------------
-- short: for the end of a menu line ("read today, 20:14").
function NS.ScanText(name, short)
    if not name or name == NS.Me() then return nil end
    local t, today = NS.GearSeen(name)
    local text
    if not t then
        text = "not read yet"
    elseif today then
        text = "read today, " .. date("%H:%M", t)
    else
        text = "read " .. date("%d %b", t)
    end
    return short and text or ("Gear " .. text)
end

local TODAY, BEFORE = { 0.25, 1, 0.25 }, { 1, 0.66, 0.1 }

-- The square by a name. Hidden until SetScanMark says otherwise.
function NS.ScanMark(parent)
    local t = parent:CreateTexture(nil, "OVERLAY")
    t:SetSize(8, 8)
    t:Hide()
    marks[#marks + 1] = t
    return t
end

-- name: nil for a line that isn't a player's.
function NS.SetScanMark(t, name)
    t.who = name
    local at, today
    if name and name ~= NS.Me() then at, today = NS.GearSeen(name) end
    t.state = at and (today and "today" or "before") or nil
    t:SetShown(at ~= nil)
    if not at then return end
    local c = today and TODAY or BEFORE
    t:SetColorTexture(c[1], c[2], c[3], 1)
end

---------------------------------------------------------
--  SECTION: The Scan gear button
---------------------------------------------------------
function NS.ScanButton(parent, width)
    local b = UI.Button(parent, "Scan gear", width or 100, 24, function()
        if NS.GearScanLeft() then NS.GearScanStop() else NS.GearScanStart() end
    end)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Scan gear")
        GameTooltip:AddLine(NS.GearScanLeft() and "Click to stop." or "Click to inspect everyone in your group.", 1, 1, 1)
        GameTooltip:AddLine("Green square: read today. Amber: read before today.", 0.6, 0.6, 0.6)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    function b:Refresh()
        local left = NS.GearScanLeft()
        self:SetText(left and ("Stop (" .. left .. ")") or "Scan gear")
    end
    buttons[#buttons + 1] = b
    b:Refresh()
    return b
end

-- For the tests.
function NS.ScanButtons() return buttons end

---------------------------------------------------------
--  SECTION: The gear window
---------------------------------------------------------
-- The slots as the character window has them, without the shirt and the
-- tabard: a column down each side, the weapons under them.
local LEFT = { { 1, "Head" }, { 2, "Neck" }, { 3, "Shoulders" }, { 15, "Back" }, { 5, "Chest" }, { 9, "Wrist" }, { 10, "Hands" } }
local RIGHT = { { 6, "Waist" }, { 7, "Legs" }, { 8, "Feet" }, { 11, "Ring" }, { 12, "Ring" }, { 13, "Trinket" }, { 14, "Trinket" } }
local BOTTOM = { { 16, "Main hand" }, { 17, "Off hand" }, { 18, "Ranged" } }
local WIN_W, ICON, STEP, TOP = 460, 34, 40, 34
local BODY_W = WIN_W - 36
local QUESTION = "Interface\\Icons\\INV_Misc_QuestionMark"

local function HexRGB(hex)
    return tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255
end

-- side: "left" has the icon at the left and the name after it; "right" is the
-- mirror of that.
local function Slot(parent, def, side, width)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(width, ICON)
    b.slot, b.label = def[1], def[2]
    b.edge = b:CreateTexture(nil, "BACKGROUND")
    b.edge:SetSize(ICON, ICON)
    b.edge:SetPoint(side == "right" and "RIGHT" or "LEFT", 0, 0)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetPoint("TOPLEFT", b.edge, "TOPLEFT", 1, -1)
    b.icon:SetPoint("BOTTOMRIGHT", b.edge, "BOTTOMRIGHT", -1, 1)
    b.text = UI.Text(b, "", "GameFontHighlightSmall")
    b.text:SetWidth(width - ICON - 6)
    b.text:SetWordWrap(true)
    if side == "right" then
        b.text:SetPoint("RIGHT", b.edge, "LEFT", -6, 0)
        b.text:SetJustifyH("RIGHT")
    else
        b.text:SetPoint("LEFT", b.edge, "RIGHT", 6, 0)
        b.text:SetJustifyH("LEFT")
    end
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if self.link then
            if not pcall(GameTooltip.SetHyperlink, GameTooltip, self.link) then GameTooltip:AddLine(self.link) end
        else
            GameTooltip:AddLine(self.label)
            GameTooltip:AddLine(self.known and "Nothing on." or "Not read yet.", 0.6, 0.6, 0.6)
        end
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:SetScript("OnClick", function(self)
        if self.link and IsShiftKeyDown and IsShiftKeyDown() then
            NS.InsertLink({ item = NS.ItemID(self.link), link = self.link })
        end
    end)
    return b
end

-- link: what is in the slot, or nil. known: the player's gear has been read.
local function SetSlot(b, link, known)
    b.link, b.known = link, known
    if not link then
        b.icon:SetColorTexture(0.1, 0.1, 0.11, 1)
        b.edge:SetColorTexture(0.25, 0.25, 0.28, 1)
        b.text:SetText("|cff666666" .. b.label .. "|r")
        return
    end
    local id = NS.ItemID(link)
    local hex = NS.QUALITY_HEX[NS.Quality(link)] or "ffffff"
    b.icon:SetTexture(NS.ItemIcon(id) or QUESTION)
    b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    b.edge:SetColorTexture(HexRGB(hex))
    b.text:SetText("|cff" .. hex .. NS.ItemName({ item = id, link = link }) .. "|r")
end

-- The player's 3D model behind the names, when the game can draw it: they
-- have to be in the group and in sight.
local function SetModel(name)
    local m = win.model
    local unit = NS.GearUnit(name)
    local shown = false
    if unit and type(m.SetUnit) == "function" then
        local okV, visible = pcall(UnitIsVisible, unit)
        if okV and NS.Plain(visible) then shown = pcall(m.SetUnit, m, unit) end
    end
    m:SetShown(shown)
end

local function Render()
    local name = win.who
    local scan, line
    if name == NS.Me() then
        scan, line = NS.GearOwn(), "Your own gear, as it is now."
    else
        scan = NS.GearScan(name)
        local text = NS.ScanText(name, true)
        line = text:sub(1, 1):upper() .. text:sub(2) .. "."
        local state = NS.GearLookState(name)
        if state == "wait" then
            line = line .. "  |cffffd100Inspecting...|r"
        elseif state == "missed" then
            line = line .. "  |cffff8040Not reached: they have to be close by.|r"
        end
    end
    win.nsTitle:SetText("|c" .. NS.ClassColor(win.cls or NS.ClassOf(name) or nil) .. name .. "|r")
    win.when:SetText(line)
    for _, b in ipairs(win.slots) do SetSlot(b, scan and scan[b.slot] or nil, scan ~= nil) end
end

local function Build()
    win = UI.Window({ name = "LootLedgerGear", title = "Gear", width = WIN_W,
        height = 44 + TOP + #LEFT * STEP + 10 + #BOTTOM * STEP + 12 })
    local body = win.body
    win.when = UI.Text(body, "", "GameFontHighlightSmall")
    win.when:SetPoint("TOPLEFT", 0, -5)
    win.when:SetWidth(BODY_W - 90)
    win.when:SetJustifyH("LEFT")
    win.when:SetWordWrap(false)
    win.refresh = UI.Button(body, "Refresh", 80, 22, function()
        if not win.who then return end
        if win.who == NS.Me() then
            Render()
        else
            NS.GearLook(win.who)
        end
        SetModel(win.who)
    end)
    win.refresh:SetPoint("TOPRIGHT", 0, 0)
    win.refresh:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Refresh")
        GameTooltip:AddLine("Click to inspect again.", 1, 1, 1)
        GameTooltip:Show()
    end)
    win.refresh:SetScript("OnLeave", function() GameTooltip:Hide() end)

    win.model = CreateFrame("PlayerModel", nil, body)
    win.model:SetSize(200, #LEFT * STEP)
    win.model:SetPoint("TOP", 0, -TOP)
    win.model:Hide()
    -- the slots are drawn over the model
    local holder = CreateFrame("Frame", nil, body)
    holder:SetAllPoints(body)
    holder:SetFrameLevel((win.model:GetFrameLevel() or 1) + 2)

    win.slots = {}
    local colW = math.floor(BODY_W / 2) - 4
    for i, def in ipairs(LEFT) do
        local b = Slot(holder, def, "left", colW)
        b:SetPoint("TOPLEFT", 0, -TOP - (i - 1) * STEP)
        win.slots[#win.slots + 1] = b
    end
    for i, def in ipairs(RIGHT) do
        local b = Slot(holder, def, "right", colW)
        b:SetPoint("TOPRIGHT", 0, -TOP - (i - 1) * STEP)
        win.slots[#win.slots + 1] = b
    end
    local line = holder:CreateTexture(nil, "ARTWORK")
    line:SetHeight(1)
    line:SetPoint("TOPLEFT", 0, -TOP - #LEFT * STEP - 2)
    line:SetPoint("TOPRIGHT", 0, -TOP - #LEFT * STEP - 2)
    line:SetColorTexture(0.25, 0.25, 0.28, 1)
    for i, def in ipairs(BOTTOM) do
        local b = Slot(holder, def, "left", BODY_W)
        b:SetPoint("TOPLEFT", 0, -TOP - #LEFT * STEP - 10 - (i - 1) * STEP)
        win.slots[#win.slots + 1] = b
    end
end

-- Opens the gear window on a player, at the main window's left.
-- cls: their class, for the name's colour, when the caller knows it.
-- toggle: asked for the player it is showing, it closes instead.
function NS.ShowGear(name, cls, toggle)
    if not (name and NS.db) then return end
    if toggle and win and win:IsShown() and win.who == name then
        win:Hide()
        return
    end
    if not win then Build() end
    win.who, win.cls = name, cls or nil
    local main = rawget(_G, "LootLedgerFrame")
    win:ClearAllPoints()
    if main and main:IsShown() then
        win:SetPoint("TOPRIGHT", main, "TOPLEFT", -4, 0)
    else
        win:SetPoint("CENTER")
    end
    win:Show()
    SetModel(name)
    Render()
    -- in the group and not inspected today: now is the time
    if name ~= NS.Me() and NS.GearUnit(name) and not select(2, NS.GearSeen(name)) then NS.GearLook(name) end
end

function NS.GearWindow() return win end

-- Rolls.lua calls this whenever an inspect ends or a scan starts or stops.
function NS.GearUIRefresh()
    for _, b in ipairs(buttons) do b:Refresh() end
    if win and win:IsShown() and win.who then Render() end
    -- the squares by the names, wherever they are on screen
    for _, t in ipairs(marks) do NS.SetScanMark(t, t.who) end
end
