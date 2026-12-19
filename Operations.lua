local _, Gear = ...
local Sets = C_EquipmentSet

local function requireState(ok, reason)
    if not ok then error(reason, 0) end
end

local function check(job)
    requireState(not job.cancel or job.restoring, job.cancel)
    requireState(not InCombatLockdown(), "Interrupted by combat.")
    requireState(Sets.CanUseEquipmentSets(), "Equipment Manager is unavailable.")
end

-- Swaps are asynchronous. A successful call is not proof the right items
-- arrived. Wait for unlocks, then compare the actual item GUIDs in every slot.
local function await(job, test, reason)
    for attempt = 1, 60 do
        check(job)
        local result = test(attempt)
        if result then return result end
        coroutine.yield()
    end
    error(reason, 0)
end

local function ready(id)
    if GetCursorInfo() or UnitCastingInfo("player") or UnitChannelInfo("player") then return end
    if id and Sets.EquipmentSetContainsLockedItems(id) then return end
    local worn = Gear.inventory()
    if not worn then return end
    for _, item in ipairs(worn) do
        if item.locked then return end
    end
    return worn
end

local function equip(job, set)
    local worn = await(job, function() return ready(set.id) end, "Gear is still locked or you are casting.")
    if set.items then
        requireState(Gear.unchanged(set), set.name .. " changed or has missing gear.")
        if Gear.matches(worn, set.items, true) then return end
    else
        -- A normal spec switch never writes a set. Use the manager's equipped
        -- flag even when one of the individual locations cannot be resolved.
        local info = Gear.info(set.id)
        requireState(job.equip and info and info.name == set.name and info.lost == 0,
            "Check " .. set.name .. " for missing items. Keep the gear in your bags.")
        if info.equipped then return end
    end
    job.waiting, job.result, job.deadline = set.id, nil, GetTime() + 6
    if not Sets.UseEquipmentSet(set.id) then
        job.waiting = nil
        error("Could not equip " .. set.name .. ".", 0)
    end
    coroutine.yield()
    await(job, function(attempt)
        requireState(job.result ~= false, "Swap failed for " .. set.name .. ".")
        if not job.result and attempt < 3 then return end
        if not set.items then
            local info = Gear.info(set.id)
            return info and info.name == set.name and info.equipped
        end
        return Gear.matches(ready(set.id), set.items, true)
    end, "Could not verify the swap to " .. set.name .. ".")
    job.waiting, job.result = nil, nil
end

-- The ignore mask belongs to the entire Equipment Manager UI, not the set.
-- Never leave the player's in-progress edits changed, even on a Lua error.
local function setMask(items)
    for slot = 1, #Gear.slots do
        local ignored = items[slot].ignored == true
        if Sets.IsSlotIgnoredForSave(slot) ~= ignored then
            if ignored then Sets.IgnoreSlotForSave(slot) else Sets.UnignoreSlotForSave(slot) end
        end
    end
end

local function withMask(items, action, ...)
    local previous = {}
    for slot = 1, #Gear.slots do
        previous[slot] = { ignored = Sets.IsSlotIgnoredForSave(slot) }
    end
    local ok, reason = pcall(function(...)
        setMask(items)
        for slot = 1, #Gear.slots do
            requireState(Sets.IsSlotIgnoredForSave(slot) == (items[slot].ignored == true),
                "Equipment Manager did not accept the ignored slots.")
        end
        action(...)
    end, ...)
    setMask(previous)
    requireState(ok, reason)
end

local function verify(job, expected)
    await(job, function() return Gear.unchanged(expected) end,
        "Could not verify the saved contents of " .. expected.name .. ". Check Equipment Manager.")
end

-- Blizzard saves worn gear. Keep a complete return set before moving any
-- item and use a temporary overlay for changes to already managed slots.
local function temporary(job, key, prefix, items, worn)
    local existing = {}
    for _, id in ipairs(Sets.GetEquipmentSetIDs()) do existing[id] = true end
    local n = 1
    while Gear.find(prefix .. n) do n = n + 1 end
    local name = prefix .. n
    withMask(items, Sets.CreateEquipmentSet, name, "132607")
    local temp = await(job, function() return Gear.find(name) end, "Could not create " .. name .. ".")
    requireState(not existing[temp.id], "Equipment Manager reused an existing set.")
    temp.items = items
    job[key] = temp
    if not Gear.unchanged(temp) then
        -- Some clients initialize a new set with all slots enabled.
        requireState(Gear.matches(ready(), worn), "Gear changed during setup.")
        withMask(items, Sets.SaveEquipmentSet, temp.id)
    end
    verify(job, temp)
    return temp
