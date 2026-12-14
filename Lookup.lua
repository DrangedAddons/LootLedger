---------------------------------------------------------
--  LootLedger - which boss drops an item, from loot databases
--  Author: Dranged
---------------------------------------------------------
-- When this character didn't see a drop on its corpse, the item itself can say
-- where it came from. Three addons that carry loot lists are asked, in this
-- order, and the first one that has an answer is believed:
--   1. Dungeon Journal (ForeverDungeonJournal): made for WoW Forever, loot per
--      boss and per dungeon's trash
--   2. Questie's database: the creatures that drop an item
--   3. ItemTree: Classic Era boss loot, only if its data is already loaded
-- Each is read where it stands, at the time of the drop; nothing is copied out
-- of them and none of them is needed. An answer only ever names a boss this
-- session has seen die.
local ADDON, NS = ...
local Plain = NS.Plain

local function NpcOf(guid)
    if type(guid) ~= "string" then return nil end
    return tonumber((guid:match("^%a+%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")))
end
NS.NpcOf = NpcOf

-- The game's name for a fight can carry a title that the creature's own name
-- and the loot lists leave out: the fight "Bandalar, Summit Guardian" is the
-- creature, and Dungeon Journal's boss, "Bandalar". A name counts as written
-- and as what stands before its first comma.
local function Short(low)
    local s = low:match("^(.-),%s")
    return s and s ~= "" and s or nil
end

-- t[name] in a table keyed by lowercase names, for either form of the name.
local function Named(t, name)
    if type(name) ~= "string" then return nil end
    local low = name:lower()
    local v = t[low]
    if v == nil then
        local s = Short(low)
        if s then v = t[s] end
    end
    return v
end
NS.Named = Named

-- How the session's bosses can be recognised: by creature ID (everything that
-- died during the encounter) and by name.
local function Identities(run)
    local npcs, names = {}, {}
    for i, b in ipairs(run.bosses) do
        if type(b.name) == "string" then names[b.name:lower()] = i end
    end
    -- without its title too, unless that is another boss's whole name
    for i, b in ipairs(run.bosses) do
        local s = type(b.name) == "string" and Short(b.name:lower())
        if s and names[s] == nil then names[s] = i end
    end
    for guid, i in pairs(run.guids or {}) do
        local id = NpcOf(guid)
        if id and run.bosses[i] then npcs[id] = i end
    end
    return npcs, names
end

-- The session's boss that has a creature's name: the corpse "Bandalar" for the
-- kill "Bandalar, Summit Guardian".
function NS.BossNamed(run, name)
    if not run or type(name) ~= "string" or name == "" then return nil end
    local _, names = Identities(run)
    return Named(names, name)
end

-- Of several bosses that drop the item, the one that died last.
local function Latest(run, set)
    local best, n = nil, 0
    for i in pairs(set) do
        n = n + 1
        if not best or (run.bosses[i].t or 0) > (run.bosses[best].t or 0) then best = i end
    end
    return best, n
end

