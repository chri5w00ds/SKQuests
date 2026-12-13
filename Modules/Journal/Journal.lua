--[[-------------------------------------------------------------------------
  SKQuests - the journal's data: a guide and a diary of your quests

  Every quest for your race and class, by zone and in chains, and its state
  for you, marked by shape:
      tick       done (with the day, from when SKQuests saw it)
      ?          in your log, ready to hand in
      dots       in your log
      !          you can pick it up now
      padlock    not yet (and why: a level, a quest before it ...)
  Each quest's story: kept when a quest giver shows you the quest (taken or
  not), or read from your log while the quest is in it, plus the giver's
  words when you hand it in. Anything not kept comes from LibQuestDB (the
  QuestDB addon) when it is installed; failing that, QuestieDB's short
  objectives line.

  Chains come from QuestieDB's links (the quests a quest needs first, and
  the one it leads to). Kept per character in SKQuestsCharDB.journal.
  The window is Modules/Journal/Window.lua.
---------------------------------------------------------------------------]]

local ADDON, ns = ...

local W = ns.W
local D = ns.QuestData
local GOLD, EDGE = W.GOLD, W.EDGE

local J = {}
ns.Journal = J


local cdb                     -- SKQuestsCharDB.journal: { log = { [id] = { a = accepted, d = done } }, story = { [id] = { text, objectives } } }
local adb                     -- SKQuestsDB.journal: { point }

