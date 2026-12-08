-- Widgets.lua
-- The options window is made of the alert card's materials: brown pebbled
-- leather, a cream running stitch, bronze corner caps and rims. Controls:
-- dark wells in bronze rims, grooves with a bronze ring for a knob, leather
-- plaques for tabs and buttons, gems for colours. Textures (Media/Art/f_*)
-- come from tools/photoshop/leather/Build-LeatherArt.ps1.
-- The "accent" is the colour of the node kind on the page: the tick, the
-- slider's fill, the lit plate under the pointer.
local _, ns = ...

local W = {}
ns.W = W

local ART = ns.ART
-- Fonts with the glyphs of the addon's language: Friz Quadrata and Morpheus
-- have no Cyrillic, Korean or Chinese. Every client ships these fonts (the
-- game's font families use them), so any language can be picked on any
-- client. Texts that come from the game (node and zone names) are in the
-- client's language and use the client's own font.
local probe = UIParent:CreateFontString(nil, "BACKGROUND")
local function FirstFont(...)
    for i = 1, select("#", ...) do
        local path = select(i, ...)
        if type(path) == "string" and probe:SetFont(path, 12, "") ~= false then
            return path
        end
    end
    return "Fonts\\FRIZQT__.TTF"
end
local LANG_FONTS = {
    ruRU = { "Fonts\\FRIZQT___CYR.TTF", "Fonts\\MORPHEUS_CYR.TTF" },
    koKR = { "Fonts\\2002.TTF", "Fonts\\2002.TTF" },
    zhCN = { "Fonts\\ARKai_T.ttf", "Fonts\\ARKai_T.ttf" },
    zhTW = { "Fonts\\bLEI00D.ttf", "Fonts\\bLEI00D.ttf" },
}
function W.FontsFor(lang)
    local f = LANG_FONTS[lang]
    if f then
        local body = FirstFont(f[1], STANDARD_TEXT_FONT)
        return body, FirstFont(f[2], body)
    end
    local body = FirstFont("Fonts\\FRIZQT__.TTF", STANDARD_TEXT_FONT)
    return body, FirstFont("Fonts\\MORPHEUS.TTF", body)
end
function W.SetFonts(lang)
    W.FONT, W.TITLE_FONT = W.FontsFor(lang)
    local client = ns.CLIENT_LOCALE or "enUS"
    W.CLIENT_FONT = LANG_FONTS[client] and (W.FontsFor(client)) or FirstFont(STANDARD_TEXT_FONT, W.FONT)
    -- game names with the title font only when they share its alphabet
    W.NAME_FONT = (W.FontsFor(client) == W.FONT) and W.TITLE_FONT or W.CLIENT_FONT
end
W.SetFonts(ns.LOCALE)

W.INK = { 0.95, 0.91, 0.82 }      -- cream text on brown leather, as on the alert
W.INK_SOFT = { 0.76, 0.70, 0.60 }
W.GOLD = { 0.98, 0.82, 0.56 }     -- warm gold headings
W.TAN = { 0.84, 0.76, 0.64 }
W.DEFAULT_ACCENT = { 0.92, 0.62, 0.36 } -- bronze-amber, the General page
W.accent = { unpack(W.DEFAULT_ACCENT) }

local accentPainters = {}
local refreshers = {}

function W.OnAccent(fn)
    accentPainters[#accentPainters + 1] = fn
    fn(unpack(W.accent))
end

function W.SetAccent(r, g, b)
    W.accent[1], W.accent[2], W.accent[3] = r, g, b
    for _, fn in ipairs(accentPainters) do fn(r, g, b) end
end

-- the accent as ink that reads on parchment (bright yellows and greens are
-- pulled towards brown)
function W.AccentInk(k)
    local r, g, b = unpack(W.accent)
    local m = k or 0.62
    return r * m + W.INK[1] * (1 - m), g * m + W.INK[2] * (1 - m), b * m + W.INK[3] * (1 - m)
end

function W.Track(widget)
    refreshers[#refreshers + 1] = widget
    return widget
end

function W.RefreshAll()
    for _, w in ipairs(refreshers) do
        if w.Refresh then w:Refresh() end
    end
end

---------------------------------------------------------------------------
-- Basics
---------------------------------------------------------------------------

---------------------------------------------------------------------------
-- The notebook's paper. The widgets are drawn for leather: cream text, gold
-- headings, a dark shadow. A frame marked .paper (a page of the options
-- book) turns the text drawn straight on it into brown ink and red-brown
-- headings, with no shadow; text in a dark well on that paper (a frame given
-- a W.NineSlice: buttons, selectors, search boxes, the map's panels) stays
-- light. Decided at every colour change, so code that sets the leather
-- colours later still writes ink on paper.
---------------------------------------------------------------------------

-- the notebook's two columns, one a page, past the gutter (x 342 of 684)
W.COL = { LEFT_W = 320, RIGHT_X = 352, RIGHT_W = 326, W = 684, H = 456 }

-- dark enough to read on the tan page (thin strokes never reach their full
-- colour once smoothed): about 8:1 for the ink, 5:1 for the soft ink
W.PAPER_INK = { 0.13, 0.075, 0.03 }
W.PAPER_SOFT = { 0.27, 0.17, 0.085 }
W.RUBRIC = { 0.44, 0.08, 0.03 }

-- colour codes for words inside a line of ink on the paper
W.CODE = {
    good = "|cff1f5410",  -- green ink: on, working
    bad = "|cff8a180b",   -- red ink: off, a problem
    warn = "|cff6b3e00",  -- amber ink: mind this
    soft = "|cff45301c",  -- faded ink: an aside
    name = "|cff6e1408",  -- red-brown: a name picked out
}

-- true when `region` sits on the paper, not in a dark well on it
function W.OnPaper(region)
    local p = region.GetParent and region:GetParent()
    for _ = 1, 30 do
        if not p then return false end
        if rawget(p, "dark") then return false end
        if rawget(p, "paper") then return true end
        p = p.GetParent and p:GetParent()
    end
    return false
end

-- a leather colour as ink on paper
function W.PaperColor(r, g, b)
    local hi, lo = math.max(r, g, b), math.min(r, g, b)
    local lum = 0.299 * r + 0.587 * g + 0.114 * b
    -- gold and the warm highlight: the red-brown of a heading
    if r > 0.9 and g > 0.7 and b < 0.72 and hi - lo > 0.2 then return unpack(W.RUBRIC) end
    if hi - lo < 0.3 and lum > 0.5 then
        if lum >= 0.85 then return unpack(W.PAPER_INK) end
        return unpack(W.PAPER_SOFT)
    end
    if lum > 0.3 then return r * 0.42, g * 0.42, b * 0.42 end -- a colour: darker, the same hue
    return r, g, b
end

local function PaperSetTextColor(self, r, g, b, a)
    if type(r) == "number" and type(g) == "number" and type(b) == "number" and W.OnPaper(self) then
        r, g, b = W.PaperColor(r, g, b)
    end
    return self.LeatherSetTextColor(self, r, g, b, a)
end

-- Ink on paper: no shadow (any edge round dark letters on a light page
-- only blurs them). Light words on leather and in dark wells: a black one.
local function PaperSetShadowColor(self, r, g, b, a)
    return self.LeatherSetShadowColor(self, r, g, b, a)
end

local function PaperSetShadowOffset(self, x, y)
    if W.OnPaper(self) then x, y = 0, 0 end
    return self.LeatherSetShadowOffset(self, x, y)
end

-- ink on paper: no drop shadow
function W.Text(parent, size, color, font, flags, layer)
    local fs = parent:CreateFontString(nil, layer or "OVERLAY")
    fs.LeatherSetTextColor, fs.SetTextColor = fs.SetTextColor, PaperSetTextColor
    fs.LeatherSetShadowOffset, fs.SetShadowOffset = fs.SetShadowOffset, PaperSetShadowOffset
    fs.LeatherSetShadowColor, fs.SetShadowColor = fs.SetShadowColor, PaperSetShadowColor
    fs:SetFont(font or W.FONT, size or 12, flags or "")
    local c = color or W.INK
    fs:SetTextColor(c[1], c[2], c[3])
    fs:SetJustifyH("LEFT")
    -- light words on leather need a dark edge to stand off it; ink on the
    -- paper none (PaperSetShadowOffset)
    fs:SetShadowColor(0, 0, 0, 1)
    fs:SetShadowOffset(1, -1)
    return fs
end

-- gold stamped on leather: dark pressed shadow
function W.GoldText(parent, size, font)
    local fs = W.Text(parent, size, W.GOLD, font or W.TITLE_FONT)
    fs:SetShadowColor(0.05, 0.02, 0, 0.95)
    fs:SetShadowOffset(1, -1)
    return fs
end

function W.Tex(parent, file, layer, sub)
    local t = parent:CreateTexture(nil, layer or "ARTWORK", nil, sub or 0)
    t:SetTexture(file:find("\\", 1, true) and file or (ART .. file))
    return t
end

-- Forever's own art, by atlas name (no file shipped). Forever's client
-- keeps its own names: no "-2x" atlas exists there, and most "-c60" ones are
-- known only without the suffix (a few only with it). ResolveAtlas tries the
-- name as given, then those spellings, and gives the one the client knows,
-- or nil. Asked once per name.
local atlasNames = {}

local function knows(name)
    local get = C_Texture and C_Texture.GetAtlasInfo
    if not get then return nil end
    local ok, info = pcall(get, name)
    if ok and info then return info end
end

function W.ResolveAtlas(name)
    if not name then return nil end
    local known = atlasNames[name]
    if known ~= nil then return known or nil end
    local base = name:gsub("%-2x$", "")
    local bare = base:gsub("%-c60$", "")
    local tries = { name, base, bare, bare .. "-c60" }
    known = false
    for _, try in ipairs(tries) do
        if knows(try) then known = try break end
    end
    atlasNames[name] = known
    return known or nil
end

-- asks the client again (the tests swap its atlases)
function W.ForgetAtlases() atlasNames = {} end

-- the client's name for `name` (truthy) where it has the art, else false
function W.HasAtlas(name)
    return W.ResolveAtlas(name) or false
end

-- the atlas's info, under whichever name the client knows it
function W.AtlasInfo(name)
    local real = W.ResolveAtlas(name)
    return real and knows(real), real
end

-- SetAtlas by our name; false (the texture untouched) where the client
-- lacks the art
function W.SetAtlas(tex, name)
    local real = W.ResolveAtlas(name)
    if not real then return false end
    tex:SetAtlas(real)
    tex.atlas = real
    return true
end

-- a texture from the client's atlas `name`, or from our file `fallback`
-- (nil: none) where the client lacks it; .atlas says which it got
function W.Atlas(parent, name, layer, sub, fallback)
    local t = parent:CreateTexture(nil, layer or "ARTWORK", nil, sub or 0)
    if not W.SetAtlas(t, name) and fallback then
        t:SetTexture(ART .. fallback)
    end
    return t
end

-- An atlas drawn as a nine-slice round `parent` (corners `edge` px of the
-- atlas, shown `size` px), out from it by `out`: the atlas's file and its
-- texture coordinates cut in nine, so no newer slicing call is needed.
-- Returns the nine textures, or nil where the client lacks the atlas.
function W.AtlasNineSlice(parent, name, edge, size, out, layer, sub)
    local info = W.AtlasInfo(name)
    if not info then return nil end
    local l, r = info.leftTexCoord or 0, info.rightTexCoord or 1
    local t, b = info.topTexCoord or 0, info.bottomTexCoord or 1
    local w, h = info.width or 64, info.height or 64
    local du, dv = (r - l) * edge / w, (b - t) * edge / h
    local us = { l, l + du, r - du, r }
    local vs = { t, t + dv, b - dv, b }
    local pieces = {}
    out = out or 0
    for row = 1, 3 do
        for col = 1, 3 do
            local tex = parent:CreateTexture(nil, layer or "BORDER", nil, sub or 0)
            if info.file then tex:SetTexture(info.file) end
            tex:SetTexCoord(us[col], us[col + 1], vs[row], vs[row + 1])
            pieces[#pieces + 1] = tex
        end
    end
    local function P(i) return pieces[i] end
    -- corners
    P(1):SetSize(size, size) P(1):SetPoint("TOPLEFT", -out, out)
    P(3):SetSize(size, size) P(3):SetPoint("TOPRIGHT", out, out)
    P(7):SetSize(size, size) P(7):SetPoint("BOTTOMLEFT", -out, -out)
    P(9):SetSize(size, size) P(9):SetPoint("BOTTOMRIGHT", out, -out)
    -- edges and middle between them
    P(2):SetPoint("TOPLEFT", P(1), "TOPRIGHT") P(2):SetPoint("BOTTOMRIGHT", P(3), "BOTTOMLEFT")
    P(8):SetPoint("TOPLEFT", P(7), "TOPRIGHT") P(8):SetPoint("BOTTOMRIGHT", P(9), "BOTTOMLEFT")
    P(4):SetPoint("TOPLEFT", P(1), "BOTTOMLEFT") P(4):SetPoint("BOTTOMRIGHT", P(7), "TOPRIGHT")
    P(6):SetPoint("TOPLEFT", P(3), "BOTTOMLEFT") P(6):SetPoint("BOTTOMRIGHT", P(9), "TOPRIGHT")
    P(5):SetPoint("TOPLEFT", P(1), "BOTTOMRIGHT") P(5):SetPoint("BOTTOMRIGHT", P(9), "TOPLEFT")
    return pieces
end

-- Part of an atlas on `tex`: l, r, t, b as fractions of the atlas (0 to 1).
-- False when the game has no such atlas.
function W.AtlasPart(tex, name, l, r, t, b)
    local info = W.AtlasInfo(name)
    if not (info and info.file) then return false end
    local L0, R0 = info.leftTexCoord or 0, info.rightTexCoord or 1
    local T0, B0 = info.topTexCoord or 0, info.bottomTexCoord or 1
    tex:SetTexture(info.file)
    tex:SetTexCoord(L0 + (R0 - L0) * l, L0 + (R0 - L0) * r, T0 + (B0 - T0) * t, T0 + (B0 - T0) * b)
    return true
end

-- A strip of an atlas laid again and again, `step` long and `thick` across,
-- from (x0, y0) along `length` (down when `vertical`), from the parent's
-- TOPLEFT; the last copy cut to fit. Forever's frame edges are drawn to tile
-- (a stud every copy): stretched, one stud would run the whole side.
function W.AtlasTiles(parent, name, x0, y0, length, step, thick, vertical, layer, sub)
    if not W.HasAtlas(name) then return nil end
    local tiles = {}
    local at = 0
    while at < length - 0.5 do
        local n = math.min(step, length - at)
        local t = parent:CreateTexture(nil, layer or "BORDER", nil, sub or 0)
        local f = n / step
        if vertical then
            W.AtlasPart(t, name, 0, 1, 0, f)
            t:SetSize(thick, n)
            t:SetPoint("TOPLEFT", x0, -(y0 + at))
        else
            W.AtlasPart(t, name, 0, f, 0, 1)
            t:SetSize(n, thick)
            t:SetPoint("TOPLEFT", x0 + at, -y0)
        end
        tiles[#tiles + 1] = t
        at = at + n
    end
    return tiles
end

-- A chapter's pages as tabs, on a dark bar (Forever's category header):
-- each its icon in colour in Forever's bronze ring and its word, a thin line
-- between them; the open one in gold with a gold line under it, the others
-- light and a little dimmer. labels: { { id, text, icon, own } } (own: our
-- art, not an icon to crop); get() the open id, set(id) on a click.
-- opts: fromRight (laid from the row's right end), size (the words'),
-- max (wider than that, only the open tab keeps its word: the others show
-- their icon, their word in a tooltip).
local TAB_TEXT, TAB_TEXT_HOVER = { 0.84, 0.77, 0.65 }, { 1, 0.95, 0.85 }
function W.InternalTabs(parent, labels, get, set, opts)
    opts = opts or {}
    local H = opts.height or 26
    local RING, ICON, GAP, PADX = 24, 17, 12, 6
    local row = CreateFrame("Frame", nil, parent)
    row:SetHeight(H)
    row.dark = true -- light words on the bar, also on the paper
    W.DarkBar(row)
    local buttons = {}
    for i, item in ipairs(labels) do
        local b = CreateFrame("Button", nil, row)
        b.id = item[1]
        b:SetHeight(H)
        local icon, ring
        if item[3] then
            icon = b:CreateTexture(nil, "ARTWORK")
            icon:SetSize(ICON, ICON)
            icon:SetPoint("LEFT", (RING - ICON) / 2, 0)
            icon:SetTexture(item[3])
            if not item[4] then icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
            W.Round(icon)
            ring = W.Atlas(b, "profession-ring-frame-c60", "OVERLAY", 0, "f_navring")
            ring:SetSize(RING, RING)
            ring:SetPoint("CENTER", icon, "CENTER")
        end
        local text = W.Text(b, (opts.size or 13) - 1, TAB_TEXT, W.FONT)
        text:SetPoint("LEFT", icon and (RING + 3) or 4, 0)
        text:SetText(item[2])
        if text.SetWordWrap then text:SetWordWrap(false) end
        local tw = text:GetStringWidth()
        tw = type(tw) == "number" and tw > 0 and tw or 7 * #tostring(item[2])
        -- the open tab's gold line, under its icon and word
        local line = b:CreateTexture(nil, "ARTWORK", nil, 1)
        line:SetHeight(2)
        line:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 2, 2)
        line:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -2, 2)
        line:SetColorTexture(0.94, 0.75, 0.31, 0.95)
        -- the thin line before it, from the second on
        if i > 1 then
            local sep = row:CreateTexture(nil, "ARTWORK", nil, 1)
            sep:SetSize(1, H - 10)
            sep:SetPoint("CENTER", b, "LEFT", -GAP / 2, 0)
            sep:SetColorTexture(0.47, 0.35, 0.2, 0.9)
            b.sep = sep
        end
        b.icon, b.ring, b.text, b.line = icon, ring, text, line
        b.full = (icon and RING + 3 or 4) + math.ceil(tw) + 4
        b.short = icon and RING or b.full
        local hover = false
        function b.Paint()
            local on = get() == b.id
            b.selected = on
            line:SetShown(on and not b.collapsed)
            local c = on and W.GOLD or (hover and TAB_TEXT_HOVER or TAB_TEXT)
            text:SetTextColor(c[1], c[2], c[3])
            if icon then
                local v = (on or hover) and 1 or 0.8
                icon:SetDesaturated(false)
                icon:SetVertexColor(v, v, v)
                ring:SetDesaturated(false)
                ring:SetVertexColor(v, v, v)
            end
        end
        b:SetScript("OnEnter", function(self)
            hover = true
            b.Paint()
            if b.collapsed then
                GameTooltip:SetOwner(self, "ANCHOR_TOP")
                GameTooltip:AddLine(item[2], 1, 0.86, 0.6)
                GameTooltip:Show()
            end
        end)
        b:SetScript("OnLeave", function()
            hover = false
            b.Paint()
            GameTooltip:Hide()
        end)
        b:SetScript("OnClick", function()
            if get() ~= b.id then
                PlaySound(SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_TAB or 841)
                set(b.id)
            end
        end)
        buttons[i] = b
    end

    -- the tabs side by side on the bar, the first leftmost either way
    function row.Layout()
        local total = 2 * PADX
        for i, b in ipairs(buttons) do total = total + b.full + (i > 1 and GAP or 0) end
        local collapse = opts.max and total > opts.max
        local width = 2 * PADX
        for i, b in ipairs(buttons) do
            b.collapsed = collapse and not b.selected and b.icon ~= nil
            b.text:SetShown(not b.collapsed)
            b:SetWidth(b.collapsed and b.short or b.full)
            width = width + b:GetWidth() + (i > 1 and GAP or 0)
        end
        local x = PADX
        if opts.fromRight then
            for i = #buttons, 1, -1 do
                buttons[i]:ClearAllPoints()
                buttons[i]:SetPoint("RIGHT", row, "RIGHT", -x, 0)
                x = x + buttons[i]:GetWidth() + GAP
            end
        else
            for _, b in ipairs(buttons) do
                b:ClearAllPoints()
                b:SetPoint("LEFT", row, "LEFT", x, 0)
                x = x + b:GetWidth() + GAP
            end
        end
        row:SetWidth(width)
    end
    row.buttons = buttons
    function row.Paint()
        for _, b in ipairs(buttons) do b.Paint() end
        row.Layout()
        for _, b in ipairs(buttons) do b.Paint() end -- the line follows the layout
    end
    row.Paint()
    return row
end

-- Square icons made round, to sit in a bronze ring with no corner showing
-- past it: one round mask on the parent, for the icon and for any of
-- textures (its highlight) laid over the icon's square.
local ROUND = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
function W.Round(icon, ...)
    local parent = icon.GetParent and icon:GetParent()
    if not (parent and parent.CreateMaskTexture and icon.AddMaskTexture) then return nil end
    local ok, mask = pcall(parent.CreateMaskTexture, parent)
    if not (ok and mask) then return nil end
    mask:SetTexture(ROUND, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints(icon)
    icon:AddMaskTexture(mask)
    for i = 1, select("#", ...) do
        local t = select(i, ...)
        if t and t.AddMaskTexture then t:AddMaskTexture(mask) end
    end
    return mask
end

function W.Ink(parent, file, layer, sub)
    local t = W.Tex(parent, file, layer, sub)
    t:SetVertexColor(unpack(W.INK))
    return t
end

-- a dark inset under a control, so it stands out from the page
function W.Backing(parent, alpha, l, t, r, b, anchor)
    local tex = parent:CreateTexture(nil, "BACKGROUND", nil, -2)
    tex:SetColorTexture(0.06, 0.035, 0.015, alpha or 0.45)
    tex:SetPoint("TOPLEFT", anchor or parent, "TOPLEFT", l or 0, t or 0)
    tex:SetPoint("BOTTOMRIGHT", anchor or parent, "BOTTOMRIGHT", r or 0, b or 0)
    return tex
end

function W.Tooltip(frame, title, text)
    if not (title or text) then return end
    frame:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if title then GameTooltip:AddLine(title, 1, 0.86, 0.6) end
        if text then GameTooltip:AddLine(text, 0.9, 0.9, 0.9, true) end
        GameTooltip:Show()
    end)
    frame:HookScript("OnLeave", function() GameTooltip:Hide() end)
end

local function Click()
    PlaySound(SOUNDKIT and SOUNDKIT.U_CHAT_SCROLL_BUTTON or 1115)
end
W.Click = Click

-- Nine-slice from a square texture
function W.NineSlice(frame, file, texSize, corner, edge, layer, sub)
    -- every square texture we slice is a dark leather or iron well: text in
    -- it stays light on the notebook's paper (W.OnPaper)
    frame.dark = true
    local parts = {}
    local c = corner / texSize
    edge = edge or corner
    local coords = {
        { 0, c, 0, c }, { c, 1 - c, 0, c }, { 1 - c, 1, 0, c },
        { 0, c, c, 1 - c }, { c, 1 - c, c, 1 - c }, { 1 - c, 1, c, 1 - c },
        { 0, c, 1 - c, 1 }, { c, 1 - c, 1 - c, 1 }, { 1 - c, 1, 1 - c, 1 },
    }
    for i = 1, 9 do
        local t = W.Tex(frame, file, layer or "BACKGROUND", sub)
        t:SetTexCoord(unpack(coords[i]))
        parts[i] = t
    end
    local tl, tm, tr, ml, mm, mr, bl, bm, br = unpack(parts)
    tl:SetPoint("TOPLEFT") tl:SetSize(edge, edge)
    tr:SetPoint("TOPRIGHT") tr:SetSize(edge, edge)
    bl:SetPoint("BOTTOMLEFT") bl:SetSize(edge, edge)
    br:SetPoint("BOTTOMRIGHT") br:SetSize(edge, edge)
    tm:SetPoint("TOPLEFT", tl, "TOPRIGHT") tm:SetPoint("BOTTOMRIGHT", tr, "BOTTOMLEFT")
    bm:SetPoint("TOPLEFT", bl, "TOPRIGHT") bm:SetPoint("BOTTOMRIGHT", br, "BOTTOMLEFT")
    ml:SetPoint("TOPLEFT", tl, "BOTTOMLEFT") ml:SetPoint("BOTTOMRIGHT", bl, "TOPRIGHT")
    mr:SetPoint("TOPLEFT", tr, "BOTTOMLEFT") mr:SetPoint("BOTTOMRIGHT", br, "TOPRIGHT")
    mm:SetPoint("TOPLEFT", tl, "BOTTOMRIGHT") mm:SetPoint("BOTTOMRIGHT", br, "TOPLEFT")
    local obj = { parts = parts }
    function obj:SetVertexColor(r, g, b, a)
        for _, t in ipairs(parts) do t:SetVertexColor(r, g, b, a or 1) end
    end
    return obj
end

---------------------------------------------------------------------------
-- Three-slice along x: the caps keep their shape, the middle stretches
---------------------------------------------------------------------------

function W.ThreeSlice(parent, file, texW, capPx, capW, layer, sub)
    local c = capPx / texW
    local l = W.Tex(parent, file, layer, sub)
    local m = W.Tex(parent, file, layer, sub)
    local r = W.Tex(parent, file, layer, sub)
    l:SetTexCoord(0, c, 0, 1)
    m:SetTexCoord(c, 1 - c, 0, 1)
    r:SetTexCoord(1 - c, 1, 0, 1)
    l:SetPoint("TOPLEFT") l:SetPoint("BOTTOMLEFT") l:SetWidth(capW)
    r:SetPoint("TOPRIGHT") r:SetPoint("BOTTOMRIGHT") r:SetWidth(capW)
    m:SetPoint("TOPLEFT", l, "TOPRIGHT") m:SetPoint("BOTTOMRIGHT", r, "BOTTOMLEFT")
    local obj = { parts = { l, m, r } }
    function obj:SetVertexColor(cr, cg, cb, ca)
        for _, t in ipairs(self.parts) do t:SetVertexColor(cr, cg, cb, ca or 1) end
    end
    return obj
end

---------------------------------------------------------------------------
-- Section: a gold heading over a bronze rule led by a diamond
---------------------------------------------------------------------------

function W.Section(parent, title, w, h)
    local s = CreateFrame("Frame", nil, parent)
    s:SetSize(w, h)
    local t = W.Text(s, 16, W.GOLD, W.TITLE_FONT)
    t:SetPoint("TOPLEFT", 0, 0)
    t:SetText(title or "")
    t:SetShadowColor(0, 0, 0, 1)
    t:SetShadowOffset(1, -1)
    local rule = W.Tex(s, "f_rule", "ARTWORK")
    rule:SetPoint("TOPLEFT", t, "BOTTOMLEFT", -4, 1)
    rule:SetSize(math.min(w, 330), 16)
    s.title = t
    s.y = -30
    function s:Add(widget, height, x)
        widget:SetPoint("TOPLEFT", self, "TOPLEFT", x or 2, self.y)
        widget:SetPoint("RIGHT", self, "RIGHT", 0, 0)
        self.y = self.y - height
        return widget
    end
    return s
end

---------------------------------------------------------------------------
-- Check: a dark well in a bronze rim, ticked in the page's colour
---------------------------------------------------------------------------

function W.Check(parent, label, tip, get, set, onLeather)
    local f = CreateFrame("Button", nil, parent)
    f:SetHeight(22)
    local box = W.Tex(f, "f_check", "ARTWORK")
    box:SetSize(24, 24)
    box:SetPoint("LEFT", -4, 0)
    local tick = W.Tex(f, "f_tick", "OVERLAY")
    tick:SetSize(22, 22)
    tick:SetPoint("CENTER", box, "CENTER", 1, 1)
    local text = onLeather and W.GoldText(f, 12, W.FONT) or W.Text(f, 12)
    text:SetPoint("LEFT", box, "RIGHT", 3, 0)
    text:SetPoint("RIGHT", 0, 0)
    text:SetText(label)
    f.text = text
    if not onLeather then
        text:SetShadowColor(0, 0, 0, 0.9)
        text:SetShadowOffset(1, -1)
    end
    local hover = false

    local function paint()
        local on = get()
        tick:SetShown(on)
        tick:SetVertexColor(W.AccentInk(0.9))
        box:SetVertexColor(hover and 1 or 0.9, hover and 1 or 0.9, hover and 1 or 0.9)
        if onLeather then
            text:SetTextColor(unpack(hover and W.INK or W.GOLD))
        else
            text:SetTextColor(unpack(hover and { 1, 1, 1 } or W.INK))
        end
    end
    f:SetScript("OnClick", function()
        set(not get())
        Click()
    end)
    f:SetScript("OnEnter", function() hover = true paint() end)
    f:SetScript("OnLeave", function() hover = false paint() end)
    W.Tooltip(f, label, tip)
    function f:Refresh() paint() end
    W.OnAccent(paint)
    return W.Track(f)
end

---------------------------------------------------------------------------
-- Slider: a groove in a bronze rim, filled in the page's colour up to the
-- value, with a bronze rivet for a knob
---------------------------------------------------------------------------

-- the groove, its fill and the knob on a Slider; returns the painter
function W.SliderTrack(s, knobSize)
    local track = CreateFrame("Frame", nil, s)
    track:SetPoint("LEFT", 0, 0)
    track:SetPoint("RIGHT", 0, 0)
    track:SetHeight(16)
    track:SetFrameLevel(math.max(s:GetFrameLevel() - 1, 0))
    W.ThreeSlice(track, "f_track", 256, 16, 8, "BACKGROUND")
    local fill = CreateFrame("Frame", nil, track)
    fill:SetPoint("LEFT", 1, 0)
    fill:SetHeight(16)
    local paint = W.ThreeSlice(fill, "f_fill", 256, 12, 6, "ARTWORK")
    s:SetThumbTexture(ART .. "f_knob")
    s:GetThumbTexture():SetSize(knobSize or 20, knobSize or 20)
    W.OnAccent(function(r, g, b) paint:SetVertexColor(r, g, b, 1) end)
    local knob = knobSize or 20
    return function(p)
        -- up to the knob's centre, where the game draws it: the knob's centre
        -- runs from half a knob in to half a knob short of the end
        local w = knob / 2 + (s:GetWidth() - knob) * math.max(0, math.min(1, p)) - 1
        fill:SetShown(w >= 12)
        fill:SetWidth(math.max(w, 12))
    end
end

function W.Slider(parent, label, minV, maxV, step, get, set, fmt, tip)
    local f = CreateFrame("Frame", nil, parent)
    f:SetHeight(44)
    local text = W.Text(f, 12)
    text:SetPoint("TOPLEFT", 0, 0)
    text:SetText(label)
    text:SetShadowColor(0, 0, 0, 0.9)
    text:SetShadowOffset(1, -1)
    local value = W.Text(f, 14, W.GOLD, W.TITLE_FONT)
    value:SetPoint("TOPRIGHT", -2, 0)
    value:SetJustifyH("RIGHT")
    value:SetShadowColor(0, 0, 0, 1)
    value:SetShadowOffset(1, -1)

    local s = CreateFrame("Slider", nil, f)
    s:SetOrientation("HORIZONTAL")
    s:SetHeight(22)
    -- a clear gap under the label: the knob stands above the groove
    s:SetPoint("TOPLEFT", 0, -19)
    s:SetPoint("TOPRIGHT", 0, -19)
    s:SetMinMaxValues(minV, maxV)
    s:SetValueStep(step)
    if s.SetObeyStepOnDrag then s:SetObeyStepOnDrag(true) end
    s:EnableMouseWheel(true)
    local fillTo = W.SliderTrack(s)

    local format = fmt or function(v) return tostring(v) end
    local updating = false
    local function show(v)
        value:SetText(format(v))
        fillTo((v - minV) / (maxV - minV))
    end
    s:SetScript("OnValueChanged", function(_, v)
        v = math.floor(v / step + 0.5) * step
        show(v)
        if not updating and v ~= get() then set(v) end
    end)
    s:SetScript("OnMouseWheel", function(self, delta)
        self:SetValue(math.min(math.max(self:GetValue() + delta * step, minV), maxV))
    end)
    s:SetScript("OnSizeChanged", function() show(get()) end)
    W.Tooltip(s, label, tip)
    function f:Refresh()
        updating = true
        s:SetValue(get())
        updating = false
        show(get())
    end
    f:Refresh()
    f.slider = s
    return W.Track(f)
end

---------------------------------------------------------------------------
-- ScrollList: a column that scrolls with the wheel (24 px a step) or by
-- dragging the bronze rivet down a dark groove on its right. Rows go on
-- list.content, which is the list's width less the groove.
---------------------------------------------------------------------------

local SCROLL_STEP, BAR_W, KNOB = 24, 14, 14

function W.ScrollList(parent, w, h)
    local list = CreateFrame("Frame", nil, parent)
    list:SetSize(w, h)
    local view = CreateFrame("ScrollFrame", nil, list)
    view:SetPoint("TOPLEFT", 0, 0)
    view:SetPoint("BOTTOMRIGHT", -BAR_W, 0)
    local content = CreateFrame("Frame", nil, view)
    content:SetSize(w - BAR_W, 1)
    view:SetScrollChild(content)
    list.content = content

    local bar = CreateFrame("Frame", nil, list)
    bar:SetPoint("TOPRIGHT", 0, 0)
    bar:SetPoint("BOTTOMRIGHT", 0, 0)
    bar:SetWidth(BAR_W)
    local groove = bar:CreateTexture(nil, "BACKGROUND")
    groove:SetColorTexture(0.06, 0.035, 0.015, 0.55)
    groove:SetPoint("TOP", 0, -2)
    groove:SetPoint("BOTTOM", 0, 2)
    groove:SetWidth(4)
    local knob = CreateFrame("Button", nil, bar)
    knob:SetSize(KNOB, KNOB)
    local rivet = W.Tex(knob, "f_knob", "ARTWORK")
    rivet:SetAllPoints()

    local contentH, offset = 0, 0
    local function Max() return math.max(0, contentH - h) end
    local function Place()
        local max = Max()
        bar:SetShown(max > 0)
        view:SetVerticalScroll(offset)
        knob:ClearAllPoints()
        knob:SetPoint("TOP", bar, "TOP", 0, max > 0 and -(offset / max) * (h - KNOB) or 0)
    end
    function list:SetOffset(v)
        offset = math.min(math.max(v, 0), Max())
        Place()
    end
    function list:GetOffset() return offset end
    function list:Scroll(delta) self:SetOffset(offset - delta * SCROLL_STEP) end
    function list:SetContentHeight(v)
        contentH = v
        content:SetHeight(math.max(v, 1))
        self:SetOffset(offset)
    end

    list:EnableMouseWheel(true)
    list:SetScript("OnMouseWheel", function(self, delta) self:Scroll(delta) end)
    -- the rivet follows the cursor while held
    local drag
    local function CursorY()
        local _, y = GetCursorPosition()
        return y / (knob:GetEffectiveScale() or 1)
    end
    knob:SetScript("OnMouseDown", function() drag = { y = CursorY(), from = offset } end)
    knob:SetScript("OnMouseUp", function() drag = nil end)
    knob:SetScript("OnHide", function() drag = nil end)
    knob:SetScript("OnUpdate", function()
        if not drag then return end
        local track = h - KNOB
        if track > 0 then list:SetOffset(drag.from + (drag.y - CursorY()) / track * Max()) end
    end)
    Place()
    return list
end

---------------------------------------------------------------------------
-- Button: an iron plate in a bronze rim; lit in the page's colour on hover
---------------------------------------------------------------------------

-- Forever's dark button (common-button-tertiary, 46 by 34): its rounded ends
-- kept, its middle stretched, on `b`; false where the client lacks it
local TERTIARY, TERTIARY_E = "common-button-tertiary-normal-c60", 10 / 46
function W.ForeverButtonArt(b, layer)
    local l = b:CreateTexture(nil, layer or "BACKGROUND", nil, 0)
    if not W.AtlasPart(l, TERTIARY, 0, TERTIARY_E, 0, 1) then
        l:Hide()
        return false
    end
    local m = b:CreateTexture(nil, layer or "BACKGROUND", nil, 0)
    local r = b:CreateTexture(nil, layer or "BACKGROUND", nil, 0)
    W.AtlasPart(m, TERTIARY, TERTIARY_E, 1 - TERTIARY_E, 0, 1)
    W.AtlasPart(r, TERTIARY, 1 - TERTIARY_E, 1, 0, 1)
    l:SetPoint("TOPLEFT") l:SetPoint("BOTTOMLEFT") l:SetWidth(8)
    r:SetPoint("TOPRIGHT") r:SetPoint("BOTTOMRIGHT") r:SetWidth(8)
    m:SetPoint("TOPLEFT", l, "TOPRIGHT") m:SetPoint("BOTTOMRIGHT", r, "BOTTOMLEFT")
    b.dark = true -- its words stay light on the paper
    b.pieces = { l, m, r }
    return true
end

function W.Button(parent, label, width, onClick)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(width or 120, 26)
    local forever = W.ForeverButtonArt(b)
    if not forever then W.NineSlice(b, "f_button", 128, 24, 10, "BACKGROUND", 0) end
    local glow = W.Tex(b, "f_tab_glow", "ARTWORK")
    glow:SetPoint("TOPLEFT", 3, -3)
    glow:SetPoint("BOTTOMRIGHT", -3, 3)
    glow:SetAlpha(0)
    local text = W.Text(b, 12, forever and W.GOLD or W.INK)
    text:SetPoint("CENTER", 0, 0)
    text:SetJustifyH("CENTER")
    text:SetText(label)
    text:SetShadowColor(0, 0, 0, 1)
    text:SetShadowOffset(1, -1)
    b.text = text
    b:SetScript("OnEnter", function() glow:SetAlpha(0.3) end)
    b:SetScript("OnLeave", function() glow:SetAlpha(0) end)
    b:SetScript("OnMouseDown", function() text:SetPoint("CENTER", 1, -1) end)
    b:SetScript("OnMouseUp", function() text:SetPoint("CENTER", 0, 0) end)
    b:SetScript("OnClick", function(self)
        Click()
        onClick(self)
    end)
    W.OnAccent(function(r, g, bb) glow:SetVertexColor(r, g, bb) end)
    return b
end

---------------------------------------------------------------------------
-- Selector:  label ............  <  value  >   (value in a dark well)
---------------------------------------------------------------------------

-- opts: leather (gold label on the cover), boxWidth, fontOf(value) for values
-- written in another alphabet
local dropdown -- the one list of choices (W.OpenDropdown, below)

function W.Selector(parent, label, values, nameOf, get, set, extraWidth, opts)
    opts = opts or {}
    local f = CreateFrame("Frame", nil, parent)
    f:SetHeight(26)
    local text = opts.leather and W.GoldText(f, 12, W.FONT) or W.Text(f, 12)
    text:SetPoint("LEFT", 0, 0)
    text:SetText(label)
    text:SetShadowColor(0, 0, 0, 0.9)
    text:SetShadowOffset(1, -1)
    local box = CreateFrame("Frame", nil, f)
    box:SetPoint("RIGHT", -(extraWidth or 0), 0)
    box:SetSize(opts.boxWidth or 140, 24)
    -- the value: a click opens the list of choices (W.OpenDropdown)
    local well = CreateFrame("Button", nil, box)
    well:SetPoint("TOPLEFT", 18, 1)
    well:SetPoint("BOTTOMRIGHT", -18, -1)
    W.NineSlice(well, "f_inset", 128, 24, 9, "BACKGROUND", 0)
    -- on the well itself: a child frame draws over its parent's text
    local valueText = W.Text(well, 12, W.INK)
    valueText:SetPoint("LEFT", 6, 0)
    valueText:SetPoint("RIGHT", -6, 0)
    valueText:SetJustifyH("CENTER")
    if valueText.SetWordWrap then valueText:SetWordWrap(false) end
    f.box, f.well, f.valueText, f.label = box, well, valueText, text
    f.listWidth, f.listRight = opts.listWidth, opts.listRight -- the list wider than the box (long names)
    well:SetScript("OnClick", function() W.OpenDropdown(f, values, opts.listNameOf or nameOf, get, set, opts.fontOf) end)
    well:SetScript("OnEnter", function() valueText:SetTextColor(1, 0.86, 0.6) end)
    well:SetScript("OnLeave", function() valueText:SetTextColor(unpack(W.INK)) end)
    -- the selector gone (its page closed): its list too
    f:HookScript("OnHide", function()
        if dropdown and dropdown.owner == f then dropdown:Hide() end
    end)

    local function index()
        local cur = get()
        for i, v in ipairs(values) do if v == cur then return i end end
        return 1
    end
    local function arrow(dir)
        local a = CreateFrame("Button", nil, box)
        a:SetSize(20, 20)
        a:SetPoint(dir < 0 and "LEFT" or "RIGHT", 0, 0)
        local t = W.Tex(a, "f_arrow", "ARTWORK")
        t:SetVertexColor(0.85, 0.85, 0.85)
        t:SetAllPoints()
        if dir < 0 then t:SetTexCoord(1, 0, 0, 1) end
        a:SetScript("OnEnter", function() t:SetVertexColor(1, 1, 1) end)
        a:SetScript("OnLeave", function() t:SetVertexColor(0.85, 0.85, 0.85) end)
        a:SetScript("OnClick", function()
            if #values == 0 then return end
            set(values[(index() - 1 + dir) % #values + 1])
            Click()
        end)
    end
    arrow(-1)
    arrow(1)
    box:EnableMouseWheel(true)
    box:SetScript("OnMouseWheel", function(_, delta)
        if #values == 0 then return end
        set(values[(index() - 1 - delta) % #values + 1])
    end)
    function f:Refresh()
        local v = get()
        if opts.fontOf then valueText:SetFont(opts.fontOf(v) or W.FONT, 12, "") end
        valueText:SetText(v ~= nil and nameOf(v) or "")
    end
    f:Refresh()
    return W.Track(f)
end

---------------------------------------------------------------------------
-- Dropdown: a selector's value opens the list of its choices under it, one
-- list for all selectors. A click picks and closes it; a click outside or
-- Escape closes it. More than DROPDOWN_ROWS choices scroll.
---------------------------------------------------------------------------

W.DROPDOWN_ROW = 20
local DROPDOWN_ROWS = 10

local function DropdownFrame()
    if dropdown then return dropdown end
    -- the rest of the screen: a click there closes the list
    local catcher = CreateFrame("Button", nil, UIParent)
    catcher:SetAllPoints(UIParent)
    catcher:SetFrameStrata("FULLSCREEN_DIALOG")
    catcher:Hide()
    local d = CreateFrame("Frame", nil, UIParent)
    d:SetFrameStrata("FULLSCREEN_DIALOG")
    d:SetFrameLevel((catcher:GetFrameLevel() or 0) + 10)
    d:EnableMouse(true)
    d:Hide()
    W.Backing(d, 0.96)
    W.NineSlice(d, "f_inset", 128, 24, 9, "BACKGROUND", 0)
    d.catcher, d.rows, d.lists = catcher, {}, {}
    catcher:SetScript("OnClick", function() d:Hide() end)
    d:SetScript("OnHide", function(self)
        catcher:Hide()
        self.owner = nil
    end)
    -- Escape closes the list, not the window under it; other keys go on
    d:EnableKeyboard(true)
    d:SetScript("OnKeyDown", function(self, key)
        local esc = key == "ESCAPE"
        if self.SetPropagateKeyboardInput then pcall(self.SetPropagateKeyboardInput, self, not esc) end
        if esc then self:Hide() end
    end)
    dropdown = d
    return d
end

-- the open list (or nil before the first)
function W.Dropdown() return dropdown end

local function Row(d, i)
    local r = d.rows[i]
    if r then return r end
    r = CreateFrame("Button", nil, d)
    r:SetHeight(W.DROPDOWN_ROW)
    r.mark = r:CreateTexture(nil, "BACKGROUND")
    r.mark:SetAllPoints()
    r.mark:SetColorTexture(0.85, 0.62, 0.25, 0.22)
    r.lit = r:CreateTexture(nil, "HIGHLIGHT")
    r.lit:SetAllPoints()
    r.lit:SetColorTexture(1, 0.86, 0.6, 0.14)
    r.text = W.Text(r, 12, W.INK)
    r.text:SetPoint("LEFT", 8, 0)
    r.text:SetPoint("RIGHT", -6, 0)
    r.text:SetJustifyH("LEFT")
    if r.text.SetWordWrap then r.text:SetWordWrap(false) end
    r:SetScript("OnClick", function(self)
        local pick = self.pick
        d:Hide()
        if pick then pick() end
    end)
    d.rows[i] = r
    return r
end

-- open owner's list of values under its box (closes it if it is open)
function W.OpenDropdown(owner, values, nameOf, get, set, fontOf)
    local d = DropdownFrame()
    if d:IsShown() and d.owner == owner then d:Hide() return end
    local n = #values
    if n == 0 then return end
    local width = math.max(owner.listWidth or owner.box:GetWidth() or 140, 140)
    local shownN = math.min(n, DROPDOWN_ROWS)
    local h = shownN * W.DROPDOWN_ROW
    -- a scroll list per size (frames can't be freed)
    local key = width .. "x" .. h
    local list = d.lists[key]
    if not list then
        list = W.ScrollList(d, width - 8, h)
        list:SetPoint("TOPLEFT", 4, -4)
        d.lists[key] = list
    end
    for k, other in pairs(d.lists) do other:SetShown(k == key) end
    d.scroll = list
    d:SetSize(width, h + 8)
    d:ClearAllPoints()
    local below = (owner.box:GetBottom() or 1000) > h + 40
    local side = owner.listRight and "RIGHT" or "LEFT" -- a wide list kept to its box's right edge
    if below then
        d:SetPoint("TOP" .. side, owner.box, "BOTTOM" .. side, 0, -2)
    else
        d:SetPoint("BOTTOM" .. side, owner.box, "TOP" .. side, 0, 2)
    end
    local cur, curIndex = get(), 1
    local rowW = (width - 8) - (n > DROPDOWN_ROWS and 14 or 0)
    for i = 1, math.max(n, #d.rows) do
        local r = Row(d, i)
        if i <= n then
            local v = values[i]
            r:SetParent(list.content)
            r:SetWidth(rowW)
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", list.content, "TOPLEFT", 0, -(i - 1) * W.DROPDOWN_ROW)
            r.text:SetText(nameOf(v))
            if fontOf then r.text:SetFont(fontOf(v) or W.FONT, 12, "") else r.text:SetFont(W.FONT, 12, "") end
            r.current = v == cur
            if r.current then curIndex = i end
            r.mark:SetShown(r.current)
            r.text:SetTextColor(unpack(r.current and { 1, 0.86, 0.6 } or W.INK))
            r.pick = function()
                set(v)
                Click()
                if owner.Refresh then owner:Refresh() end
            end
            r:Show()
        else
            r.pick, r.current = nil, nil
            r:Hide()
        end
    end
    list:SetContentHeight(n * W.DROPDOWN_ROW)
    -- the current choice in sight, a few rows from the top
    list:SetOffset((curIndex - 4) * W.DROPDOWN_ROW)
    d.owner = owner
    d.catcher:Show()
    d:Show()
    Click()
end

---------------------------------------------------------------------------
-- Colour: gems; the chosen one ringed in bronze
---------------------------------------------------------------------------

local function OpenPicker(r, g, b, onChange)
    local function current() return ColorPickerFrame:GetColorRGB() end
    local function cancel(previous)
        local p = previous or ColorPickerFrame.previousValues
        if type(p) == "table" then onChange(p.r or p[1] or r, p.g or p[2] or g, p.b or p[3] or b) end
    end
    if ColorPickerFrame.SetupColorPickerAndShow then
        ColorPickerFrame:SetupColorPickerAndShow({
            r = r, g = g, b = b, hasOpacity = false,
            swatchFunc = function() onChange(current()) end,
            cancelFunc = function(previous) cancel(previous) end,
        })
    else
        ColorPickerFrame.hasOpacity = false
        ColorPickerFrame.previousValues = { r = r, g = g, b = b }
        ColorPickerFrame.func = function() onChange(current()) end
        ColorPickerFrame.cancelFunc = function(previous) cancel(previous) end
        ColorPickerFrame:SetColorRGB(r, g, b)
        ShowUIPanel(ColorPickerFrame)
    end
end

W.PRESETS = {
    { 1.00, 0.55, 0.10 }, { 1.00, 0.82, 0.18 }, { 0.30, 0.95, 0.30 }, { 0.20, 0.85, 0.75 },
    { 0.30, 0.60, 1.00 }, { 0.70, 0.40, 1.00 }, { 1.00, 0.35, 0.60 }, { 0.95, 0.20, 0.15 },
    { 1.00, 1.00, 1.00 },
}

local function Same(c, r, g, b)
    return math.abs(c.r - r) < 0.02 and math.abs(c.g - g) < 0.02 and math.abs(c.b - b) < 0.02
end

function W.ColorRow(parent, label, tip, get, set)
    local f = CreateFrame("Frame", nil, parent)
    f:SetHeight(38)
    local text = W.Text(f, 12)
    text:SetPoint("LEFT", 0, 0)
    text:SetText(label)
    text:SetShadowColor(0, 0, 0, 0.9)
    text:SetShadowOffset(1, -1)

    local loop = W.Tex(f, "f_ring", "OVERLAY")
    loop:SetSize(25, 25)

    local function dab(size, x, color, onClick)
        local b = CreateFrame("Button", nil, f)
        b:SetSize(size, size)
        b:SetPoint("LEFT", x, 0)
        local t = W.Tex(b, "f_gem", "ARTWORK")
        t:SetAllPoints()
        if color then t:SetVertexColor(color[1], color[2], color[3]) end
        b.tex = t
        b:SetScript("OnClick", function() onClick() Click() end)
        b:SetScript("OnEnter", function() t:ClearAllPoints() t:SetPoint("CENTER") t:SetSize(size + 3, size + 3) end)
        b:SetScript("OnLeave", function() t:ClearAllPoints() t:SetAllPoints() end)
        return b
    end

    local main = dab(34, 48, nil, function()
        local c = get()
        OpenPicker(c.r, c.g, c.b, function(r, g, b) set(r, g, b) end)
    end)
    W.Tooltip(main, label, tip)
    local presets = {}
    for i, c in ipairs(W.PRESETS) do
        -- close set, to fit a column of the notebook
        presets[i] = dab(17, 88 + (i - 1) * 19, c, function() set(c[1], c[2], c[3]) end)
        presets[i].color = c
    end

    function f:Refresh()
        local c = get()
        main.tex:SetVertexColor(c.r, c.g, c.b)
        loop:Hide()
        for _, p in ipairs(presets) do
            if Same(c, p.color[1], p.color[2], p.color[3]) then
                loop:ClearAllPoints()
                loop:SetPoint("CENTER", p, "CENTER", 0, 0)
                loop:Show()
            end
        end
    end
    f:Refresh()
    return W.Track(f)
end

---------------------------------------------------------------------------
-- Stamps in a row (the plate's states): small plates, the chosen one lit
---------------------------------------------------------------------------

function W.Stamps(parent, items, get, set)
    local f = CreateFrame("Frame", nil, parent)
    f:SetHeight(24)
    local buttons = {}
    local function paint()
        for _, b in ipairs(buttons) do
            local on = get() == b.value
            b.glow:SetAlpha(on and 0.35 or 0)
            b.text:SetTextColor(unpack(on and { 1, 1, 1 } or W.INK_SOFT))
        end
    end
    local count = #items
    for i, item in ipairs(items) do
        local b = CreateFrame("Button", nil, f)
        b:SetHeight(24)
        b.value = item[1]
        if not W.ForeverButtonArt(b) then W.NineSlice(b, "f_button", 128, 24, 8, "BACKGROUND", 0) end
        b.glow = W.Tex(b, "f_tab_glow", "ARTWORK")
        b.glow:SetPoint("TOPLEFT", 2, -2)
        b.glow:SetPoint("BOTTOMRIGHT", -2, 2)
        b.text = W.Text(b, 11)
        b.text:SetPoint("CENTER")
        b.text:SetJustifyH("CENTER")
        b.text:SetText(item[2])
        b.text:SetShadowColor(0, 0, 0, 1)
        b.text:SetShadowOffset(1, -1)
        b:SetScript("OnClick", function() set(item[1]) paint() Click() end)
        buttons[i] = b
    end
    f:SetScript("OnSizeChanged", function(_, w)
        local bw = (w - (count - 1) * 4) / count
        for i, b in ipairs(buttons) do
            b:ClearAllPoints()
            b:SetPoint("LEFT", (i - 1) * (bw + 4), 0)
            b:SetWidth(bw)
        end
    end)
    W.OnAccent(function(r, g, b)
        for _, btn in ipairs(buttons) do btn.glow:SetVertexColor(r, g, b) end
        paint()
    end)
    function f:Refresh() paint() end
    return W.Track(f)
end

---------------------------------------------------------------------------
-- Plate: a dark picture in a bronze frame, with bracket corners
---------------------------------------------------------------------------

function W.Plate(parent, w, h)
    local p = CreateFrame("Frame", nil, parent)
    p:SetSize(w, h)
    W.NineSlice(p, "f_plate", 128, 24, 10, "BACKGROUND", 0)
    local corners = {
        { "TOPLEFT", 0, 1, 0, 1 }, { "TOPRIGHT", 1, 0, 0, 1 },
        { "BOTTOMLEFT", 0, 1, 1, 0 }, { "BOTTOMRIGHT", 1, 0, 1, 0 },
    }
    for _, c in ipairs(corners) do
        local t = W.Tex(p, "f_corner", "OVERLAY", 2)
        t:SetSize(20, 20)
        t:SetPoint(c[1], c[1]:find("LEFT") and -3 or 3, c[1]:find("TOP") and 3 or -3)
        t:SetTexCoord(c[2], c[3], c[4], c[5])
    end
    return p
end

---------------------------------------------------------------------------
-- Forever's frames, shared by the notebook and the weapon and pole window:
-- the bronze background in the studded diamond-metal frame, the bar across
-- the top, the red close button, dark panels in a bronze rim and the red
-- buttons. Each falls back to our own leather where the client lacks the art.
---------------------------------------------------------------------------

local FRAME = "ui-frame-diamondmetal-"
-- a piece of the studded frame by the name the client has ("_" and "!" lead
-- the names of the pieces drawn to tile)
function W.FramePiece(part)
    local lead = ""
    if part:find("^edge[tb]") or part == "header-tile" then lead = "_" elseif part:find("^edge") then lead = "!" end
    return W.ResolveAtlas(lead .. FRAME .. part .. "-c60")
end

-- the bronze body and the studded frame round `f`, `width` by `height`, its
-- pieces `edge` square; true when it got Forever's frame
function W.ForeverFrame(f, width, height, edge)
    edge = edge or 40
    local shadow = W.Tex(f, "fx_halo", "BACKGROUND", -8)
    shadow:SetPoint("TOPLEFT", -60, 50)
    shadow:SetPoint("BOTTOMRIGHT", 60, -70)
    shadow:SetVertexColor(0, 0, 0, 0.7)
    local body = f:CreateTexture(nil, "BACKGROUND", nil, -7)
    body:SetPoint("TOPLEFT", 10, -10)
    body:SetPoint("BOTTOMRIGHT", -10, 10)
    if not W.SetAtlas(body, "heavybronze-frame-background-c60") then
        body:SetColorTexture(0.11, 0.075, 0.05, 0.98)
    end
    f.body = body
    local P = W.FramePiece
    local corner = P("cornertopleft")
    local top, bottom = P("edgetop"), P("edgebottom")
    local left, right = P("edgeleft"), P("edgeright")
    if not (corner and top and bottom and left and right) then
        W.NineSlice(f, "f_plate", 128, 24, 10, "BORDER", 0)
        return false
    end
    -- the studded sides, laid stud after stud, then the corners over them
    W.AtlasTiles(f, top, edge, 0, width - 2 * edge, edge, edge, false)
    W.AtlasTiles(f, bottom, edge, height - edge, width - 2 * edge, edge, edge, false)
    W.AtlasTiles(f, left, 0, edge, height - 2 * edge, edge, edge, true)
    W.AtlasTiles(f, right, width - edge, edge, height - 2 * edge, edge, edge, true)
    for _, c in ipairs({ { "topleft", "TOPLEFT" }, { "topright", "TOPRIGHT" },
        { "bottomleft", "BOTTOMLEFT" }, { "bottomright", "BOTTOMRIGHT" } }) do
        local t = f:CreateTexture(nil, "BORDER", nil, 1)
        W.SetAtlas(t, P("corner" .. c[1]) or corner)
        t:SetSize(edge, edge)
        t:SetPoint(c[2])
    end
    f.framed = true
    return true
end

-- the bar across the top, from x0 to x1, y down, h high
function W.ForeverHeaderBar(f, x0, x1, y, h)
    local w = h * 64 / 78
    local P = W.FramePiece
    local cl, cr, tile = P("header-cornerleft"), P("header-cornerright"), P("header-tile")
    if not (cl and cr and tile) then
        local bar = CreateFrame("Frame", nil, f)
        bar:SetPoint("TOPLEFT", x0, -y)
        bar:SetSize(x1 - x0, h)
        W.NineSlice(bar, "f_inset", 128, 24, 9, "BORDER", 0)
        return bar
    end
    local l = f:CreateTexture(nil, "BORDER", nil, 2)
    W.SetAtlas(l, cl)
    l:SetSize(w, h)
    l:SetPoint("TOPLEFT", x0, -y)
    local r = f:CreateTexture(nil, "BORDER", nil, 2)
    W.SetAtlas(r, cr)
    r:SetSize(w, h)
    r:SetPoint("TOPLEFT", x1 - w, -y)
    W.AtlasTiles(f, tile, x0 + w, y, x1 - x0 - 2 * w, w, h, false, "BORDER", 2)
end

-- Forever's red round close button at the frame's top right; hides `f`
function W.ForeverClose(f, x, y)
    local close = CreateFrame("Button", nil, f)
    close:SetSize(30, 30)
    close:SetPoint("TOPRIGHT", x or -16, y or -21)
    local t = W.Atlas(close, "128-redbutton-exit-c60", "ARTWORK", 0, "f_close")
    t:SetAllPoints()
    local dim = t.atlas and 1 or 0.88
    t:SetVertexColor(dim, dim, dim)
    close:SetScript("OnEnter", function() t:SetVertexColor(1, 1, 1) end)
    close:SetScript("OnLeave", function() t:SetVertexColor(dim, dim, dim) end)
    close:SetScript("OnClick", function() f:Hide() end)
    if t.atlas then
        local lit = close:CreateTexture(nil, "HIGHLIGHT")
        lit:SetAllPoints()
        W.SetAtlas(lit, "128-redbutton-exit-c60")
        lit:SetBlendMode("ADD")
        lit:SetAlpha(0.3)
    end
    W.Tooltip(close, CLOSE or "Close")
    close.tex = t
    return close
end

-- A dark panel in a bronze rim with Forever's corner brackets (as the found
-- card), `w` by `h`; our plate where the client lacks the art. Its words
-- stay light. bracket: the brackets' size (30) and how far out they reach (8).
function W.ForeverPanel(parent, w, h, bracket, out)
    local p = CreateFrame("Frame", nil, parent)
    p:SetSize(w, h)
    p.dark = true
    local rim = W.AtlasNineSlice(p, "heavybronze-frame-basic-c60", 20, 20, 3, "BORDER", 0)
    if not rim then
        W.NineSlice(p, "f_plate", 128, 24, 10, "BACKGROUND", 0)
        return p
    end
    local fill = p:CreateTexture(nil, "BACKGROUND", nil, 0)
    fill:SetPoint("TOPLEFT", 4, -4)
    fill:SetPoint("BOTTOMRIGHT", -4, 4)
    fill:SetColorTexture(0.045, 0.03, 0.02, 0.92)
    -- a faint light from above, so the well isn't flat black
    local shine = W.Tex(p, "fx_halo", "BACKGROUND", 1)
    shine:SetPoint("TOPLEFT", 4, -4)
    shine:SetPoint("BOTTOMRIGHT", -4, 4)
    shine:SetVertexColor(0.55, 0.38, 0.2, 0.22)
    shine:SetBlendMode("ADD")
    for _, corner in ipairs({ "tl", "tr", "bl", "br" }) do
        local name = "heavybronze-horz-cornerbracket-" .. corner .. "-c60"
        if W.HasAtlas(name) then
            local t = W.Atlas(p, name, "BORDER", 1)
            local size, o = bracket or 30, out or 8
            t:SetSize(size, size)
            local v = corner:sub(1, 1) == "t" and "TOP" or "BOTTOM"
            local hz = corner:sub(2, 2) == "l" and "LEFT" or "RIGHT"
            t:SetPoint(v .. hz, hz == "LEFT" and -o or o, v == "TOP" and o or -o)
        end
    end
    p.rim = rim
    return p
end

-- The notebook's panels: a dark Forever panel with its title on Forever's
-- category bar, settings under it, subheadings between them; the page's own
-- header on Forever's brown ribbon. Each falls back to our own art.
W.PANEL = { PAD = 18, TOP = 38, BOTTOM = 12, GAP = 10, SUB = 22, BRACKET = 22, OUT = 3 }

-- the title bar: the top band of the options' category header (rows 0 to
-- 32 of its 144), its ends kept, an icon in a bronze ring, gold words and a
-- quiet hint on the right
local STRIP, STRIP_V, STRIP_E = "options_categoryheader_1-c60", 32 / 144, 12 / 199
function W.PanelStrip(parent, title, icon, hint)
    local s = CreateFrame("Frame", nil, parent)
    s:SetHeight(24)
    local cap = 9
    local l = s:CreateTexture(nil, "ARTWORK", nil, 0)
    if W.AtlasPart(l, STRIP, 0, STRIP_E, 0, STRIP_V) then
        local m = s:CreateTexture(nil, "ARTWORK", nil, 0)
        local r = s:CreateTexture(nil, "ARTWORK", nil, 0)
        W.AtlasPart(m, STRIP, STRIP_E, 1 - STRIP_E, 0, STRIP_V)
        W.AtlasPart(r, STRIP, 1 - STRIP_E, 1, 0, STRIP_V)
        l:SetPoint("TOPLEFT") l:SetPoint("BOTTOMLEFT") l:SetWidth(cap)
        r:SetPoint("TOPRIGHT") r:SetPoint("BOTTOMRIGHT") r:SetWidth(cap)
        m:SetPoint("TOPLEFT", l, "TOPRIGHT") m:SetPoint("BOTTOMRIGHT", r, "BOTTOMLEFT")
        s.pieces = { l, m, r }
    else
        l:SetAllPoints()
        l:SetColorTexture(0.03, 0.02, 0.01, 0.9)
        local line = s:CreateTexture(nil, "ARTWORK", nil, 1)
        line:SetPoint("BOTTOMLEFT") line:SetPoint("BOTTOMRIGHT") line:SetHeight(1)
        line:SetColorTexture(0.6, 0.45, 0.25, 0.8)
        s.pieces = { l }
    end
    local x = 10
    if icon then
        local ic = s:CreateTexture(nil, "OVERLAY", nil, 0)
        ic:SetSize(15, 15)
        ic:SetPoint("CENTER", s, "LEFT", 14, 0)
        ic:SetTexture(icon)
        ic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        W.Round(ic)
        local ring = W.Atlas(s, "profession-ring-frame-c60", "OVERLAY", 1, "f_navring")
        ring:SetSize(23, 23)
        ring:SetPoint("CENTER", ic, "CENTER")
        s.icon, s.ring = ic, ring
        x = 28
    end
    local t = W.GoldText(s, 14, W.TITLE_FONT)
    t:SetPoint("LEFT", x, 0)
    t:SetText(title or "")
    if t.SetWordWrap then t:SetWordWrap(false) end
    s.title = t
    if hint then
        local h = W.Text(s, 10, W.TAN)
        h:SetPoint("RIGHT", -10, 0)
        h:SetJustifyH("RIGHT")
        h:SetText(hint)
        if h.SetWordWrap then h:SetWordWrap(false) end
        t:SetPoint("RIGHT", h, "LEFT", -8, 0)
        s.hint = h
    else
        t:SetPoint("RIGHT", -10, 0)
    end
    return s
end

-- a dark bar under a row of things (the tabs): the same band as the title
-- bar, its ends kept; our own dark fill and line where the client lacks it
function W.DarkBar(f)
    local cap = 9
    local l = f:CreateTexture(nil, "BACKGROUND", nil, 0)
    if W.AtlasPart(l, STRIP, 0, STRIP_E, 0, STRIP_V) then
        local m = f:CreateTexture(nil, "BACKGROUND", nil, 0)
        local r = f:CreateTexture(nil, "BACKGROUND", nil, 0)
        W.AtlasPart(m, STRIP, STRIP_E, 1 - STRIP_E, 0, STRIP_V)
        W.AtlasPart(r, STRIP, 1 - STRIP_E, 1, 0, STRIP_V)
        l:SetPoint("TOPLEFT") l:SetPoint("BOTTOMLEFT") l:SetWidth(cap)
        r:SetPoint("TOPRIGHT") r:SetPoint("BOTTOMRIGHT") r:SetWidth(cap)
        m:SetPoint("TOPLEFT", l, "TOPRIGHT") m:SetPoint("BOTTOMRIGHT", r, "BOTTOMLEFT")
        f.bar = { l, m, r }
    else
        l:SetAllPoints()
        l:SetColorTexture(0.05, 0.03, 0.015, 0.92)
        local line = f:CreateTexture(nil, "BACKGROUND", nil, 1)
        line:SetPoint("BOTTOMLEFT") line:SetPoint("BOTTOMRIGHT") line:SetHeight(1)
        line:SetColorTexture(0.6, 0.45, 0.25, 0.8)
        f.bar = { l, line }
    end
    return f.bar
end

-- a subheading: small words in old gold (red-brown on the paper), then
-- Forever's divider with its diamond ends to the right edge
local DIVIDER, DIVIDER_E = "bank-divider-c60", 16 / 432
function W.SubHead(parent, title)
    local f = CreateFrame("Frame", nil, parent)
    f:SetHeight(16)
    local t = W.Text(f, 11, { 0.92, 0.76, 0.46 })
    t:SetPoint("LEFT", 0, 0)
    t:SetText(title or "")
    if t.SetWordWrap then t:SetWordWrap(false) end
    f.text = t
    local l = f:CreateTexture(nil, "ARTWORK", nil, 0)
    if W.AtlasPart(l, DIVIDER, 0, DIVIDER_E, 0, 1) then
        local m = f:CreateTexture(nil, "ARTWORK", nil, 0)
        local r = f:CreateTexture(nil, "ARTWORK", nil, 0)
        W.AtlasPart(m, DIVIDER, DIVIDER_E, 1 - DIVIDER_E, 0, 1)
        W.AtlasPart(r, DIVIDER, 1 - DIVIDER_E, 1, 0, 1)
        for _, p in ipairs({ l, m, r }) do p:SetHeight(8) end
        l:SetWidth(8) r:SetWidth(8)
        l:SetPoint("LEFT", t, "RIGHT", 8, -1)
        r:SetPoint("RIGHT", f, "RIGHT", 0, -1)
        m:SetPoint("LEFT", l, "RIGHT") m:SetPoint("RIGHT", r, "LEFT")
        f.rule = { l, m, r }
    else
        l:SetTexture(ART .. "f_rule")
        l:SetHeight(12)
        l:SetPoint("LEFT", t, "RIGHT", 6, -1)
        l:SetPoint("RIGHT", f, "RIGHT", 0, -1)
        f.rule = { l }
    end
    return f
end

-- A panel: Forever's dark panel with the title bar, `w` wide; `h` tall, or
-- as tall as what is added (h nil). p:Add(widget, height, x) lays a row
-- (PAD in from both sides), p:Sub(title) a subheading, p:Skip(px) a gap,
-- p:Below(other) puts it under another panel.
function W.Panel(parent, title, w, h, icon, hint)
    local P = W.PANEL
    local p = W.ForeverPanel(parent, w, h or P.TOP + P.BOTTOM, P.BRACKET, P.OUT)
    p.fit = h == nil
    local strip = W.PanelStrip(p, title, icon, hint)
    strip:SetPoint("TOPLEFT", 4, -4)
    strip:SetPoint("TOPRIGHT", -4, -4)
    p.strip, p.title = strip, strip.title
    p.y = -P.TOP
    p.inner = w - 2 * P.PAD
    local function grow(self)
        if self.fit then self:SetHeight(-self.y + P.BOTTOM) end
    end
    function p:Add(widget, height, x)
        widget:SetPoint("TOPLEFT", self, "TOPLEFT", P.PAD + (x or 0), self.y)
        widget:SetPoint("RIGHT", self, "RIGHT", -P.PAD, 0)
        self.y = self.y - height
        grow(self)
        return widget
    end
    function p:Sub(text)
        local sub = W.SubHead(self, text)
        sub:SetPoint("TOPLEFT", self, "TOPLEFT", P.PAD, self.y - 1)
        sub:SetPoint("RIGHT", self, "RIGHT", -P.PAD, 0)
        self.y = self.y - P.SUB
        grow(self)
        self.subs = self.subs or {}
        self.subs[#self.subs + 1] = sub
        return sub
    end
    function p:Skip(px)
        self.y = self.y - px
        grow(self)
    end
    function p:Below(other, gap)
        self:SetPoint("TOPLEFT", other, "BOTTOMLEFT", 0, -(gap or P.GAP))
        return self
    end
    return p
end

-- The page's header: Forever's brown ribbon fading to the right, an icon in
-- a bronze frame, a gold title and a line under it
local RIBBON = "legacy-challenge-cards-ribbon-brown-c60"
function W.Ribbon(parent, w, title, sub, icon)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(w, 36)
    f.dark = true
    local bg = f:CreateTexture(nil, "BACKGROUND", nil, 0)
    bg:SetAllPoints()
    -- most of its dark band: the fade ends past the words
    if not W.AtlasPart(bg, RIBBON, 0, 0.86, 0, 1) then
        bg:SetTexture(ART .. "fx_halo")
        bg:SetVertexColor(0.1, 0.06, 0.03, 0.85)
    end
    f.bg = bg
    local x = 10
    if icon then
        local ic = f:CreateTexture(nil, "ARTWORK", nil, 0)
        ic:SetSize(26, 26)
        ic:SetPoint("LEFT", 5, 0)
        ic:SetTexture(icon)
        ic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        local fr = W.Atlas(f, "legacy-tree-frame-icon-frame-c60", "ARTWORK", 1)
        fr:SetSize(32, 32)
        fr:SetPoint("CENTER", ic, "CENTER")
        if not fr.atlas then fr:Hide() end
        f.icon, f.frame = ic, fr
        x = 40
    end
    local t = W.GoldText(f, 16, W.TITLE_FONT)
    t:SetPoint("TOPLEFT", x, sub and -4 or -10)
    t:SetText(title or "")
    f.title = t
    if sub then
        local st = W.Text(f, 10, W.TAN)
        st:SetPoint("TOPLEFT", t, "BOTTOMLEFT", 1, -1)
        st:SetPoint("RIGHT", f, "RIGHT", -8, 0)
        st:SetText(sub)
        if st.SetWordWrap then st:SetWordWrap(false) end
        f.sub = st
    end
    return f
end

-- the colour codes for words in a line: ink on the paper, light in a dark panel
W.CODE_LIGHT = {
    good = "|cff7ee05a", bad = "|cffff6a4a", warn = "|cffffb84a", soft = "|cffb9a68c", name = "|cffffd27a",
}
function W.Codes(region)
    return W.OnPaper(region) and W.CODE or W.CODE_LIGHT
end

-- Forever's red button (left, middle and right pieces, pressed and greyed
-- when off); our leather button where the client lacks it. Same use as
-- W.Button: b.text, onClick(self).
local RED = { "128-redbutton-left", "_128-redbutton-center", "128-redbutton-right" }
function W.RedButton(parent, label, width, onClick, height)
    if not (W.HasAtlas(RED[1]) and W.HasAtlas(RED[2]) and W.HasAtlas(RED[3])) then
        local b = W.Button(parent, label, width, onClick)
        if height then b:SetHeight(height) end
        return b
    end
    height = height or 28
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(width or 120, height)
    b.dark = true
    -- the art is 128 high with its ends 114 wide: kept inside the button
    local art = height
    local ends = math.min(art * 114 / 128, (width or 120) / 3)
    local pieces = {}
    for i, name in ipairs(RED) do
        local t = b:CreateTexture(nil, "BACKGROUND")
        t:SetHeight(art)
        pieces[i] = t
    end
    pieces[1]:SetWidth(ends)
    pieces[1]:SetPoint("LEFT", 0, 0)
    pieces[3]:SetWidth(ends)
    pieces[3]:SetPoint("RIGHT", 0, 0)
    pieces[2]:SetPoint("TOPLEFT", pieces[1], "TOPRIGHT")
    pieces[2]:SetPoint("BOTTOMRIGHT", pieces[3], "BOTTOMLEFT")
    local function Look(tail)
        for i, name in ipairs(RED) do
            if not W.SetAtlas(pieces[i], name .. tail) then W.SetAtlas(pieces[i], name) end
        end
    end
    Look("")
    local lit = b:CreateTexture(nil, "HIGHLIGHT")
    lit:SetPoint("TOPLEFT", 4, -4)
    lit:SetPoint("BOTTOMRIGHT", -4, 4)
    lit:SetTexture(ART .. "f_tab_glow")
    lit:SetVertexColor(1, 0.75, 0.45, 0.35)
    lit:SetBlendMode("ADD")
    local text = W.Text(b, 12, { 1, 0.86, 0.1 }, W.FONT)
    text:SetPoint("CENTER", 0, 0)
    text:SetJustifyH("CENTER")
    text:SetText(label)
    text:SetShadowColor(0, 0, 0, 1)
    text:SetShadowOffset(1, -1)
    b.text = text
    b:SetScript("OnMouseDown", function(self)
        if not self:IsEnabled() then return end
        Look("-pressed")
        text:SetPoint("CENTER", 1, -1)
    end)
    b:SetScript("OnMouseUp", function()
        Look("")
        text:SetPoint("CENTER", 0, 0)
    end)
    b:SetScript("OnClick", function(self)
        Click()
        onClick(self)
    end)
    -- greyed while it can't be pressed
    local enable = b.SetEnabled
    function b:SetEnabled(on)
        enable(self, on)
        Look(on and "" or "-disabled")
        if on then text:SetTextColor(1, 0.86, 0.1) else text:SetTextColor(0.6, 0.6, 0.6) end
    end
    b.pieces = pieces
    return b
end

---------------------------------------------------------------------------
-- Link: a label and an address to copy (the game can't open web pages);
-- clicking selects it all, Ctrl+C copies, Esc lets go
---------------------------------------------------------------------------

function W.Link(parent, label, url, tip)
    local f = CreateFrame("Frame", nil, parent)
    f:SetHeight(24)
    local text = W.Text(f, 12, W.INK_SOFT)
    text:SetPoint("LEFT", 0, 0)
    text:SetWidth(78)
    text:SetText(label)
    local box = CreateFrame("EditBox", nil, f)
    box:SetPoint("LEFT", 80, 0)
    box:SetPoint("RIGHT", 0, 0)
    box:SetHeight(22)
    box:SetAutoFocus(false)
    box:SetFont(W.FONT, 11, "")
    box:SetTextColor(unpack(W.INK))
    box:SetTextInsets(8, 8, 0, 0)
    W.NineSlice(box, "f_inset", 128, 24, 9, "BACKGROUND", 0)
    local function reset()
        box:SetText(url)
        box:SetCursorPosition(0)
    end
    reset()
    box:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
    box:SetScript("OnEditFocusLost", function(self) self:HighlightText(0, 0) reset() end)
    box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    box:SetScript("OnTextChanged", function(self, user) if user then reset() self:HighlightText() end end)
    W.Tooltip(box, label, tip)
    return f
end

---------------------------------------------------------------------------
-- Confirm: the game's yes/no dialog (deleting the log, reloading)
---------------------------------------------------------------------------

function W.Confirm(text, onAccept, acceptLabel)
    if not (StaticPopupDialogs and StaticPopup_Show) then
        onAccept()
        return
    end
    StaticPopupDialogs.GLOWINGNODES_CONFIRM = {
        text = "%s",
        button1 = acceptLabel or YES or "Yes",
        button2 = acceptLabel and (LATER or CANCEL or "Later") or (NO or "No"),
        OnAccept = function(_, data) if data then data() end end,
        timeout = 0,
        whileDead = 1,
        hideOnEscape = 1,
        preferredIndex = 3,
    }
    StaticPopup_Show("GLOWINGNODES_CONFIRM", text, nil, onAccept)
end
