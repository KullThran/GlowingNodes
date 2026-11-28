-- SwapButton.lua
-- The swap button: an icon in a bronze ring on screen. With your weapon on
-- it shows your fishing pole and a click puts the pole on; with the pole on
-- it shows your weapon and a click puts it (and the off-hand) back. A secure
-- button of the game's own (/equipslot), so it works in combat too; it has a
-- key (Key Bindings > AddOns > Glowing Nodes) that works even while it
-- hides. Shown as fish.swapButton says: "carry" (you carry a pole), "pole"
-- (only with the pole on: the way back), "off" (never: only the key).
-- Right-drag moves it, out of combat; a right-click opens its menu: the
-- window of your weapon and pole (UI/SwapWindow.lua), or hide it. What it
-- swaps comes from Core/Swap.lua.
local _, ns = ...
local L = ns.L
local W = ns.W

local SB = {}
ns.SwapButton = SB

SB.NAME = "GlowingNodesSwapButton"
SB.BINDING = "CLICK " .. SB.NAME .. ":LeftButton"
_G["BINDING_NAME_" .. SB.BINDING] = L.BINDING_SWAP

local ICON, RING = 36, 47
local DEFAULT_X, DEFAULT_Y = 220, -110 -- by the character, right of the middle of the screen

-- fn's answers (all of them), or nil when it is missing or fails
local function Pass(ok, ...)
    if ok then return ... end
end
local function Ask(fn, ...)
    if not fn then return nil end
    return Pass(pcall(fn, ...))
end

local function InCombat()
    return (InCombatLockdown and InCombatLockdown()) and true or false
end

local function Settings() return ns.db and ns.db.fish end

local function Place(b)
    local p = Settings() and Settings().swapPoint
    local s = b:GetScale()
    b:ClearAllPoints()
    if p and p[1] then
        b:SetPoint(p[1], UIParent, p[2] or p[1], (p[3] or 0) / s, (p[4] or 0) / s)
    else
        b:SetPoint("CENTER", UIParent, "CENTER", DEFAULT_X / s, DEFAULT_Y / s)
    end
end

-- the key bound to the button, short ("S-F"), or nil
local function KeyText()
    local key = GetBindingKey and Ask(GetBindingKey, SB.BINDING)
    if not key then return nil end
    return (GetBindingText and Ask(GetBindingText, key, true)) or key
end
SB.KeyText = KeyText

local function ItemLine(id)
    local name, _, quality = Ask(GetItemInfo or (C_Item and C_Item.GetItemInfo), id)
    if not name then return nil end
    local c = ITEM_QUALITY_COLORS and quality and ITEM_QUALITY_COLORS[quality]
    return name, c and c.r or 1, c and c.g or 1, c and c.b or 1
end

local function Build()
    local b = CreateFrame("Button", SB.NAME, UIParent, "SecureActionButtonTemplate")
    b:SetSize(ICON, ICON)
    b:SetFrameStrata("MEDIUM")
    b:SetClampedToScreen(true)
    b:SetMovable(true)
    b:RegisterForDrag("RightButton")
    b:Hide()
    SB.button = b

    local icon = b:CreateTexture(nil, "ARTWORK")
    icon:SetAllPoints()
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    SB.icon = icon
    local ring = W.Tex(b, "f_navring", "OVERLAY", 0)
    ring:SetSize(RING, RING)
    ring:SetPoint("CENTER", 0, 0)
    local lit = b:CreateTexture(nil, "HIGHLIGHT")
    lit:SetAllPoints(icon)
    lit:SetColorTexture(1, 0.9, 0.7, 0.18)
    W.Round(icon, lit) -- round, the highlight too: no corner past the ring
    -- the key, under the ring
    SB.key = W.GoldText(b, 12)
    SB.key:SetPoint("TOP", ring, "BOTTOM", 0, 3)
    SB.key:SetJustifyH("CENTER")

    -- our own swap: the off-hand on its way isn't "no off-hand" (Core/Swap.lua)
    b:HookScript("PreClick", function() ns.Swap.Mark() end)
    b:HookScript("PostClick", function() GameTooltip:Hide() end)

    -- right-drag moves it; a right-click (no drag) opens its menu
    local dragged
    b:SetScript("OnDragStart", function(self)
        dragged = true
        if not InCombat() then self:StartMoving() end
    end)
    b:SetScript("OnMouseDown", function() dragged = nil end)
    b:SetScript("OnMouseUp", function(_, which)
        if which == "RightButton" and not dragged then
            GameTooltip:Hide()
            SB.Menu()
        end
        dragged = nil
    end)
    b:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local cx, cy = self:GetCenter()
        if not (cx and cy) or not Settings() then return end
        local s = self:GetScale()
        Settings().swapPoint = { "CENTER", "BOTTOMLEFT", cx * s, cy * s }
    end)

    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(SB.state == "weapon" and L.SWAP_TO_WEAPON or L.SWAP_TO_POLE, 1, 0.86, 0.6)
        for _, id in ipairs({ SB.item, SB.off }) do
            local name, r, g, bb = ItemLine(id)
            if name then GameTooltip:AddLine(name, r, g, bb) end
        end
        GameTooltip:AddLine(L.SWAP_CLICK, 0.9, 0.9, 0.9)
        local key = KeyText()
        if key then GameTooltip:AddLine(L.SWAP_KEY:format(key), 0.9, 0.9, 0.9) end
        GameTooltip:AddLine(L.SWAP_RCLICK, 0.9, 0.9, 0.9)
        GameTooltip:AddLine(L.SWAP_DRAG, 0.6, 0.6, 0.6)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    Place(b)
    return b
