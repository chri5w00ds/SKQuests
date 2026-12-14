--[[-------------------------------------------------------------------------
  SKQuests - map marks

  Only the quest chain you track (the Track button on a chain's flowchart in
  the journal): its next stops (1 to 10, five by default) on the world map and the minimap, each
  with its step number, the next one pulsing. Everything else is left to the
  game's own quest markers.
    the bee with a book      the chain's first giver
    the bee                  a later step to pick up, or a step's targets (spawns close
                             together grouped into one spot)
    the green bee with tick  where to hand a step in
  Each on a soft dark smoke. Hover one for who, what and which step.

  The world map marks sit on a layer of our own over the map, never among
  the map's own pin providers: in a fight the game blocks its own quest
  markers once an addon's code runs inside their refresh, and blames the
  addon. The minimap marks go through SKTools' minimap-only copy of
  HereBeDragons-Pins (shared with SKTools when both are loaded).
---------------------------------------------------------------------------]]

local ADDON, ns = ...

local D = ns.QuestData
local HBDPins = LibStub and LibStub("SKTools-HereBeDragons-Pins-Minimap", true)

ns.MARK_DEFAULTS = {
    shown = true,            -- the tracked chain's marks on (shift-left-click the minimap button)
    minimap = true,          -- on the minimap as well as the world map
    size = 24,               -- on the world map
    miniSize = 15,           -- on the minimap
    smoke = 0.6,             -- how dark the smoke behind each mark
    ahead = 5,               -- how many of the tracked chain's next stops are shown (1: only where to go now)
}

local KIND = {
    start     = { tex = "MarkObjective", level = 30 },   -- the bee with a book: the chain's first giver
    pick      = { tex = "MarkGiver",     level = 30 },   -- the bee: a later step to pick up
    objective = { tex = "MarkGiver",     level = 20 },   -- the bee: a step's targets
    hand      = { tex = "MarkHandIn",    level = 40 },   -- the green bee with a tick
    focus     = { tex = "MarkObjective", level = 60 },   -- a giver the journal asked to show
}
local SAYS = { start = "Pick up", pick = "Pick up", objective = "Do", hand = "Hand in" }
local MAX_MARKS = 400        -- per map, so nothing can ever flood it

local db
local state = { world = 0, mini = 0, map = nil, why = "not set up" }

----------------------------------------------------------------------
-- A mark: the icon on its smoke, with a tooltip
----------------------------------------------------------------------

local function Plain(v) if v == nil or (issecretvalue and issecretvalue(v)) then return nil end return v end

local function QuestLine(qid)
    local lv = D.Level(qid)
    local r, g, b = 1, 0.82, 0
    if ns.QuestColor then r, g, b = ns.QuestColor(lv) end
    return ("[%s] %s"):format(lv > 0 and lv or "?", D.Name(qid)), r, g, b
end

-- the first of a mark's quests that is in your log (a pick-up's quest is not yet): the one a click selects
local function LogQuest(e)
    local Q = _G.C_QuestLog
    if not (e and Q and Q.GetLogIndexForQuestID) then return nil end
    for _, qid in ipairs(e.quests or {}) do
        local ok, i = pcall(Q.GetLogIndexForQuestID, qid)
        if ok and type(i) == "number" and i > 0 then return qid end
    end
end

-- a click on a bee does what a click on the game's quest circle does: that quest becomes the one the
-- map's arrow points at (and the tracker lights it). Only the game's own call is made - the quest log
-- is not opened from here, as opening it from an addon is what leaves the game's tracker tainted.
local function OnClick(self)
    local q = LogQuest(self.entry)
    if not q then return end
    if C_SuperTrack and C_SuperTrack.SetSuperTrackedQuestID then
        if ns.Touch then ns.Touch("map marks: map arrow set to a quest") end
        pcall(C_SuperTrack.SetSuperTrackedQuestID, q)
    end
end

local function OnEnter(self)
    local e = self.entry
    if not (e and _G.GameTooltip) then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    local who = e.who == "object" and D.ObjectName(e.id) or D.NpcName(e.id)
    if self.kind == "focus" then
        GameTooltip:SetText(D.NpcName(e.id), 1, 1, 1)
        GameTooltip:AddLine("From the journal:", 1, 0.82, 0)
    elseif self.kind == "objective" then
        GameTooltip:SetText(e.what or who, 1, 1, 1)
        if e.what and e.what ~= who then GameTooltip:AddLine(who, 0.8, 0.8, 0.8) end
        if (e.count or 1) > 1 then GameTooltip:AddLine(("%d spawn points around here"):format(e.count), 0.8, 0.8, 0.8) end
    else
        GameTooltip:SetText(who, 1, 1, 1)
    end
    if e.step then
        local r, g, b = 1, 0.82, 0
        if self.kind == "hand" then r, g, b = 0.25, 0.9, 0.25 end
        GameTooltip:AddLine(("%s (step %d of your tracked chain):"):format(SAYS[self.kind] or "", e.step), r, g, b)
    end
    for _, qid in ipairs(e.quests or {}) do
        local text, r, g, b = QuestLine(qid)
        GameTooltip:AddLine("  " .. text, r, g, b)
    end
    if LogQuest(e) then GameTooltip:AddLine("Click: point the map's arrow at this quest", 0.6, 0.6, 0.6) end
    GameTooltip:Show()
