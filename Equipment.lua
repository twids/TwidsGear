local _, Gear = ...
local Sets = C_EquipmentSet
local EMPTY = { guid = "", id = 0 }
local IGNORED = { ignored = true }
local MISSING = { missing = true }

Gear.groups = { "Primary", "Secondary" }
Gear.slots = {
    "Head", "Neck", "Shoulders", "Shirt", "Chest", "Waist", "Legs", "Feet",
    "Wrists", "Hands", "Ring 1", "Ring 2", "Trinket 1", "Trinket 2", "Back",
    "Main hand", "Off hand", "Ranged", "Tabard",
}

function Gear.group()
    local group = C_SpecializationInfo.GetActiveSpecGroup()
    if group == 1 or group == 2 then return group end
end

function Gear.message(text)
    print("|cffffcd73Twids Gear|r  " .. text)
end

function Gear.info(id)
    if not id then return end -- 0 is a valid set ID.
    local name, icon, actualID, equipped, _, _, _, lost = Sets.GetEquipmentSetInfo(id)
    if name and name ~= "" and id == actualID then
        return { id = id, name = name, icon = icon, equipped = equipped, lost = lost }
    end
end

-- Resolve by name each time. A deleted set's numeric ID can be reused.
function Gear.find(name)
    if not name then return end
    local info = Gear.info(Sets.GetEquipmentSetID(name))
    if info and info.name == name then return info end
end

