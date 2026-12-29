---------------------------------------------------------
--  LootLedger - planned raids and loot phases
--  Author: Dranged
---------------------------------------------------------
-- Planned raids: a raid group, what it will do (a dungeon, a raid, PvP or
-- something else; or a placeholder for it), a day and a start time, once or
-- repeating every week or two. Saved in LootLedgerDB.plans. The calendar
-- (Calendar.lua) edits them; the raid group's summary shows the one that is on
-- now or comes next. Times are the computer's local time. Nothing here is sent
-- to anyone: the plan is the player's own note.
--
-- Phases: a raid group's sessions are cut into phases by the moment the player
-- pressed "New phase" (the addon can't know when one starts). The summary adds
-- up who got what over one phase. Saved on the group as g.phases.
local ADDON, NS = ...

local db

---------------------------------------------------------
--  SECTION: Days
---------------------------------------------------------
-- A day is a whole number, days since 1 January 1970, so "a week later" is +7
-- whatever the clocks do. (Howard Hinnant's civil-calendar arithmetic.)
local floor = math.floor

function NS.DayNum(y, m, d)
    if m <= 2 then y = y - 1 end
    local era = floor(y / 400)
    local yoe = y - era * 400
    local doy = floor((153 * (m + (m > 2 and -3 or 9)) + 2) / 5) + d - 1
    local doe = yoe * 365 + floor(yoe / 4) - floor(yoe / 100) + doy
    return era * 146097 + doe - 719468
end

function NS.DayDate(n)
    local z = n + 719468
    local era = floor(z / 146097)
    local doe = z - era * 146097
    local yoe = floor((doe - floor(doe / 1460) + floor(doe / 36524) - floor(doe / 146096)) / 365)
    local doy = doe - (365 * yoe + floor(yoe / 4) - floor(yoe / 100))
    local mp = floor((5 * doy + 2) / 153)
    local d = doy - floor((153 * mp + 2) / 5) + 1
    local m = mp < 10 and mp + 3 or mp - 9
    return yoe + era * 400 + (m <= 2 and 1 or 0), m, d
end

-- 1 = Monday ... 7 = Sunday
function NS.Weekday(n) return (n + 3) % 7 + 1 end

function NS.DayOf(t)
    local d = date("*t", t or NS.Now())
    return NS.DayNum(d.year, d.month, d.day)
end

-- The moment a clock time falls on a day, in the computer's local time.
function NS.DayTime(n, hh, mm)
    local y, m, d = NS.DayDate(n)
    return time({ year = y, month = m, day = d, hour = hh or 12, min = mm or 0, sec = 0 })
end

function NS.DayText(n, fmt) return date(fmt or "%a %d %b", NS.DayTime(n)) end

---------------------------------------------------------
--  SECTION: Planned raids
---------------------------------------------------------
-- plan = { id, group, kind, inst, note, day (the first one), hh, mm, every (0
-- once, else days between), till (the last day it runs, nil = no end),
-- skip = { day = true } }
-- kind: "dungeon", "raid", "pvp" or "other". inst: which dungeon, raid or
-- battleground; nil is a placeholder, a slot kept for something not decided or
-- not in the lists yet. note: free text; for "other" it is what the plan is.
NS.REPEATS = {
    { value = 0, label = "Just this once" },
    { value = 7, label = "Every week" },
    { value = 14, label = "Every 2 weeks" },
}
NS.PLAN_KINDS = {
    { value = "dungeon", label = "Dungeon" },
    { value = "raid", label = "Raid" },
    { value = "pvp", label = "PvP" },
    { value = "other", label = "Other" },
}
local kindLabel = {}
for _, k in ipairs(NS.PLAN_KINDS) do kindLabel[k.value] = k.label end
-- A raid counts as "on now" from its start for this long; after that the next
-- one is shown.
NS.PLAN_LASTS = 5 * 3600

function NS.Plans() return db.plans end

-- what = { kind, inst, note } as the player picked them, tidied.
local function What(what)
    what = type(what) == "table" and what or {}
    local kind = kindLabel[what.kind] and what.kind or "raid"
    local inst = type(what.inst) == "string" and strtrim(what.inst) or ""
    local note = type(what.note) == "string" and strtrim(what.note) or ""
    if kind == "other" then inst = "" end
    return kind, inst ~= "" and inst or nil, note ~= "" and note or nil
end

function NS.AddPlan(groupId, what, day, hh, mm, every)
    local g = NS.Group(groupId)
    if not g or g.pickup or type(day) ~= "number" then return nil end
    local kind, inst, note = What(what)
    local p = { id = db.nextPlan, group = groupId, kind = kind, inst = inst, note = note, day = day,
        hh = hh or 20, mm = mm or 0, every = every or 0 }
    db.nextPlan = db.nextPlan + 1
    db.plans[#db.plans + 1] = p
    db.lastKind, db.lastInst = kind, inst
    NS.Changed()
    return p
end

-- Changes a plan; for a repeating one that is every date of it (one date, or
-- one date and the later ones: NS.EditPlanDay, NS.EditPlanFrom).
-- day: the date a repeating plan keeps when the change makes it a one-off.
function NS.EditPlan(p, groupId, what, hh, mm, every, day)
    local g = NS.Group(groupId)
    if not g or g.pickup then return false end
    p.kind, p.inst, p.note = What(what)
    if every == 0 then
        if day and (p.every or 0) > 0 and NS.PlanOn(p, day) then p.day = day end
        p.till, p.skip = nil, nil
    end
    p.group, p.hh, p.mm, p.every = groupId, hh, mm, every
    db.lastKind, db.lastInst = p.kind, p.inst
    NS.Changed()
    return true
end

function NS.RemovePlan(p)
    for i, x in ipairs(db.plans) do
        if x == p then
            table.remove(db.plans, i)
            NS.Changed()
            return true
        end
    end
    return false
end

-- Takes one date out of a repeating plan.
function NS.SkipPlanDay(p, day)
    if (p.every or 0) == 0 then return NS.RemovePlan(p) end
    p.skip = p.skip or {}
    p.skip[day] = true
    NS.Changed()
    return true
end

-- Ends a repeating plan: that date and every one after it are gone.
function NS.EndPlan(p, day)
    if (p.every or 0) == 0 or day <= p.day then return NS.RemovePlan(p) end
    p.till = day - 1
    NS.Changed()
    return true
end

function NS.GroupPlansDeleted(groupId)
    for i = #db.plans, 1, -1 do
        if db.plans[i].group == groupId then table.remove(db.plans, i) end
    end
end

-- The type of a plan. Plans made before there were types only have a name:
-- theirs is found by where that name is listed now.
function NS.PlanKind(p)
    if kindLabel[p.kind] then return p.kind end
    if p.inst then
        for _, kind in ipairs({ "dungeon", "pvp" }) do
            for _, name in ipairs(NS.InstancesOf(kind)) do
                if name == p.inst then return kind end
            end
        end
    end
    return "raid"
end

function NS.PlanKindLabel(kind) return kindLabel[kind] end

-- What a plan is, in words: the dungeon, raid or battleground picked; for a
-- placeholder its type ("Raid placeholder"), or the type with the note
-- ("Raid: maybe Molten Core"); for "other" the note itself.
-- long: the note is added after a picked name too.
function NS.PlanLabel(p, long)
    local note = p.note
    if p.inst then
        if long and note then return p.inst .. "  |cff888888" .. note .. "|r" end
        return p.inst
    end
    local kind = NS.PlanKind(p)
    if kind == "other" then return note or "Placeholder" end
    if note then return kindLabel[kind] .. ": " .. note end
    return kindLabel[kind] .. " placeholder"
end

function NS.PlanOn(p, day)
    if day < p.day or (p.till and day > p.till) or (p.skip and p.skip[day]) then return false end
    if (p.every or 0) == 0 then return day == p.day end
    return (day - p.day) % p.every == 0
end

function NS.PlanTime(p, day) return NS.DayTime(day, p.hh, p.mm) end

function NS.RepeatText(p)
    for _, r in ipairs(NS.REPEATS) do
        if r.value == (p.every or 0) then return r.label:lower() end
    end
    return ("every %d days"):format(p.every)
end

-- The first day on or after `from` that the plan runs, or nil.
local function OnOrAfter(p, from)
    local every = p.every or 0
    local day
    if every == 0 then
        if p.day < from then return nil end
        day = p.day
    else
        day = p.day + math.max(0, math.ceil((from - p.day) / every)) * every
    end
    for _ = 1, 500 do
        if p.till and day > p.till then return nil end
        if not (p.skip and p.skip[day]) then return day end
        if every == 0 then return nil end
        day = day + every
    end
    return nil
end

-- What is planned on a day, earliest first: { plan, day, t }.
function NS.DayPlans(day)
    local out = {}
    for _, p in ipairs(db.plans) do
        if NS.Group(p.group) and NS.PlanOn(p, day) then
            out[#out + 1] = { plan = p, day = day, t = NS.PlanTime(p, day) }
        end
    end
    table.sort(out, function(a, b)
        if a.t ~= b.t then return a.t < b.t end
        return a.plan.id < b.plan.id
    end)
    return out
end

-- A repeating plan with no date left (every one skipped or cut off) goes.
local function Prune(p)
    if (p.every or 0) > 0 and not OnOrAfter(p, p.day) then NS.RemovePlan(p) end
end

-- Changes one date of a repeating plan and leaves its other dates alone: that
-- date leaves the series and becomes a one-off plan of its own, which is
-- returned.
function NS.EditPlanDay(p, day, groupId, what, hh, mm)
    local g = NS.Group(groupId)
    if not g or g.pickup then return nil end
    if (p.every or 0) == 0 then
        NS.EditPlan(p, groupId, what, hh, mm, 0)
        return p
    end
    if not NS.PlanOn(p, day) then return nil end
    local one = NS.AddPlan(groupId, what, day, hh, mm, 0)
    if not one then return nil end
    p.skip = p.skip or {}
    p.skip[day] = true
    Prune(p)
    return one
end

-- Changes a repeating plan from one of its dates on. The dates before it stay
-- as they were: the old plan ends there. Returns the plan that has that date
-- and the later ones.
function NS.EditPlanFrom(p, day, groupId, what, hh, mm, every)
    local g = NS.Group(groupId)
    if not g or g.pickup then return nil end
    if (p.every or 0) == 0 or day <= p.day then
        NS.EditPlan(p, groupId, what, hh, mm, every, day)
        return p
    end
    if not NS.PlanOn(p, day) then return nil end
    local later = NS.AddPlan(groupId, what, day, hh, mm, every)
    if not later then return nil end
    if every > 0 then
        -- dates already taken out, and the end it had, still hold
        later.till = p.till
        for d in pairs(p.skip or {}) do
            if d > day then
                later.skip = later.skip or {}
                later.skip[d] = true
            end
        end
    end
    p.till = day - 1
    Prune(p)
    return later
end

-- A raid group's raid that is on now, else its next one: { plan, day, t, now }.
function NS.NextRaid(groupId, now)
    now = now or NS.Now()
    local from = NS.DayOf(now) - 1 -- one that started late yesterday can still be on
    local best
    for _, p in ipairs(db.plans) do
        if p.group == groupId then
            local day = OnOrAfter(p, from)
            for _ = 1, 500 do
                if not day then break end
                local at = NS.PlanTime(p, day)
                if at + NS.PLAN_LASTS > now then
                    if not best or at < best.t then best = { plan = p, day = day, t = at } end
                    break
                end
                day = OnOrAfter(p, day + 1)
            end
        end
    end
    if best then best.now = best.t <= now end
    return best
end

-- The session that was recorded for a planned raid: the group's own, around
-- that evening (from two hours before the start to eight after). With several,
-- the one in the planned dungeon or raid, else the one that started closest.
function NS.PlanSession(occ)
    local p = occ.plan
    local from, to = occ.t - 2 * 3600, occ.t + 8 * 3600
    local best, bestGap
    for _, r in ipairs(db.runs) do
        if r.group == p.group and r.start <= to and (r.last or r.start) >= from then
            local gap = math.abs(r.start - occ.t)
            if not (p.inst and r.inst == p.inst) then gap = gap + 1e7 end
            if not best or gap < bestGap then best, bestGap = r, gap end
        end
    end
    return best
end

-- Whether a plan is still in the calendar and runs on that day.
function NS.PlanStands(p, day)
    for _, x in ipairs(db.plans) do
        if x == p then return NS.PlanOn(p, day) end
    end
    return false
end

-- "On now: Molten Core, since 19:30" / "Next: Sun 13 Dec 19:30, Molten Core (in 6 days)"
function NS.NextRaidText(groupId, now)
    now = now or NS.Now()
    local occ = NS.NextRaid(groupId, now)
    if not occ then return "Nothing planned." end
    if occ.now then
        return ("|cff40ff40On now:|r %s, since %s"):format(NS.PlanLabel(occ.plan, true), date("%H:%M", occ.t))
    end
    local days = occ.day - NS.DayOf(now)
    local when = days == 0 and "today" or days == 1 and "tomorrow" or ("in %d days"):format(days)
    return ("|cffffd100Next:|r %s, %s  |cff888888(%s)|r"):format(date("%a %d %b %H:%M", occ.t), NS.PlanLabel(occ.plan, true), when)
end

---------------------------------------------------------
--  SECTION: Dungeon, raid and battleground names to pick from
---------------------------------------------------------
-- The names come from what is there at the time. From the game: the group
-- finder's activities (sorted into dungeons, raids and PvP by the game's own
-- category and PvP flag) and its list of battlegrounds. Then, per type, what
-- has been recorded, the Dungeon Journal addon's dungeons and raids, and what
-- has been planned before. What isn't in any of them is planned as a placeholder.
local gameNames, gameFrom, gameAt
local gameMaps = {} -- [name in lower case] = the instance's map ID, as the group finder gives it

-- What each of the group finder's categories holds: [category ID] = "dungeon"
-- or "raid". The raids' category has a different number in each client (3 in
-- the retail one, 114 in the classic one, which is Forever's), so it is found
-- by what the game itself calls the category. The client's constants are used
-- where it has them. sure: whether a raids' category was found that way; when
-- not, 3 stands in and GameNames also goes by an activity's own size.
local function CategoryKinds(L)
    local kinds, words, sure = {}, {}, false
    for global, kind in pairs({ RAIDS = "raid", DUNGEONS = "dungeon" }) do
        local word = rawget(_G, global)
        if type(word) == "string" then words[word:lower()] = kind end
        words[global:lower()] = kind
    end
    if type(L.GetAvailableCategories) == "function" then
        local ok, cats = pcall(L.GetAvailableCategories)
        cats = ok and NS.Plain(cats)
        for _, id in ipairs(type(cats) == "table" and cats or {}) do
            local name
            for _, fn in ipairs({ "GetLfgCategoryInfo", "GetCategoryInfo" }) do
                if not name and type(L[fn]) == "function" then
                    local okI, info = pcall(L[fn], id)
                    info = okI and NS.Plain(info)
                    if type(info) == "table" then info = NS.Plain(info.name) end
                    if type(info) == "string" then name = info end
                end
            end
            local kind = name and words[name:lower()]
            if kind then
                kinds[id] = kind
                sure = sure or kind == "raid"
            end
        end
    end
    local D, R = rawget(_G, "GROUP_FINDER_CATEGORY_ID_DUNGEONS"), rawget(_G, "GROUP_FINDER_CATEGORY_ID_RAIDS")
    D = type(D) == "number" and D or 2
    kinds[D] = kinds[D] or "dungeon"
    if type(R) == "number" then
        kinds[R] = kinds[R] or "raid"
        sure = true
    elseif not sure then
        kinds[3] = kinds[3] or "raid"
    end
    return kinds, sure
end

local function GameNames()
    local L = rawget(_G, "C_LFGList")
    local now = GetTime and GetTime() or 0
    if gameNames and gameFrom == L and gameAt and now - gameAt < 5 then return gameNames end
    local out, seen = { dungeon = {}, raid = {}, pvp = {} }, { dungeon = {}, raid = {}, pvp = {} }
    local function Add(kind, name)
        if type(name) ~= "string" or name == "" or seen[kind][name:lower()] then return end
        seen[kind][name:lower()] = true
        table.insert(out[kind], name)
    end
    if type(L) == "table" and L.GetAvailableActivities and L.GetActivityInfoTable then
        local kinds, sure = CategoryKinds(L)
        -- kind: what the whole list is, when it was asked for by category
        local function Take(ids, kind)
            if type(ids) ~= "table" then return end
            for _, id in ipairs(ids) do
                local ok, info = pcall(L.GetActivityInfoTable, id)
                info = ok and NS.Plain(info)
                if type(info) == "table" then
                    local cat = NS.Plain(info.categoryID)
                    local name, map = NS.Plain(info.fullName), tonumber(NS.Plain(info.mapID))
                    local is = kind or (NS.Plain(info.isPvpActivity) and "pvp") or kinds[cat]
                    -- no raids' category known: an instance for more than a party is a raid
                    if not is and not sure and map and map > 0 and (tonumber(NS.Plain(info.maxNumPlayers)) or 0) > 5 then
                        is = "raid"
                    end
                    if is then
                        Add(is, name)
                        if type(name) == "string" and map and map > 0 then gameMaps[name:lower()] = map end
                    end
                end
            end
        end
        local ok, all = pcall(L.GetAvailableActivities)
        Take(ok and NS.Plain(all) or nil)
        for _, kind in ipairs({ "dungeon", "raid" }) do
            if #out[kind] == 0 then
                for cat, is in pairs(kinds) do
                    if is == kind then
                        local okC, ids = pcall(L.GetAvailableActivities, cat)
                        Take(okC and NS.Plain(ids) or nil, kind)
                    end
                end
            end
        end
    end
    -- the game's own list of battlegrounds
    local count, bg = rawget(_G, "GetNumBattlegroundTypes"), rawget(_G, "GetBattlegroundInfo")
    if type(count) == "function" and type(bg) == "function" then
        local okN, n = pcall(count)
        n = okN and tonumber(NS.Plain(n)) or 0
        for i = 1, math.min(n, 40) do
            local ok, name = pcall(bg, i)
            if ok then Add("pvp", NS.Plain(name)) end
        end
    end
    for _, list in pairs(out) do table.sort(list) end
    gameNames, gameFrom, gameAt = out, L, now
    return out
end

-- The map ID of an instance by its name: what the group finder says, else a
-- session recorded there, else the game's own names for its instances
-- (ArtData.lua); last, the instance whose name is part of this one ("Lower
-- Blackrock Spire" is Blackrock Spire). nil for a placeholder.
function NS.InstanceMap(name)
    if type(name) ~= "string" or name == "" then return nil end
    local key = name:lower()
    GameNames()
    if gameMaps[key] then return gameMaps[key] end
    for i = #db.runs, 1, -1 do
        local r = db.runs[i]
        if r.map and type(r.inst) == "string" and r.inst:lower() == key then return r.map end
    end
    local names = NS.ART_NAMES or {}
    if names[key] then return names[key] end
    local best, len
    for known, map in pairs(names) do
        if #known >= 6 and (not len or #known > len) and key:find(known, 1, true) then best, len = map, #known end
    end
    return best
end

-- The art for a planned raid: its loading screen (a file ID, nil when there is
-- none), its icon (the instance's own, else the plain one for its kind), and
-- whether the loading screen is a wide picture. kind: "raid", "dungeon", "pvp".
local function MapArt(map, kind)
    local art = NS.ART and NS.ART[map or 0]
    local bg = art and art[1] ~= 0 and art[1] or nil
    local icon = art and art[2] ~= 0 and art[2] or (NS.ART_KIND and NS.ART_KIND[kind]) or nil
    return bg, icon, art and art[3] or false
end

function NS.InstanceArt(name, kind)
    return MapArt(NS.InstanceMap(name), kind)
end

-- A placeholder has no instance, only a note ("Hyjal - 20man", "Onyxia if we
-- have time"). Its art is looked up by the note's words: letters only, five or
-- more, so "20man", "raid" and "the" are never tried.
local wordMaps, wordFiles = {}, {}

-- The one instance that has this word in a name of its: its map ID, or "bare"
-- for one the game has no pictures for (NS.ART_BARE). nil when none or several
-- do ("blackrock"). kind: only instances that are that ("raid", "dungeon",
-- "pvp"), so a raid's note "Barrow" is The Barrow Deeps and not the dungeon
-- Starfall Barrow Den.
local function WordMap(word, kind)
    local key = word .. "/" .. (kind or "")
    local hit = wordMaps[key]
    if hit == nil then
        local found, many
        local function Try(known, what)
            for w in known:gmatch("%a+") do
                if w == word then
                    if found and found ~= what then many = true end
                    found = what
                end
            end
        end
        for known, map in pairs(NS.ART_NAMES or {}) do
            local art = NS.ART and NS.ART[map]
            if not kind or (art and art[4]) == kind then Try(known, map) end
        end
        for known, is in pairs(NS.ART_BARE or {}) do
            if not kind or is == kind then Try(known, "bare") end
        end
        hit = (not many and found) or false
        wordMaps[key] = hit
    end
    return hit or nil
end

-- The Dungeon Journal addon's picture of each of its raids and dungeons, for
-- an instance the game has no icon or loading screen of its own for (Barrow
-- Deeps). { raid = { [name key] = page }, dungeon = { ... } } with
-- page = { picture, the part of it that makes a square icon }.
local function NameKey(name) return (name:lower():gsub("^the ", "")) end
local journalOf, journalPages

local function Journal()
    local F = rawget(_G, "ForeverDungeonJournal_NS")
    if type(F) ~= "table" then return nil end
    if journalOf ~= F then
        local pages = { raid = {}, dungeon = {} }
        local function Page(art, c)
            c = type(c) == "table" and c or nil
            -- the pictures are half as wide again as they are high: the middle two thirds are square
            return { art, { 1 / 6, 5 / 6, c and tonumber(c[3]) or 0, c and tonumber(c[4]) or 1 } }
        end
        for _, raid in ipairs(type(F.RAIDS) == "table" and F.RAIDS or {}) do
            if type(raid) == "table" and type(raid.page) == "string" and (type(raid.art) == "string" or type(raid.art) == "number") then
                pages.raid[NameKey(raid.page)] = Page(raid.art)
            end
        end
        local coords = type(F.DUNGEON_HOME_TEXCOORD) == "table" and F.DUNGEON_HOME_TEXCOORD or {}
        for name, art in pairs(type(F.DUNGEON_HOME_ART) == "table" and F.DUNGEON_HOME_ART or {}) do
            if type(name) == "string" and (type(art) == "string" or type(art) == "number") and not pages.raid[NameKey(name)] then
                pages.dungeon[NameKey(name)] = Page(art, coords[name])
            end
        end
        journalOf, journalPages = F, pages
    end
    return journalPages
end

-- Looks in the journal's pages of the plan's own kind first, then the others'.
local function JournalFind(kind, find)
    local pages = Journal()
    if not pages then return nil end
    local first, second = pages.raid, pages.dungeon
    if kind == "dungeon" then first, second = second, first end
    return find(first) or find(second)
end

-- The page named in the text: all of it, or the longest name that is part of it.
local function JournalNamed(text, kind)
    local key = NameKey(text)
    return JournalFind(kind, function(pages)
        if pages[key] then return pages[key] end
        local best, len
        for name, page in pairs(pages) do
            if #name >= 6 and (not len or #name > len) and key:find(name, 1, true) then best, len = page, #name end
        end
        return best
    end)
end

-- The one page that has this word in its name.
local function JournalWord(word, kind)
    return JournalFind(kind, function(pages)
        local hit, many
        for name, page in pairs(pages) do
            for w in name:gmatch("%a+") do
                if w == word then
                    if hit and hit ~= page then many = true end
                    hit = page
                end
            end
        end
        return not many and hit or nil
    end)
end

-- The picture file named after a word: exactly, or the only one whose name
-- starts with it (LFGIcon-HyjalPast for "hyjal").
local function Named(files, word)
    if not files then return false end
    if files[word] then return files[word] end
    local hit
    for name, file in pairs(files) do
        if name:sub(1, #word) == word then
            if hit then return false end
            hit = file
        end
    end
    return hit or false
end

-- The art for a plan: background, icon, wide (as NS.InstanceArt), and crop:
-- the part of the icon's picture to show ({ left, right, top, bottom }), nil
-- for all of it. Which instance it is: the one picked, or for a placeholder
-- with a note, in this order:
--   the instance named in full in the note ("maybe Molten Core"),
--   the one instance of the plan's kind with a word of the note in its name
--   ("Onyxia"), in the game's data and then in the Dungeon Journal addon's,
--   the one instance of any kind with such a word ("Gnomeregan" for a raid).
-- Its pictures: the game's own for that instance. When the game has none for
-- it, the game's pictures named after a word of the name or note
-- (loadscreen<word> and LFGIcon-<word>: "Hyjal"; the word has to be the whole
-- name of one of the two). What is still missing is the
-- Dungeon Journal addon's picture of the instance, which as an icon shows its
-- middle. Without any of those a line has the plain icon of its kind.
function NS.PlanArt(p)
    local kind = NS.PlanKind(p)
    local text = p.inst or p.note
    if type(text) ~= "string" then return NS.InstanceArt(nil, kind) end
    local map = NS.InstanceMap(text)
    local page = JournalNamed(text, kind)
    local words = {}
    for word in text:lower():gmatch("%a+") do
        if #word >= 5 then words[#words + 1] = word end
    end
    if not p.inst and not map then
        local own
        for _, word in ipairs(words) do
            own = own or WordMap(word, kind)
        end
        if type(own) ~= "number" then
            for _, word in ipairs(words) do
                page = page or JournalWord(word, kind)
            end
            if not own and not page then
                for _, word in ipairs(words) do
                    own = own or WordMap(word)
                end
            end
        end
        map = type(own) == "number" and own or nil
    end
    local art = map and NS.ART and NS.ART[map]
    local bg, icon, wide, crop
    if art then
        bg, icon, wide = art[1] ~= 0 and art[1] or nil, art[2] ~= 0 and art[2] or nil, art[3] or false
    else
        for _, word in ipairs(words) do
            local files = wordFiles[word]
            if not files then
                -- the word has to be a picture's whole name ("hyjal"); only then may the other
                -- picture just start with it (LFGIcon-HyjalPast). "nightmare" alone is no
                -- picture's name, so Nightmare Grove doesn't get Nightmare of Shek'zeer's icon.
                local whole = (NS.ART_SCREENS and NS.ART_SCREENS[word]) or (NS.ART_ICONS and NS.ART_ICONS[word])
                files = whole and { Named(NS.ART_SCREENS, word), Named(NS.ART_ICONS, word) } or { false, false }
                wordFiles[word] = files
            end
            bg, icon = bg or files[1] or nil, icon or files[2] or nil
        end
        wide = false -- pictures found by name are the old loading screens, which are not wide
    end
    if page then
        if not bg then bg, wide = page[1], false end
        if not icon then icon, crop = page[1], page[2] end
    end
    return bg, icon or (NS.ART_KIND and NS.ART_KIND[kind]) or nil, wide or false, crop
end

-- kind: "dungeon", "raid" or "pvp". The game's names first, then the rest.
-- "The Barrow Deeps" and "Barrow Deeps" are one: the first spelling met stays,
-- and a recorded session's (the game's own) is met before the journal's.
function NS.InstancesOf(kind)
    local out, seen, rest = {}, {}, {}
    local function Key(name) return (name:lower():gsub("^the ", "")) end
    for _, name in ipairs(GameNames()[kind] or {}) do
        seen[Key(name)] = true
        out[#out + 1] = name
    end
    local function Add(name)
        if type(name) == "string" and name ~= "" and not seen[Key(name)] then
            seen[Key(name)] = true
            rest[#rest + 1] = name
        end
    end
    if kind == "dungeon" or kind == "raid" then
        for _, r in ipairs(db.runs) do
            if not r.test and (r.kind == "raid") == (kind == "raid") then Add(r.inst) end
        end
        -- the Dungeon Journal addon: its raids are its list of raids and the
        -- pages marked as a raid's; every other page with bosses is a dungeon
        local F = rawget(_G, "ForeverDungeonJournal_NS")
        if type(F) == "table" then
            local raidPage = {}
            for _, raid in ipairs(type(F.RAIDS) == "table" and F.RAIDS or {}) do
                if type(raid) == "table" and type(raid.page) == "string" then
                    raidPage[raid.page] = true
                    if kind == "raid" then Add(raid.page) end
                end
            end
            for name, d in pairs(type(F.DB) == "table" and F.DB or {}) do
                if type(d) == "table" and type(d.bosses) == "table" then
                    local isRaid = (d.raidPage or raidPage[name]) and true or false
                    if isRaid == (kind == "raid") then Add(name) end
                end
            end
        end
    end
    for _, p in ipairs(db.plans) do
        if p.kind == kind then Add(p.inst) end
    end
    table.sort(rest)
    for _, name in ipairs(rest) do out[#out + 1] = name end
    return out
end

---------------------------------------------------------
--  SECTION: Phases
---------------------------------------------------------
-- g.phases = { { name, t }, ... } oldest first; the first starts at the
-- beginning of time, so every session is in exactly one phase.
function NS.Phases(g)
    if type(g.phases) ~= "table" or #g.phases == 0 then g.phases = { { name = "Phase 1", t = 0 } } end
    return g.phases
end

function NS.StartPhase(g, name)
    local phases = NS.Phases(g)
    name = type(name) == "string" and strtrim(name) or ""
    if name == "" then name = "Phase " .. (#phases + 1) end
    phases[#phases + 1] = { name = name, t = NS.Now() }
    NS.Changed()
    return phases[#phases]
end

-- Takes the newest phase back out: its sessions count for the one before again.
function NS.UndoPhase(g)
    local phases = NS.Phases(g)
    if #phases < 2 then return false end
    table.remove(phases)
    NS.Changed()
    return true
end

function NS.RenamePhase(g, index, name)
    local p = NS.Phases(g)[index]
    name = type(name) == "string" and strtrim(name) or ""
    if not p or name == "" then return false end
    p.name = name
    NS.Changed()
    return true
end

-- "since 06 Dec" / "01 Nov to 06 Dec" / "up to 06 Dec"
function NS.PhaseSpan(g, index)
    local phases = NS.Phases(g)
    local p, nxt = phases[index], phases[index + 1]
    if not p then return "" end
    if p.t > 0 and nxt then return date("%d %b", p.t) .. " to " .. date("%d %b", nxt.t) end
    if p.t > 0 then return "since " .. date("%d %b", p.t) end
    if nxt then return "up to " .. date("%d %b", nxt.t) end
    return "everything so far"
end

-- A raid group's sessions in one phase, oldest first. index nil: every phase.
function NS.PhaseRuns(g, index)
    local phases = NS.Phases(g)
    local from = index and phases[index] and phases[index].t or nil
    local to = index and phases[index + 1] and phases[index + 1].t or nil
    local out = {}
    for _, r in ipairs(db.runs) do
        if r.group == g.id and (not from or r.start >= from) and (not to or r.start < to) then out[#out + 1] = r end
    end
    return out
end

-- The other raid groups whose loot a group's summary counts along with its
-- own (g.also = { group id = true }): for a 10-man and a 20-man of mostly the
-- same people, so that what someone got in the one shows in the other.
function NS.AlsoGroups(g)
    local out = {}
    if type(g.also) ~= "table" then return out end
    for _, og in ipairs(db.groups) do
        if og ~= g and g.also[og.id] then out[#out + 1] = og end
    end
    return out
end

function NS.SetAlso(g, groupId, on)
    local og = NS.Group(groupId)
    if not g or g.pickup or not og or og.pickup or og == g then return end
    g.also = type(g.also) == "table" and g.also or {}
    g.also[groupId] = on and true or nil
    NS.Changed()
end

-- Who got what over a phase: one row per member of the group, plus anyone else
-- who received something. kept = loot that is theirs and counts; de and bank =
-- what they were handed as disenchanter or trash holder. loot = { e, run,
-- group }, oldest first (group: set when the drop is from another raid group).
-- all = everything that is theirs: ms of it main spec loot, os off spec loot.
-- Off spec loot is in kept (and q, own, from) unless it is set not to count
-- (NS.CountsOffSpec): then kept is the main spec loot.
-- What was sent to be disenchanted is nobody's loot, the disenchanter's least
-- of all: it is not in any player's row (a player's de stays 0) and comes
-- back apart, as { sent = true, de = pieces of gear, mats = how much came out
-- of them, loot = { e, run, group, mat } }: mat for a drop that is no weapon
-- or armour (NS.IsGear), so a material.
-- With other groups counted along (NS.AlsoGroups), their sessions of the same
-- dates add to the players already listed: own = kept in this group,
-- from[group id] = kept in that one. Returns the rows (most kept first), the
-- number of this group's sessions, the groups counted along, and what was
-- sent to be disenchanted. A player taken off the member list (former) is
-- still a row while they have a session or a drop in what is shown.
-- What the master looter holds to be handed out (NS.IsHeld) is nobody's loot
-- either: it is in no row and comes back last, as { held = true, loot =
-- { e, run } }, oldest first.
function NS.PhaseSummary(g, index)
    local by, out = {}, {}
    local function Person(name, cls, member)
        local p = by[name]
        if not p then
            p = { name = name, kept = 0, all = 0, ms = 0, os = 0, own = 0, de = 0, bank = 0, runs = 0, q = {}, from = {}, loot = {},
                role = NS.RaidRole(g, name) }
            by[name] = p
            out[#out + 1] = p
        end
        if cls and not p.cls then p.cls = cls end
        if member then p.member = true end
        return p
    end
    local sent = { sent = true, de = 0, mats = 0, loot = {} }
    local held = { held = true, loot = {} }
    local function Count(p, e, run, og)
        if e.tag == "de" then
            local x = { e = e, run = run, group = og }
            if NS.IsGear(e) then
                sent.de = sent.de + 1
            else
                x.mat = true
                sent.mats = sent.mats + (e.n or 1)
            end
            sent.loot[#sent.loot + 1] = x
            return
        end
        p.loot[#p.loot + 1] = { e = e, run = run, group = og }
        if e.tag == "bank" then
            p.bank = p.bank + 1
        else
            p.all = p.all + 1
            local off = NS.IsOffSpec(e)
            if off then p.os = p.os + 1 else p.ms = p.ms + 1 end
            if not off or NS.CountsOffSpec() then
                p.kept = p.kept + 1
                p.q[e.q or 1] = (p.q[e.q or 1] or 0) + 1
                if og then p.from[og.id] = (p.from[og.id] or 0) + 1 else p.own = p.own + 1 end
            end
        end
    end
    -- the players: a placeholder has no loot to list
    for name, cls in pairs(NS.Members(g)) do
        if not NS.IsPlaceholder(g, name) then Person(name, cls or nil, true) end
    end
    -- who was taken off the list: their sessions and loot are still counted
    for name, cls in pairs(NS.Former(g)) do
        local p = Person(name, cls or nil)
        if not p.member then p.former = true end
    end
    local runs = NS.PhaseRuns(g, index)
    for _, run in ipairs(runs) do
        for _, e in ipairs(run.loot) do
            -- a disenchanted drop doesn't make its holder somebody who got something
            if NS.Shown(e) and NS.IsHeld(e) then
                held.loot[#held.loot + 1] = { e = e, run = run }
            elseif NS.Shown(e) then
                Count(e.tag ~= "de" and Person(e.to or "?", e.cls) or nil, e, run)
            end
        end
    end
    -- sessions each listed player was at
    for _, run in ipairs(runs) do
        for name, cls in pairs(run.roster or {}) do
            local p = by[name]
            if p then
                p.runs = p.runs + 1
                if cls and not p.cls then p.cls = cls end
            end
        end
    end
    -- the other groups, over the same dates, for the players listed
    local others = NS.AlsoGroups(g)
    if #others > 0 then
        local phases = NS.Phases(g)
        local from = index and phases[index] and phases[index].t or nil
        local to = index and phases[index + 1] and phases[index + 1].t or nil
        local counted = {}
        for _, og in ipairs(others) do counted[og.id] = og end
        for _, run in ipairs(db.runs) do
            local og = counted[run.group]
            if og and (not from or run.start >= from) and (not to or run.start < to) then
                for _, e in ipairs(run.loot) do
                    local p = e.to and by[e.to]
                    if p and NS.Shown(e) and not NS.IsHeld(e) then Count(p, e, run, og) end
                end
            end
        end
        local function ByTime(a, b)
            local ta, tb = a.e.t or a.run.start, b.e.t or b.run.start
            if ta ~= tb then return ta < tb end
            return a.run.id < b.run.id
        end
        for _, p in ipairs(out) do table.sort(p.loot, ByTime) end
        table.sort(sent.loot, ByTime)
    end
    -- one taken off the list stays while there is something to show for them
    local listed = {}
    for _, p in ipairs(out) do
        if p.member or p.runs > 0 or #p.loot > 0 then listed[#listed + 1] = p end
    end
    out = listed
    table.sort(out, function(a, b)
        if a.kept ~= b.kept then return a.kept > b.kept end
        return a.name:lower() < b.name:lower()
    end)
    return out, #runs, others, sent, held
end

---------------------------------------------------------
--  SECTION: What a player has from the phases that are on
---------------------------------------------------------
-- For the loot master's roll lines (Rolls.lua): the raid groups a player has
-- loot from in the phase each group is in now. One entry a group:
-- { g, phase = its name, n = the loot that counts, as the summary's Loot
-- column has it (off spec only while it is counted), loot = { { e, run } }
-- oldest first: everything that is theirs, off spec too }.
-- What was disenchanted, or is held as the trash holder, is nobody's loot and
-- left out, as is what the quality shown hides. Pick-up runs are no group's.
-- The active group is first, then the group with the most. Worked out once
-- for everybody and kept until something changes.
local phaseLoot
local function BuildPhaseLoot()
    local by = {}
    for _, g in ipairs(NS.Groups()) do
        local phases = NS.Phases(g)
        for _, run in ipairs(NS.PhaseRuns(g, #phases)) do
            for _, e in ipairs(run.loot) do
                if e.to and e.tag ~= "de" and e.tag ~= "bank" and not NS.IsHeld(e) and NS.Shown(e) then
                    local mine = by[e.to]
                    if not mine then
                        mine = { at = {} }
                        by[e.to] = mine
                    end
                    local x = mine.at[g.id]
                    if not x then
                        x = { g = g, phase = phases[#phases].name, n = 0, loot = {} }
                        mine.at[g.id] = x
                        mine[#mine + 1] = x
                    end
                    x.loot[#x.loot + 1] = { e = e, run = run }
                    if NS.Counts(e) then x.n = x.n + 1 end
                end
            end
        end
    end
    return by
end

local NO_LOOT = {}
function NS.PhaseLoot(name)
    if not db then return NO_LOOT end
    phaseLoot = phaseLoot or BuildPhaseLoot()
    local mine = phaseLoot[name]
    if not mine then return NO_LOOT end
    local active = NS.ActiveGroup()
    table.sort(mine, function(x, y)
        if (x.g == active) ~= (y.g == active) then return x.g == active end
        if x.n ~= y.n then return x.n > y.n end
        return x.g.name:lower() < y.g.name:lower()
    end)
    return mine
end
NS.OnChange(function() phaseLoot = nil end)

---------------------------------------------------------
--  SECTION: The sessions a player was at
---------------------------------------------------------
-- For the loot master's roll lines (Rolls.lua): how many sessions of each
-- raid group a player was at, in the phase each group is in now. One entry a
-- group that has a session at all, in the groups' own order, the same for
-- every player, so two players' numbers compare place by place:
-- { g, phase = its name, n = the phase's sessions they were at, of = the
-- phase's sessions, was = { true or false for each of those, oldest first },
-- all and allOf = the same two over every phase, last = the start of the
-- newest session they were at }. A session counts for who is in its roster.
-- Pick-up runs are no group's. Kept until something changes.
local attend
local function BuildAttend()
    local out = { groups = {}, by = {} }
    for _, g in ipairs(NS.Groups()) do
        local all = NS.PhaseRuns(g)
        if #all > 0 then
            table.sort(all, function(a, b)
                if a.start ~= b.start then return a.start < b.start end
                return a.id < b.id
            end)
            local phases = NS.Phases(g)
            out.groups[#out.groups + 1] = { g = g, phase = phases[#phases].name, from = phases[#phases].t, all = all }
        end
    end
    return out
end

local NO_SESSIONS = {}
function NS.Attendance(name)
    if not db or not name then return NO_SESSIONS end
    attend = attend or BuildAttend()
    local mine = attend.by[name]
    if mine then return mine end
    mine = {}
    for i, x in ipairs(attend.groups) do
        local a = { g = x.g, phase = x.phase, n = 0, of = 0, all = 0, allOf = #x.all, was = {} }
        for _, run in ipairs(x.all) do
            local here = type(run.roster) == "table" and run.roster[name] ~= nil
            if here then
                a.all = a.all + 1
                if not a.last or run.start > a.last then a.last = run.start end
            end
            if run.start >= x.from then
                a.of = a.of + 1
                a.was[a.of] = here
                if here then a.n = a.n + 1 end
            end
        end
        mine[i] = a
    end
    attend.by[name] = mine
    return mine
end
NS.OnChange(function() attend = nil end)

table.insert(NS.onLoad, function()
    db = NS.db
    db.plans = type(db.plans) == "table" and db.plans or {}
    db.nextPlan = db.nextPlan or 1
end)
