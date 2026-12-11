--[[-------------------------------------------------------------------------
  SKQuests - the journal window: the world, then a zone, then a chain

  Kalimdor and the Eastern Kingdoms side by side, drawn from the game's own
  world map. Scroll to zoom, drag to move. The zones themselves are what
  you click (lit gold under the mouse); a zone with every quest for you
  done is lit green. The names show, all together, once you have zoomed in
  half as far as every zone would need to hold its name inside its edges. Dungeons and raids are round badges where their doors are (a
  key for a dungeon, a skull for a raid).

  Pick a zone (or a continent) and a pane slides in from the far edge over
  the other continent: the zone's quest chains as rounded buttons, its
  single quests, and its finished chains. Pick a chain for its flowchart:
  every step a box marked by shape, in order from the top, with paths side
  by side where the chain branches. Pick a step for its story, who gives
  it and "Show on map" along the bottom of the pane.

  Along the top: search (quests, zones, dungeons), Class, Professions, and
  Here (the zone you are in), each sliding a pane down over the whole map.
  The journal opens on the zone you are in.
---------------------------------------------------------------------------]]

local ADDON, ns = ...

local W = ns.W
local D = ns.QuestData
local J = ns.Journal
local GOLD, EDGE = W.GOLD, W.EDGE

local JW = {}
ns.JournalWindow = JW

local WIDTH, HEIGHT = 1100, 660
local TOP = 70                -- the title and the top bar
local PAD = 14
local AREA_W = WIDTH - PAD * 2
local AREA_H = HEIGHT - TOP - PAD
local HALF = AREA_W / 2
local STORY_H = 150           -- the story strip's height at first; drag its top edge to change it
local STORY_MIN = 90
local function StoryH() return (J.Window() and J.Window().storyH) or STORY_H end
local KALIMDOR, EASTERN = 1414, 1415

-- the colours: parchment tags, green when done, dark panes with bronze edges
local PARCH = { 0.86, 0.78, 0.60 }
local PARCH_TEXT = { 0.24, 0.14, 0.05 }
local DONE = { 0.24, 0.55, 0.24 }
-- the panes in the window's own navy, their buttons in the darker navy of its wells
local PANE = { W.NAVY[1], W.NAVY[2], W.NAVY[3], 1 }
local BTN = { W.NAVY_DEEP[1], W.NAVY_DEEP[2], W.NAVY_DEEP[3], 1 }
local BRONZE = { 0.45, 0.37, 0.20 }
local GREEN = { 0.25, 0.75, 0.25 }
local PASTEL = { 0.25, 0.62, 0.30, 1 }      -- SKTools' pastel health green: a done step's box
local GREY = { 0.35, 0.35, 0.35 }

