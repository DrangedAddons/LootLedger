---------------------------------------------------------
--  LootLedger - Gargul bridge (optional)
--  Author: Dranged
---------------------------------------------------------
-- Gargul opens itself to other addons as _G.Gargul. Two things are used, both
-- through its own functions; none of its files or saved settings are touched:
--   its award events (GL.ITEM_AWARDED / _UNAWARDED / _AWARD_EDITED), so an item
--     awarded through Gargul is logged to its winner with the winning roll
--   its disenchanter (PackMule), kept the same as the group's disenchanter here
local ADDON, NS = ...

local function GL()
    local g = rawget(_G, "Gargul")
    return type(g) == "table" and g or nil
end

function NS.HasGargul()
    local g = GL()
    return (g and type(g.Events) == "table" and type(g.Events.register) == "function") and true or false
end

local function DisenchantMark()
    local g = GL()
    local mark = g and type(g.Exporter) == "table" and g.Exporter.disenchantedItemIdentifier
    return type(mark) == "string" and mark or "||de||"
end

---------------------------------------------------------
--  SECTION: Disenchanter
---------------------------------------------------------
function NS.GargulDisenchanter()
    local g = GL()
    local pm = g and g.PackMule
    local name = type(pm) == "table" and pm.disenchanter
    if type(name) == "string" and name ~= "" then return NS.Resolve(name) end
end

-- Ours changed: tell Gargul (it announces a new disenchanter in group chat itself).
function NS.PushDisenchanter(name)
    local g = GL()
    local pm = g and g.PackMule
    if not (NS.db.gargulDE and type(pm) == "table") then return end
    if name then
        if NS.GargulDisenchanter() ~= name and type(pm.setDisenchanter) == "function" then
            pcall(pm.setDisenchanter, pm, name)
        end
    elseif type(pm.clearDisenchanter) == "function" then
        pcall(pm.clearDisenchanter, pm)
    end
end

-- Gargul's changed (/gl sd, or its "who is your disenchanter?" box): take it over.
local lastSeen
function NS.PullDisenchanter()
    if not (NS.db and NS.db.gargulDE) then return end
    local name = NS.GargulDisenchanter()
    if name == lastSeen then return end
    lastSeen = name
    if name and NS.ActiveGroup().de ~= name then
        NS.SetRole("de", name, true)
        NS.Print("disenchanter for " .. NS.ActiveGroup().name .. " is now " .. name .. " (from Gargul).")
    end
end

---------------------------------------------------------
--  SECTION: Awards
---------------------------------------------------------
local function Note(entry)
    local parts = {}
    if entry.OS then parts[#parts + 1] = "off spec" end
    if entry.SR then parts[#parts + 1] = "soft reserved" end
    if entry.PL then parts[#parts + 1] = "prio list" end
    if entry.WL then parts[#parts + 1] = "wish list" end
    if entry.LC then parts[#parts + 1] = "loot council" end
    if tonumber(entry.GDKPCost) and tonumber(entry.GDKPCost) > 0 then parts[#parts + 1] = entry.GDKPCost .. "g" end
    if tonumber(entry.BRCost) and tonumber(entry.BRCost) > 0 then parts[#parts + 1] = entry.BRCost .. " points" end
    if entry.isBonusLoot then parts[#parts + 1] = "bonus roll" end
    return #parts > 0 and table.concat(parts, ", ") or nil
end

local function FromEntry(entry)
    if type(entry) ~= "table" or not entry.checksum then return nil end
    local item = tonumber(entry.itemID) or NS.ItemID(entry.itemLink)
    if not item or type(entry.awardedTo) ~= "string" then return nil end
    local a = { gl = entry.checksum, item = item, by = NS.Resolve(entry.awardedBy), note = Note(entry),
        link = type(entry.itemLink) == "string" and entry.itemLink or nil, received = entry.received and true or false,
        os = entry.OS and true or nil }
    if entry.awardedTo == DisenchantMark() then
        a.de = true
        a.to = NS.ActiveGroup().de or NS.GargulDisenchanter() or "Disenchanted"
    else
        a.to = NS.Resolve(entry.awardedTo)
    end
    for _, roll in ipairs(type(entry.Rolls) == "table" and entry.Rolls or {}) do
        if type(roll) == "table" and NS.Resolve(roll.player) == a.to and tonumber(roll.amount) then
            a.roll = tonumber(roll.amount)
        end
    end
    return a
end

local hooked = false
local function Hook()
    if hooked or not NS.HasGargul() then return hooked end
    local events = GL().Events
    local function Listen(id, event, fn)
        return events:register(id, event, function(_, entry)
            local ok, err = pcall(fn, entry)
            if not ok then NS.gargulError = tostring(err) end
        end)
    end
    local ok = pcall(function()
        Listen("LootLedgerAwarded", "GL.ITEM_AWARDED", function(entry)
            NS.PullDisenchanter()
            local a = FromEntry(entry)
            if a then NS.GargulAward(a) end
        end)
        Listen("LootLedgerEdited", "GL.ITEM_AWARD_EDITED", function(entry)
            local a = FromEntry(entry)
            if a then NS.GargulAward(a) end
        end)
        Listen("LootLedgerUnawarded", "GL.ITEM_UNAWARDED", function(entry)
            if type(entry) == "table" and entry.checksum then NS.GargulUnaward(entry.checksum) end
        end)
    end)
    hooked = ok
    return hooked
end

NS.onLoad[#NS.onLoad + 1] = function()
    local f = CreateFrame("Frame")
    f:RegisterEvent("PLAYER_LOGIN")
    f:SetScript("OnEvent", function()
        -- Gargul finishes setting itself up around login; try again shortly after if it wasn't ready.
        if not Hook() then C_Timer.After(5, Hook) end
    end)
end
