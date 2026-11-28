-- Arrow.lua
-- The arrow on screen: a leather and bronze arrowhead that turns towards the
-- spot Core/Navigator.lua picks, the gem in the category's colour, and under
-- it, still, the item's icon in a bronze ring and the yards. It is our own
-- frame, not a Blizzard waypoint. Turned on and off with the key binding
-- (Bindings.xml), /gn flecha or the Arrow tab; dragged when unlocked.
local _, ns = ...
local L = ns.L
local W = ns.W

local Arrow = {}
ns.Arrow = Arrow

local SIZE = 96          -- the arrowhead's frame; its textures fill it and turn
local RING, ICON = 34, 26
local DASH = "—"

BINDING_HEADER_GLOWINGNODES = "Glowing Nodes"
BINDING_NAME_GLOWINGNODES_ARROW = L.BINDING_ARROW

local function Settings() return ns.db.arrow end

-- The place is kept in screen units (UIParent's), by the arrow's centre, so a
-- bigger arrow grows about its centre and stays where it was. A frame's
-- offsets are in its own scale: divided by it here.
local DEFAULT_Y = -(120 + SIZE / 2) -- its centre, under the top of the screen

local function Place(frame)
    local p = Settings().point
    local s = frame:GetScale()
    frame:ClearAllPoints()
    if p and p[1] then
        frame:SetPoint(p[1], UIParent, p[2] or p[1], (p[3] or 0) / s, (p[4] or 0) / s)
    else
        frame:SetPoint("CENTER", UIParent, "TOP", 0, DEFAULT_Y / s)
    end
end

local function Build()
    local f = CreateFrame("Frame", "GlowingNodesArrow", UIParent)
    f:SetSize(SIZE, SIZE)
    f:SetFrameStrata("MEDIUM")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    f:Hide()
    Arrow.frame = f
    Arrow.body = W.Tex(f, "f_navarrow", "ARTWORK", 0)
    Arrow.body:SetAllPoints()
    Arrow.gem = W.Tex(f, "f_navgem", "ARTWORK", 1)
    Arrow.gem:SetAllPoints()
    -- the still part under the arrowhead
    Arrow.icon = f:CreateTexture(nil, "ARTWORK", nil, 2)
    Arrow.icon:SetSize(ICON, ICON)
    Arrow.icon:SetPoint("TOP", f, "BOTTOM", 0, -(RING - ICON) / 2)
    Arrow.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    W.Round(Arrow.icon) -- round: no corner past the ring
    Arrow.ring = W.Tex(f, "f_navring", "OVERLAY", 0)
    Arrow.ring:SetSize(RING, RING)
    Arrow.ring:SetPoint("CENTER", Arrow.icon, "CENTER", 0, 0)
    Arrow.yards = W.GoldText(f, 15)
    Arrow.yards:SetPoint("TOP", Arrow.ring, "BOTTOM", 0, -2)
    Arrow.yards:SetJustifyH("CENTER")

    f:SetScript("OnDragStart", function(self)
        if not Settings().locked then self:StartMoving() end
    end)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local cx, cy = self:GetCenter()
        if not (cx and cy) then return end
        local s = self:GetScale()
        ns.SetArrow("point", { "CENTER", "BOTTOMLEFT", cx * s, cy * s })
    end)

    -- the frame hides while the arrow has nothing to show; this one keeps
    -- asking the Navigator as long as the arrow is on
    local driver = CreateFrame("Frame")
    local wait = 0
    driver:SetScript("OnUpdate", function(_, elapsed)
        wait = wait + elapsed
        if wait < ns.Navigator.TICK then
            Arrow:Turn()
            return
        end
        wait = 0
        Arrow:Refresh(GetTime())
    end)
    driver:Hide()
    Arrow.driver = driver
end

