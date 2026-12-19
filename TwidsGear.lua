local addon, Gear = ...
local UI, Sets = Gear.UI, C_EquipmentSet
local events = CreateFrame("Frame")
local previous, active, target, externalUntil, retryUntil
local queue, generation, talentCheck = {}, 0, 0
local scan

local function schedule(delay)
    generation = generation + 1
    local token = generation
    C_Timer.After(delay or 0.25, function()
        if token == generation then scan() end
    end)
end

local function dismiss()
    Gear.review = nil
    UI.hideReview()
end

local function reset()
    dismiss()
    queue, previous = {}, nil
    Gear.resetReturns()
end

local function checkGroup()
    local group = Gear.group()
    if not group then return end
    if active and active ~= group then
        reset()
        -- A native swap already sent to WoW cannot be cancelled. Let it land
        -- before applying the newest group, even after rapid double switches.
        if Gear.job and not (Gear.job.equip and Gear.job.waiting) then
            Gear.job.cancel = "Talent group changed."
        end
        target = Gear.db.automatic and Gear.db.names[group] and group or nil
        UI.refreshSetup()
    end
    active = group
end

local function talentsChanged()
    -- Forever can notify before GetActiveSpecGroup reflects the new tab.
    -- Multiple talent events in the same group must never re-equip a set.
    talentCheck = talentCheck + 1
    local token = talentCheck
    for _, delay in ipairs({ 0.15, 0.6, 1.4 }) do
        C_Timer.After(delay, function()
            if token == talentCheck and Gear.inWorld then
                checkGroup()
                schedule(0.1)
            end
        end)
    end
end

local function canReview()
    return Gear.db.ask and (Gear.db.names[1] or Gear.db.names[2]) and not Gear.db.recovery
end

local function reviewPlan(change, worn, group)
    return Gear.plan(change, Gear.db.names[group], worn, change.destinations[group], change.includes[group])
end

local function present(worn)
    if UI.configuring() then return end
    for i = #queue, 1, -1 do
        if Gear.alreadyIgnored(queue[i]) then table.remove(queue, i) end
    end
    while queue[1] do
        local change = queue[1]
        if Gear.current(change, worn) then
            local plans = {}
            change.destinations = change.destinations or {}
            change.includes = change.includes or { {}, {} }
            change.picks = change.picks or { {}, {} }
            for group = 1, 2 do
                plans[group] = reviewPlan(change, worn, group)
            end
            Gear.review = { change = change, plans = plans, worn = worn, count = #queue,
                from = Gear.incoming(change), items = Gear.promptItems(change), silence = {} }
            UI.showReview(Gear.review)
            return
        end
        table.remove(queue, 1)
    end
    dismiss()
end

local function tryAgain()
    retryUntil = retryUntil or GetTime() + 8
    if GetTime() < retryUntil then
        schedule(0.25)
    else
        retryUntil, target = nil, nil
        Gear.message("Gear is still busy. Check your bags and use /tg to try again.")
    end
end