---------------------------------------------------------
--  SECTION: Bosses the game has no encounter for
---------------------------------------------------------
-- A session's bosses are the game's encounters: the game says when one starts
-- and ends. Dungeon Journal lists more bosses than the game has encounters
-- for, and they are of two kinds.
--
-- 1. A boss that is part of another boss's fight, with a loot list of its own:
--    Gyth under Warchief Rend Blackhand. Its drops belong under that boss.
--    Where Dungeon Journal says so in its data, that is read from it: an
--    encounter's "also" (Gyth), a boss's fightGroup (the Ring of Law's six
--    challengers). Where it only says so in the boss's description, the pair
--    is written here, against the game's name for the encounter:
--      Ruuzlu: "Fought together with Chief Ukorz Sandscalp"
--      Ogom the Wretched: "Fights beside Jammal'an the Prophet" (one of the
--        game's own names for that encounter is "Jammal'an and Ogom")
--      Scarlet Commander Mograine: "Whitemane comes to raise him when he falls"
--      Sneed's Shredder: the machine Sneed drives; the game's encounter is Sneed
-- 2. A boss with no fight of the game's at all: one summoned for a quest
--    (Isalien, Mor Grayhoof, Jarien and Sothos, Theldren), a rare spawn. The
--    death of its creature is the kill (Capture.lua).
-- Found by comparing Dungeon Journal's lists with the game's encounter table
-- (DungeonEncounter, build 1.60.1.71309) on 2026-12-07.
local PART_OF = {
    ["ruuzlu"] = { "Chief Ukorz Sandscalp" },
    ["ogom the wretched"] = { "Jammal'an the Prophet", "Jammal'an and Ogom" },
    ["scarlet commander mograine"] = { "High Inquisitor Whitemane" },
    ["sneed's shredder"] = { "Sneed" },
}

local function SameInstance(dungeon, inst)
    local d, i = dungeon:lower(), type(inst) == "string" and inst:lower() or ""
    return i ~= "" and (d == i or d:find(i, 1, true) ~= nil or i:find(d, 1, true) ~= nil)
end

-- extras: every boss Dungeon Journal lists, with what the above needs.
--   own      the game has an encounter of its name, or the Journal's table has
--   partOf   { lowercase encounter name = true } of the fights it is part of
--   partIds  { encounter id = true } of the same, where the Journal gives IDs
--   group    the boss its kill is filed as: the Journal's parent for a set of
--            small bosses (Sunken Temple's Altar Bosses)
local extras
local function Extras()
    local F = rawget(_G, "ForeverDungeonJournal_NS")
    if type(F) ~= "table" or type(F.DB) ~= "table" then return nil end
    if extras and extras.db == F.DB and extras.runlog == F.RUNLOG_ENCOUNTERS and extras.game == NS.ENCOUNTERS then return extras end
    local covered, alsoOf = {}, {}
    if type(F.RUNLOG_ENCOUNTERS) == "table" then
        for id, row in pairs(F.RUNLOG_ENCOUNTERS) do
            if type(row) == "table" and type(row[1]) == "string" and type(row[2]) == "string" then
                covered[row[1] .. "\0" .. row[2]:lower()] = true
                for _, a in ipairs(type(row.also) == "table" and row.also or {}) do
                    if type(a) == "string" then
                        local key = row[1] .. "\0" .. a:lower()
                        alsoOf[key] = alsoOf[key] or {}
                        table.insert(alsoOf[key], { id = id, name = row[2]:lower() })
                    end
                end
            end
        end
    end
    local game = {}
    for _, rows in pairs(NS.ENCOUNTERS or {}) do
        for _, r in ipairs(rows) do
            if type(r[2]) == "string" then
                local low = r[2]:lower()
                game[low] = true
                if Short(low) then game[Short(low)] = true end
            end
        end
    end
    local byNpc, byName, list = {}, {}, {}
    for dungeon, d in pairs(F.DB) do
        if type(dungeon) == "string" and type(d) == "table" and type(d.bosses) == "table" then
            for order, boss in ipairs(d.bosses) do
                if type(boss) == "table" and type(boss.name) == "string" and not boss.trash and not boss.runLogHidden then
                    local low = boss.name:lower()
                    local e = { dungeon = dungeon, name = boss.name, order = order, npc = tonumber(boss.npcID),
                        rare = boss.rare and true or nil, label = type(boss.rareLabel) == "string" and boss.rareLabel or nil,
                        group = type(boss.childOf) == "string" and boss.childOf or nil }
                    e.own = Named(game, low) or covered[dungeon .. "\0" .. low] or false
                    local function Part(name, id)
                        e.partOf, e.partIds = e.partOf or {}, e.partIds or {}
                        e.partOf[name:lower()] = true
                        if id then e.partIds[id] = true end
                    end
                    if not e.own then
                        for _, a in ipairs(alsoOf[dungeon .. "\0" .. low] or {}) do Part(a.name, a.id) end
                        if type(boss.fightGroup) == "string" then Part(boss.fightGroup) end
                        for _, name in ipairs(PART_OF[low] or {}) do Part(name) end
                    end
                    if e.npc then byNpc[e.npc] = e end
                    if tonumber(boss.pairNpcID) then byNpc[tonumber(boss.pairNpcID)] = e end
                    byName[low] = byName[low] or {}
                    table.insert(byName[low], e)
                    list[#list + 1] = e
                end
            end
        end
    end
    extras = { db = F.DB, runlog = F.RUNLOG_ENCOUNTERS, game = NS.ENCOUNTERS, byNpc = byNpc, byName = byName, list = list }
    return extras
end

local function ExtraOf(npc, name, inst)
    local x = Extras()
    if not x then return nil end
    local e = npc and x.byNpc[npc]
    if e then return e end
    local list = Named(x.byName, name)
    if not list then return nil end
    for _, cand in ipairs(list) do
        if SameInstance(cand.dungeon, inst) then return cand end
    end
    return #list == 1 and list[1] or nil
end

-- The session's boss whose fight a creature is part of: Gyth's creature gives
-- Warchief Rend Blackhand's index. nil for a creature that isn't such a part,
-- and while that boss hasn't been killed.
function NS.PartOfBoss(run, npc, name)
    local e = run and ExtraOf(npc, name, run.inst)
    if not (e and e.partOf) then return nil end
    for i, b in ipairs(run.bosses) do
        if (b.id and e.partIds[b.id]) or Named(e.partOf, b.name) then return i end
    end
    return nil
end

-- A creature whose death is a boss kill of its own, the game having no
-- encounter for it: the name to file the kill under, whether Dungeon Journal
-- calls it rare. nil for any other creature. By the creature's ID alone: the
-- game's name for an instance isn't always the Journal's.
function NS.LoneBoss(npc)
    local e = ExtraOf(npc)
    if not e or e.own or e.partOf then return nil end
    return e.group or e.name, e.rare or false
end

-- The bosses of an instance that are fought only for a quest and that the
-- game has no encounter for: listed with the instance's bosses, killed or not,
-- the way the game's own table lists Kormok and Lord Valthalak.
-- { { name, order, label } }, in Dungeon Journal's order.
function NS.EventBosses(inst)
    local x = Extras()
    local out = {}
    for _, e in ipairs(x and x.list or {}) do
        if e.label and not e.own and not e.partOf and not e.group and SameInstance(e.dungeon, inst) then
            out[#out + 1] = { name = e.name, order = e.order, label = e.label, dungeon = e.dungeon }
        end
    end
    table.sort(out, function(a, b)
        if a.dungeon ~= b.dungeon then return a.dungeon < b.dungeon end
        return a.order < b.order
    end)
    return out
end

-- What Dungeon Journal calls a boss that it marks as rare for another reason
-- than being a rare spawn: "0.5 Quest Event". nil for a plain one.
function NS.BossLabel(inst, name)
    local e = ExtraOf(nil, name, inst)
    return e and e.label or nil
end

---------------------------------------------------------
--  SECTION: Dungeon Journal
---------------------------------------------------------
-- { db = the table it was built from, items = { [itemID] = { entry } },
--   bosses = { entry } (not the trash lists), byNpc = { [creature ID] = { entry } } }
-- entry: { dungeon, name, trash, npc, npcs = { creature IDs }, names = { lowercase } }
local journal

local function JournalIndex()
    local F = rawget(_G, "ForeverDungeonJournal_NS")
    if type(F) ~= "table" or type(F.DB) ~= "table" then return nil end
    if journal and journal.db == F.DB then return journal, F end
    local items, bosses, byNpc = {}, {}, {}
    for dungeonName, d in pairs(F.DB) do
        if type(dungeonName) == "string" and type(d) == "table" and type(d.bosses) == "table" then
            local shared = type(F.SHARED_BY_BOSS) == "table" and F.SHARED_BY_BOSS[dungeonName]
            for _, boss in ipairs(d.bosses) do
                if type(boss) == "table" and type(boss.name) == "string" then
                    local entry = { dungeon = dungeonName, name = boss.name, trash = boss.trash and true or nil,
                        npc = tonumber(boss.npcID), npcs = {}, names = { boss.name:lower() } }
                    -- its creature, a second one that is the same boss (Jarien and
                    -- Sothos), the members of a council
                    local function Npc(id)
                        id = tonumber(id)
                        if not id or entry.trash then return end
                        entry.npcs[#entry.npcs + 1] = id
                        byNpc[id] = byNpc[id] or {}
                        table.insert(byNpc[id], entry)
                    end
                    Npc(boss.npcID)
                    Npc(boss.pairNpcID)
                    if type(boss.groupNpcIDs) == "table" then
                        for _, id in ipairs(boss.groupNpcIDs) do Npc(id) end
                    end
                    if not entry.trash then bosses[#bosses + 1] = entry end
                    if type(boss.aliases) == "table" then
                        for _, a in ipairs(boss.aliases) do
                            if type(a) == "string" then entry.names[#entry.names + 1] = a:lower() end
                        end
                    end
                    local function Take(list)
                        if type(list) ~= "table" then return end
                        for _, it in ipairs(list) do
                            local id = type(it) == "table" and tonumber(it[1])
                            if id then
                                items[id] = items[id] or {}
                                table.insert(items[id], entry)
                            end
                        end
                    end
                    Take(boss.loot)
                    Take(type(shared) == "table" and shared[boss.name] or nil)
                end
            end
        end
    end
    journal = { db = F.DB, items = items, bosses = bosses, byNpc = byNpc }
    return journal, F
end

-- The session's kills by the Journal's own table of encounter IDs:
-- { "dungeon\0boss name" = index in run.bosses }
local function ByEncounter(run, F)
    local out = {}
    if type(F.RUNLOG_ENCOUNTERS) == "table" then
        for i, b in ipairs(run.bosses) do
            local row = b.id and F.RUNLOG_ENCOUNTERS[b.id]
            if type(row) == "table" and type(row[2]) == "string" then out[row[1] .. "\0" .. row[2]] = i end
        end
    end
    return out
end

-- The session's kill that a boss of the Journal's is: by that table, by a
-- creature seen for the kill, by name.
local function Direct(entry, byEncounter, npcs, names)
    local i = byEncounter[entry.dungeon .. "\0" .. entry.name]
    for _, id in ipairs(entry.npcs) do i = i or npcs[id] end
    for _, n in ipairs(entry.names) do i = i or Named(names, n) end
    return i
end

local function FromJournal(run, itemID, npcs, names)
    local index, F = JournalIndex()
    local entries = index and index.items[itemID]
    if not entries then return nil end
    local byEncounter = ByEncounter(run, F)
    local inst = type(run.inst) == "string" and run.inst:lower() or ""
    local hits, trash = {}, false
    for _, entry in ipairs(entries) do
        local i = Direct(entry, byEncounter, npcs, names)
        -- a boss that is part of another's fight: its loot is that boss's
        if not i and not entry.trash then i = NS.PartOfBoss(run, entry.npc, entry.name) end
        if entry.trash then
            -- a dungeon's trash list counts when the dungeon is this instance:
            -- "Upper Blackrock Spire" for the game's "Blackrock Spire"
            local d = entry.dungeon:lower()
            if inst ~= "" and (d == inst or d:find(inst, 1, true) or inst:find(d, 1, true)) then trash = true end
        elseif i then
            hits[i] = true
        end
    end
    local best, n = Latest(run, hits)
    if best then return "boss", best, n > 1 end
    if trash then return "trash" end
    return nil
end

-- A corpse's creature against the Journal's boss lists. No creature's death is
-- reported to an addon on WoW Forever, so a corpse says whose it is this way.
--   index        the session's kill it is
--   nil, true    a boss of the Journal's under a name the game has no fight of,
--                and not part of another boss's fight: the kill is under another
--                name, or the game has no encounter for it
--   nil, false   a boss of the Journal's that the session has no kill for
--   nil          not a boss the Journal lists
function NS.BossOfCreature(run, npc)
    local index, F = JournalIndex()
    local list = index and npc and index.byNpc[npc]
    if not (list and run) then return nil end
    local npcs, names = Identities(run)
    local byEncounter = ByEncounter(run, F)
    for _, entry in ipairs(list) do
        local i = Direct(entry, byEncounter, npcs, names)
        if i then return i end
    end
    local x = ExtraOf(npc)
    return nil, (x and not x.own and not x.partOf) or false
end

-- The newest kill of the session's own instance that the Journal has no boss
-- for (not by its encounter, not by name) and that no corpse has been kept
-- for. A fight the game calls something else than the Journal calls its boss
-- ("Sylvestris and Stormwraith" for "Sylvestris Dusksong") is such a kill
-- until the boss's corpse has been opened.
function NS.UnlistedKill(run)
    local index, F = JournalIndex()
    if not (index and run) then return nil end
    local npcs, names = Identities(run)
    local byEncounter = ByEncounter(run, F)
    local listed = {}
    for _, entry in ipairs(index.bosses) do
        local i = Direct(entry, byEncounter, npcs, names)
        if i then listed[i] = true end
    end
    for guid, i in pairs(run.guids or {}) do
        if NpcOf(guid) then listed[i] = true end
    end
    for i = #run.bosses, 1, -1 do
        local b = run.bosses[i]
        if not listed[i] and not b.lone and not b.inst then return i end
    end
    return nil
end

---------------------------------------------------------
--  SECTION: Questie and ItemTree: creatures that drop the item
---------------------------------------------------------
local WORLD_DROP = 15 -- more droppers than this is a world drop, not somebody's own loot

local function ByCreatures(run, ids, npcs, names, nameOf)
    local hits, count = {}, 0
    for _, id in ipairs(ids) do
        id = tonumber(id)
        if id then
            count = count + 1
            local i = npcs[id]
            if not i and nameOf and count <= WORLD_DROP then
                local name = nameOf(id)
                i = Named(names, name)
            end
            if i then hits[i] = true end
        end
    end
    local best, n = Latest(run, hits)
    if best then return "boss", best, n > 1 end
    if count > WORLD_DROP then return "trash" end
    return nil
end

local function FromQuestie(run, itemID, npcs, names)
    local loader = rawget(_G, "QuestieLoader")
    if type(loader) ~= "table" or type(loader.ImportModule) ~= "function" then return nil end
    local okM, q = pcall(loader.ImportModule, loader, "QuestieDB")
    if not (okM and type(q) == "table" and type(q.QueryItemSingle) == "function") then return nil end
    local ok, ids = pcall(q.QueryItemSingle, itemID, "npcDrops")
    if not ok or type(ids) ~= "table" or #ids == 0 then return nil end
    local function NameOf(id)
        if type(q.QueryNPCSingle) ~= "function" then return nil end
        local okN, name = pcall(q.QueryNPCSingle, id, "name")
        return okN and name or nil
    end
    return ByCreatures(run, ids, npcs, names, NameOf)
end

local function FromItemTree(run, itemID, npcs, names)
    local T = rawget(_G, "ItemTree")
    if type(T) ~= "table" or type(T.BossLoot) ~= "table" or type(T.Graph) ~= "table" or type(T.Edges) ~= "table" then return nil end
    -- Its item data is a large load-on-demand addon. It is only used once ItemTree
    -- has loaded it itself: loading it here would freeze the game mid-raid.
    local loaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
    if type(loaded) == "function" then
        local okL, yes = pcall(loaded, "ItemTree_Data")
        if not (okL and yes) then return nil end
    end
    if type(T.BossLoot.EdgesFor) ~= "function" or type(T.Graph.Key) ~= "function" or type(T.Graph.Parse) ~= "function" then return nil end
    local okK, key = pcall(T.Graph.Key, "item", itemID)
    if not okK then return nil end
    local okE, edges = pcall(T.BossLoot.EdgesFor, key, T.Edges.UP)
    if not okE or type(edges) ~= "table" or #edges == 0 then return nil end
    local ids = {}
    for _, edge in ipairs(edges) do
        local okP, kind, id = pcall(T.Graph.Parse, type(edge) == "table" and edge.target or nil)
        if okP and kind == "npc" and type(id) == "number" then ids[#ids + 1] = id end
    end
    return ByCreatures(run, ids, npcs, names, nil)
end

---------------------------------------------------------
--  SECTION: The lookup
---------------------------------------------------------
NS.LOOT_SOURCES = {
    { name = "Dungeon Journal", fn = FromJournal },
    { name = "Questie", fn = FromQuestie },
    { name = "ItemTree", fn = FromItemTree },
}

-- "boss", index, source name, several (more than one killed boss drops it)
-- "trash", nil, source name
-- nil when no database knows.
function NS.LookUp(run, itemID)
    if not (run and itemID and NS.db and NS.db.lootDB) then return nil end
    local npcs, names = Identities(run)
    for _, source in ipairs(NS.LOOT_SOURCES) do
        local ok, kind, index, several = pcall(source.fn, run, itemID, npcs, names)
        if not ok then
            NS.lookupError = source.name .. ": " .. tostring(kind)
        elseif kind == "boss" and run.bosses[index] then
            return "boss", index, source.name, several or nil
        elseif kind == "trash" then
            return "trash", nil, source.name
        end
    end
    return nil
end

-- Which of the three are there to be asked right now, for the settings window.
function NS.LootSourcesText()
    local have = {}
    if JournalIndex() then have[#have + 1] = "Dungeon Journal" end
    local loader = rawget(_G, "QuestieLoader")
    if type(loader) == "table" and type(loader.ImportModule) == "function" then have[#have + 1] = "Questie" end
    if type(rawget(_G, "ItemTree")) == "table" then have[#have + 1] = "ItemTree" end
    if #have == 0 then return "none of them is installed" end
    return "found: " .. table.concat(have, ", ")
end
