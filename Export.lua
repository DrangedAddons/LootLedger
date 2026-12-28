---------------------------------------------------------
--  LootLedger - a run laid out by boss, and copy-as-table
--  Author: Dranged
---------------------------------------------------------
-- The game doesn't let an addon write files, so there are two ways out:
--   this window: tab-separated text to copy and paste into any spreadsheet
--   tools/export.py: reads the saved data from disk after a /reload or logout
--     and writes a formatted .xlsx per raid night
local ADDON, NS = ...
local UI = NS.UI

-- A run in reading order: each boss killed with its drops, in the instance's
-- order (NS.Columns), then trash.
function NS.Sections(run)
    local sections, byIndex = {}, {}
    for _, col in ipairs(NS.Columns(run)) do
        if col.boss then
            local s = { boss = col.boss, index = col.index, loot = {} }
            sections[#sections + 1], byIndex[col.index] = s, s
        end
    end
    local trash = { loot = {} }
    for _, e in ipairs(run.loot) do
        if NS.Shown(e) then
            local s = (e.src == "boss" and byIndex[e.boss or 0]) or trash
            s.loot[#s.loot + 1] = e
        end
    end
    if #trash.loot > 0 then sections[#sections + 1] = trash end
    return sections
end

local COLUMNS = { "Night", "Time", "Group", "Instance", "Source", "Boss or mob", "Item", "Item ID", "Qty",
    "Quality", "Received by", "Class", "How", "Roll", "Marked", "Note", "Spec" }
-- Spec is last so that the columns before it are where they always were, for
-- a sheet the table is pasted into night after night.

local function Cell(v)
    if v == nil then return "" end
    return (tostring(v):gsub("[\t\r\n]", " "))
end

local function ClassName(cls)
    if not cls then return "" end
    local names = LOCALIZED_CLASS_NAMES_MALE
    return (names and names[cls]) or (cls:sub(1, 1) .. cls:sub(2):lower())
end

-- night: only entries from that night (a "YYYY-MM-DD" from NS.Night), or nil for all.
function NS.TableText(runs, night)
    local lines = { table.concat(COLUMNS, "\t") }
    for _, run in ipairs(runs) do
        local group = NS.Group(run.group)
        for _, s in ipairs(NS.Sections(run)) do
            for _, e in ipairs(s.loot) do
                if not night or NS.Night(e.t) == night then
                    local how = NS.HOW[e.how or "loot"] or e.how
                    -- a loot master's roll: its roll type, as the window names it
                    if e.how == "roll" and e.pick and NS.RollPickLabel then how = NS.RollPickLabel(e.pick) .. " roll" end
                    if e.wait then how = how .. " (not looted yet)" end
                    -- with the master looter to be handed out
                    local held = NS.IsHeld(e)
                    if held then how = "Unassigned" end
                    -- main spec or off spec; nothing for what is nobody's loot
                    local spec = (not e.tag and not held) and (NS.IsOffSpec(e) and "Off spec" or "Main spec") or ""
                    local row = {
                        NS.Night(e.t), date("%H:%M", e.t), group and group.name or "", (s.boss and s.boss.inst) or e.inst or run.inst,
                        s.boss and "Boss" or "Trash", s.boss and (s.boss.name .. (e.guess and " ?" or "")) or (e.mob or ""),
                        NS.ItemName(e), e.item, e.n or 1, NS.QUALITY[e.q or 1] or "",
                        e.to or "", ClassName(e.cls), how, e.roll or "", e.tag and NS.TAG[e.tag] or "",
                        e.note or (e.from and ("picked up by " .. e.from) or ""),
                        spec,
                    }
                    for i = 1, #COLUMNS do row[i] = Cell(row[i]) end
                    lines[#lines + 1] = table.concat(row, "\t")
                end
            end
        end
    end
    return table.concat(lines, "\n"), #lines - 1
end

---------------------------------------------------------
--  SECTION: Copy window
---------------------------------------------------------
local win, edit, scroll, caption, shown

local function Build()
    win = UI.Window({ name = "LootLedgerExport", title = "LootLedger - copy as a table", width = 780, height = 500 })
    local body = win.body
    caption = UI.Text(body, "", "GameFontHighlightSmall")
    caption:SetPoint("TOPLEFT", 0, 0)
    caption:SetPoint("RIGHT", 0, 0)

    local box = CreateFrame("Frame", nil, body, "BackdropTemplate")
    UI.Backdrop(box, 0.03, 0.03, 0.035, 0.95)
    box:SetPoint("TOPLEFT", 0, -20)
    box:SetPoint("BOTTOMRIGHT", 0, 32)
    local inner = CreateFrame("Frame", nil, box)
    inner:SetPoint("TOPLEFT", 6, -6)
    inner:SetPoint("BOTTOMRIGHT", -6, 6)
    local content
    scroll, content = UI.ScrollArea(inner, 716)

    edit = CreateFrame("EditBox", nil, content)
    edit:SetMultiLine(true)
    edit:SetAutoFocus(false)
    edit:SetFontObject(GameFontHighlightSmall)
    edit:SetPoint("TOPLEFT")
    edit:SetWidth(716)
    edit:SetScript("OnEscapePressed", function() win:Hide() end)
    -- typing would only damage what is about to be copied
    edit:SetScript("OnChar", function(self)
        self:SetText(shown or "")
        self:HighlightText()
    end)
    scroll:SetScript("OnMouseDown", function()
        edit:SetFocus()
        edit:HighlightText()
    end)

    local close = UI.Button(body, "Close", 100, 24, function() win:Hide() end)
    close:SetPoint("BOTTOMRIGHT", 0, 0)
    local all = UI.Button(body, "Select all", 100, 24, function()
        edit:SetFocus()
        edit:HighlightText()
    end)
    all:SetPoint("RIGHT", close, "LEFT", -8, 0)
end

-- runs: what to list (default: the active group's newest run). night: see NS.TableText.
function NS.ShowExport(runs, night, what)
    if not NS.db then return end
    if not runs then
        local newest = NS.Runs(NS.ActiveGroup().id)[1]
        runs = { newest }
        what = newest and newest.inst
    end
    if not win then Build() end
    local text, n = NS.TableText(runs, night)
    shown = text
    caption:SetText(("%s: %d drops. Press Ctrl+C, then paste into Excel or Google Sheets."):format(what or "Loot", n))
    edit:SetText(text)
    win:Show()
    local lines = select(2, text:gsub("\n", "\n")) + 1
    C_Timer.After(0, function()
        scroll:SetContentHeight(math.max(edit:GetHeight() or 0, lines * 12, 10))
        scroll:ScrollTo(0)
        edit:SetFocus()
        edit:HighlightText()
    end)
end
