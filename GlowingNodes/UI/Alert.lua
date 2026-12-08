-- Alert.lua
-- "Node found" ribbon: a dark strip of Forever's own profession card (the
-- mining, herbalism, skinning or lockpicking one, with its sketch) in a
-- riveted bronze frame, the material's icon in a bronze ring, what was
-- found, the node's name, the level it needs as a big number and how you
-- stand, and a thin copper line for the time it has left. It slides in when
-- a node starts to glow, stays while the node is your interact target and
-- for a few seconds after, and goes at once when you gather it. Drag it
-- anywhere; right-click closes it. Where the client lacks Forever's art,
-- our older leather pieces stand in.
local _, ns = ...
local L = ns.L
local W = ns.W
local Data, Skills, Glow = ns.NodeData, ns.Skills, ns.Glow

local Alert = {}
ns.Alert = Alert

local WIDTH, HEIGHT = 400, 92
Alert.WIDTH, Alert.HEIGHT = WIDTH, HEIGHT
local FADE_IN, FADE_OUT = 0.22, 0.45
local TIMER_W = WIDTH - 24

-- the card behind each kind
Alert.CARDS = {
    ore = "profession-overview-card-mining-c60",
    herb = "profession-overview-card-herbalism-c60",
    skin = "profession-overview-card-skinning-c60",
    chest = "profession-overview-card-lockpicking-c60",
}
local CARD_ANY = "profession-overview-card-c60"

local function Hex(r, g, b)
    return ("%02x%02x%02x"):format(r * 255, g * 255, b * 255)
end

