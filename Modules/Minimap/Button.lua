--[[-------------------------------------------------------------------------
  SKQuests - minimap button: the bee on an open book

  Left-click opens (or closes) the settings; right-click unlocks the tracker
  to drag it (right-click again to lock it). It sits at one spot on the
  minimap's edge and is not dragged: it is meant to be gathered into
  SKTools' button box (a plain named button on the minimap, as the box looks
  for).
---------------------------------------------------------------------------]]

local ADDON, ns = ...

local DEFAULTS = { show = true, angle = 205 }
local db
local btn

local function Place()
    if not btn then return end
    local a = math.rad(db.angle or DEFAULTS.angle)
    local r = (Minimap:GetWidth() or 140) / 2 + 5
    btn:ClearAllPoints()
    btn:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * r, math.sin(a) * r)
end

local function Tip(self)
    if not _G.GameTooltip then return end
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText("SKQuests", 1, 0.82, 0)
    local t = ns.QuestTracker and ns.QuestTracker.Settings and ns.QuestTracker.Settings()
    GameTooltip:AddLine("|cffffffffLeft-click|r  settings", 1, 0.82, 0)
    GameTooltip:AddLine("|cffffffffRight-click|r  " .. ((t and t.unlocked) and "lock the tracker" or "unlock the tracker to move it"), 1, 0.82, 0)
    GameTooltip:Show()
end

local function Build()
    if btn then return end
    btn = CreateFrame("Button", "SKQuestsMinimapButton", Minimap)
    btn:SetSize(31, 31)
    btn:SetFrameStrata("MEDIUM")
    btn:SetFrameLevel(8)
    btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    -- the round minimap-button look: a dark disc, the icon, the gold tracking ring over it
    btn.back = btn:CreateTexture(nil, "BACKGROUND")
    btn.back:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    btn.back:SetSize(24, 24); btn.back:SetPoint("CENTER", 0, 1)
    btn.back:SetVertexColor(0, 0, 0, 0.8)
    btn.icon = btn:CreateTexture(nil, "ARTWORK")
    btn.icon:SetTexture(ns.MEDIA .. "MinimapIcon")
    btn.icon:SetSize(22, 22); btn.icon:SetPoint("CENTER", 0, 1)
    btn.ring = btn:CreateTexture(nil, "OVERLAY")
    btn.ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    btn.ring:SetSize(53, 53); btn.ring:SetPoint("TOPLEFT")
    btn:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    btn:SetScript("OnClick", function(self, mouse)
        if mouse == "RightButton" then
            -- the tracker unlocked: drag it where you like; right-click again to lock it
            local T = ns.QuestTracker
            local t = T and T.Settings and T.Settings()
            if not t then return end
            t.unlocked = not t.unlocked
            T.Refresh()
            ns.Print(t.unlocked and "tracker unlocked: drag it where you like, right-click the button again to lock it."
                or "tracker locked.")
            if ns.RefreshSettings then ns.RefreshSettings() end
            if GameTooltip:IsOwned(self) then Tip(self) end
        else
            ns.ToggleSettings()
        end
    end)
    btn:SetScript("OnEnter", Tip)
    btn:SetScript("OnLeave", function() if _G.GameTooltip then GameTooltip:Hide() end end)
end

local function Refresh()
    if not db then return end
    if db.show == false then
        if btn then btn:Hide() end
        return
    end
    Build()
    Place()
    btn:Show()
end

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent", function()
    local root = ns.InitDB()
    root.minimap = type(root.minimap) == "table" and root.minimap or {}
    for k, v in pairs(DEFAULTS) do if root.minimap[k] == nil then root.minimap[k] = v end end
    db = root.minimap
    Refresh()
end)

ns.MinimapButton = {
    Settings = function() return db end,
    Refresh = function() Refresh() end,
    Button = function() return btn end,
}