scan = function()
    if not Gear.inWorld or Gear.job or InCombatLockdown() then return end
    checkGroup()
    if externalUntil and GetTime() < externalUntil then
        schedule(externalUntil - GetTime() + 0.05)
        return
    end
    externalUntil = nil
    if not Sets.CanUseEquipmentSets() then return end
    if target then
        if not active or not Gear.group() or GetCursorInfo() or UnitCastingInfo("player") or UnitChannelInfo("player") then
            return tryAgain()
        end
        local name = Gear.db.names[target]
        target, retryUntil = nil, nil
        if name and Gear.db.automatic and Gear.equip(name) then return end
    end

    local worn = Gear.inventory()
    if not worn then return tryAgain() end
    for _, item in ipairs(worn) do
        if item.locked then return tryAgain() end
    end
    retryUntil = nil
    if previous and canReview() then
        for i = #queue, 1, -1 do
            if not Gear.current(queue[i], worn) then table.remove(queue, i) end
        end
        for _, change in ipairs(Gear.changes(previous, worn, active)) do
            queue[#queue + 1] = change
        end
    end
    previous = worn

    if not Gear.db.welcomed and not UI.configuring() then
        Gear.db.welcomed = true
        if Sets.GetNumEquipmentSets() >= 2 then
            Gear.open()
        else
            Gear.message("Create sets in Equipment Manager, then use /tg to link them to your specs.")
        end
    end
    if canReview() then present(worn) end
end

function Gear.open()
    if not Gear.inWorld or Gear.job or InCombatLockdown() then
        return Gear.message("Open /tg after combat or the current swap.")
    end
    dismiss()
    UI.hideIncludes()
    UI.hideIgnored()
    Gear.db.welcomed = true
    if Gear.db.recovery then return UI.recovery() end
    UI.setup()
end

function Gear.openIgnored()
    if not Gear.inWorld or Gear.job or InCombatLockdown() or Gear.db.recovery then return Gear.open() end
    dismiss()
    UI.hideIncludes()
    UI.showIgnored()
end

function Gear.openIncludes()
    if not Gear.inWorld or Gear.job or InCombatLockdown() or Gear.db.recovery then return Gear.open() end
    local data = { worn = Gear.inventory(), sets = {}, includes = { {}, {} }, plans = {} }
    if not data.worn then return Gear.message("Wait until your equipment is available.") end
    for group = 1, 2 do
        local info = Gear.find(Gear.db.names[group])
        if info then data.sets[group] = Gear.readSet(info.id) end
    end
    if not next(data.sets) then
        Gear.message("Save at least one set link before choosing included slots.")
        return Gear.open()
    end
    dismiss()
    UI.hideIgnored()
    Gear.editor = data
    UI.showIncludes(data)
end

function Gear.editInclude(group, slot, include)
    local data = Gear.editor
    local set = data and data.sets[group]
    if not set or set.missing or set.lost > 0 or not set.items[slot] then return end
    data.includes[group][slot] = include
    data.plans[group] = Gear.includePlan(set, data.worn, data.includes[group])
    UI.showIncludes(data)
end

function Gear.saveIncludes()
    local data = Gear.editor
    if not data or Gear.job then return end
    if InCombatLockdown() or not Gear.inWorld then return Gear.message("Save after combat or loading.") end
    local worn, choices = Gear.inventory(), {}
    local valid = Gear.matches(worn, data.worn)
    for group = 1, 2 do
        local plan = data.plans[group]
        if plan and #plan.edits > 0 then
            if plan.reason then return Gear.message(plan.detail) end
            valid = valid and Gear.db.names[group] == plan.name and Gear.unchanged(plan.set)
            choices[#choices + 1] = plan
        end
    end
    if #choices == 0 then return end
    if not valid then
        Gear.message("Gear or sets changed. Nothing was saved. Check the refreshed slots.")
        return Gear.openIncludes()
    end
    UI.hideIncludes()
    Gear.update(choices, worn)
end

function Gear.keepWorn()
    if Gear.job or not Gear.db.recovery then return end
    Gear.db.recovery = nil
    reset()
    previous = Gear.inventory()
    Gear.message("Kept your gear. Review any TG Return and TG Edit sets in Equipment Manager.")
end

function Gear.configClosed()
    schedule(0.1)
end

function Gear.configure(names, automatic, ask)
    Gear.db.names, Gear.db.automatic, Gear.db.ask = names, automatic, ask
    Gear.db.configured = true
    if not automatic then target = nil end
    if not ask then reset() end
    schedule(0.1)
end

function Gear.equipNow(name)
    if InCombatLockdown() or Gear.job then return end
    reset()
    target = nil
    if not Gear.equip(name) then schedule() end
end

function Gear.selectSlot(group, slot)
    local data = Gear.review
    if not data or Gear.job or InCombatLockdown() then return end
    local base = Gear.pair(data.change)
    if not base or (slot ~= base and slot ~= base + 1) then return end
    data.change.destinations[group] = slot
    data.plans[group] = reviewPlan(data.change, data.worn, group)
    UI.showReview(data)
end

function Gear.setIncluded(group, slot, include)
    local data = Gear.review
    if not data or Gear.job or InCombatLockdown() then return end
    local plan = data.plans[group]
    if not plan or not plan.set then return end
    local selected = plan.destination
    local slots = data.change.slots
    if plan.keepMain and slot == 16 then return end
    if selected and selected ~= slot then return end
    if not selected and slots[1] ~= slot and slots[2] ~= slot then return end
    data.change.includes[group][slot] = include
    if data.from and slot == (selected or data.from) then
        data.change.picks[group][slot] = include and "new" or (plan.set.items[slot].ignored and "keep" or "ignore")
    end
    data.plans[group] = reviewPlan(data.change, data.worn, group)
    UI.showReview(data)
end

function Gear.skip()
    local review = Gear.review
    if not review or Gear.job then return end
    if next(review.silence) then
        if not Gear.current(review.change, Gear.inventory()) then
            Gear.message("Equipment changed. The ignored items list was not changed.")
        else
            Gear.rememberItems(review.change, review.silence)
            Gear.message("Item prompts disabled. Use /tg ignored to manage your list.")
        end
    end
    Gear.choose()
end

function Gear.choose(group, actions)
    local review = Gear.review
    if not review or Gear.job then return end
    if not group then
        table.remove(queue, 1)
        dismiss()
        schedule(0.05)
        return
    end
    if next(review.silence) or InCombatLockdown() or not Gear.inWorld then return end
    local worn, choices = Gear.inventory(), {}
    local valid = active == Gear.group() and Gear.matches(worn, review.worn)
    for i = 1, 2 do
        local plan = (actions or review.plans)[i]
        if group == i or group == 0 then
            if not plan or plan.reason then return end
            valid = valid and Gear.db.names[i] == plan.name and Gear.unchanged(plan.set)
            if plan.bagSlot then
                if not Gear.bagPosition(plan.desired[plan.bagSlot]) then
                    UI.showReview(review)
                    return Gear.message("The previous item must be unlocked and in your bags. Nothing was saved.")
                end
                -- Verify the bag move first, before committing the new item.
                table.insert(choices, 1, plan)
            else
                choices[#choices + 1] = plan
            end
        end
    end
    dismiss()
    if not valid then
        Gear.message("Your equipment changed. Review the current items before saving.")
        schedule()
        return
    end
    table.remove(queue, 1)
    if #choices == 0 or not Gear.update(choices, worn) then schedule() end
end

function Gear.pickItem(group, kind)
    local review = Gear.review
    if not review or not review.from or Gear.job or InCombatLockdown() then return end
    local option = review.options[group]
    if not option or not review.plans[group].set then return end
    if kind ~= "keep" and kind ~= "new" and kind ~= "previous" and kind ~= "ignore" then return end
    if kind == "previous" then
        if not option.previous then return end
        local otherPicks = review.change.picks[3 - group]
        for slot, pick in pairs(otherPicks) do
            if pick == "previous" then otherPicks[slot] = nil end
        end
    end
    review.change.picks[group][option.slot] = kind
    UI.showReview(review)
end

function Gear.shareNew()
    local review = Gear.review
    if not review or not review.from or Gear.job or InCombatLockdown() then return end
    for _, option in ipairs(review.options) do
        if not option.new or (option.new.reason and option.new.reason ~= "Up to date") then return end
    end
    for group, option in ipairs(review.options) do
        review.change.picks[group][option.slot] = option.new.reason and "keep" or "new"
    end
    UI.showReview(review)
end

function Gear.savePicks()
    local review = Gear.review
    if not review or not review.actions then return end
    local a, b = review.actions[1], review.actions[2]
    if not a and not b then return end
    Gear.choose(a and b and 0 or (a and 1 or 2), review.actions)
end

function Gear.operationDone(job)
    UI.progress(nil)
    if job.equip or job.moved then reset() end
    previous = Gear.inventory()
    schedule(0.2)
end

local function onEvent(_, event, ...)
    if event == "ADDON_LOADED" then
        if ... == addon then
            TwidsGearDB = TwidsGearDB or {}
            Gear.db = TwidsGearDB
            Gear.db.names = Gear.db.names or {}
            Gear.db.ignoredItems = Gear.db.ignoredItems or {}
            if Gear.db.skipFishingPoles == nil then Gear.db.skipFishingPoles = true end
            if Gear.db.automatic == nil then Gear.db.automatic = true end
            if Gear.db.ask == nil then Gear.db.ask = true end
        elseif ... == "Blizzard_UIPanels_Game" then
            UI.attach()
        end
    elseif event == "PLAYER_LOGIN" then
        UI.attach()
        if Gear.db.recovery then Gear.message("An update was interrupted. Use /tg to restore or keep your gear.") end
    elseif event == "PLAYER_ENTERING_WORLD" then
        Gear.inWorld = true
        externalUntil, retryUntil = nil, nil
        reset()
        checkGroup()
        if not Gear.job and not InCombatLockdown() then previous = Gear.inventory() end
        Gear.resume()
        schedule(0.45)
    elseif event == "PLAYER_LEAVING_WORLD" then
        Gear.inWorld = false
        if Gear.job then Gear.job.cancel = "Zone changed." end
        reset()
    elseif event == "ACTIVE_TALENT_GROUP_CHANGED" or event == "PLAYER_TALENT_UPDATE"
        or event == "PLAYER_SPECIALIZATION_CHANGED" then
        talentsChanged()
    elseif event == "PLAYER_REGEN_DISABLED" then
        dismiss()
        if Gear.job then Gear.job.cancel = "Interrupted by combat." end
        UI.progress(nil)
    elseif event == "PLAYER_REGEN_ENABLED" then
        Gear.resume()
        schedule()
    elseif event == "EQUIPMENT_SWAP_PENDING" or event == "EQUIPMENT_SWAP_FINISHED" then
        local success, id = ...
        if Gear.job then
            if event == "EQUIPMENT_SWAP_FINISHED" and Gear.job.waiting and (not id or id == Gear.job.waiting) then
                Gear.job.result = success
            end
        elseif event == "EQUIPMENT_SWAP_PENDING" or id or externalUntil then
            -- Suppress native set swaps too, including /equipset macros.
            reset()
            externalUntil = GetTime() + (event == "EQUIPMENT_SWAP_PENDING" and 6 or 0.25)
            if event == "EQUIPMENT_SWAP_FINISHED" and success and not InCombatLockdown() then
                local info = Gear.info(id)
                if info and info.equipped then
                    previous, externalUntil = Gear.inventory(), nil
                end
            end
            schedule()
        end
    elseif not Gear.job and Gear.inWorld then
        if event == "PLAYER_EQUIPMENT_CHANGED" then
            dismiss()
            schedule()
        elseif event == "EQUIPMENT_SETS_CHANGED" then
            UI.refreshSetup()
            schedule()
        elseif event == "BAG_UPDATE_DELAYED" and Gear.review and Gear.review.from then
            UI.showReview(Gear.review)
        end
    end
end

events:SetScript("OnEvent", onEvent)
for _, event in ipairs({
    "ADDON_LOADED", "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "PLAYER_LEAVING_WORLD",
    "ACTIVE_TALENT_GROUP_CHANGED", "PLAYER_TALENT_UPDATE", "PLAYER_SPECIALIZATION_CHANGED",
    "PLAYER_EQUIPMENT_CHANGED", "EQUIPMENT_SETS_CHANGED", "EQUIPMENT_SWAP_PENDING", "BAG_UPDATE_DELAYED",
    "EQUIPMENT_SWAP_FINISHED", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
}) do
    if C_EventUtils.IsEventValid(event) then events:RegisterEvent(event) end
end

SLASH_TWIDSGEAR1, SLASH_TWIDSGEAR2 = "/tg", "/twidsgear"
SlashCmdList.TWIDSGEAR = function(text)
    local command = text:lower():match("^%s*(%S+)")
    if command == "restore" then Gear.recover()
    elseif command == "include" then Gear.openIncludes()
    elseif command == "ignored" or command == "ignore" then Gear.openIgnored()
    else Gear.open() end
end