end

local function moveToSlot(job, to, expected, pickup, ...)
    check(job)
    requireState(not InRepairMode() and not SpellCanTargetItem() and not CursorHasItem() and not GetCursorInfo(),
        "Finish the cursor action before switching slots.")
    job.positioning, job.deadline = expected, GetTime() + 6
    local ok, reason = pcall(function(...)
        pickup(...)
        requireState(CursorHasItem() and C_PaperDollInfo.CursorCanGoInSlot(to), "Cannot move this item to " .. Gear.slots[to] .. ".")
        PickupInventoryItem(to)
    end, ...)
    if CursorHasItem() then ClearCursor() end
    if not ok then job.positioning = nil end
    requireState(ok, reason)
    await(job, function() return Gear.matches(ready(), expected, true) end,
        "Could not verify the move to " .. Gear.slots[to] .. ".")
    job.positioning = nil
end

local function positionItem(job, plan)
    local from, to = plan.source, plan.destination
    requireState((from == 11 and to == 12) or (from == 12 and to == 11)
        or (from == 13 and to == 14) or (from == 14 and to == 13), "Invalid slot pair.")
    requireState(Gear.matches(ready(), job.original), "Gear changed before switching slots.")
    local swapped = { unpack(job.original) }
    swapped[from], swapped[to] = swapped[to], swapped[from]
    moveToSlot(job, to, swapped, PickupInventoryItem, from)
    return swapped
end

-- Resolve the explicitly chosen previous item after equipping the target
-- set, as the swap may have moved it to a different bag.
local function putBackPrevious(job, plan)
    local slot = plan.bagSlot
    requireState(#plan.edits == 1 and plan.edits[1] == slot and Gear.unchanged(plan.set)
        and Gear.matches(ready(), plan.set.items, true),
        "The other set changed before the previous item could be equipped.")
    local bag, index = Gear.bagPosition(plan.desired[slot])
    requireState(bag, "The previous item is no longer available in your bags.")
    moveToSlot(job, slot, plan.desired, C_Container.PickupContainerItem, bag, index)
end

local function removeTemporary(temp)
    if not temp then return end
    -- IDs can be reused. Even our own temporary names are not enough proof.
    if Gear.unchanged(temp) then
        Sets.DeleteEquipmentSet(temp.id)
    else
        Gear.message("Left " .. temp.name .. " in Equipment Manager because it changed.")
    end
end

