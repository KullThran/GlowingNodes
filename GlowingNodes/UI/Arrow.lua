-- Arrow.lua
-- The arrow on screen: Forever's own arrow (its game-mode select arrow) in
-- old bronze, turning towards the spot Core/Navigator.lua picks, a soft glow
-- under it in the kind's colour (herbs green, ore grey, skins purple, pools
-- sea-green), and under it, still, the item's icon in a bronze ring between
-- the < > buttons, its name and the yards. It is our own frame, not a
-- Blizzard waypoint. Turned on and off with the key binding (Bindings.xml),
-- /gn flecha or the Arrow tab; dragged when unlocked.
-- Where the client lacks the atlas, our older leather arrowhead stands in.
local _, ns = ...
local L = ns.L
local W = ns.W

local Arrow = {}
ns.Arrow = Arrow

local SIZE = 96          -- the arrow's frame; its textures sit centred on it and turn
-- Forever's select arrow, redrawn sharp in old bronze (f_navarrow: the client
-- has the atlas only 50 px wide, the arrow 17 px of it: drawn big, it broke
-- up), pointing up, a socket in its middle. f_navgem: the cut gem for the
-- socket, in greys, tinted the colour of what the arrow leads to.
-- (docs/mockups/tools/make_arrow2.py draws both.)
local BODY_SIZE = 60     -- the arrow itself, about 52 wide
local GEM_SIZE = 16      -- the gem: as tall as the socket
local RING, ICON = 48, 34
local DASH = "—"
-- the gem's colour, by kind
Arrow.GLOW = {
    herb = { 0.35, 0.95, 0.30 },
    ore = { 0.85, 0.86, 0.90 },
    skin = { 0.70, 0.40, 0.95 },
    fish = { 0.30, 0.85, 0.78 },
}
Arrow.FLIP = 0           -- added to every turn (the art points up)

BINDING_HEADER_GLOWINGNODES = "Glowing Nodes"
BINDING_NAME_GLOWINGNODES_ARROW = L.BINDING_ARROW
BINDING_NAME_GLOWINGNODES_ARROW_NEXT = L.BINDING_ARROW_NEXT
BINDING_NAME_GLOWINGNODES_ARROW_PREVIOUS = L.BINDING_ARROW_PREVIOUS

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