local function Plain(v) if v == nil or (issecretvalue and issecretvalue(v)) then return nil end return v end
local function Ask(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a, b, c, d = pcall(fn, ...)
    if ok then return Plain(a), Plain(b), Plain(c), Plain(d) end
end

-- where the dungeons' and raids' doors are: QuestieDB zone -> { continent, the zone map it is in, x, y, raid }
local DOORS = {
    [2437] = { KALIMDOR, 1454, 0.52, 0.49 },          -- Ragefire Chasm (Orgrimmar)
    [718]  = { KALIMDOR, 1413, 0.46, 0.36 },          -- Wailing Caverns
    [719]  = { KALIMDOR, 1440, 0.14, 0.14 },          -- Blackfathom Deeps
    [491]  = { KALIMDOR, 1413, 0.42, 0.90 },          -- Razorfen Kraul
    [722]  = { KALIMDOR, 1413, 0.49, 0.94 },          -- Razorfen Downs
    [1176] = { KALIMDOR, 1446, 0.39, 0.20 },          -- Zul'Farrak
    [978]  = { KALIMDOR, 1446, 0.39, 0.20 },
    [2100] = { KALIMDOR, 1443, 0.29, 0.62 },          -- Maraudon
    [2557] = { KALIMDOR, 1444, 0.59, 0.44 },          -- Dire Maul
    [2159] = { KALIMDOR, 1445, 0.52, 0.76, true },    -- Onyxia's Lair
    [3429] = { KALIMDOR, 1451, 0.27, 0.92, true },    -- Ruins of Ahn'Qiraj
    [3428] = { KALIMDOR, 1451, 0.31, 0.96, true },    -- Temple of Ahn'Qiraj
    [1581] = { EASTERN, 1436, 0.42, 0.72 },           -- The Deadmines
    [717]  = { EASTERN, 1453, 0.40, 0.55 },           -- The Stockade (Stormwind)
    [209]  = { EASTERN, 1421, 0.44, 0.67 },           -- Shadowfang Keep
    [133]  = { EASTERN, 1426, 0.24, 0.39 },           -- Gnomeregan
    [721]  = { EASTERN, 1426, 0.24, 0.39 },
    [796]  = { EASTERN, 1420, 0.83, 0.33 },           -- Scarlet Monastery
    [1337] = { EASTERN, 1418, 0.42, 0.12 },           -- Uldaman
    [1477] = { EASTERN, 1435, 0.70, 0.54 },           -- The Temple of Atal'Hakkar
    [1417] = { EASTERN, 1435, 0.70, 0.54 },
    [1584] = { EASTERN, 1428, 0.26, 0.35 },           -- Blackrock Depths
    [1583] = { EASTERN, 1428, 0.32, 0.35 },           -- Blackrock Spire
    [2717] = { EASTERN, 1428, 0.26, 0.42, true },     -- Molten Core
    [2677] = { EASTERN, 1428, 0.32, 0.42, true },     -- Blackwing Lair
    [2057] = { EASTERN, 1422, 0.69, 0.73 },           -- Scholomance
    [2017] = { EASTERN, 1423, 0.31, 0.15 },           -- Stratholme
    [1977] = { EASTERN, 1434, 0.53, 0.17, true },     -- Zul'Gurub
    [3456] = { EASTERN, 1423, 0.39, 0.26, true },     -- Naxxramas
}
JW.DOORS = DOORS

local frame, area, pane
local halves = {}             -- [KALIMDOR] / [EASTERN] = { frame, canvas, pins, box, ... }
local zoneSide = {}           -- QuestieDB zone -> continent map, for zones on the map
local view                    -- what the pane shows (see Show)

----------------------------------------------------------------------
-- Small pieces: a rounded box, a dark button with a rounded edge
----------------------------------------------------------------------

local ROUND = {
    bgFile = "Interface\\Buttons\\WHITE8X8",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = false, edgeSize = 12,
    insets = { left = 3, right = 3, top = 3, bottom = 3 },
}
local function CanBackdrop(f)
    if f.SetBackdrop then return true end
    if BackdropTemplateMixin and Mixin then
        Mixin(f, BackdropTemplateMixin)
        if f.OnBackdropSizeChanged then f:HookScript("OnSizeChanged", f.OnBackdropSizeChanged) end
    end
    return f.SetBackdrop ~= nil
end
-- a rounded box in a fill and an edge colour (flat with a 1 px edge where the client has no backdrops)
local function Round(f, fill, edge)
    if not f.roundDone then
        f.roundDone = true
        if not (CanBackdrop(f) and pcall(f.SetBackdrop, f, ROUND)) then
            f.flatFill = W.Fill(f, 0, 0, 0, 1)
            f.flatEdge = W.Border(f, 1, 1, 1, 1)
        end
    end
    function f:Paint(fl, ed)
        if self.flatFill then
            self.flatFill:SetColorTexture(fl[1], fl[2], fl[3], fl[4] or 1)
            for _, t in ipairs(type(self.flatEdge) == "table" and self.flatEdge or {}) do
                if t.SetColorTexture then t:SetColorTexture(ed[1], ed[2], ed[3], ed[4] or 1) end
            end
        elseif self.SetBackdropColor then
            self:SetBackdropColor(fl[1], fl[2], fl[3], fl[4] or 1)
            self:SetBackdropBorderColor(ed[1], ed[2], ed[3], ed[4] or 1)
        end
    end
    f:Paint(fill, edge)
    return f
end

-- mouse wheel scrolling of a content frame inside a clipped holder
-- (the content may be scaled - the flowchart's zoom - so its size and the offsets are in its own
-- units; a content wider than the holder (a wide flowchart) also moves sideways)
local function Scroller(holder, content)
    holder.off, holder.offX = 0, 0
    holder:EnableMouseWheel(true)
    function holder:SetOffset(v, vx)
        local sc = content:GetScale() or 1
        local vw = self:GetWidth() or 0
        local cw = content.fixedW or (vw / sc)
        local most = math.max(0, (content:GetHeight() or 0) * sc - (self:GetHeight() or 0))
        local mostX = math.max(0, cw * sc - vw)
        self.off = math.max(0, math.min(most, v))
        self.offX = math.max(0, math.min(mostX, vx or self.offX or 0))
        content:ClearAllPoints()
        content:SetPoint("TOPLEFT", self, "TOPLEFT", -self.offX / sc, self.off / sc)
        content:SetWidth(cw)
    end
    holder:SetScript("OnMouseWheel", function(self, delta)
        if IsShiftKeyDown() and self.OnZoom then self.OnZoom(delta) return end
        self:SetOffset(self.off - delta * 40)
    end)
    -- drag on empty space: move the content (both ways)
    holder:EnableMouse(true)
    holder:SetScript("OnMouseDown", function(self, button)
        if button ~= "LeftButton" then return end
        local x, y = GetCursorPosition()
        local s = self:GetEffectiveScale() or 1
        self.grab = { x / s, y / s, self.off, self.offX }
        self:SetScript("OnUpdate", function(h)
            local x2, y2 = GetCursorPosition()
            local g = h.grab
            h:SetOffset(g[3] + (y2 / s - g[2]), g[4] - (x2 / s - g[1]))
        end)
    end)
    holder:SetScript("OnMouseUp", function(self) self.grab = nil; self:SetScript("OnUpdate", nil) end)
    pcall(holder.SetClipsChildren, holder, true)
    holder:SetOffset(0, 0)
end

----------------------------------------------------------------------
-- The continents: the game's map art, zoomable; the zones themselves are what you click
----------------------------------------------------------------------

local MAX_ZOOM = 5

-- the zones of a continent: { { map, name, x, y (0..1 on the continent), rect } }
local function ContinentZones(cont)
    local out = {}
    local kids = C_Map and C_Map.GetMapChildrenInfo and Ask(C_Map.GetMapChildrenInfo, cont, 3, false)
    for _, k in ipairs(type(kids) == "table" and kids or {}) do
        local m = Plain(k.mapID)
        if m then
            local l, r, t, b
            if C_Map.GetMapRectOnMap then l, r, t, b = Ask(C_Map.GetMapRectOnMap, m, cont) end
            if l and r and t and b then
                out[#out + 1] = { map = m, name = Plain(k.name) or "?", x = (l + r) / 2, y = (t + b) / 2,
                    rect = { l, r, t, b } }
            end
        end
    end
    return out
end

-- a spot on a zone map, as a spot on the continent
local function OnContinent(zoneMap, cont, x, y)
    if not (C_Map and C_Map.GetMapRectOnMap) then return nil end
    local l, r, t, b = Ask(C_Map.GetMapRectOnMap, zoneMap, cont)
    if not (l and r and t and b) then return nil end
    return l + x * (r - l), t + y * (b - t)
end

-- which of the continent's zones is at a spot: the game's own answer, or else the smallest zone
-- whose bounds hold it
local function ZoneAt(h, nx, ny)
    if C_Map and C_Map.GetMapInfoAtPosition then
        local info = Ask(C_Map.GetMapInfoAtPosition, h.cont, nx, ny)
        local m = type(info) == "table" and Plain(info.mapID)
        if m and h.byMap[m] then return h.byMap[m] end
        if m then
            -- a city or sub-zone: the zone it belongs to
            local i2 = C_Map.GetMapInfo and Ask(C_Map.GetMapInfo, m)
            local par = type(i2) == "table" and Plain(i2.parentMapID)
            if par and h.byMap[par] then return h.byMap[par] end
        end
        if info ~= nil then return nil end
    end
    local best, area_
    for _, z in ipairs(h.zones) do
        local r = z.rect
        if nx >= r[1] and nx <= r[2] and ny >= r[3] and ny <= r[4] then
            local a = (r[2] - r[1]) * (r[4] - r[3])
            if not area_ or a < area_ then best, area_ = z, a end
        end
    end
    return best
end

-- the game's highlight picture of the zone at a spot, laid on a texture over the art
local function Pack(...) return { n = select("#", ...), ... } end
local function Highlight(h, tex, nx, ny)
    if not (C_Map and C_Map.GetMapHighlightInfoAtPosition) then return false end
    local r = Pack(pcall(C_Map.GetMapHighlightInfoAtPosition, h.cont, nx, ny))
    if not r[1] then return false end
    local fid, tpx, tpy, tx, ty, sx, sy
    if r.n >= 9 then fid, tpx, tpy, tx, ty, sx, sy = r[2], r[4], r[5], r[6], r[7], r[8], r[9]       -- with an atlas id
    else fid, tpx, tpy, tx, ty, sx, sy = r[2], r[3], r[4], r[5], r[6], r[7], r[8] end
    fid, tpx, tpy, tx, ty, sx, sy = Plain(fid), Plain(tpx), Plain(tpy), Plain(tx), Plain(ty), Plain(sx), Plain(sy)
    if not fid or fid == 0 or not (tpx and tpy and tx and ty and sx and sy) then return false end
    tex:SetTexture(fid)
    tex:SetTexCoord(0, tpx, 0, tpy)
    tex:ClearAllPoints()
    tex:SetPoint("TOPLEFT", h.canvas, "TOPLEFT", sx * h.cw, -sy * h.ch)
    tex:SetSize(tx * h.cw, ty * h.ch)
    return true
end

-- a spot inside the zone itself (its middle when that is in it, else the first of a few tries)
local function Inside(h, z)
    if z.inside ~= nil then return z.inside end
    local r = z.rect
    local tries = { { 0.5, 0.5 }, { 0.5, 0.35 }, { 0.5, 0.65 }, { 0.35, 0.5 }, { 0.65, 0.5 }, { 0.35, 0.35 },
        { 0.65, 0.65 }, { 0.35, 0.65 }, { 0.65, 0.35 } }
    z.inside = false
    for _, t in ipairs(tries) do
        local nx, ny = r[1] + (r[2] - r[1]) * t[1], r[3] + (r[4] - r[3]) * t[2]
        if ZoneAt(h, nx, ny) == z then z.inside = { nx, ny }; break end
    end
    return z.inside
end

-- the view: zoom and the canvas's top-left corner in the half
local function Clamp(h)
    local z = h.zoom
    local w, hh = h.cw * z, h.ch * z
    local minX, maxX = HALF - h.box[2] * w, -h.box[1] * w
    local minY, maxY = AREA_H - h.box[4] * hh, -h.box[3] * hh
    if minX > maxX then h.ox = (minX + maxX) / 2 else h.ox = math.max(minX, math.min(maxX, h.ox)) end
    if minY > maxY then h.oy = (minY + maxY) / 2 else h.oy = math.max(minY, math.min(maxY, h.oy)) end
end

-- the zoom at which every zone can hold its name (the smallest zone decides); the names show
-- together from there, never some without the others
local function NamesAt(h)
    local most = 0
    for _, zn in ipairs(h.zones) do
        if zn.fs and zn.rect then
            local r = zn.rect
            local w, hh = (r[2] - r[1]) * h.cw, (r[4] - r[3]) * h.ch
            if w > 0 and hh > 0 then
                -- (a font not loaded yet measures 0: then about 7 px a letter)
                local sw = zn.fs:GetStringWidth() or 0
                if sw <= 0 then sw = #(zn.name or "") * 7 end
                local need = math.max((sw + 8) / (w * 0.8), 14 / (hh * 0.5))
                most = math.max(most, need)
            end
        end
    end
    return most
end

-- the zoom the names show from: half the wheel steps of where every name would fit inside its zone
-- (a few run past their zone's edges there; zooming in, by 1.25 a step, halves the steps at the root)
local function ShowAt(h)
    h.namesAt = h.namesAt or NamesAt(h)
    return math.sqrt(math.max(1, h.namesAt))
end

local function Layout(h)
    Clamp(h)
    local z = h.zoom
    h.canvas:SetScale(z)
    h.canvas:ClearAllPoints()
    h.canvas:SetPoint("TOPLEFT", h.frame, "TOPLEFT", h.ox / z, -h.oy / z)
    local show = z >= ShowAt(h) - 1e-6
    -- each name at its zone, then nudged up or down until no two overlap
    local labels = {}
    for _, zn in ipairs(h.zones) do
        local fs = zn.fs
        if fs and not zn.listed then
            fs:SetShown(show)
            if show then
                local p = zn.inside or { zn.x, zn.y }
                local sw = fs:GetStringWidth() or 0
                if sw <= 0 then sw = #(zn.name or "") * 7 end
                labels[#labels + 1] = { fs = fs, x = h.ox + p[1] * h.cw * z, y = h.oy + p[2] * h.ch * z, w = sw + 4 }
            end
        end
    end
    local LH = 14
    for _ = 1, 12 do
        local moved = false
        table.sort(labels, function(a, b) return a.y < b.y end)
        for i = 1, #labels do
            local a = labels[i]
            for j = i + 1, #labels do
                local b = labels[j]
                if b.y - a.y >= LH then break end
                if math.abs(a.x - b.x) < (a.w + b.w) / 2 then
                    -- apart by a line: half each way
                    local push = (LH - (b.y - a.y)) / 2 + 0.5
                    a.y, b.y = a.y - push, b.y + push
                    moved = true
                end
            end
        end
        if not moved then break end
    end
    for _, l in ipairs(labels) do
        l.fs:ClearAllPoints()
        l.fs:SetPoint("CENTER", h.frame, "TOPLEFT", l.x, -l.y)
    end
    for _, p in ipairs(h.pins) do
        if p.nx then
            p:ClearAllPoints()
            p:SetPoint("CENTER", h.frame, "TOPLEFT", h.ox + p.nx * h.cw * z, -(h.oy + p.ny * h.ch * z))
        end
    end

end
JW.Layout = Layout

-- the cursor as a spot on the continent (0..1), and in the half
local function Cursor(h)
    local x, y = GetCursorPosition()
    local s = h.frame:GetEffectiveScale() or 1
    x, y = x / s - (h.frame:GetLeft() or 0), (h.frame:GetTop() or 0) - y / s
    return (x - h.ox) / (h.cw * h.zoom), (y - h.oy) / (h.ch * h.zoom), x, y
end

local function ZoneTip(h, zn)
    if not _G.GameTooltip then return end
    GameTooltip:SetOwner(h.frame, "ANCHOR_CURSOR")
    GameTooltip:SetText(zn.name, 1, 1, 1)
    if zn.zone and J.Index().built then
        local d, n = J.ZoneProgress(zn.zone)
        if n > 0 then GameTooltip:AddLine(("%d of %d quests done"):format(d, n), 1, 0.82, 0)
        else GameTooltip:AddLine("No quests for you here", 0.6, 0.6, 0.6) end
    end
    GameTooltip:AddLine("Scroll to zoom, drag to move", 0.6, 0.6, 0.6)
    GameTooltip:Show()
end

-- the zone under the mouse: lit up in gold, its name in the tooltip
local function Hover(h)
    local nx, ny = Cursor(h)
    local zn = (nx >= 0 and nx <= 1 and ny >= 0 and ny <= 1) and ZoneAt(h, nx, ny) or nil
    if zn and not zn.zone then zn = nil end
    if zn == h.hover then return end
    h.hover = zn
    if zn and Highlight(h, h.glow, nx, ny) then h.glow:Show() else h.glow:Hide() end
    if zn then ZoneTip(h, zn) elseif _G.GameTooltip and GameTooltip:IsOwned(h.frame) then GameTooltip:Hide() end
end

-- a zone with every quest done: lit green on the map, its name green
local function PaintZone(h, zn)
    local done, n = 0, 0
    if zn.zone and J.Index().built then done, n = J.ZoneProgress(zn.zone) end
    local complete = n > 0 and done == n
    zn.complete = complete
    if zn.fs then
        if complete then zn.fs:SetTextColor(GREEN[1], GREEN[2], GREEN[3])
        elseif n == 0 then zn.fs:SetTextColor(0.7, 0.66, 0.58)
        else zn.fs:SetTextColor(1, 0.9, 0.7) end
    end
    if complete then
        if not zn.fill then
            zn.fill = h.canvas:CreateTexture(nil, "ARTWORK")
            if zn.fill.SetBlendMode then zn.fill:SetBlendMode("ADD") end
            local p = Inside(h, zn)
            if not (p and Highlight(h, zn.fill, p[1], p[2])) then zn.fill:Hide(); zn.noFill = true end
        end
        if not zn.noFill then zn.fill:SetVertexColor(0.2, 0.9, 0.2, 0.45); zn.fill:Show() end
    elseif zn.fill then
        zn.fill:Hide()
    end
end

local function PaintDoor(p)
    local done, n = 0, 0
    if J.Index().built then done, n = J.ZoneProgress(p.zone) end
    local complete = n > 0 and done == n
    p.complete = complete
    p.ring:SetVertexColor(complete and DONE[1] or PARCH[1], complete and DONE[2] or PARCH[2], complete and DONE[3] or PARCH[3])
    p.tick:SetShown(complete)
end

local KEY = "Interface\\Icons\\INV_Misc_Key_03"
local SKULL = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_8"
local function NewDoorPin(parent, zone, cont, raid)
    local p = CreateFrame("Button", nil, parent)
    p:SetSize(22, 22)
    p.badge, p.raid = true, raid
    p.ring = p:CreateTexture(nil, "BACKGROUND")
    p.ring:SetTexture(ns.MEDIA .. "Circle"); p.ring:SetAllPoints()
    p.back = p:CreateTexture(nil, "BORDER")
    p.back:SetTexture(ns.MEDIA .. "Circle"); p.back:SetPoint("TOPLEFT", 2, -2); p.back:SetPoint("BOTTOMRIGHT", -2, 2)
    p.back:SetVertexColor(0.1, 0.07, 0.03, 1)
    p.icon = p:CreateTexture(nil, "ARTWORK")
    p.icon:SetPoint("TOPLEFT", 4, -4); p.icon:SetPoint("BOTTOMRIGHT", -4, 4)
    p.icon:SetTexture(raid and SKULL or KEY)
    if not raid and p.icon.SetMask then pcall(p.icon.SetMask, p.icon, ns.MEDIA .. "Circle") end
    p.tick = p:CreateTexture(nil, "OVERLAY")
    p.tick:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready")
    p.tick:SetSize(12, 12); p.tick:SetPoint("BOTTOMRIGHT", 3, -3)
    p.zone, p.cont = zone, cont
    p.label = D.ZoneName(zone)
    p:SetScript("OnClick", function(self) JW.OpenZone(self.zone, self.cont) end)
    p:SetScript("OnEnter", function(self)
        if not _G.GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(self.label, 1, 1, 1)
        local d, n = J.ZoneProgress(self.zone)
        if n > 0 then GameTooltip:AddLine(("%d of %d quests done"):format(d, n), 1, 0.82, 0) end
        GameTooltip:AddLine(self.raid and "Raid" or "Dungeon", 0.7, 0.7, 0.7)
        GameTooltip:Show()
    end)
    p:SetScript("OnLeave", function() if _G.GameTooltip then GameTooltip:Hide() end end)
    return p
end

-- no map data from the client: the zones as a plain list of names to click
local function NoMapList(h)
    local kids = {}
    for z in pairs(J.Index().zones or {}) do
        local map = D.MapOfZone(z)
        local info = map and C_Map and C_Map.GetMapInfo and Ask(C_Map.GetMapInfo, map)
        local par = type(info) == "table" and Plain(info.parentMapID)
        if (par == h.cont or (DOORS[z] and DOORS[z][1] == h.cont)) then kids[#kids + 1] = { zone = z, name = D.ZoneName(z) } end
    end
    table.sort(kids, function(a, b) return a.name < b.name end)
    for i, k in ipairs(kids) do
        local b = CreateFrame("Button", nil, h.frame)
        b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        b.text:SetPoint("LEFT")
        b.text:SetText(k.name)
        b:SetSize(160, 18)
        b:SetPoint("TOPLEFT", h.frame, "TOPLEFT", 20 + ((i - 1) % 3) * 170, -20 - math.floor((i - 1) / 3) * 22)
        b:SetScript("OnClick", function() JW.OpenZone(k.zone, h.cont) end)
        local zn = { zone = k.zone, name = k.name, fs = b.text, listed = true }
        h.zones[#h.zones + 1] = zn
        zoneSide[k.zone] = h.cont
    end
end

-- one continent in its half
local function BuildHalf(cont, x0)
    local h = { cont = cont, pins = {}, zones = {}, byMap = {}, zoom = 1, ox = 0, oy = 0 }
    halves[cont] = h
    local f = CreateFrame("Button", nil, area)
    f:SetSize(HALF, AREA_H)
    f:SetPoint("TOPLEFT", area, "TOPLEFT", x0, 0)
    pcall(f.SetClipsChildren, f, true)
    f:RegisterForClicks("LeftButtonUp")
    f:RegisterForDrag("LeftButton")
    f:EnableMouseWheel(true)
    h.frame = f
    local zones = ContinentZones(cont)
    -- the box the zones fill, with a little room around them
    local bx0, bx1, by0, by1 = 1, 0, 1, 0
    for _, z in ipairs(zones) do
        bx0, bx1 = math.min(bx0, z.rect[1]), math.max(bx1, z.rect[2])
        by0, by1 = math.min(by0, z.rect[3]), math.max(by1, z.rect[4])
    end
    if bx1 <= bx0 or by1 <= by0 then bx0, bx1, by0, by1 = 0, 1, 0, 1 end
    local m = 0.03
    bx0, bx1, by0, by1 = math.max(0, bx0 - m), math.min(1, bx1 + m), math.max(0, by0 - m), math.min(1, by1 + m)
    h.box = { bx0, bx1, by0, by1 }
    -- the art: the continent map's tiles, as the world map draws them, fitted to the box
    local layers = C_Map and C_Map.GetMapArtLayers and Ask(C_Map.GetMapArtLayers, cont)
    local L = type(layers) == "table" and layers[1]
    local LW, LH = L and Plain(L.layerWidth) or 1002, L and Plain(L.layerHeight) or 668
    local s = math.min(HALF / ((bx1 - bx0) * LW), AREA_H / ((by1 - by0) * LH))
    local cw, ch = LW * s, LH * s
    local canvas = CreateFrame("Frame", nil, f)
    canvas:SetSize(cw, ch)
    h.canvas, h.cw, h.ch = canvas, cw, ch
    h.ox = (HALF - (bx1 - bx0) * cw) / 2 - bx0 * cw
    h.oy = (AREA_H - (by1 - by0) * ch) / 2 - by0 * ch
    local tiles = L and C_Map.GetMapArtLayerTextures and Ask(C_Map.GetMapArtLayerTextures, cont, 1)
    if type(tiles) == "table" and #tiles > 0 then
        local TW, TH = Plain(L.tileWidth) or 256, Plain(L.tileHeight) or 256
        local nx = math.ceil(LW / TW)
        for i, fid in ipairs(tiles) do
            local t = canvas:CreateTexture(nil, "BACKGROUND")
            -- drawn as the world map draws its own: smooth scaling, not snapped to whole pixels
            if not pcall(t.SetTexture, t, fid, nil, nil, "TRILINEAR") then t:SetTexture(fid) end
            if t.SetSnapToPixelGrid then pcall(t.SetSnapToPixelGrid, t, false) end
            if t.SetTexelSnappingBias then pcall(t.SetTexelSnappingBias, t, 0) end
            t:SetSize(TW * s, TH * s)
            t:SetPoint("TOPLEFT", canvas, "TOPLEFT", ((i - 1) % nx) * TW * s, -math.floor((i - 1) / nx) * TH * s)
        end
        h.art = true
    else
        W.Fill(f, 0.16, 0.13, 0.08, 1)
    end
    h.glow = canvas:CreateTexture(nil, "OVERLAY")
    if h.glow.SetBlendMode then h.glow:SetBlendMode("ADD") end
    h.glow:SetVertexColor(1, 0.82, 0.3, 0.5)
    h.glow:Hide()
    -- names and badges on a layer over the art that does not grow with the zoom
    local over = CreateFrame("Frame", nil, f)
    over:SetAllPoints()
    over:SetFrameLevel(canvas:GetFrameLevel() + 5)
    h.over = over
    if #zones == 0 then
        NoMapList(h)
    else
        for _, z in ipairs(zones) do
            local qz = D.ZoneOfMap(z.map)
            z.zone = qz
            h.byMap[z.map] = z
            h.zones[#h.zones + 1] = z
            if qz then zoneSide[qz] = cont end
            z.fs = over:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            z.fs:SetText(z.name)
            if z.fs.SetShadowOffset then z.fs:SetShadowOffset(1, -1); z.fs:SetShadowColor(0, 0, 0, 1) end
        end
        for _, z in ipairs(h.zones) do Inside(h, z) end
    end
    -- dungeons and raids at their doors
    for zone, d in pairs(DOORS) do
        if d[1] == cont and (J.Index().zones or {})[zone] then
            local x, y = OnContinent(d[2], cont, d[3], d[4])
            local p = NewDoorPin(over, zone, cont, d[5])
            p:SetFrameLevel(over:GetFrameLevel() + 3)
            if x then p.nx, p.ny = x, y
            else p:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 10 + (#h.pins % 18) * 26, 34) end
            h.pins[#h.pins + 1] = p
            zoneSide[zone] = cont
        end
    end

    -- the mouse: hover lights a zone, a click opens it, the wheel zooms, a drag moves the map
    f:SetScript("OnEnter", function() h.over_ = true end)
    f:SetScript("OnLeave", function()
        h.over_ = false; h.hover = nil; h.glow:Hide()
        if _G.GameTooltip and GameTooltip:IsOwned(f) then GameTooltip:Hide() end
    end)
    f:SetScript("OnUpdate", function()
        if h.drag then
            local _, _, x, y = Cursor(h)
            local dx, dy = x - h.drag[1], y - h.drag[2]
            if math.abs(dx) + math.abs(dy) > 4 then h.dragged = true end
            h.ox, h.oy = h.drag[3] + dx, h.drag[4] + dy
            Layout(h)
        elseif h.over_ and #h.zones > 0 and not h.zones[1].listed then
            Hover(h)
        end
    end)
    f:SetScript("OnDragStart", function()
        local _, _, x, y = Cursor(h)
        h.drag, h.dragged = { x, y, h.ox, h.oy }, false
    end)
    f:SetScript("OnDragStop", function() h.drag = nil end)
    f:SetScript("OnMouseWheel", function(_, delta)
        local nx, ny, x, y = Cursor(h)
        local top = MAX_ZOOM
        local z = math.max(1, math.min(top, h.zoom * (delta > 0 and 1.25 or 0.8)))
        -- the step in that passes the names' zoom lands on it
        local at = ShowAt(h)
        if delta > 0 and h.zoom < at and z > at then z = math.min(top, at) end
        if z == h.zoom then return end
        h.zoom = z
        -- the spot under the mouse stays under it
        h.ox, h.oy = x - nx * h.cw * z, y - ny * h.ch * z
        Layout(h)
        h.hover = nil
    end)
    f:SetScript("OnClick", function()
        if h.dragged then h.dragged = false; return end
        local nx, ny = Cursor(h)
        local zn = (#h.zones > 0 and not h.zones[1].listed) and ZoneAt(h, nx, ny) or nil
        if zn and zn.zone then JW.OpenZone(zn.zone, cont) else JW.OpenContinent(cont) end
    end)
    Layout(h)
    return h
end

-- zoom a continent in on a zone (its bounds filling most of the half), or on a dungeon's door
local function ZoomTo(cont, z)
    local h = halves[cont]
    if not h then return end
    local zn
    for _, x in ipairs(h.zones) do if x.zone == z and x.rect then zn = x; break end end
    local cx, cy, w, hh
    if zn then
        local r = zn.rect
        cx, cy, w, hh = (r[1] + r[2]) / 2, (r[3] + r[4]) / 2, r[2] - r[1], r[4] - r[3]
    else
        for _, p in ipairs(h.pins) do
            if p.zone == z and p.nx then cx, cy, w, hh = p.nx, p.ny, 0.15, 0.15 end
        end
    end
    if not cx then return end
    local top = MAX_ZOOM
    local zoom = math.min(HALF / (w * h.cw), AREA_H / (hh * h.ch)) * 0.75
    zoom = math.max(1, math.min(top, zoom))
    h.zoom = zoom
    h.ox, h.oy = HALF / 2 - cx * h.cw * zoom, AREA_H / 2 - cy * h.ch * zoom
    Layout(h)
end
JW.ZoomTo = ZoomTo

local function PaintPins()
    for _, h in pairs(halves) do
        for _, zn in ipairs(h.zones) do PaintZone(h, zn) end    
        for _, p in ipairs(h.pins) do PaintDoor(p) end
    end
end

----------------------------------------------------------------------
-- The pane: slides in over the other continent (or down over both)
----------------------------------------------------------------------

local anim = { t = 1 }
local function Place(x, y)
    pane:ClearAllPoints()
    pane:SetPoint("TOPLEFT", area, "TOPLEFT", x, y)
end
-- mode "left" | "right" (which half it covers) | "full"; nil slides it away
local function Slide(mode)
    local from, to
    local cur = pane.mode
    if mode == "left" then
        pane:SetWidth(HALF)
        from, to = { -HALF, 0 }, { 0, 0 }
    elseif mode == "right" then
        pane:SetWidth(HALF)
        from, to = { AREA_W, 0 }, { HALF, 0 }
    elseif mode == "full" then
        pane:SetWidth(AREA_W)
        from, to = { 0, AREA_H }, { 0, 0 }
    else
        if not pane:IsShown() then return end
        local p = pane.at or { 0, 0 }
        from = p
        if cur == "left" then to = { -HALF, 0 } elseif cur == "right" then to = { AREA_W, 0 } else to = { 0, AREA_H } end
    end
    pane.from = nil                 -- (the Class and Professions buttons set theirs after)
    if mode and cur == mode and pane:IsShown() then return end     -- already there
    pane.mode = mode
    pane:Show()
    anim.from, anim.to, anim.t, anim.closing = from, to, 0, mode == nil
    Place(from[1], from[2])
end
local function Animate(_, elapsed)
    if anim.t >= 1 then return end
    anim.t = math.min(1, anim.t + elapsed / 0.3)
    local e = 1 - (1 - anim.t) ^ 3
    local x = anim.from[1] + (anim.to[1] - anim.from[1]) * e
    local y = anim.from[2] + (anim.to[2] - anim.from[2]) * e
    pane.at = { x, y }
    Place(x, y)
    if anim.t >= 1 and anim.closing then pane:Hide(); pane.mode = nil; view = nil; PaintPins() end
end
JW.Finish = function() anim.t = 0.999; Animate(nil, 1) end      -- (tests: end a slide now)

-- the pool of rounded list buttons
local listButtons, heads = {}, {}
local function ListButton(i)
    local b = listButtons[i]
    if b then return b end
    b = CreateFrame("Button", nil, pane.content)
    b:SetHeight(30)
    Round(b, BTN, BRONZE)
    b.icon = J.NewIcon(b, 16)
    b.icon:SetPoint("LEFT", 9, 0)
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    b.text:SetPoint("LEFT", 32, 0); b.text:SetPoint("RIGHT", -60, 0)
    b.text:SetJustifyH("LEFT")
    if b.text.SetWordWrap then b.text:SetWordWrap(false) end
    b.count = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.count:SetPoint("RIGHT", -10, 0)
    b:SetScript("OnEnter", function(self) self:Paint(self.fill or BTN, { GOLD[1], GOLD[2], GOLD[3], 1 }) end)
    b:SetScript("OnLeave", function(self) self:Paint(self.fill or BTN, self.edge or BRONZE) end)
    b:SetScript("OnClick", function(self) if self.onClick then self.onClick() end end)
    listButtons[i] = b
    return b
end
local function Head(i)
    local h = heads[i]
    if h then return h end
    h = pane.content:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    h.line = pane.content:CreateTexture(nil, "ARTWORK")
    h.line:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.3); h.line:SetHeight(1)
    heads[i] = h
    return h
end

-- the pool of flowchart boxes and their joining lines
local nodes, lines = {}, {}
local function Node(i)
    local n = nodes[i]
    if n then return n end
    n = CreateFrame("Button", nil, pane.content)
    Round(n, BTN, BRONZE)
    n.icon = J.NewIcon(n, 16)
    n.icon:SetPoint("LEFT", 7, 0)
    n.text = n:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    n.text:SetPoint("LEFT", 28, 0); n.text:SetPoint("RIGHT", -6, 0)
    n.text:SetJustifyH("LEFT")
    if n.text.SetMaxLines then n.text:SetMaxLines(2) end
    n:SetScript("OnEnter", function(self)
        self:Paint(self.fill or BTN, { GOLD[1], GOLD[2], GOLD[3], 1 })
        if _G.GameTooltip then
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(J.LevelText(self.quest), J.LevelColor(self.quest))
            local _, words = J.Status(self.quest)
            GameTooltip:AddLine(words, 1, 1, 1)
            if ns.QuestData and ns.QuestData.InLog and ns.QuestData.InLog(self.quest) then
                GameTooltip:AddLine("Click: make it your active quest", 0.6, 0.6, 0.6)
            end
            GameTooltip:Show()
        end
    end)
    n:SetScript("OnLeave", function(self)
        self:Paint(self.fill or BTN, self.edge or BRONZE)
        if _G.GameTooltip then GameTooltip:Hide() end
    end)
    n:SetScript("OnClick", function(self)
        JW.Pick(self.quest)
        -- a step in your log also becomes the active quest (the map's arrow points at it), as a
        -- click on its card in the tracker does
        local q = self.quest
        local inLog = ns.QuestData and ns.QuestData.InLog and ns.QuestData.InLog(q)
        if inLog and C_SuperTrack and C_SuperTrack.SetSuperTrackedQuestID then
            if ns.Touch then ns.Touch("journal: made a quest the active one") end
            pcall(C_SuperTrack.SetSuperTrackedQuestID, q)
        end
    end)
    nodes[i] = n
    return n
end
local function Line(i)
    local t = lines[i]
    if t then return t end
    t = pane.content:CreateTexture(nil, "BORDER")
    t:SetColorTexture(BRONZE[1], BRONZE[2], BRONZE[3], 1)
    lines[i] = t
    return t
end

local function HidePools()
    for _, b in ipairs(listButtons) do b:Hide() end
    for _, h in ipairs(heads) do h:Hide(); h.line:Hide() end
    for _, n in ipairs(nodes) do n:Hide() end
    for _, t in ipairs(lines) do t:Hide() end
    if pane.note then pane.note:Hide() end
end

-- the colours of a step's box by its state
local function StateColours(st, picked)
    local fill = picked and { 0.30, 0.24, 0.08, 0.97 } or BTN
    if st == "next" or st == "active" or st == "ready" then return fill, { GOLD[1], GOLD[2], GOLD[3], 1 } end
    if st == "done" then
        return picked and { PASTEL[1] * 1.2, PASTEL[2] * 1.2, PASTEL[3] * 1.2, 1 } or PASTEL,
            { 0.55, 0.85, 0.55, 1 }
    end
    if st == "skipped" or st == "gone" then return fill, { GREEN[1] * 0.6, GREEN[2] * 0.6, GREEN[3] * 0.6, 1 } end
    return fill, { GREY[1], GREY[2], GREY[3], 1 }
end

----------------------------------------------------------------------
-- What the pane shows
----------------------------------------------------------------------

local Paint
local function Fit()
    -- the body ends above the story strip when a step is picked
    local body = pane.body
    body:ClearAllPoints()
    body:SetPoint("TOPLEFT", pane, "TOPLEFT", 10, -56)
    body:SetPoint("BOTTOMRIGHT", pane, "BOTTOMRIGHT", -10, (view and view.step) and (StoryH() + 14) or 10)
    pane.story:SetShown(view and view.step and true or false)
end

-- a list: { { head = text } | { text, count, state, grey, onClick } }
local function PaintList(items)
    local y, bi, hi = 0, 0, 0
    local w = (pane:GetWidth() or HALF) - 20
    for _, it in ipairs(items) do
        if it.head then
            hi = hi + 1
            local h = Head(hi)
            h:ClearAllPoints(); h:SetPoint("TOPLEFT", pane.content, "TOPLEFT", 4, -y - 6)
            h:SetText(it.head); h:Show()
            h.line:ClearAllPoints()
            h.line:SetPoint("TOPLEFT", h, "BOTTOMLEFT", 0, -3)
            h.line:SetWidth(w - 8); h.line:Show()
            y = y + 30
        else
            bi = bi + 1
            local b = ListButton(bi)
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", pane.content, "TOPLEFT", 0, -y)
            b:SetWidth(w)
            b.text:SetText(it.text)
            if it.color then b.text:SetTextColor(it.color[1], it.color[2], it.color[3]) else b.text:SetTextColor(1, 0.92, 0.7) end
            b.count:SetText(it.count or "")
            if it.state then J.Shape(b.icon, it.state); b.icon:Show() else b.icon:Hide() end
            b.fill, b.edge = it.picked and { 0.30, 0.24, 0.08, 0.97 } or BTN, it.edge or BRONZE
            b:Paint(b.fill, b.edge)
            b:SetAlpha(it.grey and 0.5 or 1)
            b.onClick = it.onClick
            b:Show()
            y = y + 36
        end
    end
    if #items == 0 or view.note then
        pane.note:SetText(view.note or "Nothing here.")
        pane.note:Show()
    end
    pane.content:SetHeight(math.max(10, y))
end

-- a chain's flowchart: each depth a row, branches side by side, joined by elbow lines
local BOX_H, ROW_GAP, COL_GAP = 40, 26, 10
local BOX_MIN, BOX_MAX = 110, 170
-- the most boxes side by side in a chain's flowchart (its widest row)
local function Widest(chain)
    local count, most = {}, 1
    for _, q in ipairs(chain.steps) do
        local d = J.Depth(q)
        count[d] = (count[d] or 0) + 1
        most = math.max(most, count[d])
    end
    return most
end
-- the zoom a chain opens at: yours, or less (down to half) if its widest row would not fit (shift +
-- wheel then zooms it as you like)
local function FlowZoom(chain)
    local z = J.Window().flowZoom or 1
    local n = Widest(chain)
    local need = n * BOX_MIN + (n - 1) * COL_GAP
    local view_ = (pane:GetWidth() or HALF) - 20
    if need * z > view_ then z = math.max(0.5, view_ / need) end
    return z
end
local function PaintFlow(chain)
    local w = ((pane:GetWidth() or HALF) - 20) / (pane.content:GetScale() or 1)
    do
        local n = Widest(chain)
        local need = n * BOX_MIN + (n - 1) * COL_GAP
        pane.content.fixedW = math.max(w, need)
        w = pane.content.fixedW
    end
    local rows, at = {}, {}
    local inChain = {}
    for _, q in ipairs(chain.steps) do inChain[q] = true end
    for _, q in ipairs(chain.steps) do
        local d = J.Depth(q)
        rows[d] = rows[d] or {}
        table.insert(rows[d], q)
    end
    local depths = {}
    for d in pairs(rows) do depths[#depths + 1] = d end
    table.sort(depths)
    local before = J.Index().before
    local y, ni, li = 0, 0, 0
    local pos = {}
    for r, d in ipairs(depths) do
        local row = rows[d]
        -- under their parents, left to right, so lines cross as little as can be
        local function MeanX(q)
            local sx, n = 0, 0
            for _, p in ipairs(before[q] or {}) do if pos[p] then sx = sx + pos[p][1]; n = n + 1 end end
            return n > 0 and sx / n or 0
        end
        table.sort(row, function(a, b)
            local ma, mb = MeanX(a), MeanX(b)
            if ma ~= mb then return ma < mb end
            return a < b
        end)
        local n = #row
        local bw = math.max(BOX_MIN, math.min(BOX_MAX, (w - (n - 1) * COL_GAP) / n))
        local total = n * bw + (n - 1) * COL_GAP
        local x = math.max(0, (w - total) / 2)
        for _, q in ipairs(row) do
            ni = ni + 1
            local b = Node(ni)
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", pane.content, "TOPLEFT", x, -y)
            b:SetSize(bw, BOX_H)
            b.quest = q
            local st = J.Status(q)
            J.Shape(b.icon, st)
            b.text:SetText(J.LevelText(q))
            local cr, cg, cb = J.LevelColor(q)
            if st == "done" then b.text:SetTextColor(1, 1, 1)
            elseif st == "skipped" or st == "gone" then b.text:SetTextColor(0.6, 0.6, 0.6)
            elseif st == "locked" then b.text:SetTextColor(0.75, 0.72, 0.65)
            else b.text:SetTextColor(cr, cg, cb) end
            b.fill, b.edge = StateColours(st, view.step == q)
            b:Paint(b.fill, b.edge)
            b:Show()
            pos[q] = { x + bw / 2, y, y + BOX_H }
            if view.step == q then pane.content.pickX = x + bw / 2 end
            x = x + bw + COL_GAP
        end
        -- the lines from each box's steps before it: down, across, down
        for _, q in ipairs(row) do
            for _, p in ipairs(before[q] or {}) do
                if inChain[p] and pos[p] then
                    local px, pb = pos[p][1], pos[p][3]
                    local cx, ct = pos[q][1], pos[q][2]
                    local mid = pb + (ct - pb) / 2
                    local function Seg(x1, y1, x2, y2)
                        li = li + 1
                        local t = Line(li)
                        t:ClearAllPoints()
                        t:SetPoint("TOPLEFT", pane.content, "TOPLEFT", math.min(x1, x2) - 1, -math.min(y1, y2))
                        t:SetSize(math.max(2, math.abs(x2 - x1) + 2), math.max(2, math.abs(y2 - y1)))
                        t:Show()
                    end
                    Seg(px, pb, px, mid)
                    if px ~= cx then Seg(px, mid, cx, mid) end
                    Seg(cx, mid, cx, ct)
                end
            end
        end
        y = y + BOX_H + ROW_GAP
    end
    pane.content:SetHeight(math.max(10, y))
end

local function PaintStory()
    local q = view and view.step
    local s = pane.story
    if not q then return end
    local st, words = J.Status(q)
    J.Shape(s.icon, st)
    s.title:SetText(J.LevelText(q))
    s.title:SetTextColor(J.LevelColor(q))
    s.state:SetText(words)
    if st == "done" then s.state:SetTextColor(GREEN[1], GREEN[2], GREEN[3])
    elseif st == "locked" or st == "skipped" or st == "gone" then s.state:SetTextColor(0.6, 0.6, 0.6)
    else s.state:SetTextColor(GOLD[1], GOLD[2], GOLD[3]) end
    local st_ = D.Starter(q, view.zone and D.MapOfZone(view.zone))
    s.starter = st_
    local where
    if st_ and st_.kind == "item" then
        where = "Starts from an item: " .. tostring(st_.name)
    elseif st_ then
        where = tostring(st_.name)
        if st_.map and st_.x then
            local z = D.ZoneOfMap(st_.map)
            where = where .. (" - %s %.0f, %.0f"):format(z and D.ZoneName(z) or "", st_.x * 100, st_.y * 100)
        end
    else
        where = "Giver not known"
    end
    s.who:SetText(where)
    s.map:SetShown(st_ and st_.map and st_.x and true or false)
    s.text:SetText(J.StoryText(q))
    local w = (s.sf:GetWidth() or 300)
    if w > 50 then s.inner:SetWidth(w); s.text:SetWidth(w) end
    s.inner:SetHeight(math.max(10, s.text:GetStringHeight() or 10))
    if s.sf.SetVerticalScroll then s.sf:SetVerticalScroll(0) end
end

Paint = function()
    if not (pane and view) then return end
    HidePools()
    pane.title:SetText(view.title or "")
    pane.sub:SetText(view.sub or "")
    pane.back:SetShown(view.back and true or false)
    local flow = view.kind == "flow" and view.chain
    pane.track:SetShown(flow and true or false)
    if flow then pane.track:SetLabel(J.IsTracked(view.chain) and "Tracking" or "Track") end
    Fit()
    pane.content.fixedW, pane.content.pickX = nil, nil
    if view.kind == "flow" and not view.zoom then view.zoom = FlowZoom(view.chain) end
    pane.content:SetScale(view.kind == "flow" and view.zoom or 1)
    if view.kind == "flow" then PaintFlow(view.chain)
    else PaintList(view.items and view.items() or {}) end
    -- sideways: kept, or (a new chart wider than the pane) the picked step in the middle
    local offX = 0
    if view.keepOff then offX = pane.body.offX
    elseif pane.content.pickX then
        local sc = pane.content:GetScale() or 1
        offX = pane.content.pickX * sc - (pane.body:GetWidth() or 0) / 2
    end
    pane.body:SetOffset(view.keepOff and pane.body.off or 0, offX)
    view.keepOff = nil
    PaintStory()
    PaintPins()
end

-- the list items for a group of quests (from J.Group)
local function GroupItems(g, back)
    local items = {}
    local cur = view
    local function Chain(c, grey)
        local st = "done"
        if c.done < #c.steps then
            for _, s in ipairs(c.steps) do
                if not J.Finished(s) then st = J.Status(s); break end
            end
        end
        return { text = c.name, count = (J.IsTracked(c) and "|cffffd100Tracking|r  " or "") .. ("%d/%d"):format(c.done, #c.steps),
            state = st, grey = grey, edge = J.IsTracked(c) and { GOLD[1], GOLD[2], GOLD[3], 1 } or nil,
            onClick = function() JW.ShowChain(c, cur) end }
    end
    -- open chains in a leveller's order: ready now (by hub, nearest first), in progress, coming up
    local ready, going, coming = J.Order(g.open, cur and cur.zone and D.MapOfZone(cur.zone))
    if #ready > 0 then
        items[#items + 1] = { head = "Ready now" }
        for _, c in ipairs(ready) do items[#items + 1] = Chain(c) end
    end
    if #going > 0 then
        items[#items + 1] = { head = "In progress" }
        for _, c in ipairs(going) do items[#items + 1] = Chain(c) end
    end
    if #coming > 0 then
        items[#items + 1] = { head = "Coming up" }
        for _, c in ipairs(coming) do items[#items + 1] = Chain(c) end
    end
    if #g.singles > 0 then
        local done = 0
        for _, q in ipairs(g.singles) do if J.Finished(q) then done = done + 1 end end
        items[#items + 1] = { head = "Single quests" }
        items[#items + 1] = { text = "Single quests", count = ("%d/%d"):format(done, #g.singles),
            state = done == #g.singles and "done" or nil, grey = done == #g.singles,
            onClick = function() JW.ShowSingles(g.singles, cur) end }
    end
    if #g.finished > 0 then
        items[#items + 1] = { head = "Finished chains" }
        for _, c in ipairs(g.finished) do items[#items + 1] = Chain(c, true) end
    end
    return items
end

----------------------------------------------------------------------
-- Opening things
----------------------------------------------------------------------

local function Ready()
    return J.Index().built
end

-- the pane's place for a continent: over the other one
local function SideFor(cont)
    if cont == EASTERN then return "left" end
    if cont == KALIMDOR then return "right" end
    return "full"
end

function JW.OpenContinent(cont)
    if not Ready() then return end
    view = { kind = "list", title = cont == KALIMDOR and "Kalimdor" or "Eastern Kingdoms",
        sub = "Pick a zone, dungeon or raid on the map.", items = function() return {} end,
        note = "Pick a zone on the map: its quest chains show here.", cont = cont }
    Slide(SideFor(cont))
    Paint()
end

function JW.OpenZone(z, cont)
    if not Ready() then return end
    cont = cont or zoneSide[z]
    local d, n = J.ZoneProgress(z)
    view = { kind = "list", zone = z, cont = cont, title = D.ZoneName(z),
        sub = n > 0 and ("%d of %d quests done"):format(d, n) or "No quests for you here" }
    view.items = function() return GroupItems(J.Group(J.ZoneQuests(z))) end
    Slide(SideFor(cont))
    Paint()
end

function JW.ShowChain(c, back, step)
    local done = 0
    for _, s in ipairs(c.steps) do if J.Finished(s) then done = done + 1 end end
    local prev = back or view
    view = { kind = "flow", chain = c, back = prev, zone = prev and prev.zone, cont = prev and prev.cont,
        title = c.name, sub = ("A chain of %d quests, %d done"):format(#c.steps, done) }
    -- the step to show: the one asked for, else the first not done
    view.step = step
    if not view.step then for _, s in ipairs(c.steps) do if not J.Finished(s) then view.step = s; break end end end
    view.step = view.step or c.steps[#c.steps]
    Paint()
end

function JW.ShowSingles(list, back, step)
    local prev = back or view
    local done = 0
    for _, q in ipairs(list) do if J.Finished(q) then done = done + 1 end end
    view = { kind = "list", back = prev, zone = prev and prev.zone, cont = prev and prev.cont,
        title = "Single quests", sub = ("%s - %d of %d done"):format(prev and prev.title or "", done, #list), step = step }
    local me = view
    view.items = function()
        local items = {}
        for _, q in ipairs(list) do
            local st = J.Status(q)
            items[#items + 1] = { text = J.LevelText(q), color = { J.LevelColor(q) }, state = st, grey = J.Finished(q),
                picked = me.step == q, onClick = function() me.step = q; me.keepOff = true; Paint() end }
        end
        return items
    end
    Paint()
end

-- a quest from anywhere (search): its chain with it picked, or it among its zone's single quests
function JW.OpenQuest(q)
    local z = J.Index().zoneOf[q]
    if z then JW.OpenZone(z) end
    local c = J.Chain(q)
    if c then JW.ShowChain(c, view, q)
    else
        local g = J.Group(z and J.ZoneQuests(z) or { q })
        JW.ShowSingles(#g.singles > 0 and g.singles or { q }, view, q)
    end
end

function JW.Pick(q)
    if not view then return end
    view.step = q
    view.keepOff = true
    Paint()
end

function JW.Back()
    if view and view.back then
        view = view.back
        view.keepOff = false
        Paint()
    end
end

function JW.Close()
    Slide(nil)
end

-- open from a top button: the same button again closes it (from anywhere inside it, too)
local function Toggled(which)
    if pane and pane:IsShown() and not anim.closing and pane.from == which then
        JW.Close()
        return true
    end
end

function JW.OpenClass()
    if not Ready() then return end
    if Toggled("class") then return end
    local _, _, classID = UnitClass("player")
    local name = Ask(UnitClass, "player") or "Class"
    view = { kind = "list", title = name .. " quests", sub = "Quests only your class can take" }
    view.items = function() return GroupItems(J.Group(J.ClassQuests())) end
    Slide("full")
    pane.from = "class"
    Paint()
end

function JW.OpenProfessions()
    if not Ready() then return end
    if Toggled("prof") then return end
    view = { kind = "list", title = "Profession quests", sub = "Pick a profession" }
    local me = view
    view.items = function()
        local items = {}
        local list = {}
        for z, n in pairs(J.Index().zones or {}) do
            if n > 0 and D.ZoneKind(z) == "profession" then list[#list + 1] = z end
        end
        table.sort(list, function(a, b) return D.ZoneName(a) < D.ZoneName(b) end)
        for _, z in ipairs(list) do
            local d, n = J.ZoneProgress(z)
            items[#items + 1] = { text = D.ZoneName(z), count = ("%d/%d"):format(d, n), grey = d == n,
                state = d == n and "done" or nil,
                onClick = function()
                    view = { kind = "list", zone = z, back = me, title = D.ZoneName(z),
                        sub = ("%d of %d quests done"):format(d, n) }
                    view.items = function() return GroupItems(J.Group(J.ZoneQuests(z))) end
                    Paint()
                end }
        end
        return items
    end
    Slide("full")
    pane.from = "prof"
    Paint()
end

-- zoom: zoom the map in on it too (the Here button); opening the journal does not zoom
function JW.OpenHere(zoom)
    if not Ready() then return end
    local z = J.HereZone()
    if not z then
        JW.OpenContinent(KALIMDOR)
        return
    end
    local cont = zoneSide[z] or (DOORS[z] and DOORS[z][1])
    if zoom then ZoomTo(cont, z) end
    JW.OpenZone(z, cont)
end

-- search: quests, zones, dungeons and raids by name
local MAX_FOUND = 120
function JW.Search(text)
    text = (text or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    if #text < 2 then
        if view and view.search then JW.Close() end
        return
    end
    if not Ready() then return end
    local places, quests = {}, {}
    for z, n in pairs(J.Index().zones or {}) do
        if n > 0 and D.ZoneName(z):lower():find(text, 1, true) then places[#places + 1] = z end
    end
    table.sort(places, function(a, b) return D.ZoneName(a) < D.ZoneName(b) end)
    local lower = J.Index().lower
    for q in pairs(J.Index().forMe) do
        if lower[q] and lower[q]:find(text, 1, true) then quests[#quests + 1] = q end
    end
    table.sort(quests, function(a, b)
        if lower[a] ~= lower[b] then return lower[a] < lower[b] end
        return a < b
    end)
    view = { kind = "list", search = text, title = "Search: " .. text,
        sub = ("%d places, %d quests"):format(#places, #quests) }
    view.items = function()
        local items = {}
        local KIND = { zone = "Zone", dungeon = "Dungeon", raid = "Raid", class = "Class", profession = "Profession",
            pvp = "PvP", event = "Event", other = "Other" }
        if #places > 0 then
            items[#items + 1] = { head = "Places" }
            for _, z in ipairs(places) do
                local d, n = J.ZoneProgress(z)
                items[#items + 1] = { text = D.ZoneName(z), count = KIND[D.ZoneKind(z)] or "", state = (d == n) and "done" or nil,
                    onClick = function() JW.OpenZone(z) end }
            end
        end
        if #quests > 0 then
            items[#items + 1] = { head = "Quests" }
            for i, q in ipairs(quests) do
                if i > MAX_FOUND then
                    items[#items + 1] = { head = ("... and %d more: type more of the name"):format(#quests - MAX_FOUND) }
                    break
                end
                local z = J.Index().zoneOf[q]
                items[#items + 1] = { text = J.LevelText(q), color = { J.LevelColor(q) }, state = J.Status(q),
                    grey = J.Finished(q), count = z and D.ZoneName(z) or "", onClick = function() JW.OpenQuest(q) end }
            end
        end
        return items
    end
    if #places + #quests == 0 then view.note = "Nothing found." end
    Slide("full")
    Paint()
end

----------------------------------------------------------------------
-- Building the window
----------------------------------------------------------------------

local function TopButton(label, onClick, tip)
    local b = W.Button(frame, label, 96, onClick)
    b.tooltip = tip
    return b
end

local function BuildPane()
    pane = CreateFrame("Frame", nil, area)
    pane:SetSize(HALF, AREA_H)
    pane:SetFrameLevel(area:GetFrameLevel() + 40)
    pane:EnableMouse(true)
    Round(pane, PANE, { EDGE[1], EDGE[2], EDGE[3], 1 })
    pane:Hide()
    pane:SetScript("OnUpdate", Animate)
    pane.back = CreateFrame("Button", nil, pane)
    pane.back:SetSize(70, 18)
    pane.back:SetPoint("TOPLEFT", 12, -8)
    pane.back.text = pane.back:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    pane.back.text:SetPoint("LEFT"); pane.back.text:SetText("< Back")
    pane.back:SetScript("OnClick", function() JW.Back() end)
    pane.title = pane:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    pane.title:SetPoint("TOPLEFT", 12, -24)
    pane.title:SetPoint("RIGHT", -132, 0)
    pane.title:SetJustifyH("LEFT")
    pane.sub = pane:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    pane.sub:SetPoint("TOPLEFT", 12, -42)
    W.CloseButton(pane, function() JW.Close() end):SetPoint("TOPRIGHT", -4, -4)
    -- Track: this chain's next stops on the map and minimap (one chain at a time)
    pane.track = W.Button(pane, "Track", 90, function()
        if not (view and view.chain) then return end
        if J.IsTracked(view.chain) then J.Track(nil) else J.Track(view.chain) end
        view.keepOff = true
        Paint()
    end, 20)
    pane.track:SetPoint("TOPRIGHT", -36, -26)
    pane.track.tooltip = "Mark this chain's next stops on the world map and the minimap, numbered by step (how many: Map marks in /skq). "
        .. "Click again to stop. One chain at a time."

    pane.body = CreateFrame("Frame", nil, pane)
    pane.content = CreateFrame("Frame", nil, pane.body)
    pane.content:SetHeight(10)
    Scroller(pane.body, pane.content)
    -- shift + mouse wheel over a chain's flowchart: zoom it (half to double size, kept)
    pane.body.OnZoom = function(delta)
        if not (view and view.kind == "flow") then return end
        local w = J.Window()
        local z = math.max(0.5, math.min(2, (view.zoom or w.flowZoom or 1) * (delta > 0 and 1.15 or 1 / 1.15)))
        if math.abs(z - 1) < 0.03 then z = 1 end
        w.flowZoom, view.zoom = z, z
        view.keepOff = true
        Paint()
    end
    pane.note = pane.body:CreateFontString(nil, "OVERLAY", "GameFontDisable")
    pane.note:SetPoint("TOP", 0, -40)
    pane.note:SetWidth(HALF - 60)

    -- the story strip: the picked step, its giver, "Show on map", and its story
    local s = CreateFrame("Frame", nil, pane)
    s:SetPoint("BOTTOMLEFT", 10, 10)
    s:SetPoint("BOTTOMRIGHT", -10, 10)
    s:SetHeight(StoryH())
    -- the grip: drag the strip's top edge up for more story, down for more chain
    local grip = CreateFrame("Button", nil, s)
    grip:SetPoint("TOPLEFT", s, "TOPLEFT", 0, 4)
    grip:SetPoint("TOPRIGHT", s, "TOPRIGHT", 0, 4)
    grip:SetHeight(8)
    grip:SetFrameLevel(s:GetFrameLevel() + 10)
    grip.line = grip:CreateTexture(nil, "OVERLAY")
    grip.line:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.5)
    grip.line:SetSize(40, 2)
    grip.line:SetPoint("CENTER", 0, -2)
    grip:SetScript("OnEnter", function(self)
        self.line:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 1)
        if _G.GameTooltip then
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText("Drag up or down to resize the story", 1, 1, 1)
            GameTooltip:Show()
        end
    end)
    grip:SetScript("OnLeave", function(self)
        self.line:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.5)
        if _G.GameTooltip then GameTooltip:Hide() end
    end)
    local function Most() return math.max(STORY_MIN, (pane:GetHeight() or AREA_H) - 140) end
    function JW.SetStoryHeight(h)
        h = math.floor(math.max(STORY_MIN, math.min(Most(), h)) + 0.5)
        J.Window().storyH = h
        s:SetHeight(h)
        Fit()
    end
    grip:SetScript("OnMouseDown", function(self)
        local _, y = GetCursorPosition()
        self.from, self.h0 = y / (s:GetEffectiveScale() or 1), s:GetHeight() or StoryH()
        self:SetScript("OnUpdate", function(g)
            local _, y2 = GetCursorPosition()
            JW.SetStoryHeight(g.h0 + (y2 / (s:GetEffectiveScale() or 1) - g.from))
        end)
    end)
    grip:SetScript("OnMouseUp", function(self) self:SetScript("OnUpdate", nil) end)
    s.grip = grip
    Round(s, BTN, BRONZE)
    s.icon = J.NewIcon(s, 18)
    s.icon:SetPoint("TOPLEFT", 10, -9)
    s.title = s:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    s.title:SetPoint("TOPLEFT", 34, -10)
    s.title:SetPoint("RIGHT", -130, 0)
    s.title:SetJustifyH("LEFT")
    s.state = s:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    s.state:SetPoint("TOPRIGHT", -12, -12)
    s.who = s:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    s.who:SetPoint("TOPLEFT", 34, -28)
    s.who:SetPoint("RIGHT", -120, 0)
    s.who:SetJustifyH("LEFT")
    s.map = W.Button(s, "Show on map", 100, function()
        if view and view.step and s.starter then J.ShowOnMap(view.step, s.starter) end
    end, 18)
    s.map:SetPoint("TOPRIGHT", -10, -26)
    s.map.tooltip = "Opens the world map on this quest giver, with their mark on it."
    local sf = CreateFrame("ScrollFrame", nil, s)
    sf:SetPoint("TOPLEFT", 12, -48)
    sf:SetPoint("BOTTOMRIGHT", -12, 8)
    local inner = CreateFrame("Frame", nil, sf)
    inner:SetSize(400, 10)
    sf:SetScrollChild(inner)
    s.text = inner:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    s.text:SetPoint("TOPLEFT")
    s.text:SetJustifyH("LEFT"); s.text:SetJustifyV("TOP")
    sf:EnableMouseWheel(true)
    sf:SetScript("OnMouseWheel", function(self, delta)
        local most = math.max(0, (s.text:GetStringHeight() or 0) - (self:GetHeight() or 0))
        self:SetVerticalScroll(math.max(0, math.min(most, (self:GetVerticalScroll() or 0) - delta * 20)))
    end)
    s.sf, s.inner = sf, inner
    s:Hide()
    pane.story = s
end

local function Build()
    if frame then return end
    frame = CreateFrame("Frame", "SKQuestsJournal", UIParent)
    frame:SetSize(WIDTH, HEIGHT)
    frame:SetFrameStrata("MEDIUM")
    frame:SetToplevel(true)
    frame:EnableMouse(true)
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local p, _, rp, x, y = self:GetPoint()
        J.Window().point = { p, rp, x, y }
    end)
    W.Skin(frame, "dialog")
    tinsert(UISpecialFrames, "SKQuestsJournal")
    local p = J.Window().point
    if p then frame:SetPoint(p[1], UIParent, p[2], p[3], p[4]) else frame:SetPoint("CENTER") end
    W.TitlePlate(frame, "SKQuests")
    local art = CreateFrame("Frame", nil, frame)
    art:SetAllPoints(); art:SetFrameLevel(frame:GetFrameLevel() + 60)
    W.Logo(art, 64):SetPoint("TOPLEFT", frame, "TOPLEFT", -22, 26)
    W.CloseButton(frame, function() frame:Hide() end):SetPoint("TOPRIGHT", -5, -5)

    -- the top bar: search on the left; Class, Professions and Here on the right (Here last)
    local okT, sb = pcall(CreateFrame, "EditBox", nil, frame, "InputBoxTemplate")
    if not okT or not sb then
        sb = CreateFrame("EditBox", nil, frame)
        W.Fill(sb, 0, 0, 0, 0.5)
        W.Border(sb, EDGE[1], EDGE[2], EDGE[3], 1)
        if sb.SetTextInsets then sb:SetTextInsets(6, 6, 0, 0) end
    end
    sb:SetSize(260, 20)
    sb:SetPoint("TOPLEFT", 110, -38)
    sb:SetAutoFocus(false)
    if sb.SetFontObject then sb:SetFontObject("ChatFontNormal") end
    sb:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    sb:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    sb:SetScript("OnTextChanged", function(self) JW.Search(self:GetText()) end)
    local sl = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    sl:SetPoint("RIGHT", sb, "LEFT", -10, 0)
    sl:SetText("Search")
    frame.searchBox = sb
    local here = TopButton("Here", function() sb:SetText(""); JW.OpenHere(true) end, "The zone you are in, zoomed in on.")
    here:SetPoint("TOPRIGHT", -PAD, -36)
    local prof = TopButton("Professions", function() sb:SetText(""); JW.OpenProfessions() end,
        "Quests for each profession. Click again to close.")
    prof:SetPoint("RIGHT", here, "LEFT", -6, 0)
    local class = TopButton("Class", function() sb:SetText(""); JW.OpenClass() end,
        "Quests only your class can take. Click again to close.")
    class:SetPoint("RIGHT", prof, "LEFT", -6, 0)
    frame.here, frame.prof, frame.class = here, prof, class

    area = CreateFrame("Frame", nil, frame)
    area:SetPoint("TOPLEFT", PAD, -TOP)
    area:SetSize(AREA_W, AREA_H)
    pcall(area.SetClipsChildren, area, true)
    W.Border(area, EDGE[1], EDGE[2], EDGE[3], 1)
    frame.area = area
    frame.wait = area:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    frame.wait:SetPoint("CENTER")
    BuildPane()

    frame:SetScript("OnShow", function() JW.Start() end)
    frame:Hide()
end

-- the continents need the index (which zones have quests): built on first open once it is ready
function JW.Start()
    if not (frame and frame:IsShown()) then return end
    if not D.Connected() then
        frame.wait:SetText(D.Why() .. ".\nThe journal needs the QuestieDB addon (its WoW Forever build).")
        frame.wait:Show()
        return
    end
    D.ReadMe()
    if not Ready() then
        frame.wait:SetText("Reading QuestieDB ...")
        frame.wait:Show()
        if D.Ready() then J.BuildIndex(function() JW.Start() end) end
        C_Timer.After(1, function() if frame:IsShown() and not Ready() then JW.Start() end end)
        return
    end
    frame.wait:Hide()
    if not halves[KALIMDOR] then
        BuildHalf(KALIMDOR, 0)
        BuildHalf(EASTERN, HALF)
    end
    PaintPins()
    if not view then JW.OpenHere() else Paint() end
end

function JW.Refresh()
    if frame and frame:IsShown() and Ready() and halves[KALIMDOR] then
        PaintPins()
        if view then view.keepOff = true; Paint() end
    end
end

function JW.Toggle()
    Build()
    frame:SetShown(not frame:IsShown())
end
function JW.Open()
    Build()
    frame:Show()
end
function JW.Frame() return frame end
function JW.View() return view end
function JW.Pane() return pane end
function JW.Halves() return halves end
function JW.Pools() return listButtons, nodes, lines end

-- the old names the button and /skq use
J.Toggle, J.Open, J.Frame = JW.Toggle, JW.Open, JW.Frame
