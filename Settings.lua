-- SKQuests settings window (/skq). The same window as SKTools', without Berry Mode or profiles.
-- One window, one tab per feature. The tabs themselves are registered by the
-- modules with ns.RegisterTab and built the first time they are opened.

local ADDON, ns = ...

local W = ns.W
local GOLD, EDGE = W.GOLD, W.EDGE

local WIDTH, HEIGHT = 780, 592
local TAB_TOP = -40          -- the first tab row
local TAB_ROW = 26           -- the second row sits this much lower
local PANEL_TOP = -102       -- where a tab's content starts (two rows of tabs; one row: a row higher)
local ONE_ROW = 6            -- up to this many tabs sit side by side in one row
local TAB_W = 150            -- a tab's width in a single row
local FOOTER = 44

local frame, box
local LayoutTabs
local tabButtons = {}
local panels = {}            -- key -> panel frame
local current

local function Window() return ns.InitDB().window end

-- every tab shows (Berry Mode switches features off in their tabs, it does not hide the tabs)
local function TabShown(tab) return true end

local function TabByKey(key)
    for _, tab in ipairs(ns.tabs) do
        if tab.key == key and TabShown(tab) then return tab end
    end
end

local function FirstTab()
    for _, tab in ipairs(ns.tabs) do if TabShown(tab) then return tab end end
end

local function Select(key)
    local tab = TabByKey(key) or FirstTab()
    if not tab then return end
    current = tab.key
    Window().tab = tab.key

    for k, p in pairs(panels) do
        if k ~= tab.key then p:Hide() end
    end

    local panel = panels[tab.key]
    if not panel then
        panel = CreateFrame("Frame", nil, frame)
        panel:SetFrameLevel(frame:GetFrameLevel() + 2)       -- above the content box
        panel:Hide()
        W.Panel(panel)
        panels[tab.key] = panel
        LayoutTabs()                                          -- placed under the tabs
        local ok, err = pcall(tab.Build, panel)
        if not ok then
            ns.Print("|cffff5555error building the " .. tab.title .. " tab:|r " .. tostring(err))
        end
        panel:SetScript("OnShow", function(self)
            self:SyncAll()
            if tab.OnShow then tab.OnShow(self) end
        end)
        panel:SetScript("OnHide", function(self)
            if tab.OnHide then tab.OnHide(self) end
        end)
    end
    panel:Show()

    -- the open tab is the raised one, with a gold bar under it as well as white text
    for _, b in ipairs(tabButtons) do
        b:SetActive(b.key == tab.key)
    end
end

-- the tabs: two rows (the first takes the odd one out), each row's tabs the same width, filling
-- the window between equal margins - room on both sides of every title.
-- Only the tabs in use are laid out (Berry Mode leaves some out).
LayoutTabs = function()
    local MARGIN, LEFT, RIGHT, GAP = 10, 14, WIDTH - 14, 8
    local shown = {}
    for _, b in ipairs(tabButtons) do
        if TabShown(b.tab) then shown[#shown + 1] = b; b:Show() else b:Hide() end
    end
    local n = #shown
    local oneRow = n <= ONE_ROW
    -- the box and the open tab's controls start under the last row of tabs
    local top = oneRow and (PANEL_TOP + TAB_ROW) or PANEL_TOP
    if box then
        box:ClearAllPoints()
        box:SetPoint("TOPLEFT", 14, (oneRow and TAB_TOP or (TAB_TOP - TAB_ROW)) - 24)
        box:SetPoint("BOTTOMRIGHT", -14, FOOTER - 2)
    end
    for _, p in pairs(panels) do
        p:ClearAllPoints()
        p:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, top)
        p:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, FOOTER)
    end
    if oneRow then
        -- side by side, left to right, each the same width
        for i, b in ipairs(shown) do
            b:SetWidth(TAB_W)
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", frame, "TOPLEFT", LEFT + MARGIN + (i - 1) * (TAB_W + GAP), TAB_TOP)
        end
        return
    end
    local first = math.ceil(n / 2)
    local room = (RIGHT - MARGIN) - (LEFT + MARGIN)
    local function Row(from, to, y)
        local k = to - from + 1
        if k < 1 then return end
        local w = (room - (k - 1) * GAP) / k
        for i = from, to do
            local b = shown[i]
            b:SetWidth(w)
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", frame, "TOPLEFT", LEFT + MARGIN + (i - from) * (w + GAP), y)
        end
    end
    Row(1, first, TAB_TOP)
    Row(first + 1, n, TAB_TOP - TAB_ROW)
