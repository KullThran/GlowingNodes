-- NodeDB.lua
-- The spots where ore veins and herbs spawn in Forever (GatherLite's Forever
-- database, from Wowhead) and where fishing pools spawn (a 1.12 world
-- database), from Data/NodeSpawns.lua (built by
-- tools/nodes/build_node_spawns.py), for the maps and the arrow: optional
-- (map.database, off by default), drawn fainter than the points you
-- gathered, and left out where you have logged that node already.
-- Veins and herbs are kept per zone map (its new zones too), as the map's
-- 0..1 in 1/scale. Pools are kept in world yards, as HereBeDragons counts
-- them, and put on a zone's map the way SkinZones does (its rectangle of
-- the world, less the bits of the zones round it).
local _, ns = ...

local DB = {}
ns.NodeDB = DB

-- spots this close to a logged point of the same kind are that point
local SAME_YARDS = 30

function DB.Enabled()
    return ns.db ~= nil and ns.db.map.database == true and ns.NodeSpawns ~= nil
end

-- the node's name in the client's language: a herb is called as the herb it
-- gives; a vein keeps its English name where the client speaks English, else
-- takes the ore's. Forever's own nodes (no item known) have the catalog's
-- Spanish name in Spanish, else the English one.
local function LocalName(kind, level, name)
    if kind == "fish" then return name end -- a pool keeps its English name
    local loc = GetLocale and GetLocale() or "enUS"
    if loc == "enUS" or loc == "enGB" then return name end
    local t = ns.Catalog and ns.Catalog.Known(nil, name, kind)
    if t and not t.item then
        return (loc == "esES" or loc == "esMX") and t.es or name
    end
    local item = ns.NodeData.ItemFor(kind, level, name)
    local get = C_Item and C_Item.GetItemNameByID or GetItemInfo
    local ok, local_ = pcall(get, item)
    if ok and type(local_) == "string" and local_ ~= "" then return local_ end
    return name
end

-- one node table per kind of node, shared by all its spots
local types
local function Types()
    if types then return types end
    types = {}
    for i, t in ipairs(ns.NodeSpawns.nodes) do
        types[i] = { k = t[1], r = t[2], en = t[3], o = t[4], i = t[5], c = 0, db = true }
    end
    return types
end

-- what a fishing pool mainly gives (an item ID), by its template's ID
function DB.PoolItem(objectID)
    local S = ns.NodeSpawns
    local index = S and S.pools and S.pools[objectID]
    local t = index and S.nodes[index]
    return t and t[5] or nil
end

local CONTINENT = Enum and Enum.UIMapType and Enum.UIMapType.Continent or 2

-- A zone's map is a rectangle of the world, and its corners hold bits of
-- the zones round it (Elwynn's top right is the Burning Steppes, with their
-- Black Lotus). The continent's map knows which zone a spot is in:
-- Owner(wx, wy) is that zone's map ID, or nil without that answer (no such
-- function, the sea between zones), when the spot stays. Also returns the
-- zone this map is part of.
local function OwnerTest(mapID)
    local get = C_Map and C_Map.GetMapInfo
    local at = C_Map and C_Map.GetMapInfoAtPosition
    if not (get and at) then return nil end
    -- this map's zone (a town or cave map is part of one) and its continent
    local zoneID, id, found = mapID, mapID, false
    for _ = 1, 8 do
        local ok, info = pcall(get, id)
        if not ok or not info or not info.parentMapID or info.parentMapID == 0 then return nil end
        local ok2, parent = pcall(get, info.parentMapID)
        if not ok2 or not parent then return nil end
        if parent.mapType == CONTINENT then
            zoneID, id, found = id, info.parentMapID, true
            break
        end
        id = info.parentMapID
    end
    if not found then return nil end
    local left, top, width, height = ns.SkinZones.Frame(id)
    if not left then return nil end
    return function(wx, wy)
        local ok, info = pcall(at, id, (left - wx) / width, (top - wy) / height)
        if not ok or type(info) ~= "table" or not info.mapID then return nil end
        return info.mapID
    end, zoneID
end

