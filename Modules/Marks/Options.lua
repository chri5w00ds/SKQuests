-- SKQuests settings tab: Map marks (the tracked chain's next stops).

local ADDON, ns = ...

local W = ns.W

local function M() return ns.Marks.Settings() or {} end
local function R() ns.Marks.Refresh() end

local function Build(panel)
    local L, R2, CW = 24, 400, 330

    W.Header(panel, "Map marks", L, -8, 680)
    W.Note(panel, "Only the quest chain you track (the Track button on a chain in the journal): its next stops "
        .. "(as many as you choose below) on the world map and the minimap, each with its step number, the next one pulsing. Everything else is "
        .. "left to the game's own quest markers.", L, -32, 700)
    local status = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    status:SetPoint("TOPLEFT", panel, "TOPLEFT", L, -66)
    status:SetWidth(700); status:SetJustifyH("LEFT")

    -- what each bee means
    local function Key(icon, text, y)
        local t = panel:CreateTexture(nil, "ARTWORK")
        t:SetTexture(ns.MEDIA .. icon); t:SetSize(22, 22)
        t:SetPoint("TOPLEFT", panel, "TOPLEFT", L, y + 3)
        local f = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        f:SetPoint("LEFT", t, "RIGHT", 8, 0)
        f:SetText(text)
    end
    Key("MarkObjective", "The chain's first giver", -92)
    Key("MarkGiver", "A later step to pick up, or a step's targets", -118)
    Key("MarkHandIn", "Where to hand a step in", -144)

    local all = panel:Add(W.Check(panel, "Show the marks",
        function() return M().shown ~= false end,
        function(v) M().shown = v and true or false; R() end, CW), R2, -92)
    all.tooltip = "The tracked chain's marks on or off. Shift-left-click the minimap button does the same."
    local mini = panel:Add(W.Check(panel, "On the minimap too",
        function() return M().minimap ~= false end,
        function(v) M().minimap = v and true or false; R() end, CW), R2, -118)
    mini.tooltip = "The same marks on the minimap, for the zone you are in."

    W.Header(panel, "Look", L, -184, 680)
    panel:Add(W.Slider(panel, "Size on the world map", 12, 40, 1,
        function() return M().size or 24 end,
        function(v) M().size = v; R() end, W.px, CW), L, -210)
    panel:Add(W.Slider(panel, "Size on the minimap", 10, 30, 1,
        function() return M().miniSize or 15 end,
        function(v) M().miniSize = v; R() end, W.px, CW), R2, -210)
    panel:Add(W.Slider(panel, "Smoke darkness", 0, 1, 0.05,
        function() return M().smoke or 0.6 end,
        function(v) M().smoke = v; R() end, W.percent, CW), L, -264).tooltip =
        "The soft dark patch behind each mark, so it reads on any map. 0% leaves none."
    panel:Add(W.Slider(panel, "Stops shown ahead", 1, 10, 1,
        function() return M().ahead or 5 end,
        function(v) M().ahead = v; R() end, nil, CW), R2, -264).tooltip =
        "How many of the tracked chain's next stops are marked. 1 shows only where to go now; "
        .. "a stop is a pick-up, a step's targets or a hand-in."

    panel:Add(W.Button(panel, "Debug to chat", 120, function()
        ns.Report("debug marks", function(out) ns.Marks.Debug(out) end)
    end), L, -318)

    panel.OnSync = function()
        local D = ns.QuestData
        if not D.Connected() then
            status:SetText("|cffff5555" .. D.Why() .. ".|r Install QuestieDB (its WoW Forever build) for the marks.")
        elseif not D.Ready() then
            status:SetText("|cffffd100Reading QuestieDB...|r")
        else
            local c = ns.Journal and ns.Journal.Tracked and ns.Journal.Tracked()
            status:SetText(c and ("|cff55ff55Tracking:|r " .. c.name)
                or "|cffffd100No chain tracked.|r Open the journal, pick a chain and press Track.")
        end
    end
end

ns.RegisterTab({ key = "marks", title = "Map marks", order = 2, Build = Build,
    OnShow = function(panel) if panel.OnSync then panel.OnSync() end end })
