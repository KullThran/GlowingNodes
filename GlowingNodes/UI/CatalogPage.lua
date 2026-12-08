-- CatalogPage.lua
-- The Catalog tab: every ore and herb type (Core/Catalog.lua) in two columns,
-- each with a switch. A type switched off doesn't glow, isn't drawn on the
-- maps and the arrow doesn't lead to it.
local _, ns = ...

local L, W = ns.L, ns.W

local ROW_H = 24
local P = W.PANEL
local PANEL_H = W.COL.H - 8          -- a panel on each page of the book
local NOTE_H = 34                    -- the note at the foot of the ores

local function Hidden(key)
    return ns.db.catalog.hidden[key] == true
end

local function ItemName(itemID)
    if not (itemID and C_Item and C_Item.GetItemNameByID) then return nil end
    local ok, name = pcall(C_Item.GetItemNameByID, itemID)
    if ok and type(name) == "string" and name ~= "" then return name end
    if C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, itemID) end
end

local function NewRow(list)
    local row = CreateFrame("Frame", nil, list.content)
    row:SetSize(list:GetWidth() - 14, ROW_H)
    row:EnableMouse(true)
    row.check = W.Check(row, nil, nil,
        function() return row.type ~= nil and not Hidden(row.type.key) end,
        function(on) if row.type then ns.SetHidden(row.type.key, not on) end end)
    row.check:SetPoint("LEFT", 4, 0)
    row.check:SetWidth(22)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(18, 18)
    row.icon:SetPoint("LEFT", 26, 0)
    row.level = W.Text(row, 12)
    row.level:SetPoint("RIGHT", -4, 0)
    row.level:SetJustifyH("RIGHT")
    row.level:SetWidth(34)
    row.name = W.Text(row, 12)
    row.name:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
    row.name:SetPoint("RIGHT", row.level, "LEFT", -4, 0)
    if row.name.SetWordWrap then row.name:SetWordWrap(false) end -- the tooltip has it whole
    row.name:SetShadowColor(0, 0, 0, 0.9)
    row.name:SetShadowOffset(1, -1)
    row:SetScript("OnEnter", function(self)
        local t = self.type
        if not t then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(ns.Catalog.NameOf(t), 1, 0.86, 0.6)
        if t.r then GameTooltip:AddLine(L.CATALOG_LEVEL:format(t.r), 0.9, 0.9, 0.9) end
        local item = ItemName(t.item)
        if item then GameTooltip:AddLine(L.CATALOG_GIVES:format(item), 0.9, 0.9, 0.9) end
        GameTooltip:Show()
    end)
    row:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return row
end

-- a row shows its type: icon, name, and the level in the game's difficulty
-- colour against your skill (neutral without the profession); dimmed when off
local function Fill(row, t)
    row.type = t
    ns.MapPins.Paint(row.icon, { k = t.k, r = t.r, n = t.en or t.n })
    row.name:SetText(ns.Catalog.NameOf(t))
    row.level:SetText(t.r and tostring(t.r) or "")
    local skill = ns.Skills.Get(t.k)
    if skill then
        row.level:SetTextColor(ns.NodeData.DifficultyColor(t.r, skill))
    else
        row.level:SetTextColor(unpack(W.INK_SOFT))
    end
    row:SetAlpha(Hidden(t.key) and 0.55 or 1)
    row.check:Refresh()
end

