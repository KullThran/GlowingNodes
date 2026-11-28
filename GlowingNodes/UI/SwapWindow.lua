-- SwapWindow.lua
-- Your weapon and your fishing pole, in a window of their own: each one in
-- 3D, turning slowly, and in the middle your character as it would look with
-- one or the other (the game's dressing-room model; drag it to turn it).
-- Under the weapon and the pole, pickers: which weapon, off-hand and pole
-- from your bags the swap puts on.
-- Under it, the swap and the after-fishing box (Core/Swap.lua). The swap
-- here is out of combat only: a window holding a secure button couldn't be
-- closed in combat, so in combat the swap button on screen and its key do it.
-- Opened with a right-click on the swap button, the View button on the
-- Fishing tab's Your weapon card, or /gn arma. Built on first use.
local _, ns = ...
local L = ns.L
local W = ns.W

local SW = {}
ns.SwapWindow = SW

SW.NAME = "GlowingNodesSwapWindow"
SW.WIDTH, SW.HEIGHT = 640, 432
SW.COLUMN = 170     -- the weapon's and the pole's: their plates and pickers
SW.LIST = 250       -- a picker's list: room for long names
SW.SPIN = 0.5       -- radians a second: the weapon and the pole
SW.TURN = 0.22      -- the character
SW.LOAD_WAIT = 3    -- seconds for a model to show before its icon stands in

local MAIN, OFF = 16, 17

-- The book's leather (f_window, as the options window draws it) without its
-- title plate and its divider: patches of the same texture laid over them.
-- In the art's pixels: where, size, and where from (mirrored: flipped).
local ART_W, ART_H, TEX_W, TEX_H = 1060, 707, 2048, 1024
local PATCHES = {
    { 0, 0, 420, 92, 500, 0 },          -- the title plate: plain top border
    { 0, 40, 21, 92, 0, 200 },          -- the left border beside it
    { 258, 60, 30, 630, 290, 60 },      -- the divider: plain leather
    { 0, 0, 60, 60, 1000, 0, true },    -- the top-left corner: the top-right one, flipped
}

local function Pass(ok, ...)
    if ok then return ... end
end
local function Ask(fn, ...)
    if not fn then return nil end
    return Pass(pcall(fn, ...))
end

-- combat, or about to be: PLAYER_REGEN_DISABLED comes just before the lockdown
local fighting = false
local function InCombat()
    return fighting or ((InCombatLockdown and InCombatLockdown()) and true or false)
end

local frame -- the window, once built
local parts = {}
SW.parts = parts -- its widgets (for /gn debug and tests)

---------------------------------------------------------------------------
-- What the items are
---------------------------------------------------------------------------

local GetInfo = GetItemInfo or (C_Item and C_Item.GetItemInfo)
local Instant = GetItemInfoInstant or (C_Item and C_Item.GetItemInfoInstant)

-- the item's name in its quality's colour, or nil while the game hasn't it yet
local function Named(id)
    if not id then return nil end
    local name, _, quality = Ask(GetInfo, id)
    if not name then return nil end
    local c = ITEM_QUALITY_COLORS and quality and ITEM_QUALITY_COLORS[quality]
    if c and c.hex then return c.hex .. name .. "|r" end
    return name
end

-- where it's worn, in the game's own words ("One-Hand", "Two-Hand", "Off Hand")
local function Slot(id)
    local _, _, _, equipLoc = Ask(Instant, id)
    return equipLoc and _G[equipLoc] or nil
end

-- in a picker's list: its icon, then its name
local function Listed(id)
    local icon = ns.Swap.Icon(id)
    local name = Named(id) or "…"
    if not icon then return name end
    return "|T" .. icon .. ":16:16:0:0:64:64:5:59:5:59|t " .. name
end

---------------------------------------------------------------------------
-- The frame
---------------------------------------------------------------------------

local function Leather(f)
    local kx, ky = SW.WIDTH / ART_W, SW.HEIGHT / ART_H
    local shadow = W.Tex(f, "fx_halo", "BACKGROUND", -8)
    shadow:SetPoint("TOPLEFT", -50, 40)
    shadow:SetPoint("BOTTOMRIGHT", 50, -56)
    shadow:SetVertexColor(0, 0, 0, 0.7)
    local book = W.Tex(f, "f_window", "BACKGROUND", -7)
    book:SetAllPoints()
    book:SetTexCoord(0, ART_W / TEX_W, 0, ART_H / TEX_H)
    for i, p in ipairs(PATCHES) do
        local x, y, w, h, sx, sy, flip = unpack(p, 1, 7)
        local t = W.Tex(f, "f_window", "BACKGROUND", -7 + i)
        t:SetPoint("TOPLEFT", f, "TOPLEFT", x * kx, -y * ky)
        t:SetSize(w * kx, h * ky)
        local l, r = sx / TEX_W, (sx + w) / TEX_W
        if flip then l, r = r, l end
        t:SetTexCoord(l, r, sy / TEX_H, (sy + h) / TEX_H)
    end
end

-- a gold "Worn" tag on a plate's corner
local function WornTag(plate)
    local tag = CreateFrame("Frame", nil, plate)
    tag:SetSize(62, 18)
    tag:SetPoint("TOPRIGHT", -5, -5)
    tag:SetFrameLevel(plate:GetFrameLevel() + 10)
    local glow = W.Tex(tag, "f_tab_glow", "BACKGROUND")
    glow:SetAllPoints()
    glow:SetVertexColor(1, 0.78, 0.4, 0.55)
    local text = W.GoldText(tag, 11, W.FONT)
    text:SetPoint("CENTER", 0, 0)
    text:SetText(L.SW_WORN)
    tag:Hide()
    return tag
end

-- a section head ("Your weapon") with its rule, over a plate
local function Head(f, text, x, width)
    local s = W.Section(f, text, width, 20)
    s:SetPoint("TOPLEFT", x, -60)
    return s
end

-- An item alone in 3D, turning, where the client can show one: a model frame
-- given the item. Its icon in a bronze ring stands in until it shows, and for
-- good if it doesn't.
local function ItemStage(plate)
    local stage = {}
    local icon = plate:CreateTexture(nil, "ARTWORK")
    icon:SetSize(54, 54)
    icon:SetPoint("CENTER", 0, 6)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    W.Round(icon) -- round: no corner past the ring
    local ring = W.Tex(plate, "f_navring", "OVERLAY")
    ring:SetSize(70, 70)
    ring:SetPoint("CENTER", icon, "CENTER", 0, 0)
    local ok, model = pcall(CreateFrame, "PlayerModel", nil, plate)
    if not (ok and model and model.SetItem) then model = nil end
    if model then
        model:SetPoint("TOPLEFT", 4, -4)
        model:SetPoint("BOTTOMRIGHT", -4, 4)
        model:Hide()
    end
    local id, facing, since, shown = nil, 0, 0, false

    local function Icon(on)
        icon:SetShown(on and icon:GetTexture() ~= nil)
        ring:SetShown(on and icon:GetTexture() ~= nil)
    end

    function stage.Set(newID)
        if newID == id then return end
        id, since, shown = newID, 0, false
        icon:SetTexture(newID and ns.Swap.Icon(newID) or nil)
        Icon(newID ~= nil)
        if not model then return end
        model:Hide()
        if newID and Ask(model.SetItem, model, newID) ~= false then
            model:Show()
            model:SetAlpha(0) -- seen once it has loaded
        end
    end

    function stage.Update(elapsed)
        if not (model and model:IsShown() and id) then return end
        facing = facing + elapsed * SW.SPIN
        Ask(model.SetFacing, model, facing)
        if shown then return end
        since = since + elapsed
        local file = model.GetModelFileID and Ask(model.GetModelFileID, model)
        if file and file ~= 0 then
            shown = true
            model:SetAlpha(1)
            Icon(false)
        elseif since > SW.LOAD_WAIT then
            model:Hide() -- this client shows no lone items: the icon stays
        end
    end
    return stage
end

-- your character as it would look: the dressing-room model, the hands tried on
local function Character(plate)
    local ch = {}
    local ok, model = pcall(CreateFrame, "DressUpModel", nil, plate)
    if not (ok and model and model.SetUnit) then
        local none = W.Text(plate, 11, W.INK_SOFT)
        none:SetPoint("CENTER")
        none:SetText(L.SW_NO_MODEL)
        function ch.Show() end
        function ch.Update() end
        return ch
    end
    model:SetPoint("TOPLEFT", 4, -4)
    model:SetPoint("BOTTOMRIGHT", -4, 4)
    local facing, held, tried, since = -0.35, nil, false, 0
    local dragX -- the cursor while turning it by hand

    -- hands: the hands to try on ({ main = id, off = id or nil }); nil: as you are
    function ch.Show(hands)
        held, tried, since = hands, false, 0
        Ask(model.SetUnit, model, "player")
        Ask(model.SetSheathed, model, false)
    end

    function ch.Update(elapsed)
        if dragX then
            local x = GetCursorPosition()
            facing = facing + (x - dragX) * 0.012
            dragX = x
        else
            facing = facing + elapsed * SW.TURN
        end
        Ask(model.SetFacing, model, facing)
        if tried then return end
        since = since + elapsed
        local file = model.GetModelFileID and Ask(model.GetModelFileID, model)
        if (file and file ~= 0) or since > 1 then
            tried = true
            if held and held.main then
                Ask(model.UndressSlot, model, OFF) -- your off-hand off: these hands only
                Ask(model.TryOn, model, "item:" .. held.main)
                if held.off then Ask(model.TryOn, model, "item:" .. held.off, "SECONDARYHANDSLOT") end
            end
            Ask(model.SetSheathed, model, false)
        end
    end

    model:EnableMouse(true)
    model:SetScript("OnMouseDown", function() dragX = GetCursorPosition() end)
    model:SetScript("OnMouseUp", function() dragX = nil end)
    model:SetScript("OnHide", function() dragX = nil end)
    return ch
end

-- a button that shows which view is on (as the Fishing tab's two views)
local function ViewButton(f, label, x, onClick)
    local b = W.Button(f, label, 86, onClick)
    b:SetPoint("TOPLEFT", x, -314)
    local lit = W.Tex(b, "f_tab_glow", "ARTWORK", 1)
    lit:SetPoint("TOPLEFT", 2, -2)
    lit:SetPoint("BOTTOMRIGHT", -2, 2)
    function b.Paint(on)
        local r, g, bb = unpack(W.accent)
        lit:SetVertexColor(r, g, bb, on and 0.45 or 0)
        local c = on and W.GOLD or W.INK_SOFT
        b.text:SetTextColor(c[1], c[2], c[3])
    end
    return b
end

-- What you can pick, filled on each refresh (a selector reads its table then)
parts.mains, parts.offs, parts.poles = {}, {}, {}
SW.gear = {} -- what the window shows: weapon, off, pole

-- A picker under a plate, as wide as it: its arrows (or the wheel) go
-- through what you have, a click opens the list with the icons; hovered, the
-- item's tooltip. right: the list kept to its right edge (the pole's column).
local function Picker(f, values, nameOf, get, set, right)
    local p = W.Selector(f, "", values, function(v) return nameOf(v) or "…" end, get, set, 0, {
        boxWidth = SW.COLUMN, listWidth = SW.LIST, listRight = right,
        listNameOf = function(v) return v == 0 and nameOf(v) or Listed(v) end,
    })
    p:SetWidth(SW.COLUMN)
    p.well:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        local id = get()
        local item = id and id ~= 0
        local shown = item and GameTooltip.SetItemByID and pcall(GameTooltip.SetItemByID, GameTooltip, id)
        if item and not shown then shown = pcall(GameTooltip.SetHyperlink, GameTooltip, "item:" .. id) end
        if not shown then GameTooltip:AddLine(nameOf(id) or "", 1, 1, 1) end
        GameTooltip:AddLine(L.SW_PICK, 0.55, 0.82, 1, true)
        GameTooltip:Show()
    end)
    p.well:HookScript("OnLeave", function() GameTooltip:Hide() end)
    return p
