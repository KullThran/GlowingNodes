-- Swap.lua
-- Your weapon and your fishing pole: it remembers, per character, the weapon
-- (and off-hand) you had before the pole went on, and the pole you fish with;
-- or the ones picked from your bags in UI/SwapWindow.lua.
-- UI/SwapButton.lua swaps one for the other with a click (or its key), and
-- with fish.weaponBack the weapon goes back on by itself when you're done
-- fishing: when combat starts ("combat"), or also when you mount up
-- ("mount"); and with fish.weaponIdle, also some seconds after you last
-- fished. Only with the pole on and the weapon in your bags; nothing else
-- is ever equipped.
local _, ns = ...

local Swap = {}
ns.Swap = Swap

Swap.BUTTON_MODES = { "off", "pole", "carry" } -- fish.swapButton: only the key, with the pole on, carrying one
Swap.BACK_MODES = { "off", "combat", "mount" }  -- fish.weaponBack
Swap.OFF_HAND_DELAY = 0.4 -- the off-hand goes on once the main hand has
Swap.SETTLE = 3           -- seconds a swap of ours takes to settle (the off-hand on its way)

local MAIN, OFF = 16, 17
local WEAPON, FISHING_POLE = 2, 20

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

local function Equipped(slot)
    return Ask(GetInventoryItemID, "player", slot)
end
Swap.Equipped = Equipped

-- a fishing pole: weapon (class 2), fishing pole (subclass 20)
function Swap.IsPole(id)
    if not id then return false end
    local instant = GetItemInfoInstant or (C_Item and C_Item.GetItemInfoInstant)
    if not instant then return false end
    local ok, _, _, _, _, _, class, subclass = pcall(instant, id)
    return ok and class == WEAPON and subclass == FISHING_POLE or false
end

function Swap.Icon(id)
    if not id then return nil end
    local instant = GetItemInfoInstant or (C_Item and C_Item.GetItemInfoInstant)
    local _, _, _, _, icon = Ask(instant, id)
    return icon
end

---------------------------------------------------------------------------
-- The bags
---------------------------------------------------------------------------

local Slots = (C_Container and C_Container.GetContainerNumSlots) or GetContainerNumSlots
local ItemAt = (C_Container and C_Container.GetContainerItemID) or GetContainerItemID

-- every item ID in the bags, once: id -> how many slots hold it
function Swap.Bags()
    local got = {}
    if not (Slots and ItemAt) then return got end
    for bag = 0, NUM_BAG_SLOTS or 4 do
        for slot = 1, Ask(Slots, bag) or 0 do
            local id = Ask(ItemAt, bag, slot)
            if id then got[id] = (got[id] or 0) + 1 end
        end
    end
    return got
end

-- the pole to put on: the one you fished with last, or the first in the bags
function Swap.PoleIn(bags)
    local char = ns.char
    if char and char.pole and bags[char.pole] then return char.pole end
    for id in pairs(bags) do
        if Swap.IsPole(id) then return id end
    end
end

-- the weapon (and off-hand) to put back, if they are in the bags
function Swap.WeaponsIn(bags)
    local w = ns.char and ns.char.weapons
    if not (w and w.mh and bags[w.mh]) then return nil end
    local oh = w.oh
    if oh and not bags[oh] then oh = nil end
    if oh == w.mh and bags[oh] < 2 then oh = nil end -- one copy only: the main hand takes it
    return w.mh, oh
end

-- how many you have of it: in the bags and in your hands
function Swap.Have(id, bags)
    if not id then return 0 end
    local n = bags[id] or 0
    if Equipped(MAIN) == id then n = n + 1 end
    if Equipped(OFF) == id then n = n + 1 end
    return n
end

-- the weapon (and off-hand) the swap puts back, picked or last worn, when you
-- have them: in the bags, or on
function Swap.Kept(bags)
    local w = ns.char and ns.char.weapons
    if not (w and w.mh and Swap.Have(w.mh, bags) > 0) then return nil end
    local oh = w.oh
    if oh and Swap.Have(oh, bags) < (oh == w.mh and 2 or 1) then oh = nil end
    return w.mh, oh
