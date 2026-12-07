-- SKQuests settings tab: Tracker.

local ADDON, ns = ...

local W = ns.W

local function T() return ns.QuestTracker.Settings() or {} end
local function R() ns.QuestTracker.Refresh() end

local function Build(panel)
    local L, R2, CW = 24, 400, 330

    ------------------------------------------------------------------
    local on = panel:Add(W.Check(panel, "",
        function() return ns.FeatureOn(T()) end,
        function(v) ns.SetFeatureOn(T(), v); R() end, 22), L, -5)
    on.tooltip = "Our own quest tracker, which stands in for the game's while this is on (the game's comes "
        .. "back when it is off)."
    W.Header(panel, "Quest tracker", L + 24, -8, 680 - 24)
    W.Note(panel, "Out in the world: your tracked quests under their regions, A to Z (click a region to fold it). "
        .. "In a dungeon: only that dungeon's quests. The swords icon by the title switches to your PvP quests.",
        L, -32, 700)

    local dungeon = panel:Add(W.Check(panel, "In a dungeon, show its quests even when not tracked",
        function() return T().dungeonAll ~= false end,
        function(v) T().dungeonAll = v and true or false; R() end, CW), L, -76)
    dungeon.tooltip = "Inside a dungeon or raid, every quest of that place in your log shows, tracked or not."
    local spoken = panel:Add(W.Check(panel, "Spoken's Play buttons on the quests",
        function() return T().spoken ~= false end,
        function(v) T().spoken = v and true or false; R() end, CW), L, -100)
    spoken.tooltip = "When Spoken is installed: its Play button at the top right of each quest it has a voice for, "
        .. "as on the game's tracker. Spoken's own setting for its tracker buttons is followed too."
    local mm = panel:Add(W.Check(panel, "Minimap button",
        function() local m = ns.MinimapButton and ns.MinimapButton.Settings(); return not m or m.show ~= false end,
        function(v) local m = ns.MinimapButton and ns.MinimapButton.Settings(); if m then m.show = v and true or false; ns.MinimapButton.Refresh() end end, CW), 400, -76)
    mm.tooltip = "The bee on a book, on the minimap's edge (for SKTools' button box to gather): left-click opens these "
        .. "settings, right-click unlocks the tracker to move it (right-click again to lock it). /skq opens the settings too."
    local items = panel:Add(W.Check(panel, "Quest item buttons",
        function() return T().items ~= false end,
        function(v) T().items = v and true or false; R() end, CW), L, -124)
    items.tooltip = "A quest's usable item as a button at the top right of the quest, as on the game's tracker: click "
        .. "it to use the item. In a fight the buttons stay where they are and keep working; they move to follow the "
        .. "list again once the fight is over (the game allows no more)."

    ------------------------------------------------------------------
    W.Header(panel, "Size", L, -160, 680)
    panel:Add(W.Slider(panel, "Width", 180, 420, 5,
        function() return T().width or 260 end,
        function(v) T().width = v; R() end, W.px, CW), L, -186)
    panel:Add(W.Slider(panel, "Tallest before it scrolls", 150, 900, 10,
        function() return T().maxHeight or 520 end,
        function(v) T().maxHeight = v; R() end, W.px, CW), R2, -186)
    panel:Add(W.Slider(panel, "Text size", 10, 18, 1,
        function() return T().fontSize or 13 end,
        function(v) T().fontSize = v; R() end, W.px, CW), L, -240)

    -- the quest cards' background: the game's colour wheel, with its opacity slider
    local function Card() local c = T().cardColor; if type(c) ~= "table" then c = { 0, 0, 0, 0.2 }; T().cardColor = c end; return c end
    local sw = panel:Add(W.Swatch(panel, "Quest card background",
        function() local c = Card(); return c[1], c[2], c[3], c[4] end,
        function(r, g, b, a) T().cardColor = { r, g, b, a or Card()[4] }; R() end, 28, 18, true), R2, -246)
    sw.tooltip = "The colour behind each quest. Click: the game's colour picker opens, the wheel for the colour and "
        .. "its opacity slider for how see-through."
    panel:Add(W.Button(panel, "Default", 70, function()
        T().cardColor = { 0, 0, 0, 0.2 }; R(); sw:Sync()
    end), R2 + 260, -244)

    ------------------------------------------------------------------ position
    local rule = panel:CreateTexture(nil, "ARTWORK")
    rule:SetColorTexture(0.82, 0.68, 0.30, 0.35)
    rule:SetSize(700, 1)
    rule:SetPoint("TOPLEFT", panel, "TOPLEFT", L, -292)
    local unlock = panel:Add(W.Check(panel, "Unlock the tracker (drag to move)",
        function() return T().unlocked == true end,
        function(v) T().unlocked = v and true or false; R() end, 360), L, -306)
    unlock.tooltip = "Shows a frame over the tracker: drag it to move the tracker. It grows down from its top right "
        .. "corner, as the game's does. Untick when you are done."
    panel:Add(W.Button(panel, "Reset position", 130, function()
        ns.QuestTracker.ResetPosition()
        ns.Print("quest tracker position reset.")
    end), L + 440, -302)
    panel:Add(W.Button(panel, "Debug to chat", 120, function()
        ns.Report("debug tracker", function(out) ns.QuestTracker.Debug(out) end)
    end), L + 580, -302)
end

ns.RegisterTab({ key = "tracker", title = "Tracker", order = 1, Build = Build })
