-- Profiles.lua
-- Which settings a character uses (AceDB profiles): the shared one
-- ("Default", every character's until it picks another), its own (named
-- after the character, "Name - Realm") or any named one. A profile that
-- doesn't exist yet starts as a copy of the settings in use. What you have
-- gathered, the levels learned and the language are the account's: they
-- don't change with the profile.
--
-- AceDB files a character's choice under "Name - Realm", but in Forever the
-- realm's name is sometimes empty while the addons load: the same character
-- then counted as a new one, on the shared profile. So the choice (and the
-- weapons remembered) is kept in the character's own saved variables,
-- GlowingNodesCharDB = { profile, key, char }, which need no name.
local _, ns = ...
local L = ns.L

local P = {}
ns.Profiles = P

P.SHARED = "Default"

local function DB() return ns.Addon.db end

function P.Current() return DB():GetCurrentProfile() end

-- the name of this character's own profile: the one it was made with, or
-- what a new one would be called
function P.CharKey()
    local mine = GlowingNodesCharDB
    if mine and mine.key then return mine.key end
    local name, realm = UnitName("player"), GetRealmName()
    if realm and realm ~= "" then return name .. " - " .. realm end
    return name
end

local function Exists(name)
    return DB().sv.profiles ~= nil and rawget(DB().sv.profiles, name) ~= nil
end

-- the profile in use, kept with the character
local function Keep()
    local mine = GlowingNodesCharDB
    mine.profile = P.Current()
    if mine.profile == P.CharKey() then mine.key = mine.profile end
end

-- Up to 2.0.1 the choice was only in AceDB's, under one name or the other.
-- The names this character may have there; with more than one realm there is
-- no telling which is this character's, so only the one in use counts.
local function OldKeys(db)
    local now, prefix = db.keys.char, UnitName("player") .. " - "
    local keys, realms = { now }, 0
    for _, list in ipairs({ db.sv.profileKeys or {}, db.sv.char or {} }) do
        for key in pairs(list) do
            if key:sub(1, #prefix) == prefix and not tContains(keys, key) then keys[#keys + 1] = key end
        end
    end
    for _, key in ipairs(keys) do
        if key ~= prefix then realms = realms + 1 end
    end
    return realms > 1 and { now } or keys
end

local function TakeOld(db, mine)
    local keys = OldKeys(db)
    for _, key in ipairs(keys) do
        local name = db.sv.profileKeys[key]
        if name and name ~= P.SHARED then
            mine.profile = name
            -- its own profile (with no realm, it was saved as "Name -")
            if name == key or name == strtrim(key) then mine.key = name end
            break
        end
    end
    mine.profile = mine.profile or P.SHARED
    for _, key in ipairs(keys) do
        local old = db.sv.char and rawget(db.sv.char, key)
        if old and (old.pole or old.weapons and old.weapons.mh) then
            mine.char = CopyTable(old)
            break
        end
    end
end

-- at login, before anything reads the settings (Core/Init.lua)
function P.Restore(db)
    GlowingNodesCharDB = GlowingNodesCharDB or {}
    local mine = GlowingNodesCharDB
    if not mine.profile then TakeOld(db, mine) end
    mine.char = mine.char or { weapons = {} }
    -- deleted meanwhile from another character: the shared one
    if mine.profile ~= P.SHARED and not Exists(mine.profile) then mine.profile = P.SHARED end
    db:SetProfile(mine.profile)
    for _, event in ipairs({ "OnProfileChanged", "OnProfileCopied", "OnProfileReset" }) do
        db.RegisterCallback(P, event, Keep)
    end
end

-- every profile, the shared one first, then this character's, then the rest
-- by name
function P.List()
    local seen, rest = {}, {}
    for _, name in ipairs(DB():GetProfiles()) do
        if name ~= P.SHARED and name ~= P.CharKey() and not seen[name] then
            seen[name] = true
            rest[#rest + 1] = name
        end
    end
    table.sort(rest, function(a, b) return a:lower() < b:lower() end)
    table.insert(rest, 1, P.CharKey())
    table.insert(rest, 1, P.SHARED)
    return rest
end

-- the profiles other than the one in use that hold settings
function P.Others()
    local out = {}
    for _, name in ipairs(P.List()) do
        if name ~= P.Current() and Exists(name) then out[#out + 1] = name end
    end
    return out
end

function P.Label(name)
    if name == P.SHARED then return L.PROFILE_SHARED end
    return name
end

function P.IsPerChar() return P.Current() == P.CharKey() end

-- use a profile; a new one starts as a copy of the settings in use
function P.Use(name)
    name = name and strtrim(name)
    if not name or name == "" or name == P.Current() then return false end
    local from, isNew = P.Current(), not Exists(name)
    DB():SetProfile(name)
    if isNew then DB():CopyProfile(from, true) end
    ns.Print(L.MSG_PROFILE:format(P.Label(name)))
    return true
end

function P.PerChar(on)
    return P.Use(on and P.CharKey() or P.SHARED)
end

-- the settings of another profile into the one in use
function P.CopyFrom(name)
    if not name or name == P.Current() or not Exists(name) then return false end
    DB():CopyProfile(name)
    ns.Print(L.MSG_PROFILE_COPIED:format(P.Label(name)))
    return true
end

-- not the one in use; characters that used it go back to the shared one
function P.Delete(name)
    if not name or name == P.Current() or not Exists(name) then return false end
    DB():DeleteProfile(name, true)
    ns.Print(L.MSG_PROFILE_DELETED:format(P.Label(name)))
    ns.Fire("Changed", "profiles")
    return true
end
