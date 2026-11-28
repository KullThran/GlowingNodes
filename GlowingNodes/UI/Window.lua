-- Window.lua
-- The options window, in the alert card's materials: a stitched leather cover
-- with bronze corner caps, the title on a chevron plate, a darker sunk leather
-- page split by a tooled double groove with a bronze diamond and a gem,
-- leather plaques for tabs. The node-kind pages show the
-- glow on a framed plate; the Alert page shows the alert card itself.
-- Layout numbers match the art (tools/photoshop/leather/leather_art.py), which
-- is drawn at 138 %: the window shows at BASE_SCALE times the user's size.
local _, ns = ...
local L = ns.L
local W = ns.W
local Glow, Skills, Sounds, Data = ns.Glow, ns.Skills, ns.Sounds, ns.NodeData

local Window = {}
ns.Window = Window

local WIDTH, HEIGHT = 768, 512
local HEADER_H = 64
local TAB_STEP = 29 -- twelve tabs down the side, clear of the size ruler
local TAB_H = 26
local TAB_TOP = HEADER_H + 12 -- the first tab's top
local RAIL_X = 188               -- margin rule after the tabs
local CONTENT_X, CONTENT_Y = 204, 78
local TABS = { "general", "ore", "herb", "skin", "chest", "fish", "catalog", "map", "arrow", "alert", "profiles",
    "about" }
Window.TABS = TABS
local SAMPLE = { ore = 65, herb = 100, skin = 35 }
local SAMPLE_NAME = { ore = "SAMPLE_NODE", herb = "PROF_herb", skin = "PROF_skin" }
-- What the previews show: what you gather, not the profession's icon
-- (Tin Ore for the level 65 vein, Bruiseweed for the level 100 herb, Light
-- Leather). The plates show the node itself in 3D (UI/NodeModel.lua).
local SAMPLE_ITEM = { ore = 2771, herb = 2453, skin = 2318 }

local function SampleIcon(cat)
    return Data.ItemIcon(SAMPLE_ITEM[cat]) or Data.CATEGORY_ICONS[cat]
end

-- The sample herb's name as the game writes it, once the item is loaded.
local function SampleName(cat)
    if cat == "ore" then return L.SAMPLE_NODE end
    if cat == "herb" and C_Item and C_Item.GetItemNameByID then
        local ok, name = pcall(C_Item.GetItemNameByID, SAMPLE_ITEM.herb)
        if ok and type(name) == "string" and name ~= "" then return name end
        if C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, SAMPLE_ITEM.herb) end
    end
    return L["CAT_" .. cat]
end
local ICONS = {
    general = ns.ART .. "emblem",
    ore = Data.CATEGORY_ICONS.ore,
    herb = Data.CATEGORY_ICONS.herb,
    skin = Data.CATEGORY_ICONS.skin,
    chest = Data.CATEGORY_ICONS.chest,
    fish = Data.CATEGORY_ICONS.fish,
    catalog = "Interface\\Icons\\INV_Scroll_03",
    map ="Interface\\Icons\\INV_Misc_Map_01",
    arrow = "Interface\\Icons\\INV_Ammo_Arrow_02",
    alert = "Interface\\Icons\\INV_Letter_15",
    profiles = "Interface\\Icons\\INV_Misc_Note_01",
    about = "Interface\\Icons\\INV_Misc_Book_09",
}

local frame
local pages, tabs = {}, {}
Window.pages = pages
local current

local function AccentFor(tab)
    if ns.db[tab] and ns.db[tab].color then
        local c = ns.db[tab].color
        return c.r, c.g, c.b
    end
    return unpack(W.DEFAULT_ACCENT)
end

local function Pct(v) return ("%d%%"):format(v * 100 + 0.5) end

---------------------------------------------------------------------------
-- Node-kind page: plate with the glow, then Glow and Sound written beside
---------------------------------------------------------------------------