-- The arrow and its gem on `f` (the live arrow and the Arrow tab's picture):
-- returns body, gem. The gem sits on the arrow's middle and turns with it.
function Arrow.NewHead(f)
    local body = W.Tex(f, "f_navarrow", "ARTWORK", 0)
    body:SetSize(BODY_SIZE, BODY_SIZE)
    body:SetPoint("CENTER")
    local gem = W.Tex(f, "f_navgem", "ARTWORK", 1)
    gem:SetSize(GEM_SIZE, GEM_SIZE)
    gem:SetPoint("CENTER")
    return body, gem
end

-- the gem in the colour of `kind` (nil: an empty socket)
function Arrow.Tint(glow, kind)
    local c = kind and Arrow.GLOW[kind]
    if not c then
        glow:Hide()
        return
    end
    glow:SetVertexColor(c[1], c[2], c[3])
    glow:Show()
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
    Arrow.body, Arrow.glow = Arrow.NewHead(f)
    -- the still part under the arrow: the item in a bronze ring
    Arrow.icon = f:CreateTexture(nil, "ARTWORK", nil, 2)
    Arrow.icon:SetSize(ICON, ICON)
    Arrow.icon:SetPoint("TOP", f, "BOTTOM", 0, -6 - (RING - ICON) / 2)
    Arrow.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    W.Round(Arrow.icon) -- round: no corner past the ring
    Arrow.ring = W.Atlas(f, "profession-ring-frame-c60", "OVERLAY", 0, "f_navring")
    Arrow.ring:SetSize(RING, RING)
    Arrow.ring:SetPoint("CENTER", Arrow.icon, "CENTER", 0, 0)
    Arrow.name = W.Text(f, 13, { 1, 1, 1 }, W.FONT, "OUTLINE")
    Arrow.name:SetPoint("TOP", Arrow.ring, "BOTTOM", 0, -1)
    Arrow.name:SetJustifyH("CENTER")
    Arrow.name:SetWordWrap(false)
    Arrow.yards = W.GoldText(f, 15)
    Arrow.yards:SetPoint("TOP", Arrow.name, "BOTTOM", 0, -2)
    Arrow.yards:SetJustifyH("CENTER")
    -- < and > either side of the ring: back to the last spot left, on to
    -- the next one (clickable locked or not)
    Arrow.prev = Arrow.Chevron(f, -1)
    Arrow.next = Arrow.Chevron(f, 1)
    -- the ring: a right-click picks what the arrow leads to; a left-drag
    -- still moves the arrow
    local pick = CreateFrame("Button", nil, f)
    pick:SetSize(RING, RING)
    pick:SetPoint("CENTER", Arrow.ring, "CENTER", 0, 0)
    pick:RegisterForClicks("RightButtonUp")
    pick:RegisterForDrag("LeftButton")
    pick:SetScript("OnClick", function() Arrow.Menu() end)
    pick:SetScript("OnDragStart", function() if not Settings().locked then f:StartMoving() end end)
    pick:SetScript("OnDragStop", function() local fn = f:GetScript("OnDragStop") if fn then fn(f) end end)
    pick:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:AddLine(L.ARROW_MENU_TIP, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    pick:SetScript("OnLeave", function() GameTooltip:Hide() end)
    Arrow.pick = pick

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

---------------------------------------------------------------------------
-- The ring's right-click menu: what the arrow leads to. One kind only, or
-- all of them; then each kind ticked or not (the list opens again after a
-- tick, to change several).
---------------------------------------------------------------------------

Arrow.KINDS = { "herb", "ore", "skin", "fish" }
local menuOwner = {}

-- which of the quick choices the settings are now (only_<kind>, all), or nil
function Arrow.MenuChoice()
    local a, on, n = Settings(), nil, 0
    for _, k in ipairs(Arrow.KINDS) do
        if a[k] then on, n = k, n + 1 end
    end
    if n == #Arrow.KINDS then return "all" end
    if n == 1 then return "only_" .. on end
end

function Arrow.MenuPick(v)
    local only = v:match("^only_(.+)$")
    if v == "all" or only then
        for _, k in ipairs(Arrow.KINDS) do ns.SetArrow(k, v == "all" or k == only) end
        return
    end
    local k = v:match("^tick_(.+)$")
    if k then ns.SetArrow(k, not Settings()[k]) end
end

local TICK_ON = "|TInterface\\Buttons\\UI-CheckBox-Check:16:16:0:0|t "
local TICK_OFF = "|TInterface\\Buttons\\UI-CheckBox-Up:16:16:0:0|t "
local function MenuName(v)
    local only = v:match("^only_(.+)$")
    if only then return L["ARROW_ONLY_" .. only] end
    if v == "all" then return L.ARROW_ALL end
    local k = v:match("^tick_(.+)$")
    return (Settings()[k] and TICK_ON or TICK_OFF) .. L["PROF_" .. k]
end

function Arrow.Menu()
    if not (Arrow.pick and ns.db) then return end
    menuOwner.box, menuOwner.listWidth = Arrow.pick, 190
    local values = { "only_herb", "only_ore", "only_skin", "only_fish", "all" }
    for _, k in ipairs(Arrow.KINDS) do values[#values + 1] = "tick_" .. k end
    Arrow.menuValues = values
    W.OpenDropdown(menuOwner, values, MenuName, Arrow.MenuChoice, function(v)
        Arrow.MenuPick(v)
        if v:find("^tick_") then Arrow.Menu() end -- open again: tick another
    end)
end

-- a chevron button: side 1 is > (next, right of the ring), -1 is < (back).
-- Our own orange chevron (or, a file new since the game started, an orange
-- glyph)
local CHEVRON_W, CHEVRON_H = 15, 28
function Arrow.Chevron(f, side)
    local b = CreateFrame("Button", nil, f)
    b:SetSize(CHEVRON_W, CHEVRON_H)
    if side > 0 then
        b:SetPoint("LEFT", Arrow.ring, "RIGHT", 4, 0)
    else
        b:SetPoint("RIGHT", Arrow.ring, "LEFT", -4, 0)
    end
    local tex = b:CreateTexture(nil, "ARTWORK")
    tex:SetAllPoints()
    b.tex = tex
    local loaded = tex:SetTexture(ns.ART .. "f_navnext")
    if side < 0 then tex:SetTexCoord(1, 0, 0, 1) end -- the same art, mirrored
    if loaded == false then
        local glyph = b:CreateFontString(nil, "ARTWORK")
        glyph:SetFont(STANDARD_TEXT_FONT, 24, "THICKOUTLINE")
        glyph:SetTextColor(1, 0.6, 0.16)
        glyph:SetText(side > 0 and ">" or "<")
        glyph:SetPoint("CENTER")
        b.glyph = glyph
    end
    b:RegisterForClicks("LeftButtonUp")
    b:SetScript("OnClick", function()
        if side > 0 then Arrow:Next() else Arrow:Previous() end
    end)
    b:SetScript("OnEnter", function(self)
        if b.glyph then b.glyph:SetTextColor(1, 0.8, 0.4) else b.tex:SetVertexColor(1.3, 1.2, 1.0) end
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:AddLine(side > 0 and L.ARROW_NEXT_TIP or L.ARROW_PREVIOUS_TIP, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function()
        if b.glyph then b.glyph:SetTextColor(1, 0.6, 0.16) else b.tex:SetVertexColor(1, 1, 1) end
        GameTooltip:Hide()
    end)
    return b
end

-- > : the spot the arrow leads to is left, on to the nearest other one
function Arrow:Next()
    local now = GetTime()
    if ns.Navigator.Next(now) and self.frame then self:Refresh(now) end
end

-- < : back to the last spot it left
function Arrow:Previous()
    local now = GetTime()
    if ns.Navigator.Previous(now) and self.frame then self:Refresh(now) end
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
        self.body:SetRotation(Arrow.FLIP)
        self.glow:SetRotation(Arrow.FLIP)
        Arrow.Tint(self.glow, nil)
        self.icon:Hide()
        self.name:SetText("")
        self.yards:SetText(DASH)
        self.yards:SetShown(set.showDistance)
        f:Show()
        return
    end
    f:SetAlpha(1)
    Arrow.Tint(self.glow, view.category)
    local node = view.node
    self.icon:SetTexture(ns.NodeData.IconFor(view.category, node.r, node.n))
    self.icon:Show()
    self.name:SetText(node.n or "")
    self.shownYards = nil
    self:Point(view)
    self.yards:SetShown(set.showDistance)
    f:Show()
end

-- which way and how far: the parts that change every frame
function Arrow:Point(view)
    self.body:SetRotation(view.angle + Arrow.FLIP)
    self.glow:SetRotation(view.angle + Arrow.FLIP)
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
-- The Navigation chapter of the options window: the arrow and what it leads
-- to on the left page; the keys that switch nodes, the arrow as it looks, on
-- the right one. The Left and Right keys turn you in the game: they are
-- suggested, and taken only when you press the button for them.
---------------------------------------------------------------------------

Arrow.PREVIOUS, Arrow.NEXT = "GLOWINGNODES_ARROW_PREVIOUS", "GLOWINGNODES_ARROW_NEXT"

-- Left and Right on the arrow (what they did before is said in the chat)
function Arrow.UseArrowKeys()
    local OK = ns.OneKey
    if not OK.Bind("LEFT", Arrow.PREVIOUS, true) then return false end
    return OK.Bind("RIGHT", Arrow.NEXT, true)
end

-- the arrow's switch keys off; Left and Right turn you again
function Arrow.ClearKeys()
    local OK = ns.OneKey
    if not OK.Unbind(Arrow.PREVIOUS) then return false end
    return OK.Unbind(Arrow.NEXT)
end

function ns.BuildArrowPage(page)
    local function get(key) return function() return Settings()[key] end end
    local function set(key) return function(v) ns.SetArrow(key, v) end end
    -- left page: what the arrow leads to, then its look
    local PAD = W.PANEL.PAD
    local main = W.Panel(page, L.CARD_ARROW, W.COL.LEFT_W, nil, "Interface\\Icons\\INV_Misc_Spyglass_02")
    main:SetPoint("TOPLEFT", 4, -4)
    page.enable = main:Add(W.Check(main, L.ARROW_ON, L.ARROW_ON_TIP, get("enabled"), set("enabled")), 30)
    main:Add(W.Check(main, L.ARROW_ORE, nil, get("ore"), set("ore")), 26, 20)
    main:Add(W.Check(main, L.ARROW_HERB, nil, get("herb"), set("herb")), 26, 20)
    page.skin = main:Add(W.Check(main, L.ARROW_SKIN, L.ARROW_SKIN_TIP, get("skin"), set("skin")), 26, 20)
    page.fish = main:Add(W.Check(main, L.ARROW_FISH, L.ARROW_FISH_TIP, get("fish"), set("fish")), 26, 20)
    page.unskilled = main:Add(W.Check(main, L.ARROW_UNSKILLED, L.ARROW_UNSKILLED_TIP, get("unskilled"),
        set("unskilled")), 30, 20)
    -- the maps' database switch: one for both
    page.database = main:Add(W.Check(main, L.ARROW_DATABASE, L.ARROW_DATABASE_TIP, ns.ArrowUsesDatabase,
        function(v) ns.SetMap("database", v) end), 30)

    local look = W.Panel(page, L.CARD_ARROW_LOOK, W.COL.LEFT_W, nil, "Interface\\Icons\\Ability_Hunter_Pathfinding"):Below(main)
    look:Add(W.Slider(look, L.ARROW_SCALE, 0.5, 2, 0.05, get("scale"), set("scale"),
        function(v) return ("%d%%"):format(v * 100 + 0.5) end), 48)
    look:Add(W.Check(look, L.ARROW_LOCKED, L.ARROW_LOCKED_TIP, get("locked"), set("locked")), 26)
    look:Add(W.Check(look, L.ARROW_DISTANCE, nil, get("showDistance"), set("showDistance")), 26)

    -- right page: the keys that switch nodes, the suggested ones under a subheading
    local RX, RW = W.COL.RIGHT_X, W.COL.RIGHT_W
    local keys = W.Panel(page, L.CARD_ARROW_KEYS, RW, nil, "Interface\\Icons\\INV_Misc_Note_01")
    keys:SetPoint("TOPLEFT", RX, -4)
    page.keys = keys
    local buttons = {}
    local function KeyRow(label, action)
        local row = CreateFrame("Frame", nil, keys)
        row:SetHeight(28)
        keys:Add(row, 32)
        local text = W.Text(row, 12, W.INK)
        text:SetPoint("LEFT", 0, 0)
        text:SetPoint("RIGHT", row, "RIGHT", -128, 0)
        text:SetText(label)
        local b = ns.KeyButton(row, action, { only = true, width = 122, title = label, tip = L.ARROW_KEY_TIP })
        b:SetPoint("RIGHT", 0, 0)
        buttons[#buttons + 1] = b
        return b
    end
    page.prevKey = KeyRow(L.ARROW_PREVIOUS, Arrow.PREVIOUS)
    page.nextKey = KeyRow(L.ARROW_NEXT, Arrow.NEXT)
    local function Paint() for _, b in ipairs(buttons) do b.Paint() end end

    page.suggest = keys:Sub(L.ARROW_SUGGEST)
    local cardText = W.Text(keys, 11, W.INK)
    cardText:SetPoint("TOPLEFT", PAD, keys.y)
    cardText:SetPoint("RIGHT", -PAD, 0)
    cardText:SetJustifyH("LEFT")
    cardText:SetSpacing(2)
    cardText:SetText(L.ARROW_SUGGEST_TEXT)
    -- as tall as its words (some languages say it longer)
    local th = cardText:GetStringHeight()
    keys:Skip(math.max(type(th) == "number" and th or 0, 52) + 10)

    local use = W.Button(keys, L.ARROW_USE_KEYS, 150, function()
        Arrow.UseArrowKeys()
        Paint()
    end)
    use:SetPoint("TOPLEFT", PAD, keys.y)
    W.Tooltip(use, L.ARROW_USE_KEYS, L.ARROW_USE_KEYS_TIP)
    local clear = W.Button(keys, L.ARROW_CLEAR_KEYS, keys.inner - 158, function()
        Arrow.ClearKeys()
        Paint()
    end)
    clear:SetPoint("LEFT", use, "RIGHT", 8, 0)
    W.Tooltip(clear, L.ARROW_CLEAR_KEYS, L.ARROW_CLEAR_KEYS_TIP)
    keys:Skip(28)
    page.useKeys, page.clearKeys = use, clear
    page:HookScript("OnShow", Paint)

    -- the arrow itself, still, as it looks (an ore's), and the key that
    -- shows or hides it
    local art = CreateFrame("Frame", nil, page)
    art:SetSize(SIZE, SIZE)
    art:SetPoint("TOPLEFT", keys, "BOTTOMLEFT", 16, -18)
    local body, glow = Arrow.NewHead(art)
    body:SetRotation(-0.6 + Arrow.FLIP)
    glow:SetRotation(-0.6 + Arrow.FLIP)
    Arrow.Tint(glow, "ore")
    page.art = art
    local note = W.Text(page, 11, W.INK_SOFT)
    note:SetPoint("TOPLEFT", art, "TOPRIGHT", 10, -20)
    note:SetWidth(RW - SIZE - 18)
    note:SetJustifyH("LEFT")
    note:SetSpacing(2)
    note:SetText(L.ARROW_KEY_NOTE)
end

ns.On("Enable", function() Arrow:Apply() end)
ns.On("Changed", function(key)
    if not ns.db then return end
    if key == "*" or key == "profiles" or (type(key) == "string" and key:find("^arrow%.")) then
        Arrow:Apply()
    end
end)