end
local function OnLeave() if _G.GameTooltip then GameTooltip:Hide() end end

local function NewMark()
    local m = CreateFrame("Button", nil, UIParent)
    m:EnableMouse(true)
    m.smoke = m:CreateTexture(nil, "BACKGROUND")
    m.smoke:SetTexture(ns.MEDIA .. "Smoke")
    m.smoke:SetVertexColor(0, 0, 0, 1)
    m.smoke:SetPoint("CENTER")
    m.icon = m:CreateTexture(nil, "ARTWORK")
    m.icon:SetAllPoints()
    -- the step number: a small navy disc with a gold edge, top right
    m.badgeEdge = m:CreateTexture(nil, "OVERLAY", nil, 1)
    m.badgeEdge:SetTexture(ns.MEDIA .. "Circle")
    m.badgeEdge:SetVertexColor(1, 0.82, 0, 1)
    m.badgeEdge:SetPoint("CENTER", m, "TOPRIGHT", -2, -2)
    m.badge = m:CreateTexture(nil, "OVERLAY", nil, 2)
    m.badge:SetTexture(ns.MEDIA .. "Circle")
    m.badge:SetVertexColor(0.04, 0.08, 0.19, 1)
    m.badge:SetPoint("CENTER", m.badgeEdge, "CENTER")
    m.num = m:CreateFontString(nil, "OVERLAY")
    m.num:SetFont(_G.STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 9, "")
    m.num:SetPoint("CENTER", m.badgeEdge, "CENTER", 0, 0)
    m.num:SetTextColor(1, 0.82, 0)
    m:RegisterForClicks("LeftButtonUp")
    m:SetScript("OnClick", OnClick)
    m:SetScript("OnEnter", OnEnter)
    m:SetScript("OnLeave", OnLeave)
    m:Hide()
    return m
end

-- the journal's giver pulses five beats, one a second, then stays (a redraw keeps its beat, not
-- restarts it); the tracked chain's next stop pulses as long as it is the next
local PULSES, GROW = 5, 0.35
local function Pulse(m)
    local e = m.entry
    local t = GetTime() - (e.pulseStart or 0)
    if not e.first and t >= PULSES then
        m:SetScript("OnUpdate", nil)
        m:SetSize(m.base, m.base)
        m.smoke:SetSize(m.base * 1.7, m.base * 1.45)
        return
    end
    local k = 1 + (e.first and 0.22 or GROW) * math.sin(math.pi * (t % 1))
    m:SetSize(m.base * k, m.base * k)
    m.smoke:SetSize(m.base * k * 1.7, m.base * k * 1.45)
end