local function BuildPlate(page, cat)
    local plate = W.Plate(page, 206, 286)
    plate:SetPoint("TOPLEFT", 6, -6)
    if plate.SetClipsChildren then plate:SetClipsChildren(true) end

    local node = CreateFrame("Frame", nil, plate)
    node:SetSize(40, 40)
    node:SetPoint("CENTER", 0, -50)
    local icon = node:CreateTexture(nil, "ARTWORK")
    icon:SetAllPoints()
    icon:SetTexture(SampleIcon(cat))
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    -- the node in 3D, turning; the icon stays if the model can't show
    local stage = CreateFrame("Frame", nil, plate)
    stage:SetSize(194, 184)
    stage:SetPoint("CENTER", node, "CENTER", 0, 8)
    stage:SetFrameLevel(node:GetFrameLevel())
    local model = ns.NodeModel and ns.NodeModel.New(stage, cat, function(shown)
        icon:SetShown(not shown)
    end)
    if model then icon:Hide() end

    -- the bobber's swirl lies on the water, under the bobber
    local swirl = cat == "fish"
    local anchor = CreateFrame("Frame", nil, plate)
    anchor:SetSize(1, 1)
    anchor:SetPoint("CENTER", node, "CENTER", 0, swirl and -30 or 0)
    anchor:SetFrameLevel(node:GetFrameLevel() + 2)
    local glow = Glow.New(anchor)
    page.glow = glow
    local state = "ready"

    -- the look picker under the plate:  <  Rune circle  >  (round the list)
    local Looks = ns.Looks
    local function Step(by)
        local list, at = Looks.LIST, 1
        local id = Looks.Get(ns.db[cat].look).id
        for i, v in ipairs(list) do if v == id then at = i end end
        ns.SetCat(cat, "look", list[(at - 1 + by) % #list + 1])
        page.preview.apply()
        glow:Flare()
    end
    local function Arrow(by)
        local b = W.Button(page, "", 26, function() Step(by) end)
        b:SetHeight(22)
        local t = W.Tex(b, "f_arrow", "OVERLAY")
        t:SetSize(14, 14)
        t:SetPoint("CENTER")
        if by < 0 then t:SetTexCoord(1, 0, 0, 1) end
        W.Tooltip(b, by < 0 and L.LOOK_PREV or L.LOOK_NEXT)
        return b
    end
    local prev, nxt = Arrow(-1), Arrow(1)
    prev:SetPoint("TOPLEFT", plate, "BOTTOMLEFT", 0, -6)
    nxt:SetPoint("TOPRIGHT", plate, "BOTTOMRIGHT", 0, -6)
    local nameBox = CreateFrame("Frame", nil, page)
    nameBox:SetPoint("TOPLEFT", prev, "TOPRIGHT", 4, 0)
    nameBox:SetPoint("BOTTOMRIGHT", nxt, "BOTTOMLEFT", -4, 0)
    nameBox:EnableMouse(true)
    -- held between the arrows: a long name (in some languages) is cut short,
    -- the whole of it on the tooltip
    local name = W.Text(nameBox, 13, W.INK_SOFT, W.TITLE_FONT)
    name:SetPoint("LEFT", nameBox, "LEFT", 0, 0)
    name:SetPoint("RIGHT", nameBox, "RIGHT", 0, 0)
    name:SetJustifyH("CENTER")
    name:SetWordWrap(false)
    -- what the look is, on the name
    nameBox:SetScript("OnEnter", function(self)
        local id = Looks.Get(ns.db[cat].look).id
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(L["LOOK_" .. id], 1, 0.86, 0.6)
        GameTooltip:AddLine(L["LOOK_" .. id .. "_TIP"], 0.9, 0.9, 0.9, true)
        GameTooltip:Show()
    end)
    nameBox:SetScript("OnLeave", function() GameTooltip:Hide() end)
    page.look = { prev = prev, next = nxt, name = name }

    local function apply()
        local db = ns.db
        glow:Configure(db[cat], { numberSize = db.numberSize, greyLocked = db.greyLocked, dimFar = db.dimFar, scale = 0.78,
            look = db[cat].look, hole = cat == "fish" })
        local required = SAMPLE[cat]
        local skill = Skills.Get(cat)
        if not required then
            skill = nil
        elseif state == "locked" then
            skill = required - 15
        elseif not skill or skill < required then
            skill = required + 10
        end
        if db.showNumber and required then
            glow:SetNumber(Glow.NumberFor(required, skill, db.showMine, true))
        else
            glow:SetNumber("")
        end
        name:SetText(L["LOOK_" .. Looks.Get(db[cat].look).id])
        if not db[cat].enabled then glow:Hide() return end
        if not glow:IsShown() then
            glow:Attach(anchor, 0, 0)
            glow:Show(state)
        else
            glow:SetState(state)
        end
        glow.textFrame:SetFrameLevel(anchor:GetFrameLevel() + 8)
    end

    page.preview = { apply = apply, glow = glow }
    if swirl then return end -- a bobber is never far or too low: no stamps
    local states = { { "far", L.STATE_FAR }, { "ready", L.STATE_READY }, { "locked", L.STATE_LOCKED } }
    if not ns.PROFESSIONS[cat] then states[3] = nil end -- a chest is never "too low"
    local stamps = W.Stamps(page, states, function() return state end, function(v)
        state = v
        apply()
        if v == "ready" then glow:Flare() end
    end)
    stamps:SetPoint("TOPLEFT", plate, "BOTTOMLEFT", 0, -32)
    stamps:SetPoint("TOPRIGHT", plate, "BOTTOMRIGHT", 0, -32)
    page.stamps = stamps
end

---------------------------------------------------------------------------
-- The Fishing tab's second view: what the pole does, with room. Two buttons
-- under the preview switch it with the glow's view.
---------------------------------------------------------------------------

-- a button that takes the next key pressed (or a side mouse button) as the
-- one key for everything: the game's Interact. Right-click: on no key.
local MOUSE_KEYS = { MiddleButton = "BUTTON3", Button4 = "BUTTON4", Button5 = "BUTTON5" }
local MODIFIERS = { LSHIFT = true, RSHIFT = true, LCTRL = true, RCTRL = true, LALT = true, RALT = true,
    LMETA = true, RMETA = true }
local function Mods()
    return (IsAltKeyDown and IsAltKeyDown() and "ALT-" or "") .. (IsControlKeyDown and IsControlKeyDown() and "CTRL-" or "")
        .. (IsShiftKeyDown and IsShiftKeyDown() and "SHIFT-" or "")
end

local function KeyButton(parent)
    local OneKey = ns.OneKey
    local b = W.Button(parent, "", 150, function() end)
    b:SetHeight(24)
    b:RegisterForClicks("AnyUp")
    local waiting = false
    local function Paint()
        b.text:SetText(waiting and L.KEY_PRESS or OneKey.KeyText() or L.KEY_NONE)
    end
    b.Paint = Paint
    local function Stop()
        waiting = false
        b:EnableKeyboard(false)
        b:SetScript("OnKeyDown", nil)
        Paint()
    end
    local function Take(key)
        Stop()
        OneKey.Bind(key)
        Paint()
    end
    b:SetScript("OnClick", function(_, mouse)
        W.Click()
        if waiting then
            if MOUSE_KEYS[mouse] then Take(Mods() .. MOUSE_KEYS[mouse]) else Stop() end
            return
        end
        if mouse == "RightButton" then
            OneKey.Unbind()
            Paint()
            return
        end
        if mouse ~= "LeftButton" then return end
        waiting = true
        b:EnableKeyboard(true)
        if b.SetPropagateKeyboardInput then b:SetPropagateKeyboardInput(false) end
        b:SetScript("OnKeyDown", function(_, key)
            if key == "ESCAPE" then Stop() return end
            if MODIFIERS[key] then return end
            Take(Mods() .. key)
        end)
        Paint()
    end)
    b:SetScript("OnHide", function() if waiting then Stop() end end)
    W.Tooltip(b, L.ONE_KEY_KEY, L.ONE_KEY_KEY_TIP)
    -- keys changed elsewhere (the game's Key Bindings) show here too
    local watch = CreateFrame("Frame", nil, b)
    pcall(watch.RegisterEvent, watch, "UPDATE_BINDINGS")
    watch:SetScript("OnEvent", function() if not waiting then Paint() end end)
    Paint()
    return b
end

local function BuildPoleView(page, cfg, setter)
    local pole = CreateFrame("Frame", nil, page)
    pole:SetAllPoints(page)
    pole:Hide()
    page.poleView = pole

    local buttons = {}
    local function Show(which)
        page.glowView:SetShown(which == "glow")
        pole:SetShown(which == "pole")
        for _, b in ipairs(buttons) do b.Paint() end
    end
    local function ViewButton(label, which, x)
        local b = W.Button(page, label, 101, function() Show(which) end)
        b:SetPoint("TOPLEFT", 6 + x, -326)
        local lit = W.Tex(b, "f_tab_glow", "ARTWORK", 1)
        lit:SetPoint("TOPLEFT", 2, -2)
        lit:SetPoint("BOTTOMRIGHT", -2, 2)
        function b.Paint()
            local on = (which == "pole") == pole:IsShown()
            local r, g, bb = unpack(W.accent)
            lit:SetVertexColor(r, g, bb, on and 0.45 or 0)
            local c = on and W.GOLD or W.INK_SOFT
            b.text:SetTextColor(c[1], c[2], c[3])
        end
        buttons[#buttons + 1] = b
        return b
    end
    page.viewGlow = ViewButton(L.FISH_VIEW_GLOW, "glow", 0)
    page.viewPole = ViewButton(L.CARD_SPLASH, "pole", 105)
    page:HookScript("OnShow", function() for _, b in ipairs(buttons) do b.Paint() end end)
    W.OnAccent(function() for _, b in ipairs(buttons) do b.Paint() end end)

    -- four cards, 18 apart (from the last row of one to the next title), the
    -- last row ending at -410 as on the Glow and sound view
    -- hear the splash (Core/FishSound.lua): Off, Balanced or Fishing only
    local hear = W.Section(pole, L.CARD_HEAR, 300, 64)
    hear:SetPoint("TOPLEFT", 236, -2)
    page.splash = hear:Add(W.Selector(hear, L.SPLASH_MODE, ns.FishSound.MODES,
        function(v) return L["SPLASH_" .. v] end,
        function() return cfg().splash and (cfg().splashMode or "focus") or "off" end,
        function(v)
            if v == "off" then
                ns.SetCat("fish", "splash", false)
            else
                ns.SetCat("fish", "splashMode", v)
                if not cfg().splash then ns.SetCat("fish", "splash", true) end
            end
        end, 0, { boxWidth = 150 }), 30)
    W.Tooltip(page.splash.well, L.SPLASH, L.SPLASH_TIP)

    -- cast and loot: double right-click (Core/EasyCast.lua), the one key
    -- (Core/OneKey.lua) and which key that is
    local cast = W.Section(pole, L.CARD_CAST, 300, 122)
    cast:SetPoint("TOPLEFT", 236, -76)
    page.easyCast = cast:Add(W.Check(cast, L.EASY_CAST, L.EASY_CAST_TIP, function() return cfg().easyCast end,
        setter("easyCast")), 26)
    page.oneKey = cast:Add(W.Check(cast, L.ONE_KEY, L.ONE_KEY_TIP, function() return cfg().oneKey end,
        setter("oneKey")), 26)
    local row = CreateFrame("Frame", nil, cast)
    row:SetHeight(28)
    cast:Add(row, 34)
    local label = W.Text(row, 12, W.INK)
    label:SetPoint("LEFT", 0, 0)
    label:SetPoint("RIGHT", row, "RIGHT", -156, 0)
    label:SetText(L.ONE_KEY_KEY)
    page.keyButton = KeyButton(row)
    page.keyButton:SetPoint("RIGHT", 0, 0)
    pole:SetScript("OnShow", function() page.keyButton.Paint() end)

    -- the lure: put on with the key, and the word when it runs out (Core/Lure.lua)
    local lure = W.Section(pole, L.CARD_LURE, 300, 88)
    lure:SetPoint("TOPLEFT", 236, -204)
    page.oneKeyLure = lure:Add(W.Check(lure, L.ONE_KEY_LURE, L.ONE_KEY_LURE_TIP,
        function() return cfg().oneKeyLure ~= false end, setter("oneKeyLure")), 26)
    page.lureAlert = lure:Add(W.Check(lure, L.ALERT_LURE, L.ALERT_LURE_TIP,
        function() return ns.db.alert.lure ~= false end, function(v) ns.SetAlert("lure", v) end), 26)

    -- your weapon: the swap button (UI/SwapButton.lua) and the weapon back
    -- on by itself when you're done fishing (Core/Swap.lua)
    local weapon = W.Section(pole, L.CARD_WEAPON, 300, 114)
    weapon:SetPoint("TOPLEFT", 236, -300)
    -- the window of your weapon and pole: a big button in the left column,
    -- under the two views and seen on both, with a weapon's icon
    local open = W.Button(page, "", 206, function() ns.SwapWindow.Toggle() end)
    open:SetHeight(44)
    open:SetPoint("TOPLEFT", page, "TOPLEFT", 6, -358)
    local icon = open:CreateTexture(nil, "ARTWORK", nil, 2)
    icon:SetSize(30, 30)
    icon:SetPoint("LEFT", 9, 0)
    icon:SetTexture("Interface\\Icons\\INV_Sword_04")
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    W.Round(icon) -- round: no corner past the ring
    local ring = W.Tex(open, "f_navring", "OVERLAY")
    ring:SetSize(40, 40)
    ring:SetPoint("CENTER", icon, "CENTER", 0, 0)
    open.text:ClearAllPoints()
    open.text:SetPoint("TOPLEFT", icon, "TOPRIGHT", 9, -1)
    open.text:SetPoint("RIGHT", -8, 0)
    open.text:SetJustifyH("LEFT")
    open.text:SetFont(W.TITLE_FONT, 15, "")
    open.text:SetText(L.SW_BUTTON)
    if open.text.SetWordWrap then open.text:SetWordWrap(false) end
    open.text:SetTextColor(unpack(W.GOLD))
    local hint = W.Text(open, 11, W.INK_SOFT)
    hint:SetPoint("BOTTOMLEFT", icon, "BOTTOMRIGHT", 9, 1)
    hint:SetPoint("RIGHT", -8, 0)
    hint:SetJustifyH("LEFT")
    hint:SetText(L.SW_OPEN)
    -- W.Button moves its label on press: the two lines stay put
    open:SetScript("OnMouseDown", nil)
    open:SetScript("OnMouseUp", nil)
    W.Tooltip(open, L.SW_TITLE, L.SW_OPEN_TIP)
    page.swapWindow = open
    page.swapButton = weapon:Add(W.Selector(weapon, L.SWAP_BUTTON, ns.Swap.BUTTON_MODES,
        function(v) return L["SWAPBTN_" .. v] end, function() return cfg().swapButton or "carry" end,
        setter("swapButton"), 0, { boxWidth = 164 }), 28)
    W.Tooltip(page.swapButton.well, L.SWAP_BUTTON, L.SWAP_BUTTON_TIP)
    -- the button itself, small and live, before its label: as it looks on
    -- screen (greyed while hidden); a click shows or hides it
    local mini = CreateFrame("Button", nil, page.swapButton)
    mini:SetSize(22, 22)
    mini:SetPoint("LEFT", 2, 0)
    local mIcon = mini:CreateTexture(nil, "ARTWORK")
    mIcon:SetAllPoints()
    mIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local mLit = mini:CreateTexture(nil, "HIGHLIGHT")
    mLit:SetAllPoints(mIcon)
    mLit:SetColorTexture(1, 0.9, 0.7, 0.2)
    W.Round(mIcon, mLit)
    local mRing = W.Tex(mini, "f_navring", "OVERLAY")
    mRing:SetSize(29, 29)
    mRing:SetPoint("CENTER", 0, 0)
    page.swapButton.label:ClearAllPoints()
    page.swapButton.label:SetPoint("LEFT", mini, "RIGHT", 8, 0)
    function mini.Paint()
        local hidden = (cfg().swapButton or "carry") == "off"
        local tex = ns.SwapButton and ns.SwapButton.icon and ns.SwapButton.icon:GetTexture()
        mIcon:SetTexture(tex or "Interface\\Icons\\INV_Fishingpole_02")
        if mIcon.SetDesaturated then mIcon:SetDesaturated(hidden) end
        mIcon:SetAlpha(hidden and 0.5 or 1)
        mRing:SetAlpha(hidden and 0.6 or 1)
    end
    mini:SetScript("OnClick", function()
        local hidden = (cfg().swapButton or "carry") == "off"
        ns.SetCat("fish", "swapButton", hidden and "carry" or "off")
        page.swapButton:Refresh()
        PlaySound(SOUNDKIT and SOUNDKIT.U_CHAT_SCROLL_BUTTON or 1115)
    end)
    W.Tooltip(mini, L.SWAP_BUTTON, L.SWAP_MINI_TIP)
    page.swapMini = mini
    pole:HookScript("OnShow", mini.Paint)
    ns.On("Swap", mini.Paint)
    ns.On("Changed", function(key)
        if key == "*" or key == "fish.swapButton" then mini.Paint() end
    end)
    page.weaponBack = weapon:Add(W.Selector(weapon, L.WEAPON_BACK, ns.Swap.BACK_MODES,
        function(v) return L["BACK_" .. v] end, function() return cfg().weaponBack or "combat" end,
        setter("weaponBack"), 0, { boxWidth = 180 }), 28)
    W.Tooltip(page.weaponBack.well, L.WEAPON_BACK, L.WEAPON_BACK_TIP)
    -- also some seconds after you last fished: the box, and how long on its right
    page.weaponIdle = weapon:Add(W.Check(weapon, L.WEAPON_IDLE, L.WEAPON_IDLE_TIP,
        function() return cfg().weaponIdle end, setter("weaponIdle")), 28)
    page.weaponIdleSecs = W.Selector(page.weaponIdle, "", ns.Swap.IDLE_SECONDS,
        function(v) return L.SECONDS:format(v) end, function() return cfg().weaponIdleSecs or 15 end,
        setter("weaponIdleSecs"), 0, { boxWidth = 110 })
    page.weaponIdleSecs:SetWidth(110)
    page.weaponIdleSecs:SetPoint("RIGHT", page.weaponIdle, "RIGHT", 0, 0)
    page.weaponIdle.text:SetPoint("RIGHT", page.weaponIdle, "RIGHT", -116, 0) -- its label stops before the seconds
    W.Tooltip(page.weaponIdleSecs.well, L.WEAPON_IDLE, L.WEAPON_IDLE_TIP)
    Show("glow")
end

local function BuildCategoryPage(page, cat)
    BuildPlate(page, cat)
    local cfg = function() return ns.db[cat] end
    local function setter(key) return function(v) ns.SetCat(cat, key, v) end end
    -- the bobber's tab: the glow and its sound in one view, the pole in another
    local fish = cat == "fish"
    local host = page
    if fish then
        host = CreateFrame("Frame", nil, page)
        host:SetAllPoints(page)
        page.glowView = host
    end

    local glow = W.Section(host, L.CARD_GLOW, 300, 288)
    glow:SetPoint("TOPLEFT", 236, -2)
    glow:Add(W.Check(glow, L.GLOW_ON, L.GLOW_ON_TIP, function() return cfg().enabled end, setter("enabled")), 28)
    glow:Add(W.ColorRow(glow, L.COLOR, L.COLOR_TIP, function() return cfg().color end, function(r, g, b)
        ns.SetCat(cat, "color", { r = r, g = g, b = b })
    end), 44)
    -- the bobber's card has one slider more (its height) for the beam's check:
    -- its sliders sit closer to keep clear of the sound card
    -- down to 0%: no glow at all, the node (or the bobber) as the game shows it
    page.intensity = glow:Add(W.Slider(glow, L.INTENSITY, 0, 3, 0.1, function() return cfg().intensity end,
        setter("intensity"), Pct), fish and 40 or 42)
    glow:Add(W.Slider(glow, L.SIZE, 0.5, 2, 0.05, function() return cfg().size end, setter("size"), Pct), fish and 40 or 44)
    glow:Add(W.Slider(glow, L.GLOW_TIME, 0, 60, 1, function() return cfg().glowTime or 0 end, setter("glowTime"),
        function(v) return v == 0 and L.GLOW_TIME_ALWAYS or L.SECONDS:format(v) end, L.GLOW_TIME_TIP), fish and 40 or 44)
    glow:Add(W.Check(glow, L.PULSE, L.PULSE_TIP, function() return cfg().pulse end, setter("pulse")), 26)
    if fish then
        -- the swirl's height over the water instead of a column of light
        page.height = glow:Add(W.Slider(glow, L.FISH_HEIGHT, -140, 40, 1, function() return cfg().height or -60 end,
            setter("height"), nil, L.FISH_HEIGHT_TIP), 44)
    else
        page.beam = glow:Add(W.Check(glow, L.BEAM, L.BEAM_TIP, function() return cfg().beam end, setter("beam")), 26)
    end

    if fish then BuildPoleView(page, cfg, setter) end

    local sound = W.Section(host, L.CARD_SOUND, 300, 130)
    sound:SetPoint("TOPLEFT", 236, -296)
    sound:Add(W.Check(sound, L.SOUND_ON, L.SOUND_ON_TIP, function() return cfg().soundOn end, setter("soundOn")), 28)
    local sel = sound:Add(W.Selector(sound, L.SOUND, Sounds.LIST, function(k) return L["SND_" .. k] end,
        function() return cfg().sound end, function(v)
            ns.SetCat(cat, "sound", v)
            Sounds.Play(v, cfg().volume, ns.db.channel, true)
        end, 72), 30)
    page.soundSel = sel
    local play = W.Button(sel, L.TEST, 66, function() Sounds.PlayCategory(cat, true) end)
    play:SetPoint("RIGHT", 0, 0)
    play:SetHeight(24)
    sound:Add(W.Selector(sound, L.VOLUME, Sounds.VOLUMES, function(v) return L["VOL_" .. v] end,
        function() return cfg().volume end, function(v)
            ns.SetCat(cat, "volume", v)
            Sounds.Play(cfg().sound, v, ns.db.channel, true)
        end, 72), 30)
end

---------------------------------------------------------------------------
-- General page
---------------------------------------------------------------------------

local function BuildGeneralPage(page)
    local function get(key) return function() return ns.db[key] end end
    local function set(key) return function(v) ns.Set(key, v) end end

    local number = W.Section(page, L.CARD_NUMBER, 256, 186)
    number:SetPoint("TOPLEFT", 6, -2)
    number:Add(W.Check(number, L.SHOW_NUMBER, L.SHOW_NUMBER_TIP, get("showNumber"), set("showNumber")), 26)
    number:Add(W.Check(number, L.SHOW_MINE, L.SHOW_MINE_TIP, get("showMine"), set("showMine")), 26)
    number:Add(W.Slider(number, L.NUMBER_SIZE, 14, 44, 1, get("numberSize"), set("numberSize")), 48)
    number:Add(W.Check(number, L.ONLY_KNOWN, L.ONLY_KNOWN_TIP, get("onlyKnown"), set("onlyKnown")), 26)
    page.rare = number:Add(W.Check(number, L.RARE, L.RARE_TIP, get("rare"), set("rare")), 26)

    local sounds = W.Section(page, L.CARD_SOUNDS_GENERAL, 256, 90)
    sounds:SetPoint("TOPLEFT", 6, -196)
    sounds:Add(W.Selector(sounds, L.CHANNEL, Sounds.CHANNELS, function(c) return L["CH_" .. c] end,
        get("channel"), set("channel")), 30)
    sounds:Add(W.Check(sounds, L.SOUND_READY, L.SOUND_READY_TIP, get("soundOnReady"), set("soundOnReady")), 26)

    local legend = W.Section(page, L.CARD_LEGEND, 256, 120)
    legend:SetPoint("TOPLEFT", 6, -296)
    local items = {
        { { 1, 0.15, 0.12 }, L.LEG_RED }, { { 1, 0.5, 0.1 }, L.LEG_ORANGE }, { { 1, 1, 0 }, L.LEG_YELLOW },
        { { 0.25, 1, 0.25 }, L.LEG_GREEN }, { { 0.6, 0.6, 0.6 }, L.LEG_GREY },
    }
    for i, item in ipairs(items) do
        local col, row = (i - 1) % 2, math.floor((i - 1) / 2)
        local dab = W.Tex(legend, "f_gem", "ARTWORK")
        dab:SetSize(16, 16)
        dab:SetPoint("TOPLEFT", 2 + col * 126, -32 - row * 19)
        dab:SetVertexColor(item[1][1], item[1][2], item[1][3], 0.95)
        local t = W.Text(legend, 11)
        t:SetPoint("LEFT", dab, "RIGHT", 4, 0)
        t:SetText(item[2])
    end
    local q = W.Text(legend, 14, { 1, 0.82, 0.2 }, W.TITLE_FONT)
    q:SetPoint("TOPLEFT", 130, -68)
    q:SetText("?")
    local qt = W.Text(legend, 10, W.INK_SOFT)
    qt:SetPoint("TOPLEFT", q, "TOPRIGHT", 6, 1)
    qt:SetWidth(112)
    qt:SetText(L.LEG_GOLD)

    local behaviour = W.Section(page, L.CARD_BEHAVIOUR, 256, 238)
    behaviour:SetPoint("TOPLEFT", 280, -2)
    behaviour:Add(W.Check(behaviour, L.DIM_FAR, L.DIM_FAR_TIP, get("dimFar"), set("dimFar")), 26)
    behaviour:Add(W.Check(behaviour, L.GREY_LOCKED, L.GREY_LOCKED_TIP, get("greyLocked"), set("greyLocked")), 26)
    behaviour:Add(W.Slider(behaviour, L.HEIGHT, -140, 60, 1, get("height"), set("height"), nil, L.HEIGHT_TIP), 48)
    behaviour:Add(W.Check(behaviour, L.KEEP_INTERACT, L.KEEP_INTERACT_TIP, get("keepInteract"), set("keepInteract")), 26)
    behaviour:Add(W.Check(behaviour, L.KEEP_ON_NODE, L.KEEP_ON_NODE_TIP, get("keepOnNode"), set("keepOnNode")), 26)
    behaviour:Add(W.Check(behaviour, L.TRACK_SWITCH, L.TRACK_SWITCH_TIP, get("trackSwitch"), set("trackSwitch")), 26)
    -- the database's spots: one switch for the maps and the arrow (also on the
    -- Map page's options, its filters and the Arrow tab)
    page.database = behaviour:Add(W.Check(behaviour, L.MAP_DATABASE, L.MAP_DATABASE_TIP,
        function() return ns.db.map.database end, function(v) ns.SetMap("database", v) end), 26)

    local status = W.Section(page, L.CARD_STATUS, 256, 178)
    status:SetPoint("TOPLEFT", 280, -248)
    local lines = W.Text(status, 11)
    lines:SetPoint("TOPLEFT", 2, -30)
    lines:SetPoint("RIGHT", 0, 0)
    lines:SetJustifyV("TOP")
    lines:SetSpacing(3)
    local reset = W.Button(status, L.RESET, 120, function()
        ns.Addon.db:ResetProfile()
        ns.Print(L.MSG_RESET)
    end)
    reset:SetPoint("BOTTOMLEFT", 0, 30)
    local forget = W.Button(status, L.FORGET, 120, function()
        wipe(ns.global.learned)
        ns.Print(L.MSG_FORGOT)
        ns.Fire("Learned")
    end)
    forget:SetPoint("BOTTOMRIGHT", 0, 30)
    local debug = W.Check(status, L.DEBUG, L.DEBUG_TIP, get("debug"), set("debug"))
    debug:SetPoint("BOTTOMLEFT", 2, 2)
    debug:SetPoint("RIGHT", 0, 0)

    function page:UpdateStatus()
        local out = {}
        local ok = ns.SoftTarget:InteractKeyOn()
        out[#out + 1] = (ok and "|cff8fdc78" or "|cffff7058") .. (ok and L.STATUS_INTERACT_ON or L.STATUS_INTERACT_OFF) .. "|r"
        if InCombatLockdown() then out[#out + 1] = "|cffffc848" .. L.STATUS_COMBAT .. "|r" end
        out[#out + 1] = L.STATUS_LEARNED:format(Skills.LearnedCount())
        out[#out + 1] = "|cffd8caae" .. L.STATUS_LIMIT .. "|r"
        lines:SetText(table.concat(out, "\n"))
    end
end

---------------------------------------------------------------------------
-- Alert page: the card as it will look, and its settings
---------------------------------------------------------------------------

local function BuildAlertPage(page)
    local s = function() return ns.db.alert end
    local function get(key) return function() return s()[key] end end
    local function set(key) return function(v) ns.SetAlert(key, v) end end

    local sample = ns.Alert.NewCard(page)
    sample:SetPoint("TOPLEFT", -12, 4)
    sample:SetScale(0.92)
    local sampleCat = "ore"
    local function fill()
        local need = SAMPLE[sampleCat]
        sample:Fill({ category = sampleCat, name = SampleName(sampleCat), icon = SampleIcon(sampleCat),
            required = need, skill = need and need + 10, hasProf = need ~= nil, state = "ready" })
    end
    local stamps = W.Stamps(page, {
        { "ore", L.TAB_ore }, { "herb", L.TAB_herb }, { "skin", L.TAB_skin }, { "chest", L.TAB_chest },
    }, function() return sampleCat end, function(v)
        sampleCat = v
        fill()
        sample:Flash()
    end)
    stamps:SetPoint("TOPLEFT", 16, -258)
    stamps:SetSize(206, 22)

    local main = W.Section(page, L.CARD_ALERT, 300, 246)
    main:SetPoint("TOPLEFT", 236, -2)
    main:Add(W.Check(main, L.ALERT_ON, L.ALERT_ON_TIP, get("enabled"), set("enabled")), 28)
    main:Add(W.Slider(main, L.DURATION, 3, 30, 1, get("duration"), set("duration"), function(v) return L.SECONDS:format(v) end), 48)
    main:Add(W.Slider(main, L.SCALE, 0.6, 1.5, 0.05, get("scale"), set("scale"), Pct), 48)
    main:Add(W.Check(main, L.ONLY_CAN, L.ONLY_CAN_TIP, get("onlyCan"), set("onlyCan")), 26)
    main:Add(W.Check(main, L.HIDE_COMBAT, nil, get("hideCombat"), set("hideCombat")), 26)
    main:Add(W.Check(main, L.ALERT_UNLOCK, L.ALERT_UNLOCK_TIP, get("unlock"), set("unlock")), 26)

    local kinds = W.Section(page, L.CARD_ALERT_KINDS, 300, 140)
    kinds:SetPoint("TOPLEFT", 236, -254)
    for _, cat in ipairs(ns.CATEGORIES) do
        kinds:Add(W.Check(kinds, L["CAT_" .. cat], nil, get(cat), set(cat)), 22)
    end
    -- the lure on your fishing pole: a word in the chat (Core/Lure.lua)
    page.lure = kinds:Add(W.Check(kinds, L.ALERT_LURE, L.ALERT_LURE_TIP, get("lure"), set("lure")), 22)

    local move = W.Button(page, L.MOVE, 130, function(self)
        if ns.Alert:IsSampleShown() then
            ns.Alert:Dismiss()
            self.text:SetText(L.MOVE)
        else
            ns.Alert:ShowSample()
            self.text:SetText(L.MOVE_DONE)
        end
    end)
    move:SetPoint("TOPLEFT", 238, -400) -- under the kinds card
    local resetPos = W.Button(page, L.RESET_POS, 130, function() ns.Alert:ResetPosition() end)
    resetPos:SetPoint("LEFT", move, "RIGHT", 12, 0)
    page:SetScript("OnHide", function()
        if ns.Alert:IsSampleShown() then ns.Alert:Dismiss() end
        move.text:SetText(L.MOVE)
    end)

    page.preview = { apply = fill }
end

---------------------------------------------------------------------------
-- Profiles page: which settings this character uses (the shared ones, its
-- own or a named profile), new profiles, copying and deleting
---------------------------------------------------------------------------

local function BuildProfilesPage(page)
    local P = ns.Profiles
    -- the selectors' lists, kept as the same tables and filled again on
    -- each refresh (a profile made, deleted or switched)
    local all, others = {}, {}
    local copyFrom, deleteName
    local function Fill()
        wipe(all)
        for _, n in ipairs(P.List()) do all[#all + 1] = n end
        wipe(others)
        for _, n in ipairs(P.Others()) do others[#others + 1] = n end
        local function valid(n)
            for _, o in ipairs(others) do if o == n then return n end end
            return others[1] or false
        end
        copyFrom, deleteName = valid(copyFrom), valid(deleteName)
    end
    Fill()
    local function nameOf(n) return n and P.Label(n) or L.PROFILE_NONE end
    local selectors = {}
    local function Filled(widget)
        local base = widget.Refresh
        function widget:Refresh()
            Fill()
            base(self)
        end
        selectors[#selectors + 1] = widget
        return widget
    end
    local function note(parent, text)
        local t = W.Text(parent, 10, W.INK_SOFT)
        t:SetJustifyH("LEFT")
        t:SetSpacing(2)
        t:SetText(text)
        return t
    end

    -- left: the profile in use
    local use = W.Section(page, L.CARD_PROFILE, 256, 172)
    use:SetPoint("TOPLEFT", 6, -2)
    local current = W.Text(use, 12)
    current:SetPoint("TOPLEFT", 2, -32)
    current:SetPoint("RIGHT", 0, 0)
    current:SetJustifyH("LEFT")
    if current.SetWordWrap then current:SetWordWrap(false) end
    use.y = -54
    use:Add(W.Check(use, L.PROFILE_PER_CHAR, L.PROFILE_PER_CHAR_TIP, P.IsPerChar, P.PerChar), 30)
    local picker = use:Add(Filled(W.Selector(use, L.PROFILE_USE, all, nameOf, P.Current, P.Use, 0,
        { boxWidth = 170 })), 34)
    W.Tooltip(picker.box, L.PROFILE_USE, L.PROFILE_USE_TIP)
    use:Add(note(use, L.PROFILE_NOTE), 0)

    local new = W.Section(page, L.CARD_PROFILE_NEW, 256, 100)
    new:SetPoint("TOPLEFT", 6, -184)
    local box = CreateFrame("EditBox", nil, new)
    box:SetPoint("TOPLEFT", 2, -32)
    box:SetSize(150, 24)
    box:SetAutoFocus(false)
    box:SetMaxLetters(32)
    box:SetFont(W.CLIENT_FONT, 12, "") -- a name in any alphabet
    box:SetTextColor(unpack(W.INK))
    box:SetTextInsets(8, 8, 0, 0)
    W.NineSlice(box, "f_inset", 128, 24, 9, "BACKGROUND", 0)
    local hint = W.Text(box, 11, W.INK_SOFT)
    hint:SetPoint("LEFT", 8, 0)
    hint:SetText(L.PROFILE_NEW_HINT)
    local function create()
        local n = strtrim(box:GetText() or "")
        box:ClearFocus()
        if n == "" then return end
        box:SetText("")
        P.Use(n)
    end
    box:SetScript("OnTextChanged", function(self) hint:SetShown((self:GetText() or "") == "") end)
    box:SetScript("OnEnterPressed", create)
    box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    local make = W.Button(new, L.PROFILE_CREATE, 96, create)
    make:SetPoint("LEFT", box, "RIGHT", 8, 0)
    local newNote = note(new, L.PROFILE_NEW_NOTE)
    newNote:SetPoint("TOPLEFT", 2, -64)
    newNote:SetPoint("RIGHT", 0, 0)

    -- right: copying, deleting, back to the defaults
    local copy = W.Section(page, L.CARD_PROFILE_COPY, 256, 104)
    copy:SetPoint("TOPLEFT", 280, -2)
    copy:Add(Filled(W.Selector(copy, L.PROFILE_FROM, others, nameOf, function() return copyFrom end,
        function(v) copyFrom = v W.RefreshAll() end, 0, { boxWidth = 170 })), 34)
    local copyButton = W.Button(copy, L.PROFILE_COPY, 120, function()
        local from = copyFrom
        if not from then return end
        W.Confirm(L.PROFILE_COPY_CONFIRM:format(P.Label(from), P.Label(P.Current())), function() P.CopyFrom(from) end)
    end)
    copyButton:SetPoint("TOPRIGHT", 0, -66)

    local delete = W.Section(page, L.CARD_PROFILE_DELETE, 256, 104)
    delete:SetPoint("TOPLEFT", 280, -116)
    delete:Add(Filled(W.Selector(delete, L.PROFILE_WHICH, others, nameOf, function() return deleteName end,
        function(v) deleteName = v W.RefreshAll() end, 0, { boxWidth = 170 })), 34)
    local deleteButton = W.Button(delete, L.PROFILE_DELETE, 120, function()
        local name = deleteName
        if not name then return end
        W.Confirm(L.PROFILE_DELETE_CONFIRM:format(P.Label(name)), function() P.Delete(name) end)
    end)
    deleteButton:SetPoint("TOPRIGHT", 0, -66)

    local reset = W.Section(page, L.CARD_PROFILE_RESET, 256, 104)
    reset:SetPoint("TOPLEFT", 280, -230)
    local resetNote = note(reset, L.PROFILE_RESET_NOTE)
    resetNote:SetPoint("TOPLEFT", 2, -32)
    resetNote:SetPoint("RIGHT", 0, 0)
    local resetButton = W.Button(reset, L.RESET, 120, function()
        W.Confirm(L.PROFILE_RESET_CONFIRM:format(P.Label(P.Current())), function()
            ns.Addon.db:ResetProfile()
            ns.Print(L.MSG_RESET)
        end)
    end)
    resetButton:SetPoint("TOPRIGHT", 0, -70)

    function page:UpdateStatus()
        current:SetText(L.PROFILE_CURRENT:format("|cffffd27f" .. P.Label(P.Current()) .. "|r"))
        for _, s in ipairs(selectors) do s:Refresh() end
    end
end

---------------------------------------------------------------------------
-- About page: what the addon does, its commands, the recommended addon by
-- the same author (KullThranUI) and the credits
---------------------------------------------------------------------------

local KUI_LINKS = {
    { "ABOUT_LINK_WEB", "https://kullthranui.com/" },
    { "ABOUT_LINK_CF", "https://www.curseforge.com/wow/addons/kullthranui-forever" },
    { "ABOUT_LINK_DISCORD", "https://discord.gg/cqAVWpeVvd" },
}

local function IsLoaded(name)
    local loaded = C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
    if not loaded then return false end
    local ok, result = pcall(loaded, name)
    return ok and result and true or false
end

local function BuildAboutPage(page)
    -- left: the addon
    local emblem = W.Tex(page, "emblem", "ARTWORK")
    emblem:SetSize(46, 46)
    emblem:SetPoint("TOPLEFT", 2, 0)
    local name = W.Text(page, 22, W.INK, W.TITLE_FONT)
    name:SetPoint("TOPLEFT", emblem, "TOPRIGHT", 8, -4)
    name:SetText(L.TITLE)
    local by = W.Text(page, 11, W.INK_SOFT)
    by:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 1, -2)
    by:SetText(L.ABOUT_BY:format(ns.VERSION))

    local what = W.Section(page, L.ABOUT_WHAT, 250, 210)
    what:SetPoint("TOPLEFT", 6, -58)
    local y = -30
    for i = 1, 5 do
        local dot = W.Tex(what, "f_gem", "ARTWORK")
        dot:SetSize(9, 9)
        dot:SetPoint("TOPLEFT", 2, y - 3)
        W.OnAccent(function() dot:SetVertexColor(W.AccentInk(0.8)) end)
        local t = W.Text(what, 11)
        t:SetPoint("TOPLEFT", 16, y)
        t:SetWidth(232)
        t:SetSpacing(2)
        t:SetText(L["ABOUT_" .. i])
        local h = t:GetStringHeight()
        y = y - math.max(type(h) == "number" and h or 13, 13) - 8
    end

    -- the commands sit on the page's bottom, clear of the frame, as tall as
    -- their lines (the bullets above end some way over them)
    local commands = W.Section(page, L.ABOUT_COMMANDS, 250, 100)
    commands:SetPoint("BOTTOMLEFT", page, "BOTTOMLEFT", 6, 12)
    local cmds = W.Text(commands, 11)
    cmds:SetPoint("TOPLEFT", 2, -28)
    cmds:SetWidth(248)
    cmds:SetSpacing(2)
    cmds:SetText(L.ABOUT_CMDS)
    local ch = cmds:GetStringHeight()
    commands:SetHeight(28 + math.max(type(ch) == "number" and ch or 0, 7 * 13))
    page.commands = commands

    -- right: KullThranUI, by the same author
    local kui = W.Section(page, L.ABOUT_RECOMMENDED, 262, 270)
    kui:SetPoint("TOPLEFT", 276, -2)
    local logo = W.Tex(kui, "kullthranui", "ARTWORK")
    logo:SetSize(64, 64)
    logo:SetPoint("TOPLEFT", 0, -30)
    local kname = W.Text(kui, 20, W.INK, W.TITLE_FONT)
    kname:SetPoint("TOPLEFT", logo, "TOPRIGHT", 10, -10)
    kname:SetText("KullThranUI")
    local from = W.Text(kui, 11, W.INK_SOFT)
    from:SetPoint("TOPLEFT", kname, "BOTTOMLEFT", 1, -3)
    from:SetText(L.ABOUT_KUI_FROM)
    local desc = W.Text(kui, 11)
    desc:SetPoint("TOPLEFT", logo, "BOTTOMLEFT", 0, -8)
    desc:SetWidth(258)
    desc:SetSpacing(2)
    desc:SetText(L.ABOUT_KUI_TEXT)
    local status = W.Text(kui, 11)
    status:SetPoint("TOPLEFT", desc, "BOTTOMLEFT", 0, -8)
    status:SetWidth(258)
    local links = CreateFrame("Frame", nil, kui)
    links:SetPoint("TOPLEFT", status, "BOTTOMLEFT", 0, -8)
    links:SetSize(258, #KUI_LINKS * 28)
    for i, link in ipairs(KUI_LINKS) do
        local row = W.Link(links, L[link[1]], link[2], L.ABOUT_LINK_TIP)
        row:SetPoint("TOPLEFT", 0, -(i - 1) * 28)
        row:SetPoint("RIGHT", 0, 0)
    end

    local credits = W.Section(page, L.ABOUT_CREDITS, 262, 90)
    credits:SetPoint("TOPLEFT", 276, -300)
    local ct = W.Text(credits, 10, W.INK_SOFT)
    ct:SetPoint("TOPLEFT", 2, -30)
    ct:SetWidth(258)
    ct:SetSpacing(2)
    ct:SetText(L.ABOUT_CREDITS_TEXT)

    function page:UpdateStatus()
        if IsLoaded("KullThranUI") then
            status:SetText("|cff8fdc78" .. L.ABOUT_KUI_ON .. "|r")
        else
            status:SetText("|cffffc848" .. L.ABOUT_KUI_OFF .. "|r")
        end
    end
end

---------------------------------------------------------------------------
-- Frame
---------------------------------------------------------------------------

local function SelectTab(id)
    current = id
    ns.db.lastTab = id
    for tid, page in pairs(pages) do page:SetShown(tid == id) end
    W.SetAccent(AccentFor(id))
    for _, tab in pairs(tabs) do tab:Paint() end
    local page = pages[id]
    if page.preview then page.preview.apply() end
    if page.UpdateStatus then page:UpdateStatus() end
end

-- an iron plaque; the open one is lit with its colour and sits proud
local function BuildTab(parent, id, index)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(162, TAB_H)
    b:SetPoint("TOPLEFT", 22, -TAB_TOP - (index - 1) * TAB_STEP)
    local paper = W.Tex(b, "f_tab", "BACKGROUND", 0)
    paper:SetAllPoints()
    local wash = W.Tex(b, "f_tab_glow", "BACKGROUND", 1)
    wash:SetAllPoints()
    local icon = b:CreateTexture(nil, "ARTWORK")
    icon:SetSize(22, 22)
    icon:SetPoint("LEFT", 14, 0)
    icon:SetTexture(ICONS[id])
    if id ~= "general" then icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
    local text = W.Text(b, 15, W.INK, W.TITLE_FONT)
    text:SetPoint("LEFT", icon, "RIGHT", 8, 0)
    text:SetText(L["TAB_" .. id])
    text:SetShadowColor(0, 0, 0, 1)
    text:SetShadowOffset(1, -1)
    local hover = false
    function b:Paint()
        local on = current == id
        local r, g, bb = AccentFor(id)
        wash:SetVertexColor(r, g, bb, on and 0.42 or (hover and 0.16 or 0))
        local k = on and 1 or (hover and 0.92 or 0.78)
        paper:SetVertexColor(k, k, k)
        text:SetTextColor(unpack((on or hover) and W.INK or W.INK_SOFT))
        icon:SetDesaturated(not on and not hover)
        icon:SetAlpha(on and 1 or 0.75)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", on and 26 or 20, -TAB_TOP - (index - 1) * TAB_STEP)
    end
    b:SetScript("OnEnter", function() hover = true b:Paint() end)
    b:SetScript("OnLeave", function() hover = false b:Paint() end)
    b:SetScript("OnClick", function()
        if current ~= id then
            PlaySound(SOUNDKIT and SOUNDKIT.IG_ABILITY_PAGE_TURN or 836)
            SelectTab(id)
        end
    end)
    tabs[id] = b
end

local function SavePosition(f)
    local point, _, rel, x, y = f:GetPoint(1)
    ns.db.window = { point = point, rel = rel, x = x, y = y }
end

---------------------------------------------------------------------------
-- Window scale, the way KullThranUI does it: the window keeps one size and is
-- zoomed, 50-150 % in 5 % steps, never past 95 % of the screen. A change
-- glides for 0.15 s and the window's centre stays where it is.
---------------------------------------------------------------------------

local SCALE_MIN, SCALE_MAX, SCALE_STEP = 0.5, 1.5, 0.05
local BASE_SCALE = 1.38 -- the window's 100 %: the art is drawn at this size
local SCREEN_FIT = 0.95
local GLIDE = 0.15

local function SnapScale(v)
    v = tonumber(v) or 1
    v = math.floor(v / SCALE_STEP + 0.5) * SCALE_STEP
    return math.max(SCALE_MIN, math.min(SCALE_MAX, v))
end
Window.SnapScale = SnapScale

local function TargetScale(user)
    local scale = SnapScale(user) * BASE_SCALE
    local sw, sh = UIParent:GetWidth(), UIParent:GetHeight()
    if type(sw) == "number" and type(sh) == "number" and sw > 0 and sh > 0 then
        scale = math.min(scale, sw * SCREEN_FIT / WIDTH, sh * SCREEN_FIT / HEIGHT)
    end
    return scale
end

local function PlaceAtScale(f, scale, sx, sy)
    f:SetScale(scale)
    if sx and sy then
        f:ClearAllPoints()
        f:SetPoint("CENTER", UIParent, "BOTTOMLEFT", sx / scale, sy / scale)
    end
end

-- Where the window's centre (cx, cy, in UIParent's units) goes as its scale
-- goes from `from` to `to`, zoomed about the point px, py: that point stays
-- where it is. With no point, the centre stays.
local function ScaledCenter(cx, cy, from, to, px, py)
    if not (cx and cy and px and py) or not from or from <= 0 then return cx, cy end
    local k = to / from
    return px + (cx - px) * k, py + (cy - py) * k
end
Window.ScaledCenter = ScaledCenter

-- the mouse, in UIParent's units
local function CursorPoint()
    if not GetCursorPosition then return nil end
    local x, y = GetCursorPosition()
    local s = UIParent:GetEffectiveScale()
    if type(x) ~= "number" or type(y) ~= "number" or not s or s <= 0 then return nil end
    return x / s, y / s
end

local glider
-- px, py: a point (UIParent's units) to zoom about, kept still; else the centre
function Window:SetScale(user, animate, px, py)
    user = SnapScale(user)
    ns.db.windowScale = user
    if not frame then return end
    local f = frame
    local target = TargetScale(user)
    local from = f:GetScale() or target
    local cx, cy = f:GetCenter()
    local sx, sy = cx and cx * from, cy and cy * from
    if glider then glider:SetScript("OnUpdate", nil) end
    if not animate or math.abs(from - target) < 0.0005 then
        PlaceAtScale(f, target, ScaledCenter(sx, sy, from, target, px, py))
        if sx then SavePosition(f) end
        return
    end
    glider = glider or CreateFrame("Frame", nil, f)
    local elapsedTotal = 0
    glider:SetScript("OnUpdate", function(self, elapsed)
        elapsedTotal = elapsedTotal + elapsed
        local t = math.min(1, elapsedTotal / GLIDE)
        local eased = 1 - (1 - t) * (1 - t)
        local scale = from + (target - from) * eased
        PlaceAtScale(f, scale, ScaledCenter(sx, sy, from, scale, px, py))
        if t >= 1 then
            self:SetScript("OnUpdate", nil)
            if sx then SavePosition(f) end
        end
    end)
end

-- "Window size  [ruler]  100%" in the margin under the tabs. Dragging zooms
-- the window as it goes, about the mouse, so the ruler stays under it (zoomed
-- about its centre, the window ran off from under the mouse, and only on
-- release); the mouse wheel steps one notch, also about the mouse; the
-- percentage can be typed (Enter applies, about the window's centre).
local function BuildScaleControl(f)
    local minP = math.floor(SCALE_MIN * 100 + 0.5)
    local maxP = math.floor(SCALE_MAX * 100 + 0.5)
    local stepP = math.floor(SCALE_STEP * 100 + 0.5)

    local caption = W.Text(f, 11, W.INK_SOFT)
    -- (under the last tab, which ends 88 up from the bottom)
    caption:SetPoint("BOTTOMLEFT", 30, 68)
    caption:SetText(L.WINDOW_SCALE)

    local s = CreateFrame("Slider", nil, f)
    s:SetOrientation("HORIZONTAL")
    s:SetSize(100, 20)
    s:SetPoint("BOTTOMLEFT", 28, 46)
    s:SetMinMaxValues(minP, maxP)
    s:SetValueStep(stepP)
    if s.SetObeyStepOnDrag then s:SetObeyStepOnDrag(true) end
    s:EnableMouseWheel(true)
    local fillTo = W.SliderTrack(s, 18)

    local value = CreateFrame("EditBox", nil, f)
    value:SetSize(44, 20)
    value:SetPoint("LEFT", s, "RIGHT", 8, 0)
    value:SetFont(W.FONT, 11, "")
    value:SetTextColor(unpack(W.INK))
    value:SetJustifyH("RIGHT")
    value:SetTextInsets(2, 5, 0, 0)
    value:SetAutoFocus(false)
    value:SetMaxLetters(5)
    W.NineSlice(value, "f_inset", 128, 24, 7, "BACKGROUND", 0)

    local syncing, dragging
    local function Paint(v)
        fillTo((v - minP) / (maxP - minP))
        if not value:HasFocus() then value:SetText(("%d%%"):format(v)) end
    end
    local function Sync()
        local v = math.floor(SnapScale(ns.db.windowScale) * 100 + 0.5)
        syncing = true
        s:SetValue(v)
        syncing = false
        Paint(v)
    end
    local wheeling
    s:SetScript("OnValueChanged", function(_, v)
        Paint(math.floor(v + 0.5))
        if syncing then return end
        -- the button held counts too, in case the game skipped OnMouseDown
        local held = not wheeling and IsMouseButtonDown and IsMouseButtonDown("LeftButton")
        if dragging or held then
            -- at once and about the mouse: the ruler doesn't move under it,
            -- so the value it reads doesn't change as the window grows
            Window:SetScale(v / 100, false, CursorPoint())
            return
        end
        if wheeling then
            Window:SetScale(v / 100, true, CursorPoint())
        else
            Window:SetScale(v / 100, true)
        end
        Sync()
    end)
    s:SetScript("OnMouseDown", function()
        dragging = true
        -- held to the screen, a window pushed back from its edge would move
        -- the ruler under the mouse; it is held again on release
        f:SetClampedToScreen(false)
    end)
    s:SetScript("OnMouseUp", function()
        dragging = false
        f:SetClampedToScreen(true)
        SavePosition(f)
        Sync()
    end)
    s:SetScript("OnMouseWheel", function(self, delta)
        wheeling = true
        self:SetValue(math.max(minP, math.min(maxP, self:GetValue() + (delta > 0 and stepP or -stepP))))
        wheeling = false
    end)
    f.scaleSlider = s
    value:SetScript("OnEditFocusGained", function(self)
        self:SetText(tostring(math.floor(s:GetValue() + 0.5)))
        self:HighlightText()
    end)
    value:SetScript("OnEditFocusLost", function() Paint(math.floor(s:GetValue() + 0.5)) end)
    value:SetScript("OnEnterPressed", function(self)
        local typed = tonumber((self:GetText() or ""):match("%d+"))
        self:ClearFocus()
        if typed then
            s:SetValue(math.max(minP, math.min(maxP, typed))) -- OnValueChanged applies it
        end
        Sync()
    end)
    value:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    W.Tooltip(s, L.WINDOW_SCALE, L.WINDOW_SCALE_TIP)
    W.Tooltip(value, L.WINDOW_SCALE, L.WINDOW_SCALE_TIP)

    -- Ctrl + mouse wheel anywhere on the window, as in KullThranUI
    f:EnableMouseWheel(true)
    f:SetScript("OnMouseWheel", function(_, delta)
        if IsControlKeyDown and IsControlKeyDown() then
            Window:SetScale(ns.db.windowScale + (delta > 0 and SCALE_STEP or -SCALE_STEP), true)
            Sync()
        end
    end)
    f.SyncScale = Sync
end

local function Build()
    local f = CreateFrame("Frame", "GlowingNodesWindow", UIParent)
    f:SetSize(WIDTH, HEIGHT)
    -- the scale first: the saved position is in the window's own units
    f:SetScale(TargetScale(ns.db.windowScale))
    f:SetFrameStrata("DIALOG")
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self) self:StartMoving() end)
    f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() SavePosition(self) end)
    local pos = ns.db.window
    if pos and pos.point then
        f:SetPoint(pos.point, UIParent, pos.rel or pos.point, pos.x or 0, pos.y or 0)
    else
        f:SetPoint("CENTER", 0, 30)
    end
    f:Hide()
    tinsert(UISpecialFrames, "GlowingNodesWindow")

    local shadow = W.Tex(f, "fx_halo", "BACKGROUND", -8)
    shadow:SetPoint("TOPLEFT", -60, 50)
    shadow:SetPoint("BOTTOMRIGHT", 60, -70)
    shadow:SetVertexColor(0, 0, 0, 0.7)
    local book = W.Tex(f, "f_window", "BACKGROUND", -7)
    book:SetAllPoints()
    book:SetTexCoord(0, 1060 / 2048, 0, 707 / 1024)

    -- the iron plate: emblem and title in gold
    local emblem = W.Tex(f, "emblem", "ARTWORK")
    emblem:SetSize(52, 52)
    emblem:SetPoint("CENTER", f, "TOPLEFT", 50, -34)
    local title = W.GoldText(f, 24)
    title:SetPoint("LEFT", emblem, "RIGHT", 8, 4)
    title:SetText(L.TITLE)
    local subtitle = W.Text(f, 11, W.TAN)
    subtitle:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 1, -1)
    subtitle:SetText(L.SUBTITLE)

    local close = CreateFrame("Button", nil, f)
    close:SetSize(30, 30)
    close:SetPoint("TOPRIGHT", -56, -17)
    local x = W.Tex(close, "f_close", "ARTWORK")
    x:SetAllPoints()
    x:SetVertexColor(0.88, 0.88, 0.88)
    close:SetScript("OnEnter", function() x:SetVertexColor(1, 1, 1) end)
    close:SetScript("OnLeave", function() x:SetVertexColor(0.88, 0.88, 0.88) end)
    close:SetScript("OnClick", function() f:Hide() end)
    W.Tooltip(close, CLOSE or "Close")

    local master = W.Check(f, L.ENABLED, nil, function() return ns.db.enabled end, function(v) ns.Set("enabled", v) end, true)
    master:SetWidth(110)
    master:SetPoint("RIGHT", close, "LEFT", -20, 0)

    -- the addon's language, on the cover; it applies after a /reload
    local languages = { "auto" }
    for _, code in ipairs(ns.LANGUAGES) do languages[#languages + 1] = code end
    local language = W.Selector(f, L.LANGUAGE, languages, function(code)
        if code == "auto" then
            return L.LANG_AUTO:format(ns.LANGUAGE_NAMES[ns.CLIENT_LOCALE] or ns.CLIENT_LOCALE)
        end
        return ns.LANGUAGE_NAMES[code] or code
    end, function() return ns.global.language or "auto" end, function(code)
        ns.SetLanguage(code)
    end, 0, { leather = true, boxWidth = 150, fontOf = function(code)
        return (W.FontsFor(ns.ResolveLanguage(code)))
    end })
    language:SetWidth(222)
    language:SetPoint("RIGHT", master, "LEFT", -18, 0)
    W.Tooltip(language.box, L.LANGUAGE, L.LANGUAGE_TIP)

    for i, id in ipairs(TABS) do BuildTab(f, id, i) end
    local version = W.Text(f, 10, W.INK_SOFT)
    version:SetPoint("BOTTOMLEFT", 30, 30)
    version:SetText("v" .. ns.VERSION .. "  ·  " .. L.FOOTER)
    BuildScaleControl(f)

    for _, id in ipairs(TABS) do
        local page = CreateFrame("Frame", nil, f)
        page:SetPoint("TOPLEFT", CONTENT_X, -CONTENT_Y)
        page:SetPoint("BOTTOMRIGHT", -26, 26)
        page:Hide()
        if id == "general" then BuildGeneralPage(page)
        elseif id == "alert" then BuildAlertPage(page)
        elseif id == "about" then BuildAboutPage(page)
        elseif id == "profiles" then BuildProfilesPage(page)
        elseif id == "map" then ns.BuildMapPage(page)
        elseif id == "arrow" then ns.BuildArrowPage(page)
        elseif id == "catalog" then ns.BuildCatalogPage(page)
        else BuildCategoryPage(page, id) end
        pages[id] = page
    end

    f:SetScript("OnShow", function()
        PlaySound(SOUNDKIT and SOUNDKIT.IG_SPELLBOOK_OPEN or 829)
        -- the screen may have changed size since: fit again, centre kept
        Window:SetScale(ns.db.windowScale, false)
        f.SyncScale()
        W.RefreshAll()
        SelectTab(ns.db.lastTab and pages[ns.db.lastTab] and ns.db.lastTab or "ore")
    end)
    f:SetScript("OnHide", function()
        PlaySound(SOUNDKIT and SOUNDKIT.IG_SPELLBOOK_CLOSE or 830)
    end)
    frame = f
end

function Window.ScaleSlider()
    return frame and frame.scaleSlider
end

function Window:Select(id)
    if frame and pages[id] then SelectTab(id) end
end

function Window:Toggle()
    if not frame then Build() end
    frame:SetShown(not frame:IsShown())
end

function Window:Open()
    if not frame then Build() end
    frame:Show()
end

ns.On("Changed", function(key)
    if not (frame and frame:IsShown()) then return end
    if key == "*" then -- profile reset or change: its window size too
        Window:SetScale(ns.db.windowScale, true)
        frame.SyncScale()
    end
    W.RefreshAll()
    if current and type(key) == "string" and (key == "*" or key:find("^" .. current .. "%.color")) then
        W.SetAccent(AccentFor(current))
    end
    for _, tab in pairs(tabs) do tab:Paint() end
    local page = pages[current]
    if page and page.preview then page.preview.apply() end
    if page and page.UpdateStatus then page:UpdateStatus() end
end)

-- a different language takes a /reload: offer it
ns.On("LanguageChanged", function(differs)
    W.RefreshAll()
    if differs then
        W.Confirm(L.LANG_RELOAD, function() ReloadUI() end, L.RELOAD_NOW)
    end
end)

ns.On("Learned", function()
    local page = pages.general
    if frame and frame:IsShown() and page and page.UpdateStatus then page:UpdateStatus() end
end)