-- What a map needs, in two steps kept apart so the maps open fast:
--   base[mapID]: the database's spots on that map, { key, node, x, y } -- the
--     costly part (the map's spots read, the continent's pools placed and
--     the continent asked which zone each one is in); kept until the
--     settings change.
--   split[mapID]: those spots less the ones you have logged (they are yours),
--     redone only for the map whose log changed.
local parsed = {}        -- instance -> { [node index] = { wx, wy, wx, wy... } }
local base, split, order = {}, {}, {}
local KEEP = 12

local function Parsed(instance)
    local p = parsed[instance]
    if p then return p end
    p = {}
    for i, s in pairs(ns.NodeSpawns.instances[instance] or {}) do
        local list, n = {}, 0
        for num in s:gmatch("-?%d+") do
            n = n + 1
            list[n] = tonumber(num)
        end
        p[i] = list
    end
    parsed[instance] = p
    return p
end

function DB.Reset()
    wipe(base)
    wipe(split)
    wipe(order)
    types = nil
end

local function Remember(mapID)
    order[#order + 1] = mapID
    if #order > KEEP then
        local old = table.remove(order, 1)
        base[old], split[old] = nil, nil
    end
end

-- this map's spots before your log: a list, or false (none: a continent,
-- the world, no part of the two continents)
local function Base(mapID)
    if base[mapID] ~= nil then return base[mapID] end
    local list = false
    local SZ = ns.SkinZones
    local G = ns.Gather
    local all = Types()
    local left, top, width, height, instance = SZ.Frame(mapID)
    if left and not SZ.IsOverview(mapID) and ns.NodeSpawns.instances[instance] then
        list = {}
        local owner, zoneID = OwnerTest(mapID)
        for i, nums in pairs(Parsed(instance)) do
            local node = all[i]
            node.n = node.n or LocalName(node.k, node.r, node.en)
            for j = 1, #nums - 1, 2 do
                local wx, wy = nums[j], nums[j + 1]
                local x, y = (left - wx) / width, (top - wy) / height
                if x >= 0 and x <= 1 and y >= 0 and y <= 1 then
                    local at = owner and owner(wx, wy)
                    if at == nil or at == zoneID then
                        list[#list + 1] = { G.Key(x, y), node, x, y }
                    end
                end
            end
        end
    end
    -- veins and herbs, kept by zone map (Forever's new zones too)
    local zone = ns.NodeSpawns.zones and ns.NodeSpawns.zones[mapID]
    if zone then
        list = list or {}
        local used = {}
        for _, spot in ipairs(list) do used[spot[1]] = true end
        local scale = ns.NodeSpawns.scale or 1000
        for i, s in pairs(zone) do
            local node = all[i]
            if node then
                node.n = node.n or LocalName(node.k, node.r, node.en)
                local x
                for num in s:gmatch("%d+") do
                    if not x then
                        x = tonumber(num) / scale
                    else
                        local y = tonumber(num) / scale
                        -- two kinds listed at one spot (copper and tin
                        -- where one vein grows): each its own key
                        local key = G.Key(x, y)
                        while used[key] do key = key + 1 end
                        used[key] = true
                        list[#list + 1] = { key, node, x, y }
                        x = nil
                    end
                end
            end
        end
    end
    base[mapID] = list
    Remember(mapID)
    return list
end

-- the spots of `list` you have logged (same kind, within SAME_YARDS) and the
-- others, with your points in a grid so each spot looks at a few of them
local function Split(mapID, list)
    local G = ns.Gather
    local zone, mine = {}, {}
    local logged = G.Zone(mapID)
    local w, h = 0, 0
    if logged and next(logged) then
        local hbd = LibStub and LibStub("HereBeDragons-2.0", true)
        if hbd and hbd.GetZoneSize then
            local ok, zw, zh = pcall(hbd.GetZoneSize, hbd, mapID)
            if ok and type(zw) == "number" and zw > 0 then w, h = zw, zh end
        end
        if w == 0 then
            local _, _, fw, fh = ns.SkinZones.Frame(mapID)
            w, h = fw or 0, fh or 0
        end
    end
    local grid
    if w > 0 and h > 0 then
        grid = {}
        for key, n in pairs(logged) do
            local lx, ly = G.Decode(key)
            local cell = math.floor(lx * w / SAME_YARDS) * 4096 + math.floor(ly * h / SAME_YARDS)
            local g = grid[n.k or "?"]
            if not g then g = {} grid[n.k or "?"] = g end
            local c = g[cell]
            if not c then c = {} g[cell] = c end
            c[#c + 1] = lx * w
            c[#c + 1] = ly * h
        end
    end
    local r2 = SAME_YARDS * SAME_YARDS
    for _, spot in ipairs(list) do
        local key, node, x, y = spot[1], spot[2], spot[3], spot[4]
        local isMine = false
        local g = grid and grid[node.k]
        if g then
            local px, py = x * w, y * h
            local cx, cy = math.floor(px / SAME_YARDS), math.floor(py / SAME_YARDS)
            for dx = -1, 1 do
                for dy = -1, 1 do
                    local c = g[(cx + dx) * 4096 + cy + dy]
                    if c then
                        for j = 1, #c - 1, 2 do
                            local ex, ey = c[j] - px, c[j + 1] - py
                            if ex * ex + ey * ey <= r2 then isMine = true break end
                        end
                    end
                    if isMine then break end
                end
                if isMine then break end
            end
        end
        if isMine then mine[key] = node else zone[key] = node end
    end
    return { zone = zone, mine = mine }
end

-- this map's spots: { [key] = node } as the log keeps them (Gather.Key), or
-- nil (off, a continent or the world, or no part of the two continents).
-- force: even with the maps' database off (the arrow's own choice)
function DB.Zone(mapID, force)
    local on = force and ns.db ~= nil and ns.NodeSpawns ~= nil or DB.Enabled()
    if not (on and mapID) then return nil end
    local list = Base(mapID)
    if not list then return nil end
    local sp = split[mapID]
    if not sp then
        sp = Split(mapID, list)
        split[mapID] = sp
    end
    return sp.zone
end

-- the database's spots on a map: fn(key, node). With your own points
-- hidden on the maps (map.mine off), the spots you gathered are the
-- database's again; the arrow (force) never takes them, it has yours.
function DB.Each(mapID, fn, force)
    local zone = DB.Zone(mapID, force)
    if not zone then return end
    for key, node in pairs(zone) do fn(key, node) end
    if not force and ns.db.map.mine == false then
        for key, node in pairs(split[mapID] and split[mapID].mine or {}) do fn(key, node) end
    end
end

-- What the maps draw: spots of one kind in the same cell (CELL of the map,
-- some 10-20 yd) as one point, as their pins would cover each other (the
-- database lists copper, tin and silver where one vein grows). Built once
-- per map, with the split; the arrow still gets every spot (DB.Each).
-- A list of { key, node, x, y, nodes = { node... } }, or nil.
local CELL = 0.005
DB.CELL = CELL
local KIND_ID = { ore = 1, herb = 2, fish = 3 }

function DB.Clusters(mapID)
    local zone = DB.Zone(mapID)
    if not zone then return nil end
    local sp = split[mapID]
    local withMine = ns.db.map.mine == false
    sp.clusters = sp.clusters or {}
    local list = sp.clusters[withMine]
    if list then return list end
    list = {}
    local cells = {}
    local G = ns.Gather
    local function Put(key, node)
        local x, y = G.Decode(key)
        local id = (KIND_ID[node.k] or 4) * 16777216 + math.floor(x / CELL) * 4096 + math.floor(y / CELL)
        local c = cells[id]
        if not c then
            c = { key = key, node = node, x = x, y = y, nodes = { node } }
            cells[id] = c
            list[#list + 1] = c
        else
            local known = false
            for _, n in ipairs(c.nodes) do if n == node then known = true break end end
            if not known then c.nodes[#c.nodes + 1] = node end
        end
    end
    for key, node in pairs(zone) do Put(key, node) end
    if withMine then
        for key, node in pairs(sp.mine) do Put(key, node) end
    end
    sp.clusters[withMine] = list
    return list
end

-- your log changed: only that map's split is redone (all of them when the
-- change has no map)
ns.On("NodesChanged", function(mapID)
    if mapID then split[mapID] = nil else wipe(split) end
end)
ns.On("Changed", function(key)
    if key == "*" or key == "map.database" or key == "language" then DB.Reset() end
end)