end

-- the pole the swap puts on: picked or last worn, else the one on, else the bags'
function Swap.KeptPole(bags)
    local char = ns.char
    if char and char.pole and Swap.Have(char.pole, bags) > 0 then return char.pole end
    local mh = Equipped(MAIN)
    if Swap.IsPole(mh) then return mh end
    return Swap.PoleIn(bags)
end

---------------------------------------------------------------------------
-- What you could pick: your weapons, off-hands and poles, in the bags and on
---------------------------------------------------------------------------

local MAINS = { INVTYPE_WEAPON = true, INVTYPE_2HWEAPON = true, INVTYPE_WEAPONMAINHAND = true }
local OFFS = { INVTYPE_SHIELD = true, INVTYPE_HOLDABLE = true }
local DUAL = { INVTYPE_WEAPON = true, INVTYPE_WEAPONOFFHAND = true } -- in the off hand: dual wielders only

local GetInfo = GetItemInfo or (C_Item and C_Item.GetItemInfo)

function Swap.EquipLoc(id)
    if not id then return nil end
    local instant = GetItemInfoInstant or (C_Item and C_Item.GetItemInfoInstant)
    local _, _, _, loc = Ask(instant, id)
    return loc
end

function Swap.TwoHand(id)
    return Swap.EquipLoc(id) == "INVTYPE_2HWEAPON"
end

