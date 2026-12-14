---------------------------------------------------------
--  LootLedger - boss portraits
--  Author: Dranged
---------------------------------------------------------
-- The grid heads a boss's column with the boss's face; the name is in the
-- tooltip. The game draws a portrait from a creature's display
-- (SetPortraitTextureFromCreatureDisplayID), so two things are found for each
-- boss, both while the game runs:
--   1. its creature ID: Dungeon Journal's boss list when it has the boss, else
--      what died during the encounter (the only creature, or the one Questie's
--      database gives the boss's name)
--   2. that creature's display: Dungeon Journal's when it carries one, else a
--      hidden model is given the creature and asked what it is showing
--      A boss the client has never met is asked of the server first.
-- Displays found are kept (db.displays) until the game's build changes.
-- Nothing here is a list of bosses: a boss neither step finds keeps its name
-- as the column's heading.
-- The same Dungeon Journal entry says which part of an instance a boss is in
-- (Lower or Upper Blackrock Spire): NS.BossWing, for the grid's brackets.
local ADDON, NS = ...

local db

local function Works()
    return type(SetPortraitTextureFromCreatureDisplayID) == "function"
end

---------------------------------------------------------
--  SECTION: The boss's creature
---------------------------------------------------------
local journal -- { db = the table it was built from, byKey = { "dungeon\0boss" = entry }, byName = { name = { entry } } }

local function Journal()
    local F = rawget(_G, "ForeverDungeonJournal_NS")
    if type(F) ~= "table" or type(F.DB) ~= "table" then return nil end
    if journal and journal.db == F.DB then return journal, F end
    local byKey, byName = {}, {}
    local function Name(name, entry)
        name = name:lower()
        byName[name] = byName[name] or {}
        table.insert(byName[name], entry)
    end
    for dungeon, d in pairs(F.DB) do
        if type(dungeon) == "string" and type(d) == "table" and type(d.bosses) == "table" then
            for _, boss in ipairs(d.bosses) do
                if type(boss) == "table" and type(boss.name) == "string" and not boss.trash and tonumber(boss.npcID) then
                    local entry = { dungeon = dungeon:lower(), wing = dungeon, npc = tonumber(boss.npcID), display = tonumber(boss.displayID),
                        rare = boss.rare and true or nil }
                    byKey[dungeon .. "\0" .. boss.name] = entry
                    Name(boss.name, entry)
                    if type(boss.aliases) == "table" then
                        for _, a in ipairs(boss.aliases) do
                            if type(a) == "string" and a:lower() ~= boss.name:lower() then Name(a, entry) end
                        end
                    end
                end
            end
        end
    end
    journal = { db = F.DB, byKey = byKey, byName = byName }
    return journal, F
end

-- Dungeon Journal's entry for a boss: by the encounter's ID (its own table of
-- those), else by name, in this instance when the name is in several. The
-- game's name may carry a title the Journal's doesn't (NS.Named, Lookup.lua).
local function FromJournal(run, b)
    local index, F = Journal()
    if not index then return nil end
    local row = b.id and type(F.RUNLOG_ENCOUNTERS) == "table" and F.RUNLOG_ENCOUNTERS[b.id]
    if type(row) == "table" and type(row[1]) == "string" and type(row[2]) == "string" then
        local entry = index.byKey[row[1] .. "\0" .. row[2]]
        if entry then return entry end
    end
    local list = NS.Named(index.byName, b.name)
    if not list then return nil end
    -- a boss of a session combined from several instances carries its own
    local inst = b.inst or run.inst
    inst = type(inst) == "string" and inst:lower() or ""
    if inst ~= "" then
        for _, e in ipairs(list) do
            if e.dungeon == inst or e.dungeon:find(inst, 1, true) or inst:find(e.dungeon, 1, true) then return e end
        end
    end
    return #list == 1 and list[1] or nil
end

-- From the session itself: the creatures seen in the encounter (the game's
-- boss units at its start, and whatever died during it).
local function FromEncounter(run, index, b)
    local ids, n = {}, 0
    for guid, i in pairs(run.guids or {}) do
        local id = i == index and NS.NpcOf(guid)
        if id and not ids[id] then
            ids[id] = true
            n = n + 1
        end
    end
    if n == 0 then return nil end
    if n == 1 then return (next(ids)) end
    -- several kinds of creature: the one that has the boss's name
    local loader = rawget(_G, "QuestieLoader")
    if type(b.name) ~= "string" or type(loader) ~= "table" or type(loader.ImportModule) ~= "function" then return nil end
    local okM, q = pcall(loader.ImportModule, loader, "QuestieDB")
    if not (okM and type(q) == "table" and type(q.QueryNPCSingle) == "function") then return nil end
    local want = b.name:lower()
    for id in pairs(ids) do
        local ok, name = pcall(q.QueryNPCSingle, id, "name")
        if ok and type(name) == "string" and name:lower() == want then return id end
    end
    return nil
end

-- The creature ID of a session's boss, and its display when Dungeon Journal
-- carries one. nil when it isn't known.
function NS.BossNpc(run, index)
    local b = run and run.bosses and run.bosses[index]
    if not b then return nil end
    local entry = FromJournal(run, b)
    if entry then return entry.npc, entry.display end
    return FromEncounter(run, index, b)
end

-- Whether a session's boss is a rare spawn: the game said so about the boss
-- when it was fought (b.rare, Capture.lua), else Dungeon Journal lists it as one.
function NS.BossRare(run, index)
    local b = run and run.bosses and run.bosses[index]
    if not b then return false end
    if b.rare then return true end
    local entry = FromJournal(run, b)
    return (entry and entry.rare) or false
end

-- The same for a boss that wasn't killed.
function NS.RareOf(inst, b)
    local entry = b and FromJournal({ inst = inst }, b)
    return (entry and entry.rare) or false
end

---------------------------------------------------------
--  SECTION: The part of the instance a boss is in
---------------------------------------------------------
-- The game calls Lower and Upper Blackrock Spire one instance; Dungeon Journal
-- lists them as two dungeons, each with its bosses. That listing is where a
-- boss's part ("wing") comes from: the name of the Journal dungeon the boss is
-- under. nil without Dungeon Journal, or for a boss it doesn't have.
function NS.BossWing(run, index)
    local b = run and run.bosses and run.bosses[index]
    local entry = b and FromJournal(run, b)
    return entry and entry.wing or nil
end

-- The same for a boss that isn't a kill of a session: one of an instance's
-- listed bosses ({ id, name }), for the grid's "not killed" columns.
function NS.WingOf(inst, b)
    local entry = b and FromJournal({ inst = inst }, b)
    return entry and entry.wing or nil
end

-- A short heading for a wing: the first of the Journal's own short names for it
-- ("LBRS"), else its name without the instance's ("Lower"), else its name.
function NS.WingLabel(wing, inst)
    local F = rawget(_G, "ForeverDungeonJournal_NS")
    local short = type(F) == "table" and type(F.DUNGEON_SEARCH_ALIASES) == "table" and F.DUNGEON_SEARCH_ALIASES[wing]
    if type(short) == "table" and type(short[1]) == "string" and short[1] ~= "" then return short[1]:upper() end
    if type(inst) == "string" and inst ~= "" then
        local from, to = wing:lower():find(inst:lower(), 1, true)
        if from then
            local rest = strtrim((wing:sub(1, from - 1) .. wing:sub(to + 1)):gsub("^[%s:%-]+", ""):gsub("[%s:%-]+$", ""))
            if rest ~= "" then return rest end
        end
    end
    return wing
end

---------------------------------------------------------
--  SECTION: The creature's display
---------------------------------------------------------
-- One hidden model, one creature at a time: SetCreature, then GetDisplayInfo
-- once the model has loaded. Not during combat.
-- The client can only show a creature it knows, and it knows one once the
-- server has told it about it: when the creature was seen in the world, or
-- when it was asked for. A tooltip for the creature's link asks, the way the
-- game does for a creature linked in chat. So a boss that was never met is
-- asked for first, and its model is tried when the answer is in.
local model, current
local queue, queued, tries = {}, {}, {}
local Next
local askTip
local askNoUse -- a creature's model loaded although the tooltip never knew it: don't wait on the tooltip

-- True once the client knows the creature (the tooltip has its name). Asking
-- is what makes the client fetch it, so the first call for a stranger is false.
local function Known(npc)
    local link = ("unit:Creature-0-0-0-0-%d-0000000000"):format(npc)
    local text
    if C_TooltipInfo and C_TooltipInfo.GetHyperlink then
        local ok, data = pcall(C_TooltipInfo.GetHyperlink, link)
        local line = ok and type(data) == "table" and type(data.lines) == "table" and data.lines[1]
        text = type(line) == "table" and NS.Plain(line.leftText) or nil
    else
        if askTip == nil then
            local ok, tip = pcall(CreateFrame, "GameTooltip", "LootLedgerAskTip", UIParent, "GameTooltipTemplate")
            askTip = ok and tip or false
        end
        if not askTip then return false end
        local ok = pcall(function()
            askTip:SetOwner(UIParent, "ANCHOR_NONE")
            askTip:SetHyperlink(link)
        end)
        local left = ok and rawget(_G, "LootLedgerAskTipTextLeft1")
        text = left and left.GetText and NS.Plain(left:GetText()) or nil
        pcall(askTip.Hide, askTip)
    end
    return type(text) == "string" and text ~= ""
end

local function Finish(req, display)
    if current ~= req then return end
    current = nil
    queued[req.npc] = nil
    model:SetScript("OnModelLoaded", nil)
    if model.ClearModel then pcall(model.ClearModel, model) end
    model:Hide()
    if display then
        if req.stranger then askNoUse = true end
        db.displays[req.npc] = display
        NS.Changed()
    else
        tries[req.npc] = (tries[req.npc] or 0) + 1
    end
    Next()
end

local function Poll(req)
    C_Timer.After(0.1, function()
        if current ~= req then return end
        req.polls = req.polls + 1
        local ok, display = pcall(model.GetDisplayInfo, model)
        if ok and type(display) == "number" and display > 0 and (req.loaded or display ~= req.before) then
            Finish(req, display)
        elseif req.polls >= 30 then
            Finish(req, nil)
        else
            Poll(req)
        end
    end)
end

Next = function()
    if current or #queue == 0 then return end
    if InCombatLockdown and InCombatLockdown() then return end -- picked up again when combat ends
    local npc = table.remove(queue, 1)
    if not model then
        model = CreateFrame("PlayerModel", nil, UIParent)
        model:SetSize(1, 1)
        model:SetPoint("CENTER")
        model:SetAlpha(0)
    end
    local req = { npc = npc, polls = 0 }
    current = req
    model:Show()
    if model.ClearModel then pcall(model.ClearModel, model) end
    -- what it shows before: a model that didn't clear must not answer for the new creature
    local okB, before = pcall(model.GetDisplayInfo, model)
    req.before = okB and type(before) == "number" and before > 0 and before or nil
    model:SetScript("OnModelLoaded", function()
        if current == req then req.loaded = true end
    end)
    -- a creature the client doesn't know yet: give the server up to two seconds
    -- to answer, then try the model whatever came back
    local waits = 0
    local function Go()
        if current ~= req then return end
        local known = askNoUse or Known(npc)
        if not known and waits < 8 then
            waits = waits + 1
            C_Timer.After(0.25, Go)
            return
        end
        req.stranger = not known
        if not pcall(model.SetCreature, model, npc) then
            Finish(req, nil)
            return
        end
        Poll(req)
    end
    Go()
end

local waiter = CreateFrame("Frame")
waiter:RegisterEvent("PLAYER_REGEN_ENABLED")
waiter:SetScript("OnEvent", function() Next() end)

-- A creature's display, or nil while it isn't known yet: then it is looked up,
-- and everything redraws when it is found. Three failed tries and it is left
-- alone until the next login.
function NS.CreatureDisplay(npc)
    if type(npc) ~= "number" then return nil end
    local display = db.displays[npc]
    if display then return display end
    -- Dungeon Journal keeps what it found the same way
    local saved = rawget(_G, "ForeverDungeonJournalDB")
    display = type(saved) == "table" and type(saved.displayIDs) == "table" and tonumber(saved.displayIDs[npc]) or nil
    if display and display > 0 then
        db.displays[npc] = display
        return display
    end
    if not queued[npc] and (tries[npc] or 0) < 3 then
        queued[npc] = true
        queue[#queue + 1] = npc
        -- ask for it now: the answers for a whole row of bosses come in together
        if not askNoUse then Known(npc) end
        Next()
    end
    return nil
end

---------------------------------------------------------
--  SECTION: Drawing
---------------------------------------------------------
-- What a boss's portrait is drawn from (a display ID), or nil when there is
-- none to show (yet) or portraits are switched off: the grid shows the name.
function NS.BossFace(run, index)
    if not (db and db.portraits and Works()) then return nil end
    local npc, display = NS.BossNpc(run, index)
    return display or (npc and NS.CreatureDisplay(npc)) or nil
end

-- The same for a boss that wasn't killed: Dungeon Journal's entry is all there is.
function NS.FaceOf(inst, b)
    if not (db and db.portraits and Works()) then return nil end
    local entry = b and FromJournal({ inst = inst }, b)
    if not entry then return nil end
    return entry.display or NS.CreatureDisplay(entry.npc) or nil
end

-- Draws it on a texture. False when the game drew nothing.
function NS.DrawFace(tex, display)
    if not Works() then return false end
    if tex.faceOf == display then return true end
    local ok = pcall(SetPortraitTextureFromCreatureDisplayID, tex, display)
    local drawn = ok and tex:GetTexture()
    if not drawn or drawn == 0 or drawn == "" then
        tex.faceOf = nil
        return false
    end
    tex.faceOf = display
    return true
end

table.insert(NS.onLoad, function()
    db = NS.db
    -- a patch can give a creature another look: start over on a new build
    local build = GetBuildInfo and tostring((select(2, GetBuildInfo()))) or ""
    if type(db.displays) ~= "table" or db.displaysBuild ~= build then
        db.displays, db.displaysBuild = {}, build
    end
end)