local function Style(m, kind, entry, size, pulse)
    m.kind, m.entry = kind, entry
    m.base = size
    m:SetScript("OnUpdate", nil)
    if kind == "focus" then
        entry.pulseStart = entry.pulseStart or GetTime()
        if GetTime() - entry.pulseStart < PULSES then m:SetScript("OnUpdate", Pulse) end
    elseif pulse and entry.first then
        entry.pulseStart = entry.pulseStart or GetTime()
        m:SetScript("OnUpdate", Pulse)
    end
    m:SetSize(size, size)
    m.icon:SetTexture(ns.MEDIA .. KIND[kind].tex)
    m.smoke:SetSize(size * 1.7, size * 1.45)
    m.smoke:SetAlpha(db.smoke or 0.6)
    local b = math.max(10, math.floor(size * 0.55 + 0.5))
    m.badgeEdge:SetSize(b, b)
    m.badge:SetSize(b - 2, b - 2)
    m.num:SetFont(_G.STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", math.max(7, math.floor(b * 0.62)), "")
    local n = entry.step
    m.badgeEdge:SetShown(n ~= nil); m.badge:SetShown(n ~= nil); m.num:SetShown(n ~= nil)
    if n then m.num:SetText(tostring(n)) end
    m:Show()
end

local worldPool, worldUsed, miniPool, miniUsed = {}, {}, {}, {}
local function Acquire(pool, used)
    local m = table.remove(pool) or NewMark()
    used[#used + 1] = m
    return m
end
local function ReleaseAll(pool, used)
    for i = #used, 1, -1 do
        local m = used[i]; m:Hide(); m:ClearAllPoints(); m.entry = nil
        pool[#pool + 1] = m; used[i] = nil
    end
end

-- what to show on a map: { { kind, entry }, ... }: the tracked chain's next stops here (objectives
-- first so the others sit above them), and the journal's "Show on map" giver
local focus                   -- { map, x, y, kind, id, quests }: shown till the world map closes
local stops = {}              -- the tracked chain's next stops (from the journal), made fresh on each redraw
local function Collect(map, world)
    local out = {}
    if not (D.Connected() and D.Ready()) then return out end
    if world and focus and focus.map == map then out[#out + 1] = { "focus", focus } end
    if db.shown == false then return out end
    for i, st in ipairs(stops) do
        if st.map == map then
            st.first = i == 1
            if st.kind == "objective" then table.insert(out, 1, { st.kind, st }) else out[#out + 1] = { st.kind, st } end
        end
    end
    return out
end
local function MakeStops()
    local ahead = math.max(1, math.min(10, math.floor(tonumber(db and db.ahead) or 5)))
    stops = (ns.Journal and ns.Journal.Stops and ns.Journal.Stops(ahead)) or {}
end

----------------------------------------------------------------------
-- The world map: our own layer on the map's canvas (it pans and zooms with the map); marks keep
-- their size on screen however far in the map is zoomed
----------------------------------------------------------------------

local layer, layerScale, layerW, layerH

local function Canvas()
    local wm = WorldMapFrame
    if not wm then return nil end
    if wm.GetCanvas then
        local ok, c = pcall(wm.GetCanvas, wm)
        if ok and type(c) == "table" then return c end
    end
    local c = wm.ScrollContainer and wm.ScrollContainer.Child
    return type(c) == "table" and c or nil
end
local function CanvasScale()
    local sc = WorldMapFrame and WorldMapFrame.ScrollContainer
    if sc and sc.GetCanvasScale then
        local ok, v = pcall(sc.GetCanvasScale, sc)
        if ok and type(v) == "number" and v > 0 then return v end
    end
    return 1
end
-- our layer sits above everything the game draws on the map: its quest circles ("?" and "!") are
-- pins too, and with a lower layer they covered our bees. Set again on each draw, as the map's own
-- pins can be lifted while it is open. Frame levels stop at 10000: ours tops out at 9940.
local function Lift()
    local canvas = layer and layer:GetParent()
    local base = canvas and canvas:GetFrameLevel() or 0
    local want = math.min(math.max(base + 100, 9000), 9900)
    if layer:GetFrameLevel() ~= want then layer:SetFrameLevel(want) end
end
local function Layer()
    if layer then Lift(); return layer end
    local canvas = Canvas()
    if not canvas then return nil end
    layer = CreateFrame("Frame", nil, canvas)
    layer:SetAllPoints(canvas)
    Lift()
    return layer
end
local function Measure()
    layerScale = CanvasScale()
    local c = layer:GetParent()
    layerW, layerH = c:GetWidth() or 0, c:GetHeight() or 0
end
local function PlaceWorld(m)
    local s = 1 / (layerScale or 1)
    m:SetScale(s)
    m:ClearAllPoints()
    m:SetPoint("CENTER", layer, "TOPLEFT", m.mx * (layerW or 0) / s, -m.my * (layerH or 0) / s)
end

local function DrawWorld()
    ReleaseAll(worldPool, worldUsed)
    state.map, state.world = nil, 0
    if not (db and WorldMapFrame and WorldMapFrame:IsShown()) then return end
    local map = WorldMapFrame.GetMapID and WorldMapFrame:GetMapID()
    if not map or not Layer() then return end
    state.map = map
    Measure()
    local list = Collect(map, true)
    -- the journal's giver drawn last, on top of everything
    if list[1] and list[1][1] == "focus" then table.insert(list, table.remove(list, 1)) end
    for i, item in ipairs(list) do
        if i > MAX_MARKS then break end
        local m = Acquire(worldPool, worldUsed)
        m:SetParent(layer)
        m:SetFrameLevel(layer:GetFrameLevel() + KIND[item[1]].level)
        Style(m, item[1], item[2], (db.size or 24) * (item[1] == "focus" and 1.5 or 1), true)
        m.mx, m.my = item[2].x, item[2].y
        PlaceWorld(m)
    end
    state.world = #worldUsed
end

local function FollowZoom()
    if not layer or #worldUsed == 0 then return end
    local c = layer:GetParent()
    local sc, w, h = CanvasScale(), c:GetWidth() or 0, c:GetHeight() or 0
    if sc == layerScale and w == layerW and h == layerH then return end
    Measure()
    for _, m in ipairs(worldUsed) do PlaceWorld(m) end
end

----------------------------------------------------------------------
-- The minimap: the zone you are in
----------------------------------------------------------------------

local MINI = {}               -- HereBeDragons' reference for our minimap marks
local function DrawMinimap()
    if HBDPins then pcall(HBDPins.RemoveAllMinimapIcons, HBDPins, MINI) end
    ReleaseAll(miniPool, miniUsed)
    state.mini = 0
    if not (db and db.minimap and HBDPins) then return end
    local map = C_Map and C_Map.GetBestMapForUnit and Plain(C_Map.GetBestMapForUnit("player"))
    if not map then return end
    for i, item in ipairs(Collect(map)) do
        if i > MAX_MARKS then break end
        local m = Acquire(miniPool, miniUsed)
        Style(m, item[1], item[2], db.miniSize or 15)
        m:SetScale(1)
        pcall(HBDPins.AddMinimapIconMap, HBDPins, MINI, m, map, item[2].x, item[2].y, false, false)
    end
    state.mini = #miniUsed
end

----------------------------------------------------------------------
-- When to redraw
----------------------------------------------------------------------

local pending = false
local function Refresh()
    if not db then return end
    MakeStops()
    DrawWorld()
    DrawMinimap()
end
local function Soon()
    if pending then return end
    pending = true
    C_Timer.After(0.3, function() pending = false; Refresh() end)
end

-- follow the world map: opened, closed, another map, zoomed
local watcher = CreateFrame("Frame")
local shownMap, watchAcc = nil, 0
watcher:SetScript("OnUpdate", function(_, elapsed)
    watchAcc = watchAcc + elapsed
    if watchAcc < 0.2 then return end
    watchAcc = 0
    local wm = WorldMapFrame
    local open = wm and wm:IsShown()
    local map = open and wm.GetMapID and wm:GetMapID() or nil
    if map ~= shownMap then
        shownMap = map
        if not open then focus = nil end
        DrawWorld()
    elseif open then
        FollowZoom()
    end
end)

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
for _, e in ipairs({ "QUEST_ACCEPTED", "QUEST_TURNED_IN", "QUEST_REMOVED", "QUEST_LOG_UPDATE", "PLAYER_LEVEL_UP",
                     "ZONE_CHANGED_NEW_AREA", "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "PLAYER_ENTERING_WORLD" }) do
    pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGIN" then
        local root = ns.InitDB()
        root.marks = type(root.marks) == "table" and root.marks or {}
        for k, v in pairs(ns.MARK_DEFAULTS) do if root.marks[k] == nil then root.marks[k] = v end end
        db = root.marks
        -- index every quest giver in the background, then draw
        if D.Connected() then
            D.Build(function()
                state.why = "ready"
                -- a chain tracked from an earlier session: the journal's chain index is built now, in
                -- the background (not only when the journal opens), so the marks and the tracker's
                -- bees know the chain; once built it refreshes both
                local J = ns.Journal
                local jdb = J and J.Settings and J.Settings()
                if jdb and jdb.tracked and J.BuildIndex then J.BuildIndex() end
                Refresh()
            end)
            state.why = "indexing"
        else
            state.why = D.Why()
            ns.Print("the map marks need the QuestieDB addon (the WoW Forever build); the tracker works without it.")
        end
        return
    end
    Soon()
end)

ns.Marks = {
    Settings = function() return db end,
    -- the journal's "Show on map": this giver marked (bigger, on top) until the world map closes
    Focus = function(e)
        focus = e
        if WorldMapFrame and WorldMapFrame:IsShown() then DrawWorld() end
    end,
    -- shift-left-click on the minimap button: every mark off or on
    Toggle = function()
        if not db then return end
        db.shown = db.shown == false
        Refresh()
        return db.shown
    end,
    Refresh = function() Refresh() end,
    World = function() return worldUsed, layer end,
    Minimap = function() return miniUsed end,
    Debug = function(print)
        D.Debug(print)
        print(("map marks: %s; world map %s: %d marks; minimap: %d marks; minimap library %s"):format(state.why,
            tostring(state.map or "closed"), state.world, state.mini, HBDPins and "found" or "missing"))
        local c = ns.Journal and ns.Journal.Tracked and ns.Journal.Tracked()
        print("  tracked chain: " .. (c and c.name or "none (Track one on a chain's flowchart in the journal)")
            .. ("; stops shown ahead: %s"):format(tostring(db and db.ahead or 5)))
        for i, st in ipairs(stops) do
            print(("  %d. step %d %s %s on map %s at %.0f, %.0f"):format(i, st.step, st.kind, D.Name(st.quest),
                tostring(st.map), (st.x or 0) * 100, (st.y or 0) * 100))
        end
    end,
}