-- mains, offs, poles: item IDs, each once, the best item level first
function Swap.Candidates(bags)
    bags = bags or Swap.Bags()
    local mains, offs, poles = {}, {}, {}
    local dual = true
    if CanDualWield then dual = Ask(CanDualWield) and true or false end
    local level = Ask(UnitLevel, "player") or 0
    local seen, ilvl, name = {}, {}, {}
    local function add(id)
        if not id or seen[id] then return end
        seen[id] = true
        local n, _, _, l, min = Ask(GetInfo, id)
        if min and level > 0 and min > level then return end -- not yet: too low to wear it
        ilvl[id], name[id] = l or 0, n or ""
        if Swap.IsPole(id) then
            poles[#poles + 1] = id
            return
        end
        local loc = Swap.EquipLoc(id)
        if MAINS[loc] then mains[#mains + 1] = id end
        if OFFS[loc] or (dual and DUAL[loc]) then offs[#offs + 1] = id end
    end
    add(Equipped(MAIN))
    add(Equipped(OFF))
    for id in pairs(bags) do add(id) end
    local function best(a, b)
        if ilvl[a] ~= ilvl[b] then return ilvl[a] > ilvl[b] end
        if name[a] ~= name[b] then return name[a] < name[b] end
        return a < b
    end
    table.sort(mains, best)
    table.sort(offs, best)
    table.sort(poles, best)
    return mains, offs, poles
end

-- what a swap would do now: "weapon" (the pole is on: back to it), "pole"
-- (put the pole on), or nil; and which items
function Swap.State()
    local bags = Swap.Bags()
    if Swap.IsPole(Equipped(MAIN)) then
        local mh, oh = Swap.WeaponsIn(bags)
        if mh then return "weapon", mh, oh end
        return nil
    end
    local pole = Swap.PoleIn(bags)
    if pole then return "pole", pole end
end

---------------------------------------------------------------------------
-- Remembering what you wear
---------------------------------------------------------------------------

local settleUntil = 0 -- a swap of ours under way

function Swap.Mark()
    settleUntil = GetTime() + Swap.SETTLE
end

-- What you wear is remembered when your hands change (char.seenMain and
-- seenOff: the hands last seen), so a pick from the window stands until you
-- put something else on yourself.
function Swap.Remember()
    local char = ns.char
    if not char then return end
    local mh = Equipped(MAIN)
    if not mh then return end -- empty hands: what you had is kept
    local oh = Equipped(OFF)
    if mh == char.seenMain and oh == char.seenOff then return end -- the same hands: a pick stands
    if Swap.IsPole(mh) then
        char.pole = mh
    else
        local w = char.weapons
        -- the main hand back and the off-hand still on its way: not "no off-hand"
        if not oh and w and w.mh == mh and w.oh and GetTime() < settleUntil then return end
        char.weapons = { mh = mh, oh = oh }
    end
    char.seenMain, char.seenOff = mh, oh
end

-- Picks from the window (UI/SwapWindow.lua): what the swap puts on next
local function Picked(char)
    local mh = Equipped(MAIN)
    if mh then char.seenMain, char.seenOff = mh, Equipped(OFF) end -- these hands are seen: the pick stands
    ns.Fire("Swap")
end

function Swap.PickWeapon(id)
    local char = ns.char
    if not (char and id) then return end
    local w = char.weapons or {}
    char.weapons = { mh = id, oh = (not Swap.TwoHand(id)) and w.oh or nil }
    Picked(char)
end

function Swap.PickOff(id) -- nil: no off-hand
    local char = ns.char
    if not char then return end
    local w = char.weapons or {}
    local mh = w.mh
    if not mh and not Swap.IsPole(Equipped(MAIN)) then mh = Equipped(MAIN) end
    if not mh then return end
    char.weapons = { mh = mh, oh = id }
    Picked(char)
end

function Swap.PickPole(id)
    local char = ns.char
    if not (char and id) then return end
    char.pole = id
    Picked(char)
end

---------------------------------------------------------------------------
-- The weapon back on by itself
---------------------------------------------------------------------------

local Equip = (C_Item and C_Item.EquipItemByName) or EquipItemByName

function Swap.EquipWeapons(why)
    if not (Equip and Swap.IsPole(Equipped(MAIN))) then return false end
    local mh, oh = Swap.WeaponsIn(Swap.Bags())
    if not mh then return false end
    Swap.Mark()
    pcall(Equip, mh, MAIN)
    if oh and C_Timer then
        C_Timer.After(Swap.OFF_HAND_DELAY, function()
            if Equipped(MAIN) == mh and Equipped(OFF) ~= oh then pcall(Equip, oh, OFF) end
        end)
    end
    ns.Debug("SWAP weapon back on: " .. tostring(why))
    return true
end

local function BackMode()
    local db = ns.db
    if not (db and db.enabled ~= false and db.fish) then return "off" end
    return db.fish.weaponBack or "combat"
end

local function Mounted()
    return (IsMounted and Ask(IsMounted)) and true or false
end

---------------------------------------------------------------------------
-- After fishing: with fish.weaponIdle on, the pole on and no fishing for
-- fish.weaponIdleSecs (no line out, no loot window), the weapon goes back on
-- by itself, out of combat. Only once you have fished since the pole went
-- on: walking to the water with it isn't "done fishing".
---------------------------------------------------------------------------

Swap.IDLE_SECONDS = { 10, 15, 20, 30, 45, 60, 90, 120, 180, 300 } -- fish.weaponIdleSecs
Swap.IDLE_EVERY = 1 -- seconds between looks while it waits

local lastFished -- the line last in (or the loot closed), with the pole on; nil: not fished since it went on

local function IdleWanted()
    local db = ns.db
    return db ~= nil and db.enabled ~= false and db.fish ~= nil and db.fish.weaponIdle == true
        and Swap.IsPole(Equipped(MAIN))
end

-- the line out (a channel: with the pole, Fishing) or the loot window open
local function Fishing()
    if Ask(UnitChannelInfo, "player") then return true end
    return LootFrame ~= nil and LootFrame.IsShown ~= nil and LootFrame:IsShown() == true
end

-- seconds before the weapon goes back on, or nil (off, or not fished yet)
function Swap.IdleLeft(now)
    if not (lastFished and IdleWanted()) then return nil end
    return lastFished + (ns.db.fish.weaponIdleSecs or 15) - (now or GetTime())
end

function Swap.CheckIdle(now)
    now = now or GetTime()
    if not IdleWanted() then
        lastFished = nil
        return
    end
    if Fishing() then
        lastFished = now
        return
    end
    local left = Swap.IdleLeft(now)
    if not left or left > 0 or InCombat() or Ask(UnitIsDeadOrGhost, "player") then return end
    lastFished = nil
    if Swap.EquipWeapons("idle") then ns.Print(ns.L.WEAPON_IDLE_DONE:format(ns.db.fish.weaponIdleSecs or 15)) end
end

-- looks once a second, only while the pole is on and the box ticked
local idle = CreateFrame("Frame")
idle:Hide()
Swap.idle = idle
local since = 0
idle:SetScript("OnUpdate", function(_, elapsed)
    since = since + elapsed
    if since < Swap.IDLE_EVERY then return end
    since = 0
    Swap.CheckIdle()
end)

-- fished since the pole went on (the after-fishing wait has started)
function Swap.Fished()
    return lastFished ~= nil
end

-- the swap asked for from the addon itself (UI/SwapWindow.lua), out of
-- combat: the pole on, or the weapon back
function Swap.SwapNow()
    if InCombat() or not Equip then return false end
    local state, item = Swap.State()
    if state == "weapon" then return Swap.EquipWeapons("window") end
    if state == "pole" then
        Swap.Mark()
        pcall(Equip, item, MAIN)
        return true
    end
    return false
end

local hadPole = false
function Swap.WatchIdle()
    local pole = Swap.IsPole(Equipped(MAIN))
    if pole ~= hadPole then lastFished = nil end -- the pole just went on (or off): not fished with it yet
    hadPole = pole
    idle:SetShown(IdleWanted())
end

local frame = CreateFrame("Frame")
Swap.frame = frame
local wasMounted = false

frame:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_REGEN_DISABLED" then
        -- combat begins: before the fight, the weapon
        if BackMode() ~= "off" then Swap.EquipWeapons("combat") end
    elseif event == "PLAYER_MOUNT_DISPLAY_CHANGED" or event == "UNIT_AURA" then
        -- mounted now and not before (the mount's aura, if the client lacks
        -- the mount event); the unit is never looked at: only yours is asked for
        local now = Mounted()
        if now and not wasMounted and BackMode() == "mount" and not InCombat() then Swap.EquipWeapons("mount") end
        wasMounted = now
    elseif event == "UNIT_SPELLCAST_CHANNEL_START" or event == "UNIT_SPELLCAST_CHANNEL_STOP"
        or event == "LOOT_CLOSED" then
        -- the line out or in, the catch looted: you're fishing, the wait starts again
        if IdleWanted() then lastFished = GetTime() end
    else
        if event == "PLAYER_EQUIPMENT_CHANGED" or event == "PLAYER_ENTERING_WORLD" then
            Swap.Remember()
            wasMounted = Mounted()
            Swap.WatchIdle()
        end
        ns.Fire("Swap")
    end
end)
for _, event in ipairs({ "PLAYER_REGEN_DISABLED", "PLAYER_MOUNT_DISPLAY_CHANGED", "PLAYER_EQUIPMENT_CHANGED",
    "PLAYER_ENTERING_WORLD", "BAG_UPDATE_DELAYED", "LOOT_CLOSED" }) do
    pcall(frame.RegisterEvent, frame, event)
end
-- only yours: the unit is never looked at
if frame.RegisterUnitEvent then
    for _, event in ipairs({ "UNIT_AURA", "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_CHANNEL_STOP" }) do
        pcall(frame.RegisterUnitEvent, frame, event, "player")
    end
end
ns.On("Enable", function()
    Swap.Remember()
    Swap.WatchIdle()
    ns.Fire("Swap")
end)
ns.On("Changed", function(key)
    if key == "*" or key == "enabled" or key == "fish.weaponIdle" then Swap.WatchIdle() end
end)