-- with /gn debug, one line each time the arrow changes what it does
local lastSaid
local function Tell(view)
    local said
    if view.state == "guide" then
        said = ("ARROW guide %s %s %d yd"):format(view.category, tostring(view.node.n), math.floor(view.yards + 0.5))
    elseif view.state == "empty" then
        local mapID = ns.Gather.PlayerPosition()
        said = ("ARROW empty: %d spots on map %s"):format(mapID and #ns.Navigator.Candidates(mapID) or 0, tostring(mapID))
    else
        said = "ARROW " .. view.state .. (view.reason and (" " .. view.reason) or "")
    end
    local key = said:gsub(" %d+ yd$", "")
    if key ~= lastSaid then
        lastSaid = key
        ns.Debug(said)
    end
end

-- shows what the Navigator says now
function Arrow:Refresh(now)
    if not self.frame then return end
    local view = ns.Navigator.Update(now)
    Tell(view)
    local f = self.frame
    if view.state == "off" or view.state == "hidden" then
        f:Hide()
        return
    end
    local set = Settings()
    if view.state == "empty" then
        f:SetAlpha(ns.Navigator.DIM_ALPHA)
        self.body:SetRotation(0)
        self.gem:SetRotation(0)
        self.gem:SetVertexColor(0.55, 0.50, 0.45)
        self.icon:Hide()
        self.yards:SetText(DASH)
        self.yards:SetShown(set.showDistance)
        f:Show()
        return
    end
    f:SetAlpha(1)
    local c = ns.db[view.category] and ns.db[view.category].color
    if c then self.gem:SetVertexColor(c.r, c.g, c.b) end
    local node = view.node
    self.icon:SetTexture(ns.NodeData.IconFor(view.category, node.r, node.n))
    self.icon:Show()
    self.shownYards = nil
    self:Point(view)
    self.yards:SetShown(set.showDistance)
    f:Show()
end

-- which way and how far: the parts that change every frame
function Arrow:Point(view)
    self.body:SetRotation(view.angle)
    self.gem:SetRotation(view.angle)
    local yards = math.floor(view.yards + 0.5)
    if yards ~= self.shownYards then
        self.shownYards = yards
        self.yards:SetText(L.ARROW_YARDS:format(yards))
    end
end

-- every frame between two Refreshes, while it guides
function Arrow:Turn()
    if not (self.frame and self.frame:IsShown()) then return end
    local view = ns.Navigator.Track()
    if view.state == "guide" then self:Point(view) end
end

-- the settings again: size, place, locked, on or off
function Arrow:Apply()
    if not self.frame then Build() end
    local set = Settings()
    local f = self.frame
    f:SetScale(set.scale or 1)
    f:EnableMouse(not set.locked)
    Place(f)
    if set.enabled then
        self.driver:Show()
        self:Refresh(GetTime())
    else
        self.driver:Hide()
        f:Hide()
    end
end

---------------------------------------------------------------------------
-- The Arrow tab of the options window
---------------------------------------------------------------------------

function ns.BuildArrowPage(page)
    local function get(key) return function() return Settings()[key] end end
    local function set(key) return function(v) ns.SetArrow(key, v) end end
    local main = W.Section(page, L.CARD_ARROW, 300, 354)
    main:SetPoint("TOPLEFT", 2, -2)
    page.enable = main:Add(W.Check(main, L.ARROW_ON, L.ARROW_ON_TIP, get("enabled"), set("enabled")), 30)
    main:Add(W.Check(main, L.ARROW_ORE, nil, get("ore"), set("ore")), 24)
    main:Add(W.Check(main, L.ARROW_HERB, nil, get("herb"), set("herb")), 24)
    page.fish = main:Add(W.Check(main, L.ARROW_FISH, L.ARROW_FISH_TIP, get("fish"), set("fish")), 24)
    page.unskilled = main:Add(W.Check(main, L.ARROW_UNSKILLED, L.ARROW_UNSKILLED_TIP, get("unskilled"), set("unskilled")), 24)
    -- the maps' database switch: one for both
    page.database = main:Add(W.Check(main, L.ARROW_DATABASE, L.ARROW_DATABASE_TIP, ns.ArrowUsesDatabase,
        function(v) ns.SetMap("database", v) end), 30)
    main:Add(W.Slider(main, L.ARROW_SCALE, 0.5, 2, 0.05, get("scale"), set("scale"),
        function(v) return ("%d%%"):format(v * 100 + 0.5) end), 48)
    main:Add(W.Check(main, L.ARROW_LOCKED, L.ARROW_LOCKED_TIP, get("locked"), set("locked")), 24)
    main:Add(W.Check(main, L.ARROW_DISTANCE, nil, get("showDistance"), set("showDistance")), 34)
    local note = W.Text(main, 12, W.INK_SOFT)
    note:SetWidth(290)
    note:SetText(L.ARROW_KEY_NOTE)
    main:Add(note, 40)
    -- the arrow itself, still, as it looks
    local art = CreateFrame("Frame", nil, page)
    art:SetSize(SIZE, SIZE)
    art:SetPoint("TOPLEFT", 360, -40)
    local body = W.Tex(art, "f_navarrow", "ARTWORK", 0)
    body:SetAllPoints()
    body:SetRotation(-0.6)
    local gem = W.Tex(art, "f_navgem", "ARTWORK", 1)
    gem:SetAllPoints()
    gem:SetRotation(-0.6)
    local c = ns.db.ore.color
    gem:SetVertexColor(c.r, c.g, c.b)
    function page:UpdateStatus()
        local cc = ns.db.ore.color
        gem:SetVertexColor(cc.r, cc.g, cc.b)
    end
end

ns.On("Enable", function() Arrow:Apply() end)
ns.On("Changed", function(key)
    if not ns.db then return end
    if key == "*" or key == "profiles" or (type(key) == "string" and key:find("^arrow%.")) then
        Arrow:Apply()
    end
end)