-- "Level" alone, from "Level %s" in the client's language
local function LevelWord()
    return (L.ALERT_LEVEL:gsub("%%s", ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

-- The card itself, used by the live alert and by the preview in the window
function Alert.NewCard(parent)
    local c = CreateFrame("Frame", nil, parent)
    c:SetSize(WIDTH, HEIGHT)
    c.dark = true -- a dark card: its words stay light, even shown on the notebook's paper

    c.bg = c:CreateTexture(nil, "BACKGROUND", nil, 0)
    c.bg:SetPoint("TOPLEFT", 3, -3)
    c.bg:SetPoint("BOTTOMRIGHT", -3, 3)
    c.frame = W.AtlasNineSlice(c, "heavybronze-frame-basic-c60", 20, 20, 5, "BORDER", 0)
    if not c.frame then
        -- no Forever art: our leather and its edge
        c.bg:SetTexture(ns.ART .. "alert")
    end
    for _, corner in ipairs({ "tl", "tr", "bl", "br" }) do
        local name = "heavybronze-horz-cornerbracket-" .. corner .. "-c60"
        if W.HasAtlas(name) then
            local t = W.Atlas(c, name, "BORDER", 1)
            t:SetSize(32, 32)
            local v = corner:sub(1, 1) == "t" and "TOP" or "BOTTOM"
            local h = corner:sub(2, 2) == "l" and "LEFT" or "RIGHT"
            t:SetPoint(v .. h, h == "LEFT" and -9 or 9, v == "TOP" and 9 or -9)
        end
    end

    -- the icon in its ring, a soft halo of the kind's colour behind
    c.halo = W.Tex(c, "emblem_glow", "BORDER", 2)
    c.halo:SetSize(96, 96)
    c.halo:SetPoint("CENTER", c, "LEFT", 50, 0)
    c.halo:SetBlendMode("ADD")
    c.icon = c:CreateTexture(nil, "ARTWORK")
    c.icon:SetSize(58, 58)
    c.icon:SetPoint("CENTER", c.halo, "CENTER")
    c.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    W.Round(c.icon)
    c.ring = W.Atlas(c, "legacy-tree-frame-ring-big-c60", "OVERLAY", 0, "socket")
    c.ring:SetSize(80, 80)
    c.ring:SetPoint("CENTER", c.halo, "CENTER")

    c.title = W.Text(c, 11, W.TAN, W.FONT, "OUTLINE")
    c.title:SetPoint("TOPLEFT", 104, -14)

    c.name = W.Text(c, 22, { 1, 1, 1 }, W.NAME_FONT, "OUTLINE") -- the game's name for the node
    c.name:SetPoint("LEFT", c, "LEFT", 104, 2)
    c.name:SetWidth(220)
    c.name:SetWordWrap(false)

    c.info = W.Text(c, 11, W.TAN, W.FONT, "OUTLINE")
    c.info:SetPoint("BOTTOMLEFT", 104, 16)
    c.info:SetWidth(230)
    c.info:SetWordWrap(false)

    -- the level as a big number, the word under it
    c.level = W.Text(c, 30, { 1, 1, 1 }, W.FONT, "OUTLINE")
    c.level:SetPoint("RIGHT", c, "RIGHT", -18, 6)
    c.level:SetJustifyH("RIGHT")
    c.levelWord = W.Text(c, 11, W.TAN, W.FONT, "OUTLINE")
    c.levelWord:SetPoint("TOPRIGHT", c.level, "BOTTOMRIGHT", 0, -1)
    c.levelWord:SetJustifyH("RIGHT")

    -- the time left: a thin copper line along the bottom
    c.timer = W.Atlas(c, "_minimal_sliderbar_middle-c60", "ARTWORK", 1, "f_track")
    c.timer:SetHeight(3)
    c.timer:SetPoint("BOTTOMLEFT", 12, 7)
    c.timer:SetWidth(TIMER_W)

    c.t = 0
    c.pulse = 0
    c:SetScript("OnUpdate", function(self, elapsed)
        self.t = self.t + elapsed
        self.pulse = math.max(self.pulse - elapsed / 3, 0)
        self.halo:SetAlpha(0.45 + 0.4 * self.pulse + 0.15 * math.sin(self.t * 2.2))
    end)

    -- 0..1 of its time left (nil: full)
    function c:SetTimeLeft(frac)
        frac = math.max(0, math.min(frac or 1, 1))
        if frac <= 0 then
            self.timer:Hide()
        else
            self.timer:SetWidth(TIMER_W * frac)
            self.timer:Show()
        end
    end

    -- info: { category, name, required, skill, hasProf, state, objectID, icon }
    function c:Fill(info)
        local cat = info.category or "ore"
        local col = ns.db[cat] and ns.db[cat].color or { r = 1, g = 1, b = 1 }
        self.halo:SetVertexColor(col.r, col.g, col.b)
        if self.frame then
            local card = Alert.CARDS[cat] or CARD_ANY
            if not W.HasAtlas(card) then card = CARD_ANY end
            W.SetAtlas(self.bg, card)
        end
        local rare = info.rare and ns.db.rare ~= false
        self.title:SetText(rare and L.ALERT_TITLE_RARE or L["ALERT_TITLE_" .. cat])
        self.icon:SetTexture(info.icon or Data.IconFor(cat, info.required, info.name))
        if info.hidden then
            self.name:SetText("|cff9aa4a8" .. L.ALERT_HIDDEN .. "|r")
        else
            self.name:SetText(info.name or "")
        end
        local state = L["ALERT_STATE_" .. (info.state or "ready")]
        self:SetTimeLeft(1)
        if not ns.PROFESSIONS[cat] or info.hidden then
            -- a chest: nothing to level, only whether it's in reach
            self.level:SetText("")
            self.levelWord:SetText("")
            if not ns.PROFESSIONS[cat] then
                self.info:SetText(state)
                return
            end
        else
            local text, r, g, b = Glow.NumberFor(info.required, info.skill, false, info.hasProf)
            self.level:SetText("|cff" .. Hex(r, g, b) .. text .. "|r")
            self.levelWord:SetText(LevelWord())
        end
        local mine = info.hasProf and L.ALERT_MINE:format(info.skill or 0)
            or L.ALERT_NOPROF:format(L["PROF_" .. cat])
        self.info:SetText(mine .. "  ·  " .. state)
    end

    function c:Flash()
        self.pulse = 1
    end

    return c
end

---------------------------------------------------------------------------
-- The live alert
---------------------------------------------------------------------------

local frame, card
local shownGuid, lastSeen
local fading, fadeT = nil, 0

local function Settings()
    return ns.db.alert
end

local function Place()
    local p = Settings().point
    frame:ClearAllPoints()
    if p and p[1] then
        frame:SetPoint(p[1], UIParent, p[2] or p[1], p[3] or 0, p[4] or 0)
    else
        frame:SetPoint("TOP", UIParent, "TOP", 0, -110)
    end
    frame:SetScale(Settings().scale or 1)
end

local function Build()
    frame = CreateFrame("Frame", "GlowingNodesAlert", UIParent)
    frame:SetSize(WIDTH, HEIGHT)
    frame:SetFrameStrata("HIGH")
    frame:SetClampedToScreen(true)
    frame:SetClampRectInsets(-12, 12, 12, -12)
    frame:EnableMouse(true)
    frame:SetMovable(true)
    frame:RegisterForDrag("LeftButton")
    frame:Hide()
    card = Alert.NewCard(frame)
    card:SetAllPoints()
    frame.card = card

    local close = CreateFrame("Button", nil, frame)
    close:SetSize(20, 20)
    close:SetPoint("CENTER", frame, "TOPRIGHT", -4, -4)
    close:SetFrameLevel(frame:GetFrameLevel() + 5)
    local x = W.Atlas(close, "redbutton-exit-c60", "OVERLAY", 3, "close")
    x:SetAllPoints()
    frame.close = close
    close:SetScript("OnEnter", function() x:SetVertexColor(1.25, 1.15, 0.95) end)
    close:SetScript("OnLeave", function() x:SetVertexColor(1, 1, 1) end)
    close:SetScript("OnClick", function() Alert:Dismiss() end)
    W.Tooltip(close, CLOSE or "Close")

    frame:SetScript("OnDragStart", function(self) self:StartMoving() end)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, rel, px, py = self:GetPoint(1)
        Settings().point = { point, rel, px, py }
    end)
    frame:SetScript("OnMouseUp", function(_, button)
        if button == "RightButton" then Alert:Dismiss() end
    end)
    W.Tooltip(frame, nil, L.ALERT_HINT)

    frame:SetScript("OnUpdate", function(self, elapsed)
        if fading == "in" then
            fadeT = math.min(fadeT + elapsed / FADE_IN, 1)
            self:SetAlpha(fadeT)
            self:SetScale((Settings().scale or 1) * (0.94 + 0.06 * fadeT))
            if fadeT >= 1 then fading = nil end
        elseif fading == "out" then
            fadeT = math.max(fadeT - elapsed / FADE_OUT, 0)
            self:SetAlpha(fadeT)
            if fadeT <= 0 then
                fading = nil
                self:Hide()
                shownGuid = nil
            end
        elseif not Alert.preview and shownGuid then
            local cur = ns.SoftTarget.current
            local duration = Settings().duration or 10
            if cur and (cur.id or cur.guid) == shownGuid then
                lastSeen = GetTime()
                card:SetTimeLeft(1)
            elseif GetTime() - (lastSeen or 0) > duration then
                fading, fadeT = "out", self:GetAlpha() or 1
            else
                card:SetTimeLeft(1 - (GetTime() - (lastSeen or 0)) / duration)
            end
        end
    end)
    Place()
end

-- true, or false and why not (for the debug log)
local function Wanted(target)
    local s = Settings()
    if not s.enabled then return false, "alert off" end
    if not (target.category and s[target.category]) then return false, "kind off" end
    if s.onlyCan and target.state == "locked" then return false, "level too low" end
    if s.hideCombat and InCombatLockdown() then return false, "in combat" end
    return true
end

local function InfoFor(target)
    return {
        category = target.category, name = target.name, required = target.required,
        skill = target.skill, hasProf = target.skill ~= nil, state = target.state, hidden = target.hidden,
        rare = target.rare,
    }
end

function Alert:Show(target)
    local ok, why = Wanted(target)
    if not ok then
        ns.Debug("alert skipped (" .. why .. ") " .. tostring(target.name))
        return
    end
    ns.Debug("ALERT " .. tostring(target.name))
    if not frame then Build() end
    Alert.preview = nil
    card:Fill(InfoFor(target))
    card:Flash()
    shownGuid, lastSeen = target.id or target.guid, GetTime()
    if not frame:IsShown() or fading == "out" then
        fadeT = fading == "out" and fadeT or 0
        fading = "in"
        frame:SetAlpha(fadeT)
        frame:Show()
    end
end

function Alert:Update(target)
    if frame and frame:IsShown() and shownGuid and (target.id or target.guid) == shownGuid and fading ~= "out" then
        card:Fill(InfoFor(target))
    end
end

function Alert:Dismiss()
    if frame and frame:IsShown() then
        Alert.preview = nil
        fading, fadeT = "out", frame:GetAlpha() or 1
    end
end

-- "Move" in the options: shows a sample card to drag around
function Alert:ShowSample()
    if not frame then Build() end
    Alert.preview = true
    card:Fill({ category = "ore", name = L.SAMPLE_NODE, required = 65, skill = 70, hasProf = true, state = "ready" })
    card:Flash()
    fading, fadeT = "in", 0
    frame:SetAlpha(0)
    frame:Show()
end

function Alert:IsSampleShown()
    return frame and frame:IsShown() and Alert.preview
end

function Alert:ResetPosition()
    Settings().point = nil
    if frame then Place() end
end

ns.On("NodeFound", function(target) Alert:Show(target) end)
ns.On("NodeUpdate", function(target) Alert:Update(target) end)
-- the node was gathered: its card goes at once, not after its time (a
-- catch from a pool leaves it, the card isn't about the pool)
ns.On("Gathered", function(kind)
    if kind ~= "fish" and not Alert.preview then Alert:Dismiss() end
end)
ns.On("Changed", function(key)
    if not frame then return end
    if key == "alert.scale" or key == "*" then Place() end
    if key == "*" or key == "alert.enabled" then
        if not Settings().enabled then Alert:Dismiss() end
    end
end)

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_REGEN_DISABLED")
events:SetScript("OnEvent", function()
    if ns.db and Settings().hideCombat and not Alert.preview then Alert:Dismiss() end
end)