local function save(job, plan)
    local set = plan.set
    local worn = await(job, function() return ready(set.id) end, "Items are still locked.")
    requireState(Gear.unchanged(set), set.name .. " changed since the question was shown.")
    requireState(Gear.matches(worn, plan.desired, true), "Other gear changed. Skipped " .. set.name .. ".")
    withMask(plan.desired, Sets.SaveEquipmentSet, set.id)
    verify(job, { id = set.id, name = set.name, items = plan.desired })
    job.saved[#job.saved + 1] = set.name
end

local function restore(job)
    if job.backup and job.moved then
        Gear.UI.progress("Restoring your gear")
        -- A request sent immediately before combat can land after combat.
        -- Don't mistake the still-worn original for a completed restoration.
        while ((job.waiting and job.result == nil) or (job.positioning and not Gear.matches(ready(), job.positioning, true)))
            and GetTime() < job.deadline do
            coroutine.yield()
        end
        if not Gear.matches(ready(), job.original) then
            equip(job, job.backup)
        end
        requireState(Gear.matches(ready(), job.original), "Could not verify the original gear.")
        job.moved, Gear.db.recovery = false, nil
    end
    removeTemporary(job.patch)
    job.patch = nil
end

local function update(job)
    for _, plan in ipairs(job.plans) do
        local set = plan.set
        Gear.UI.progress("Updating " .. set.name)
        local worn = await(job, function() return ready(set.id) end, "Items are still locked.")
        if plan.bagSlot then
            requireState(not InRepairMode() and not SpellCanTargetItem() and not CursorHasItem(),
                "Finish the cursor action before using the previous item.")
            requireState(Gear.bagPosition(plan.desired[plan.bagSlot]), "The previous item is no longer available in your bags.")
        end
        requireState(Gear.matches(worn, job.original), "Gear changed before the update.")
        requireState(Gear.unchanged(set), set.name .. " changed since the question was shown.")
        if plan.swap then
            if not job.backup then temporary(job, "backup", "TG Return ", job.original, job.original) end
            Gear.db.recovery = { backup = job.backup }
            job.moved = true
            -- A change to the flags alone needs no overlay. An exclusion
            -- must never move a ring to the slot that is being ignored.
            if plan.needsPatch then
                if plan.destination ~= plan.source then worn = positionItem(job, plan) end
                temporary(job, "patch", "TG Edit ", plan.patch, worn)
                Gear.db.recovery.patch = job.patch
            end
            requireState(Gear.matches(ready(), worn), "Gear changed before the swap.")
            equip(job, set)
            if job.patch then equip(job, job.patch) end
            if plan.bagSlot then putBackPrevious(job, plan) end
        end
        save(job, plan)
        if job.moved then restore(job) end
    end
end

local function cleanup(job)
    restore(job)
    removeTemporary(job.backup)
end

-- One short-lived worker at a time. Recovery has its own coroutine so even
-- an API exception or a timeout inside the main operation goes through it.
local function step(job)
    if Gear.job ~= job then return end
    if not Gear.inWorld or InCombatLockdown() then
        if not job.restoring then job.cancel = "Update interrupted." end
        job.paused = true
        return -- PLAYER_REGEN_ENABLED / PLAYER_ENTERING_WORLD resumes it.
    end
    local ok, reason = coroutine.resume(job.worker, job)
    if ok and coroutine.status(job.worker) ~= "dead" then
        C_Timer.After(0.10, function() step(job) end)
        return
    end

    if not ok then Gear.message("|cffffa187" .. tostring(reason) .. "|r") end
    if not job.restoring and (job.patch or job.backup) then
        job.restoring = true
        job.worker = coroutine.create(cleanup)
        step(job)
        return
    end
    if job.moved then
        Gear.message("Use /tg to restore or keep your gear. Your backup is " .. job.backup.name .. ".")
    end
    if #job.saved > 0 then Gear.message("Updated " .. table.concat(job.saved, " and ") .. ".") end
    Gear.job = nil
    Gear.operationDone(job)
end

local function start(job, work)
    if Gear.job or InCombatLockdown() or not Gear.inWorld then return false end
    if Gear.db.recovery and not job.restoring then
        Gear.message("Use /tg to finish the previous swap first.")
        return false
    end
    Gear.job = job
    job.saved = {}
    job.worker = coroutine.create(work)
    step(job)
    return true
end

function Gear.resume()
    local job = Gear.job
    if job and job.paused then
        job.paused = nil
        step(job)
    end
end

function Gear.update(plans, worn)
    return start({ plans = plans, original = worn }, update)
end

function Gear.equip(name)
    local info = Gear.find(name)
    if not info then
        Gear.message("Link the set again in /tg. It was renamed or removed.")
        return false
    end
    return start({ equip = name }, function(job)
        Gear.UI.progress("Equipping " .. name)
        local set = Gear.readSet(info.id)
        -- Prefer instance-by-slot verification, including ring order.
        local complete = set and not set.missing and set.lost == 0
        equip(job, complete and set or info)
    end)
end

function Gear.recover()
    local recovery = Gear.db.recovery
    if not recovery then return Gear.message("No gear to restore.") end
    if InCombatLockdown() then return Gear.message("Use /tg restore after combat.") end
    local backup = recovery.backup
    if not Gear.unchanged(backup) then
        return Gear.message("Check " .. backup.name .. " in Equipment Manager. The backup changed or has missing gear.")
    end
    return start({
        backup = backup, patch = recovery.patch, original = backup.items,
        restoring = true, moved = true,
    }, cleanup)
end