end

-- Berry Mode switched: the open tab shows the switches of the mode now in use
function ns.RefreshTabs()
    if not frame then return end
    LayoutTabs()
    if current and not TabByKey(current) then Select(nil) end
    for k, p in pairs(panels) do if p:IsShown() then p:SyncAll() end end
end

local function Build()
    if frame then return end
    frame = CreateFrame("Frame", "SKQuestsSettings", UIParent)
    frame:SetSize(WIDTH, HEIGHT)
    frame:SetFrameStrata("DIALOG")
    frame:SetToplevel(true)
    frame:EnableMouse(true)
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local p, _, rp, x, y = self:GetPoint()
        Window().point = { p, rp, x, y }
    end)
    W.Skin(frame, "dialog")
    tinsert(UISpecialFrames, "SKQuestsSettings")     -- Esc closes it

    local p = Window().point
    if p then frame:SetPoint(p[1], UIParent, p[2], p[3], p[4]) else frame:SetPoint("CENTER") end

    W.TitlePlate(frame, "SKQuests")

    -- the bee sits on the top-left corner, like a portrait on the old windows
    local art = CreateFrame("Frame", nil, frame)
    art:SetAllPoints()
    art:SetFrameLevel(frame:GetFrameLevel() + 20)
    local logo = W.Logo(art, 64)
    logo:SetPoint("TOPLEFT", frame, "TOPLEFT", -22, 26)
    local sub = frame:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    sub:SetPoint("TOPLEFT", 50, -18)
    sub:SetText("v" .. tostring(ns.version))

    local close = W.CloseButton(frame, function() frame:Hide() end)
    close:SetPoint("TOPRIGHT", -5, -5)

    -- the tabs stand on a bronze-edged box that holds the open tab's controls
    box = CreateFrame("Frame", nil, frame)
    box:SetFrameLevel(frame:GetFrameLevel() + 1)
    W.Skin(box, "inset")

    -- the tabs: side by side in one row, or two rows once there are many (laid out by LayoutTabs)
    for i, tab in ipairs(ns.tabs) do
        local b = W.Tab(frame, tab.title, function(self) Select(self.key) end)
        b.key = tab.key
        b.tab = tab
        b:SetFrameLevel(frame:GetFrameLevel() + 3)
        tabButtons[i] = b
    end
    LayoutTabs()

    local note = frame:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    note:SetPoint("BOTTOMRIGHT", -24, 21)
    note:SetText("Scroll on a slider or use - / + for single steps.")

    frame:SetScript("OnShow", function() LayoutTabs() end)
    frame:Hide()
end

function ns.OpenSettings(key)
    Build()
    -- old names still work: "prd" (the resource display) is a page of the Cooldowns tab now
    local page
    if key == "prd" then page = "prd" end
    if key and not TabByKey(key) and ns.TAB_ALIASES and ns.TAB_ALIASES[key] then key = ns.TAB_ALIASES[key] end
    Select(key or current or Window().tab)
    if page and panels[current] and panels[current].ShowPage then panels[current].ShowPage(page) end
    frame:Show()
    frame:Raise()
end

function ns.ToggleSettings(key)
    Build()
    if frame:IsShown() and (not key or key == current) then
        frame:Hide()
    else
        ns.OpenSettings(key)
    end
end

-- keep an open window in step after a chat command changed something
function ns.RefreshSettings()
    if not frame or not frame:IsShown() then return end
    local panel = current and panels[current]
    if panel then panel:SyncAll() end
end

function ns.SettingsShown(key)
    return frame and frame:IsShown() and (not key or key == current) or false
end

-- small entry in Esc > Options > AddOns that opens the window
local loader = CreateFrame("Frame")
loader:RegisterEvent("PLAYER_LOGIN")
loader:SetScript("OnEvent", function()
    if not (Settings and Settings.RegisterCanvasLayoutCategory) then return end
    pcall(function()
        local stub = CreateFrame("Frame")
        local text = stub:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        text:SetPoint("TOPLEFT", 16, -16)
        text:SetText("SKQuests settings live in their own window, so you can watch the game while you tweak.")
        local open = W.Button(stub, "Open SKQuests settings", 190, function()
            if SettingsPanel then HideUIPanel(SettingsPanel) end
            ns.OpenSettings()
        end)
        open:SetPoint("TOPLEFT", 16, -44)
        local cat = Settings.RegisterCanvasLayoutCategory(stub, "SKQuests")
        Settings.RegisterAddOnCategory(cat)
    end)
end)
