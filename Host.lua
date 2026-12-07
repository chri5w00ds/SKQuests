--[[-------------------------------------------------------------------------
  SKQuests - host

  The few shared services the modules use, the same names SKTools gives its
  own modules (ns.InitDB, ns.Print, ns.FeatureOn, ns.RegisterTab ...). The
  modules only ever talk to these, so they can later move into SKTools as a
  tab of its own: SKTools would supply these, and this file would go.

  Settings are kept the way SKTools keeps them (SKQuestsDB.range.quests for
  the tracker), so they would carry across too.
---------------------------------------------------------------------------]]

local ADDON, ns = ...

ns.MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\Media\\"
ns.version = (C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(ADDON, "Version"))
    or (GetAddOnMetadata and GetAddOnMetadata(ADDON, "Version")) or "?"
ns.tabs = {}

local PREFIX = "|cffffd100SKQuests|r"

function ns.Print(msg)
    DEFAULT_CHAT_FRAME:AddMessage(PREFIX .. ": " .. tostring(msg))
end

local function DeepCopy(src)
    if type(src) ~= "table" then return src end
    local t = {}
    for k, v in pairs(src) do t[k] = DeepCopy(v) end
    return t
end
ns.DeepCopy = DeepCopy

-- the saved settings: SKQuestsDB (account) and SKQuestsCharDB (this character)
function ns.InitDB()
    SKQuestsDB = type(SKQuestsDB) == "table" and SKQuestsDB or {}
    SKQuestsCharDB = type(SKQuestsCharDB) == "table" and SKQuestsCharDB or {}
    local root = SKQuestsDB
    root.range = type(root.range) == "table" and root.range or {}
    root.window = type(root.window) == "table" and root.window or {}
    ns.root = root
    return root, SKQuestsCharDB
end

-- SKTools has a Berry Mode with its own on / off for each feature; standing alone there is none
function ns.BerryMode() return false end

function ns.FeatureOn(t)
    if type(t) ~= "table" then return false end
    if ns.BerryMode() then return t.berryEnabled == true end
    return t.enabled ~= false
end
function ns.SetFeatureOn(t, v)
    if type(t) ~= "table" then return end
    if ns.BerryMode() then t.berryEnabled = v and true or false else t.enabled = v and true or false end
end

-- tab = { key, title, order, Build = function(panel) end, OnShow = fn, OnHide = fn }
function ns.RegisterTab(tab)
    ns.tabs[#ns.tabs + 1] = tab
    table.sort(ns.tabs, function(a, b) return (a.order or 99) < (b.order or 99) end)
end

-- replaced by Settings.lua
function ns.OpenSettings() end
function ns.ToggleSettings() end
function ns.RefreshSettings() end

-- what SKTools' own blocked-action log notes; nothing to note standing alone
function ns.Touch() end
function ns.Profile() end

-- a debug report: printed to the chat
function ns.Report(title, fn)
    ns.Print("/skq " .. title .. ":")
    local ok, err = pcall(fn, function(...)
        local parts = { ... }
        for i = 1, select("#", ...) do parts[i] = tostring(parts[i]) end
        print("  " .. table.concat(parts, " "))
    end)
    if not ok then print("  error: " .. tostring(err)) end
end

----------------------------------------------------------------------
-- /skq
----------------------------------------------------------------------

SLASH_SKQUESTS1 = "/skq"
SLASH_SKQUESTS2 = "/skquests"
SlashCmdList.SKQUESTS = function(msg)
    msg = (msg or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    local word, rest = msg:match("^(%S*)%s*(.-)$")
    if word == "" or word == "settings" then
        ns.ToggleSettings()
    elseif word == "journal" or word == "j" then
        if ns.Journal then ns.Journal.Toggle() end
    elseif word == "debug" then
        local what = rest ~= "" and rest or "tracker"
        if what == "tracker" and ns.QuestTracker and ns.QuestTracker.Debug then
            ns.Report("debug tracker", ns.QuestTracker.Debug)
        elseif what == "marks" and ns.Marks and ns.Marks.Debug then
            ns.Report("debug marks", ns.Marks.Debug)
        elseif what == "journal" and ns.Journal and ns.Journal.Debug then
            ns.Report("debug journal", ns.Journal.Debug)
        else
            ns.Print("debug what? /skq debug tracker, /skq debug marks, /skq debug journal")
        end
    elseif word == "reset" then
        if ns.QuestTracker and ns.QuestTracker.ResetPosition then ns.QuestTracker.ResetPosition() end
        ns.Print("tracker back in its place.")
    else
        ns.Print("commands: /skq (settings), /skq journal, /skq reset (tracker position), /skq debug tracker, /skq debug marks, /skq debug journal")
    end
end

local boot = CreateFrame("Frame")
boot:RegisterEvent("ADDON_LOADED")
boot:SetScript("OnEvent", function(self, _, name)
    if name ~= ADDON then return end
    ns.InitDB()
    self:UnregisterEvent("ADDON_LOADED")
end)
