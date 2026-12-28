---------------------------------------------------------
--  LootLedger - group page: members, layout and invites
--  Author: Dranged
---------------------------------------------------------
-- A group keeps a list of its members. The page fills it from the friends
-- list, the guild and the party or raid: type a few letters and the matching
-- names are listed to click. A name that matches none of them is looked up
-- with /who on Enter, and the players it finds are listed the same way. If it
-- finds nobody, Enter again keeps the name as typed, as a placeholder: a name
-- with no character behind it, on a coloured line (NS.AddPlaceholder in
-- Core.lua). It becomes the player when one by that name joins the group, or
-- when it is told who it is from its menu. A placeholder can be added
-- straight away too, from the line under the matches.
-- A group is for a dungeon or a raid, and a raid has a size. The page lays it
-- out as parties of five that the members are dragged into (Core.lua keeps who
-- stands where).
-- "Invite all" invites everyone placed in the layout who isn't in the party
-- or raid (the bench is left out; with nobody placed, it is the whole list),
-- turns a raid group's party into a raid when that is more than five, and
-- starts that group's run. Placeholders are left out: there is no character
-- to invite. One can still be invited by hand from its right-click menu.
-- "Arrange raid" moves everyone who is in the raid to the party the layout
-- has them in, and sets each player's role in the game from their main one.
local ADDON, NS = ...
local UI = NS.UI
local Plain = NS.Plain

---------------------------------------------------------
--  SECTION: Inviting
---------------------------------------------------------
local function Invite(name)
    -- Forever has no realms: the server finds a character by "First Last".
    local fn = (C_PartyInfo and C_PartyInfo.InviteUnit) or InviteUnit
    if type(fn) == "function" then pcall(fn, name) end
end

local function Convert()
    local fn = (C_PartyInfo and C_PartyInfo.ConvertToRaid) or ConvertToRaid
    if type(fn) == "function" then pcall(fn) end
end

local function Size()
    if not GetNumGroupMembers then return 0 end
    local ok, n = pcall(GetNumGroupMembers)
    n = ok and Plain(n)
    return type(n) == "number" and n or 0
end

local function Flag(fn)
    if type(fn) ~= "function" then return false end
    local ok, v = pcall(fn, "player")
    return ok and Plain(v) and true or false
end

local function InRaid() return (IsInRaid and IsInRaid()) and true or false end
local function Grouped() return (InRaid() or (IsInGroup and IsInGroup())) and true or false end

local function MayInvite()
    if not Grouped() then return true end
    return Flag(UnitIsGroupLeader) or (InRaid() and Flag(UnitIsGroupAssistant))
end

