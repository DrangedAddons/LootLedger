---------------------------------------------------------
--  LootLedger - players by bosses grid
--  Author: Dranged
---------------------------------------------------------
-- One row per player of the session (everyone who was in the group, plus anyone
-- who received something), one column per boss, then Trash. What was sent to
-- be disenchanted is nobody's loot: it has a line of its own, "Disenchanted",
-- under the players, and is not in the disenchanter's row. The bosses are the
-- instance's, in the instance's order, the ones not killed dimmed (Order.lua).
-- A boss's column is headed by its portrait (Portrait.lua), or by its name
-- when there is no portrait to show; the tooltip has the name either way.
--
-- Columns are as narrow as what is in them: a boss nobody got two things from
-- is one icon wide, and only a column where somebody got more is wider, up to
-- four icons to a line. A cell's icons are centred under the boss; past four
-- they wrap and the row grows to fit. A cell is never squeezed to fewer than
-- four to a line to save width.
-- When the columns don't all fit, named columns go as narrow as portrait
-- ones. What still doesn't fit is scrolled to: a scroll bar appears along the
-- bottom of the grid, under the bosses. The mouse wheel scrolls the players;
-- Shift + wheel scrolls the bosses, and so does the plain wheel when every
-- player is on screen already.
--
-- A session whose bosses are in more than one part of the instance (Lower and
-- Upper Blackrock Spire, by Dungeon Journal's listing) gets a bracket with the
-- part's short name over each part's columns. So does a session combined from
-- several instances: a bracket over each one's columns, its trash included.
-- It is still one session: Kept counts all of it.
local ADDON, NS = ...
local UI = NS.UI

local ROW_H, HEAD_H, NAME_W, KEPT_W, ICON = 24, 32, 170, 40, 20
local FACE = HEAD_H - 4  -- a boss's portrait in its column's heading
local PER_LINE = 4       -- the most icons on one line of a cell
local LINE_H = ICON + 1  -- what each further line adds to a row
local MIN_W = 36         -- the narrowest column: a portrait, or one icon
local NAME_COL = 64      -- a column headed by a name, while there is room for that
local WING_H = 14        -- the line of brackets above the headings, when the session has parts
local HBAR_H = 8         -- the bosses' scroll bar along the bottom, when they don't all fit
local HBAR_MIN = 24      -- its thumb is never shorter than this

-- An icon's border is the item's quality colour, as everywhere in the game:
-- two pixels for uncommon and better, a thin dark one below that. How the
-- player got the drop is a badge in the icon's corner, the game's own roll
-- buttons: dice for need, coin for greed, the disenchant button, the master
-- looter's bag; nothing for a drop that was simply looted. A drop won on one
-- of the loot master's roll types (Rolls.lua) has a dice in that type's colour.
-- The legend above the grid names them.
-- Drops in one cell that are the same item, got the same way, are one icon
-- with how many in its top left corner (StackKey).
-- The badge can be a square of colour in the same corner instead, for when the
-- little pictures are hard to make out over an item's icon (db.howMark, in the
-- settings): NS.HOW_RGB, with a black edge so it stands off the icon and off a
-- border of the same colour.
local PLAIN_RGB = { 0.3, 0.3, 0.32 }
local BADGE = 11
local DICE = "Interface\\Buttons\\UI-GroupLoot-Dice-Up"
local HOW_ICON = {
    need = DICE,
    greed = "Interface\\Buttons\\UI-GroupLoot-Coin-Up",
    dis = "Interface\\Buttons\\UI-GroupLoot-DE-Up",
    ml = "Interface\\GroupFrame\\UI-Group-MasterLooter",
    gargul = "Interface\\GroupFrame\\UI-Group-MasterLooter",
    roll = DICE, -- a roll of a kind the game didn't say: the dice in grey
}
NS.HOW_ICON = HOW_ICON
local HOW_RGB = {
    need = { 0.25, 1, 0.25 },   -- green
    greed = { 1, 0.85, 0.1 },   -- yellow
    ml = { 0.2, 0.9, 1 },       -- cyan: handed out by the master looter
    gargul = { 0.2, 0.9, 1 },   -- the same, through Gargul
    dis = { 1, 0.45, 0.85 },    -- pink
    roll = { 0.9, 0.9, 0.9 },   -- white: won a roll of a kind the game didn't say
}
NS.HOW_RGB = HOW_RGB
local DOT = 9 -- the square with its black edge; the colour is 2 less
local function HowMode() return NS.db.howMark == "color" and "color" or "icon" end

-- The players' order, top to bottom (db.gridSort). Each is that, then the name.
-- A raid group's summary is in the same order (Summary.lua).
NS.GRID_SORTS = {
    { value = "role", label = "Role" },
    { value = "name", label = "Name" },
    { value = "class", label = "Class" },
    { value = "party", label = "Party in the layout" },
    { value = "most", label = "Most loot" },
    { value = "least", label = "Least loot" },
}
local function SortMode()
    for _, sort in ipairs(NS.GRID_SORTS) do
        if sort.value == NS.db.gridSort then return sort.value end
    end
    return "role"
end
NS.GridSortMode = SortMode

local function ClassName(cls)
    return (type(LOCALIZED_CLASS_NAMES_MALE) == "table" and LOCALIZED_CLASS_NAMES_MALE[cls]) or cls
end
-- What a class sorts by: its name as the game writes it; no class goes last.
function NS.ClassSortKey(cls)
    return cls and tostring(ClassName(cls)):lower() or "\255"
end