end

-- The right-click menu: the window of your weapon and pole, shown only with
-- the pole on, or hidden (the key still works; the chat says where it comes
-- back). The options' list, under the button.
SB.MENU_WIDTH = 240
local menu = {} -- the list's owner: the button is its box
local function MenuName(v)
    if v == "window" then return L.SWAP_MENU_WINDOW end
    if v == "pole" then return L.SWAP_MENU_POLE end
    return L.SWAP_MENU_HIDE
end

function SB.Menu()
    menu.box, menu.listWidth = SB.button, SB.MENU_WIDTH
    local values = { "window" }
    if (Settings().swapButton or "carry") == "carry" then values[#values + 1] = "pole" end
    values[#values + 1] = "off"
    SB.menuValues = values
    W.OpenDropdown(menu, values, MenuName, function() return nil end, function(v)
        if v == "window" then
            if ns.SwapWindow then ns.SwapWindow.Open() end
            return
        end
        ns.SetCat("fish", "swapButton", v)
        if v == "off" then ns.Print(L.SWAP_HIDDEN:format(L.TAB_fish, L.CARD_SPLASH)) end
    end)
end

local dirty -- something changed in combat: set again when it ends

-- what the button (and its key) does now; out of combat only, as it is secure
function SB.Refresh()
    local b = SB.button
    if not (b and ns.db and ns.Swap) then return end
    if InCombat() then
        dirty = true
        return
    end
    dirty = nil
    local state, item, off
    if ns.db.enabled ~= false then state, item, off = ns.Swap.State() end
    local macro
    if state == "weapon" then
        macro = "/equipslot 16 item:" .. item
        if off then macro = macro .. "\n/equipslot 17 item:" .. off end
    elseif state == "pole" then
        macro = "/equipslot 16 item:" .. item
    end
    b:SetAttribute("type", macro and "macro" or nil)
    b:SetAttribute("macrotext", macro)
    -- the game's buttons act on the press or the release (its key-down
    -- setting): ours too, once, not on both
    local down = C_CVar and Ask(C_CVar.GetCVar, "ActionButtonUseKeyDown") == "1"
    b:RegisterForClicks(down and "LeftButtonDown" or "LeftButtonUp")
    SB.state, SB.item, SB.off = state, item, off

    SB.icon:SetTexture(ns.Swap.Icon(item))
    SB.key:SetText(KeyText() or "")
    local mode = Settings().swapButton or "carry"
    local show = state ~= nil and (mode == "carry" or (mode == "pole" and state == "weapon"))
    b:SetShown(show)
    if show and GameTooltip:IsOwned(b) then b:GetScript("OnEnter")(b) end
end

Build()

local watch = CreateFrame("Frame")
watch:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_REGEN_ENABLED" then
        if dirty then SB.Refresh() end
    else
        SB.Refresh()
    end
end)
for _, event in ipairs({ "PLAYER_REGEN_ENABLED", "UPDATE_BINDINGS" }) do
    pcall(watch.RegisterEvent, watch, event)
end
ns.On("Swap", SB.Refresh)
ns.On("Enable", function()
    if not InCombat() then Place(SB.button) end
    SB.Refresh()
end)
ns.On("Changed", function(key)
    if key == "*" or key == "enabled" or key == "fish.swapButton" then
        if key == "*" and not InCombat() then Place(SB.button) end
        SB.Refresh()
    end
end)
