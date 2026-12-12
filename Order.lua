---------------------------------------------------------
--  LootLedger - the order of a session's bosses
--  Author: Dranged
---------------------------------------------------------
-- A session's bosses are shown in the instance's own order, whatever order
-- they were killed in, and the ones not killed are shown too. The order is the
-- game's: its table of encounters (Encounters.lua, generated), keyed by the
-- same encounter IDs a session records.
--
-- NS.Columns(run) is that layout, left to right:
--   1. each instance the session holds (one, or several after sessions of
--      different instances were combined), in the order they were started
--   2. inside an instance, its parts side by side (Lower and Upper Blackrock
--      Spire, by Dungeon Journal's listing) in the instance's order
--   3. inside a part, the game's bosses in the game's order, killed or not;
--      then the bosses fought only for a quest that the game has no encounter
--      for (Dungeon Journal's "0.5 Quest Event" ones, NS.EventBosses), killed
--      or not; then what else was killed that the game doesn't list (a rare
--      spawn), in kill order
--   4. the instance's trash
-- A part nothing was killed in is left out once the session has a kill:
-- an Upper Blackrock Spire run doesn't list the lower half as skipped.
-- An instance the table doesn't have keeps its bosses in kill order.
local ADDON, NS = ...

-- The game's bosses for an instance, in order: { { id, name, ids = { [id] = true }, pos } }.
-- An instance can be in the table more than once, under other difficulties with
-- other IDs. The rows used are the ordinary ones (difficulty 0 or 1), unless a
-- kill of the session is of another difficulty: then that one's. A boss's IDs
-- under the other difficulties still count as the same boss.
local function Slots(map, killed)
    local rows = map and NS.ENCOUNTERS and NS.ENCOUNTERS[map]
    if not rows then return {} end
    local special
    for _, r in ipairs(rows) do
        local d = r[3] or 0
        if d > 1 and killed[r[1]] then
            special = special or {}
            special[d] = true
        end
    end
    local slots, byName = {}, {}
    for _, r in ipairs(rows) do
        local d = r[3] or 0
        local use = d <= 1
        if special then use = special[d] end
        if use then
            local key = r[2]:lower()
            local s = byName[key]
            if not s then
                s = { id = r[1], name = r[2], ids = {}, pos = #slots + 1 }
                slots[#slots + 1], byName[key] = s, s
            end
            s.ids[r[1]] = true
        end
    end
    for _, r in ipairs(rows) do
        local s = byName[r[2]:lower()]
        if s then s.ids[r[1]] = true end
    end
    return slots
end

-- The instances a session holds: its own, then any that were combined into it.
local function Instances(run)
    local list, by = {}, {}
    local function Inst(name, map)
        local key = name or ""
        local x = by[key]
        if not x then
            x = { inst = name, map = map, bosses = {}, killed = {} }
            by[key] = x
            list[#list + 1] = x
        end
        x.map = x.map or map
        return x
    end
    Inst(run.inst, run.map)
    for _, a in ipairs(run.also or {}) do Inst(a.inst, a.map) end
    for i, b in ipairs(run.bosses or {}) do
        local x = Inst(b.inst or run.inst, b.inst and b.map or (not b.inst and run.map) or nil)
        x.bosses[#x.bosses + 1] = { boss = b, index = i }
        if b.id then x.killed[b.id] = true end
    end
    return list
end

-- A session's name: its instance, or all of them.
function NS.RunName(run)
    local name = run.inst or "?"
    for _, a in ipairs(run.also or {}) do
        if a.inst then name = name .. " + " .. a.inst end
    end
    return name
end

-- Each column:
--   boss, index   a kill of the session (run.bosses[index])
--   missing       a boss of the instance the session didn't kill
--   trash         the instance's trash
--   name, id, inst
--   part, label   the bracket it is under and the bracket's text, when the
--                 session is shown in brackets; partName is the full name
function NS.Columns(run)
    local out = {}
    local insts = Instances(run)
    local several = #insts > 1
    for _, x in ipairs(insts) do
        local slots = Slots(x.map, x.killed)
        local cols, taken, live = {}, {}, nil
        -- the quest bosses the game has no encounter for: where each stands, and whether it was killed
        local events, eventAt, eventDone = NS.EventBosses(x.inst), {}, {}
        for n, ev in ipairs(events) do eventAt[ev.name:lower()] = 5e5 + n end
        for _, k in ipairs(x.bosses) do
            local b = k.boss
            local slot
            if b.id then
                for _, s in ipairs(slots) do
                    if not taken[s] and s.ids[b.id] then slot = s break end
                end
            end
            if not slot and type(b.name) == "string" then
                local want = b.name:lower()
                for _, s in ipairs(slots) do
                    if not taken[s] and s.name:lower() == want then slot = s break end
                end
            end
            if slot then taken[slot] = true end
            local event = not slot and type(b.name) == "string" and eventAt[b.name:lower()]
            if event then eventDone[b.name:lower()] = true end
            local col = { boss = b, index = k.index, id = b.id, name = b.name, inst = x.inst,
                key = slot and slot.pos or event or (1e6 + k.index), wing = NS.WingOf(x.inst, b) }
            if col.wing then
                live = live or {}
                live[col.wing] = true
            end
            cols[#cols + 1] = col
        end
        for _, s in ipairs(slots) do
            if not taken[s] then
                local wing = NS.WingOf(x.inst, s)
                -- a part of the instance the session never touched isn't a list of skipped bosses
                if not (live and wing and not live[wing]) then
                    cols[#cols + 1] = { missing = true, id = s.id, name = s.name, inst = x.inst, key = s.pos, wing = wing }
                end
            end
        end
        for _, ev in ipairs(events) do
            if not eventDone[ev.name:lower()] then
                local wing = NS.WingOf(x.inst, ev)
                if not (live and wing and not live[wing]) then
                    cols[#cols + 1] = { missing = true, name = ev.name, inst = x.inst, key = eventAt[ev.name:lower()], wing = wing }
                end
            end
        end
        -- a part stands where its first boss does; a boss of no known part where it does itself
        local first, wings, loose = {}, 0, false
        for _, col in ipairs(cols) do
            if col.wing then
                if not first[col.wing] then wings = wings + 1 end
                first[col.wing] = math.min(first[col.wing] or math.huge, col.key)
            else
                loose = true
            end
        end
        table.sort(cols, function(a, b)
            local ka, kb = a.wing and first[a.wing] or a.key, b.wing and first[b.wing] or b.key
            if ka ~= kb then return ka < kb end
            return a.key < b.key
        end)
        local trash = { trash = true, name = "Trash", inst = x.inst }
        if wings > 1 then
            for _, col in ipairs(cols) do
                if col.wing then
                    col.part, col.label, col.partName = (x.inst or "") .. "\0" .. col.wing, NS.WingLabel(col.wing, x.inst), col.wing
                end
            end
        elseif several then
            -- one bracket for the instance: named for its part when all of it is in one
            local wing = wings == 1 and not loose and next(first) or nil
            local label = wing and NS.WingLabel(wing, x.inst) or x.inst or "?"
            cols[#cols + 1] = trash
            for _, col in ipairs(cols) do
                col.part, col.label, col.partName = (x.inst or "") .. "\0", label, wing or x.inst or "?"
            end
            cols[#cols] = nil
        end
        for _, col in ipairs(cols) do out[#out + 1] = col end
        out[#out + 1] = trash
    end
    return out, several
end