local function Plain(v) if v == nil or (issecretvalue and issecretvalue(v)) then return nil end return v end
local function Ask(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a, b, c = pcall(fn, ...)
    if ok then return Plain(a), Plain(b), Plain(c) end
end

----------------------------------------------------------------------
-- The chain index: every quest for you, linked to the ones before and after it (in the background)
----------------------------------------------------------------------

local idx = { built = false, building = false }
local parent = {}             -- union-find over quest ids
local function Find(q)
    local p = parent[q]
    if p == nil then parent[q] = q; return q end
    if p == q then return q end
    local r = Find(p)
    parent[q] = r
    return r
end
local function Union(a, b)
    local ra, rb = Find(a), Find(b)
    if ra ~= rb then parent[rb] = ra end
end

local function List(v) return type(v) == "table" and v or {} end

function J.BuildIndex(done)
    if idx.built or idx.building then return end
    if not (D.Connected() and D.Ready()) then return end
    idx.building = true
    idx.forMe, idx.zoneOf, idx.before, idx.lower, idx.zones, idx.led = {}, {}, {}, {}, {}, {}
    idx.classQ = {}
    local all = {}
    for z, ids in pairs(D.ZoneIds()) do
        for _, q in ipairs(ids) do all[#all + 1] = q; idx.zoneOf[q] = z end
    end
    local i, n = 1, #all
    local function Step()
        local stop = math.min(n, i + 299)
        for k = i, stop do
            local q = all[k]
            if D.ForMe(q) then
                idx.forMe[q] = true
                local z = idx.zoneOf[q]
                idx.zones[z] = (idx.zones[z] or 0) + 1
                idx.lower[q] = (D.Name(q) or ""):lower()
                local rc = D.Field("requiredClasses", q) or 0
                if (type(rc) == "number" and rc ~= 0) or D.ZoneKind(z) == "class" then
                    idx.classQ[#idx.classQ + 1] = q
                end
                local b = idx.before[q] or {}
                for _, p in ipairs(List(D.Field("preQuestSingle", q))) do b[#b + 1] = p end
                for _, p in ipairs(List(D.Field("preQuestGroup", q))) do b[#b + 1] = p end
                idx.before[q] = b
                local nx = D.Field("nextQuestInChain", q)
                if type(nx) == "number" and nx > 0 then
                    idx.before[nx] = idx.before[nx] or {}
                    table.insert(idx.before[nx], q)
                    idx.led[nx] = idx.led[nx] or {}
                    table.insert(idx.led[nx], q)
                end
            end
        end
        i = stop + 1
        if i <= n then C_Timer.After(0, Step); return end
        -- links only between quests for you: other races' and classes' quests stay out of your chains
        for q, b in pairs(idx.before) do
            if idx.forMe[q] then
                for _, p in ipairs(b) do if idx.forMe[p] then Union(q, p) end end
            end
        end
        idx.members = {}
        for q in pairs(idx.forMe) do
            local r = Find(q)
            idx.members[r] = idx.members[r] or {}
            table.insert(idx.members[r], q)
        end
        idx.building, idx.built = false, true
        if done then done() end
        -- the tracked chain is known now: the quest tracker's bees, and the map marks
        if cdb and cdb.tracked then
            if ns.QuestTracker and ns.QuestTracker.Refresh then ns.QuestTracker.Refresh() end
            if ns.Marks and ns.Marks.Refresh then ns.Marks.Refresh() end
        end
    end
    Step()
end

-- how deep a quest sits in its chain (the longest way to it from a chain's start)
local depth = {}
local function Depth(q, seen)
    if depth[q] then return depth[q] end
    seen = seen or {}
    if seen[q] then return 1 end
    seen[q] = true
    local d = 1
    for _, p in ipairs(idx.before[q] or {}) do
        if idx.forMe[p] and Find(p) == Find(q) then d = math.max(d, Depth(p, seen) + 1) end
    end
    seen[q] = nil
    depth[q] = d
    return d
end

-- a chain: its steps in order (by depth, then level, then id); nil for a quest on its own
local chainCache = {}
local function Chain(q)
    if not idx.built or not idx.forMe[q] then return nil end
    local r = Find(q)
    local m = idx.members[r]
    if not m or #m < 2 then return nil end
    if chainCache[r] then return chainCache[r] end
    local steps = {}
    for _, s in ipairs(m) do steps[#steps + 1] = s end
    table.sort(steps, function(a, b)
        local da, db_ = Depth(a), Depth(b)
        if da ~= db_ then return da < db_ end
        local la, lb = D.Level(a), D.Level(b)
        if la ~= lb then return la < lb end
        return a < b
    end)
    local c = { root = r, steps = steps, name = D.Name(steps[1]) }
    chainCache[r] = c
    return c
end
J.Chain = Chain

----------------------------------------------------------------------
-- A quest's state for you, by shape
----------------------------------------------------------------------

local LOCK = "Interface\\LFGFrame\\UI-LFG-ICON-LOCK"
local LOCK2 = "Interface\\PetBattles\\PetBattle-LockIcon"
local BANG = "Interface\\GossipFrame\\AvailableQuestIcon"
local HANDIN = "Interface\\GossipFrame\\ActiveQuestIcon"
local TICK = "Interface\\RaidFrame\\ReadyCheck-Ready"
local CROSS = "Interface\\RaidFrame\\ReadyCheck-NotReady"

local function IsComplete(q)
    local Q = _G.C_QuestLog
    if Q and Q.IsComplete then return Ask(Q.IsComplete, q) == true end
    return false
end

-- a quest you can never do any more, and why (false if you still can): the other side of a choice
-- taken, a level it no longer allows, no one who gives it, or a quest it needs that is itself gone.
-- These count as finished, so a choice or an optional quest never keeps a chain or a zone from done.
local gone = {}
local function List_(v) return type(v) == "table" and v or {} end
local function Gone(q)
    if gone[q] ~= nil then return gone[q] end
    if D.Done(q) or D.InLog(q) then gone[q] = false; return false end
    gone[q] = false                                   -- (a loop in the links stops here)
    local why
    for _, x in ipairs(List_(D.Field("exclusiveTo", q))) do
        if D.Done(x) or D.InLog(x) then why = "You chose another quest: " .. D.Name(x); break end
    end
    if not why then
        local maxLv = D.Field("requiredMaxLevel", q)
        local lv = UnitLevel and Plain(UnitLevel("player"))
        if type(maxLv) == "number" and maxLv > 0 and lv and lv > maxLv then why = "Too high a level for it now" end
    end
    if not why then
        local sb = D.Field("startedBy", q)
        local any = false
        if type(sb) == "table" then
            for k = 1, 3 do if type(sb[k]) == "table" and sb[k][1] then any = true end end
        end
        if not any then why = "No one gives this quest" end
    end
    if not why then
        for _, p in ipairs(List_(D.Field("preQuestGroup", q))) do
            if not D.Done(p) and Gone(p) then why = "Needs " .. D.Name(p) .. ", which you can no longer do"; break end
        end
    end
    if not why then
        local one = List_(D.Field("preQuestSingle", q))
        if #one > 0 then
            local open = false
            for _, p in ipairs(one) do if D.Done(p) or not Gone(p) then open = true; break end end
            if not open then why = "Needs a quest you can no longer do" end
        end
    end
    gone[q] = why or false
    return gone[q]
end
J.Gone = Gone

-- "done" | "ready" | "active" | "next" | "locked" | "skipped" | "gone", and the words for it
local function Status(q)
    if D.Done(q) then
        local e = cdb and cdb.log[q]
        return "done", (e and e.d) and ("Done " .. date("%d %b %Y", e.d)) or "Done"
    end
    if D.InLog(q) then
        if IsComplete(q) then return "ready", "Ready to hand in" end
        return "active", "In your quest log"
    end
    local ok, why = D.Available(q)
    if why == "went on without it" then return "skipped", "Skipped: you went on without it" end
    local g = Gone(q)
    if g then return "gone", g end
    -- a quest a chain leads to (and nothing else says what it needs): after the step before it
    if ok and idx.led and idx.led[q] then
        local before
        for _, p in ipairs(idx.led[q]) do
            if idx.forMe[p] then
                if D.Done(p) then before = nil; break end
                before = before or p
            end
        end
        if before then ok, why = false, "needs quest " .. before .. " first" end
    end
    if ok then return "next", "Ready to pick up" end
    if why and why:find("^another quest") then return "locked", "You took another quest instead" end
    if why and why:find("^needs quest") then
        local p = tonumber(why:match("(%d+)"))
        return "locked", p and ("After " .. D.Name(p)) or "After an earlier quest"
    end
    if why and why:find("^needs one of") then return "locked", "After an earlier quest" end
    return "locked", why and (why:sub(1, 1):upper() .. why:sub(2)) or "Not yet"
end
J.Status = Status

-- the shape for a state on an icon holder (a frame with .tex, .text and .dots)
local function Shape(h, st)
    h.tex:Hide(); h.text:Hide()
    for _, d in ipairs(h.dots) do d:Hide() end
    h.state = st
    if st == "active" then
        for _, d in ipairs(h.dots) do d:Show() end
        return
    end
    if st == "gone" and W.Exists(CROSS) then
        h.tex:SetTexture(CROSS)
        h.tex:SetDesaturated(true)
        h.tex:Show()
        return
    end
    if st == "skipped" then
        h.text:SetText(">>")
        h.text:SetTextColor(0.6, 0.6, 0.6)
        h.text:Show()
        return
    end
    h.text:SetTextColor(1, 0.82, 0)
    local path = (st == "done" and TICK) or (st == "next" and BANG) or (st == "ready" and HANDIN)
        or (st == "locked" and (W.Exists(LOCK) and LOCK or W.Exists(LOCK2) and LOCK2)) or nil
    if path and W.Exists(path) then
        h.tex:SetTexture(path)
        h.tex:SetDesaturated(st == "locked")
        h.tex:Show()
    else
        h.text:SetText((st == "done" and "+") or (st == "next" and "!") or (st == "ready" and "?") or "x")
        h.text:Show()
    end
end

local function NewIcon(parentFrame, size)
    local h = CreateFrame("Frame", nil, parentFrame)
    h:SetSize(size, size)
    h.tex = h:CreateTexture(nil, "ARTWORK")
    h.tex:SetAllPoints()
    h.text = h:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    h.text:SetPoint("CENTER")
    h.dots = {}
    for k = 1, 3 do
        local d = h:CreateTexture(nil, "ARTWORK")
        d:SetTexture(ns.MEDIA .. "Circle")
        d:SetSize(size / 4, size / 4)
        d:SetVertexColor(1, 0.82, 0, 1)
        d:SetPoint("CENTER", (k - 2) * size / 3.2, 0)
        h.dots[k] = d
    end
    return h
end

----------------------------------------------------------------------
-- The diary: when a quest was picked up and done, and its story text
----------------------------------------------------------------------

local function LogIndex(q)
    local Q = _G.C_QuestLog
    if Q and Q.GetLogIndexForQuestID then
        local i = Ask(Q.GetLogIndexForQuestID, q)
        if i and i > 0 then return i end
    end
    if _G.GetNumQuestLogEntries and _G.GetQuestLogTitle then
        local n = Ask(GetNumQuestLogEntries) or 0
        for i = 1, n do
            local id = select(9, pcall(GetQuestLogTitle, i))   -- (pcall's true, then the 8 answers: the quest id last)
            if Plain(id) == q then return i end
        end
    end
end

-- the quest's text, read from the log by its place in the log. The log's selection is never changed:
-- selecting a quest from an addon ran the game's own quest-log code under the addon's name, and the
-- game's objective tracker picked that up ("Auras cannot be accessed when secret while tainted by
-- SKQuests", seen on leaving a group). A client that ignores the index answers for whichever quest is
-- selected in the log; that answer is not kept (the quest giver's window still keeps the story).
local readByIndex            -- nil: not tried yet; false: this client ignores the index
local function ReadStory(q)
    if InCombatLockdown and InCombatLockdown() then return nil end
    if not _G.GetQuestLogQuestText then return nil end
    local i = LogIndex(q)
    if not i then return nil end
    local text, objectives = Ask(GetQuestLogQuestText, i)
    if type(text) ~= "string" or text == "" then return nil end
    local Q = _G.C_QuestLog
    local sel = Q and Q.GetSelectedQuest and Ask(Q.GetSelectedQuest)
    if sel ~= q then
        local selText = Ask(GetQuestLogQuestText)
        if selText == text then readByIndex = false; return nil end
    end
    readByIndex = true
    return { text, type(objectives) == "string" and objectives or nil }
end

-- at a quest giver: the quest's text is on screen, so keep it (taken or not), and the words on handing in
local function FromGiver(event)
    if not cdb then return end
    local q = _G.GetQuestID and Ask(GetQuestID)
    if type(q) ~= "number" or q <= 0 then return end
    cdb.story[q] = cdb.story[q] or {}
    local s = cdb.story[q]
    if event == "QUEST_DETAIL" then
        local text = _G.GetQuestText and Ask(GetQuestText)
        local obj = _G.GetObjectiveText and Ask(GetObjectiveText)
        if type(text) == "string" and text ~= "" then s[1] = text end
        if type(obj) == "string" and obj ~= "" then s[2] = obj end
    elseif event == "QUEST_COMPLETE" then
        local text = _G.GetRewardText and Ask(GetRewardText)
        if type(text) == "string" and text ~= "" then s.hand = text end
    end
    if not s[1] and not s.hand then cdb.story[q] = nil end
end
J.FromGiver = FromGiver

-- LibQuestDB (the QuestDB addon, MIT): every quest's text, when installed. Found through LibStub
-- (QuestieDB has a global of the same name, so the global is only used if it can give text).
local function LoreLib()
    local lib = LibStub and LibStub("LibQuestDB-1.0", true)
    if type(lib) == "table" and type(lib.GetQuestText) == "function" then return lib end
    local g = rawget(_G, "QuestDB")
    if type(g) == "table" and type(g.GetQuestText) == "function" then return g end
end
J.LoreLib = LoreLib

-- the text's markers filled in: $N your name, $C class, $R race, $B a new line, $Ghe:she;
local function Expand(t)
    if type(t) ~= "string" or t == "" then return nil end
    local name = Ask(UnitName, "player") or "you"
    local class = Ask(UnitClass, "player") or "adventurer"
    local race = Ask(UnitRace, "player") or "adventurer"
    local female = Ask(UnitSex, "player") == 3
    t = t:gsub("%$[Gg]%s*([^:;]*):([^;]*);", function(m, f) return female and f or m end)
    t = t:gsub("%$[Bb]", "\n"):gsub("%$[Nn]", name):gsub("%$[Cc]", class):gsub("%$[Rr]", race)
    return t
end
J.Expand = Expand

-- { details, objectives, hand } from LibQuestDB, or nil
local function Lore(q)
    local lib = LoreLib()
    if not lib then return nil end
    local ok, t = pcall(lib.GetQuestText, lib, q)
    if not ok or type(t) ~= "table" then return nil end
    local out = { Expand(t.details), Expand(t.objectives), hand = Expand(t.offerReward) }
    if out[1] or out[2] or out.hand then return out end
end

local tries = {}               -- a story the game has not loaded yet is asked for a few times, not forever
local function Keep(q)
    if not cdb or not q or (cdb.story[q] and cdb.story[q][1]) then return end
    if (tries[q] or 0) >= 3 then return end
    local s = ReadStory(q)
    if s then
        cdb.story[q] = cdb.story[q] or {}
        cdb.story[q][1], cdb.story[q][2] = s[1], s[2]
    else
        tries[q] = (tries[q] or 0) + 1
    end
end

-- every quest in the log whose story is not kept yet
local function Sweep()
    local Q = _G.C_QuestLog
    if not (cdb and Q and Q.GetNumQuestLogEntries and Q.GetInfo) then return end
    local n = Ask(Q.GetNumQuestLogEntries) or 0
    for i = 1, n do
        local info = Ask(Q.GetInfo, i)
        local id = type(info) == "table" and not info.isHeader and Plain(info.questID)
        if id then
            cdb.log[id] = cdb.log[id] or {}
            Keep(id)
        end
    end
end


----------------------------------------------------------------------
-- For the window
----------------------------------------------------------------------

-- the zone you stand in, as QuestieDB numbers it
local function HereZone()
    local map = C_Map and C_Map.GetBestMapForUnit and Ask(C_Map.GetBestMapForUnit, "player")
    local guard = 0
    while map and guard < 6 do
        local z = D.ZoneOfMap(map)
        if z then return z end
        local info = C_Map.GetMapInfo and Ask(C_Map.GetMapInfo, map)
        map = type(info) == "table" and Plain(info.parentMapID) or nil
        guard = guard + 1
    end
end
J.HereZone = HereZone

function J.LevelText(q)
    local lv = D.Level(q)
    return ("[%s] %s"):format(lv and lv > 0 and lv or "?", D.Name(q))
end
-- red, green, blue only (the tracker's colour gives more, which SetTextColor would take as alpha)
function J.LevelColor(q)
    if ns.QuestColor then
        local r, g, b = ns.QuestColor(D.Level(q))
        if type(r) == "number" and type(g) == "number" and type(b) == "number" then return r, g, b end
    end
    return 1, 0.82, 0
end

-- finished for the diary: done, or another quest taken in its place
local function Finished(q)
    if D.Done(q) then return true end
    local _, why = D.Available(q)
    if why == "went on without it" then return true end
    return Gone(q) and true or false
end
J.Finished = Finished

-- a list of quests in chains and on their own:
-- { open = { chain ... }, finished = { chain ... }, singles = { id ... } } (chain.done set)
function J.Group(ids)
    local open, finished, singles, seen = {}, {}, {}, {}
    for _, q in ipairs(ids) do
        if idx.forMe[q] then
            local c = Chain(q)
            if c then
                if not seen[c] then
                    seen[c] = true
                    local done = 0
                    for _, s in ipairs(c.steps) do if Finished(s) then done = done + 1 end end
                    c.done = done
                    if done == #c.steps then finished[#finished + 1] = c else open[#open + 1] = c end
                end
            elseif not seen[q] then
                seen[q] = true
                singles[#singles + 1] = q
            end
        end
    end
    local function ByLevel(a, b)
        local la, lb = D.Level(a), D.Level(b)
        if la ~= lb then return la < lb end
        return D.Name(a) < D.Name(b)
    end
    local function ChainLevel(a, b) return ByLevel(a.steps[1], b.steps[1]) end
    table.sort(open, ChainLevel); table.sort(finished, ChainLevel)
    table.sort(singles, function(a, b)
        local fa, fb = Finished(a), Finished(b)
        if fa ~= fb then return fb end
        return ByLevel(a, b)
    end)
    return { open = open, finished = finished, singles = singles }
end

-- the open chains in a leveller's order, each kept whole (its steps stay in story order):
--   ready     the next step can be taken ("!") or handed in ("?"): by quest hub (where that
--             step's giver stands; chains whose givers stand close together side by side), the hub
--             nearest you first, else the busiest; in a hub, by level
--   going     the next step is in your log: by level
--   coming    the next step is locked: in the order they open up (the level it needs, then level)
local HUB = 0.06               -- givers this close (of the map's width) are one hub
function J.Order(open, map)
    local ready, going, coming = {}, {}, {}
    for _, c in ipairs(open) do
        local nxt
        for _, s in ipairs(c.steps) do if not Finished(s) then nxt = s; break end end
        c.nextStep = nxt
        local st = nxt and Status(nxt) or "locked"
        if st == "next" or st == "ready" then
            local who = (st == "ready") and D.Finisher(nxt, map) or D.Starter(nxt, map)
            c.spot = (who and who.map == map and who.x) and { who.x, who.y } or nil
            ready[#ready + 1] = c
        elseif st == "active" then
            going[#going + 1] = c
        else
            coming[#coming + 1] = c
        end
    end
    local function Lv(c) return D.Level(c.nextStep or c.steps[1]) end
    -- the hubs
    local hubs = {}
    for _, c in ipairs(ready) do
        local into
        if c.spot then
            for _, h in ipairs(hubs) do
                if h.x and (h.x - c.spot[1]) ^ 2 + (h.y - c.spot[2]) ^ 2 <= HUB * HUB then into = h; break end
            end
        end
        if not into then
            into = { x = c.spot and c.spot[1], y = c.spot and c.spot[2], chains = {} }
            hubs[#hubs + 1] = into
        end
        table.insert(into.chains, c)
    end
    local px, py
    if map and C_Map and C_Map.GetPlayerMapPosition then
        local pos = Ask(C_Map.GetPlayerMapPosition, map, "player")
        if type(pos) == "table" and pos.GetXY then
            local ok, x, y = pcall(pos.GetXY, pos)
            if ok and type(x) == "number" and x > 0 then px, py = x, y end
        end
    end
    table.sort(hubs, function(a, b)
        if (a.x ~= nil) ~= (b.x ~= nil) then return a.x ~= nil end
        if px and a.x and b.x then
            local da, db_ = (a.x - px) ^ 2 + (a.y - py) ^ 2, (b.x - px) ^ 2 + (b.y - py) ^ 2
            if da ~= db_ then return da < db_ end
        end
        if #a.chains ~= #b.chains then return #a.chains > #b.chains end
        return Lv(a.chains[1]) < Lv(b.chains[1])
    end)
    local readyOut = {}
    for _, h in ipairs(hubs) do
        table.sort(h.chains, function(a, b) return Lv(a) < Lv(b) end)
        for _, c in ipairs(h.chains) do readyOut[#readyOut + 1] = c end
    end
    table.sort(going, function(a, b) return Lv(a) < Lv(b) end)
    table.sort(coming, function(a, b)
        local ra = D.Field("requiredLevel", a.nextStep or a.steps[1]) or 0
        local rb = D.Field("requiredLevel", b.nextStep or b.steps[1]) or 0
        if ra ~= rb then return ra < rb end
        return Lv(a) < Lv(b)
    end)
    return readyOut, going, coming
end

-- the quests for you in a zone (QuestieDB's zone number), and how many are finished
function J.ZoneQuests(z)
    local out = {}
    for _, q in ipairs(D.ZoneIds()[z] or {}) do if idx.forMe[q] then out[#out + 1] = q end end
    return out
end
local zoneDone = {}
function J.ZoneProgress(z)
    local c = zoneDone[z]
    if c then return c[1], c[2] end
    local n, d = 0, 0
    for _, q in ipairs(J.ZoneQuests(z)) do
        n = n + 1
        if Finished(q) then d = d + 1 end
    end
    zoneDone[z] = { d, n }
    return d, n
end
function J.ForgetProgress() wipe(zoneDone); wipe(gone) end

-- your class's quests: the class quest sort, and any quest only your class can take
function J.ClassQuests() return idx.classQ or {} end

-- the story text for the window: the game's words kept, LibQuestDB for anything missing,
-- QuestieDB's objectives line failing that
function J.StoryText(q)
    if D.InLog(q) then Keep(q) end
    local own = cdb and cdb.story[q] or {}
    local lore = (not own[1] or not own.hand) and Lore(q) or nil
    local details = own[1] or (lore and lore[1])
    local objectives = own[1] and own[2] or (lore and lore[2]) or own[2]
    local hand = own.hand or (lore and lore.hand)
    local t
    if details then
        t = details
        if objectives and objectives ~= "" then t = t .. "\n\n|cffffd100Objectives|r\n" .. objectives end
    end
    if hand and hand ~= "" then
        t = (t and (t .. "\n\n") or "") .. "|cffffd100On handing in|r\n" .. hand
    end
    if t and lore and ((not own[1] and lore[1]) or (not own.hand and lore.hand)) then
        t = t .. "\n\n|cff999999(Text from LibQuestDB.)|r"
    end
    if not t then
        local lines = {}
        local o = D.Field("objectivesText", q)
        if type(o) == "string" then o = { o } end
        for _, line in ipairs(type(o) == "table" and o or {}) do
            if type(line) == "string" and line ~= "" then lines[#lines + 1] = line end
        end
        if #lines > 0 then
            t = "|cffffd100Objectives|r\n" .. table.concat(lines, "\n")
                .. "\n\n|cff999999(The short line from QuestieDB: the full story is kept when a quest giver shows "
                .. "you the quest, or while it is in your log.)|r"
        elseif D.Done(q) then
            t = "|cff999999Done before SKQuests kept stories. Stories are kept when a quest giver shows you a quest, "
                .. "or while it is in your log.|r"
        else
            t = "|cff999999The story shows once a quest giver shows you this quest, and stays here after.|r"
        end
    end
    return t
end

J.Shape, J.NewIcon, J.Depth, J.Keep = Shape, NewIcon, Depth, Keep

----------------------------------------------------------------------
-- The tracked chain: one at a time (the Track button on a chain's flowchart), its next stops on
-- the map and minimap. A stop is one place to go: pick a step up, do its objectives, hand it in.
----------------------------------------------------------------------

local MAX_STOPS = 5
local NEAR = 0.05              -- a target's spawns this close (of the map's width) are one spot

-- the tracked chain (kept as its first step), or nil
function J.Tracked()
    local id = cdb and cdb.tracked
    if not id or not idx.built then return nil end
    return Chain(id)
end
function J.IsTracked(c)
    return c and cdb and cdb.tracked == c.steps[1] or false
end
function J.Track(c)
    if not cdb then return end
    cdb.tracked = c and c.steps[1] or nil
    if ns.Marks and ns.Marks.Refresh then ns.Marks.Refresh() end
    if ns.QuestTracker and ns.QuestTracker.Refresh then ns.QuestTracker.Refresh() end   -- its bees
end

-- the biggest spot of a quest's targets (on the map of the stop before it, when it has one there)
local function BestSpot(q, map)
    local best
    for _, t in ipairs(D.QuestTargets(q, NEAR)) do
        local here = map and t.map == map
        if not best or (here and best.map ~= map) or ((here or best.map ~= map) and (t.count or 1) > (best.count or 1)) then
            best = t
        end
    end
    return best
end

-- the next stops: { { kind = "start" | "pick" | "objective" | "hand", step, quest, map, x, y, id, who, what, count } }
-- ("start" is picking up the chain's first quest)
function J.Stops(max)
    max = max or MAX_STOPS
    local c = J.Tracked()
    local out = {}
    if not c then return out end
    local last
    local function Add(kind, step, q, at, extra)
        if #out >= max or not (at and at.map and at.x) then return end
        local s = { kind = kind, step = step, quest = q, map = at.map, x = at.x, y = at.y, id = at.id,
            who = at.kind, what = at.what, count = at.count, quests = { q } }
        out[#out + 1] = s
        last = at.map
    end
    for i, q in ipairs(c.steps) do
        if #out >= max then break end
        if not Finished(q) then
            local st = Status(q)
            local inLog = st == "active" or st == "ready"
            if not inLog then Add(i == 1 and "start" or "pick", i, q, D.Starter(q, last)) end
            if st ~= "ready" then Add("objective", i, q, BestSpot(q, last)) end
            Add("hand", i, q, D.Finisher(q, last))
        end
    end
    return out
end


----------------------------------------------------------------------
-- Show on map: the world map opened on the giver's map, the giver marked there
----------------------------------------------------------------------

local function ShowOnMap(q, s)
    if not (s and s.map) then return end
    if ns.Marks and ns.Marks.Focus then
        ns.Marks.Focus({ map = s.map, x = s.x, y = s.y, kind = s.kind, id = s.id, quests = { q } })
    end
    if _G.OpenWorldMap then
        pcall(OpenWorldMap, s.map)
    elseif WorldMapFrame and not WorldMapFrame:IsShown() then
        if _G.ShowUIPanel then pcall(ShowUIPanel, WorldMapFrame) else WorldMapFrame:Show() end
    end
    if WorldMapFrame and WorldMapFrame.SetMapID then pcall(WorldMapFrame.SetMapID, WorldMapFrame, s.map) end
end
J.ShowOnMap = ShowOnMap


function J.Index() return idx end
function J.Settings() return cdb end
function J.Window() return adb end

function J.Debug(print)
    print(("journal: index %s; %d quests for you in %d zones"):format(idx.built and "ready" or (idx.building and "building" or "not built"),
        (function() local n = 0; for _ in pairs(idx.forMe or {}) do n = n + 1 end; return n end)(),
        (function() local n = 0; for _ in pairs(idx.zones or {}) do n = n + 1 end; return n end)()))
    local n, s = 0, 0
    for _ in pairs(cdb and cdb.log or {}) do n = n + 1 end
    for _ in pairs(cdb and cdb.story or {}) do s = s + 1 end
    print(("  diary: %d quests noted, %d stories kept; zone here: %s"):format(n, s, tostring(HereZone())))
    -- does this QuestieDB have the short objectives lines? (looks through the first quests for one)
    local have = 0
    for q in pairs(idx.forMe or {}) do
        local o = D.Field("objectivesText", q)
        if (type(o) == "table" and o[1]) or (type(o) == "string" and o ~= "") then have = have + 1 end
        if have >= 1 then break end
    end
    print("  QuestieDB objectives lines: " .. (have > 0 and "yes" or "none found"))
    print("  LibQuestDB (quest texts): " .. (LoreLib() and "found" or "not installed"))
    print("  stories from the quest log: " .. (readByIndex == true and "read by log place (the log's selection untouched)"
        or readByIndex == false and "this client ignores the log place: kept from quest givers only"
        or "not tried yet"))
end

----------------------------------------------------------------------
-- Events: what you pick up and hand in, and when
----------------------------------------------------------------------

local pending = false
local function Soon()
    if pending then return end
    pending = true
    C_Timer.After(0.5, function()
        pending = false
        Sweep()
        J.ForgetProgress()
        -- the tracked chain finished: stop tracking it
        local c = J.Tracked()
        if c then
            local left = false
            for _, q in ipairs(c.steps) do if not Finished(q) then left = true; break end end
            if not left then
                J.Track(nil)
                ns.Print(("chain finished: %s. No chain is tracked now."):format(c.name))
            end
        end
        if ns.JournalWindow then ns.JournalWindow.Refresh() end
    end)
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
for _, e in ipairs({ "QUEST_ACCEPTED", "QUEST_TURNED_IN", "QUEST_LOG_UPDATE", "PLAYER_LEVEL_UP", "PLAYER_REGEN_ENABLED",
                     "QUEST_DETAIL", "QUEST_COMPLETE" }) do
    pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function(_, event, a, b)
    if event == "PLAYER_LOGIN" then
        local root, char = ns.InitDB()
        root.journal = type(root.journal) == "table" and root.journal or {}
        adb = root.journal
        char.journal = type(char.journal) == "table" and char.journal or {}
        cdb = char.journal
        cdb.log = type(cdb.log) == "table" and cdb.log or {}
        cdb.story = type(cdb.story) == "table" and cdb.story or {}
        C_Timer.After(3, Sweep)
        return
    end
    if not cdb then return end
    if event == "QUEST_DETAIL" or event == "QUEST_COMPLETE" then
        FromGiver(event)
        if ns.JournalWindow then ns.JournalWindow.Refresh() end
        return
    elseif event == "PLAYER_REGEN_ENABLED" then
        wipe(tries)               -- out of a fight: stories skipped during it can be read now
    elseif event == "QUEST_ACCEPTED" then
        -- classic sends (log index, quest id), newer clients (quest id)
        local id = Plain(b) or Plain(a)
        if type(id) == "number" and id > 0 then
            cdb.log[id] = cdb.log[id] or {}
            cdb.log[id].a = cdb.log[id].a or time()
            C_Timer.After(0.2, function() Keep(id) end)
        end
    elseif event == "QUEST_TURNED_IN" then
        local id = Plain(a)
        if type(id) == "number" then
            cdb.log[id] = cdb.log[id] or {}
            cdb.log[id].d = time()
        end
    end
    Soon()
end)