-- Who "Invite all" is for: the members placed in the layout, by name. With
-- nobody placed there is no layout to go by, and it is the whole member list.
-- Second value: whether it is the layout's.
function NS.InviteList(g)
    local _, at = NS.GroupSlots(g)
    local out = {}
    for _, name in ipairs(NS.MemberNames(g)) do
        if at[name] then out[#out + 1] = name end
    end
    if #out == 0 then return NS.MemberNames(g), false end
    return out, true
end

-- Those of them who aren't in the party or raid right now, placeholders left
-- out. Second value: how many placeholders that was.
function NS.MissingMembers(g)
    local here, me, out, held = NS.ReadRoster(), NS.Me(), {}, 0
    for _, name in ipairs((NS.InviteList(g))) do
        if here[name] == nil and name ~= me then
            if NS.IsPlaceholder(g, name) then held = held + 1 else out[#out + 1] = name end
        end
    end
    return out, held
end

local toRaid -- when set: the party becomes a raid as soon as it has a second member

-- Returns how many invites went out.
function NS.InviteGroup(g)
    if not g or g.pickup then return 0 end
    if #NS.MemberNames(g) == 0 then
        NS.Print(g.name .. " has no members yet. Add them on the Groups tab first.")
        return 0
    end
    NS.StartGroupRun(g.id)
    local missing, held = NS.MissingMembers(g)
    local _, laid = NS.InviteList(g)
    local heldNote = held > 0 and (" %d placeholder%s not invited."):format(held, held == 1 and "" or "s") or ""
    if #missing == 0 then
        if held > 0 then
            NS.Print(g.name .. ": nobody to invite." .. heldNote)
        else
            NS.Print("everyone " .. (laid and "in " or "on ") .. g.name .. (laid and "'s layout" or "'s list") .. " is already here.")
        end
        return 0
    end
    if not MayInvite() then
        NS.Print("you need to be the leader or an assistant to invite.")
        return 0
    end
    -- a dungeon group stays a party
    local makeRaid = NS.GroupKind(g) == "raid" and (math.max(Size(), 1) + #missing > 5) and not InRaid()
    toRaid = nil
    if makeRaid then
        if Size() >= 2 and Flag(UnitIsGroupLeader) then
            Convert()
        else
            -- alone: these go out as party invites, and the party is turned into
            -- a raid when the first of them accepts
            toRaid = GetTime and GetTime() or 0
        end
    end
    for _, name in ipairs(missing) do Invite(name) end
    local bench = laid and #NS.Bench(g) or 0
    NS.Print(("%s: %d invited%s.%s%s"):format(g.name, #missing, makeRaid and ", forming a raid" or "", heldNote,
        bench > 0 and (" %d on the bench not invited."):format(bench)
            or (not laid and " Nobody is placed in the layout, so this is the whole member list." or "")))
    return #missing
end

-- Called when the party or raid changes.
function NS.InviteStep()
    if not toRaid then return end
    if InRaid() or (GetTime and GetTime() - toRaid > 300) then
        toRaid = nil
    elseif Size() >= 2 and Flag(UnitIsGroupLeader) then
        toRaid = nil
        Convert()
    end
end

---------------------------------------------------------
--  SECTION: Arranging the raid
---------------------------------------------------------
-- The layout says which party each player is in. The game has a call that
-- moves a raid member to another party (SetRaidSubgroup) and one that swaps
-- two members (SwapRaidSubgroup); the leader or an assistant may use them.
-- It has none for the place inside a party, so a slot's place in its party is
-- not carried over.
-- A player's role in the game (UnitSetRole: tank, healer, damage) is set from
-- their main role here, for everyone on the group's list who has one.
-- One call at a time with a pause between, reading the raid afresh before
-- each: a member's raid index changes when somebody is moved, and the game
-- drops these calls when they come too quickly (Gargul's raid sorter spaces
-- them the same way). Other addons installed here use these calls on Forever
-- (Gargul, DBM, TrainerSpells); whether the game takes them from this one is
-- read back after each call, and said when it didn't.
local GAME_ROLE = { tank = "TANK", heal = "HEALER", melee = "DAMAGER", ranged = "DAMAGER" }
local MOVE_GAP, ROLE_GAP, SETTLE = 0.5, 0.2, 1.5
local TRIES = 4 -- the same move asked this often without the raid changing: the game isn't taking it
local job

local function MayArrange()
    return Flag(UnitIsGroupLeader) or (InRaid() and Flag(UnitIsGroupAssistant))
end

-- Everyone here, in the game's order: { { unit, name, index, sub } }. index
-- and sub (the party) only in a raid. Second value: name -> entry. Third: how
-- many each party holds.
local function Here()
    local list, by, count = {}, {}, {}
    local function Add(unit, index)
        local name = NS.UnitFull(unit)
        if not name or by[name] then return end
        local entry = { unit = unit, name = name }
        if index then
            local ok, _, _, sub = pcall(GetRaidRosterInfo, index)
            sub = ok and Plain(sub)
            if type(sub) ~= "number" then return end
            entry.index, entry.sub = index, sub
            count[sub] = (count[sub] or 0) + 1
        end
        list[#list + 1] = entry
        by[name] = entry
    end
    if InRaid() then
        for i = 1, 40 do Add("raid" .. i, i) end
    else
        Add("player")
        for i = 1, 4 do Add("party" .. i) end
    end
    return list, by, count
end

-- The players of the layout who are in the raid and in another party than the
-- layout's: { names in slot order }, and name -> the party wanted for everyone
-- of the layout who is here.
local function Misplaced(g, by)
    local _, at = NS.GroupSlots(g)
    local want, out = {}, {}
    for name, slot in pairs(at) do
        if by[name] then
            want[name] = math.ceil(slot / 5)
            if by[name].sub ~= want[name] then out[#out + 1] = name end
        end
    end
    table.sort(out, function(a, b) return at[a] < at[b] end)
    return out, want
end

-- The next call to make: { "set", name, index, party } when the party has
-- room, else { "swap", name, index, other's index, other's name } with someone
-- in that party who doesn't belong in it (best, one who belongs where this
-- player is now). A player already in their party is never moved, so every
-- call the game takes leaves one more player in place.
local function NextMove(g)
    local list, by, count = Here()
    local out, want = Misplaced(g, by)
    for _, name in ipairs(out) do
        local m, to = by[name], want[name]
        if (count[to] or 0) < 5 then return { "set", name, m.index, to } end
        local other
        for _, o in ipairs(list) do
            if o.sub == to and want[o.name] ~= to then
                if want[o.name] == m.sub then
                    other = o
                    break
                end
                other = other or o
            end
        end
        if other then return { "swap", name, m.index, other.index, other.name } end
    end
    return nil
end

local function RoleOf(unit)
    local ok, role = pcall(UnitGroupRolesAssigned, unit)
    return ok and Plain(role) or nil
end

-- The next player of the list whose role in the game isn't their main one
-- here. Each is asked once (tried).
local function NextRole(g, tried)
    local members = NS.Members(g)
    for _, u in ipairs((Here())) do
        local role = members[u.name] ~= nil and not tried[u.name] and GAME_ROLE[NS.RaidRole(g, u.name) or ""]
        if role and RoleOf(u.unit) ~= role then return u, role end
    end
    return nil
end

local function After(delay, fn)
    if C_Timer and C_Timer.After then C_Timer.After(delay, fn) else fn() end
end

local function Report()
    local j = job
    job = nil
    if not j then return end
    local _, by = Here()
    local left = InRaid() and #Misplaced(j.g, by) or 0
    local moved = math.max(0, j.before - left)
    local wrong = 0
    for name, role in pairs(j.tried) do
        if by[name] and RoleOf(by[name].unit) ~= role then wrong = wrong + 1 end
    end
    local set = j.roles - wrong
    local parts = {}
    if moved > 0 then parts[#parts + 1] = ("%d moved to their party"):format(moved) end
    if set > 0 then parts[#parts + 1] = ("%d %s set"):format(set, set == 1 and "role" or "roles") end
    if #parts == 0 and left == 0 and wrong == 0 then parts[1] = "everyone is where the layout has them, with their role" end
    if #parts > 0 then NS.Print(j.g.name .. ": " .. table.concat(parts, ", ") .. ".") end
    if left > 0 then
        NS.Print(("the game didn't take the move of %s; %d still in another party."):format(j.stuck or "a player", left))
    end
    if wrong > 0 then NS.Print(("the game didn't take %d of the roles."):format(wrong)) end
    if j.absent > 0 then NS.Print(("%d of the layout %s here."):format(j.absent, j.absent == 1 and "isn't" or "aren't")) end
    NS.Changed()
end

local function Step()
    local j = job
    if not j then return end
    if not Grouped() or not MayArrange() then
        job = nil
        NS.Print("stopped arranging: you are no longer leading the group.")
        return
    end
    if j.phase == "move" then
        local mv = j.canMove and InRaid() and NextMove(j.g)
        if mv then
            local key = mv[1] .. ":" .. mv[2] .. ":" .. tostring(mv[1] == "set" and mv[4] or mv[5])
            if key == j.last then j.same = j.same + 1 else j.last, j.same = key, 1 end
            if j.same > TRIES then
                j.stuck, j.phase = mv[2], "role"
            else
                if mv[1] == "set" then pcall(SetRaidSubgroup, mv[3], mv[4]) else pcall(SwapRaidSubgroup, mv[3], mv[4]) end
                j.asked = true
                return After(MOVE_GAP, Step)
            end
        else
            j.phase = "role"
        end
    end
    local u, role
    if j.canRole then u, role = NextRole(j.g, j.tried) end
    if u then
        j.tried[u.name], j.roles = role, j.roles + 1
        pcall(UnitSetRole, u.unit, role)
        j.asked = true
        return After(ROLE_GAP, Step)
    end
    -- the game says a new role back a moment later
    if j.asked then After(SETTLE, Report) else Report() end
end

function NS.Arranging() return job ~= nil end

-- Starts it. Returns whether it did.
function NS.ArrangeRaid(g)
    if not g or g.pickup then return false end
    if job then
        NS.Print("still arranging.")
        return false
    end
    if not Grouped() then
        NS.Print("you aren't in a group.")
        return false
    end
    if not MayArrange() then
        NS.Print("you need to be the leader or an assistant to arrange the group.")
        return false
    end
    if InCombatLockdown and InCombatLockdown() then
        NS.Print("not while you are in combat.")
        return false
    end
    local canMove = InRaid() and type(SetRaidSubgroup) == "function" and type(SwapRaidSubgroup) == "function"
        and type(GetRaidRosterInfo) == "function"
    local canRole = type(UnitSetRole) == "function" and type(UnitGroupRolesAssigned) == "function"
    if InRaid() and not canMove then NS.Print("this game has no call for moving raid members; the parties are left as they are.") end
    if not canRole then NS.Print("this game has no call for setting roles; they are left as they are.") end
    if not (canMove or canRole) then return false end
    local _, by = Here()
    local _, at = NS.GroupSlots(g)
    local absent = 0
    for name in pairs(at) do
        if not by[name] then absent = absent + 1 end
    end
    job = { g = g, phase = "move", canMove = canMove, canRole = canRole, tried = {}, roles = 0, same = 0,
        before = canMove and #Misplaced(g, by) or 0, absent = absent }
    Step()
    return true
end

---------------------------------------------------------
--  SECTION: Names to suggest
---------------------------------------------------------
local classByName
local function ClassToken(localized)
    localized = Plain(localized)
    if type(localized) ~= "string" then return nil end
    if not classByName then
        classByName = {}
        for _, t in ipairs({ LOCALIZED_CLASS_NAMES_MALE or false, LOCALIZED_CLASS_NAMES_FEMALE or false }) do
            if type(t) == "table" then
                for token, name in pairs(t) do classByName[name] = token end
            end
        end
    end
    local upper = localized:upper()
    return classByName[localized] or (RAID_CLASS_COLORS and RAID_CLASS_COLORS[upper] and upper) or nil
end

-- Everyone the player could mean: themselves (the group may be one they set up
-- for somebody else, so they aren't on its list unless they add themselves),
-- the party or raid, the friends list, the guild.
local known = {} -- name -> what the last look at those lists said about them, for the tooltips
local whoSeen = {} -- the players the last /who found: { name, cls, level, zone }
local whoLast      -- the text that /who was last asked for and has answered: { text, n, silent }

local function Text(v)
    v = Plain(v)
    return type(v) == "string" and v ~= "" and v or nil
end

-- more: { level, zone, rank, note } where the list has them
local function Candidates()
    local out, seen, me = {}, {}, NS.Me()
    local function Add(raw, class, source, online, more)
        local name = NS.Name(raw)
        if not name then return end
        if name == me then source, online = "you", true end
        local c = seen[name]
        if not c then
            c = { name = name, source = source, online = false, me = name == me }
            seen[name] = c
            out[#out + 1] = c
        end
        c.cls = c.cls or class or nil
        c.online = c.online or (online and true or false)
        if more then
            c.level = c.level or (type(Plain(more.level)) == "number" and more.level > 0 and more.level or nil)
            c.zone = c.zone or Text(more.zone)
            c.guildRank = c.guildRank or Text(more.rank)
            c.note = c.note or Text(more.note)
            c.friend = c.friend or more.friend
            c.guild = c.guild or more.guild
            c.who = c.who or more.who
        end
    end
    local okLv, myLevel = pcall(UnitLevel or function() end, "player")
    Add(me, NS.ReadRoster()[me], "you", true, { level = okLv and myLevel or nil })
    for name, class in pairs(NS.Roster()) do Add(name, class, "in your group", true) end
    local fl = C_FriendList
    if fl and fl.GetNumFriends and fl.GetFriendInfoByIndex then
        local okN, n = pcall(fl.GetNumFriends)
        n = okN and Plain(n)
        for i = 1, type(n) == "number" and n or 0 do
            local ok, info = pcall(fl.GetFriendInfoByIndex, i)
            if ok and type(info) == "table" then
                Add(info.name, ClassToken(info.className), "friend", Plain(info.connected),
                    { level = info.level, zone = info.area, note = info.notes, friend = true })
            end
        end
    end
    if GetNumGuildMembers and GetGuildRosterInfo and (not IsInGuild or IsInGuild()) then
        local okN, n = pcall(GetNumGuildMembers)
        n = okN and Plain(n)
        for i = 1, type(n) == "number" and n or 0 do
            local ok, name, rank, _, level, _, zone, note, _, online, _, class = pcall(GetGuildRosterInfo, i)
            if ok then
                Add(name, Plain(class), "guild", Plain(online), { level = level, zone = zone, rank = rank, note = note, guild = true })
            end
        end
    end
    for _, w in ipairs(whoSeen) do Add(w.name, w.cls, "/who", true, { level = w.level, zone = w.zone, who = true }) end
    known = seen
    return out
end

-- Whether each player in the party or raid is connected.
local function GroupOnline()
    local out = {}
    local function Add(unit)
        local okE, exists = pcall(UnitExists, unit)
        if not (okE and Plain(exists)) then return end
        local name = NS.UnitFull(unit)
        if not name then return end
        local ok, on = pcall(UnitIsConnected or function() end, unit)
        out[name] = not (ok and Plain(on) == false)
    end
    if IsInRaid and IsInRaid() then
        for i = 1, 40 do Add("raid" .. i) end
    elseif IsInGroup and IsInGroup() then
        for i = 1, 4 do Add("party" .. i) end
    end
    return out
end

-- Sets .online on the member rows: true, false, or nil when the game says
-- nothing about the player. It does for the party or raid, the guild, the
-- friends list and whoever the last /who found; for nobody else.
local function SetOnline(rows)
    Candidates() -- reads those lists into "known"
    local group = GroupOnline()
    for _, r in ipairs(rows) do
        local c = known[r.name]
        if r.me then
            r.online = true
        elseif group[r.name] ~= nil then
            r.online = group[r.name]
        elseif c then
            r.online = c.online
        else
            r.online = nil
        end
    end
end

-- Where a member stands right now: "in" (in my group), "away" (in it and
-- disconnected), "hold" (a placeholder), "on" (online, not in my group),
-- "off", or "unknown" when the game says nothing about them. item: a row
-- that SetOnline has been over.
function NS.StatusKey(item)
    if item.here or item.me then return item.online == false and "away" or "in" end
    if item.unsure then return "hold" end
    if item.online then return "on" end
    if item.online == false then return "off" end
    return "unknown"
end

-- The colours of the member list's status column, and the words for a tooltip.
NS.STATUS = {
    ["in"] = { 0.25, 1, 0.25, "In the group, online" },
    away = { 0.12, 0.45, 0.12, "In the group, offline" },
    on = { 1, 0.25, 0.25, "Online, not in the group" },
    off = { 0.53, 0.53, 0.53, "Offline" },
    unknown = { 0.53, 0.53, 0.53, "Online or not: not known" },
}

-- name -> status key for a group's members, for a page with no member rows of
-- its own (the compare view).
function NS.GroupStatus(g)
    local here, me, rows, out = NS.ReadRoster(), NS.Me(), {}, {}
    for _, name in ipairs(NS.MemberNames(g)) do
        rows[#rows + 1] = { name = name, here = here[name] ~= nil, me = name == me, unsure = g.unsure and g.unsure[name] or nil }
    end
    SetOnline(rows)
    for _, r in ipairs(rows) do out[r.name] = NS.StatusKey(r) end
    return out
end

-- The bar down the left edge of a layout slot, in the status colour. None on
-- an empty slot or a placeholder's (that one is filled orange already).
function NS.StatusMark(b, key)
    local s = key and NS.STATUS[key]
    if not b.status then
        if not s then return end
        b.status = b:CreateTexture(nil, "ARTWORK")
        b.status:SetWidth(3)
        b.status:SetPoint("TOPLEFT", 0, -2)
        b.status:SetPoint("BOTTOMLEFT", 0, 2)
    end
    b.statusKey = s and key or nil
    if s then b.status:SetColorTexture(s[1], s[2], s[3], 1) end
    b.status:SetShown(s and true or false)
end

local function ClassWord(token)
    if not token then return nil end
    return (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[token])
        or (token:sub(1, 1) .. token:sub(2):lower())
end

-- "Level 60 Warlock", where they are from, where they are, their note.
local function PlayerTip(owner, name, cls, extra)
    local c = known[name]
    cls = (c and c.cls) or cls
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    GameTooltip:AddLine("|c" .. NS.ClassColor(cls) .. name .. "|r")
    local level, class = c and c.level, ClassWord(cls)
    if level or class then
        GameTooltip:AddLine((level and ("Level " .. level .. " ") or "") .. (class or ""), 1, 1, 1)
    end
    if c then
        local from = {}
        if c.me then from[#from + 1] = "You" end
        if c.guild then from[#from + 1] = c.guildRank and ("Guild: " .. c.guildRank) or "Guild" end
        if c.friend then from[#from + 1] = "Friend" end
        if #from > 0 then GameTooltip:AddLine(table.concat(from, ", "), 1, 0.82, 0) end
        if not c.me then
            if c.online then
                GameTooltip:AddLine(c.zone and ("Online, in " .. c.zone) or "Online", 0.25, 1, 0.25)
            else
                GameTooltip:AddLine("Offline", 0.6, 0.6, 0.6)
            end
        end
        if c.note then GameTooltip:AddLine("\"" .. c.note .. "\"", 0.8, 0.8, 0.8, true) end
    else
        GameTooltip:AddLine("Not on your friends list or in your guild.", 0.6, 0.6, 0.6)
    end
    if extra then extra() end
    GameTooltip:Show()
end

-- The candidates that fit what was typed and aren't on the list yet: names that
-- start with it first, then names with a word that starts with it, then, of
-- the players /who found, names that have it anywhere (/who matches that way).
local function Suggest(g, text)
    text = strtrim(text or ""):lower()
    local members, out = NS.Members(g), {}
    for _, c in ipairs(Candidates()) do
        if members[c.name] == nil then
            local low = c.name:lower()
            local rank
            if text == "" or low:sub(1, #text) == text then
                rank = 0
            else
                for word in low:gmatch("%S+") do
                    if word:sub(1, #text) == text then rank = 1 end
                end
                if not rank and c.who and low:find(text, 1, true) then rank = 2 end
            end
            if rank then
                c.rank = rank
                out[#out + 1] = c
            end
        end
    end
    table.sort(out, function(a, b)
        if a.rank ~= b.rank then return a.rank < b.rank end
        if a.me ~= b.me then return a.me end
        if a.online ~= b.online then return a.online end
        return a.name:lower() < b.name:lower()
    end)
    return out
end

---------------------------------------------------------
--  SECTION: Looking a name up with /who
---------------------------------------------------------
local who       -- the lookup in flight: { g, text, id, friends }
local whoSeq = 0
local whoFrame = CreateFrame("Frame")
local AfterWho  -- set by the page: (text, added) once an answer is in

-- A placeholder that is being told who it is: { g, name }, from its menu. The
-- next player added to that group takes its place, with its slot and spec.
local replacing
local function AddPlayer(g, name, cls)
    local r = replacing
    if r and r.g == g and NS.IsPlaceholder(g, r.name) and NS.Members(g)[name] == nil then
        replacing = nil
        NS.ConfirmMember(g, r.name, name, cls)
        NS.Print(("%s: '%s' is %s."):format(g.name, r.name, name))
        return name
    end
    return NS.AddMember(g, name, cls)
end

-- The answer: the players with the text in their name (a /who also matches
-- guilds, zones and classes) become names to pick from. One whose whole name
-- was typed is added without a pick.
local function WhoDone(timedOut)
    local w = who
    if not w then return end
    who = nil
    whoFrame:UnregisterEvent("WHO_LIST_UPDATE")
    local fl = C_FriendList
    if fl.SetWhoToUi then pcall(fl.SetWhoToUi, false) end
    if w.friends then pcall(FriendsFrame.RegisterEvent, FriendsFrame, "WHO_LIST_UPDATE") end
    local found, seen = {}, {}
    if not timedOut then
        local okN, n = pcall(fl.GetNumWhoResults)
        n = okN and Plain(n)
        for i = 1, type(n) == "number" and n or 0 do
            local ok, info = pcall(fl.GetWhoInfo, i)
            local name = ok and type(info) == "table" and NS.Name(info.fullName)
            if name and not seen[name] and name:lower():find(w.text, 1, true) then
                seen[name] = true
                local class = Plain(info.filename) or ClassToken(info.classStr)
                local level = Plain(info.level)
                found[#found + 1] = { name = name, cls = type(class) == "string" and class or nil,
                    level = type(level) == "number" and level or nil, zone = Text(info.area), classStr = Text(info.classStr) }
            end
        end
    end
    whoSeen = found
    whoLast = { text = w.text, n = #found, silent = timedOut or nil }
    local g = w.g
    if NS.Group(g.id) == g then
        for _, c in ipairs(found) do
            if c.name:lower() == w.text and NS.Members(g)[c.name] == nil then
                AddPlayer(g, c.name, c.cls)
                NS.Print(("%s found: level %s %s. Added to %s."):format(c.name, tostring(c.level or "?"), c.classStr or "", g.name))
                whoLast = nil
                if AfterWho then AfterWho(w.text, true) end
                return
            end
        end
    end
    if #found > 0 then
        NS.Print(("/who found %d online for '%s'. Pick from the list under the box."):format(#found, w.typed))
    elseif timedOut then
        NS.Print(("/who gave no answer for '%s'. Enter adds it as a placeholder."):format(w.typed))
    else
        NS.Print(("/who found nobody online for '%s'. Enter adds it as a placeholder."):format(w.typed))
    end
    if AfterWho then AfterWho(w.text, false) end
end

-- Has to run from a key press or a click: the game only sends a /who then.
-- Returns whether a lookup is on its way.
local function AskWho(g, typed)
    local fl = C_FriendList
    if not (fl and fl.SendWho and fl.GetNumWhoResults and fl.GetWhoInfo) then return false end
    if who then
        NS.Print(("still looking for '%s' with /who."):format(who.typed))
        return true
    end
    whoSeq = whoSeq + 1
    who = { g = g, typed = typed, text = typed:lower(), id = whoSeq }
    -- the answer goes to WHO_LIST_UPDATE instead of chat, and the game's own Who
    -- pane is kept from reacting to a search it didn't start
    if fl.SetWhoToUi then pcall(fl.SetWhoToUi, true) end
    if FriendsFrame and FriendsFrame.IsEventRegistered and FriendsFrame:IsEventRegistered("WHO_LIST_UPDATE") then
        who.friends = pcall(FriendsFrame.UnregisterEvent, FriendsFrame, "WHO_LIST_UPDATE")
    end
    whoFrame:RegisterEvent("WHO_LIST_UPDATE")
    local ok = pcall(fl.SendWho, typed)
    if not ok then
        WhoDone(true)
        return true
    end
    local id = whoSeq
    C_Timer.After(6, function()
        if who and who.id == id then WhoDone(true) end
    end)
    return true
end
whoFrame:SetScript("OnEvent", function() WhoDone(false) end)

---------------------------------------------------------
--  SECTION: The group page
---------------------------------------------------------
-- Left: the member list, and under it the box that adds players. Right: the
-- layout, one box of five slots per party. A player is put in a slot by
-- dragging their line of the list onto it, or by clicking an empty slot and
-- picking from the bench. Dragging between slots swaps; dragging a slot's
-- player back onto the list benches them.
local frame, editor, emptyText, pickDD, list, sugList, addEdit, countText, sugPop, runButton, sortDD, roleText
local sugCatcher, sugOpen -- see CloseSuggestions
local arrangeButton
local classText, kindDD, sizeDD, sizeLabel, layoutHint
local groupMenu -- the Groups tab's own list of groups, each with a handle to drag it to its place
local roleDDs = {} -- the group's disenchanter and trash holder, in the bottom bar
local memberHeads = {} -- the member list's column headings: main, off
local nameEdit -- the group's name box; nameEdit.of: the group its text is of
local shown -- the group on screen
local boxes, slotButtons = {}, {} -- the party boxes, and every slot's button by slot number
local byName = {}                 -- the member rows on screen, by name
-- What the group brings is a table: boxes side by side under the counts, in the
-- style of the group boxes. Each box lists the sections of Buffs.lua named in
-- it, one under the other, a section's items in `cols` columns.
local BUFF_BOXES = {
    { width = 264, cols = 2, "buffs" },
    { width = 308, cols = 2, "debuffs" },
    { width = 122, cols = 1, "utility" },
    { width = 116, cols = 1, "single", "cooldowns" },
}
local BUFF_GAP, BUFF_ROW_H, BUFF_ROWS = 8, 15, 8
-- had, depends on a spec, missing: the ready check's tick, question mark and cross.
-- covered (not had, but another the group has gives the same): the tick in grey.
local STATE_ICON = {
    yes = "Interface\\RaidFrame\\ReadyCheck-Ready",
    maybe = "Interface\\RaidFrame\\ReadyCheck-Waiting",
    no = "Interface\\RaidFrame\\ReadyCheck-NotReady",
    covered = "Interface\\RaidFrame\\ReadyCheck-Ready",
}
local STATE_HEX = { yes = "ffffffff", maybe = "ffffd100", no = "ffff5555", covered = "ff808080" }
local buffBoxes, buffCells, buffHeads, buffNote = {}, {}, {}, nil -- the boxes; by section key: its cells, its heading

local LEFT_W = 350
local PANE_X = LEFT_W + 20
local BOX_W, BOX_GAP, SLOT_H, HEAD_H = 201, 10, 20, 18
local BOX_H = HEAD_H + 5 * SLOT_H + 6
local PER_ROW = 4
local BOXES_Y = -62

local function Capitalise(text)
    return (text:gsub("%S+", function(word)
        if word == word:lower() then return word:sub(1, 1):upper() .. word:sub(2) end
        return word
    end))
end

-- What was typed goes on the list as a placeholder. While one is being told
-- who it is, that one goes by this name instead, and is a placeholder still.
local function AddHeld(g, text)
    local name = NS.PlaceholderName(Capitalise(text))
    if not name then return nil end
    local r = replacing
    if r and r.g == g and NS.IsPlaceholder(g, r.name) then
        replacing = nil
        if name == r.name then return name end
        for have in pairs(NS.Members(g)) do
            if have ~= r.name and have:lower() == name:lower() then
                NS.Print(have .. " is already on the list.")
                return nil
            end
        end
        NS.ConfirmMember(g, r.name, name, nil, true)
        NS.Print(("'%s' goes by '%s' now, and is a placeholder still."):format(r.name, name))
        return name
    end
    local added, have = NS.AddPlaceholder(g, name)
    if added then
        NS.Print(("'%s' added as a placeholder. It becomes the player by that name when they join your group."):format(added))
    elseif have then
        NS.Print(have .. " is already on the list.")
    end
    return added
end

-- The suggestions are a list that drops down under the Add box while a name
-- is being typed there, and narrows with every letter. sugOpen: wanted on
-- screen. A pick, Escape or a click anywhere else puts it away, until the text
-- changes again.
local MEMBER_ROWS = 21          -- 20 players and one to spare, without scrolling
local SUG_W, SUG_ROWS = 360, 10
local function CloseSuggestions()
    sugOpen = false
    if sugPop then sugPop:Hide() end
    if sugCatcher then sugCatcher:Hide() end
end

-- A name is typed in the page's own box, or in one over a bench of the compare
-- view (NS.AddBox). addBox: the one typed in last. Each knows the group it
-- adds to (box.groupOf), and the list of matches drops down under it.
local addBox
-- The box in use and its group. A box that is out of sight doesn't count.
local function ActiveBox()
    local box = (addBox and addBox:IsVisible() and addBox) or addEdit
    if not (box and box:IsVisible()) then return nil end
    return box, box.groupOf()
end

local function AddCandidate(c)
    local box, g = ActiveBox()
    if not g then return end
    AddPlayer(g, c.name, c.cls)
    box:SetText("")
    CloseSuggestions()
    -- ready for the next name
    box:SetFocus()
end

local RefreshSuggestions

-- Enter in the box: the suggestion it names. A name that is nobody's is looked
-- up with /who first, and the players found are listed to pick from; when
-- that found nobody, Enter again keeps the name as typed, as a placeholder.
-- Returns true when the box and what drops down under it are to stay.
local function AddTyped()
    local box, g = ActiveBox()
    local text = box and strtrim(box:GetText() or "") or ""
    if text == "" or not g then return end
    local sug = Suggest(g, text)
    local pick
    for _, c in ipairs(sug) do
        if c.name:lower() == text:lower() then pick = c end
    end
    if not pick and #sug == 1 then pick = sug[1] end
    if pick then
        AddCandidate(pick)
        return
    end
    local on = NS.MatchName(text, NS.MemberNames(g))
    if on then
        NS.Print(on .. " is already on the list.")
        box:SetText("")
        return
    end
    local asked = whoLast and whoLast.text == text:lower()
    if asked and whoLast.n > 0 then
        NS.Print("pick a player from the list, or type the whole name.")
        return true
    end
    if not asked and AskWho(g, text) then
        sugOpen = true
        RefreshSuggestions()
        return true
    end
    AddHeld(g, text)
    box:SetText("")
    whoLast = nil
end

---------------------------------------------------------
--  SECTION: Dragging a player
---------------------------------------------------------
local drag     -- the player in hand: { name, from = the slot they were taken from, if any }
local dragTag  -- their name, following the cursor
local dragged  -- true for the rest of the frame a drag ended in: that release is no click

-- What the cursor is over: a slot's number, "bench" for the member list, or nil.
local function DragTarget()
    if not shown then return nil end
    for slot = 1, NS.GroupSize(shown) do
        local b = slotButtons[slot]
        if b and b:IsVisible() and b:IsMouseOver() then return slot end
    end
    if list:IsMouseOver() then return "bench" end
    return nil
end

local function MarkTarget(target)
    for slot, b in pairs(slotButtons) do b.drop:SetShown(slot == target) end
end

local function StartDrag(name, from)
    if not (shown and name) then return end
    UI.CloseMenu()
    GameTooltip:Hide()
    if not dragTag then
        dragTag = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
        dragTag:SetFrameStrata("TOOLTIP")
        dragTag:SetSize(170, 22)
        dragTag:EnableMouse(false)
        UI.Backdrop(dragTag, 0.06, 0.06, 0.07, 0.95)
        dragTag.text = UI.Text(dragTag, "")
        dragTag.text:SetPoint("LEFT", 6, 0)
        dragTag.text:SetPoint("RIGHT", -6, 0)
        dragTag.text:SetWordWrap(false)
        NS.NoteThemeFonts(dragTag)
        dragTag:SetScript("OnUpdate", function(self)
            local x, y = GetCursorPosition()
            local scale = UIParent:GetEffectiveScale()
            self:ClearAllPoints()
            self:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / scale + 14, y / scale - 6)
            MarkTarget(DragTarget())
        end)
    end
    drag = { name = name, from = from }
    dragTag.text:SetText("|c" .. NS.ClassColor(NS.Members(shown)[name] or nil) .. name .. "|r")
    dragTag:Show()
end

-- Let go: onto a slot places them there, onto the list benches a placed player.
local function EndDrag()
    local d = drag
    drag = nil
    if dragTag then dragTag:Hide() end
    MarkTarget(nil)
    if not d then return end
    dragged = true
    C_Timer.After(0, function() dragged = nil end)
    if not shown then return end
    local target = DragTarget()
    if type(target) == "number" then
        NS.PlaceMember(shown, d.name, target)
    elseif target == "bench" and d.from then
        NS.Unplace(shown, d.name)
    end
end

---------------------------------------------------------
--  SECTION: The member list
---------------------------------------------------------
-- A row: its number, the name, "DE" for the disenchanter, the main spec's
-- icon, the offspec's, the party ("G3") and whether they are here. The two
-- spec columns have headings over the list. DE is always left of the spec
-- icons. The number is the row's place in the list as it is sorted: it counts
-- the members, it is not a player's own.
-- The role's symbol (tank, healer, melee, ranged) stands between the number
-- and the name. The Main and Offspec columns are the specs' icons; only a
-- player with no spec to pick from has a second role's symbol under Offspec.
local COL_ROLE = 22
local COL_NAME, NAME_W = 42, 112
local COL_DE = 156
local COL_MAIN, MAIN_W = 174, 36
local COL_OFF, OFF_W = 212, 48
local COL_PARTY = 264

-- A placeholder's line or slot has a fill behind it: it still needs somebody.
local HOLD = "|cffffa030"
function NS.HoldMark(frame, on)
    if not frame.holdMark then
        if not on then return end
        frame.holdMark = frame:CreateTexture(nil, "BACKGROUND", nil, 1)
        frame.holdMark:SetAllPoints()
        frame.holdMark:SetColorTexture(1, 0.55, 0.1, 0.3)
    end
    frame.holdMark:SetShown(on and true or false)
end

local function RenderMember(row, item)
    if not row.state then
        row.state = UI.Text(row, "", "GameFontHighlightSmall")
        row.state:SetPoint("RIGHT", row, "RIGHT", -4, 0)
        local function Cell(x, w, justify)
            local fs = UI.Text(row, "", "GameFontHighlightSmall")
            fs:SetPoint("LEFT", row, "LEFT", x, 0)
            fs:SetWidth(w)
            fs:SetJustifyH(justify)
            fs:SetWordWrap(false)
            return fs
        end
        row.num = Cell(0, 18, "RIGHT")
        -- "mark": the main role's symbol
        row.mark = Cell(COL_ROLE, 16, "CENTER")
        row.main = Cell(COL_MAIN, MAIN_W, "CENTER")
        row.off = Cell(COL_OFF, OFF_W, "CENTER")
        row.de = Cell(COL_DE, 20, "LEFT")
        -- which group of five they are in ("G3"); nothing for the bench
        row.party = Cell(COL_PARTY, 24, "LEFT")
        -- inspected today (green) or before today (amber): Gear.lua
        row.scan = NS.ScanMark(row)
        row.scan:SetPoint("LEFT", row, "LEFT", COL_PARTY + 20, 0)
        -- a line over the first player of each role, when the list is sorted by role
        row.divider = row:CreateTexture(nil, "ARTWORK")
        row.divider:SetHeight(1)
        row.divider:SetPoint("TOPLEFT", 2, 0)
        row.divider:SetPoint("TOPRIGHT", -2, 0)
        row:SetScript("OnEnter", function(self)
            local m = self.item
            if not m or drag then return end
            PlayerTip(self, m.name, m.cls, function()
                if m.unsure then
                    GameTooltip:AddLine("Placeholder: no character behind this name yet.", 1, 0.63, 0.19)
                    GameTooltip:AddLine("Becomes the player by this name when they join.", 1, 0.63, 0.19)
                end
                for _, line in ipairs(shown and NS.RaidRoleLines(shown, m.name) or {}) do GameTooltip:AddLine(line, 1, 0.82, 0) end
                GameTooltip:AddLine(m.party and ("In group " .. m.party) or "On the bench", 1, 1, 1)
                local read = NS.ScanText(m.name)
                if read then GameTooltip:AddLine(read, 0.6, 0.6, 0.6) end
                GameTooltip:AddLine("Drag onto a slot to place them", 0.6, 0.6, 0.6)
                GameTooltip:AddLine(m.unsure and "Click to set the class and spec, right-click for more"
                    or "Click to set the spec, right-click to invite or remove", 0.6, 0.6, 0.6)
            end)
        end)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
        row:RegisterForDrag("LeftButton")
        row:SetScript("OnDragStart", function(self)
            if self.item then StartDrag(self.item.name, self.item.slot) end
        end)
        row:SetScript("OnDragStop", EndDrag)
    end
    UI.RenderRow(row, "|c" .. NS.ClassColor(item.cls) .. item.name .. "|r")
    NS.HoldMark(row, item.unsure)
    row.text:ClearAllPoints()
    row.text:SetPoint("LEFT", row, "LEFT", COL_NAME, 0)
    row.text:SetWidth(NAME_W)
    row.num:SetText(item.n and ("|cff888888" .. item.n .. "|r") or "")
    row.mark:SetText(NS.RoleIcon(item.role, 14))
    local main, off = "", ""
    if shown then
        main, off = NS.SpecCells(shown, item.name, 15)
        -- without a spec the main cell would be the role's symbol again: it is in front already
        if not NS.Specs(shown, item.name) then main = "" end
    end
    row.main:SetText(main ~= "" and main or "|cff555555-|r")
    row.off:SetText(off)
    row.de:SetText(item.de and "|cffffd100DE|r" or "")
    row.party:SetText(item.party and ("|cffffd100G" .. item.party .. "|r") or "")
    NS.SetScanMark(row.scan, item.name)
    local ar, ag, ab = NS.AccentColor()
    row.divider:SetColorTexture(ar, ag, ab, 0.7)
    row.divider:SetShown(item.first and true or false)
    -- online or offline as the text; the colour says whether they are in the
    -- group: green in it, red online and not in it, grey offline or not known
    local state
    if item.here or item.me then
        state = "|cff40ff40" .. (item.online == false and "offline" or "online") .. "|r"
    elseif item.unsure then
        state = HOLD .. "placeholder|r"
    elseif item.online then
        state = "|cffff4040online|r"
    elseif item.online == false then
        state = "|cff888888offline|r"
    else
        state = "|cff888888unknown|r"
    end
    row.state:SetText(state)
end

local function RenderSuggestion(row, c)
    if not row.state then
        row.state = UI.Text(row, "", "GameFontHighlightSmall")
        row.state:SetPoint("RIGHT", row, "RIGHT", -6, 0)
        row:SetScript("OnEnter", function(self)
            local s = self.item
            if not s then return end
            PlayerTip(self, s.name, s.cls, function()
                GameTooltip:AddLine("Click to add to the group", 0.6, 0.6, 0.6)
            end)
        end)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    -- the class's colour whether they are online or not: the line says "offline" itself
    UI.RenderRow(row, "|c" .. NS.ClassColor(c.cls) .. c.name .. "|r")
    row.state:SetText("|cff888888" .. c.source .. (c.source == "/who" and c.level and (", level " .. c.level) or "")
        .. (c.online and "" or ", offline") .. "|r")
end

-- The grey words in the page's Add box: who a placeholder is, while that is
-- being asked. Asking ends when the group on screen is another or the
-- placeholder is gone.
local function ReplaceHint()
    if not addEdit then return end
    local r = replacing
    if r and not (r.g == shown and NS.IsPlaceholder(r.g, r.name)) then replacing, r = nil, nil end
    if not (r or addEdit.hint) then return end
    if not addEdit.hint then
        addEdit.hint = UI.Text(addEdit, "", "GameFontDisableSmall")
        addEdit.hint:SetPoint("LEFT", 2, 0)
    end
    addEdit.hint:SetText(r and (HOLD .. "Who is " .. r.name .. "?|r") or "")
    addEdit.hint:SetShown(strtrim(addEdit:GetText() or "") == "")
end

-- From a placeholder's menu: the Add box asks who it is.
local function StartReplacing(name)
    if not (shown and addEdit and NS.IsPlaceholder(shown, name)) then return end
    addEdit:SetText("")
    replacing = { g = shown, name = name }
    ReplaceHint()
    addEdit:SetFocus()
end

local ClassMenu -- a placeholder's classes to pick from: under Classes()

-- rolesOnly: the left-click menu, the roles (and out of the layout, for a
-- placed player). Else the right-click one, with inviting and removing too.
-- anchor: what the menu hangs from; the cursor when left out.
-- A placeholder's has its class first, which is picked by hand, and has
-- nobody to inspect. It can be invited: the name may be a player's after all.
local function MemberMenu(item, rolesOnly, anchor)
    local hold = shown and NS.IsPlaceholder(shown, item.name)
    local items = {}
    if hold then
        local cls = NS.Members(shown)[item.name]
        items[1] = { value = "class", line = true, label = "Class: "
            .. (cls and ("|c" .. NS.ClassColor(cls) .. ClassWord(cls) .. "|r") or "|cff888888not set|r") .. "  |cff888888(click to change)|r" }
    end
    if shown then NS.RaidRoleMenu(items, shown, item.name) end
    local slot = shown and NS.SlotOf(shown, item.name)
    if slot then
        items[#items + 1] = { value = "unplace", label = "Take out of the layout" }
    elseif not rolesOnly then
        items[#items + 1] = { value = "place", label = "Put in the first free slot" }
    end
    if not rolesOnly then
        if hold then
            items[#items + 1] = { value = "is", label = "Replace with a character" }
        else
            -- the gear window, with when they were last inspected
            local read = NS.ScanText(item.name, true)
            items[#items + 1] = { value = "gear", label = "Inspect" .. (read and ("  |cff888888" .. read .. "|r") or "") }
        end
        if not item.here and not item.me then items[#items + 1] = { value = "invite", label = "Invite |c" .. NS.ClassColor(item.cls) .. item.name .. "|r" } end
        items[#items + 1] = { value = "remove", label = "Remove from the list" }
    end
    UI.OpenMenu(anchor or NS.AtCursor(), items, nil, function(v)
        if not shown then return end
        if v == "class" then
            ClassMenu(item.name, anchor)
        elseif v == "is" then
            StartReplacing(item.name)
        elseif NS.PickRaidRole(shown, item.name, v) then
            return
        elseif v == "unplace" then
            NS.Unplace(shown, item.name)
        elseif v == "place" then
            local slots = NS.GroupSlots(shown)
            for free = 1, NS.GroupSize(shown) do
                if slots[free] == nil then
                    NS.PlaceMember(shown, item.name, free)
                    return
                end
            end
            NS.Print("every slot is taken. Pick a bigger raid size, or drag them onto a slot to swap.")
        elseif v == "gear" then
            NS.ShowGear(item.name, item.cls)
        elseif v == "invite" then
            if MayInvite() then Invite(item.name) else NS.Print("you need to be the leader or an assistant to invite.") end
        elseif v == "remove" then
            NS.RemoveMember(shown, item.name)
        end
    end)
end

-- The line under the matches: what was typed, as a placeholder.
local function HoldLine()
    local b = CreateFrame("Button", nil, sugPop)
    b:SetHeight(20)
    b:SetPoint("BOTTOMLEFT", 2, 2)
    b:SetPoint("BOTTOMRIGHT", -2, 2)
    local rule = b:CreateTexture(nil, "ARTWORK")
    rule:SetHeight(1)
    rule:SetPoint("TOPLEFT", 4, 1)
    rule:SetPoint("TOPRIGHT", -4, 1)
    rule:SetColorTexture(0.25, 0.25, 0.28, 1)
    local hover = b:CreateTexture(nil, "HIGHLIGHT")
    hover:SetAllPoints()
    hover:SetColorTexture(1, 1, 1, 0.08)
    b.text = UI.Text(b, "", "GameFontHighlightSmall")
    b.text:SetPoint("LEFT", 6, 0)
    b.text:SetPoint("RIGHT", -6, 0)
    b.text:SetJustifyH("LEFT")
    b.text:SetWordWrap(false)
    b:SetScript("OnClick", function(self)
        local box, g = ActiveBox()
        if not (g and self.name) then return end
        AddHeld(g, self.name)
        box:SetText("")
        CloseSuggestions()
        box:SetFocus()
    end)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("Click to add the name with no character behind it.", 1, 1, 1)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    if NS.NoteThemeFonts then NS.NoteThemeFonts(b) end -- made after the window was themed
    return b
end

function RefreshSuggestions()
    local box, g = ActiveBox()
    if not g then return CloseSuggestions() end
    local text = strtrim(box:GetText() or "")
    -- the box emptied: the /who answer is forgotten. Another name: Enter looks that one up.
    if text == "" then whoSeen = {} end
    if whoLast and whoLast.text ~= text:lower() then whoLast = nil end
    -- nothing to drop down: the guild isn't gone through for it
    if text == "" or not sugOpen then
        if sugPop:IsShown() then CloseSuggestions() end
        return
    end
    local sug = Suggest(g, text)
    sugList:SetData(sug)
    -- as many lines as there are matches, up to SUG_ROWS; the rest is scrolled to
    local n = math.min(#sug, SUG_ROWS)
    sugList:SetShown(n > 0)
    if n > 0 then sugList:SetVisibleRows(n) end
    -- nobody to list: what Enter does next
    local low, note = text:lower(), "No friend or guild member matches. Enter looks it up with /who."
    if who and who.text == low then
        note = "Looking up with /who..."
    elseif whoLast and whoLast.text == low and whoLast.n == 0 then
        note = (whoLast.silent and "/who gave no answer." or "/who found nobody online.") .. " Enter adds it as a placeholder."
    end
    sugPop.note:SetText(note)
    sugPop.note:SetShown(n == 0)
    sugPop.note:ClearAllPoints()
    sugPop.note:SetPoint("TOPLEFT", 8, -6)
    -- under them: what was typed as a placeholder, unless the list has that name
    local held = NS.PlaceholderName(Capitalise(text))
    for have in pairs(NS.Members(g)) do
        if held and have:lower() == held:lower() then held = nil end
    end
    sugPop.hold = sugPop.hold or HoldLine()
    sugPop.hold.name = held
    sugPop.hold.text:SetText(held and (HOLD .. "Add \"" .. held .. "\" as a placeholder|r") or "")
    sugPop.hold:SetShown(held ~= nil)
    sugPop:SetHeight((n > 0 and (n * 20 + 4) or 24) + (held and 22 or 0))
    -- under the box in use; from a box at the window's right edge it opens to the left
    sugPop:ClearAllPoints()
    if box.popRight then
        sugPop:SetPoint("TOPRIGHT", box, "BOTTOMRIGHT", 6, -2)
    else
        sugPop:SetPoint("TOPLEFT", box, "BOTTOMLEFT", -6, -2)
    end
    sugCatcher:Show()
    sugPop:Show()
end

-- A /who answered: its players are in the list under the box, if the box still
-- has what was asked for. added: the whole name was typed, and they are on the list.
AfterWho = function(text, added)
    local box = ActiveBox()
    if not box then return end
    if strtrim(box:GetText() or ""):lower() ~= text then return RefreshSuggestions() end
    if added then
        box:SetText("")
        CloseSuggestions()
    else
        sugOpen = true
        RefreshSuggestions()
    end
end

-- A box to type a name in. groupOf: returns the group it adds to. opts.hint:
-- grey words in the box while it is empty; opts.popRight: its matches open to
-- the left. A box of its own rather than the kit's: the kit's saves when focus
-- is lost, and a click on a suggestion takes the focus away first.
local function MakeAddBox(parent, groupOf, name, opts)
    local box = CreateFrame("EditBox", name, parent, "InputBoxTemplate")
    box:SetSize(180, 20)
    box:SetAutoFocus(false)
    box:SetMaxLetters(40)
    box.groupOf = groupOf
    box.popRight = opts and opts.popRight or nil
    if opts and opts.hint then
        box.hint = UI.Text(box, opts.hint, "GameFontDisableSmall")
        box.hint:SetPoint("LEFT", 2, 0)
    end
    box:SetScript("OnTextChanged", function(self)
        local text = strtrim(self:GetText() or "")
        if self.hint then self.hint:SetShown(text == "") end
        -- an empty box that isn't the one in use has nothing to say
        if text == "" and addBox ~= nil and addBox ~= self and addBox:IsVisible() then return end
        addBox = self
        sugOpen = text ~= ""
        RefreshSuggestions()
    end)
    box:SetScript("OnEnterPressed", function(self)
        addBox = self
        if not AddTyped() then CloseSuggestions() end
    end)
    box:SetScript("OnEscapePressed", function(self)
        self:SetText("")
        self:ClearFocus()
        CloseSuggestions()
        if replacing then
            replacing = nil
            ReplaceHint()
        end
    end)
    -- left with nothing typed: a placeholder is no longer asked about
    box:SetScript("OnEditFocusLost", function(self)
        if replacing and self == addEdit and strtrim(self:GetText() or "") == "" then
            replacing = nil
            ReplaceHint()
        end
    end)
    -- back in the box with a name half typed: its matches again
    box:SetScript("OnEditFocusGained", function(self)
        addBox = self
        if strtrim(self:GetText() or "") ~= "" then
            sugOpen = true
            RefreshSuggestions()
        end
    end)
    box:SetScript("OnEnter", function(self)
        if sugPop:IsShown() then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Type a name to search friends, guild and group.", 1, 1, 1)
        GameTooltip:AddLine("Enter adds it. An unknown name is looked up with /who, to pick from.", 1, 1, 1)
        GameTooltip:Show()
    end)
    box:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return box
end
NS.AddBox = MakeAddBox

---------------------------------------------------------
--  SECTION: The layout
---------------------------------------------------------
-- An empty slot: the bench to pick from.
local function BenchMenu(button)
    local items = {}
    for _, name in ipairs(NS.Bench(shown)) do
        local role = NS.RaidRoleText(shown, name)
        items[#items + 1] = { value = name,
            label = ("|c%s%s|r  |cff888888%s|r"):format(NS.ClassColor(NS.Members(shown)[name] or nil), name, role)
                .. (NS.IsPlaceholder(shown, name) and ("  " .. HOLD .. "placeholder|r") or "") }
    end
    if #items == 0 then items[1] = { value = "", label = "|cff888888Nobody on the bench|r" } end
    local slot = button.slot
    UI.OpenMenu(button, items, nil, function(v)
        if shown and v ~= "" then NS.PlaceMember(shown, v, slot) end
    end)
end

local function SlotButton(box, i)
    local b = CreateFrame("Button", nil, box)
    b:SetHeight(SLOT_H)
    b:SetPoint("TOPLEFT", 2, -HEAD_H - 2 - (i - 1) * SLOT_H)
    b:SetPoint("RIGHT", box, "RIGHT", -2, 0)
    b.back = b:CreateTexture(nil, "BACKGROUND")
    b.back:SetAllPoints()
    b.back:SetColorTexture(1, 1, 1, i % 2 == 1 and 0.04 or 0.02)
    -- where a dragged player would land
    b.drop = b:CreateTexture(nil, "BORDER")
    b.drop:SetAllPoints()
    b.drop:Hide()
    local hover = b:CreateTexture(nil, "HIGHLIGHT")
    hover:SetAllPoints()
    hover:SetColorTexture(1, 1, 1, 0.08)
    b.text = UI.Text(b, "")
    b.text:SetPoint("LEFT", 6, 0)
    b.text:SetWidth(118)
    b.text:SetWordWrap(false)
    b.role = UI.Text(b, "", "GameFontHighlightSmall")
    b.role:SetPoint("RIGHT", -5, 0)
    b.role:SetWidth(66)
    b.role:SetJustifyH("RIGHT")
    b.role:SetWordWrap(false)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:RegisterForDrag("LeftButton")
    b:SetScript("OnClick", function(self, mouse)
        if dragged or drag or not shown then return end
        local m = self.name and byName[self.name]
        if m then
            MemberMenu(m, mouse ~= "RightButton", self)
        elseif mouse ~= "RightButton" then
            BenchMenu(self)
        end
    end)
    b:SetScript("OnDragStart", function(self)
        if self.name then StartDrag(self.name, self.slot) end
    end)
    b:SetScript("OnDragStop", EndDrag)
    b:SetScript("OnEnter", function(self)
        if drag then return end
        local m = self.name and byName[self.name]
        if not m then
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine("Empty slot")
            GameTooltip:AddLine("Click to pick a player from the bench,", 1, 1, 1)
            GameTooltip:AddLine("or drag one here from the list.", 1, 1, 1)
            GameTooltip:Show()
            return
        end
        PlayerTip(self, m.name, m.cls, function()
            for _, line in ipairs(shown and NS.RaidRoleLines(shown, m.name) or {}) do GameTooltip:AddLine(line, 1, 0.82, 0) end
            local s = NS.STATUS[NS.StatusKey(m)]
            if s then GameTooltip:AddLine(s[4], s[1], s[2], s[3]) end
            GameTooltip:AddLine("Drag onto another slot to swap, onto the list to bench", 0.6, 0.6, 0.6)
            GameTooltip:AddLine("Click to set the spec, right-click for more", 0.6, 0.6, 0.6)
        end)
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return b
end

local function PartyBox(parent, n)
    local box = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    box:SetSize(BOX_W, BOX_H)
    UI.Backdrop(box, 0.03, 0.03, 0.035, 0.95)
    box.title = UI.Text(box, "", "GameFontNormalSmall")
    box.title:SetPoint("TOPLEFT", 6, -4)
    box.count = UI.Text(box, "", "GameFontDisableSmall")
    box.count:SetPoint("TOPRIGHT", -6, -4)
    box.slots = {}
    for i = 1, 5 do
        local b = SlotButton(box, i)
        b.slot = (n - 1) * 5 + i
        box.slots[i] = b
        slotButtons[b.slot] = b
    end
    local col, line = (n - 1) % PER_ROW, math.floor((n - 1) / PER_ROW)
    box:SetPoint("TOPLEFT", parent, "TOPLEFT", PANE_X + col * (BOX_W + BOX_GAP), BOXES_Y - line * (BOX_H + BOX_GAP))
    return box
end

-- The classes the game has, in its own order where it gives one.
local classOrder
local function Classes()
    if classOrder then return classOrder end
    classOrder = {}
    if type(CLASS_SORT_ORDER) == "table" and #CLASS_SORT_ORDER > 0 then
        for _, token in ipairs(CLASS_SORT_ORDER) do classOrder[#classOrder + 1] = token end
    else
        local from = (type(LOCALIZED_CLASS_NAMES_MALE) == "table" and next(LOCALIZED_CLASS_NAMES_MALE) and LOCALIZED_CLASS_NAMES_MALE)
            or RAID_CLASS_COLORS or {}
        for token in pairs(from) do classOrder[#classOrder + 1] = token end
        table.sort(classOrder)
    end
    return classOrder
end

-- A placeholder's class, picked by hand. With one picked, its menu opens
-- again: the class has just given it specs to pick from.
ClassMenu = function(name, anchor)
    local g = shown
    if not NS.IsPlaceholder(g, name) then return end
    local items = {}
    for _, token in ipairs(Classes()) do
        items[#items + 1] = { value = token, label = "|c" .. NS.ClassColor(token) .. ClassWord(token) .. "|r" }
    end
    items[#items].line = true
    items[#items + 1] = { value = "", label = "No class" }
    UI.OpenMenu(anchor or NS.AtCursor(), items, NS.Members(g)[name] or "", function(v)
        if shown ~= g or not NS.SetMemberClass(g, name, v ~= "" and v or nil) then return end
        if v ~= "" then MemberMenu({ name = name, cls = v, unsure = true }, true, anchor) end
    end)
end

-- What the group brings, by the rules in Buffs.lua. A buff or debuff has a
-- tick, a question mark (it depends on a player's spec) or a cross; one the
-- group has no use for, because another it has gives the same, is grey and
-- not counted. Utility and cooldowns have the number of players who bring them.
local function RefreshBuffs(players)
    -- the same players with the same specs as last time: it is drawn already
    local key = {}
    for i, p in ipairs(players) do
        key[i] = table.concat({ p.name, tostring(p.cls), tostring(p.role), tostring(p.spec) }, "\1")
    end
    key = table.concat(key, "\2")
    if buffBoxes.key == key then return end
    buffBoxes.key = key
    local sections = #players > 0 and NS.BuffSummary(players) or nil
    for _, box in ipairs(buffBoxes) do box:SetShown(sections ~= nil) end
    for _, section in ipairs(sections or {}) do
        local cells, have = buffCells[section.key] or {}, 0
        for i, item in ipairs(section.items) do
            local cell = cells[i]
            if item.state == "yes" then have = have + 1 end
            if cell then
                cell.item, cell.state, cell.covered = item, item.state, item.covered
                if section.count then
                    local n, m = #item.sure, #item.maybe
                    cell.name:SetText(n + m == 0 and ("|cffff5555" .. item.name .. "|r") or item.name)
                    cell.count:SetText((n + m == 0 and "|cffff55550|r") or (n == 0 and ("|cffffd100" .. m .. "?|r"))
                        or ("|cff40ff40%d|r%s"):format(n, m > 0 and ("|cffffd100+" .. m .. "?|r") or ""))
                else
                    local look = item.covered and "covered" or item.state
                    cell.name:SetText("|c" .. STATE_HEX[look] .. item.name .. "|r")
                    -- iconOf: what the texture shows, so it is only set when it changes
                    if cell.iconOf ~= STATE_ICON[look] then
                        cell.iconOf = STATE_ICON[look]
                        cell.icon:SetTexture(cell.iconOf)
                    end
                    cell.icon:SetDesaturated(look == "covered")
                    cell.icon:SetAlpha(look == "covered" and 0.6 or 1)
                end
            end
        end
        local head = buffHeads[section.key]
        -- out of the ones the group has a use for
        if head then head.tally:SetText(section.count and "" or (have .. "/" .. (#section.items - section.covered))) end
    end
    buffNote:SetText(sections and (("|T%s:12|t has   |T%s:12|t depends on a spec   |T%s:12|t missing   |cff808080grey|r another gives the same.   "):format(
        STATE_ICON.yes, STATE_ICON.maybe, STATE_ICON.no)
        .. "Hover a row for who brings it. Rules: " .. NS.BUFFS_FROM .. ", " .. NS.BUFFS_READ .. ".") or "")
end

-- Who brings the thing in one row of the table.
local function BuffTip(cell)
    local item = cell.item
    if not item then return end
    local function Who(name, mark)
        local m = byName[name]
        return "|c" .. NS.ClassColor(m and m.cls or nil) .. name .. "|r" .. (mark or "")
    end
    GameTooltip:SetOwner(cell, "ANCHOR_RIGHT")
    GameTooltip:AddLine(item.name)
    -- what it does, in a line
    if item.what then GameTooltip:AddLine(item.what, 1, 1, 1, true) end
    if item.need > 1 then
        GameTooltip:AddLine(("Takes %d players, has %d"):format(item.need, #item.sure), 0.6, 0.6, 0.6)
    end
    for _, name in ipairs(item.sure) do GameTooltip:AddLine(Who(name), 1, 1, 1) end
    for _, name in ipairs(item.maybe) do GameTooltip:AddLine(Who(name, "  |cffffd100depends on their spec|r"), 1, 1, 1) end
    if #item.maybe > 0 then GameTooltip:AddLine("Set a player's spec in their menu to settle it", 0.6, 0.6, 0.6) end
    if item.covered then
        GameTooltip:AddLine("Not needed: " .. item.covered .. " gives the same", 0.6, 0.6, 0.6, true)
    elseif #item.sure + #item.maybe == 0 then
        GameTooltip:AddLine("Nobody brings it", 1, 0.33, 0.33)
    end
    -- a row the group is short of (red): the classes that could bring it, and
    -- the specs where it takes one
    if item.state == "no" and not item.covered then
        GameTooltip:AddLine("Could bring it:", 0.6, 0.6, 0.6)
        for _, src in ipairs(item.from or {}) do
            local line = "|c" .. NS.ClassColor(src.cls) .. ClassWord(src.cls) .. "|r"
            if src.specs then
                local specs = {}
                for i, spec in ipairs(src.specs) do specs[i] = NS.SpecIcon(spec, 13) .. " " .. spec.label end
                line = line .. ": " .. table.concat(specs, ", ")
            else
                line = line .. " |cff999999(any spec)|r"
            end
            GameTooltip:AddLine(line, 1, 1, 1)
        end
    end
    GameTooltip:Show()
end

-- One row of the table. counted: it has a number on the right instead of a mark
-- on the left.
local function BuffCell(box, counted)
    local cell = CreateFrame("Button", nil, box)
    cell.stripe = cell:CreateTexture(nil, "BACKGROUND")
    cell.stripe:SetAllPoints()
    cell.stripe:SetColorTexture(1, 1, 1, 0.035)
    cell.stripe:Hide()
    local hover = cell:CreateTexture(nil, "HIGHLIGHT")
    hover:SetAllPoints()
    hover:SetColorTexture(1, 1, 1, 0.08)
    cell.name = UI.Text(cell, "", "GameFontHighlightSmall")
    cell.name:SetJustifyH("LEFT")
    cell.name:SetWordWrap(false)
    if counted then
        cell.count = UI.Text(cell, "", "GameFontHighlightSmall")
        cell.count:SetPoint("RIGHT", -5, 0)
        cell.name:SetPoint("LEFT", 5, 0)
        cell.name:SetPoint("RIGHT", cell.count, "LEFT", -4, 0)
    else
        cell.icon = cell:CreateTexture(nil, "ARTWORK")
        cell.icon:SetSize(12, 12)
        cell.icon:SetPoint("LEFT", 4, 0)
        cell.name:SetPoint("LEFT", 19, 0)
        cell.name:SetPoint("RIGHT", -2, 0)
    end
    cell:SetScript("OnEnter", BuffTip)
    cell:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return cell
end

-- The party boxes, and what the group is made up of. The counts are about the
-- players in the layout, or the whole list while nobody has been placed.
-- How a group is made up, as the two lines under its layout: the roles and
-- the classes of the players placed in it (of the whole list while nobody is
-- placed). rows: the members, { name, cls }; at: name -> slot. Third value: the
-- players counted, for what they bring (NS.BuffSummary).
local function Makeup(g, rows, placed, at)
    -- how it is made up: "Tanks 2  Healers 4  Melee 6  Ranged 5  No role 2"
    local counts, also, none, parts, classes, unknown, total = {}, {}, 0, {}, {}, 0, 0
    local players = {}
    for _, r in ipairs(rows) do
        if placed == 0 or at[r.name] then
            total = total + 1
            -- counted under the main role; second roles are the "+1" after it
            local main, second = NS.RaidRoles(g, r.name)
            players[#players + 1] = { name = r.name, cls = r.cls, role = main, spec = (NS.Spec(g, r.name)) }
            if main then counts[main] = (counts[main] or 0) + 1 else none = none + 1 end
            if second then also[second] = (also[second] or 0) + 1 end
            if r.cls then classes[r.cls] = (classes[r.cls] or 0) + 1 else unknown = unknown + 1 end
        end
    end
    parts[1] = placed > 0 and ("|cff888888In the layout, %d of %d:|r"):format(placed, NS.GroupSize(g))
        or ("|cff888888Whole list, %d:|r"):format(total)
    for _, r in ipairs(NS.RAID_ROLES) do
        parts[#parts + 1] = NS.RoleIcon(r.key, 13) .. (" |cffffd100%s|r %d%s"):format(r.plural, counts[r.key] or 0,
            also[r.key] and ("|cff888888+" .. also[r.key] .. "|r") or "")
    end
    if none > 0 then parts[#parts + 1] = ("|cff888888No role %d|r"):format(none) end
    if g.de then parts[#parts + 1] = "|cffffd100Disenchanter|r " .. g.de end
    local roleLine = (#rows > 0 and table.concat(parts, "   ") or "")

    -- and by class, the classes it has none of in grey
    local words = {}
    for _, token in ipairs(Classes()) do
        local n = classes[token] or 0
        words[#words + 1] = n > 0 and ("|c%s%s|r %d"):format(NS.ClassColor(token), ClassWord(token), n)
            or ("|cff555555%s 0|r"):format(ClassWord(token))
        classes[token] = nil
    end
    for token, n in pairs(classes) do -- a class the game's list doesn't have
        words[#words + 1] = ("|c%s%s|r %d"):format(NS.ClassColor(token), ClassWord(token), n)
    end
    if unknown > 0 then words[#words + 1] = ("|cff888888Class not known %d|r"):format(unknown) end
    local classLine = (#rows > 0 and table.concat(words, "   ") or "")
    return roleLine, classLine, players
end
NS.GroupMakeup = Makeup

local function RefreshLayout(rows)
    local slots, at = NS.GroupSlots(shown)
    local parties, dungeon = NS.PartyCount(shown), NS.GroupKind(shown) == "dungeon"
    local ar, ag, ab = NS.AccentColor()
    local placed = 0
    for n = 1, math.max(parties, #boxes) do
        local box = boxes[n]
        if n <= parties and not box then
            box = PartyBox(editor, n)
            boxes[n] = box
            NS.NoteThemeFonts(box) -- made after the window was themed
        end
        if box then
            box:SetShown(n <= parties)
            if n <= parties then
                local filled = 0
                for _, b in ipairs(box.slots) do
                    local name = slots[b.slot]
                    local m = name and byName[name]
                    b.name = m and name or nil
                    b.drop:SetColorTexture(ar, ag, ab, 0.3)
                    NS.HoldMark(b, m and m.unsure)
                    NS.StatusMark(b, m and NS.StatusKey(m))
                    if m then
                        filled = filled + 1
                        b.text:SetText("|c" .. NS.ClassColor(m.cls) .. name .. "|r")
                        b.role:SetText(NS.RaidRoleText(shown, name))
                    else
                        b.text:SetText("|cff555555empty|r")
                        b.role:SetText("")
                    end
                end
                placed = placed + filled
                box.title:SetText(dungeon and "Group" or ("Group " .. n))
                box.count:SetText(filled .. "/5")
            end
        end
    end

    local roleLine, classLine, players = Makeup(shown, rows, placed, at)
    roleText:SetText(roleLine)
    classText:SetText(classLine)
    RefreshBuffs(players)

    local lines = math.ceil(parties / PER_ROW)
    roleText:ClearAllPoints()
    roleText:SetPoint("TOPLEFT", editor, "TOPLEFT", PANE_X + 2, BOXES_Y - lines * (BOX_H + BOX_GAP) - 2)
    -- the size shown can change without being picked: it follows the list until it is
    kindDD:Refresh()
    sizeDD:Refresh()
    sizeDD:SetShown(not dungeon)
    sizeLabel:SetShown(not dungeon)
    layoutHint:SetText(#rows == 0 and "Add players on the left, then place them here."
        or "Drag a player from the list onto a slot, or click an empty slot to pick one. Drag between slots to swap.")
end

-- The "Groups" tab of the main window: History.lua makes the tabs and asks for
-- this page.
---------------------------------------------------------
--  SECTION: The list of groups, with handles
---------------------------------------------------------
-- The Groups tab's dropdown opens a list of its own: each group has a handle at
-- its left to drag it up or down, and the list stays open while that is done.
-- The order is the one every list of groups uses.
local GM_ROW = 22
local groupCatcher

local function CloseGroupMenu()
    if groupMenu then
        groupMenu.drag = nil
        groupMenu:Hide()
    end
    if groupCatcher then groupCatcher:Hide() end
end

local function GroupMenuRow(menu, i)
    local row = CreateFrame("Button", nil, menu)
    row:SetHeight(GM_ROW)
    row:SetPoint("TOPLEFT", 2, -2 - (i - 1) * GM_ROW)
    row:SetPoint("RIGHT", menu, "RIGHT", -2, 0)
    row.sel = row:CreateTexture(nil, "BACKGROUND")
    row.sel:SetAllPoints()
    local hover = row:CreateTexture(nil, "HIGHLIGHT")
    hover:SetAllPoints()
    hover:SetColorTexture(1, 1, 1, 0.08)
    row.text = UI.Text(row, "")
    row.text:SetPoint("LEFT", 24, 0)
    row.text:SetPoint("RIGHT", -4, 0)
    row.text:SetWordWrap(false)
    row:SetScript("OnClick", function(self)
        local g = self.group
        CloseGroupMenu()
        if g then
            shown = g
            NS.RefreshMembers()
        end
    end)
    -- the handle: three short lines
    local grip = CreateFrame("Button", nil, row)
    grip:SetSize(20, GM_ROW)
    grip:SetPoint("LEFT", 0, 0)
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
        if menu.drag then return end
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:AddLine("Drag to reorder.", 1, 1, 1)
        GameTooltip:Show()
    end)
    grip:SetScript("OnLeave", function(self)
        self:Tint(0.55)
        GameTooltip:Hide()
    end)
    grip:SetScript("OnMouseDown", function()
        if row.group then menu:StartDrag(row.group.id) end
    end)
    grip:SetScript("OnMouseUp", function() menu:EndDrag() end)
    row.grip = grip
    return row
end

local function GroupMenu()
    if groupMenu then return groupMenu end
    groupCatcher = CreateFrame("Button", nil, UIParent)
    groupCatcher:SetAllPoints(UIParent)
    groupCatcher:SetFrameStrata("FULLSCREEN_DIALOG")
    groupCatcher:SetFrameLevel(1)
    groupCatcher:RegisterForClicks("AnyUp")
    groupCatcher:SetScript("OnClick", CloseGroupMenu)
    groupCatcher:Hide()
    local m = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
    UI.Backdrop(m, 0.03, 0.03, 0.035, 0.95)
    m:SetFrameStrata("FULLSCREEN_DIALOG")
    m:SetFrameLevel(50)
    m:EnableMouse(true)
    m.rows = {}
    m:Hide()

    function m:Render()
        local groups = NS.Groups()
        local ar, ag, ab = NS.AccentColor()
        for i = 1, math.max(#groups, #self.rows) do
            local g, row = groups[i], self.rows[i]
            if g and not row then
                row = GroupMenuRow(self, i)
                self.rows[i] = row
            end
            if row then
                row:SetShown(g ~= nil)
                row.group = g
            end
            if g then
                local n = 0
                for _ in pairs(NS.Members(g)) do n = n + 1 end
                row.text:SetText(("%s  |cff888888%d|r"):format(g.name, n))
                -- the one being dragged stands out; else the group on screen
                local dragged = self.drag == g.id
                row.sel:SetColorTexture(ar, ag, ab, dragged and 0.45 or 0.25)
                row.sel:SetShown(dragged or (not self.drag and shown == g))
            end
        end
        self:SetHeight(#groups * GM_ROW + 4)
    end

    function m:StartDrag(id)
        self.drag = id
        GameTooltip:Hide()
        self:Render()
    end
    -- the dragged group goes to the line the cursor is over
    function m:DragOver(place)
        if not self.drag then return end
        if NS.MoveGroupTo(self.drag, place) then self:Render() end
    end
    function m:EndDrag()
        if not self.drag then return end
        self.drag = nil
        self:Render()
    end
    m:SetScript("OnUpdate", function(self)
        if not self.drag then return end
        if IsMouseButtonDown and not IsMouseButtonDown("LeftButton") then return self:EndDrag() end
        local _, y = GetCursorPosition()
        local top = self:GetTop()
        if not (y and top) then return end
        y = y / (self:GetEffectiveScale() or 1)
        self:DragOver(math.floor((top - 2 - y) / GM_ROW) + 1)
    end)
    m:SetScript("OnHide", function(self) self.drag = nil end)
    groupMenu = m
    return m
end

local function OpenGroupMenu(anchor)
    local m = GroupMenu()
    if m:IsShown() then return CloseGroupMenu() end
    if #NS.Groups() == 0 then return end
    UI.CloseMenu()
    m:SetWidth(math.max(140, anchor:GetWidth()))
    m:ClearAllPoints()
    m:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -2)
    m:Render()
    groupCatcher:Show()
    m:Show()
end

function NS.GroupMenu() return groupMenu end

-- A dropdown in the page's bottom bar: its list opens upwards, so it stays on
-- screen. The kit's list hangs under what it is given; it is given a frame
-- that far above the dropdown.
local function UpDropdown(parent, width, items, get, set)
    local dd = UI.Dropdown(parent, width, items, get, set)
    local anchor = CreateFrame("Frame", nil, dd)
    anchor:SetSize(width, 1)
    dd:SetScript("OnClick", function(self)
        local list = items()
        anchor:ClearAllPoints()
        anchor:SetPoint("BOTTOMLEFT", self, "TOPLEFT", 0, math.min(#list, 14) * 20 + 8)
        UI.OpenMenu(anchor, list, get(), function(v)
            set(v)
            UI.RefreshAll()
        end)
    end)
    dd.up = anchor
    return dd
end

local function Build(parent)
    frame = CreateFrame("Frame", nil, parent)
    frame:Hide()

    -- which group, and making a new one
    local pickLabel = UI.Text(frame, "Group", "GameFontNormalSmall")
    pickLabel:SetPoint("TOPLEFT", 0, -5)
    pickDD = UI.Dropdown(frame, 220, function()
        local items = {}
        for _, g in ipairs(NS.Groups()) do
            local n = 0
            for _ in pairs(NS.Members(g)) do n = n + 1 end
            items[#items + 1] = { value = g.id, label = ("%s  |cff888888%d|r"):format(g.name, n) }
        end
        if #items == 0 then items[1] = { value = 0, label = "(none yet)" } end
        return items
    end, function() return shown and shown.id or 0 end, function(v)
        local g = NS.Group(v)
        if g and not g.pickup then
            shown = g
            NS.RefreshMembers()
        end
    end)
    pickDD:SetPoint("TOPLEFT", 50, 0)
    -- its list is this page's own, where the groups can be dragged into order
    pickDD:SetScript("OnClick", function(self) OpenGroupMenu(self) end)
    pickDD:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Click to pick a group.", 1, 1, 1)
        GameTooltip:AddLine("Drag a handle in the list to reorder.", 1, 1, 1)
        GameTooltip:Show()
    end)
    pickDD:SetScript("OnLeave", function() GameTooltip:Hide() end)
    local newGroup = UI.Button(frame, "New group", 100, 22, function()
        shown = NS.NewGroup()
        UI.RefreshAll()
        NS.RefreshMembers()
    end)
    newGroup:SetPoint("LEFT", pickDD, "RIGHT", 14, 0)
    emptyText = UI.Text(frame, "No group yet.\n\nNew group makes one; then add its members here.", "GameFontDisable")
    emptyText:SetPoint("CENTER")
    emptyText:SetJustifyH("CENTER")

    -- everything about the group picked sits on this, so it can go away when there is none
    editor = CreateFrame("Frame", nil, frame)
    editor:SetAllPoints(frame)
    local body = editor

    -- the group itself: its name, what it is for, how big
    local nameLabel = UI.Text(body, "Group name", "GameFontNormalSmall")
    nameLabel:SetPoint("LEFT", newGroup, "RIGHT", 24, 0)
    nameEdit = UI.Edit(body, 200, false, function() return shown and shown.name or "" end, function(v)
        -- only ever the name of the group the box was filled for; a name
        -- another group has is refused, and the box goes back to this one's
        if not shown or nameEdit.of ~= shown then return end
        if NS.RenameGroup(shown.id, v) == false then nameEdit:SetText(shown.name) end
    end)
    nameEdit:SetMaxLetters(40)
    nameEdit:SetPoint("LEFT", nameLabel, "RIGHT", 12, 0)
    local kindLabel = UI.Text(body, "Type", "GameFontNormalSmall")
    kindLabel:SetPoint("LEFT", nameEdit, "RIGHT", 24, 0)
    kindDD = UI.Dropdown(body, 110, function()
        return { { value = "raid", label = "Raid" }, { value = "dungeon", label = "Dungeon" } }
    end, function() return shown and NS.GroupKind(shown) or "raid" end, function(v)
        if shown then NS.SetGroupKind(shown, v) end
    end)
    kindDD:SetPoint("LEFT", kindLabel, "RIGHT", 8, 0)
    sizeLabel = UI.Text(body, "Size", "GameFontNormalSmall")
    sizeLabel:SetPoint("LEFT", kindDD, "RIGHT", 16, 0)
    sizeDD = UI.Dropdown(body, 80, function()
        local items = {}
        for _, size in ipairs(NS.RAID_SIZES) do items[#items + 1] = { value = size, label = tostring(size) } end
        return items
    end, function() return shown and NS.GroupSize(shown) or 10 end, function(v)
        if shown then NS.SetGroupSize(shown, v) end
    end)
    sizeDD:SetPoint("LEFT", sizeLabel, "RIGHT", 8, 0)
    local del = UI.Button(body, "Delete group", 110, 22, function()
        local g = shown
        if not g then return end
        NS.Confirm(("Delete %s, its member list and its %d recorded sessions? This can't be undone."):format(
            g.name, NS.RunCount(g.id)), function() NS.DeleteGroup(g.id) end)
    end)
    del:SetPoint("TOPRIGHT", 0, 0)
    -- two groups side by side (Compare.lua)
    local compare = UI.Button(body, "Compare groups", 130, 22, function() NS.ShowCompare(shown) end)
    compare:SetPoint("RIGHT", del, "LEFT", -12, 0)
    compare:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Compare groups")
        GameTooltip:AddLine("Shows two groups side by side.", 1, 1, 1)
        GameTooltip:AddLine("Drag players between them.", 1, 1, 1)
        GameTooltip:Show()
    end)
    compare:SetScript("OnLeave", function() GameTooltip:Hide() end)
    frame.compare = compare
    -- what is on the page besides the editor: hidden while two groups are compared
    frame.plain = { pickLabel, pickDD, newGroup }

    -- left: who is in it
    countText = UI.Text(body, "", "GameFontNormalSmall")
    countText:SetPoint("TOPLEFT", 2, -42)
    countText:SetWidth(216)
    countText:SetWordWrap(false)
    list = UI.List(body, LEFT_W, 20, MEMBER_ROWS, RenderMember, function(_, item, mouse)
        if dragged or drag then return end
        MemberMenu(item, mouse ~= "RightButton")
    end)
    list:SetPoint("TOPLEFT", 0, -74)
    -- the two spec columns' headings; a row starts 2 in from the list's edge
    local function Head(key, text, x, w)
        local fs = UI.Text(body, text, "GameFontNormalSmall")
        fs:SetPoint("BOTTOM", list, "TOPLEFT", 2 + x + w / 2, 2)
        memberHeads[key] = fs
    end
    Head("main", "Main", COL_MAIN, MAIN_W)
    Head("off", "Offspec", COL_OFF, OFF_W)
    sortDD = UI.Dropdown(body, 90, function()
        return { { value = "name", label = "Name" }, { value = "role", label = "Role" }, { value = "party", label = "Group" } }
    end, function() return NS.db.memberSort end, function(v)
        NS.db.memberSort = v
        NS.RefreshMembers()
    end)
    sortDD:SetPoint("TOPRIGHT", body, "TOPLEFT", LEFT_W, -36)
    local sortLabel = UI.Text(body, "Sort", "GameFontNormalSmall")
    sortLabel:SetPoint("RIGHT", sortDD, "LEFT", -8, 0)

    -- under it: adding players
    local addLabel = UI.Text(body, "Add a player", "GameFontNormalSmall")
    addLabel:SetPoint("TOPLEFT", list, "BOTTOMLEFT", 2, -12)
    addEdit = MakeAddBox(body, function() return shown end, "LootLedgerMembersAdd")
    addEdit:SetPoint("LEFT", addLabel, "RIGHT", 14, 0)
    local addButton = UI.Button(body, "Add", 54, 22, function()
        if not AddTyped() then CloseSuggestions() end
    end)
    addButton:SetPoint("LEFT", addEdit, "RIGHT", 8, 0)

    -- the matches, dropping down under the box; a click anywhere else puts them away
    sugCatcher = CreateFrame("Button", nil, UIParent)
    sugCatcher:SetAllPoints(UIParent)
    sugCatcher:SetFrameStrata("FULLSCREEN_DIALOG")
    sugCatcher:SetFrameLevel(1)
    sugCatcher:RegisterForClicks("AnyUp")
    sugCatcher:SetScript("OnClick", CloseSuggestions)
    sugCatcher:Hide()
    sugPop = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
    UI.Backdrop(sugPop, 0.03, 0.03, 0.035, 0.95)
    sugPop:SetFrameStrata("FULLSCREEN_DIALOG")
    sugPop:SetFrameLevel(50)
    sugPop:EnableMouse(true)
    sugPop:SetSize(SUG_W, 24)
    sugPop:SetPoint("TOPLEFT", addEdit, "BOTTOMLEFT", -6, -2)
    sugPop:Hide()
    sugList = UI.List(sugPop, SUG_W, 20, SUG_ROWS, RenderSuggestion, function(_, c) AddCandidate(c) end)
    sugList:SetPoint("TOPLEFT", 0, 0)
    sugPop.note = UI.Text(sugPop, "No friend or guild member matches. Enter looks it up with /who.", "GameFontDisableSmall")
    sugPop.note:SetPoint("LEFT", 8, 0)
    sugPop.note:Hide()

    local addTarget = UI.Button(body, "Add my target", 120, 22, function()
        local name = NS.UnitFull("target")
        local okP, isPlayer = pcall(UnitIsPlayer, "target")
        if not (shown and name and okP and Plain(isPlayer)) then
            NS.Print("target a player first.")
            return
        end
        local okC, _, class = pcall(UnitClass, "target")
        NS.AddMember(shown, name, okC and Plain(class) or nil)
    end)
    addTarget:SetPoint("TOPLEFT", list, "BOTTOMLEFT", 0, -40)
    local addGroup = UI.Button(body, "Add everyone in my group", 190, 22, function()
        if not shown then return end
        local n = NS.AddCurrentGroup(shown)
        NS.Print(("%d added to %s."):format(n, shown.name))
    end)
    addGroup:SetPoint("LEFT", addTarget, "RIGHT", 8, 0)

    -- right: the layout. The party boxes are made as the size asks for them.
    layoutHint = UI.Text(body, "", "GameFontDisableSmall")
    layoutHint:SetPoint("TOPLEFT", PANE_X + 2, -42)
    layoutHint:SetWidth(580)
    layoutHint:SetWordWrap(false)
    local clear = UI.Button(body, "Clear layout", 100, 22, function()
        if shown then NS.ClearSlots(shown) end
    end)
    clear:SetPoint("TOPRIGHT", 0, -34)
    local fill = UI.Button(body, "Place everyone", 120, 22, function()
        if not shown then return end
        local n = NS.PlaceEveryone(shown)
        local left = #NS.Bench(shown)
        if n == 0 and left > 0 then
            NS.Print("every slot is taken; " .. left .. " still on the bench.")
        end
    end)
    fill:SetPoint("RIGHT", clear, "LEFT", -8, 0)
    fill:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:AddLine("Place everyone")
        GameTooltip:AddLine("Fills the empty slots from the bench: tanks,", 1, 1, 1)
        GameTooltip:AddLine("then healers, melee, ranged. Players already", 1, 1, 1)
        GameTooltip:AddLine("placed stay where they are.", 1, 1, 1)
        GameTooltip:Show()
    end)
    fill:SetScript("OnLeave", function() GameTooltip:Hide() end)
    roleText = UI.Text(body, "", "GameFontHighlightSmall")
    roleText:SetWidth(834)
    roleText:SetJustifyH("LEFT")
    roleText:SetWordWrap(false)
    classText = UI.Text(body, "", "GameFontHighlightSmall")
    classText:SetPoint("TOPLEFT", roleText, "BOTTOMLEFT", 0, -8)
    classText:SetWidth(834)
    classText:SetJustifyH("LEFT")
    classText:SetWordWrap(true)
    -- what the group brings: a table, boxes side by side under the counts
    local sectionOf = {}
    for _, section in ipairs(NS.BUFFS) do sectionOf[section.key] = section end
    local x = -2 -- the counts' text is 2 in from the group boxes' edge
    for b, def in ipairs(BUFF_BOXES) do
        local box = CreateFrame("Frame", nil, body, "BackdropTemplate")
        box:SetSize(def.width, HEAD_H + BUFF_ROWS * BUFF_ROW_H + 6)
        UI.Backdrop(box, 0.03, 0.03, 0.035, 0.95)
        box:SetPoint("TOPLEFT", classText, "BOTTOMLEFT", x, -12)
        x = x + def.width + BUFF_GAP
        local y = 0 -- how far down the box the next section starts
        for _, key in ipairs(def) do
            local section = sectionOf[key]
            if section then
                local title = UI.Text(box, section.title, "GameFontNormalSmall")
                title:SetPoint("TOPLEFT", 6, -y - 4)
                local tally = UI.Text(box, "", "GameFontDisableSmall")
                tally:SetPoint("TOPRIGHT", -6, -y - 4)
                buffHeads[key] = { title = title, tally = tally }
                y = y + HEAD_H
                -- down the first column, then the next
                local perCol = math.ceil(#section / def.cols)
                local cellW = (def.width - 4) / def.cols
                buffCells[key] = {}
                for i = 1, #section do
                    local col, row = math.floor((i - 1) / perCol), (i - 1) % perCol
                    local cell = BuffCell(box, section.count)
                    cell:SetSize(cellW, BUFF_ROW_H)
                    cell:SetPoint("TOPLEFT", 2 + col * cellW, -y - row * BUFF_ROW_H)
                    cell.stripe:SetShown(row % 2 == 1)
                    buffCells[key][i] = cell
                end
                y = y + perCol * BUFF_ROW_H + 4
            end
        end
        box:Hide()
        buffBoxes[b] = box
    end
    buffNote = UI.Text(body, "", "GameFontDisableSmall")
    buffNote:SetPoint("TOPLEFT", buffBoxes[1], "BOTTOMLEFT", 2, -8)
    buffNote:SetWidth(834)
    buffNote:SetJustifyH("LEFT")
    buffNote:SetWordWrap(false)

    -- bottom: using the group
    local invite = UI.Button(body, "Invite all", 140, 24, function()
        if shown then NS.InviteGroup(shown) end
    end)
    invite:SetPoint("BOTTOMLEFT", 0, 0)
    invite:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Invite all")
        GameTooltip:AddLine("Invites the players placed in the layout.", 1, 1, 1)
        GameTooltip:AddLine("Nobody placed: invites the whole member list.", 0.6, 0.6, 0.6)
        GameTooltip:AddLine("Placeholders are not invited.", 0.6, 0.6, 0.6)
        GameTooltip:Show()
    end)
    invite:SetScript("OnLeave", function() GameTooltip:Hide() end)
    frame.invite = invite
    runButton = UI.Button(body, "Start group run", 150, 24, function()
        if not shown then return end
        if NS.GroupRun() == shown then NS.EndGroupRun() else NS.StartGroupRun(shown.id) end
    end)
    runButton:SetPoint("LEFT", invite, "RIGHT", 8, 0)
    arrangeButton = UI.Button(body, "Arrange raid", 130, 24, function()
        if shown then NS.ArrangeRaid(shown) end
    end)
    arrangeButton:SetPoint("LEFT", runButton, "RIGHT", 8, 0)
    arrangeButton:SetScript("OnEnter", function(self)
        local raid = not shown or NS.GroupKind(shown) == "raid"
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine(raid and "Arrange raid" or "Set roles")
        if raid then
            GameTooltip:AddLine("Moves everyone who is in the raid to the party", 1, 1, 1)
            GameTooltip:AddLine("the layout has them in. The place inside a", 1, 1, 1)
            GameTooltip:AddLine("party can't be set: the game has no way to.", 1, 1, 1)
        end
        GameTooltip:AddLine("Sets each player's role in the game (tank,", 1, 1, 1)
        GameTooltip:AddLine("healer, damage) from their main spec here.", 1, 1, 1)
        GameTooltip:AddLine("For the leader or an assistant. Click it again", 0.6, 0.6, 0.6)
        GameTooltip:AddLine("when more players have joined.", 0.6, 0.6, 0.6)
        GameTooltip:Show()
    end)
    arrangeButton:SetScript("OnLeave", function() GameTooltip:Hide() end)
    -- an inspect of everyone in the party or raid (Gear.lua)
    frame.scan = NS.ScanButton(body, 90)
    frame.scan:SetPoint("LEFT", arrangeButton, "RIGHT", 8, 0)
    -- who gets what is sent to be disenchanted, and who holds the trash drops
    local function Role(kind, label, tip, after, gap)
        local fs = UI.Text(body, label, "GameFontNormalSmall")
        fs:SetPoint("LEFT", after, "RIGHT", gap, 0)
        local dd = UpDropdown(body, 160, function() return shown and NS.RoleItems(shown, kind) or { { value = "", label = "(nobody)" } } end,
            function() return shown and shown[kind] or "" end,
            function(v) if shown then NS.SetRole(kind, v ~= "" and v or nil, nil, shown) end end)
        dd:SetPoint("LEFT", fs, "RIGHT", 8, 0)
        dd:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:AddLine(label)
            GameTooltip:AddLine(tip, 1, 1, 1)
            GameTooltip:Show()
        end)
        dd:SetScript("OnLeave", function() GameTooltip:Hide() end)
        roleDDs[kind] = dd
        return dd
    end
    local deDD = Role("de", "Disenchanter", "Gets what the loot master sends to be disenchanted.", frame.scan, 20)
    local bankDD = Role("bank", "Trash holder", "Holds the group's trash drops.", deDD, 18)
    -- two lines at most in what is left of the row
    local hint = UI.Text(body, "Invite all also starts this group's run. Over five players, the party becomes a raid.", "GameFontDisableSmall")
    hint:SetPoint("LEFT", bankDD, "RIGHT", 14, 0)
    hint:SetPoint("RIGHT", body, "RIGHT", 0, 0)
    hint:SetWordWrap(true)

    local ev = CreateFrame("Frame", nil, frame)
    for _, event in ipairs({ "GUILD_ROSTER_UPDATE", "FRIENDLIST_UPDATE", "UNIT_CONNECTION" }) do pcall(ev.RegisterEvent, ev, event) end
    ev:SetScript("OnEvent", function() NS.RefreshOnline() end)
    -- while the page is open the guild and friends lists are asked for again now and then
    local since = 0
    ev:SetScript("OnUpdate", function(_, elapsed)
        since = since + (elapsed or 0)
        if since >= 15 then
            since = 0
            NS.AskOnline()
        end
    end)

    frame:SetScript("OnShow", function() NS.RefreshMembers() end)
    -- the page went away with a player in hand
    frame:SetScript("OnHide", function()
        CloseGroupMenu()
        CloseSuggestions()
        if drag then
            drag = nil
            if dragTag then dragTag:Hide() end
            MarkTarget(nil)
        end
    end)
    return frame
end

function NS.RefreshMembers()
    if not (frame and frame:IsVisible()) then return end
    -- two groups side by side take the page over (Compare.lua)
    if NS.RefreshCompare then NS.RefreshCompare() end
    local comparing = NS.CompareShown and NS.CompareShown() or false
    for _, part in ipairs(frame.plain or {}) do part:SetShown(not comparing) end
    if comparing then
        editor:Hide()
        emptyText:Hide()
        RefreshSuggestions() -- a name can be typed over either bench there
        CloseGroupMenu()
        return
    end
    -- the group on screen is gone (deleted), or none was picked yet: the one the
    -- loot history shows, else the first there is
    if not shown or NS.Group(shown.id) ~= shown then
        local view = NS.ViewGroup()
        shown = (not view.pickup and view) or NS.Groups()[1] or nil
    end
    editor:SetShown(shown ~= nil)
    emptyText:SetShown(shown == nil)
    pickDD:Refresh()
    if groupMenu and groupMenu:IsShown() then groupMenu:Render() end
    if not shown then return end
    -- the name box is always the name of the group on screen. Another group
    -- picked while a name was being typed: what was typed is dropped, never
    -- saved onto the group now shown.
    if nameEdit.of ~= shown then
        nameEdit.of = shown
        if nameEdit:HasFocus() then
            nameEdit.cancelled = true
            nameEdit:ClearFocus()
            nameEdit.cancelled = nil
        end
        nameEdit:SetText(shown.name)
    else
        nameEdit:Refresh()
    end
    local here, me, rows, n = NS.ReadRoster(), NS.Me(), {}, 0
    local members = NS.Members(shown)
    local _, at = NS.GroupSlots(shown)
    for name in pairs(byName) do byName[name] = nil end
    for _, name in ipairs(NS.MemberNames(shown)) do
        -- a class learned while they are in the group is kept for the colour
        if here[name] and not members[name] then members[name] = here[name] end
        local isHere = here[name] ~= nil
        if isHere then n = n + 1 end
        local row = { name = name, cls = members[name] or nil, here = isHere, me = name == me,
            unsure = shown.unsure and shown.unsure[name] or nil, role = NS.RaidRole(shown, name), spec = NS.SpecRank(shown, name),
            de = shown.de == name,
            slot = at[name], party = at[name] and math.ceil(at[name] / 5) or nil }
        rows[#rows + 1] = row
        byName[name] = row
    end
    if NS.db.memberSort == "role" then
        -- by role, one main spec together within it
        NS.SortByRaidRole(rows)
        for i = 2, #rows do rows[i].first = rows[i].role ~= rows[i - 1].role end
    elseif NS.db.memberSort == "party" then
        -- as they stand in the layout, the bench after it
        table.sort(rows, function(a, b)
            if (a.slot or 99) ~= (b.slot or 99) then return (a.slot or 99) < (b.slot or 99) end
            return a.name:lower() < b.name:lower()
        end)
    end
    for i, r in ipairs(rows) do r.n = i end
    SetOnline(rows)
    RefreshLayout(rows)
    list:SetData(rows)
    local bench = 0
    for _, r in ipairs(rows) do
        if not r.slot then bench = bench + 1 end
    end
    countText:SetText(("%d members, %d in group%s"):format(#rows, n, bench < #rows and (", " .. bench .. " on the bench") or ""))
    ReplaceHint()
    runButton:SetText(NS.GroupRun() == shown and "End group run" or "Start group run")
    for _, dd in pairs(roleDDs) do dd:Refresh() end
    -- a dungeon group is one party: only the roles are left to set
    arrangeButton:SetText(NS.GroupKind(shown) == "dungeon" and "Set roles" or "Arrange raid")
    RefreshSuggestions()
end

-- The page itself, for the main window's tab.
function NS.MembersPage(parent)
    return frame or Build(parent)
end

-- Asks the server for fresh friends and guild lists; the answers repaint who
-- is online (NS.RefreshOnline).
function NS.AskOnline()
    if C_FriendList and C_FriendList.ShowFriends then pcall(C_FriendList.ShowFriends) end
    local roster = (C_GuildInfo and C_GuildInfo.GuildRoster) or GuildRoster
    if type(roster) == "function" and (not IsInGuild or IsInGuild()) then pcall(roster) end
end

-- The guild or friends list answered, or somebody in the group went offline or
-- came back: the status column and the suggestions are painted again. Once
-- for a burst of answers.
local onlineQueued
function NS.RefreshOnline()
    if onlineQueued then return end
    onlineQueued = true
    After(0.3, function()
        onlineQueued = nil
        if not (frame and frame:IsVisible() and shown and list and list.data) then return end
        -- behind the compare view the list is out of sight; it is read afresh
        -- when it comes back (NS.RefreshMembers)
        if editor:IsVisible() then
            SetOnline(list.data)
            list:Update()
            for _, box in ipairs(boxes) do
                for _, b in ipairs(box.slots) do
                    local m = b.name and byName[b.name]
                    NS.StatusMark(b, m and NS.StatusKey(m))
                end
            end
        elseif NS.CompareShown and NS.CompareShown() then
            NS.RefreshCompare()
        end
        RefreshSuggestions()
    end)
end

-- Opens the main window on the Groups tab. g: the group to show there (left
-- out: the one shown before, else the one the loot history shows).
function NS.ShowMembers(g)
    if not NS.db or (g and g.pickup) then return end
    if g then shown = g end
    NS.AskOnline()
    NS.ShowHistory("groups")
    UI.RefreshAll()
    NS.RefreshMembers()
end

-- For the tests: the page, its group, the member rows, the suggestions, the add
-- box, and the layout's parts.
function NS.MembersState()
    return frame, shown, list and list.data, sugList and sugList.data, addEdit,
        { slots = slotButtons, boxes = boxes, list = list, roleText = roleText, classText = classText, sizeDD = sizeDD,
            buffs = buffCells, buffHeads = buffHeads, buffBoxes = buffBoxes, buffNote = buffNote,
            pick = pickDD, arrange = arrangeButton, de = roleDDs.de, bank = roleDDs.bank, heads = memberHeads, name = nameEdit,
            sugPop = sugPop, sugList = sugList, sugCatcher = sugCatcher, scan = frame and frame.scan, invite = frame and frame.invite, compare = frame and frame.compare }
end

NS.OnChange(function()
    if frame and frame:IsVisible() then NS.RefreshMembers() end
end)