end

-- a soft line of text under something, as wide as a column
local function Note(f, under, y)
    local t = W.Text(f, 11, W.TAN)
    t:SetPoint("TOP", under, "BOTTOM", 0, y)
    t:SetWidth(SW.COLUMN)
    t:SetJustifyH("CENTER")
    t:SetSpacing(2)
    Ask(t.SetMaxLines, t, 3)
    return t
end

local function Fill(t, from, first)
    for k in pairs(t) do t[k] = nil end
    if first ~= nil then t[1] = first end
    for _, v in ipairs(from) do t[#t + 1] = v end
end

local function Build()
    local f = CreateFrame("Frame", SW.NAME, UIParent)
    f:SetSize(SW.WIDTH, SW.HEIGHT)
    f:SetFrameStrata("DIALOG")
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self) self:StartMoving() end)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, rel, x, y = self:GetPoint()
        if ns.db and ns.db.fish then ns.db.fish.swapWindow = { point, rel, x, y } end
    end)
    local pos = ns.db and ns.db.fish and ns.db.fish.swapWindow
    if pos and pos[1] then
        f:SetPoint(pos[1], UIParent, pos[2] or pos[1], pos[3] or 0, pos[4] or 0)
    else
        f:SetPoint("CENTER", 0, 40)
    end
    f:Hide()
    tinsert(UISpecialFrames, SW.NAME) -- Esc closes it
    frame = f

    Leather(f)
    local title = W.GoldText(f, 21)
    title:SetPoint("TOPLEFT", 24, -12)
    title:SetText(L.SW_TITLE)
    local subtitle = W.Text(f, 11, W.TAN)
    subtitle:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 2, -1)
    subtitle:SetText(L.SW_SUBTITLE)

    local close = CreateFrame("Button", nil, f)
    close:SetSize(26, 26)
    close:SetPoint("TOPRIGHT", -14, -12)
    local x = W.Tex(close, "f_close", "ARTWORK")
    x:SetAllPoints()
    x:SetVertexColor(0.88, 0.88, 0.88)
    close:SetScript("OnEnter", function() x:SetVertexColor(1, 1, 1) end)
    close:SetScript("OnLeave", function() x:SetVertexColor(0.88, 0.88, 0.88) end)
    close:SetScript("OnClick", function() f:Hide() end)
    W.Tooltip(close, CLOSE or "Close")

    local Swap = ns.Swap
    local C = SW.COLUMN

    -- left: your weapon, and under it what goes back on: the main hand and the off-hand
    Head(f, L.SW_WEAPON, 28, C + 4)
    local wPlate = W.Plate(f, C, 178)
    wPlate:SetPoint("TOPLEFT", 28, -94)
    parts.weapon = ItemStage(wPlate)
    parts.weaponWorn = WornTag(wPlate)
    parts.mainPick = Picker(f, parts.mains, Named, function() return SW.gear.weapon end, Swap.PickWeapon)
    parts.mainPick:SetPoint("TOPLEFT", wPlate, "BOTTOMLEFT", 0, -8)
    parts.offPick = Picker(f, parts.offs, function(v) return v == 0 and L.SW_NO_OFFHAND or Named(v) end,
        function() return SW.gear.off or 0 end, function(v) Swap.PickOff(v ~= 0 and v or nil) end)
    parts.offPick:SetPoint("TOPLEFT", parts.mainPick, "BOTTOMLEFT", 0, -6)
    parts.weaponNote = Note(f, wPlate, -8)       -- nothing to pick: why
    parts.weaponSlot = Note(f, parts.mainPick, -8) -- no off-hand to pick: where it's worn

    -- middle: how you'd look
    Head(f, L.SW_LOOK, 232, 184)
    local cPlate = W.Plate(f, 176, 212)
    cPlate:SetPoint("TOPLEFT", 232, -94)
    parts.character = Character(cPlate)
    parts.viewWeapon = ViewButton(f, L.SW_VIEW_WEAPON, 232, function() SW.View("weapon") end)
    parts.viewPole = ViewButton(f, L.SW_VIEW_POLE, 322, function() SW.View("pole") end)

    -- right: your pole, and which one goes on
    local PX = SW.WIDTH - 28 - C
    Head(f, L.SW_POLE, PX, C + 4)
    local pPlate = W.Plate(f, C, 178)
    pPlate:SetPoint("TOPLEFT", PX, -94)
    parts.pole = ItemStage(pPlate)
    parts.poleWorn = WornTag(pPlate)
    parts.polePick = Picker(f, parts.poles, Named, function() return SW.gear.pole end, Swap.PickPole, true)
    parts.polePick:SetPoint("TOPLEFT", pPlate, "BOTTOMLEFT", 0, -8)
    parts.poleNote = Note(f, pPlate, -8)

    -- under them: after fishing (the same setting as the Fishing tab's)
    local cfg = function() return ns.db.fish end
    parts.idle = W.Check(f, L.WEAPON_IDLE, L.WEAPON_IDLE_TIP, function() return cfg().weaponIdle end,
        function(v) ns.SetCat("fish", "weaponIdle", v) end)
    parts.idle:SetPoint("TOPLEFT", 34, -358)
    -- as wide as its label in this language, the seconds right after it
    local labelW = math.ceil(parts.idle.text:GetStringWidth() or 110)
    parts.idle:SetWidth(27 + labelW)
    parts.idleSecs = W.Selector(f, "", ns.Swap.IDLE_SECONDS, function(v) return L.SECONDS:format(v) end,
        function() return cfg().weaponIdleSecs or 15 end, function(v) ns.SetCat("fish", "weaponIdleSecs", v) end,
        0, { boxWidth = 96 })
    parts.idleSecs:SetWidth(96)
    parts.idleSecs:SetPoint("LEFT", parts.idle, "RIGHT", 8, 0)
    W.Tooltip(parts.idleSecs.well, L.WEAPON_IDLE, L.WEAPON_IDLE_TIP)
    parts.countdown = W.Text(f, 11, W.INK_SOFT)
    parts.countdown:SetPoint("TOPLEFT", 34, -386)
    parts.countdown:SetPoint("RIGHT", f, "LEFT", PX - 16, 0)
    parts.countdown:SetJustifyH("LEFT")

    -- and the swap
    parts.swap = W.Button(f, "", C, function()
        if ns.Swap.SwapNow() then PlaySound(SOUNDKIT and SOUNDKIT.PUT_DOWN_LARGE_WEAPON or 1203) end
    end)
    parts.swap:SetPoint("TOPLEFT", PX, -356)
    parts.swap:HookScript("OnEnter", function(self)
        if not InCombat() then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(L.SW_COMBAT, 0.9, 0.9, 0.9, true)
        GameTooltip:Show()
    end)
    parts.swap:HookScript("OnLeave", function() GameTooltip:Hide() end)
    parts.key = W.Text(f, 11, W.INK_SOFT)
    parts.key:SetPoint("TOP", parts.swap, "BOTTOM", 0, -6)

    local since = 0
    f:SetScript("OnUpdate", function(_, elapsed)
        parts.weapon.Update(elapsed)
        parts.pole.Update(elapsed)
        parts.character.Update(elapsed)
        since = since + elapsed
        if since < 0.25 then return end
        since = 0
        SW.Countdown()
    end)
    f:SetScript("OnShow", function(self)
        PlaySound(SOUNDKIT and SOUNDKIT.IG_SPELLBOOK_OPEN or 829)
        self:SetScale(math.max(0.6, math.min(1.5, ns.db.windowScale or 1)))
        SW.view, SW.shownLook = nil, nil -- opens on what you wear, the character dressed again
        SW.Refresh()
    end)
    f:SetScript("OnHide", function()
        PlaySound(SOUNDKIT and SOUNDKIT.IG_SPELLBOOK_CLOSE or 830)
    end)
end

---------------------------------------------------------------------------
-- What it shows
---------------------------------------------------------------------------

-- weapon, off-hand and pole the swap puts on (picked, or last worn), which is
-- on, and the bags: from what you wear and your bags
local function Gear()
    local Swap = ns.Swap
    local bags = Swap.Bags()
    local mh = Swap.Equipped(MAIN)
    local weapon, off = Swap.Kept(bags)
    if not weapon and mh and not Swap.IsPole(mh) then weapon, off = mh, Swap.Equipped(OFF) end
    local worn = Swap.IsPole(mh) and "pole" or (mh and "weapon") or nil
    return weapon, off, Swap.KeptPole(bags), worn, bags
end

function SW.View(which)
    SW.view = which
    SW.Refresh()
end

function SW.Refresh()
    if not (frame and frame:IsShown() and ns.db) then return end
    local Swap = ns.Swap
    local weapon, off, pole, worn, bags = Gear()
    SW.gear = { weapon = weapon, off = off, pole = pole }
    SW.view = SW.view or worn or "weapon"
    if SW.view == "pole" and not pole then SW.view = "weapon" end
    local wornMain, wornOff = Swap.Equipped(MAIN), Swap.Equipped(OFF)

    parts.weapon.Set(weapon)
    parts.pole.Set(pole)
    parts.weaponWorn:SetShown(weapon ~= nil and weapon == wornMain)
    parts.poleWorn:SetShown(pole ~= nil and pole == wornMain)

    -- the pickers: what you have, in the bags and on
    local mains, offs, poles = Swap.Candidates(bags)
    Fill(parts.mains, mains)
    Fill(parts.poles, poles)
    -- off-hands for this main hand: not a two-hander, not the one copy it takes itself
    local twoHand = weapon and Swap.TwoHand(weapon)
    local usable = {}
    if weapon and not twoHand then
        for _, id in ipairs(offs) do
            if id ~= weapon or Swap.Have(id, bags) > 1 then usable[#usable + 1] = id end
        end
    end
    Fill(parts.offs, usable, 0)
    parts.mainPick:SetShown(#mains > 0)
    parts.offPick:SetShown(#usable > 0)
    parts.weaponNote:SetShown(#mains == 0)
    parts.weaponNote:SetText(L.SW_NO_WEAPON)
    parts.weaponSlot:SetShown(#mains > 0 and #usable == 0)
    parts.weaponSlot:SetText(weapon and (Slot(weapon) or "") or L.SW_PICK_WEAPON)
    parts.polePick:SetShown(#poles > 0)
    parts.poleNote:SetShown(#poles == 0)
    parts.poleNote:SetText(L.SW_NO_POLE)
    parts.mainPick:Refresh()
    parts.offPick:Refresh()
    parts.polePick:Refresh()
    if not weapon then parts.mainPick.valueText:SetText("|cffc2b399—|r") end -- none yet: pick one
    if not pole then parts.polePick.valueText:SetText("|cffc2b399—|r") end

    -- the character: as you are, or with the other hands tried on
    local main, hand = weapon, off
    if SW.view == "pole" then main, hand = pole, nil end
    local hands
    if main and not (main == wornMain and hand == wornOff) then hands = { main = main, off = hand } end
    local look = SW.view .. ":" .. tostring(main) .. ":" .. tostring(hand) .. ":" .. tostring(wornMain)
        .. ":" .. tostring(wornOff)
    if look ~= SW.shownLook then
        SW.shownLook = look
        parts.character.Show(hands)
    end
    parts.viewWeapon.Paint(SW.view == "weapon")
    parts.viewPole.Paint(SW.view == "pole")
    parts.viewPole:SetEnabled(pole ~= nil)

    -- the swap: what it would do, and not in combat (the button on screen does it then)
    local state = ns.Swap.State()
    local can = state ~= nil and not InCombat()
    parts.swap.text:SetText(state == "weapon" and L.SWAP_TO_WEAPON or L.SWAP_TO_POLE)
    parts.swap:SetEnabled(can)
    parts.swap:SetAlpha(can and 1 or 0.5)
    local key = ns.SwapButton and ns.SwapButton.KeyText and ns.SwapButton.KeyText()
    parts.key:SetText(key and L.SWAP_KEY:format(key) or "")

    parts.idle:Refresh()
    parts.idleSecs:Refresh()
    SW.Countdown()
end

-- under the box: how long before the weapon goes back on
function SW.Countdown()
    if not parts.countdown then return end
    local fish = ns.db.fish
    local text = ""
    if fish.weaponIdle and ns.Swap.IsPole(ns.Swap.Equipped(MAIN)) then
        local left = ns.Swap.IdleLeft()
        if left then
            text = L.SW_IDLE_LEFT:format(math.max(0, math.ceil(left)))
        else
            text = L.SW_IDLE_WAIT
        end
    end
    parts.countdown:SetText(text)
end

function SW.Toggle()
    if not frame then Build() end
    frame:SetShown(not frame:IsShown())
end

function SW.Open()
    if not frame then Build() end
    frame:Show()
end

local watch = CreateFrame("Frame")
watch:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_REGEN_DISABLED" then fighting = true end
    if event == "PLAYER_REGEN_ENABLED" then fighting = false end
    SW.Refresh()
end)
for _, event in ipairs({ "GET_ITEM_INFO_RECEIVED", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "UPDATE_BINDINGS" }) do
    pcall(watch.RegisterEvent, watch, event)
end
ns.On("Swap", SW.Refresh)
ns.On("Changed", function(key)
    if key == "*" or key == "enabled" or (type(key) == "string" and key:find("^fish%.")) then SW.Refresh() end
end)
