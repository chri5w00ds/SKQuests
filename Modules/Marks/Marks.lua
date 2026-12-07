--[[-------------------------------------------------------------------------
  SKQuests - map marks

  On the world map and the minimap, from QuestieDB (Modules/Data):
    the bee with a book      someone with a quest you can pick up now
    the green bee with tick  where to hand in a quest you have finished
    the bee                  where your unfinished quests' targets are (spawns close together
                             grouped into one mark)
  Each on a soft dark smoke. Hover one for who and which quests.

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
    givers = true,           -- quests you can pick up
    handins = true,          -- quests to hand in
    objectives = true,       -- your quests' targets
    shown = true,            -- all marks on (shift-left-click the minimap button)
    minimap = true,          -- on the minimap as well as the world map
    hideGrey = true,         -- not quests grey for you (6 or more levels below you)
    size = 24,               -- on the world map
    miniSize = 15,           -- on the minimap
    smoke = 0.6,             -- how dark the smoke behind each mark
    group = 0.05,            -- targets' spawns this close together (of the map's width) make one mark
}

local KIND = {
    giver     = { tex = "MarkObjective", level = 30 },   -- the bee with a book
    handin    = { tex = "MarkHandIn",    level = 40 },   -- the green bee with a tick
    focus     = { tex = "MarkObjective", level = 60 },   -- a giver the journal asked to show
    objective = { tex = "MarkGiver",     level = 20 },   -- the bee
}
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

local function OnEnter(self)
    local e = self.entry
    if not (e and _G.GameTooltip) then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    local who = e.kind == "object" and D.ObjectName(e.id) or D.NpcName(e.id)
    if self.kind == "giver" or self.kind == "focus" then
        GameTooltip:SetText(who, 1, 1, 1)
        GameTooltip:AddLine(self.kind == "focus" and "From the journal:" or "Quests to pick up:", 1, 0.82, 0)
    elseif self.kind == "handin" then
        GameTooltip:SetText(who, 1, 1, 1)
        GameTooltip:AddLine("Hand in:", 0.25, 0.9, 0.25)
    else
        GameTooltip:SetText(e.what or who, 1, 1, 1)
        if e.what and e.what ~= who then GameTooltip:AddLine(who, 0.8, 0.8, 0.8) end
        if (e.count or 1) > 1 then GameTooltip:AddLine(("%d spawn points around here"):format(e.count), 0.8, 0.8, 0.8) end
        GameTooltip:AddLine("For:", 1, 0.82, 0)
    end
    for _, qid in ipairs(e.quests or {}) do
        local text, r, g, b = QuestLine(qid)
        GameTooltip:AddLine("  " .. text, r, g, b)
    end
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
    m:SetScript("OnEnter", OnEnter)
    m:SetScript("OnLeave", OnLeave)
    m:Hide()
    return m
end

-- the journal's giver pulses: five beats, one a second, then stays (a redraw keeps its beat, not restarts it)
local PULSES, GROW = 5, 0.35
local function Pulse(m)
    local e = m.entry
    local t = GetTime() - (e.pulseStart or 0)
    if t >= PULSES then
        m:SetScript("OnUpdate", nil)
        m:SetSize(m.base, m.base)
        m.smoke:SetSize(m.base * 1.7, m.base * 1.45)
        return
    end
    local k = 1 + GROW * math.sin(math.pi * (t % 1))
    m:SetSize(m.base * k, m.base * k)
    m.smoke:SetSize(m.base * k * 1.7, m.base * k * 1.45)
end

local function Style(m, kind, entry, size)
    m.kind, m.entry = kind, entry
    m.base = size
    m:SetScript("OnUpdate", nil)
    if kind == "focus" then
        entry.pulseStart = entry.pulseStart or GetTime()
        if GetTime() - entry.pulseStart < PULSES then m:SetScript("OnUpdate", Pulse) end
    end
    m:SetSize(size, size)
    m.icon:SetTexture(ns.MEDIA .. KIND[kind].tex)
    m.smoke:SetSize(size * 1.7, size * 1.45)
    m.smoke:SetAlpha(db.smoke or 0.6)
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

-- what to show on a map: { { kind, entry }, ... }, objectives first so the others sit above them
local focus                   -- { map, x, y, kind, id, quests }: shown till the world map closes
local function Collect(map, world)
    local out = {}
    if not (D.Connected() and D.Ready()) then return out end
    if world and focus and focus.map == map then out[#out + 1] = { "focus", focus } end
    if db.shown == false then return out end
    local filter
    if db.hideGrey and ns.QuestDifficulty then
        filter = function(qid) return ns.QuestDifficulty(D.Level(qid)) ~= "trivial" end
    end
    if db.objectives then for _, e in ipairs(D.Objectives(map, db.group or 0.05)) do out[#out + 1] = { "objective", e } end end
    if db.givers then for _, e in ipairs(D.Givers(map, filter)) do out[#out + 1] = { "giver", e } end end
    if db.handins then for _, e in ipairs(D.HandIns(map)) do out[#out + 1] = { "handin", e } end end
    return out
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
local function Layer()
    if layer then return layer end
    local canvas = Canvas()
    if not canvas then return nil end
    layer = CreateFrame("Frame", nil, canvas)
    layer:SetAllPoints(canvas)
    layer:SetFrameLevel(math.min((canvas:GetFrameLevel() or 0) + 2000, 9000))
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
        Style(m, item[1], item[2], (db.size or 24) * (item[1] == "focus" and 1.5 or 1))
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
            D.Build(function() state.why = "ready"; Refresh() end)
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
        local map = C_Map and C_Map.GetBestMapForUnit and Plain(C_Map.GetBestMapForUnit("player"))
        if map and D.Ready() then
            local g, h, o = #D.Givers(map), #D.HandIns(map), #D.Objectives(map, db and db.group or 0.05)
            print(("  here (map %d): %d givers with quests for you, %d hand-ins, %d objective places"):format(map, g, h, o))
        end
    end,
}
