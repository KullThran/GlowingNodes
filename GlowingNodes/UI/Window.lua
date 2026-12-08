-- Window.lua
-- The options window as the gatherer's notebook, in Forever's own art: an
-- open book (the spellbook's pages) in the bronze diamond-studded frame, the
-- chapters as bookmarks down the book's right edge, the chapter's name across
-- the left page and its sections as tabs across the right one. Text on the
-- paper is written in ink (W.OnPaper). Without Forever's art (another client)
-- the same layout is drawn plain. The window shows at BASE_SCALE times the
-- user's size.
local _, ns = ...
local L = ns.L
local W = ns.W
local Glow, Skills, Sounds, Data = ns.Glow, ns.Skills, ns.Sounds, ns.NodeData

local Window = {}
ns.Window = Window

local WIDTH, HEIGHT = 820, 664
local EDGE = 40                         -- the bronze frame's corners and sides
local BOOK_X, BOOK_Y = 24, 74           -- the open book's top left
local PAGE_W, PAGE_H = 360, 540         -- one of its pages
local CONTENT_X, CONTENT_Y = BOOK_X + 18, BOOK_Y + 56
local CONTENT_W, CONTENT_H = W.COL.W, W.COL.H -- the gutter falls at x 342 of it
local MARK_X, MARK_Y, MARK_STEP = BOOK_X + 2 * PAGE_W - 6, BOOK_Y + 8, 53
local MARK_W, MARK_H = 50, 55
local PAGE_CROP = 56 / 682              -- the spellbook page's dark top band
local FOOT_Y = 24                       -- the version and the window size, on the leather under the book
Window.CONTENT_W, Window.CONTENT_H = CONTENT_W, CONTENT_H
-- every page, by id (the saved last tab is one of these)
local TABS = { "general", "ore", "herb", "skin", "chest", "fish", "catalog", "map", "arrow", "alert", "profiles",
    "about", "guides" }
Window.TABS = TABS
-- the Nodes chapter's bookmark: the glow it sets (its tabs show each kind)
local NODES_ICON = "Interface\\Icons\\INV_Enchant_ShardBrilliantLarge"
-- each page's icon, on its tab and on the chapter's heading
local PAGE_ICONS = {
    ore = "Interface\\Icons\\INV_Ore_Copper_01", herb = "Interface\\Icons\\INV_Misc_Flower_02",
    skin = "Interface\\Icons\\INV_Misc_LeatherScrap_02", chest = "Interface\\Icons\\INV_Box_02",
    profiles = "Interface\\Icons\\Ability_Rogue_Disguise", about = ns.ART .. "emblem",
}
Window.PAGE_ICONS = PAGE_ICONS
-- the bookmarks: a chapter holds one page or a few, as tabs
local CHAPTERS = {
    { id = "general", pages = { "general" }, icon = "Interface\\Icons\\INV_Gizmo_02" },
    { id = "nodes", pages = { "ore", "herb", "skin", "chest" }, icon = NODES_ICON },
    { id = "fish", pages = { "fish" }, icon = Data.CATEGORY_ICONS.fish },
    { id = "nav", pages = { "arrow" }, icon = "Interface\\Icons\\INV_Misc_Spyglass_02" },
    { id = "alert", pages = { "alert" }, icon = "Interface\\Icons\\INV_Misc_Bell_01" },
    { id = "map", pages = { "map" }, icon = "Interface\\Icons\\INV_Misc_Map02" },
    { id = "catalog", pages = { "catalog" }, icon = "Interface\\Icons\\INV_Misc_Note_05" },
    { id = "guides", pages = { "guides" }, icon = "Interface\\Icons\\INV_Misc_Book_10" },
    { id = "profiles", pages = { "profiles", "about" }, icon = "Interface\\Icons\\Ability_Rogue_Disguise" },
}
Window.CHAPTERS = CHAPTERS
local chapterOf = {}
for _, ch in ipairs(CHAPTERS) do
    for _, id in ipairs(ch.pages) do chapterOf[id] = ch end
end
Window.chapterOf = chapterOf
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

local frame
local pages = {}
local chrome = {} -- the heading, the chapters' tabs and the bookmarks
Window.chrome = chrome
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
-- Node-kind page: the preview and the sound in panels on the left page; the
-- page's ribbon and the Glow panel, with its subheadings, on the right one
---------------------------------------------------------------------------

local LEFT_W = W.COL.LEFT_W                       -- the left page's column
local RIGHT_X, RIGHT_W = W.COL.RIGHT_X, W.COL.RIGHT_W -- the right page's column, past the gutter

-- the preview panel's picture: the profession's own card behind the node
local PREVIEW_ART = { ore = "mining", herb = "herbalism", skin = "skinning", chest = "lockpicking", fish = "fishing" }
local PREVIEW_ICON = "Interface\\Icons\\Spell_Holy_MindVision"
local PREVIEW_FOOT, PICKER_FOOT = 70, 40 -- under the stage: the look picker and the states (a bobber: the picker)

local function BuildPlate(page, cat, height)
    local swirl = cat == "fish" -- the bobber's swirl lies on the water, under the bobber
    local plate = W.Panel(page, L.CARD_PREVIEW, LEFT_W, height, PREVIEW_ICON)
    plate:SetPoint("TOPLEFT", 4, -4)
    page.plate = plate
    local foot = swirl and PICKER_FOOT or PREVIEW_FOOT
    -- the stage under the title bar: the card's picture, the node and its glow, cut at its edges
    local box = CreateFrame("Frame", nil, plate)
    box:SetPoint("TOPLEFT", 5, -29)
    box:SetPoint("BOTTOMRIGHT", -5, foot)
    if box.SetClipsChildren then box:SetClipsChildren(true) end
    local stageH = height - 29 - foot
    local art = box:CreateTexture(nil, "BACKGROUND", nil, 2)
    art:SetAllPoints()
    -- the card's lower part, where its picture is, cut to the stage's shape
    local frac = math.min(0.9, stageH / (LEFT_W - 10) * 360 / 484)
    if W.AtlasPart(art, "profession-background-card-" .. PREVIEW_ART[cat] .. "-c60", 0, 1, 0.94 - frac, 0.94) then
        art:SetAlpha(0.9)
    else
        art:Hide()
    end
    page.previewArt = art

    local node = CreateFrame("Frame", nil, box)
    node:SetSize(40, 40)
    node:SetPoint("CENTER", 0, -math.floor(stageH * 0.17))
    local icon = node:CreateTexture(nil, "ARTWORK")
    icon:SetAllPoints()
    icon:SetTexture(SampleIcon(cat))
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    -- the node in 3D, turning; the icon stays if the model can't show
    local stage = CreateFrame("Frame", nil, box)
    stage:SetSize(194, 184)
    stage:SetPoint("CENTER", node, "CENTER", 0, 8)
    stage:SetFrameLevel(node:GetFrameLevel())
    local model = ns.NodeModel and ns.NodeModel.New(stage, cat, function(shown)
        icon:SetShown(not shown)
    end)
    if model then icon:Hide() end

    local anchor = CreateFrame("Frame", nil, box)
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
        local b = W.Button(plate, "", 26, function() Step(by) end)
        b:SetHeight(22)
        local t = W.Tex(b, "f_arrow", "OVERLAY")
        t:SetSize(14, 14)
        t:SetPoint("CENTER")
        if by < 0 then t:SetTexCoord(1, 0, 0, 1) end
        W.Tooltip(b, by < 0 and L.LOOK_PREV or L.LOOK_NEXT)
        return b
    end
    local prev, nxt = Arrow(-1), Arrow(1)
    local pickY = swirl and 12 or 42
    prev:SetPoint("BOTTOMLEFT", plate, "BOTTOMLEFT", W.PANEL.PAD, pickY)
    nxt:SetPoint("BOTTOMRIGHT", plate, "BOTTOMRIGHT", -W.PANEL.PAD, pickY)
    local nameBox = CreateFrame("Frame", nil, plate)
    nameBox:SetPoint("TOPLEFT", prev, "TOPRIGHT", 4, 0)
    nameBox:SetPoint("BOTTOMRIGHT", nxt, "BOTTOMLEFT", -4, 0)
    nameBox:EnableMouse(true)
    -- held between the arrows: a long name (in some languages) is cut short,
    -- the whole of it on the tooltip
    local name = W.GoldText(nameBox, 14, W.TITLE_FONT)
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
    local stamps = W.Stamps(plate, states, function() return state end, function(v)
        state = v
        apply()
        if v == "ready" then glow:Flare() end
    end)
    stamps:SetPoint("BOTTOMLEFT", plate, "BOTTOMLEFT", W.PANEL.PAD, 12)
    stamps:SetPoint("BOTTOMRIGHT", plate, "BOTTOMRIGHT", -W.PANEL.PAD, 12)
    page.stamps = stamps
end

---------------------------------------------------------------------------
-- The Fishing tab's second view: what the pole does, with room. Two tabs
-- over the right page switch it with the glow's view.
---------------------------------------------------------------------------

-- a button that takes the next key pressed (or a side mouse button) as the
-- one key for everything: the game's Interact. Right-click: on no key.
-- With `action` (a binding's name) the key goes to that instead; opts.only
-- keeps it the action's one key, opts.width, opts.title and opts.tip.
local MOUSE_KEYS = { MiddleButton = "BUTTON3", Button4 = "BUTTON4", Button5 = "BUTTON5" }
local MODIFIERS = { LSHIFT = true, RSHIFT = true, LCTRL = true, RCTRL = true, LALT = true, RALT = true,
    LMETA = true, RMETA = true }
local function Mods()
    return (IsAltKeyDown and IsAltKeyDown() and "ALT-" or "") .. (IsControlKeyDown and IsControlKeyDown() and "CTRL-" or "")
        .. (IsShiftKeyDown and IsShiftKeyDown() and "SHIFT-" or "")
end

local function KeyButton(parent, action, opts)
    opts = opts or {}
    local OneKey = ns.OneKey
    local b = W.Button(parent, "", opts.width or 150, function() end)
    b:SetHeight(24)
    b:RegisterForClicks("AnyUp")
    local waiting = false
    local function Paint()
        b.text:SetText(waiting and L.KEY_PRESS or OneKey.KeyText(action) or L.KEY_NONE)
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
        OneKey.Bind(key, action, opts.only)
        Paint()
    end
    b:SetScript("OnClick", function(_, mouse)
        W.Click()
        if waiting then
            if MOUSE_KEYS[mouse] then Take(Mods() .. MOUSE_KEYS[mouse]) else Stop() end
            return
        end
        if mouse == "RightButton" then
            OneKey.Unbind(action)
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
    W.Tooltip(b, opts.title or L.ONE_KEY_KEY, opts.tip or L.ONE_KEY_KEY_TIP)
    -- keys changed elsewhere (the game's Key Bindings) show here too
    local watch = CreateFrame("Frame", nil, b)
    pcall(watch.RegisterEvent, watch, "UPDATE_BINDINGS")
    watch:SetScript("OnEvent", function() if not waiting then Paint() end end)
    Paint()
    return b
end
ns.KeyButton = KeyButton
Window.OPEN = "GLOWINGNODES_OPEN"
BINDING_NAME_GLOWINGNODES_OPEN = L.BINDING_OPEN

-- the left column under the preview: the Sound panel (the glow's view) or
-- Your weapon (the pole's), SOUND_H tall; on the Fishing tab the button to
-- the weapon and pole window under both
local SOUND_H, OPEN_H = 140, 44
local GAP = W.PANEL.GAP
local BELL = "Interface\\Icons\\INV_Misc_Bell_01"
local VIEW_ICONS = { glow = "Interface\\Icons\\Spell_Holy_HolyBolt", pole = "Interface\\Icons\\INV_Fishingpole_02" }
local function PreviewHeight(cat)
    local h = W.COL.H - 8 - GAP - SOUND_H
    if cat == "fish" then h = h - GAP - OPEN_H end
    return h
end

local function BuildPoleView(page, cfg, setter)
    local pole = CreateFrame("Frame", nil, page)
    pole:SetAllPoints(page)
    pole:Hide()
    page.poleView = pole

    -- the two views as the chapter's tabs, where a chapter of pages has its own
    local view = "glow"
    local tabs = W.InternalTabs(page, {
        { "glow", L.FISH_VIEW_GLOW, VIEW_ICONS.glow }, { "pole", L.CARD_SPLASH, VIEW_ICONS.pole },
    }, function() return view end, function(id)
        view = id
        page.glowView:SetShown(id == "glow")
        pole:SetShown(id == "pole")
        page.viewTabs.Paint()
    end, { fromRight = true, size = 13, max = RIGHT_W })
    tabs:SetPoint("RIGHT", page, "TOPRIGHT", -4, 22)
    page.viewTabs = tabs
    page.viewGlow, page.viewPole = tabs.buttons[1], tabs.buttons[2]
    page:HookScript("OnShow", function() tabs.Paint() end)

    -- right: casting and the lure in one panel, the splash in another, under the ribbon
    local cast = W.Panel(pole, L.CARD_CAST, RIGHT_W, nil, "Interface\\Icons\\INV_Fishingpole_02")
    cast:SetPoint("TOPLEFT", RIGHT_X, -46)
    -- cast and loot: double right-click (Core/EasyCast.lua), the one key
    -- (Core/OneKey.lua) and which key that is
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
    cast:Sub(L.CARD_LURE)
    page.oneKeyLure = cast:Add(W.Check(cast, L.ONE_KEY_LURE, L.ONE_KEY_LURE_TIP,
        function() return cfg().oneKeyLure ~= false end, setter("oneKeyLure")), 26)
    page.lureAlert = cast:Add(W.Check(cast, L.ALERT_LURE, L.ALERT_LURE_TIP,
        function() return ns.db.alert.lure ~= false end, function(v) ns.SetAlert("lure", v) end), 26)

    -- hear the splash (Core/FishSound.lua): Off, Balanced or Fishing only
    local hear = W.Panel(pole, L.CARD_HEAR, RIGHT_W, nil, BELL)
    hear:Below(cast)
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

    -- left, under the preview: your weapon, the swap button (UI/SwapButton.lua)
    -- and the weapon back on by itself when you're done fishing (Core/Swap.lua)
    local weapon = W.Panel(pole, L.CARD_WEAPON, LEFT_W, SOUND_H, "Interface\\Icons\\INV_Sword_04")
    weapon:SetPoint("TOPLEFT", page.plate, "BOTTOMLEFT", 0, -GAP)
    -- the window of your weapon and pole: a big button at the left column's
    -- foot, seen on both views, with a weapon's icon
    local open = W.Button(page, "", LEFT_W, function() ns.SwapWindow.Toggle() end)
    open:SetHeight(OPEN_H)
    open:SetPoint("BOTTOMLEFT", page, "BOTTOMLEFT", 4, 4)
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
        setter("swapButton"), 0, { boxWidth = 164 }), 30)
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
        setter("weaponBack"), 0, { boxWidth = 180 }), 30)
    W.Tooltip(page.weaponBack.well, L.WEAPON_BACK, L.WEAPON_BACK_TIP)
    -- also some seconds after you last fished: the box, and how long on its right
    page.weaponIdle = weapon:Add(W.Check(weapon, L.WEAPON_IDLE, L.WEAPON_IDLE_TIP,
        function() return cfg().weaponIdle end, setter("weaponIdle")), 30)
    page.weaponIdleSecs = W.Selector(page.weaponIdle, "", ns.Swap.IDLE_SECONDS,
        function(v) return L.SECONDS:format(v) end, function() return cfg().weaponIdleSecs or 15 end,
        setter("weaponIdleSecs"), 0, { boxWidth = 110 })
    page.weaponIdleSecs:SetWidth(110)
    page.weaponIdleSecs:SetPoint("RIGHT", page.weaponIdle, "RIGHT", 0, 0)
    page.weaponIdle.text:SetPoint("RIGHT", page.weaponIdle, "RIGHT", -116, 0) -- its label stops before the seconds
    W.Tooltip(page.weaponIdleSecs.well, L.WEAPON_IDLE, L.WEAPON_IDLE_TIP)
end

local function BuildCategoryPage(page, cat)
    BuildPlate(page, cat, PreviewHeight(cat))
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

    -- the page's own header on the right
    local ribbon = W.Ribbon(page, RIGHT_W + 4, L["CAT_" .. cat], L["RIBBON_" .. cat], PAGE_ICONS[cat] or Data.CATEGORY_ICONS[cat])
    ribbon:SetPoint("TOPLEFT", RIGHT_X - 2, -2)
    page.ribbon = ribbon

    -- the glow: its look, how strong and how long, each under its subheading
    local glow = W.Panel(host, L.CARD_GLOW, RIGHT_W, W.COL.H - 4 - 46, VIEW_ICONS.glow)
    glow:SetPoint("TOPLEFT", RIGHT_X, -46)
    page.glowPanel = glow
    local row = 46
    glow:Sub(L.SUB_LOOK)
    glow:Add(W.Check(glow, L.GLOW_ON, L.GLOW_ON_TIP, function() return cfg().enabled end, setter("enabled")), 28)
    glow:Add(W.ColorRow(glow, L.COLOR, L.COLOR_TIP, function() return cfg().color end, function(r, g, b)
        ns.SetCat(cat, "color", { r = r, g = g, b = b })
    end), 44)
    glow:Sub(L.SUB_STRENGTH)
    -- down to 0%: no glow at all, the node (or the bobber) as the game shows it
    page.intensity = glow:Add(W.Slider(glow, L.INTENSITY, 0, 3, 0.1, function() return cfg().intensity end,
        setter("intensity"), Pct), row)
    glow:Add(W.Slider(glow, L.SIZE, 0.5, 2, 0.05, function() return cfg().size end, setter("size"), Pct), row)
    if fish then
        -- the swirl's height over the water instead of a column of light
        page.height = glow:Add(W.Slider(glow, L.FISH_HEIGHT, -140, 40, 1, function() return cfg().height or -60 end,
            setter("height"), nil, L.FISH_HEIGHT_TIP), row)
    end
    glow:Sub(L.SUB_TIMING)
    glow:Add(W.Slider(glow, L.GLOW_TIME, 0, 60, 1, function() return cfg().glowTime or 0 end, setter("glowTime"),
        function(v) return v == 0 and L.GLOW_TIME_ALWAYS or L.SECONDS:format(v) end, L.GLOW_TIME_TIP), row)
    glow:Add(W.Check(glow, L.PULSE, L.PULSE_TIP, function() return cfg().pulse end, setter("pulse")), 26)
    if not fish then
        page.beam = glow:Add(W.Check(glow, L.BEAM, L.BEAM_TIP, function() return cfg().beam end, setter("beam")), 26)
    end

    if fish then BuildPoleView(page, cfg, setter) end

    -- the sound, on the left under the preview
    local sound = W.Panel(host, L.CARD_SOUND, LEFT_W, SOUND_H, BELL)
    sound:SetPoint("TOPLEFT", page.plate, "BOTTOMLEFT", 0, -GAP)
    sound:Add(W.Check(sound, L.SOUND_ON, L.SOUND_ON_TIP, function() return cfg().soundOn end, setter("soundOn")), 28)
    local sel = sound:Add(W.Selector(sound, L.SOUND, Sounds.LIST, function(k) return L["SND_" .. k] end,
        function() return cfg().sound end, function(v)
            ns.SetCat(cat, "sound", v)
            Sounds.Play(v, cfg().volume, ns.db.channel, true)
        end, 30), 30)
    page.soundSel = sel
    -- play: a small square with a play mark, so the label keeps its room
    local play = W.Button(sel, "", 26, function() Sounds.PlayCategory(cat, true) end)
    play:SetPoint("RIGHT", 0, 0)
    play:SetHeight(24)
    local mark = W.Tex(play, "f_arrow", "ARTWORK", 1)
    mark:SetSize(14, 14)
    mark:SetPoint("CENTER", 1, 0)
    play:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(L.TEST, 1, 0.86, 0.6)
        GameTooltip:Show()
    end)
    play:HookScript("OnLeave", function() GameTooltip:Hide() end)
    page.play = play
    sound:Add(W.Selector(sound, L.VOLUME, Sounds.VOLUMES, function(v) return L["VOL_" .. v] end,
        function() return cfg().volume end, function(v)
            ns.SetCat(cat, "volume", v)
            Sounds.Play(cfg().sound, v, ns.db.channel, true)
        end, 30), 30)
end

---------------------------------------------------------------------------
-- General page
---------------------------------------------------------------------------

local function BuildGeneralPage(page)
    local function get(key) return function() return ns.db[key] end end
    local function set(key) return function(v) ns.Set(key, v) end end

    local number = W.Panel(page, L.CARD_NUMBER, LEFT_W, nil, "Interface\\Icons\\INV_Misc_Note_01")
    number:SetPoint("TOPLEFT", 4, -4)
    number:Add(W.Check(number, L.SHOW_NUMBER, L.SHOW_NUMBER_TIP, get("showNumber"), set("showNumber")), 26)
    number:Add(W.Check(number, L.SHOW_MINE, L.SHOW_MINE_TIP, get("showMine"), set("showMine")), 26)
    number:Add(W.Slider(number, L.NUMBER_SIZE, 14, 44, 1, get("numberSize"), set("numberSize")), 48)
    number:Add(W.Check(number, L.ONLY_KNOWN, L.ONLY_KNOWN_TIP, get("onlyKnown"), set("onlyKnown")), 26)
    page.rare = number:Add(W.Check(number, L.RARE, L.RARE_TIP, get("rare"), set("rare")), 26)

    local sounds = W.Panel(page, L.CARD_SOUNDS_GENERAL, LEFT_W, nil, BELL):Below(number)
    sounds:Add(W.Selector(sounds, L.CHANNEL, Sounds.CHANNELS, function(c) return L["CH_" .. c] end,
        get("channel"), set("channel")), 30)
    sounds:Add(W.Check(sounds, L.SOUND_READY, L.SOUND_READY_TIP, get("soundOnReady"), set("soundOnReady")), 26)

    -- the number's colours in two columns, the unknown level on a row of its own
    local legend = W.Panel(page, L.CARD_LEGEND, LEFT_W, W.COL.H - 8 - number:GetHeight() - sounds:GetHeight() - 2 * GAP,
        "Interface\\Icons\\INV_Misc_Gem_Pearl_04"):Below(sounds)
    local PAD, inner = W.PANEL.PAD, legend.inner
    local items = {
        { { 1, 0.15, 0.12 }, L.LEG_RED }, { { 1, 0.5, 0.1 }, L.LEG_ORANGE }, { { 1, 1, 0 }, L.LEG_YELLOW },
        { { 0.25, 1, 0.25 }, L.LEG_GREEN }, { { 0.6, 0.6, 0.6 }, L.LEG_GREY },
    }
    local function Spot(i)
        local col, row = (i - 1) % 2, math.floor((i - 1) / 2)
        return PAD + col * math.floor(inner / 2), -W.PANEL.TOP - row * 22
    end
    for i, item in ipairs(items) do
        local x, y = Spot(i)
        local dab = W.Tex(legend, "f_gem", "ARTWORK")
        dab:SetSize(16, 16)
        dab:SetPoint("TOPLEFT", x, y)
        dab:SetVertexColor(item[1][1], item[1][2], item[1][3], 0.95)
        local t = W.Text(legend, 11)
        t:SetPoint("LEFT", dab, "RIGHT", 4, 0)
        t:SetWidth(inner / 2 - 24)
        if t.SetWordWrap then t:SetWordWrap(false) end
        t:SetText(item[2])
    end
    local qx, qy = Spot(#items + 1)
    local cell = CreateFrame("Frame", nil, legend)
    cell:SetSize(inner / 2 - 4, 18)
    cell:SetPoint("TOPLEFT", qx, qy + 1)
    local q = W.Text(cell, 14, { 1, 0.82, 0.2 }, W.TITLE_FONT)
    q:SetPoint("CENTER", cell, "LEFT", 8, 0)
    q:SetText("?")
    local qt = W.Text(cell, 11)
    qt:SetPoint("LEFT", cell, "LEFT", 20, 0)
    qt:SetPoint("RIGHT", cell, "RIGHT", 0, 0)
    if qt.SetWordWrap then qt:SetWordWrap(false) end
    qt:SetText(L.LEG_UNKNOWN)
    W.Tooltip(cell, L.LEG_UNKNOWN, L.LEG_GOLD)
    page.legendUnknown = cell

    local behaviour = W.Panel(page, L.CARD_BEHAVIOUR, RIGHT_W, nil, "Interface\\Icons\\Ability_Hunter_Pathfinding")
    behaviour:SetPoint("TOPLEFT", RIGHT_X, -4)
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
    -- a key to open and close this notebook (also in the game's Key Bindings)
    local openRow = CreateFrame("Frame", nil, behaviour)
    openRow:SetHeight(26)
    behaviour:Add(openRow, 32)
    local openText = W.Text(openRow, 12)
    openText:SetPoint("LEFT", 0, 0)
    openText:SetPoint("RIGHT", openRow, "RIGHT", -128, 0)
    openText:SetText(L.OPEN_KEY)
    page.openKey = KeyButton(openRow, Window.OPEN, { only = true, width = 122, title = L.OPEN_KEY, tip = L.OPEN_KEY_TIP })
    page.openKey:SetPoint("RIGHT", 0, 0)

    -- the status to the page's foot: what the game says, then the buttons
    local status = W.Panel(page, L.CARD_STATUS, RIGHT_W, W.COL.H - 8 - behaviour:GetHeight() - GAP,
        "Interface\\Icons\\INV_Misc_PocketWatch_01"):Below(behaviour)
    page.status = status
    local lines = W.Text(status, 10)
    lines:SetPoint("TOPLEFT", PAD, -W.PANEL.TOP)
    lines:SetPoint("RIGHT", -PAD, 0)
    lines:SetJustifyV("TOP")
    lines:SetSpacing(1)
    local reset = W.Button(status, L.RESET, 120, function()
        ns.Addon.db:ResetProfile()
        ns.Print(L.MSG_RESET)
    end)
    local forget = W.Button(status, L.FORGET, 120, function()
        wipe(ns.global.learned)
        ns.Print(L.MSG_FORGOT)
        ns.Fire("Learned")
    end)
    -- both on the title bar, at its right end, each as wide as its word
    for _, b in ipairs({ reset, forget }) do
        b:SetHeight(20)
        local tw = b.text:GetStringWidth()
        if type(tw) == "number" and tw > 0 then b:SetWidth(math.ceil(tw) + 20) end
    end
    forget:SetPoint("RIGHT", status.strip, "RIGHT", -4, 0)
    reset:SetPoint("RIGHT", forget, "LEFT", -4, 0)
    status.title:SetPoint("RIGHT", reset, "LEFT", -6, 0)
    page.reset, page.forget = reset, forget
    local debug = W.Check(status, L.DEBUG, L.DEBUG_TIP, get("debug"), set("debug"))
    debug:SetPoint("BOTTOMLEFT", PAD + 2, 12)
    debug:SetPoint("RIGHT", -PAD, 0)

    function page:UpdateStatus()
        local out, C = {}, W.Codes(lines)
        local ok = ns.SoftTarget:InteractKeyOn()
        out[#out + 1] = (ok and C.good or C.bad) .. (ok and L.STATUS_INTERACT_ON or L.STATUS_INTERACT_OFF) .. "|r"
        if InCombatLockdown() then out[#out + 1] = C.warn .. L.STATUS_COMBAT .. "|r" end
        out[#out + 1] = L.STATUS_LEARNED:format(Skills.LearnedCount())
        out[#out + 1] = C.soft .. L.STATUS_LIMIT .. "|r"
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

    -- left: the card as it will look, in the Preview panel, the kinds under it
    local PAD = W.PANEL.PAD
    local preview = W.Panel(page, L.CARD_PREVIEW, LEFT_W, nil, PREVIEW_ICON)
    preview:SetPoint("TOPLEFT", 4, -4)
    local k = preview.inner / ns.Alert.WIDTH -- the ribbon across the panel
    local sample = ns.Alert.NewCard(preview)
    sample:SetScale(k)
    sample:SetPoint("TOPLEFT", PAD / k, -(W.PANEL.TOP + 4) / k)
    preview:Skip(ns.Alert.HEIGHT * k + 14)
    local sampleCat = "ore"
    local function fill()
        local need = SAMPLE[sampleCat]
        sample:Fill({ category = sampleCat, name = SampleName(sampleCat), icon = SampleIcon(sampleCat),
            required = need, skill = need and need + 10, hasProf = need ~= nil, state = "ready" })
    end
    local stamps = W.Stamps(preview, {
        { "ore", L.TAB_ore }, { "herb", L.TAB_herb }, { "skin", L.TAB_skin }, { "chest", L.TAB_chest },
    }, function() return sampleCat end, function(v)
        sampleCat = v
        fill()
        sample:Flash()
    end)
    preview:Add(stamps, 26)
    stamps:SetHeight(22)

    local kinds = W.Panel(page, L.CARD_ALERT_KINDS, LEFT_W, nil, "Interface\\Icons\\INV_Misc_Note_02"):Below(preview)
    for _, cat in ipairs(ns.CATEGORIES) do
        kinds:Add(W.Check(kinds, L["CAT_" .. cat], nil, get(cat), set(cat)), 26)
    end
    -- the lure on your fishing pole: a word in the chat (Core/Lure.lua)
    page.lure = kinds:Add(W.Check(kinds, L.ALERT_LURE, L.ALERT_LURE_TIP, get("lure"), set("lure")), 26)

    -- right: the card's settings, under their subheadings
    local main = W.Panel(page, L.CARD_ALERT, RIGHT_W, nil, "Interface\\Icons\\INV_Letter_15")
    main:SetPoint("TOPLEFT", RIGHT_X, -4)
    main:Add(W.Check(main, L.ALERT_ON, L.ALERT_ON_TIP, get("enabled"), set("enabled")), 28)
    main:Sub(L.SUB_CARD)
    main:Add(W.Slider(main, L.DURATION, 3, 30, 1, get("duration"), set("duration"), function(v) return L.SECONDS:format(v) end), 48)
    main:Add(W.Slider(main, L.SCALE, 0.6, 1.5, 0.05, get("scale"), set("scale"), Pct), 48)
    main:Sub(L.SUB_WHEN)
    main:Add(W.Check(main, L.ONLY_CAN, L.ONLY_CAN_TIP, get("onlyCan"), set("onlyCan")), 26)
    main:Add(W.Check(main, L.HIDE_COMBAT, nil, get("hideCombat"), set("hideCombat")), 26)
    main:Sub(L.SUB_PLACE)
    main:Add(W.Check(main, L.ALERT_UNLOCK, L.ALERT_UNLOCK_TIP, get("unlock"), set("unlock")), 30)
    local half = (main.inner - 8) / 2
    local move = W.Button(main, L.MOVE, half, function(self)
        if ns.Alert:IsSampleShown() then
            ns.Alert:Dismiss()
            self.text:SetText(L.MOVE)
        else
            ns.Alert:ShowSample()
            self.text:SetText(L.MOVE_DONE)
        end
    end)
    move:SetPoint("TOPLEFT", PAD, main.y)
    local resetPos = W.Button(main, L.RESET_POS, half, function() ns.Alert:ResetPosition() end)
    resetPos:SetPoint("LEFT", move, "RIGHT", 8, 0)
    main:Skip(30)
    page.move, page.resetPos = move, resetPos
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
    local PAD = W.PANEL.PAD
    local use = W.Panel(page, L.CARD_PROFILE, LEFT_W, 184, "Interface\\Icons\\INV_Scroll_03")
    use:SetPoint("TOPLEFT", 4, -4)
    local current = W.Text(use, 12)
    current:SetPoint("TOPLEFT", PAD, -W.PANEL.TOP - 2)
    current:SetPoint("RIGHT", -PAD, 0)
    current:SetJustifyH("LEFT")
    if current.SetWordWrap then current:SetWordWrap(false) end
    use:Skip(24)
    use:Add(W.Check(use, L.PROFILE_PER_CHAR, L.PROFILE_PER_CHAR_TIP, P.IsPerChar, P.PerChar), 30)
    local picker = use:Add(Filled(W.Selector(use, L.PROFILE_USE, all, nameOf, P.Current, P.Use, 0,
        { boxWidth = 170 })), 34)
    W.Tooltip(picker.box, L.PROFILE_USE, L.PROFILE_USE_TIP)
    use:Add(note(use, L.PROFILE_NOTE), 0)

    local new = W.Panel(page, L.CARD_PROFILE_NEW, LEFT_W, 116, "Interface\\Icons\\INV_Misc_Note_06"):Below(use)
    local box = CreateFrame("EditBox", nil, new)
    box:SetPoint("TOPLEFT", PAD, -W.PANEL.TOP)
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
    newNote:SetPoint("TOPLEFT", PAD, -W.PANEL.TOP - 32)
    newNote:SetPoint("RIGHT", -PAD, 0)

    -- right: copying, deleting, back to the defaults
    local copy = W.Panel(page, L.CARD_PROFILE_COPY, RIGHT_W, 110, "Interface\\Icons\\INV_Misc_Book_11")
    copy:SetPoint("TOPLEFT", RIGHT_X, -4)
    copy:Add(Filled(W.Selector(copy, L.PROFILE_FROM, others, nameOf, function() return copyFrom end,
        function(v) copyFrom = v W.RefreshAll() end, 0, { boxWidth = 170 })), 34)
    local copyButton = W.Button(copy, L.PROFILE_COPY, 120, function()
        local from = copyFrom
        if not from then return end
        W.Confirm(L.PROFILE_COPY_CONFIRM:format(P.Label(from), P.Label(P.Current())), function() P.CopyFrom(from) end)
    end)
    copyButton:SetPoint("BOTTOMRIGHT", -PAD, 10)

    local delete = W.Panel(page, L.CARD_PROFILE_DELETE, RIGHT_W, 110, "Interface\\Icons\\INV_Misc_Note_02"):Below(copy)
    delete:Add(Filled(W.Selector(delete, L.PROFILE_WHICH, others, nameOf, function() return deleteName end,
        function(v) deleteName = v W.RefreshAll() end, 0, { boxWidth = 170 })), 34)
    local deleteButton = W.Button(delete, L.PROFILE_DELETE, 120, function()
        local name = deleteName
        if not name then return end
        W.Confirm(L.PROFILE_DELETE_CONFIRM:format(P.Label(name)), function() P.Delete(name) end)
    end)
    deleteButton:SetPoint("BOTTOMRIGHT", -PAD, 10)

    local reset = W.Panel(page, L.CARD_PROFILE_RESET, RIGHT_W, 124, "Interface\\Icons\\INV_Misc_PocketWatch_01"):Below(delete)
    local resetNote = note(reset, L.PROFILE_RESET_NOTE)
    resetNote:SetPoint("TOPLEFT", PAD, -W.PANEL.TOP)
    resetNote:SetPoint("RIGHT", -PAD, 0)
    local resetButton = W.Button(reset, L.RESET, 120, function()
        W.Confirm(L.PROFILE_RESET_CONFIRM:format(P.Label(P.Current())), function()
            ns.Addon.db:ResetProfile()
            ns.Print(L.MSG_RESET)
        end)
    end)
    resetButton:SetPoint("BOTTOMRIGHT", -PAD, 10)

    function page:UpdateStatus()
        current:SetText(L.PROFILE_CURRENT:format(W.Codes(current).name .. P.Label(P.Current()) .. "|r"))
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

    local PAD = W.PANEL.PAD
    local what = W.Panel(page, L.ABOUT_WHAT, LEFT_W, nil, "Interface\\Icons\\INV_Misc_Book_09")
    what:SetPoint("TOPLEFT", 4, -58)
    local y = -W.PANEL.TOP
    for i = 1, 5 do
        local dot = W.Tex(what, "f_gem", "ARTWORK")
        dot:SetSize(9, 9)
        dot:SetPoint("TOPLEFT", PAD, y - 3)
        W.OnAccent(function() dot:SetVertexColor(W.AccentInk(0.8)) end)
        local t = W.Text(what, 11)
        t:SetPoint("TOPLEFT", PAD + 14, y)
        t:SetWidth(what.inner - 14)
        t:SetSpacing(2)
        t:SetText(L["ABOUT_" .. i])
        local h = t:GetStringHeight()
        y = y - math.max(type(h) == "number" and h or 13, 13) - 7
    end
    what:SetHeight(-y + W.PANEL.BOTTOM - 2)

    -- under it, the credits, down to the page's foot
    local credits = W.Panel(page, L.ABOUT_CREDITS, LEFT_W, W.COL.H - 8 - 54 - what:GetHeight() - W.PANEL.GAP,
        "Interface\\Icons\\INV_Scroll_03"):Below(what)
    local ct = W.Text(credits, 10, W.INK_SOFT)
    ct:SetPoint("TOPLEFT", PAD, -W.PANEL.TOP)
    ct:SetWidth(credits.inner)
    ct:SetSpacing(2)
    ct:SetText(L.ABOUT_CREDITS_TEXT)

    -- right: KullThranUI, by the same author, as tall as what is in it
    local kui = W.Panel(page, L.ABOUT_RECOMMENDED, RIGHT_W, 300, ns.ART .. "kullthranui")
    kui:SetPoint("TOPLEFT", RIGHT_X, -4)
    if kui.strip.icon then kui.strip.icon:SetTexCoord(0, 1, 0, 1) end
    local logo = W.Tex(kui, "kullthranui", "ARTWORK")
    logo:SetSize(64, 64)
    logo:SetPoint("TOPLEFT", PAD, -W.PANEL.TOP)
    local kname = W.Text(kui, 20, W.INK, W.TITLE_FONT)
    kname:SetPoint("TOPLEFT", logo, "TOPRIGHT", 10, -10)
    kname:SetText("KullThranUI")
    local from = W.Text(kui, 11, W.INK_SOFT)
    from:SetPoint("TOPLEFT", kname, "BOTTOMLEFT", 1, -3)
    from:SetText(L.ABOUT_KUI_FROM)
    local desc = W.Text(kui, 11)
    desc:SetPoint("TOPLEFT", logo, "BOTTOMLEFT", 0, -8)
    desc:SetWidth(kui.inner)
    desc:SetSpacing(2)
    desc:SetText(L.ABOUT_KUI_TEXT)
    local status = W.Text(kui, 11)
    status:SetPoint("TOPLEFT", desc, "BOTTOMLEFT", 0, -8)
    status:SetWidth(kui.inner)
    local links = CreateFrame("Frame", nil, kui)
    links:SetPoint("TOPLEFT", status, "BOTTOMLEFT", 0, -8)
    links:SetSize(kui.inner, #KUI_LINKS * 28)
    for i, link in ipairs(KUI_LINKS) do
        local row = W.Link(links, L[link[1]], link[2], L.ABOUT_LINK_TIP)
        row:SetPoint("TOPLEFT", 0, -(i - 1) * 28)
        row:SetPoint("RIGHT", 0, 0)
    end

    local function Height(fs, least)
        local h = fs:GetStringHeight()
        return math.max(type(h) == "number" and h or 0, least)
    end
    kui:SetHeight(W.PANEL.TOP + 64 + 8 + Height(desc, 4 * 13) + 8 + 14 + 8 + #KUI_LINKS * 28 + W.PANEL.BOTTOM + 4)

    -- the commands, under it to the page's foot
    local commands = W.Panel(page, L.ABOUT_COMMANDS, RIGHT_W, W.COL.H - 8 - kui:GetHeight() - W.PANEL.GAP,
        "Interface\\Icons\\INV_Misc_Note_01"):Below(kui)
    local cmds = W.Text(commands, 11)
    cmds:SetPoint("TOPLEFT", PAD, -W.PANEL.TOP)
    cmds:SetWidth(commands.inner)
    cmds:SetSpacing(2)
    cmds:SetText(L.ABOUT_CMDS)
    page.commands = commands

    function page:UpdateStatus()
        local C = W.Codes(status)
        if IsLoaded("KullThranUI") then
            status:SetText(C.good .. L.ABOUT_KUI_ON .. "|r")
        else
            status:SetText(C.warn .. L.ABOUT_KUI_OFF .. "|r")
        end
    end
end

---------------------------------------------------------------------------
-- Frame
---------------------------------------------------------------------------

local function SelectTab(id)
    current = id
    ns.db.lastTab = id
    local ch = chapterOf[id]
    if ch then ch.last = id end
    for tid, page in pairs(pages) do page:SetShown(tid == id) end
    W.SetAccent(AccentFor(id))
    if chrome.Paint then chrome.Paint() end
    local page = pages[id]
    if page.preview then page.preview.apply() end
    if page.UpdateStatus then page:UpdateStatus() end
end

---------------------------------------------------------------------------
-- The notebook: the frame, the book, the heading, the bookmarks
---------------------------------------------------------------------------

local FramePiece = W.FramePiece
Window.FramePiece = FramePiece

local function BuildFrameArt(f) return W.ForeverFrame(f, WIDTH, HEIGHT, EDGE) end
local BuildHeaderBar = W.ForeverHeaderBar

-- the open book: two pages of paper, the text on them in ink
local function BuildBook(f)
    local book = CreateFrame("Frame", nil, f)
    book:SetPoint("TOPLEFT", BOOK_X, -BOOK_Y)
    book:SetSize(2 * PAGE_W, PAGE_H)
    book.paper = true
    for i, side in ipairs({ "left", "right" }) do
        local t = book:CreateTexture(nil, "BACKGROUND", nil, 0)
        t:SetSize(PAGE_W, PAGE_H)
        t:SetPoint("TOPLEFT", (i - 1) * PAGE_W, 0)
        if not W.AtlasPart(t, "spellbook-page-" .. side .. "-c60", 0, 1, PAGE_CROP, 1) then
            t:SetColorTexture(0.80, 0.70, 0.52)
        end
        -- a wash of cream over the tan page: the ink stands out more
        -- (a soft spot, no edge to show)
        local wash = W.Tex(book, "fx_halo", "BACKGROUND", 1)
        wash:SetAllPoints(t)
        wash:SetVertexColor(1, 0.95, 0.85, 0.45)
        book[side .. "Wash"] = wash
        book[side] = t
    end
    return book
end

-- the chapter's name on Forever's brown ribbon across the left page, as the
-- pages' own headers: its icon in a bronze frame, the name in gold and what
-- the chapter is for under it (the bookmark's tooltip line)
local HEAD_W, HEAD_H = PAGE_W - 48, 40
local function BuildHeading(f, book)
    local head = W.Ribbon(book, HEAD_W, "", "", "Interface\\Icons\\INV_Misc_QuestionMark")
    head:SetHeight(HEAD_H)
    head:SetPoint("TOPLEFT", f, "TOPLEFT", BOOK_X + 20, -(BOOK_Y + 16))
    head.icon:SetSize(30, 30)
    head.icon:SetPoint("LEFT", 6, 0)
    head.frame:SetSize(37, 37)
    head.title:SetFont(W.TITLE_FONT, 18, "")
    head.title:ClearAllPoints()
    head.title:SetPoint("TOPLEFT", 48, -4)
    head.title:SetPoint("RIGHT", head, "RIGHT", -8, 0)
    if head.title.SetWordWrap then head.title:SetWordWrap(false) end
    head.sub:SetFont(W.FONT, 11, "")
    head.sub:SetTextColor(0.93, 0.89, 0.80)
    -- the addon's own book, as it is (no frame, no mask)
    local logo = W.Tex(head, "emblem", "ARTWORK", 2)
    logo:SetSize(40, 40)
    logo:SetPoint("CENTER", head.icon, "CENTER", 0, 0)
    head.logo, head.text, head.ring = logo, head.title, head.frame
    function head.Set(ch, page)
        local own = ch.icon == ns.ART .. "emblem" -- our logo, shown as it is
        head.icon:SetShown(not own)
        head.frame:SetShown(not own and head.frame.atlas ~= nil)
        logo:SetShown(own)
        -- in the nodes chapter, the kind of the open tab
        local file = ch.icon
        if #ch.pages > 1 and page and PAGE_ICONS[page] and page ~= "about" then file = PAGE_ICONS[page] end
        if not own then head.icon:SetTexture(file) end
        head.title:SetText(L["CHAPTER_" .. ch.id])
        head.sub:SetText(L["CHAPTER_" .. ch.id .. "_TIP"] or "")
    end
    return head
end

-- a bookmark down the book's right edge, one per chapter
local function BuildBookmark(f, ch, index)
    local b = CreateFrame("Button", nil, f)
    b:SetSize(MARK_W, MARK_H)
    b:SetPoint("TOPLEFT", MARK_X, -(MARK_Y + (index - 1) * MARK_STEP))
    local atlas = W.HasAtlas("common-sidetab-c60")
    local bg = W.Atlas(b, "common-sidetab-c60", "BACKGROUND", 0, "f_tab")
    bg:SetAllPoints()
    local icon = b:CreateTexture(nil, "ARTWORK")
    icon:SetSize(27, 27)
    icon:SetPoint("TOPLEFT", 9, -14)
    icon:SetTexture(ch.icon)
    if ch.icon ~= ns.ART .. "emblem" then icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
    local icons = { icon }
    -- the open one's tab, under the icon (over it, it whitened the icon out)
    local lit = atlas and W.Atlas(b, "common-sidetab-selected-c60", "BACKGROUND", 1) or W.Tex(b, "f_tab_glow", "BACKGROUND", 1)
    lit:SetAllPoints()
    local over = W.Atlas(b, "common-sidetab-hover-c60", "HIGHLIGHT", 0)
    over:SetAllPoints()
    if not atlas then over:SetColorTexture(1, 0.9, 0.7, 0.12) end
    local hover = false
    function b.Paint()
        local on = chapterOf[current] == ch
        lit:SetShown(on)
        -- in colour always: the shut ones a little darker
        local v = (on or hover) and 1 or 0.78
        for _, t in ipairs(icons) do t:SetVertexColor(v, v, v) end
    end
    b:SetScript("OnEnter", function(self)
        hover = true
        b.Paint()
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(L["CHAPTER_" .. ch.id], 1, 0.86, 0.6)
        GameTooltip:AddLine(L["CHAPTER_" .. ch.id .. "_TIP"], 0.9, 0.9, 0.9, true)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function()
        hover = false
        b.Paint()
        GameTooltip:Hide()
    end)
    b:SetScript("OnClick", function()
        if chapterOf[current] ~= ch then
            PlaySound(SOUNDKIT and SOUNDKIT.IG_ABILITY_PAGE_TURN or 836)
            SelectTab(ch.last or ch.pages[1])
        end
    end)
    b.chapter = ch
    return b
end

local function BuildChrome(f, book)
    local head = BuildHeading(f, book)
    local rows, marks = {}, {}
    for i, ch in ipairs(CHAPTERS) do
        marks[i] = BuildBookmark(f, ch, i)
        if #ch.pages > 1 then
            local labels = {}
            for _, id in ipairs(ch.pages) do
                labels[#labels + 1] = { id, L["TAB_" .. id], PAGE_ICONS[id], id == "about" }
            end
            local row = W.InternalTabs(book, labels, function() return current end, function(id)
                SelectTab(id)
            end, { fromRight = true, size = 13, max = RIGHT_W })
            row:SetPoint("RIGHT", f, "TOPLEFT", CONTENT_X + CONTENT_W - 4, -(BOOK_Y + 34))
            row:Hide()
            rows[ch.id] = row
        end
    end
    chrome.head, chrome.rows, chrome.marks = head, rows, marks
    function chrome.Paint()
        local ch = chapterOf[current]
        if ch then head.Set(ch, current) end
        for id, row in pairs(rows) do
            row:SetShown(ch ~= nil and ch.id == id)
            row.Paint()
        end
        for _, b in ipairs(marks) do b.Paint() end
    end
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
local BASE_SCALE = 1.3 -- the window's 100 %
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

-- "Window size  [ruler]  100%" on the leather under the book. Dragging zooms
-- the window as it goes, about the mouse, so the ruler stays under it (zoomed
-- about its centre, the window ran off from under the mouse, and only on
-- release); the mouse wheel steps one notch, also about the mouse; the
-- percentage can be typed (Enter applies, about the window's centre).
local function BuildScaleControl(f, book)
    local minP = math.floor(SCALE_MIN * 100 + 0.5)
    local maxP = math.floor(SCALE_MAX * 100 + 0.5)
    local stepP = math.floor(SCALE_STEP * 100 + 0.5)

    local value = CreateFrame("EditBox", nil, f)
    value:SetSize(44, 20)
    value:SetPoint("RIGHT", f, "BOTTOMLEFT", BOOK_X + 2 * PAGE_W - 8, FOOT_Y)

    local s = CreateFrame("Slider", nil, f)
    s:SetOrientation("HORIZONTAL")
    s:SetSize(96, 20)
    s:SetPoint("RIGHT", value, "LEFT", -8, 0)

    local caption = W.Text(f, 11, W.TAN)
    caption:SetPoint("RIGHT", s, "LEFT", -8, 0)
    caption:SetText(L.WINDOW_SCALE)

    s:SetMinMaxValues(minP, maxP)
    s:SetValueStep(stepP)
    if s.SetObeyStepOnDrag then s:SetObeyStepOnDrag(true) end
    s:EnableMouseWheel(true)
    local fillTo = W.SliderTrack(s, 18)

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

    BuildFrameArt(f)
    local book = BuildBook(f)
    f.book = book

    -- the cover's top: the addon's book, its name, then the language, the
    -- switch and the close button on a bronze bar
    local emblem = W.Tex(f, "emblem", "OVERLAY")
    emblem:SetSize(62, 62)
    emblem:SetPoint("TOPLEFT", 14, -6)
    local title = W.GoldText(f, 24)
    title:SetPoint("TOPLEFT", emblem, "TOPRIGHT", 4, -10)
    title:SetText(L.TITLE)
    local subtitle = W.Text(f, 11, W.TAN)
    subtitle:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 1, -2)
    subtitle:SetText(L.SUBTITLE)
    f.emblem, f.title = emblem, title

    local BAR_X0, BAR_X1 = 272, WIDTH - 54 -- clear of the title
    BuildHeaderBar(f, BAR_X0, BAR_X1, 13, 46)

    local close = W.ForeverClose(f)
    f.close = close

    local master = W.Check(f, L.ENABLED, nil, function() return ns.db.enabled end, function(v) ns.Set("enabled", v) end, true)
    master:SetWidth(100)
    master:SetPoint("RIGHT", f, "TOPLEFT", BAR_X1 - 12, -36)

    -- the addon's language; it applies after a /reload
    local languages = { "auto" }
    for _, code in ipairs(ns.LANGUAGES) do languages[#languages + 1] = code end
    local language = W.Selector(f, L.LANGUAGE, languages, function(code)
        if code == "auto" then
            return L.LANG_AUTO:format(ns.LANGUAGE_NAMES[ns.CLIENT_LOCALE] or ns.CLIENT_LOCALE)
        end
        return ns.LANGUAGE_NAMES[code] or code
    end, function() return ns.global.language or "auto" end, function(code)
        ns.SetLanguage(code)
    end, 0, { leather = true, boxWidth = 140, fontOf = function(code)
        return (W.FontsFor(ns.ResolveLanguage(code)))
    end })
    language:SetWidth(206)
    language:SetPoint("RIGHT", master, "LEFT", -14, 0)
    W.Tooltip(language.box, L.LANGUAGE, L.LANGUAGE_TIP)

    BuildChrome(f, book)
    local version = W.Text(f, 10, W.TAN)
    version:SetPoint("LEFT", f, "BOTTOMLEFT", BOOK_X + 10, FOOT_Y)
    version:SetText("v" .. ns.VERSION .. "  ·  " .. L.FOOTER)
    BuildScaleControl(f, book)

    for _, id in ipairs(TABS) do
        local page = CreateFrame("Frame", nil, book)
        page:SetPoint("TOPLEFT", f, "TOPLEFT", CONTENT_X, -CONTENT_Y)
        page:SetSize(CONTENT_W, CONTENT_H)
        page:Hide()
        if id == "general" then BuildGeneralPage(page)
        elseif id == "alert" then BuildAlertPage(page)
        elseif id == "about" then BuildAboutPage(page)
        elseif id == "profiles" then BuildProfilesPage(page)
        elseif id == "map" then ns.BuildMapPage(page)
        elseif id == "arrow" then ns.BuildArrowPage(page)
        elseif id == "catalog" then ns.BuildCatalogPage(page)
        elseif id == "guides" then if ns.BuildGuidesPage then ns.BuildGuidesPage(page) end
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
    if chrome.Paint then chrome.Paint() end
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
