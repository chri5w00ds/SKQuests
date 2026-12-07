-- SKQuests settings tab: Map marks.

local ADDON, ns = ...

local W = ns.W

local function M() return ns.Marks.Settings() or {} end
local function R() ns.Marks.Refresh() end

local function Build(panel)
    local L, R2, CW = 24, 400, 330

    W.Header(panel, "Map marks", L, -8, 680)
    W.Note(panel, "On the world map and the minimap, from the QuestieDB addon. Hover a mark for who it is and "
        .. "which quests.", L, -32, 700)
    local status = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    status:SetPoint("TOPLEFT", panel, "TOPLEFT", L, -52)
    status:SetWidth(700); status:SetJustifyH("LEFT")

    local function Kind(key, label, tip, x, y, icon)
        local c = panel:Add(W.Check(panel, label,
            function() return M()[key] ~= false end,
            function(v) M()[key] = v and true or false; R() end, CW), x + 26, y)
        c.tooltip = tip
        local t = panel:CreateTexture(nil, "ARTWORK")
        t:SetTexture(ns.MEDIA .. icon); t:SetSize(22, 22)
        t:SetPoint("TOPLEFT", panel, "TOPLEFT", x, y + 1)
        return c
    end
    Kind("givers", "Quests to pick up", "The bee with a book: someone with a quest you can take now (level, race, class "
        .. "and the quests before it all met).", L, -80, "MarkObjective")
    Kind("handins", "Quests to hand in", "The green bee with a tick: where to hand in a quest you have finished.",
        L, -106, "MarkHandIn")
    Kind("objectives", "Your quests' targets", "The bee: where the creatures, objects and item drops your unfinished "
        .. "quests need are. Spawns close together share one mark.", L, -132, "MarkGiver")

    local all = panel:Add(W.Check(panel, "Show the marks",
        function() return M().shown ~= false end,
        function(v) M().shown = v and true or false; R() end, CW), R2, -132)
    all.tooltip = "Every mark on or off at once. Shift-left-click the minimap button does the same."
    local mini = panel:Add(W.Check(panel, "On the minimap too",
        function() return M().minimap ~= false end,
        function(v) M().minimap = v and true or false; R() end, CW), R2, -80)
    mini.tooltip = "The same marks for the zone you are in, on the minimap."
    local grey = panel:Add(W.Check(panel, "Leave out grey quests",
        function() return M().hideGrey ~= false end,
        function(v) M().hideGrey = v and true or false; R() end, CW), R2, -106)
    grey.tooltip = "No bee for quests 6 or more levels below you (grey: little experience left in them)."

    W.Header(panel, "Look", L, -176, 680)
    panel:Add(W.Slider(panel, "Size on the world map", 12, 40, 1,
        function() return M().size or 24 end,
        function(v) M().size = v; R() end, W.px, CW), L, -202)
    panel:Add(W.Slider(panel, "Size on the minimap", 10, 30, 1,
        function() return M().miniSize or 15 end,
        function(v) M().miniSize = v; R() end, W.px, CW), R2, -202)
    panel:Add(W.Slider(panel, "Smoke darkness", 0, 1, 0.05,
        function() return M().smoke or 0.6 end,
        function(v) M().smoke = v; R() end, W.percent, CW), L, -256).tooltip =
        "The soft dark patch behind each mark, so it reads on any map. 0% leaves none."

    local grp = panel:Add(W.Slider(panel, "Group targets this close", 0, 0.2, 0.01,
        function() return M().group or 0.05 end,
        function(v) M().group = v; R() end, function(v) return v <= 0 and "every spawn" or ("%.0f%% of the map"):format(v * 100) end, CW), R2, -256)
    grp.tooltip = "A target's spawn points closer together than this (part of the map's width) become one mark in the "
        .. "middle of them. Higher: fewer marks. 0 shows every spawn point."

    panel:Add(W.Button(panel, "Debug to chat", 120, function()
        ns.Report("debug marks", function(out) ns.Marks.Debug(out) end)
    end), L, -310)

    panel.OnSync = function()
        local D = ns.QuestData
        if not D.Connected() then
            status:SetText("|cffff5555" .. D.Why() .. ".|r Install QuestieDB (its WoW Forever build) for the marks.")
        elseif not D.Ready() then
            status:SetText("|cffffd100Reading QuestieDB...|r")
        else
            status:SetText("|cff55ff55QuestieDB found.|r")
        end
    end
end

ns.RegisterTab({ key = "marks", title = "Map marks", order = 2, Build = Build,
    OnShow = function(panel) if panel.OnSync then panel.OnSync() end end })