function ns.BuildCatalogPage(page)
    page.lists, page.rows, page.all, page.none = {}, {}, {}, {}
    local pools = {}

    local function SetAll(kind, hidden)
        for _, t in ipairs(ns.Catalog.All(kind)) do
            ns.db.catalog.hidden[t.key] = hidden or nil
        end
        ns.Fire("Changed", "catalog")
    end

    local SPOT = { ore = { 4, W.COL.LEFT_W, "Interface\\Icons\\INV_Ore_Copper_01" },
        herb = { W.COL.RIGHT_X, W.COL.RIGHT_W, "Interface\\Icons\\INV_Misc_Flower_02" } }
    page.panels = {}
    for _, kind in ipairs({ "ore", "herb" }) do
        local x, w, icon = unpack(SPOT[kind])
        local panel = W.Panel(page, kind == "ore" and L.CARD_CATALOG_ORE or L.CARD_CATALOG_HERB, w, PANEL_H, icon)
        panel:SetPoint("TOPLEFT", page, "TOPLEFT", x, -4)
        page.panels[kind] = panel
        -- None and All on the title bar, at its right end
        local none = W.Button(panel, L.CATALOG_NONE, 62, function() SetAll(kind, true) end)
        none:SetHeight(20)
        none:SetPoint("RIGHT", panel.strip, "RIGHT", -4, 0)
        local all = W.Button(panel, L.CATALOG_ALL, 62, function() SetAll(kind, false) end)
        all:SetHeight(20)
        all:SetPoint("RIGHT", none, "LEFT", -4, 0)
        panel.title:SetPoint("RIGHT", all, "LEFT", -6, 0)
        page.all[kind], page.none[kind] = all, none

        local listH = PANEL_H - P.TOP - P.BOTTOM - (kind == "ore" and NOTE_H or 0)
        local list = W.ScrollList(panel, w - 2 * P.PAD + 6, listH)
        list:SetPoint("TOPLEFT", panel, "TOPLEFT", P.PAD - 4, -P.TOP + 2)
        page.lists[kind] = list
        pools[kind] = {}
        page.rows[kind] = {}
    end

    -- at the foot of the ores: across both pages it ran over the fold
    local ores = page.panels.ore
    local note = W.Text(ores, 10, W.INK_SOFT)
    note:SetPoint("BOTTOMLEFT", ores, "BOTTOMLEFT", P.PAD, P.BOTTOM + 4)
    note:SetWidth(ores.inner)
    note:SetText(L.CATALOG_NOTE)
    page.note = note

    -- every time the tab is shown or a switch moves: types learned since
    -- (Forever's new nodes) get their row
    function page:UpdateStatus()
        for kind, list in pairs(self.lists) do
            local types, pool, rows = ns.Catalog.All(kind), pools[kind], {}
            for i, t in ipairs(types) do
                local row = pool[i] or NewRow(list)
                pool[i] = row
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", list.content, "TOPLEFT", 0, -(i - 1) * ROW_H)
                Fill(row, t)
                row:Show()
                rows[i] = row
            end
            for i = #types + 1, #pool do pool[i]:Hide() pool[i].type = nil end
            self.rows[kind] = rows
            list:SetContentHeight(#types * ROW_H)
        end
    end
end

---------------------------------------------------------------------------
-- The Guides chapter of the options window: where to gather at each skill,
-- for Mining, Herbalism, Skinning and Fishing in WoW Forever (the new zones
-- included). The left page lists the skill brackets, yours marked; the right
-- page shows the chosen bracket's zones (a click opens the zone on the Map
-- chapter, with the node database's spots) and the profession's tips.
-- Item and zone names come from the game, so they read in its language.
-- Brackets from public guides (Method, wow-professions, Warcraft Tavern), in
-- docs/guides/gathering_guides_research.md.
---------------------------------------------------------------------------

do
    local Guides = {}
    ns.Guides = Guides

    -- zones by uiMapID
    local Z = {
        durotar = 1411, mulgore = 1412, barrens = 1413, arathi = 1417, badlands = 1418, blasted = 1419,
        tirisfal = 1420, silverpine = 1421, wpl = 1422, epl = 1423, hillsbrad = 1424, hinterlands = 1425,
        dunmorogh = 1426, searing = 1427, steppes = 1428, elwynn = 1429, duskwood = 1431, lochmodan = 1432,
        redridge = 1433, stv = 1434, westfall = 1436, wetlands = 1437, teldrassil = 1438, darkshore = 1439,
        ashenvale = 1440, needles = 1441, desolace = 1443, feralas = 1444, dustwallow = 1445, tanaris = 1446,
        azshara = 1447, felwood = 1448, ungoro = 1449, silithus = 1451, winterspring = 1452,
        hyjal = 2482, zephras = 2521, riverglades = 2548,
    }
    local STARTERS = { Z.elwynn, Z.dunmorogh, Z.teldrassil, Z.durotar, Z.mulgore, Z.tirisfal, Z.zephras }

    -- { from, to, items (what you gather there, by item ID), zones }
    Guides.PROFESSIONS = { "ore", "herb", "skin", "fish" }
    Guides.BRACKETS = {
        ore = {
            { 1, 75, { 2770 }, STARTERS },
            { 75, 125, { 2771, 2775 }, { Z.redridge, Z.wetlands, Z.ashenvale, Z.barrens, Z.hillsbrad } },
            { 125, 175, { 2772, 2776 }, { Z.badlands, Z.needles, Z.riverglades, Z.hillsbrad } },
            { 175, 245, { 3858, 7911 }, { Z.hinterlands, Z.badlands } },
            { 245, 300, { 10620 }, { Z.ungoro, Z.steppes, Z.felwood, Z.hyjal } },
        },
        herb = {
            { 1, 75, { 2447, 765, 2449 }, STARTERS },
            { 75, 115, { 785, 2450 }, { Z.lochmodan, Z.barrens } },
            { 115, 170, { 2453, 3355, 3356 }, { Z.wetlands, Z.hillsbrad } },
            { 170, 205, { 3357, 3818, 3821 }, { Z.stv } },
            { 205, 230, { 3358, 4625 }, { Z.tanaris } },
            { 230, 270, { 8831, 8838 }, { Z.hinterlands, Z.feralas } },
            { 270, 300, { 8846, 13463, 13466 }, { Z.felwood, Z.hyjal } },
        },
        skin = {
            { 1, 75, { 2318 }, STARTERS },
            { 75, 115, { 2318, 2319 }, { Z.barrens, Z.silverpine, Z.lochmodan, Z.darkshore, Z.westfall, Z.redridge } },
            { 115, 150, { 2319 }, { Z.barrens, Z.wetlands, Z.hillsbrad, Z.ashenvale, Z.duskwood } },
            { 150, 205, { 4234 }, { Z.hillsbrad, Z.duskwood, Z.needles, Z.arathi, Z.desolace, Z.stv, Z.riverglades,
                Z.dustwallow, Z.badlands } },
            { 205, 260, { 4304 }, { Z.feralas, Z.tanaris, Z.hinterlands, Z.searing, Z.azshara } },
            { 260, 300, { 8170 }, { Z.ungoro, Z.blasted, Z.felwood, Z.wpl, Z.epl, Z.winterspring, Z.silithus } },
        },
        -- fishing: the lure that helps at that skill
        fish = {
            { 1, 75, { 6529 }, STARTERS },
            { 75, 150, { 6530 }, { Z.westfall, Z.darkshore, Z.lochmodan, Z.barrens, Z.silverpine } },
            { 150, 225, { 6532 }, { Z.dustwallow, Z.desolace, Z.ashenvale } },
            { 225, 300, { 6533 }, { Z.feralas, Z.tanaris, Z.felwood, Z.hinterlands, Z.ungoro, Z.wpl } },
        },
    }
    Guides.TIPS = 3 -- tips per profession: GUIDE_TIP_<prof>_<n>

    local ICONS = {
        ore = "Interface\\Icons\\Trade_Mining",
        herb = "Interface\\Icons\\Trade_Herbalism",
        skin = "Interface\\Icons\\INV_Misc_Pelt_Wolf_01",
        fish = "Interface\\Icons\\Trade_Fishing",
    }

    local function ItemName(itemID)
        if not (C_Item and C_Item.GetItemNameByID) then return nil end
        local ok, name = pcall(C_Item.GetItemNameByID, itemID)
        if ok and type(name) == "string" and name ~= "" then return name end
        if C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, itemID) end
    end

    local function ItemIcon(itemID)
        return ns.NodeData.ItemIcon(itemID) or "Interface\\Icons\\INV_Misc_QuestionMark"
    end

    -- the bracket a skill is in (the last one at 300 and over), or nil
    function Guides.BracketFor(prof, skill)
        local list = Guides.BRACKETS[prof]
        if not (list and skill) then return nil end
        for i, b in ipairs(list) do
            if skill < b[2] then return i end
        end
        return #list
    end

    local function Range(b)
        return ("%d – %d"):format(b[1], b[2])
    end

    local ROW_H, ROW_GAP = 44, 4
    local LEFT_W, RIGHT_X, RIGHT_W = W.COL.LEFT_W, W.COL.RIGHT_X, W.COL.RIGHT_W
    local ZONE_H = 23
    local MAP_ICON = "Interface\\Icons\\INV_Misc_Map_01"
    local TIPS_ICON = "Interface\\Icons\\INV_Misc_Note_02"

    function ns.BuildGuidesPage(page)
        local prof = "ore"
        local chosen -- the bracket shown on the right page
        local Refresh

        -- the professions, as tabs across the top of the right page
        local PROF_ICONS = { ore = "Interface\\Icons\\INV_Pick_02", herb = "Interface\\Icons\\INV_Misc_Flower_02",
            skin = "Interface\\Icons\\INV_Misc_Pelt_Wolf_01", fish = "Interface\\Icons\\INV_Fishingpole_02" }
        local labels = {}
        for _, p in ipairs(Guides.PROFESSIONS) do labels[#labels + 1] = { p, L["PROF_" .. p], PROF_ICONS[p] } end
        local tabs = W.InternalTabs(page, labels, function() return prof end, function(p)
            prof = p
            chosen = nil
            Refresh()
        end, { fromRight = true, size = 13, max = RIGHT_W })
        tabs:SetPoint("BOTTOMRIGHT", page, "TOPRIGHT", -4, 4)
        page.tabs = tabs

        -- left page: a panel with your skill on its title bar, the brackets in it
        local P = W.PANEL
        local brackets = W.Panel(page, "", LEFT_W, W.COL.H - 8, PROF_ICONS.ore)
        brackets:SetPoint("TOPLEFT", page, "TOPLEFT", 4, -4)
        page.brackets = brackets
        local mine = brackets.title
        local mineValue = W.GoldText(brackets.strip, 15)
        mineValue:SetPoint("RIGHT", brackets.strip, "RIGHT", -10, 0)
        mine:SetPoint("RIGHT", mineValue, "LEFT", -6, 0)
        page.mine, page.mineValue = mine, mineValue

        local rows = {}
        local function Row(i)
            if rows[i] then return rows[i] end
            local r = CreateFrame("Button", nil, brackets)
            r:SetSize(brackets.inner + 8, ROW_H)
            r:SetPoint("TOPLEFT", brackets, "TOPLEFT", P.PAD - 4, -P.TOP - (i - 1) * (ROW_H + ROW_GAP))
            local wash = r:CreateTexture(nil, "BACKGROUND")
            wash:SetAllPoints()
            local bar = r:CreateTexture(nil, "BORDER")
            bar:SetPoint("TOPLEFT", 0, -3)
            bar:SetPoint("BOTTOMLEFT", 0, 3)
            bar:SetWidth(3)
            bar:SetColorTexture(W.GOLD[1], W.GOLD[2], W.GOLD[3], 0.9)
            local icon = r:CreateTexture(nil, "ARTWORK")
            icon:SetSize(32, 32)
            icon:SetPoint("LEFT", 8, 0)
            icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            local name = W.Text(r, 13, W.INK)
            name:SetPoint("TOPLEFT", icon, "TOPRIGHT", 8, 1)
            name:SetPoint("RIGHT", r, "RIGHT", -6, 0)
            if name.SetWordWrap then name:SetWordWrap(false) end
            local range = W.Text(r, 11, W.INK_SOFT)
            range:SetPoint("BOTTOMLEFT", icon, "BOTTOMRIGHT", 8, -1)
            local here = W.Text(r, 10, W.GOLD)
            here:SetPoint("BOTTOMRIGHT", r, "BOTTOMRIGHT", -6, 4)
            here:SetText(L.GUIDE_HERE)
            r.wash, r.bar, r.icon, r.name, r.range, r.here = wash, bar, icon, name, range, here
            r:SetScript("OnEnter", function() r.hover = true Refresh() end)
            r:SetScript("OnLeave", function() r.hover = false Refresh() end)
            r:SetScript("OnClick", function()
                PlaySound(SOUNDKIT and SOUNDKIT.U_CHAT_SCROLL_BUTTON or 1115)
                chosen = r.index
                Refresh()
            end)
            rows[i] = r
            return r
        end

        -- right page: where to go for the chosen bracket, then the tips
        local where = W.Panel(page, "", RIGHT_W, 120, MAP_ICON)
        where:SetPoint("TOPLEFT", page, "TOPLEFT", RIGHT_X, -4)
        page.where = where
        local hint = W.Text(where, 10, W.INK_SOFT)
        hint:SetPoint("TOPLEFT", where, "TOPLEFT", P.PAD, -P.TOP + 2)
        hint:SetWidth(where.inner)
        hint:SetJustifyH("LEFT")
        hint:SetText(L.GUIDE_MAP_HINT)
        local zones = {}
        local function ZoneRow(i)
            if zones[i] then return zones[i] end
            local z = CreateFrame("Button", nil, where)
            local pin = z:CreateTexture(nil, "ARTWORK")
            pin:SetSize(15, 15)
            pin:SetPoint("LEFT", 0, 0)
            pin:SetTexture("Interface\\Icons\\INV_Misc_Map_01")
            pin:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            local text = W.Text(z, 12, W.INK)
            text:SetPoint("LEFT", pin, "RIGHT", 7, 0)
            text:SetPoint("RIGHT", z, "RIGHT", 0, 0)
            if text.SetWordWrap then text:SetWordWrap(false) end
            local lit = z:CreateTexture(nil, "HIGHLIGHT")
            lit:SetAllPoints()
            lit:SetColorTexture(0.85, 0.6, 0.3, 0.14)
            z.text = text
            z:SetScript("OnClick", function()
                if not z.mapID then return end
                PlaySound(SOUNDKIT and SOUNDKIT.IG_ABILITY_PAGE_TURN or 836)
                ns.Window:Select("map")
                local map = ns.Window.pages and ns.Window.pages.map
                if map and map.Go then map.Go(z.mapID) end
            end)
            W.Tooltip(z, L.GUIDE_SHOW_MAP)
            zones[i] = z
            return z
        end

        local tips = W.Panel(page, L.GUIDE_TIPS, RIGHT_W, 120, TIPS_ICON)
        tips:Below(where)
        page.tipsCard = tips
        local tipLines = {}
        for i = 1, Guides.TIPS do
            local dot = W.Tex(tips, "f_gem", "ARTWORK")
            dot:SetSize(9, 9)
            local t = W.Text(tips, 11, W.INK)
            t:SetWidth(tips.inner - 16)
            t:SetJustifyH("LEFT")
            t:SetSpacing(2)
            tipLines[i] = { dot = dot, text = t }
        end
        -- at the foot of the tips, which reach the bottom of the page
        local sources = W.Text(tips, 9, W.INK_SOFT)
        sources:SetPoint("BOTTOMLEFT", tips, "BOTTOMLEFT", P.PAD, P.BOTTOM + 4)
        sources:SetWidth(tips.inner)
        sources:SetJustifyH("LEFT")
        sources:SetText(L.GUIDE_SOURCES)

        Refresh = function()
            local list = Guides.BRACKETS[prof]
            local skill = ns.Skills and ns.Skills.Get(prof)
            local at = Guides.BracketFor(prof, skill)
            chosen = chosen or at or 1
            if skill then
                mine:SetText(L.GUIDE_YOUR:format(L["PROF_" .. prof]))
                mineValue:SetText(tostring(skill))
            else
                mine:SetText(L.GUIDE_NONE:format(L["PROF_" .. prof]))
                mineValue:SetText("")
            end
            brackets.strip.icon:SetTexture(PROF_ICONS[prof])
            for i, b in ipairs(list) do
                local r = Row(i)
                r.index = i
                local names = {}
                for _, id in ipairs(b[3]) do names[#names + 1] = ItemName(id) or "…" end
                r.icon:SetTexture(ItemIcon(b[3][1]))
                local text = table.concat(names, ", ")
                if prof == "fish" then text = L.GUIDE_LURE:format(text) end -- what to put on the pole
                r.name:SetText(text)
                r.range:SetText(Range(b))
                local on, mineRow = i == chosen, i == at
                r.wash:SetColorTexture(0.55, 0.33, 0.15, on and 0.22 or (r.hover and 0.12 or 0))
                r.bar:SetShown(mineRow)
                r.here:SetShown(mineRow)
                local c = on and W.GOLD or W.INK
                r.name:SetTextColor(c[1], c[2], c[3])
                r:Show()
            end
            for i = #list + 1, #rows do rows[i]:Hide() end

            local b = list[chosen]
            where.title:SetText(L.GUIDE_WHERE:format(Range(b)))
            -- in two columns when there are many
            local two = #b[4] > 5
            local lines = two and math.ceil(#b[4] / 2) or #b[4]
            local colW = two and where.inner / 2 or where.inner
            local hintH = hint:GetStringHeight()
            local top = -P.TOP + 2 - math.max(type(hintH) == "number" and hintH or 13, 13) - 6
            for i, mapID in ipairs(b[4]) do
                local z = ZoneRow(i)
                local col, line = 0, i - 1
                if two then col, line = (i - 1) % 2, math.floor((i - 1) / 2) end
                z:ClearAllPoints()
                z:SetSize(colW - 4, ZONE_H)
                z:SetPoint("TOPLEFT", where, "TOPLEFT", P.PAD + col * colW, top - line * ZONE_H)
                z.mapID = mapID
                z.text:SetText(ns.Gather.MapName(mapID))
                z:Show()
            end
            for i = #b[4] + 1, #zones do zones[i]:Hide() end
            local whereH = -top + lines * ZONE_H + P.BOTTOM + 2
            where:SetHeight(whereH)
            tips:SetHeight(W.COL.H - 8 - whereH - P.GAP)
            local y = -P.TOP - 2
            for i, line in ipairs(tipLines) do
                local text = L["GUIDE_TIP_" .. prof .. "_" .. i]
                line.dot:SetPoint("TOPLEFT", P.PAD + 2, y - 3)
                line.text:SetPoint("TOPLEFT", P.PAD + 16, y)
                line.text:SetText(text)
                local h = line.text:GetStringHeight()
                y = y - math.max(type(h) == "number" and h or 13, 13) - 6
            end
            tabs.Paint()
        end
        page.Refresh = function() Refresh() end
        page.Choose = function(p, i)
            prof, chosen = p, i
            Refresh()
        end
        page.rows, page.zones = rows, zones
        function page:UpdateStatus() Refresh() end
        -- item names load a moment after they are asked for
        local watch = CreateFrame("Frame", nil, page)
        pcall(watch.RegisterEvent, watch, "GET_ITEM_INFO_RECEIVED")
        watch:SetScript("OnEvent", function() if page:IsShown() then Refresh() end end)
        Refresh()
    end
end