function Gear.list()
    local result = {}
    for _, id in ipairs(Sets.GetEquipmentSetIDs()) do
        local info = Gear.info(id)
        if info then result[#result + 1] = info end
    end
    table.sort(result, function(a, b) return a.name < b.name end)
    return result
end

-- Same item ID is not enough for rings, random suffixes or different enchants.
-- Refuse an incomplete snapshot instead of treating an unreadable slot as empty.
local function itemAt(location)
    if not location or not C_Item.DoesItemExist(location) then return end
    local guid = C_Item.GetItemGUID(location)
    local id = C_Item.GetItemID(location)
    if issecretvalue and (issecretvalue(guid) or issecretvalue(id)) then return end
    if not guid or not id then return end
    return {
        guid = guid, id = id, link = C_Item.GetItemLink(location),
        icon = C_Item.GetItemIconByID(id), locked = C_Item.IsLocked(location),
    }
end

function Gear.inventory()
    local items = {}
    for slot = 1, #Gear.slots do
        local location = ItemLocation:CreateFromEquipmentSlot(slot)
        local item = itemAt(location)
        if not item then
            local id = GetInventoryItemID("player", slot)
            if (issecretvalue and issecretvalue(id)) or (id and id ~= 0) then return end
        end
        items[slot] = item or EMPTY
    end
    return items
end

-- A bag index captured when the prompt opened may already be stale. Resolve
-- the instance again immediately before pickup, even for identical item IDs.
function Gear.bagPosition(item)
    if not item or not item.guid or item.guid == "" then return end
    local location = C_Item.GetItemLocation and C_Item.GetItemLocation(item.guid)
    if not location or not location.GetBagAndSlot then return end
    local bag, slot = location:GetBagAndSlot()
    if not bag or not slot or bag < BACKPACK_CONTAINER or bag > NUM_BAG_SLOTS then return end
    local actual = itemAt(ItemLocation:CreateFromBagAndSlot(bag, slot))
    if not Gear.same(actual, item) or actual.locked then return end
    return bag, slot
end

local function savedItem(packed)
    if packed == 0 then return EMPTY end
    -- GetIgnoredSlots is authoritative. A sentinel by itself must never
    -- count as proof that an exclusion was successfully saved.
    if not packed or packed == 1 or packed < 0 then return MISSING end
    local where = EquipmentManager_GetLocationData(packed)
    if where.isPlayer and not where.isBank then
        if where.isBags then
            return itemAt(ItemLocation:CreateFromBagAndSlot(where.bag, where.slot)) or MISSING
        end
        return itemAt(ItemLocation:CreateFromEquipmentSlot(where.slot)) or MISSING
    end
    return MISSING
end

function Gear.readSet(id)
    local set = Gear.info(id)
    if not set then return end
    local locations, ignored = Sets.GetItemLocations(id), Sets.GetIgnoredSlots(id)
    if not locations or not ignored then return end
    set.items = {}
    for slot = 1, #Gear.slots do
        local item = ignored[slot] and IGNORED or savedItem(locations[slot])
        set.items[slot] = item
        if item.missing then set.missing = slot end
    end
    return set
end

function Gear.same(a, b)
    return a and b and ((a.ignored and b.ignored) or (a.guid ~= nil and a.guid == b.guid))
end

function Gear.matches(actual, expected, allowIgnored)
    if not actual or not expected then return false end
    for slot = 1, #Gear.slots do
        if not (allowIgnored and expected[slot].ignored) and not Gear.same(actual[slot], expected[slot]) then
            return false
        end
    end
    return true
end

function Gear.unchanged(original)
    local now = Gear.readSet(original.id)
    return now and now.name == original.name and Gear.matches(now.items, original.items)
end

function Gear.isTwoHander(item)
    return item and item.id and item.id > 0 and select(4, C_Item.GetItemInfoInstant(item.id)) == "INVTYPE_2HWEAPON"
end

-- These preferences only filter manual questions. Equipment Manager's
-- included slots and the spec switcher still use the real, complete gear.
local weapon = Enum and Enum.ItemClass and Enum.ItemClass.Weapon or 2
local pole = Enum and Enum.ItemWeaponSubclass and Enum.ItemWeaponSubclass.Fishingpole or 20
local displaced = {}

local function isFishingPole(item)
    if not item or not item.id or item.id == 0 then return false end
    local _, _, _, _, _, class, subclass = C_Item.GetItemInfoInstant(item.id)
    return class == weapon and subclass == pole
end

local function ignoredItem(item)
    return item and item.id and item.id > 0 and
        (Gear.db.ignoredItems[item.id] or (Gear.db.skipFishingPoles and isFishingPole(item)))
end

function Gear.resetReturns()
    displaced = {}
end

-- Remember exactly what was displaced, including the off hand when a
-- fishing pole is equipped. A different upgrade must still get a question.
local function rememberReturn(slot, original, cause)
    local prior = displaced[slot]
    displaced[slot] = { guid = prior and prior.guid or original.guid, cause = cause }
end

local function silentChange(before, after, slot)
    local prior, item = before[slot], after[slot]
    local cause = ignoredItem(item) and item
    if slot == 17 and item == EMPTY and ignoredItem(after[16]) and
        (Gear.isTwoHander(after[16]) or isFishingPole(after[16])) then
        cause = after[16]
    end
    if cause then
        rememberReturn(slot, prior, cause)
        return true
    end
    local pending = displaced[slot]
    if pending then
        if item ~= EMPTY or pending.guid == "" then displaced[slot] = nil end
        if ignoredItem(pending.cause) and (item == EMPTY or item.guid == pending.guid) then return true end
    end
    return item == EMPTY and ignoredItem(prior)
end

-- Offer the incoming item(s). A forced empty off hand has no item to
-- silence. On a pure unequip, offer the item taken off instead.
function Gear.promptItems(change)
    local result, seen = {}, {}
    local function collect(items)
        for _, slot in ipairs(change.slots) do
            local item = items[slot]
            if item.id and item.id > 0 and not seen[item.id] then
                result[#result + 1] = item
                seen[item.id] = true
            end
        end
    end
    collect(change.after)
    if #result == 0 then collect(change.before) end
    return result
end

function Gear.alreadyIgnored(change)
    for _, item in ipairs(Gear.promptItems(change)) do
        if not ignoredItem(item) then return false end
    end
    return true
end

function Gear.rememberItems(change, selected)
    for _, item in ipairs(Gear.promptItems(change)) do
        if selected[item.id] then
            Gear.db.ignoredItems[item.id] = { link = item.link, icon = item.icon }
        end
    end
    for _, slot in ipairs(change.slots) do
        if not Gear.same(change.before[slot], change.after[slot]) then
            silentChange(change.before, change.after, slot)
        end
    end
end

function Gear.ignoredList()
    local items = {}
    for id, info in pairs(Gear.db.ignoredItems) do
        items[#items + 1] = { id = id, link = info.link, icon = info.icon }
    end
    table.sort(items, function(a, b) return a.id < b.id end)
    return items
end

-- Represent one physical action. Linked swaps share a question, unrelated
-- changes (even within one frame) stay separate and can get different answers.
function Gear.changes(before, after, group)
    local result, changed = {}, {}
    local activeSet, checked
    for slot = 1, #Gear.slots do
        if not Gear.same(before[slot], after[slot]) and not silentChange(before, after, slot) then
            if not checked and group then
                local info = Gear.find(Gear.db.names[group])
                activeSet = info and Gear.readSet(info.id)
                checked = true
            end
            -- Only the exact saved position qualifies. A saved empty slot
            -- can match, but an ignored slot or a second copy cannot.
            if not activeSet or not Gear.same(after[slot], activeSet.items[slot]) then
                changed[slot] = true
            end
        end
    end
    -- Restoring a saved weapon can cause the other hand to be emptied.
    if not changed[16] and not Gear.same(before[16], after[16]) and after[17] == EMPTY
        and Gear.isTwoHander(after[16]) then
        changed[17] = nil
    elseif not changed[17] and not Gear.same(before[17], after[17]) and after[17] ~= EMPTY
        and after[16] == EMPTY and Gear.isTwoHander(before[16]) then
        changed[16] = nil
    end
    for slot = 1, #Gear.slots do
        if changed[slot] then
            local slots = { slot }
            if slot == 16 and (changed[17] or (Gear.isTwoHander(after[16]) and after[17] == EMPTY)) then
                slots[2], changed[17] = 17, nil
            elseif (slot == 11 or slot == 13) and changed[slot + 1] then
                local moved = before[slot] ~= EMPTY and Gear.same(before[slot], after[slot + 1])
                local replaced = after[slot] ~= EMPTY and Gear.same(after[slot], before[slot + 1])
                if moved or replaced then slots[2], changed[slot + 1] = slot + 1, nil end
            end
            -- A shield can force a worn two-hander off. The player's other
            -- set may have its own one-hander that must stay in that set.
            local keepMain = slot == 16 and slots[2] == 17 and Gear.isTwoHander(before[16])
                and after[16] == EMPTY and after[17] ~= EMPTY
            result[#result + 1] = { slots = slots, before = before, after = after, keepMain = keepMain }
        end
    end
    return result
end

function Gear.current(change, worn)
    if not worn then return false end
    for _, slot in ipairs(change.slots) do
        if not Gear.same(change.after[slot], worn[slot]) then return false end
    end
    return true
end

-- Only a newly equipped single ring or trinket can be redirected. Unequips
-- and swaps of both slots always refer to exactly the positions shown.
function Gear.pair(change)
    local slot = change.slots[1]
    if #change.slots ~= 1 or change.after[slot].id == 0 then return end
    if slot == 11 or slot == 12 then return 11 end
    if slot == 13 or slot == 14 then return 13 end
end

-- An ignored slot normally survives the swap untouched. If its item
-- already belongs to a different saved slot, the original set may move
-- that exact instance away before we save the new flags.
local function needsOverlay(set, worn, slot, item)
    if item.ignored then return false end
    if not set.items[slot].ignored or not Gear.same(worn[slot], item) then return true end
    if item.id == 0 then return false end
    for _, saved in ipairs(set.items) do
        if Gear.same(saved, item) then return true end
    end
    return false
end

-- Unspecified slots keep their saved items. IGNORED means a deliberate
-- exclusion, whereas EMPTY means the set should actively empty the slot.
local function buildPlan(name, set, worn, requested, bagSlot)
    local plan = { name = name, set = set, patch = {}, desired = {}, edits = {}, bagSlot = bagSlot }
    local function blocked(reason, detail)
        plan.reason, plan.detail = reason, detail
        return plan
    end
    if not name then return blocked("Not linked", "Use /tg to link an Equipment Manager set.") end
    if not set then return blocked("Unavailable", "Check the set name and link it again in /tg.") end
    if set.missing or set.lost > 0 then
        return blocked("Missing gear", "Bring all saved items into your bags before updating this set.")
    end
    local seen, tracked, duplicate = {}, false, false
    for slot = 1, #Gear.slots do
        local old = set.items[slot]
        local item = requested[slot] or old
        plan.desired[slot] = item
        plan.patch[slot] = IGNORED
        if requested[slot] and not item.ignored then tracked = true end
        if not Gear.same(item, old) then
            plan.edits[#plan.edits + 1] = slot
            if slot ~= bagSlot and needsOverlay(set, worn, slot, item) then
                plan.patch[slot] = item
                plan.needsPatch = true
            end
        end
        if item.guid and item.guid ~= "" then
            if seen[item.guid] then duplicate = true end
            seen[item.guid] = true
        end
    end
    if #plan.edits == 0 then
        if not tracked then return blocked("Ignored", "Check Include to save this slot in this set.") end
        return blocked("Up to date", "This set already has the selected gear.")
    end
    if duplicate then
        return blocked("Slot conflict", "This item is already used in another slot of this set.")
    end
    if Gear.isTwoHander(plan.desired[16]) and plan.desired[17].guid and plan.desired[17].guid ~= "" then
        return blocked("Check hands", "A two-handed item and an off-hand item cannot be saved together.")
    end
    plan.swap = not Gear.matches(worn, plan.desired, true)
    plan.temporary = plan.swap and (plan.needsPatch and 2 or 1) or 0
    if Sets.GetNumEquipmentSets() + plan.temporary > MAX_EQUIPMENT_SETS_PER_PLAYER then
        return blocked("No room", plan.temporary == 1 and "One free set slot is needed to restore your gear."
            or "Two free Equipment Manager set slots are needed for a temporary swap.")
    end
    return plan
end

local function changePlan(change, name, set, worn, destination, includes, forceInclude)
    local pair = Gear.pair(change)
    local source = pair and change.slots[1]
    local target = pair and ((destination == pair or destination == pair + 1) and destination or source)
    local requested = {}
    if set then
        for _, from in ipairs(change.slots) do
            local slot = target or from
            local include = slot == forceInclude or (includes and includes[slot])
            if include == nil then include = not set.items[slot].ignored end
            if not (change.keepMain and slot == 16) then
                requested[slot] = include and change.after[from] or IGNORED
            end
        end
    end
    local plan = buildPlan(name, set, worn, requested)
    plan.source, plan.destination, plan.keepMain = source, target, change.keepMain
    return plan
end

function Gear.plan(change, name, worn, destination, includes)
    local info = Gear.find(name)
    return changePlan(change, name, info and Gear.readSet(info.id), worn, destination, includes)
end

-- Only a single incoming item has an unambiguous "previous" and "new".
-- Genuine two-slot swaps and unequips retain their paired review.
function Gear.incoming(change)
    local slot = change.keepMain and 17 or change.slots[1]
    if change.after[slot].id == 0 then return end
    if #change.slots == 1 or change.keepMain or
        (slot == 16 and Gear.isTwoHander(change.after[slot]) and change.after[17].id == 0) then
        return slot
    end
end

-- Nothing is selected on open. Choosing the previous item suggests the
-- new one for the other set, without overriding an explicit choice there.
function Gear.reviewActions(review)
    local change, from = review.change, review.from
    local old = change.before[from]
    review.options, review.actions = {}, {}
    for group, base in ipairs(review.plans) do
        local set, slot = base.set, base.destination or from
        local pick = change.picks[group][slot] or "keep"
        local option = { slot = slot, pick = pick }
        review.options[group] = option
        if set then
            option.new = changePlan(change, base.name, set, review.worn, base.destination, change.includes[group], slot)
            if old.id ~= 0 then
                option.previous = buildPlan(base.name, set, review.worn, { [slot] = old }, slot)
            end
            if pick == "ignore" then
                review.actions[group] = buildPlan(base.name, set, review.worn, { [slot] = IGNORED })
            elseif option[pick] and option[pick].reason ~= "Up to date" then
                review.actions[group] = option[pick]
            end
            if review.actions[group] then
                review.actions[group].destination = base.destination
            end
        end
    end
    for group, option in ipairs(review.options) do
        local other = 3 - group
        local partner = review.options[other]
        if option.pick == "previous" and option.previous and partner.new and not change.picks[other][partner.slot]
            and partner.new.reason ~= "Up to date" then
            partner.pick, partner.suggested = "new", true
            review.actions[other] = partner.new
        end
    end
end

-- In the standalone editor, rechecking an originally included slot must
-- restore the original saved item, even if a different item is being worn.
function Gear.includePlan(set, worn, includes)
    local requested = {}
    for slot, include in pairs(includes) do
        if include and set.items[slot].ignored then
            requested[slot] = worn[slot]
        elseif not include then
            requested[slot] = IGNORED
        end
    end
    return buildPlan(set.name, set, worn, requested)
end
