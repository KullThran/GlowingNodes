-- Swap.lua
-- Your weapon and your fishing pole: it remembers, per character, the weapon
-- (and off-hand) you had before the pole went on, and the pole you fish with.
-- UI/SwapButton.lua swaps one for the other with a click (or its key), and
-- with fish.weaponBack the weapon goes back on by itself when you're done
-- fishing: when combat starts ("combat"), or also when you mount up
-- ("mount"). Only with the pole on and the weapon in your bags; nothing else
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

function Swap.Remember()
    local char = ns.char
    if not char then return end
    local mh = Equipped(MAIN)
    if not mh then return end -- empty hands: what you had is kept
    if Swap.IsPole(mh) then
        char.pole = mh
        return
    end
    local oh = Equipped(OFF)
    local w = char.weapons
    -- the main hand back and the off-hand still on its way: not "no off-hand"
    if not oh and w and w.mh == mh and w.oh and GetTime() < settleUntil then return end
    char.weapons = { mh = mh, oh = oh }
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
    else
        if event == "PLAYER_EQUIPMENT_CHANGED" or event == "PLAYER_ENTERING_WORLD" then
            Swap.Remember()
            wasMounted = Mounted()
        end
        ns.Fire("Swap")
    end
end)
for _, event in ipairs({ "PLAYER_REGEN_DISABLED", "PLAYER_MOUNT_DISPLAY_CHANGED", "PLAYER_EQUIPMENT_CHANGED",
    "PLAYER_ENTERING_WORLD", "BAG_UPDATE_DELAYED" }) do
    pcall(frame.RegisterEvent, frame, event)
end
if frame.RegisterUnitEvent then pcall(frame.RegisterUnitEvent, frame, "UNIT_AURA", "player") end
ns.On("Enable", function()
    Swap.Remember()
    ns.Fire("Swap")
end)
