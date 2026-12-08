--[[-------------------------------------------------------------------------
  SKQuests - quest data, read from QuestieDB

  QuestieDB (a separate addon, GPLv3: github.com/Questie/QuestieDB) holds every
  quest, NPC, object and item, with their places. Nothing of it is copied
  here: it is read live, so QuestieDB's own updates reach SKQuests by
  themselves. Without QuestieDB the tracker still works; the map marks say
  what is missing.

  Answers three questions for the map marks:
    Givers(uiMap)      who on this map has a quest you can pick up now
    HandIns(uiMap)     who on this map takes a quest you have finished
    Objectives(uiMap)  where on this map your unfinished quests' targets are

  Every place is { x, y } from 0 to 1 on the game map (uiMap) it is on.
---------------------------------------------------------------------------]]

local ADDON, ns = ...

local D = {}
ns.QuestData = D

local L                       -- LibQuestieDB, once loaded
local QDB, NDB, ODB, IDB      -- its Quest, Npc, Object and Item readers
local crumbTo = {}            -- a breadcrumb quest -> the quest it leads to (from QuestieDB's "breadcrumbs" lists)
local areaToMap = {}          -- QuestieDB's zone numbers (AreaID) -> the game's map numbers (uiMap)
local state = { why = "not started", quests = 0, built = false }

local function Plain(v)
    if v == nil then return nil end
    if issecretvalue and issecretvalue(v) then return nil end
    return v
end
local function Ask(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a, b, c, d = pcall(fn, ...)
    if ok then return Plain(a), Plain(b), Plain(c), Plain(d) end
end

----------------------------------------------------------------------
-- Connecting to QuestieDB
----------------------------------------------------------------------

local function LoadZones()
    local ok, zdb = pcall(L.Support.Get, "ZoneDB")
    if not (ok and type(zdb) == "table" and type(zdb.private) == "table") then return end
    for _, key in ipairs({ "areaIdToUiMapId", "areaIdToUiMapIdOverride" }) do
        local src = zdb.private[key]
        if type(src) == "string" then
            local f = loadstring(src)
            if f then
                local okT, t = pcall(f)
                if okT and type(t) == "table" then for a, m in pairs(t) do areaToMap[a] = m end end
            end
        elseif type(src) == "table" then
            for a, m in pairs(src) do areaToMap[a] = m end
        end
    end
end

-- QuestieDB there and new enough (its reading interface, contract 3 for the race masks)?
local function Connect()
    if L then return true end
    local lib = _G.LibQuestieDB
    if type(lib) ~= "table" then
        state.why = "QuestieDB is not installed or not enabled"
        return false
    end
    if lib.RequireContract then
        local ok, good, msg = pcall(lib.RequireContract, 3)
        if not ok or not good then
            state.why = "QuestieDB is too old for SKQuests: " .. tostring(msg or good)
            return false
        end
    end
    L = lib
    QDB, NDB, ODB, IDB = lib.Quest, lib.Npc, lib.Object, lib.Item
    LoadZones()
    state.why = "connected"
    return true
end

function D.Ready() return state.built end
function D.Connected() return Connect() end
function D.Why() return state.why end

----------------------------------------------------------------------
-- You: level, race, class, and which quests you have done
----------------------------------------------------------------------

local me = {}
local function ReadMe()
    me.level = Ask(UnitLevel, "player") or 1
    local _, _, raceID = UnitRace("player")
    local _, _, classID = UnitClass("player")
    me.race, me.class = Plain(raceID), Plain(classID)
    local masks = L and L.Enum and L.Enum.raceMaskById
    me.raceMask = masks and me.race and masks[me.race] or nil
    me.classMask = me.class and 2 ^ (me.class - 1) or nil
end

local function HasBit(mask, bit)
    if not bit then return true end
    return math.floor(mask / bit) % 2 == 1
end

local Q = C_QuestLog
local function Done(id)
    Q = _G.C_QuestLog
    if Q and Q.IsQuestFlaggedCompleted then return Ask(Q.IsQuestFlaggedCompleted, id) == true end
    if _G.IsQuestFlaggedCompleted then return Ask(IsQuestFlaggedCompleted, id) == true end
    return false
end
local function InLog(id)
    Q = _G.C_QuestLog
    if Q and Q.GetLogIndexForQuestID then
        local i = Ask(Q.GetLogIndexForQuestID, id)
        return i ~= nil and i ~= 0
    end
    if Q and Q.IsOnQuest then return Ask(Q.IsOnQuest, id) == true end
    return false
end

D.Done, D.InLog, D.ReadMe = Done, InLog, ReadMe

-- is this quest for you at all (your race and class)? Level and the quests before it aside
function D.ForMe(id)
    if not Connect() then return false end
    if not me.race then ReadMe() end
    local races = QDB.requiredRaces(id) or 0
    if races ~= 0 and me.raceMask and not HasBit(races, me.raceMask) then return false end
    local classes = QDB.requiredClasses(id) or 0
    if classes ~= 0 and me.classMask and not HasBit(classes, me.classMask) then return false end
    return true
end

-- holiday and other event quests (by their quest-sort number): shown only while the event is on,
-- which these marks cannot tell - so left out
local EVENT_SORT = { [-22] = true, [-364] = true, [-366] = true, [-369] = true, [-370] = true, [-374] = true,
    [-375] = true, [-376] = true, [-1002] = true, [-1003] = true, [-1005] = true }

-- can you pick this quest up now? (and why not, for the debug report)
function D.Available(id)
    if not Connect() then return false, "no QuestieDB" end
    if not me.level then ReadMe() end
    if Done(id) then return false, "done" end
    if InLog(id) then return false, "in your log" end
    -- a lead-in (breadcrumb) to a quest you have already taken or done: the game no longer offers it
    for _, key in ipairs({ "nextQuestInChain", "breadcrumbForQuestId" }) do
        local ok, nx = pcall(QDB[key] or function() end, id)
        if ok and type(nx) == "number" and nx > 0 and (Done(nx) or InLog(nx)) then
            return false, "went on without it"
        end
    end
    local to = crumbTo[id]
    if to and (Done(to) or InLog(to)) then return false, "went on without it" end
    local req = QDB.requiredLevel(id) or 0
    if req > me.level then return false, "needs level " .. req end
    local maxLv = QDB.requiredMaxLevel(id) or 0
    if maxLv ~= 0 and me.level > maxLv then return false, "too high" end
    local races = QDB.requiredRaces(id) or 0
    if races ~= 0 and me.raceMask and not HasBit(races, me.raceMask) then return false, "not your race" end
    local classes = QDB.requiredClasses(id) or 0
    if classes ~= 0 and me.classMask and not HasBit(classes, me.classMask) then return false, "not your class" end
    if QDB.requiredSkill(id) then return false, "needs a profession" end
    local sort = QDB.zoneOrSort(id) or 0
    if EVENT_SORT[sort] then return false, "an event quest" end
    for _, p in ipairs(QDB.preQuestGroup(id) or {}) do
        if not Done(p) then return false, "needs quest " .. p .. " first" end
    end
    local single = QDB.preQuestSingle(id)
    if single and #single > 0 then
        local any = false
        for _, p in ipairs(single) do if Done(p) then any = true; break end end
        if not any then return false, "needs one of " .. table.concat(single, ", ") .. " first" end
    end
    for _, x in ipairs(QDB.exclusiveTo(id) or {}) do
        if Done(x) or InLog(x) then return false, "another quest instead (" .. x .. ")" end
    end
    return true
end

-- how hard for you: the tracker's own colours (shared)
function D.Level(id) return QDB and QDB.questLevel(id) or 0 end
function D.Name(id) return QDB and QDB.name(id) or ("Quest " .. tostring(id)) end

----------------------------------------------------------------------
-- Places: an NPC's or object's spawn points, by game map
----------------------------------------------------------------------

-- { [uiMap] = { {x, y}, ... } } with x, y from 0 to 1
local function Places(reader, id)
    local out = {}
    local spawns = reader and reader.spawns and reader.spawns(id)
    if type(spawns) ~= "table" then return out end
    for area, pts in pairs(spawns) do
        local map = areaToMap[area]
        if map and map ~= 0 and type(pts) == "table" then
            for _, p in ipairs(pts) do
                local x, y = p[1], p[2]
                if type(x) == "number" and type(y) == "number" and x >= 0 and y >= 0 then
                    out[map] = out[map] or {}
                    local t = out[map]
                    t[#t + 1] = { x / 100, y / 100 }
                end
            end
        end
    end
    return out
end
D.Places = Places

function D.NpcName(id) return NDB and NDB.name(id) or "?" end
function D.ObjectName(id) return ODB and ODB.name(id) or "?" end

----------------------------------------------------------------------
-- Quest givers: every quest's starters, indexed once by map (in the background), then filtered
-- by what you can take each time the map is drawn
----------------------------------------------------------------------

-- byMap[uiMap] = { { x, y, kind = "npc" | "object", id = ..., quests = { ... } }, ... }
local byMap = {}
local byZone = {}             -- QuestieDB's zone (AreaID, or a negative quest sort) -> its quest ids
local building = false

local function AddStarter(kind, reader, sid, qid, seen)
    for map, pts in pairs(Places(reader, sid)) do
        byMap[map] = byMap[map] or {}
        for _, p in ipairs(pts) do
            local key = kind .. sid .. ":" .. map .. ":" .. p[1] .. ":" .. p[2]
            local e = seen[key]
            if not e then
                e = { x = p[1], y = p[2], kind = kind, id = sid, quests = {} }
                seen[key] = e
                local t = byMap[map]; t[#t + 1] = e
            end
            e.quests[#e.quests + 1] = qid
        end
    end
end

-- the whole index, a few hundred quests a frame so the game never stalls
function D.Build(done)
    if state.built or building then return end
    if not Connect() then if done then done(false) end return end
    building = true
    state.why = "indexing quest givers"
    local ids = QDB.GetAllIds() or {}
    local seen = {}
    local i, n = 1, #ids
    local function Step()
        local stop = math.min(n, i + 299)
        for k = i, stop do
            local qid = ids[k]
            if QDB.breadcrumbs then
                local okB, list = pcall(QDB.breadcrumbs, qid)
                if okB and type(list) == "table" then for _, b in ipairs(list) do crumbTo[b] = qid end end
            end
            local z = QDB.zoneOrSort(qid) or 0
            if z ~= 0 then
                byZone[z] = byZone[z] or {}
                local t = byZone[z]; t[#t + 1] = qid
            end
            local sb = QDB.startedBy(qid)
            if type(sb) == "table" then
                for _, npc in ipairs(sb[1] or {}) do AddStarter("npc", NDB, npc, qid, seen) end
                for _, obj in ipairs(sb[2] or {}) do AddStarter("object", ODB, obj, qid, seen) end
            end
        end
        i = stop + 1
        if i <= n then
            C_Timer.After(0, Step)
        else
            building = false
            state.built, state.quests = true, n
            state.why = "ready"
            if done then done(true) end
        end
    end
    Step()
end

-- the givers on a map with at least one quest you can take now (and which)
function D.Givers(map, filter)
    ReadMe()
    local out = {}
    for _, e in ipairs(byMap[map] or {}) do
        local list
        for _, qid in ipairs(e.quests) do
            if D.Available(qid) and (not filter or filter(qid)) then
                list = list or {}
                list[#list + 1] = qid
            end
        end
        if list then out[#out + 1] = { x = e.x, y = e.y, kind = e.kind, id = e.id, quests = list } end
    end
    return out
end

----------------------------------------------------------------------
-- Your log: hand-ins for what is finished, targets for what is not
----------------------------------------------------------------------

local function LogQuests()
    Q = _G.C_QuestLog
    local out = {}
    if not (Q and Q.GetNumQuestLogEntries and Q.GetInfo) then return out end
    local n = Ask(Q.GetNumQuestLogEntries) or 0
    for i = 1, n do
        local info = Ask(Q.GetInfo, i)
        if type(info) == "table" and not info.isHeader and Plain(info.questID) then
            local id = Plain(info.questID)
            local complete = (Q.IsComplete and Ask(Q.IsComplete, id) == true) or Plain(info.isComplete) == 1
            out[#out + 1] = { id = id, complete = complete }
        end
    end
    return out
end

function D.HandIns(map)
    local out = {}
    if not Connect() then return out end
    for _, q in ipairs(LogQuests()) do
        if q.complete then
            local fb = QDB.finishedBy(q.id) or {}
            for _, pair in ipairs({ { "npc", NDB, fb[1] }, { "object", ODB, fb[2] } }) do
                for _, sid in ipairs(pair[3] or {}) do
                    for _, p in ipairs(Places(pair[2], sid)[map] or {}) do
                        out[#out + 1] = { x = p[1], y = p[2], kind = pair[1], id = sid, quests = { q.id } }
                    end
                end
            end
        end
    end
    return out
end

-- where an unfinished quest's targets are: the creatures to kill, the objects to use, and whoever
-- drops the items it needs. A target's spawn points close together become one place, in the middle
-- of them (a camp of twenty ogres is one or two marks, not twenty): points within `near` of a
-- group's first point join it (0 to 1 across the map; 0 keeps every point).
local function Groups(pts, near)
    if not near or near <= 0 then return pts end
    local groups = {}
    for _, p in ipairs(pts) do
        local into
        for _, g in ipairs(groups) do
            local dx, dy = p[1] - g.ax, p[2] - g.ay
            if dx * dx + dy * dy <= near * near then into = g; break end
        end
        if into then
            into.sx, into.sy, into.n = into.sx + p[1], into.sy + p[2], into.n + 1
        else
            groups[#groups + 1] = { ax = p[1], ay = p[2], sx = p[1], sy = p[2], n = 1 }
        end
    end
    local out = {}
    for _, g in ipairs(groups) do out[#out + 1] = { g.sx / g.n, g.sy / g.n, g.n } end
    return out
end
D.Groups = Groups

function D.Objectives(map, near)
    local out = {}
    if not Connect() then return out end
    for _, q in ipairs(LogQuests()) do
        if not q.complete then
            local obj = QDB.objectives(q.id) or {}
            local targets = {}
            for _, o in ipairs(obj[1] or {}) do targets[#targets + 1] = { "npc", NDB, o[1], o[2] } end
            for _, o in ipairs(obj[2] or {}) do targets[#targets + 1] = { "object", ODB, o[1], o[2] } end
            for _, o in ipairs(obj[3] or {}) do
                local item = o[1]
                local what = IDB and IDB.name and IDB.name(item) or o[2]
                for _, npc in ipairs(IDB and IDB.npcDrops(item) or {}) do targets[#targets + 1] = { "npc", NDB, npc, what } end
                for _, ob in ipairs(IDB and IDB.objectDrops(item) or {}) do targets[#targets + 1] = { "object", ODB, ob, what } end
            end
            for _, t in ipairs(targets) do
                for _, p in ipairs(Groups(Places(t[2], t[3])[map] or {}, near)) do
                    out[#out + 1] = { x = p[1], y = p[2], kind = t[1], id = t[3], quests = { q.id }, what = t[4], count = p[3] }
                end
            end
        end
    end
    return out
end

----------------------------------------------------------------------
-- The journal: quests by zone, chain links, zone names, a quest's giver
----------------------------------------------------------------------

function D.ZoneIds() return byZone end
function D.Field(field, id)
    if not (Connect() and QDB[field]) then return nil end
    local ok, v = pcall(QDB[field], id)
    if ok then return v end
end

-- quest sorts (negative zone numbers): class, profession and other quests not tied to one zone
local SORT_NAMES = {
    [-61] = "Warlock", [-81] = "Warrior", [-82] = "Shaman", [-141] = "Paladin", [-161] = "Mage",
    [-162] = "Rogue", [-261] = "Hunter", [-262] = "Priest", [-263] = "Druid", [-24] = "Herbalism",
    [-101] = "Fishing", [-121] = "Blacksmithing", [-181] = "Alchemy", [-182] = "Leatherworking",
    [-201] = "Engineering", [-264] = "Tailoring", [-304] = "Cooking", [-324] = "First Aid",
    [-1] = "Epic", [-284] = "Special", [-221] = "Treasure Map", [-344] = "Legendary", [-365] = "Ahn'Qiraj War",
    [-22] = "Seasonal", [-25] = "Battlegrounds", [-364] = "Darkmoon Faire", [-369] = "Midsummer",
    [-370] = "Brewfest", [-366] = "Lunar Festival", [-374] = "Noblegarden", [-375] = "Pilgrim's Bounty",
    [-376] = "Love is in the Air",
}
local zoneNames = {}
function D.ZoneName(z)
    if zoneNames[z] then return zoneNames[z] end
    local name
    if z < 0 then
        name = SORT_NAMES[z] or ("Other quests (" .. z .. ")")
    else
        if C_Map and C_Map.GetAreaInfo then name = Ask(C_Map.GetAreaInfo, z) end
        if not name and _G.GetAreaInfo then name = Ask(GetAreaInfo, z) end
        local map = areaToMap[z]
        if not name and map and C_Map and C_Map.GetMapInfo then
            local info = Ask(C_Map.GetMapInfo, map)
            name = type(info) == "table" and Plain(info.name) or nil
        end
        name = name or ("Zone " .. z)
    end
    zoneNames[z] = name
    return name
end
function D.MapOfZone(z) return areaToMap[z] end

-- what kind of place a zone number is, for the journal's zone list headings:
-- "zone" | "dungeon" | "raid" | "pvp" | "class" | "profession" | "event" | "other"
local RAIDS = { [2717] = true, [2159] = true, [1977] = true, [2677] = true, [3429] = true, [3428] = true, [3456] = true }
local DUNGEONS = { [2437] = true, [718] = true, [1581] = true, [209] = true, [719] = true, [717] = true, [133] = true,
    [721] = true, [491] = true, [796] = true, [722] = true, [1337] = true, [1176] = true, [978] = true, [2100] = true,
    [1477] = true, [1417] = true, [1584] = true, [1583] = true, [2557] = true, [2057] = true, [2017] = true }
local PVP = { [2597] = true, [3277] = true, [3358] = true, [-25] = true }
local CLASS = { [-61] = true, [-81] = true, [-82] = true, [-141] = true, [-161] = true, [-162] = true, [-261] = true,
    [-262] = true, [-263] = true, [-372] = true }
local PROFESSION = { [-24] = true, [-101] = true, [-121] = true, [-181] = true, [-182] = true, [-201] = true,
    [-264] = true, [-304] = true, [-324] = true, [-371] = true, [-373] = true }
local EVENT = { [-22] = true, [-364] = true, [-366] = true, [-369] = true, [-370] = true, [-374] = true,
    [-375] = true, [-376] = true, [-1002] = true, [-1003] = true, [-1005] = true }
local qdbDungeons                 -- QuestieDB's own dungeon list, when it has one
local function QdbDungeons()
    if qdbDungeons then return qdbDungeons end
    qdbDungeons = {}
    local ok, zdb = pcall(L.Support.Get, "ZoneDB")
    local src = ok and type(zdb) == "table" and type(zdb.private) == "table" and zdb.private.dungeons
    if type(src) == "string" then
        local f = loadstring(src)
        local okT, t = pcall(f or error)
        src = okT and t or nil
    end
    if type(src) == "table" then for a in pairs(src) do qdbDungeons[a] = true end end
    return qdbDungeons
end
function D.ZoneKind(z)
    if PVP[z] then return "pvp" end
    if z < 0 then
        return CLASS[z] and "class" or PROFESSION[z] and "profession" or EVENT[z] and "event" or "other"
    end
    if RAIDS[z] then return "raid" end
    if DUNGEONS[z] or (L and QdbDungeons()[z]) then return "dungeon" end
    return "zone"
end

-- the zone (AreaID) for a game map: the one of its areas with the most quests
function D.ZoneOfMap(map)
    local best, most
    for a, m in pairs(areaToMap) do
        if m == map then
            local n = byZone[a] and #byZone[a] or 0
            if not most or n > most then best, most = a, n end
        end
    end
    return best
end

-- who starts a quest, and where: { kind = "npc" | "object" | "item", id, name, map, x, y }
-- (the spot on `prefer` map first, when the giver stands there)
function D.Starter(qid, prefer)
    if not Connect() then return nil end
    local sb = QDB.startedBy(qid)
    if type(sb) ~= "table" then return nil end
    local function From(kind, reader, ids, name)
        for _, sid in ipairs(ids or {}) do
            local places = Places(reader, sid)
            local map, pts = prefer, prefer and places[prefer]
            if not pts then map, pts = next(places) end
            local e = { kind = kind, id = sid, name = name(sid) }
            if pts and pts[1] then e.map, e.x, e.y = map, pts[1][1], pts[1][2] end
            return e
        end
    end
    return From("npc", NDB, sb[1], D.NpcName) or From("object", ODB, sb[2], D.ObjectName)
        or (sb[3] and sb[3][1] and { kind = "item", id = sb[3][1],
            name = IDB and IDB.name and IDB.name(sb[3][1]) or "an item" }) or nil
end

-- who takes a quest in, and where (as D.Starter)
function D.Finisher(qid, prefer)
    if not Connect() then return nil end
    local fb = QDB.finishedBy(qid)
    if type(fb) ~= "table" then return nil end
    local function From(kind, reader, ids, name)
        for _, sid in ipairs(ids or {}) do
            local places = Places(reader, sid)
            local map, pts = prefer, prefer and places[prefer]
            if not pts then map, pts = next(places) end
            local e = { kind = kind, id = sid, name = name(sid) }
            if pts and pts[1] then e.map, e.x, e.y = map, pts[1][1], pts[1][2] end
            return e
        end
    end
    return From("npc", NDB, fb[1], D.NpcName) or From("object", ODB, fb[2], D.ObjectName)
end

function D.Debug(print)
    print(("QuestieDB: %s; %s%s"):format(_G.LibQuestieDB and "found" or "not found", state.why,
        state.built and (" (%d quests indexed)"):format(state.quests) or ""))
    if L then
        print(("  contract %s, read mode %s, %d zones mapped"):format(tostring(L.contractVersion), tostring(L.readMode),
            (function() local n = 0; for _ in pairs(areaToMap) do n = n + 1 end; return n end)()))
    end
end