-- Sorts the grid's players. By role and by party each player's name gets a
-- mark in front (p.mark): the role's icon, the party's number. Those come from
-- the session's group, so a group with no roles or no layout is by name, plain.
-- By role, class and party the first player of each gets p.first: a line is
-- drawn over them.
-- The line of what was disenchanted (p.de) is not a player: it stays last,
-- under a line, whatever the order. Nor is the line of what the master looter
-- holds to be handed out (p.de and p.held), which is just over it.
local SPACER = "|TInterface\\Common\\spacer:12:12|t "
local SENT_ROW = "Disenchanted"
local HELD_ROW = "Unassigned"
local function SortPeople(people, group)
    local mode = SortMode()
    local sent, held
    for i = #people, 1, -1 do
        if people[i].de then
            local x = table.remove(people, i)
            if x.held then held = x else sent = x end
        end
    end
    local key, block, marked, slotOf = {}, {}, false, nil
    if mode == "party" and group and not group.pickup then slotOf = select(2, NS.GroupSlots(group)) end
    for _, p in ipairs(people) do
        p.mark = nil
        if mode == "role" then
            local role = group and NS.RaidRole(group, p.name) or nil
            key[p] = NS.RaidRoleRank(role)
            block[p] = role or ""
            p.mark = role and (NS.RoleIcon(role, 12) .. " ") or SPACER
            marked = marked or role ~= nil
        elseif mode == "class" then
            key[p] = NS.ClassSortKey(p.cls)
            block[p] = p.cls or ""
        elseif mode == "party" then
            local slot = slotOf and slotOf[p.name]
            key[p] = slot or 999
            block[p] = slot and math.ceil(slot / 5) or 0
            p.mark = ("|cff888888%s|r "):format(slot and math.ceil(slot / 5) or "-")
            marked = marked or slot ~= nil
        elseif mode == "most" then
            key[p] = -p.kept
        elseif mode == "least" then
            key[p] = p.kept
        else
            key[p] = 0
        end
    end
    if not marked then
        for _, p in ipairs(people) do p.mark = nil end
    end
    table.sort(people, function(a, b)
        if key[a] ~= key[b] then return key[a] < key[b] end
        return a.name:lower() < b.name:lower()
    end)
    for i, p in ipairs(people) do
        p.first = (i > 1 and block[people[i - 1]] ~= block[p]) or nil
    end
    local players = #people
    for _, x in ipairs({ held or false, sent or false }) do
        if x then
            x.mark = marked and SPACER or nil
            -- one line over the first of the two
            x.first = (players > 0 and #people == players) or nil
            people[#people + 1] = x
        end
    end
end
local LEGEND = { { "need", "Need" }, { "greed", "Greed" }, { "ml", "Master looted" }, { "dis", "Disenchant roll" } }
local QUALITY_RGB = {}
for q, hex in pairs(NS.QUALITY_HEX) do
    QUALITY_RGB[q] = { tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255 }
end

-- A rare spawn has the target frame's silver dragon around its portrait. The
-- dragon is cut out of that frame's texture (256 x 128) in three pieces, which
-- leaves out the ends of the name and health bars that join the portrait's ring.
-- Pieces: left, right, top, bottom in the texture's pixels. The ring is centred
-- on RARE_CX, RARE_CY and RARE_RING across on the inside.
local RARE_TEX = "Interface\\TargetingFrame\\UI-TargetingFrame-Rare"
local RARE_PARTS = { { 136, 238, 2, 20 }, { 150, 238, 20, 100 }, { 136, 150, 64, 100 } }
local RARE_CX, RARE_CY, RARE_RING = 181, 45, 52
local FACE_RARE = 20 -- the portrait inside the ring: smaller, so the dragon stays near its column
local RARE_W = 42    -- the narrowest column that has one
-- the dragon reaches further right and down than left and up: the portrait sits this far off centre
local RARE_DX, RARE_DY = -2, 2

local function HeadTip(self)
    local col = self.col
    if not col then return end
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine(col.trash and "Trash loot" or col.name)
    -- Dungeon Journal's own word for a boss fought only for a quest, else "Rare spawn"
    if col.rare then GameTooltip:AddLine(NS.BossLabel(col.inst, col.name) or "Rare spawn", 0.75, 0.78, 0.85) end
    if col.several and col.inst then GameTooltip:AddLine(col.inst, 0.6, 0.6, 0.6) end
    if col.missing then
        GameTooltip:AddLine("Not killed", 1, 0.3, 0.3)
        GameTooltip:Show()
        return
    end
    if col.boss then GameTooltip:AddLine("Killed " .. date("%H:%M", col.boss.t), 1, 1, 1) end
    GameTooltip:AddLine(col.n .. (col.n == 1 and " drop" or " drops"), 1, 1, 1)
    GameTooltip:Show()
end

-- What makes two drops of a cell one icon: the same item under the same name
-- (so "of the Bear" and "of the Eagle" stay apart), to the same player, got the
-- same way, marked the same.
local function StackKey(e)
    local pick = e.how == "roll" and e.pick and NS.RollPickLabel and NS.RollPickLabel(e.pick) or ""
    return table.concat({ tostring(e.item), NS.ItemName(e), e.to or "", e.how or "", tostring(pick), e.tag or "" }, "\1")
end

local function MoreTip(self)
    if not self.list then return end
    local drops = 0
    for _, stack in ipairs(self.list) do drops = drops + #stack.list end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine(("%s: %d drops"):format(self.who or "", drops))
    for _, stack in ipairs(self.list) do
        local e = stack.e
        GameTooltip:AddDoubleLine(NS.ItemLink(e) .. (stack.n > 1 and (" x" .. stack.n) or ""),
            NS.HowText(e) .. (e.tag and (", " .. NS.TAG[e.tag]:lower()) or ""), 1, 1, 1, 0.7, 0.7, 0.7)
    end
    GameTooltip:AddLine("Switch the view to the list to act on these.", 0.6, 0.6, 0.6)
    GameTooltip:Show()
end

local function HideTip() GameTooltip:Hide() end

function NS.Grid(parent, width, rowCount)
    local g = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    UI.Backdrop(g, 0.03, 0.03, 0.035, 0.95)
    g:SetSize(width, HEAD_H + rowCount * ROW_H + 6)
    g.rowCount = rowCount
    -- A cell never grows past the grid's own height; beyond that the last icon
    -- is a "+N" with the rest in its tooltip. This many at four to a line.
    g.maxSlots = rowCount * PER_LINE
    g.avail = width - NAME_W - KEPT_W - 16            -- the width the columns share
    g.maxCols = math.max(1, math.floor(g.avail / MIN_W)) -- the most that can be on screen at once
    g.colCount = 0                                    -- how many are, set by Update
    g.rowOffset, g.colOffset = 0, 0
    g.people, g.cols = {}, {}

    -- What the icon borders mean, in the strip above the grid.
    g.legend = CreateFrame("Frame", nil, g)
    g.legend:SetSize(10, 14)
    g.legend:SetPoint("BOTTOMLEFT", g, "TOPLEFT", 4, 3)
    do
        local PREFIX = "Border: item quality.   Corner:"
        local last = UI.Text(g.legend, PREFIX, "GameFontDisableSmall")
        last:SetPoint("LEFT", 0, 0)
        g.legend.prefix = last
        g.legend.icons = {}
        for i, kind in ipairs(LEGEND) do
            local box = g.legend:CreateTexture(nil, "ARTWORK")
            box:SetSize(13, 13)
            box:SetPoint("LEFT", last, "RIGHT", 10, 0)
            g.legend.icons[i] = box
            last = UI.Text(g.legend, kind[2], "GameFontHighlightSmall")
            last:SetPoint("LEFT", box, "RIGHT", 3, 0)
        end
        -- After those, the loot master's roll types, each in its colour.
        g.legend.last, g.legend.types = last, {}
        -- the game's roll buttons, or the squares of colour, as the setting says
        function g.legend:Draw()
            local mode = HowMode()
            local types = NS.RollTypes and NS.RollTypes() or {}
            local sig = mode
            for _, t in ipairs(types) do sig = ("%s|%s %.3f %.3f %.3f"):format(sig, t.label, t.color.r, t.color.g, t.color.b) end
            if self.sig == sig then return end
            self.sig, self.mode = sig, mode
            -- with many of them there is no room for the words in front
            self.prefix:SetText(#types > 3 and "" or PREFIX)
            local after = self.last
            for i = 1, math.max(#types, #self.types) do
                local t, w = types[i], self.types[i]
                if t and not w then
                    w = { box = self:CreateTexture(nil, "ARTWORK"), text = UI.Text(self, "", "GameFontHighlightSmall") }
                    w.text:SetPoint("LEFT", w.box, "RIGHT", 3, 0)
                    self.types[i] = w
                end
                if w then
                    w.box:SetShown(t ~= nil)
                    w.text:SetShown(t ~= nil)
                    w.label, w.rgb = t and t.label, t and t.color
                end
                if t then
                    w.box:ClearAllPoints()
                    w.box:SetPoint("LEFT", after, "RIGHT", 10, 0)
                    if mode == "color" then
                        w.box:SetSize(9, 9)
                        w.box:SetVertexColor(1, 1, 1)
                        w.box:SetColorTexture(t.color.r, t.color.g, t.color.b, 1)
                    else
                        w.box:SetSize(13, 13)
                        w.box:SetTexture(DICE)
                        w.box:SetDesaturated(true)
                        w.box:SetVertexColor(t.color.r, t.color.g, t.color.b)
                    end
                    w.text:SetText(t.label)
                    after = w.text
                end
            end
            for i, kind in ipairs(LEGEND) do
                local box = self.icons[i]
                if mode == "color" then
                    local rgb = HOW_RGB[kind[1]]
                    box:SetSize(9, 9)
                    box:SetColorTexture(rgb[1], rgb[2], rgb[3], 1)
                    box.iconOf, box.rgb = nil, rgb
                else
                    box:SetSize(13, 13)
                    box:SetTexture(HOW_ICON[kind[1]])
                    box.iconOf, box.rgb = HOW_ICON[kind[1]], nil
                end
            end
        end
        g.legend:Draw()
    end

    -- The players' order, at the right end of that strip.
    g.sort = UI.Dropdown(g, 150, function() return NS.GRID_SORTS end, SortMode, function(v)
        NS.db.gridSort = v
        g.rowOffset = 0
        g:SetRun(g.run)
    end)
    g.sort:SetPoint("BOTTOMRIGHT", g, "TOPRIGHT", 0, 3)
    local sortLabel = UI.Text(g, "Order players by", "GameFontNormalSmall")
    sortLabel:SetPoint("RIGHT", g.sort, "LEFT", -8, 0)

    g.top = 0 -- WING_H while the brackets are shown: everything below starts that much lower
    local player = UI.Text(g, "Player", "GameFontNormalSmall")
    local kept = UI.Text(g, "Loot", "GameFontNormalSmall")
    kept:SetWidth(KEPT_W)
    kept:SetJustifyH("CENTER")

    -- A light band behind every other boss, header to last row, so a cell is easy
    -- to trace up to its boss. The band belongs to the boss: it scrolls with it.
    g.bands = {}
    for c = 1, g.maxCols do
        local band = g:CreateTexture(nil, "BACKGROUND", nil, 1)
        band:SetColorTexture(1, 1, 1, 0.07)
        band:Hide()
        g.bands[c] = band
    end

    g.heads = {}
    for c = 1, g.maxCols do
        local h = CreateFrame("Button", nil, g)
        h.text = UI.Text(h, "", "GameFontNormalSmall")
        h.text:SetAllPoints()
        h.text:SetJustifyH("CENTER")
        h.face = h:CreateTexture(nil, "ARTWORK")
        h.face:SetSize(FACE, FACE)
        h.face:SetPoint("CENTER")
        h.face:Hide()
        -- the rare spawn's dragon, under the portrait
        h.dragon = {}
        local scale = FACE_RARE / RARE_RING
        for i, part in ipairs(RARE_PARTS) do
            local tex = h:CreateTexture(nil, "BORDER")
            tex:SetTexture(RARE_TEX)
            tex:SetTexCoord(part[1] / 256, part[2] / 256, part[3] / 128, part[4] / 128)
            tex:SetSize((part[2] - part[1]) * scale, (part[4] - part[3]) * scale)
            tex:SetPoint("TOPLEFT", h, "CENTER", RARE_DX + (part[1] - RARE_CX) * scale, RARE_DY + (RARE_CY - part[3]) * scale)
            tex:Hide()
            h.dragon[i] = tex
        end
        h:SetScript("OnEnter", HeadTip)
        h:SetScript("OnLeave", HideTip)
        h:Hide()
        g.heads[c] = h
    end
    local rule = g:CreateTexture(nil, "ARTWORK")
    rule:SetColorTexture(0.25, 0.25, 0.28, 1)
    rule:SetHeight(1)

    -- Brackets: a line over a part's columns with its ends turned down and the
    -- part's short name in the middle.
    g.wings = {}
    local function WingTip(self)
        if not self.wing then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine(self.wing)
        if self.total > self.count then
            GameTooltip:AddLine(("%d of %d bosses killed"):format(self.count, self.total), 1, 1, 1)
        else
            GameTooltip:AddLine(self.count .. (self.count == 1 and " boss" or " bosses") .. " killed", 1, 1, 1)
        end
        GameTooltip:Show()
    end
    local function NewWing()
        local w = CreateFrame("Frame", nil, g)
        w:SetHeight(WING_H)
        w:EnableMouse(true)
        w.text = UI.Text(w, "", "GameFontNormalSmall")
        w.text:SetPoint("CENTER", 0, 1)
        w.text:SetWordWrap(false)
        local function Line()
            local t = w:CreateTexture(nil, "ARTWORK")
            t:SetColorTexture(0.6, 0.6, 0.62, 1)
            return t
        end
        w.left, w.right, w.tickL, w.tickR = Line(), Line(), Line(), Line()
        w.left:SetHeight(1)
        w.left:SetPoint("LEFT", w, "LEFT", 0, 0)
        w.left:SetPoint("RIGHT", w.text, "LEFT", -4, 0)
        w.right:SetHeight(1)
        w.right:SetPoint("LEFT", w.text, "RIGHT", 4, 0)
        w.right:SetPoint("RIGHT", w, "RIGHT", 0, 0)
        w.tickL:SetSize(1, WING_H / 2)
        w.tickL:SetPoint("TOPLEFT", w, "LEFT", 0, 0)
        w.tickR:SetSize(1, WING_H / 2)
        w.tickR:SetPoint("TOPRIGHT", w, "RIGHT", 0, 0)
        w:SetScript("OnEnter", WingTip)
        w:SetScript("OnLeave", HideTip)
        return w
    end

    local function IconClick(self, mouse)
        if not (self.e and g.run) then return end
        if mouse == "RightButton" then
            if not g.run.draft then NS.EntryMenu(g.run, self.e) end
        elseif IsShiftKeyDown() then
            NS.InsertLink(self.e)
        end
    end
    local function IconTip(self)
        if self.e and g.run then NS.EntryTip(self, g.run, self.e, self.stack) end
    end

    local function NewIcon(row)
        local b = CreateFrame("Button", nil, row)
        b:SetSize(ICON, ICON)
        b.edge = b:CreateTexture(nil, "BACKGROUND")
        b.edge:SetAllPoints()
        b.tex = b:CreateTexture(nil, "ARTWORK")
        b.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        -- how it was won, over the icon's bottom right corner
        b.badge = b:CreateTexture(nil, "OVERLAY")
        b.badge:SetSize(BADGE, BADGE)
        b.badge:SetPoint("BOTTOMRIGHT", 1, -1)
        b.badge:Hide()
        -- or a square of colour there: black, with the colour inside it
        b.dot = b:CreateTexture(nil, "OVERLAY", nil, 1)
        b.dot:SetSize(DOT, DOT)
        b.dot:SetPoint("BOTTOMRIGHT", 0, 0)
        b.dot:SetColorTexture(0, 0, 0, 1)
        b.dot:Hide()
        b.dotFill = b:CreateTexture(nil, "OVERLAY", nil, 2)
        b.dotFill:SetSize(DOT - 2, DOT - 2)
        b.dotFill:SetPoint("CENTER", b.dot, "CENTER", 0, 0)
        b.dotFill:Hide()
        -- how many of it, when more than one: top left, on a dark patch
        b.count = UI.Text(b, "", "GameFontHighlightSmall", "OVERLAY")
        b.count:SetPoint("TOPLEFT", 2, -1)
        b.countBg = b:CreateTexture(nil, "ARTWORK", nil, 2)
        b.countBg:SetColorTexture(0, 0, 0, 0.7)
        b.countBg:SetPoint("TOPLEFT", b.count, "TOPLEFT", -1, 1)
        b.countBg:SetPoint("BOTTOMRIGHT", b.count, "BOTTOMRIGHT", 1, -1)
        b.countBg:Hide()
        b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        b:SetScript("OnEnter", IconTip)
        b:SetScript("OnLeave", HideTip)
        b:SetScript("OnClick", IconClick)
        return b
    end

    local function NewMore(row)
        local m = CreateFrame("Button", nil, row)
        m:SetSize(ICON, ICON)
        m.text = UI.Text(m, "", "GameFontHighlightSmall")
        m.text:SetPoint("CENTER")
        m:SetScript("OnEnter", MoreTip)
        m:SetScript("OnLeave", HideTip)
        return m
    end

    -- Puts slot k of n in its place: lines of the column's length, each line
    -- centred on the column, the block of lines centred in the row.
    local function Place(b, row, cell, k, n)
        local per = cell.per
        local lines = math.ceil(n / per)
        local line = math.floor((k - 1) / per)
        local onLine = (line == lines - 1) and (n - line * per) or per
        local at = (k - 1) % per
        b:ClearAllPoints()
        b:SetPoint("CENTER", row, "LEFT",
            cell.cx + (at - (onLine - 1) / 2) * (ICON + 1),
            ((lines - 1) / 2 - line) * LINE_H)
    end

    g.rows = {}
    for r = 1, rowCount do
        local row = CreateFrame("Frame", nil, g)
        row:SetHeight(ROW_H)
        local stripe = row:CreateTexture(nil, "BACKGROUND")
        stripe:SetAllPoints()
        stripe:SetColorTexture(1, 1, 1, (r % 2 == 0) and 0.04 or 0)
        -- inspected today (green) or before today (amber): Gear.lua
        row.scan = NS.ScanMark(row)
        row.scan:SetPoint("LEFT", 4, 0)
        row.name = UI.Text(row, "")
        row.name:SetPoint("LEFT", 16, 0)
        row.name:SetWidth(NAME_W - 20)
        row.name:SetWordWrap(false)
        -- a click on the player opens their gear
        local who = CreateFrame("Button", nil, row)
        who:SetPoint("TOPLEFT", 0, 0)
        who:SetPoint("BOTTOMLEFT", 0, 0)
        who:SetWidth(NAME_W)
        who.glow = who:CreateTexture(nil, "BACKGROUND")
        who.glow:SetAllPoints()
        who.glow:SetColorTexture(1, 1, 1, 0.08)
        who.glow:Hide()
        who:SetScript("OnClick", function(self)
            if self.name then NS.ShowGear(self.name, self.cls, true) end
        end)
        who:SetScript("OnEnter", function(self)
            if not self.name then return end
            self.glow:Show()
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine("|c" .. NS.ClassColor(self.cls) .. self.name .. "|r")
            local read = NS.ScanText(self.name)
            if read then GameTooltip:AddLine(read, 0.6, 0.6, 0.6) end
            GameTooltip:AddLine("Click to show gear.", 1, 1, 1)
            GameTooltip:Show()
        end)
        who:SetScript("OnLeave", function(self)
            self.glow:Hide()
            GameTooltip:Hide()
        end)
        row.who = who
        row.kept = UI.Text(row, "")
        row.kept:SetPoint("LEFT", NAME_W - 2, 0)
        row.kept:SetWidth(KEPT_W)
        row.kept:SetJustifyH("CENTER")
        -- a line over the first player of a role, class or party
        row.divider = row:CreateTexture(nil, "ARTWORK")
        row.divider:SetHeight(1)
        row.divider:SetPoint("TOPLEFT", 0, 0)
        row.divider:SetPoint("TOPRIGHT", 0, 0)
        row.divider:Hide()
        -- cx: the middle of the column, measured from the row's left edge; per:
        -- its icons to a line. Both come from the column the cell is showing.
        row.cells = {}
        for c = 1, g.maxCols do row.cells[c] = { icons = {}, cx = 0, per = 1 } end
        g.rows[r] = row
    end

    local track = CreateFrame("Frame", nil, g)
    track:SetWidth(6)
    local tbg = track:CreateTexture(nil, "BACKGROUND")
    tbg:SetAllPoints()
    tbg:SetColorTexture(0.12, 0.12, 0.12, 1)
    local thumb = track:CreateTexture(nil, "OVERLAY")
    thumb:SetColorTexture(0.55, 0.55, 0.55, 1)
    thumb:SetWidth(6)

    local allRows = rowCount * ROW_H
    local space = allRows -- what the rows have: less while the brackets take their line
    local function RowHeight(p) return ROW_H + ((p.lines or 1) - 1) * LINE_H end
    -- The furthest the players can scroll: the first row from which all the rest fit.
    local function MaxRow()
        local used, first = 0, #g.people + 1
        for i = #g.people, 1, -1 do
            used = used + RowHeight(g.people[i])
            if used > space then break end
            first = i
        end
        return math.max(0, math.min(first, #g.people) - 1)
    end
    -- The same for the bosses: the first column from which all the rest fit.
    local function MaxCol()
        local used, first = 0, #g.cols + 1
        for i = #g.cols, 1, -1 do
            used = used + g.cols[i].w
            if used > g.avail or #g.cols - i + 1 > g.maxCols then break end
            first = i
        end
        return math.max(0, math.min(first, #g.cols) - 1)
    end

    -- The bosses' scroll bar: along the bottom, as wide as the columns' share
    -- of the grid, there only while some column is off screen. Drag the thumb,
    -- or click beside it to bring its middle to the click.
    local hbar = CreateFrame("Frame", nil, g)
    hbar:SetSize(g.avail, HBAR_H)
    hbar:SetPoint("BOTTOMLEFT", NAME_W + KEPT_W, 3)
    hbar:SetHitRectInsets(0, 0, -3, -3)
    hbar:EnableMouse(true)
    hbar:Hide()
    local hbg = hbar:CreateTexture(nil, "BACKGROUND")
    hbg:SetAllPoints()
    hbg:SetColorTexture(0.12, 0.12, 0.12, 1)
    local hthumb = hbar:CreateTexture(nil, "OVERLAY")
    hthumb:SetColorTexture(0.55, 0.55, 0.55, 1)
    hthumb:SetHeight(HBAR_H)
    hbar.thumb, hbar.thumbX, hbar.thumbW = hthumb, 0, 0
    g.hbar = hbar
    -- Puts the thumb's left end x along the bar, as near as whole columns allow.
    function hbar.Seek(x)
        local max = MaxCol()
        local travel = g.avail - hbar.thumbW
        if max == 0 or travel <= 0 then return end
        local to = math.floor(math.max(0, math.min(1, x / travel)) * max + 0.5)
        if to ~= g.colOffset then
            g.colOffset = to
            g:Update()
        end
    end
    -- where the cursor is along the bar, from its left end
    local function Cursor()
        return GetCursorPosition() / (hbar:GetEffectiveScale() or 1) - (hbar:GetLeft() or 0)
    end
    local function Drag(self) self.Seek(Cursor() - self.grab) end
    local function Drop(self)
        self:SetScript("OnUpdate", nil)
        self.grab = nil
        hthumb:SetColorTexture(0.55, 0.55, 0.55, 1)
    end
    hbar:SetScript("OnMouseDown", function(self, button)
        if button ~= "LeftButton" then return end
        local x = Cursor()
        local on = x >= self.thumbX and x <= self.thumbX + self.thumbW
        -- the thumb keeps the point it was grabbed by under the cursor
        self.grab = on and (x - self.thumbX) or self.thumbW / 2
        hthumb:SetColorTexture(0.8, 0.8, 0.8, 1)
        self:SetScript("OnUpdate", Drag)
        Drag(self)
    end)
    hbar:SetScript("OnMouseUp", Drop)
    hbar:SetScript("OnHide", Drop)
    hbar:EnableMouseWheel(true)
    hbar:SetScript("OnMouseWheel", function(_, delta) g:ScrollCols(-delta) end)

    -- Gives every column its width (col.w) and line length (col.per), and every
    -- player the lines their fullest cell needs. A cell has up to four icons to
    -- a line, always. A column headed by a name is as wide as a name needs while
    -- everything fits side by side, and as narrow as the rest when it doesn't;
    -- what still doesn't fit is scrolled to.
    local function Fit()
        local cols = g.cols
        local function Widths(tight)
            local sum = 0
            for _, col in ipairs(cols) do
                col.per = math.max(1, math.min(PER_LINE, col.most))
                col.w = math.max(MIN_W, col.per * (ICON + 1) + 3)
                if not col.trash and not col.display and not tight then col.w = math.max(col.w, NAME_COL) end
                if col.rare and col.display then col.w = math.max(col.w, RARE_W) end
                col.slots = g.rowCount * col.per
                sum = sum + col.w
            end
            return sum
        end
        if Widths(false) > g.avail then Widths(true) end
        for _, p in ipairs(g.people) do
            p.lines = 1
            for col, list in pairs(p.cells) do
                p.lines = math.max(p.lines, math.ceil(math.min(#list, col.slots) / col.per))
            end
        end
    end

    function g:Update()
        local top = self.top
        -- the bosses' scroll bar takes its strip off the bottom of the rows
        local maxCol = MaxCol()
        local barred = maxCol > 0
        space = allRows - top - (barred and HBAR_H + 2 or 0)
        player:SetPoint("TOPLEFT", 8, -top - (HEAD_H - 12) / 2)
        kept:SetPoint("TOPLEFT", NAME_W, -top - (HEAD_H - 12) / 2)
        rule:ClearAllPoints()
        rule:SetPoint("TOPLEFT", 2, -top - HEAD_H)
        rule:SetPoint("TOPRIGHT", -2, -top - HEAD_H)
        track:ClearAllPoints()
        track:SetPoint("TOPRIGHT", -2, -top - HEAD_H - 2)
        track:SetPoint("BOTTOMRIGHT", -2, barred and HBAR_H + 6 or 2)
        self.rowOffset = math.max(0, math.min(MaxRow(), self.rowOffset))
        self.colOffset = math.max(0, math.min(maxCol, self.colOffset))
        local run = self.run
        local group = run and NS.Group(run.group)
        local howMode = HowMode()
        self.legend:Draw()
        -- the loot master's roll types by name, for the drops won on them
        local rollTypes = {}
        for _, t in ipairs(NS.RollTypes and NS.RollTypes() or {}) do rollTypes[t.label] = { t.color.r, t.color.g, t.color.b } end
        local ar, ag, ab = NS.AccentColor()
        -- the columns on screen, left to right from the first one scrolled to
        local vis, x = {}, NAME_W + KEPT_W
        for i = self.colOffset + 1, #self.cols do
            local col = self.cols[i]
            if #vis == self.maxCols or (#vis > 0 and x + col.w > NAME_W + KEPT_W + self.avail) then break end
            vis[#vis + 1] = col
            col.x = x
            x = x + col.w
        end
        self.colCount = #vis
        for c, h in ipairs(self.heads) do
            local col = vis[c]
            h.col = col
            if col then
                h:ClearAllPoints()
                h:SetPoint("TOPLEFT", col.x, -top - 2)
                h:SetSize(col.w - 2, HEAD_H - 4)
                local face = col.display ~= nil and NS.DrawFace(h.face, col.display)
                h.face:SetShown(face)
                -- a boss that wasn't killed: its face greyed and faint, or its name in grey
                h.face:SetDesaturated(col.missing and true or false)
                h.face:SetAlpha(col.missing and 0.35 or 1)
                -- a rare spawn: the silver dragon around a smaller portrait
                local rare = (face and col.rare) and true or false
                if h.rare ~= rare then
                    h.rare = rare
                    h.face:SetSize(rare and FACE_RARE or FACE, rare and FACE_RARE or FACE)
                    h.face:ClearAllPoints()
                    h.face:SetPoint("CENTER", rare and RARE_DX or 0, rare and RARE_DY or 0)
                end
                for _, tex in ipairs(h.dragon) do
                    tex:SetShown(rare)
                    tex:SetDesaturated(col.missing and true or false)
                    tex:SetAlpha(col.missing and 0.35 or 1)
                end
                -- a name wraps where it has the room; squeezed, it is cut short
                h.text:SetWordWrap(col.w >= NAME_COL)
                h.text:SetText(face and "" or col.trash and "|cffaaaaaaTrash|r"
                    or col.missing and ("|cff666666" .. col.name .. "|r") or col.name)
                h:Show()
            else
                h:Hide()
            end
        end
        local used, shown, full = 0, 0, false
        for r, row in ipairs(self.rows) do
            local p = self.people[self.rowOffset + r]
            local tall = p and RowHeight(p)
            -- rows are shown whole: the first that doesn't fit ends the page
            if p and shown > 0 and used + tall > space then full = true end
            if p and not full then
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", self, "TOPLEFT", 2, -top - HEAD_H - 2 - used)
                row:SetPoint("TOPRIGHT", self, "TOPRIGHT", -10, -top - HEAD_H - 2 - used)
                row:SetHeight(tall)
                used, shown = used + tall, shown + 1
                row.who.name, row.who.cls = (not p.de) and p.name or nil, p.cls or nil
                NS.SetScanMark(row.scan, row.who.name)
                if p.de then
                    -- what went to be disenchanted: its count is not anybody's loot
                    row.name:SetText((p.mark or "") .. "|cffffd100" .. p.name .. "|r")
                    row.kept:SetText("|cff888888" .. p.sent .. "|r")
                else
                    local role = ""
                    if group and group.de == p.name then role = role .. " |cffffd100DE|r" end
                    if group and group.bank == p.name then role = role .. " |cffffd100trash|r" end
                    row.name:SetText((p.mark or "") .. "|c" .. NS.ClassColor(p.cls) .. p.name .. "|r" .. role)
                    local count = p.kept > 0 and tostring(p.kept) or "|cff555555-|r"
                    if (p.off or 0) > 0 then count = count .. " |cff66a6ff+" .. p.off .. "|r" end
                    row.kept:SetText(count)
                end
                row.divider:SetColorTexture(ar, ag, ab, 0.7)
                row.divider:SetShown(p.first and true or false)
                for c, cell in ipairs(row.cells) do
                    local col = vis[c]
                    local list = col and p.cells[col]
                    local n = list and #list or 0
                    local over = col ~= nil and n > col.slots
                    local slots = over and col.slots or n
                    local icons = over and slots - 1 or slots
                    if col then
                        -- the head is 2 narrower than the column and the row starts 2 in
                        cell.cx, cell.per = col.x + col.w / 2 - 3, col.per
                    end
                    for k = 1, math.max(icons, #cell.icons) do
                        local b = cell.icons[k]
                        -- stack: the drops this icon stands for; e: the latest of them
                        local stack = (k <= icons) and list[k] or nil
                        local e = stack and stack.e
                        if e and not b then
                            b = NewIcon(row)
                            cell.icons[k] = b
                        end
                        if b then b.e, b.stack = e, stack end
                        if e then
                            Place(b, row, cell, k, slots)
                            b.n = stack.n
                            b.count:SetText(stack.n > 1 and tostring(stack.n) or "")
                            b.countBg:SetShown(stack.n > 1)
                            b.tex:SetTexture(NS.ItemIcon(e.item) or "Interface\\Icons\\INV_Misc_QuestionMark")
                            local q = tonumber(e.q) or 1
                            local thick = q >= 2 and 2 or 1
                            local rgb = thick == 2 and QUALITY_RGB[q] or PLAIN_RGB
                            b.q = thick == 2 and q or nil
                            b.edge:SetColorTexture(rgb[1], rgb[2], rgb[3], 1)
                            local badge = HOW_ICON[e.how or "loot"]
                            b.how = badge and e.how or nil
                            -- badgeOf: what the texture shows, so it is only set when it changes
                            if badge and b.badgeOf ~= badge then
                                b.badgeOf = badge
                                b.badge:SetTexture(badge)
                            end
                            b.badge:SetDesaturated(e.how == "roll")
                            -- won on one of the loot master's roll types: in that type's colour
                            local won = e.how == "roll" and e.pick and rollTypes[NS.RollPickLabel(e.pick)] or nil
                            b.roll = won
                            if won then b.badge:SetVertexColor(won[1], won[2], won[3]) else b.badge:SetVertexColor(1, 1, 1) end
                            b.badge:SetShown(badge ~= nil and howMode == "icon")
                            -- mark: which of the two is showing; rgb: the square's colour
                            local rgb = howMode == "color" and badge ~= nil and (won or HOW_RGB[e.how]) or nil
                            b.mark, b.rgb = badge ~= nil and howMode or nil, rgb
                            if rgb then b.dotFill:SetColorTexture(rgb[1], rgb[2], rgb[3], 1) end
                            b.dot:SetShown(rgb ~= nil)
                            b.dotFill:SetShown(rgb ~= nil)
                            b.tex:ClearAllPoints()
                            b.tex:SetPoint("TOPLEFT", thick, -thick)
                            b.tex:SetPoint("BOTTOMRIGHT", -thick, thick)
                            -- held by the trash holder: greyed, it isn't theirs to keep. What was
                            -- disenchanted is on its own line, drawn as it is.
                            local grey = (e.tag and not p.de) and true or false
                            b.grey = grey
                            b.tex:SetDesaturated(grey)
                            b:SetAlpha(grey and 0.6 or 1)
                            b:Show()
                        elseif b then
                            b:Hide()
                        end
                    end
                    if over then
                        cell.more = cell.more or NewMore(row)
                        Place(cell.more, row, cell, slots, slots)
                        local rest = 0
                        for k = icons + 1, n do rest = rest + #list[k].list end
                        cell.more.text:SetText("+" .. rest)
                        cell.more.list, cell.more.who = list, p.name
                        cell.more:Show()
                    elseif cell.more then
                        cell.more.list = nil
                        cell.more:Hide()
                    end
                end
                row:Show()
            else
                row:Hide()
            end
        end
        self.shown = shown
        for c, band in ipairs(self.bands) do
            local col = vis[c]
            if col and (self.colOffset + c) % 2 == 1 then
                band:ClearAllPoints()
                band:SetPoint("TOPLEFT", col.x - 1, -top - 2)
                band:SetSize(col.w, HEAD_H + used)
                band:Show()
            else
                band:Hide()
            end
        end
        -- one bracket over each run of columns of the same part
        local nWings, c = 0, 1
        while c <= #vis do
            local part, last = vis[c].part, c
            while vis[last + 1] and vis[last + 1].part == part do last = last + 1 end
            if part and top > 0 then
                nWings = nWings + 1
                local w = self.wings[nWings] or NewWing()
                self.wings[nWings] = w
                local wide = vis[last].x + vis[last].w - vis[c].x - 5
                local count = self.partCount[part]
                w.wing, w.count, w.total = vis[c].partName, count and count.killed or 0, count and count.total or 0
                w:ClearAllPoints()
                w:SetPoint("TOPLEFT", vis[c].x + 2, -1)
                w:SetWidth(wide)
                w.text:SetWidth(0)
                w.text:SetText(vis[c].label)
                -- a name wider than its columns is cut short; the tooltip has it whole
                local textW = w.text:GetStringWidth() or 0
                if textW > wide then w.text:SetWidth(wide) end
                -- too narrow for the name and a line either side: the name alone
                local lines = wide - textW >= 16
                w.left:SetShown(lines)
                w.right:SetShown(lines)
                w:Show()
            end
            c = last + 1
        end
        for i = nWings + 1, #self.wings do self.wings[i]:Hide() end
        local max = MaxRow()
        track:SetShown(max > 0)
        if max > 0 then
            local th = track:GetHeight()
            local h = math.max(10, th * shown / #self.people)
            thumb:SetHeight(h)
            thumb:ClearAllPoints()
            thumb:SetPoint("TOP", track, "TOP", 0, -(th - h) * self.rowOffset / max)
        end
        -- the bosses' bar: the thumb is the share of all the columns' width the grid
        -- has room for, so it stays one size while it moves
        hbar:SetShown(barred)
        if barred then
            local all = 0
            for _, col in ipairs(self.cols) do all = all + col.w end
            local w = math.max(HBAR_MIN, math.floor(self.avail * self.avail / all))
            hbar.thumbW = w
            hbar.thumbX = (self.avail - w) * self.colOffset / maxCol
            hthumb:SetWidth(w)
            hthumb:ClearAllPoints()
            hthumb:SetPoint("LEFT", hbar, "LEFT", hbar.thumbX, 0)
        end
    end

    function g:ScrollRows(d)
        self.rowOffset = self.rowOffset + d
        self:Update()
    end
    function g:ScrollCols(d)
        self.colOffset = self.colOffset + d
        self:Update()
    end

    function g:SetRun(run)
        if self.run ~= run then self.rowOffset, self.colOffset = 0, 0 end
        self.run = run
        local cols, people, by = {}, {}, {}
        local byBoss, partCount, brackets = {}, {}, false
        if run then
            -- the columns, left to right (Order.lua): every boss of the instance in
            -- its order, killed or not, then its trash; the same again for each
            -- further instance of a combined session
            local trashOf, trash, several = {}, nil, nil
            cols, several = NS.Columns(run)
            for _, col in ipairs(cols) do
                col.n, col.most, col.several = 0, 0, several
                -- display: what its portrait is drawn from, nil when it has none (yet)
                if col.boss then
                    col.display = NS.BossFace(run, col.index)
                    col.rare = NS.BossRare(run, col.index)
                    byBoss[col.index] = col
                elseif col.missing then
                    col.display = NS.FaceOf(col.inst, col)
                    col.rare = NS.RareOf(col.inst, col)
                else
                    trashOf[col.inst or ""] = col
                    trash = trash or col
                end
                if col.part then
                    brackets = true
                    local count = partCount[col.part] or { killed = 0, total = 0 }
                    partCount[col.part] = count
                    if not col.trash then
                        count.total = count.total + 1
                        if col.boss then count.killed = count.killed + 1 end
                    end
                end
            end
            local function Person(name, cls)
                local p = by[name]
                if not p then
                    p = { name = name, cells = {}, kept = 0 }
                    by[name] = p
                    people[#people + 1] = p
                end
                if cls and not p.cls then p.cls = cls end
                return p
            end
            for name, cls in pairs(run.roster or {}) do Person(name, cls or nil) end
            local sent -- the line of what was sent to be disenchanted, once there is any
            local held -- and of what the master looter holds to be handed out
            for _, e in ipairs(run.loot) do
              if NS.Shown(e) then
                local p
                if e.tag == "de" then
                    if not sent then
                        sent = { name = SENT_ROW, cells = {}, kept = 0, sent = 0, de = true }
                        people[#people + 1] = sent
                    end
                    sent.sent = sent.sent + 1
                    p = sent
                elseif NS.IsHeld(e) then
                    if not held then
                        held = { name = HELD_ROW, cells = {}, kept = 0, sent = 0, de = true, held = true }
                        people[#people + 1] = held
                    end
                    held.sent = held.sent + 1
                    p = held
                else
                    p = Person(e.to or "?", e.cls)
                end
                local col = e.src == "boss" and byBoss[e.boss or 0] or trashOf[e.inst or run.inst or ""] or trash
                -- a cell is a list of stacks: { e = the latest drop, n = how many
                -- of the item, list = the drops }, in the order each first dropped
                local cell = p.cells[col]
                if not cell then
                    cell = { by = {} }
                    p.cells[col] = cell
                end
                local key = StackKey(e)
                local stack = cell.by[key]
                if not stack then
                    stack = { n = 0, list = {} }
                    cell.by[key] = stack
                    cell[#cell + 1] = stack
                end
                stack.e = e
                stack.n = stack.n + (tonumber(e.n) or 1)
                stack.list[#stack.list + 1] = e
                col.n = col.n + 1
                -- most: the fullest cell of the column, which is what sets its width
                col.most = math.max(col.most, #cell)
                -- off spec loot that is set not to count is beside the count
                if not e.tag and not p.de then
                    if NS.Counts(e) then p.kept = p.kept + 1 else p.off = (p.off or 0) + 1 end
                end
              end
            end
            SortPeople(people, NS.Group(run.group))
        end
        self.cols, self.people = cols, people
        self.partCount, self.top = partCount, brackets and WING_H or 0
        Fit()
        self:Update()
    end

    g:EnableMouseWheel(true)
    g:SetScript("OnMouseWheel", function(self, delta)
        -- the players; with Shift, or when every player is on screen already, the bosses
        if IsShiftKeyDown() or (MaxRow() == 0 and MaxCol() > 0) then
            self:ScrollCols(-delta)
        else
            self:ScrollRows(-delta * 3)
        end
    end)
    return g
end
