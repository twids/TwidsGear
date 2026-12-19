local f, api = wow, C_EquipmentSet
tests = {}

local function steady()
    assert(not Gear.job and not Gear.review, "Job or prompt left open")
    assert(not Gear.db.recovery, "Backup left unresolved")
    assert(api.GetNumEquipmentSets() == 2, "Temporary sets left behind")
    assert(f.mask[8] and not f.mask[19] and not f.mask[4], "Changed the open editor")
end

local function manual(slot, id)
    f.wear(slot, id)
    f.advance(.5)
    assert(TwidsGearReview:IsShown() and Gear.review, "Missing manual prompt")
    return Gear.review
end

function tests.automatic_both_directions()
    f.login()
    assert(#f.calls == 0)
    f.talent(2)
    f.advance()
    assert(#f.calls == 1 and f.calls[1] == "Tank" and f.gear[5] == 205)
    f.talent(1)
    f.advance()
    assert(#f.calls == 2 and f.calls[2] == "Fury" and f.gear[5] == 105)
    assert(f.gear[4] == 104 and #f.saves == 0)
    steady()
end

function tests.first_run_suggests_only()
    f.login(true)
    assert(TwidsGearSettings:IsShown() and not Gear.db.names[1])
    TwidsGearSettings:click("Save links")
    assert(Gear.db.names[1] == "Fury" and Gear.db.names[2] == "Tank")
    assert(#f.saves == 0 and #f.calls == 0 and Gear.db.automatic and Gear.db.ask)
    steady()
end

function tests.update_both_preserves_other_items()
    f.login()
    local review = manual(11, 311)
    assert(not review.plans[1].swap and review.plans[2].swap)
    TwidsGearReview:click("New for both")
    TwidsGearReview:click("Save both sets")
    f.advance()
    assert(f.sets[0].gear[11] == 311 and f.sets[4].gear[11] == 311)
    assert(f.sets[0].gear[5] == 105 and f.sets[4].gear[5] == 205)
    assert(f.gear[11] == 311 and f.gear[5] == 105 and f.gear[16] == 116)
    assert(#f.deleted == 2 and #f.saves == 2)
    steady()
end

function tests.manual_active_only()
    f.login()
    manual(1, 301)
    TwidsGearReview:click("New item", 1)
    TwidsGearReview:click("Save Fury only")
    f.advance()
    assert(f.sets[0].gear[1] == 301 and f.sets[4].gear[1] == 201)
    assert(#f.calls == 0 and #f.saves == 1 and f.saves[1] == 0)
    assert(f.sets[0].mask[4] and f.sets[0].mask[19])
    steady()
end

function tests.manual_inactive_only()
    f.login()
    manual(5, 305)
    TwidsGearReview:click("New item", 2)
    TwidsGearReview:click("Save Tank only")
    f.advance()
    assert(f.sets[0].gear[5] == 105 and f.sets[4].gear[5] == 305)
    assert(f.gear[5] == 305 and f.gear[1] == 101)
    assert(#f.calls == 3 and f.calls[1] == "Tank")
    assert(f.sets[4].mask[4] and f.sets[4].mask[19])
    steady()
end

function tests.skip_click_and_escape()
    f.login()
    manual(1, 301)
    TwidsGearReview:click("Skip")
    f.advance()
    manual(5, 305)
    TwidsGearReview:Hide()
    f.advance()
    assert(#f.saves == 0 and #f.calls == 0 and f.gear[1] == 301 and f.gear[5] == 305)
    steady()
end

function tests.skipped_change_never_sneaks_into_later_save()
    f.login()
    manual(1, 301)
    Gear.choose()
    f.advance()
    manual(5, 305)
    Gear.choose(0)
    f.advance()
    assert(f.sets[0].gear[1] == 101 and f.sets[4].gear[1] == 201 and f.gear[1] == 301)
    assert(f.sets[0].gear[5] == 305 and f.sets[4].gear[5] == 305)
    steady()
end

function tests.rapid_independent_changes_get_separate_choices()
    f.login()
    f.wear(1, 301)
    f.wear(5, 305)
    f.advance()
    assert(Gear.review.count == 2)
    Gear.choose(1)
    f.advance()
    assert(Gear.review.count == 1 and Gear.review.change.slots[1] == 5)
    Gear.choose(2)
    f.advance()
    assert(f.sets[0].gear[1] == 301 and f.sets[0].gear[5] == 105)
    assert(f.sets[4].gear[1] == 201 and f.sets[4].gear[5] == 305)
    assert(f.gear[1] == 301 and f.gear[5] == 305)
    steady()
end

function tests.combat_delays_automatic_swap()
    f.login()
    f.fight(true)
    f.talent(2)
    f.advance()
    assert(#f.calls == 0 and not Gear.review)
    f.fight(false)
    f.advance()
    assert(#f.calls == 1 and f.gear[1] == 201)
    steady()
end

local function rangedChange()
    f.group = 2
    f.gear = f.copy(f.sets[4].gear)
    f.gear[18] = 118
    f.sets[0].mask[18], f.sets[4].mask[18] = true, true
    f.login()
    return manual(18, 318)
end

function tests.temporary_ranged_skip_and_escape_never_edit_either_set()
    local data = rangedChange()
    assert(#TwidsGearReview:buttons("Keep ignored") == 2 and not next(data.actions))
    assert(TwidsGearReview:buttons("Save changes")[1].blocked)
    TwidsGearReview:click("Save changes")
    assert(Gear.review and #f.calls == 0)
    TwidsGearReview:click("Previous item", 1)
    assert(data.options[2].suggested and data.actions[1].desired[18].id == 118)
    TwidsGearReview:click("Skip")
    f.advance()
    assert(f.gear[18] == 318)
    data = manual(18, 418)
    assert(not next(data.actions))
    TwidsGearReview:click("New for both")
    TwidsGearReview:Hide()
    f.advance()
    assert(f.gear[18] == 418 and f.sets[0].mask[18] and f.sets[4].mask[18])
    assert(#f.saves == 0 and #f.calls == 0 and #f.bagMoves == 0)
    steady()
end

function tests.ranged_previous_for_fury_new_for_tank_and_talent_switches()
    local data = rangedChange()
    TwidsGearReview:click("Previous item", 1)
    assert(data.options[1].pick == "previous" and data.options[2].pick == "new")
    assert(data.actions[1].bagSlot == 18 and data.actions[1].desired[18].id == 118)
    assert(data.actions[2].desired[18].id == 318 and not data.actions[2].swap)
    local save = TwidsGearReview:buttons("Save both sets")[1]
    save.scripts.OnEnter(save)
    local hint = table.concat(GameTooltip.lines)
    assert(hint:find("Fury") and hint:find("Tank") and hint:find("Item 118") and hint:find("Item 318"))
    assert(hint:find("Include") and #f.saves == 0 and #f.calls == 0)
    TwidsGearReview:click("Save both sets")
    f.advance()
    assert(f.sets[0].gear[18] == 118 and not f.sets[0].mask[18])
    assert(f.sets[4].gear[18] == 318 and not f.sets[4].mask[18])
    assert(f.gear[18] == 318 and f.gear[1] == 201 and #f.saves == 2)
    assert(#f.bagMoves == 1 and f.bagMoves[1].slot == 18 and #f.deleted == 1)
    f.talent(1)
    f.advance()
    assert(f.gear[18] == 118 and f.gear[1] == 101)
    f.talent(2)
    f.advance()
    assert(f.gear[18] == 318 and f.gear[1] == 201 and #f.saves == 2)
    steady()
end

function tests.ranged_suggestion_can_be_reversed_changed_or_undone()
    local data = rangedChange()
    TwidsGearReview:click("Previous item", 1)
    TwidsGearReview:click("Keep ignored", 1)
    assert(not next(data.actions))
    TwidsGearReview:click("Previous item", 1)
    TwidsGearReview:click("Previous item", 2)
    assert(data.options[1].suggested and data.actions[1].desired[18].id == 318)
    assert(data.actions[2].desired[18].id == 118)
    TwidsGearReview:click("Keep ignored", 1)
    assert(not data.actions[1] and data.actions[2].desired[18].id == 118)
    TwidsGearReview:click("Save Tank only")
    f.advance()
    assert(f.sets[0].mask[18] and f.sets[4].gear[18] == 118 and f.gear[18] == 318)
    assert(#f.saves == 1 and f.saves[1] == 4)
    steady()
end

function tests.ranged_shared_and_explicit_keep_override()
    local data = rangedChange()
    TwidsGearReview:click("Keep ignored", 2)
    TwidsGearReview:click("Previous item", 1)
    assert(not data.actions[2] and data.actions[1].desired[18].id == 118)
    TwidsGearReview:click("New for both")
    assert(data.actions[1].desired[18].id == 318 and data.actions[2].desired[18].id == 318)
    assert(#f.saves == 0 and #f.calls == 0)
    TwidsGearReview:click("Save both sets")
    f.advance()
    assert(f.sets[0].gear[18] == 318 and f.sets[4].gear[18] == 318 and #f.bagMoves == 0)
    steady()
end

function tests.shield_to_tank_only_preserves_fury_while_fury_is_active()
    f.login()
    local data = manual(17, 317)
    TwidsGearReview:click("New item", 2)
    assert(not data.actions[1] and data.actions[2].desired[17].id == 317)
    local only = TwidsGearReview:buttons("Save Tank only")[1]
    only.scripts.OnEnter(only)
    local text = table.concat(GameTooltip.lines)
    assert(text:find("Keep Fury unchanged") and text:find("Item 117") and text:find("Item 317"))
    TwidsGearReview:click("Save Tank only")
    f.advance()
    assert(f.sets[0].gear[17] == 117 and f.sets[4].gear[17] == 317 and #f.saves == 1)
    assert(f.gear[17] == 317 and f.gear[16] == 116 and f.sets[4].gear[16] == 216)
    f.talent(2)
    f.advance()
    assert(f.gear[17] == 317 and f.gear[16] == 216)
    f.talent(1)
    f.advance()
    assert(f.gear[17] == 117 and f.gear[16] == 116)
    steady()
end

function tests.shield_after_two_hander_never_clears_tank_main_hand()
    f.gear[16], f.gear[17] = 316, nil
    f.sets[0].gear[16], f.sets[0].gear[17] = 316, nil
    f.sets[4].mask[17], f.sets[4].gear[17] = true, nil
    f.twoHand[316] = true
    f.login()
    f.wear(16, nil)
    local data = manual(17, 317)
    assert(data.from == 17 and data.change.keepMain)
    assert(TwidsGearReview:buttons("Previous item")[1].blocked)
    TwidsGearReview:click("New item", 2)
    assert(data.actions[2].desired[16].id == 216 and #data.actions[2].edits == 1)
    TwidsGearReview:click("Save Tank only")
    f.advance()
    assert(f.sets[0].gear[16] == 316 and not f.sets[0].gear[17])
    assert(f.sets[4].gear[16] == 216 and f.sets[4].gear[17] == 317)
    assert(not f.gear[16] and f.gear[17] == 317 and #f.saves == 1)
    steady()
end

function tests.fury_new_then_tank_previous_or_new_when_ignored()
    f.sets[4].mask[5], f.sets[4].gear[5] = true, nil
    f.login()
    local data = manual(5, 305)
    TwidsGearReview:click("New item", 1)
    assert(data.actions[1].desired[5].id == 305 and not data.actions[2])
    TwidsGearReview:click("Previous item", 2)
    assert(data.actions[1].desired[5].id == 305 and data.actions[2].desired[5].id == 105)
    TwidsGearReview:click("New item", 2)
    assert(data.actions[2].desired[5].id == 305 and not data.actions[2].bagSlot)
    TwidsGearReview:click("Previous item", 2)
    TwidsGearReview:click("Save both sets")
    f.advance()
    assert(f.sets[0].gear[5] == 305 and f.sets[4].gear[5] == 105 and f.gear[5] == 305)
    assert(f.saves[1] == 4 and f.saves[2] == 0)
    steady()
end

function tests.previous_ring_uses_guid_and_independent_destination()
    f.ids[111], f.ids[311], f.ids[211] = 777, 777, 777
    f.sets[4].mask[12], f.sets[4].gear[12] = true, nil
    f.login()
    local data = manual(11, 311)
    TwidsGearReview:click("Ring 2", 2)
    TwidsGearReview:click("Previous item", 2)
    local button = TwidsGearReview:buttons("Ring 2")[2]
    button.scripts.OnEnter(button)
    assert(TwidsGearAfterTooltip.link:find("Item 111") and TwidsGearAfterTooltip.gearLabel.caption:find("Previous item"))
    assert(data.actions[2].desired[12].guid == "Item-111" and data.actions[1].desired[11].guid == "Item-311")
    TwidsGearReview:click("Save both sets")
    f.advance()
    assert(f.sets[0].gear[11] == 311 and f.sets[0].gear[12] == 112)
    assert(f.sets[4].gear[11] == 211 and f.sets[4].gear[12] == 111)
    assert(f.gear[11] == 311 and f.gear[12] == 112 and f.bagMoves[1].slot == 12)
    steady()
end

function tests.previous_item_unavailable_unlocked_or_moved_before_saving()
    local data = rangedChange()
    f.missing[118] = true
    f.fire("BAG_UPDATE_DELAYED")
    assert(TwidsGearReview:buttons("Previous item")[1].blocked)
    f.missing[118], f.bags[118] = nil, 5
    f.fire("BAG_UPDATE_DELAYED")
    assert(TwidsGearReview:buttons("Previous item")[1].blocked)
    f.bags[118] = 0
    f.fire("BAG_UPDATE_DELAYED")
    TwidsGearReview:click("Previous item", 1)
    f.locked[118] = true
    TwidsGearReview:click("Save both sets")
    assert(data.problem and Gear.review and #f.calls == 0 and #f.saves == 0)
    f.locked[118], f.reportWrong = nil, 418
    f.ids[418] = 118
    f.fire("BAG_UPDATE_DELAYED")
    assert(TwidsGearReview:buttons("Save both sets")[1].blocked)
    f.reportWrong = nil
    f.fire("BAG_UPDATE_DELAYED")
    TwidsGearReview:click("Save both sets")
    f.bags[118] = 3
    f.advance()
    assert(f.bagMoves[1].bag == 3 and f.sets[0].gear[18] == 118)
    assert(f.sets[4].gear[18] == 318 and f.gear[18] == 318)
    steady()
end

function tests.previous_item_sold_during_swap_never_saves_either_set()
    rangedChange()
    TwidsGearReview:click("Previous item", 1)
    TwidsGearReview:click("Save both sets")
    f.missing[118] = true
    f.advance()
    assert(#f.calls == 2 and #f.saves == 0 and #f.bagMoves == 0)
    assert(f.sets[0].mask[18] and f.sets[4].mask[18] and f.gear[18] == 318 and f.gear[1] == 201)
    steady()
end

function tests.previous_item_mismatch_never_commits_the_wrong_copy()
    rangedChange()
    f.ids[418] = 118
    f.pickWrong = 418
    TwidsGearReview:click("Previous item", 1)
    TwidsGearReview:click("Save both sets")
    f.advance(10)
    assert(#f.saves == 0 and #f.bagMoves == 1 and f.gear[18] == 318 and f.gear[1] == 201)
    assert(f.sets[0].mask[18] and f.sets[4].mask[18])
    steady()
end

function tests.previous_item_combat_during_bag_swap_restores_without_saving()
    rangedChange()
    TwidsGearReview:click("Previous item", 1)
    TwidsGearReview:click("Save both sets")
    f.advance(.22)
    assert(#f.bagMoves == 1 and Gear.db.recovery)
    f.fight(true)
    f.advance()
    assert(#f.saves == 0)
    f.fight(false)
    f.advance()
    assert(f.gear[18] == 318 and f.gear[1] == 201 and #f.saves == 0)
    steady()
end

function tests.previous_item_invalid_cursor_operation_leaves_no_changes()
    rangedChange()
    TwidsGearReview:click("Previous item", 1)
    f.invalidSlot = true
    TwidsGearReview:click("Save both sets")
    f.advance()
    assert(not CursorHasItem() and #f.saves == 0 and f.gear[18] == 318 and f.gear[1] == 201)
    steady()
end

function tests.previous_item_repair_mode_never_picks_up_bag_contents()
    rangedChange()
    TwidsGearReview:click("Previous item", 1)
    f.repair = true
    TwidsGearReview:click("Save both sets")
    f.advance()
    assert(#f.bagMoves == 0 and #f.saves == 0 and f.gear[18] == 318)
    steady()
end

function tests.previous_item_does_not_apply_to_a_changed_set()
    rangedChange()
    TwidsGearReview:click("Previous item", 1)
    f.sets[4].gear[1] = 401
    TwidsGearReview:click("Save both sets")
    assert(#f.calls == 0 and #f.saves == 0 and #f.bagMoves == 0)
    f.advance()
    assert(Gear.review)
    TwidsGearReview:click("Skip")
    f.advance()
    steady()
end

function tests.previous_item_has_no_other_set_to_update()
    f.login()
    Gear.db.names[1] = nil
    f.sets[4].gear[5], f.sets[4].mask[5] = nil, true
    local data = manual(5, 305)
    TwidsGearReview:click("Previous item", 2)
    assert(not data.actions[1] and data.actions[2].desired[5].id == 105)
    TwidsGearReview:click("Save Tank only")
    f.advance()
    assert(f.sets[4].gear[5] == 105 and f.gear[5] == 305 and #f.saves == 1)
    steady()
end

-- Blizzard toggles a CheckButton before dispatching its OnClick script.
local function toggle(box)
    assert(box:IsShown(), "Cannot click a hidden slot")
    box:SetChecked(not box:GetChecked())
    box.scripts.OnClick(box)
end

local function silenceCurrent(index)
    local box = TwidsGearReview.exceptions[index or 1]
    toggle(box)
    assert(box:GetChecked() and Gear.review.silence[box.item.id])
    assert(not Gear.db.ignoredItems[box.item.id])
    TwidsGearReview:click("Skip & remember")
    f.advance()
    return box
end

function tests.ignored_fishing_poles_skip_both_hands_and_remember_unsaved_return()
    f.gear[16], f.gear[17] = 716, 717
    f.fishing[6256], f.fishing[6367] = true, true
    f.login()
    assert(Gear.db.skipFishingPoles)
    f.wear(16, 6256)
    f.wear(17, nil)
    f.advance()
    steady()
    f.wear(16, 6367)
    f.advance()
    steady()
    f.wear(16, nil)
    f.advance()
    steady()
    f.wear(16, 716)
    f.advance()
    steady()
    f.wear(17, 717)
    f.advance()
    assert(#f.calls == 0 and #f.saves == 0 and not next(Gear.db.ignoredItems))
    steady()
    f.twoHand[316] = true
    f.wear(16, 316)
    f.wear(17, nil)
    f.advance()
    assert(Gear.review and Gear.review.from == 16 and #Gear.review.items == 1)
    assert(TwidsGearReview.exceptions[1].item.id == 316 and not TwidsGearReview.exceptions[2]:IsShown())
end

function tests.ignored_fishing_does_not_hide_unrelated_changes_or_other_weapon()
    f.fishing[6256] = true
    f.login()
    f.wear(16, 6256)
    f.wear(17, nil)
    local review = manual(5, 305)
    assert(review.count == 1 and review.from == 5)
    TwidsGearReview:click("Skip")
    f.advance()
    steady()
    local nextReview = manual(16, 416)
    assert(nextReview.from == 16 and nextReview.items[1].id == 416)
    Gear.choose()
    f.advance()
    steady()
end

function tests.ignored_matching_item_id_but_no_other_copies_or_slots_are_changed()
    f.ids[411], f.ids[511] = 311, 311
    f.login()
    manual(11, 311)
    TwidsGearReview:click("New for both")
    local box = TwidsGearReview.exceptions[1]
    box.scripts.OnEnter(box)
    local hint = table.concat(GameTooltip.lines)
    assert(hint:find("Item 311") and hint:find("/tg ignored") and hint:find("#311"))
    silenceCurrent()
    assert(Gear.db.ignoredItems[311].link:find("Item 311"))
    assert(f.gear[11] == 311 and f.sets[0].gear[11] == 111 and f.sets[4].gear[11] == 211)
    f.wear(11, 411)
    f.wear(12, 511)
    f.advance()
    steady()
    f.wear(12, 112)
    f.wear(11, 111)
    f.advance()
    assert(#f.calls == 0 and #f.saves == 0 and #Gear.ignoredList() == 1)
    steady()
    assert(manual(11, 611).from == 11)
end

function tests.ignored_staging_escape_and_unchecking_are_reversible()
    f.login()
    manual(5, 305)
    local box = TwidsGearReview.exceptions[1]
    TwidsGearReview:click("New item", 2)
    toggle(box)
    assert(#TwidsGearReview:buttons("Save Tank only") == 0)
    Gear.savePicks()
    assert(Gear.review and #f.saves == 0 and not next(Gear.db.ignoredItems))
    TwidsGearReview:Hide()
    f.advance()
    steady()
    manual(5, 405)
    assert(not box:GetChecked() and box.item.id == 405)
    TwidsGearReview:click("New item", 1)
    toggle(box)
    toggle(box)
    TwidsGearReview:click("Save Fury only")
    f.advance()
    assert(not next(Gear.db.ignoredItems) and f.sets[0].gear[5] == 405)
    steady()
end

function tests.ignored_two_new_items_are_independent()
    f.login()
    f.wear(16, 316)
    f.wear(17, 317)
    f.advance()
    assert(#Gear.review.items == 2 and TwidsGearReview.exceptions[2].item.id == 317)
    silenceCurrent(2)
    assert(Gear.db.ignoredItems[317] and not Gear.db.ignoredItems[316] and #f.saves == 0)
    f.wear(16, 116)
    f.wear(17, 117)
    f.advance()
    steady()
    f.wear(16, 316)
    f.wear(17, 317)
    f.advance()
    assert(Gear.review and Gear.review.from == 16 and #Gear.review.items == 1)
end

function tests.ignored_item_skip_leaves_next_question_in_queue()
    f.login()
    f.wear(1, 301)
    f.wear(5, 305)
    f.advance()
    assert(Gear.review.count == 2)
    silenceCurrent()
    assert(Gear.review.count == 1 and Gear.review.from == 5)
    assert(not TwidsGearReview.exceptions[1]:GetChecked() and Gear.db.ignoredItems[301])
    Gear.choose()
    f.advance()
    steady()
end

function tests.ignored_item_list_remove_one_back_and_clear_all()
    f.login()
    manual(5, 305)
    silenceCurrent()
    manual(1, 301)
    silenceCurrent()
    SlashCmdList.TWIDSGEAR("")
    TwidsGearSettings:click("Ignored items")
    local panel = TwidsGearIgnored
    assert(panel:IsShown() and panel.fishing:GetChecked() and not TwidsGearSettings:IsShown())
    assert(panel.rows[1].item.id == 301 and panel.rows[2].item.id == 305)
    panel:click("Remove", 1)
    assert(not Gear.db.ignoredItems[301] and Gear.db.ignoredItems[305])
    panel:click("Back")
    assert(TwidsGearSettings:IsShown() and not panel:IsShown())
    TwidsGearSettings:Hide()
    f.wear(1, 101)
    f.advance()
    manual(1, 301)
    Gear.choose()
    f.advance()
    SlashCmdList.TWIDSGEAR("ignored")
    panel:click("Clear all")
    assert(Gear.db.ignoredItems[305] and Gear.db.skipFishingPoles)
    panel:click("Cancel")
    assert(Gear.db.ignoredItems[305] and not panel.confirming)
    panel:click("Clear all")
    panel:click("Confirm clear")
    assert(not next(Gear.db.ignoredItems) and not Gear.db.skipFishingPoles)
    assert(panel.empty:IsShown() and panel.clear.blocked)
    panel:click("Done")
    f.advance()
    assert(#f.saves == 0 and #f.calls == 0)
    steady()
end

function tests.ignored_list_pages_and_uncached_items()
    f.login()
    for i = 1, 13 do Gear.db.ignoredItems[300 + i] = {} end
    SlashCmdList.TWIDSGEAR("ignored")
    local panel = TwidsGearIgnored
    assert(panel.page == 1 and panel.prev.blocked and panel.next:IsShown())
    assert(panel.rows[1].title.caption == "Item 301")
    panel:click("Next")
    panel:click("Next")
    assert(panel.page == 3 and panel.next.blocked and panel.rows[1].item.id == 313)
    panel:click("Remove")
    assert(panel.page == 2 and panel.rows[6].item.id == 312)
    panel:click("Previous")
    assert(panel.rows[1].item.id == 301)
    panel:click("Clear all")
    panel:Hide()
    assert(#Gear.ignoredList() == 12 and Gear.db.skipFishingPoles)
    steady()
end

function tests.ignored_fishing_toggle_and_character_settings_survive_login()
    f.fishing[6256] = true
    TwidsGearDB = { configured = true, names = { "Fury", "Tank" }, welcomed = true,
        skipFishingPoles = false, ignoredItems = { [305] = {} } }
    f.login(true)
    assert(not Gear.db.skipFishingPoles and Gear.db.ignoredItems[305])
    f.wear(5, 305)
    f.advance()
    steady()
    f.wear(16, 6256)
    f.wear(17, nil)
    f.advance()
    assert(Gear.review.items[1].id == 6256 and #Gear.review.items == 1)
    TwidsGearReview:click("Skip")
    f.advance()
    SlashCmdList.TWIDSGEAR("ignored")
    toggle(TwidsGearIgnored.fishing)
    TwidsGearIgnored:click("Done")
    f.wear(16, 116)
    f.wear(17, 117)
    f.advance()
    f.wear(16, 6256)
    f.wear(17, nil)
    f.advance()
    assert(Gear.db.skipFishingPoles and Gear.db.ignoredItems[305])
    steady()
end

function tests.return_active_item_needs_no_question_even_if_other_set_differs()
    f.login()
    manual(5, 305)
    TwidsGearReview:click("Skip")
    f.advance()
    f.wear(5, 105)
    f.advance()
    assert(f.sets[4].gear[5] == 205 and not Gear.review)
    f.wear(5, 205)
    f.advance()
    assert(Gear.review and Gear.review.from == 5 and Gear.review.options[2].new.reason == "Up to date")
    Gear.choose()
    f.advance()
    assert(#f.calls == 0 and #f.saves == 0)
    steady()
end

function tests.return_active_exact_item_slot_and_instance_only()
    f.ids[311] = 111
    f.gear[11], f.gear[12] = 411, 412
    f.login()
    local wrong = manual(12, 111)
    assert(wrong.plans[1].reason == "Slot conflict")
    Gear.choose()
    f.wear(12, 112)
    f.advance()
    steady()
    assert(manual(11, 311).change.after[11].guid == "Item-311")
    Gear.choose()
    f.wear(11, 111)
    f.advance()
    assert(#f.saves == 0)
    steady()
end

function tests.return_active_set_follows_spec_even_with_automatic_equip_off()
    f.login()
    Gear.db.automatic = false
    f.talent(2)
    f.advance()
    f.wear(16, 216)
    f.wear(17, 217)
    f.advance()
    assert(#f.calls == 0 and #f.saves == 0)
    steady()
    assert(manual(17, 117).from == 17)
    TwidsGearReview:click("Skip")
    f.advance()
    f.wear(17, 217)
    f.wear(5, 305)
    f.advance()
    assert(Gear.review and Gear.review.count == 1 and Gear.review.from == 5)
end

function tests.return_matching_active_two_hander_and_cleared_off_hand_are_quiet()
    f.twoHand[316] = true
    f.sets[0].gear[16], f.sets[0].gear[17] = 316, nil
    f.login()
    f.wear(16, 316)
    f.wear(17, nil)
    f.advance()
    steady()
    assert(f.gear[16] == 316 and #f.saves == 0)
end

function tests.return_active_ignored_slot_and_unlinked_group_still_offer_new_items()
    f.sets[0].mask[5], f.sets[4].gear[5] = true, 105
    f.gear[5] = 305
    f.login()
    assert(manual(5, 105).plans[1].reason == "Ignored")
    Gear.choose()
    f.advance()
    Gear.db.names[1] = nil
    assert(manual(5, 405).plans[1].reason == "Not linked")
    Gear.choose()
    f.advance()
    assert(manual(5, 105).plans[2].reason == "Up to date")
end

function tests.return_after_combat_does_not_repeat_saved_weapon_question()
    f.gear[16] = 416
    f.login()
    f.fight(true)
    f.wear(16, 116)
    f.advance()
    f.fight(false)
    f.advance()
    assert(f.gear[16] == 116 and #f.calls == 0)
    steady()
end

function tests.ignored_items_do_not_change_spec_switch_or_include_flags()
    f.login()
    Gear.db.ignoredItems[201] = {}
    Gear.db.ignoredItems[217] = {}
    f.talent(2)
    f.advance()
    assert(f.gear[1] == 201 and f.gear[17] == 217 and #f.calls == 1)
    assert(not f.sets[4].mask[1] and not f.sets[4].mask[17])
    f.talent(1)
    f.advance()
    assert(f.gear[1] == 101 and f.gear[17] == 117 and #f.saves == 0)
    steady()
end

local function reviewChecks()
    local checks = {}
    local function collect(parent)
        for _, child in ipairs(parent.children) do
            if child:IsShown() then
                if child.kind == "CheckButton" and child ~= TwidsGearReview.exceptions[1]
                    and child ~= TwidsGearReview.exceptions[2] then checks[#checks + 1] = child end
                collect(child)
            end
        end
    end
    collect(TwidsGearReview)
    return checks
end

function tests.review_cards_keep_ring_destinations_and_results_separate()
    f.login()
    manual(11, 311)
    local panel = TwidsGearReview
    panel:click("Ring 2", 2)
    panel:click("New for both")
    local checks = reviewChecks()
    local fury, tank = checks[1].parent, checks[2].parent
    assert(fury.parent.name.caption == "Fury" and tank.parent.name.caption == "Tank")
    assert(checks[1].title.caption == "Include Ring 1" and checks[2].title.caption == "Include Ring 2")
    assert(fury.after.caption:find("Ring 1") and tank.after.caption:find("Ring 2"))
    assert(fury.new:IsShown() and tank.new:IsShown())
    assert(not fury.parent.lines[2].new:IsShown() and not tank.parent.lines[1].new:IsShown())
    assert(fury.old.text.caption:find("Item 111") and tank.old.text.caption:find("Item 112"))
    assert(fury.new.text.caption:find("Item 311") and tank.new.text.caption:find("Item 311"))
    assert(tank.parent.lines[1].old:IsShown() and tank.parent.lines[1].old.text.caption:find("Item 211"))
    tank.new.scripts.OnEnter(tank.new)
    assert(TwidsGearBeforeTooltip.gearLabel.caption:find("Tank") and TwidsGearBeforeTooltip.link:find("Item 112"))
    assert(TwidsGearAfterTooltip.gearLabel.caption:find("Ring 2") and TwidsGearAfterTooltip.link:find("Item 311"))
    panel:click("Skip")
    f.advance()
    steady()
end

function tests.review_cards_show_only_the_chosen_shield_and_restore_controls()
    f.login()
    manual(17, 317)
    local panel = TwidsGearReview
    panel:click("New item", 2)
    local checks = reviewChecks()
    local fury, tank = checks[1].parent, checks[2].parent
    assert(fury.old.text.caption:find("Item 117") and fury.new.text.caption == "Unchanged")
    assert(tank.old.text.caption:find("Item 217") and tank.new.text.caption:find("Item 317"))
    assert(tank.after.caption == "After saving" and checks[2].title.caption == "Include")
    toggle(panel.exceptions[1])
    assert(checks[1].disabled and checks[2].disabled and #panel:buttons("Save Tank only") == 0)
    assert(panel:buttons("New item")[2].blocked and #panel:buttons("Skip & remember") == 1)
    toggle(panel.exceptions[1])
    assert(not checks[1].disabled and not checks[2].disabled and not panel:buttons("Save Tank only")[1].blocked)
    panel:click("Save Tank only")
    f.advance()
    assert(f.sets[0].gear[17] == 117 and f.sets[4].gear[17] == 317 and not next(Gear.db.ignoredItems))
    steady()
end

function tests.review_card_sizes_reset_between_weapon_ring_and_single_changes()
    UIParent:SetSize(710, 510)
    f.login()
    local panel = TwidsGearReview
    f.wear(16, 316)
    f.wear(17, 317)
    f.advance()
    local tall = panel:GetHeight()
    assert(tall * panel.scale <= 486 and panel:GetWidth() * panel.scale <= 686)
    assert(#reviewChecks() == 4 and panel.exceptions[2]:IsShown())
    panel:click("Skip")
    f.advance()
    manual(13, 313)
    local medium = panel:GetHeight()
    assert(medium < tall and #reviewChecks() == 2 and not panel.exceptions[2]:IsShown())
    panel:click("Trinket 2", 1)
    assert(reviewChecks()[1].title.caption == "Include Trinket 2")
    panel:click("Skip")
    f.advance()
    manual(5, 305)
    local first = reviewChecks()[1].parent
    assert(panel:GetHeight() < medium and first.new:IsShown() and not first.parent.lines[2]:IsShown())
    assert(first.fixed.caption == "Saved now" and first.after.caption == "After saving")
    panel:Hide()
    f.advance()
    steady()
end

function tests.include_different_choices_in_one_question()
    f.sets[4].mask[5], f.sets[4].gear[5] = true, nil
    f.login()
    local review = manual(5, 305)
    local checks = reviewChecks()
    assert(#checks == 2 and checks[1]:GetChecked() and not checks[2]:GetChecked())
    checks[2].scripts.OnEnter(checks[2])
    local hint = table.concat(GameTooltip.lines)
    assert(hint:find("Chest in Tank") and hint:find("Ignored slot") and hint:find("Item 305"))
    toggle(checks[1])
    toggle(checks[2])
    assert(review.plans[1].desired[5].ignored and review.plans[2].desired[5].id == 305)
    assert(not f.sets[0].mask[5] and f.sets[4].mask[5] and #f.saves == 0)
    local both = TwidsGearReview:buttons("Save both sets")[1]
    both.scripts.OnEnter(both)
    hint = table.concat(GameTooltip.lines)
    assert(hint:find("Ignore slot") and hint:find("Item 305") and hint:find("Item 105"))
    TwidsGearReview:click("Save both sets")
    f.advance()
    assert(f.sets[0].mask[5] and not f.sets[0].gear[5] and f.sets[0].gear[1] == 101)
    assert(not f.sets[4].mask[5] and f.sets[4].gear[5] == 305 and f.sets[4].gear[1] == 201)
    assert(f.gear[5] == 305 and f.gear[1] == 101)
    f.talent(2)
    f.advance()
    assert(f.gear[5] == 305 and f.gear[1] == 201)
    manual(5, 405)
    Gear.choose()
    f.talent(1)
    f.advance()
    assert(f.gear[5] == 405 and f.gear[1] == 101)
    assert(#f.saves == 2)
    steady()
end

function tests.include_skip_and_single_set_confirmation()
    f.login()
    manual(19, 319)
    local checks = reviewChecks()
    assert(#checks == 2 and not checks[1]:GetChecked() and not checks[2]:GetChecked())
    toggle(checks[1])
    toggle(checks[2])
    TwidsGearReview:click("Skip")
    f.advance()
    assert(#f.saves == 0 and f.sets[0].mask[19] and f.sets[4].mask[19])
    manual(19, 419)
    checks = reviewChecks()
    assert(not checks[1]:GetChecked() and not checks[2]:GetChecked())
    toggle(checks[1])
    toggle(checks[2])
    TwidsGearReview:click("Keep ignored", 2)
    TwidsGearReview:click("Save Fury only")
    f.advance()
    assert(f.sets[0].gear[19] == 419 and not f.sets[0].mask[19])
    assert(f.sets[4].mask[19] and #f.saves == 1 and #f.calls == 0)
    steady()
end

function tests.include_redirected_ring_remembers_only_the_selected_destination()
    f.sets[4].mask[12], f.sets[4].gear[12] = true, nil
    f.login()
    local review = manual(11, 311)
    TwidsGearReview:click("Ring 2", 2)
    assert(not reviewChecks()[2]:GetChecked() and review.plans[2].reason == "Ignored")
    toggle(reviewChecks()[2])
    assert(review.plans[2].desired[12].id == 311)
    TwidsGearReview:click("Ring 1", 2)
    assert(review.plans[2].desired[12].ignored)
    toggle(reviewChecks()[2])
    assert(review.plans[2].desired[11].ignored)
    TwidsGearReview:click("Ring 2", 2)
    assert(reviewChecks()[2]:GetChecked() and review.plans[2].desired[11].id == 211)
    TwidsGearReview:click("Save Tank only")
    f.advance()
    assert(f.sets[4].gear[12] == 311 and not f.sets[4].mask[12] and f.sets[4].gear[11] == 211)
    assert(f.gear[11] == 311 and f.gear[12] == 112 and f.sets[0].gear[11] == 111)
    steady()
end

function tests.include_excluding_alternate_ring_does_not_move_it()
    MAX_EQUIPMENT_SETS_PER_PLAYER = 3
    f.invalidSlot = true
    f.login()
    local data = manual(11, 311)
    TwidsGearReview:click("Ring 2", 2)
    toggle(reviewChecks()[2])
    assert(not data.plans[2].needsPatch and data.plans[2].temporary == 1)
    TwidsGearReview:click("Save Tank only")
    f.advance()
    assert(f.sets[4].mask[12] and f.sets[4].gear[11] == 211)
    assert(#f.deleted == 1 and #f.calls == 2 and f.gear[11] == 311 and f.gear[12] == 112)
    steady()
end

function tests.include_separate_slots_of_a_paired_change()
    f.login()
    f.wear(16, 316)
    f.wear(17, 317)
    f.advance(.5)
    local checks = reviewChecks()
    assert(#checks == 4)
    toggle(checks[2])
    toggle(checks[3])
    TwidsGearReview:click("Update both sets")
    f.advance()
    assert(f.sets[0].gear[16] == 316 and f.sets[0].mask[17])
    assert(f.sets[4].gear[17] == 317 and f.sets[4].mask[16])
    assert(f.gear[16] == 316 and f.gear[17] == 317)
    steady()
end

local function editor()
    SlashCmdList.TWIDSGEAR("include")
    assert(Gear.editor and TwidsGearIncludes:IsShown())
    return TwidsGearIncludes
end

function tests.include_editor_links_and_both_column_changes()
    f.login()
    SlashCmdList.TWIDSGEAR("")
    TwidsGearSettings:click("Include slots")
    local panel = TwidsGearIncludes
    assert(panel:IsShown() and not TwidsGearSettings:IsShown() and panel.save.blocked)
    assert(#panel.rows == 19 and panel.headings[1].caption:find("Fury") and panel.headings[2].caption:find("Tank"))
    for slot, row in ipairs(panel.rows) do
        assert(row[1].check:GetChecked() == not f.sets[0].mask[slot])
        assert(row[2].check:GetChecked() == not f.sets[4].mask[slot])
    end
    toggle(panel.rows[5][1].check)
    toggle(panel.rows[4][1].check)
    toggle(panel.rows[19][2].check)
    toggle(panel.rows[1][2].check)
    assert(panel.rows[5][1].badge.caption == "Ignore" and panel.rows[5][2].badge.caption == "")
    assert(panel.rows[19][2].badge.caption == "Include" and panel.rows[19][2].result.id == 119)
    assert(not panel.save.blocked and #f.calls == 0 and #f.saves == 0)
    panel.save.scripts.OnEnter(panel.save)
    local hint = table.concat(GameTooltip.lines)
    assert(hint:find("Item 104") and hint:find("Item 119") and hint:find("Ignore slot"))
    panel:click("Save changes")
    f.advance()
    assert(not Gear.editor and not panel:IsShown())
    assert(f.sets[0].mask[5] and f.sets[0].mask[19] and f.sets[0].gear[4] == 104)
    assert(f.sets[4].mask[1] and f.sets[4].mask[4] and f.sets[4].gear[19] == 119)
    assert(f.sets[4].gear[5] == 205 and f.sets[4].gear[11] == 211)
    assert(f.gear[5] == 105 and f.gear[1] == 101 and f.gear[11] == 111)
    panel = editor()
    assert(not panel.rows[5][1].check:GetChecked() and panel.rows[4][1].check:GetChecked())
    assert(not panel.rows[1][2].check:GetChecked() and panel.rows[19][2].check:GetChecked())
    assert(panel.save.blocked)
    panel:click("Cancel")
    steady()
end

function tests.include_editor_compares_exact_saved_and_worn_items()
    f.login()
    local panel = editor()
    local ring = panel.rows[11][2].check
    ring.scripts.OnEnter(ring)
    assert(TwidsGearBeforeTooltip.link:find("item:211") and TwidsGearAfterTooltip.link:find("item:111"))
    assert(TwidsGearBeforeTooltip.gearLabel.caption:find("Tank") and TwidsGearAfterTooltip.gearLabel.caption:find("Ring 1"))
    toggle(ring)
    ring.scripts.OnEnter(ring)
    assert(TwidsGearBeforeTooltip.link:find("item:211") and TwidsGearAfterTooltip.caption == "Ignored slot")
    local shirt = panel.rows[4][1].check
    shirt.scripts.OnEnter(shirt)
    assert(TwidsGearBeforeTooltip.caption == "Ignored slot" and TwidsGearAfterTooltip.link:find("item:104"))
    assert(TwidsGearAfterTooltip.gearLabel.caption:find("If included"))
    toggle(shirt)
    shirt.scripts.OnEnter(shirt)
    assert(TwidsGearAfterTooltip.gearLabel.caption:find("Include on save"))
    panel:Hide()
    assert(not TwidsGearBeforeTooltip:IsShown() and not TwidsGearAfterTooltip:IsShown())
    assert(not Gear.editor and #f.saves == 0 and #f.calls == 0)
    steady()
end

function tests.include_editor_cancel_and_undo_preserve_alternate_set()
    f.login()
    local panel = editor()
    local tankRing = panel.rows[11][2]
    toggle(tankRing.check)
    toggle(tankRing.check)
    assert(panel.save.blocked and tankRing.result.id == 211 and tankRing.badge.caption == "")
    toggle(panel.rows[4][2].check)
    toggle(panel.rows[4][2].check)
    assert(panel.save.blocked and panel.rows[4][2].result.ignored)
    toggle(panel.rows[12][2].check)
    panel:click("Cancel")
    f.advance()
    assert(not Gear.editor and #f.saves == 0 and #f.calls == 0)
    assert(f.sets[4].gear[11] == 211 and f.sets[4].gear[12] == 112)
    steady()
end

function tests.include_editor_distinguishes_empty_from_ignored_after_talent_switch()
    f.sets[4].mask[2], f.sets[4].mask[3] = true, true
    f.login()
    local panel = editor()
    toggle(panel.rows[2][2].check)
    assert(panel.rows[2][2].result.id == 0 and panel.rows[3][2].result.ignored)
    panel:click("Save changes")
    f.advance()
    assert(not f.sets[4].mask[2] and not f.sets[4].gear[2] and f.sets[4].mask[3])
    Gear.db.ask = false
    f.wear(2, 302)
    f.wear(3, 303)
    f.advance()
    f.talent(2)
    f.advance()
    assert(f.gear[2] == nil and f.gear[3] == 303)
    steady()
end

function tests.include_editor_each_of_the_38_controls_maps_to_its_own_slot()
    f.login()
    local original = f.copy(f.gear)
    for group, id in ipairs({ 0, 4 }) do
        for slot = 1, 19 do
            local before, other = f.sets[id], f.sets[4 - id]
            local panel = editor()
            toggle(panel.rows[slot][group].check)
            local plan = Gear.editor.plans[group]
            assert(#plan.edits == 1 and plan.edits[1] == slot and not panel.save.blocked)
            panel:click("Save changes")
            f.advance()
            local saved = f.sets[id]
            assert(other == f.sets[4 - id] and saved ~= before)
            for i = 1, 19 do
                assert(original[i] == f.gear[i])
                if i == slot then
                    assert((not saved.mask[i]) ~= (not before.mask[i]))
                    if not saved.mask[i] then assert(saved.gear[i] == original[i]) end
                else
                    assert(saved.mask[i] == before.mask[i] and saved.gear[i] == before.gear[i])
                end
            end
            steady()
        end
    end
    assert(#f.saves == 38)
end

function tests.include_editor_only_secondary_linked()
    f.login()
    Gear.db.names[1] = nil
    local panel = editor()
    assert(not panel.rows[1][1].check:IsShown() and panel.rows[1][2].check:IsShown())
    toggle(panel.rows[1][2].check)
    panel:click("Save changes")
    f.advance()
    assert(#f.saves == 1 and f.saves[1] == 4 and f.sets[4].mask[1] and f.sets[0].gear[1] == 101)
    steady()
end

function tests.include_editor_rejects_stale_items_and_set_changes()
    f.login()
    local panel = editor()
    toggle(panel.rows[4][2].check)
    f.sets[4].mask[5] = true
    panel:click("Save changes")
    assert(#f.saves == 0 and #f.calls == 0 and panel:IsShown() and panel.save.blocked)
    assert(not panel.rows[5][2].check:GetChecked() and not panel.rows[4][2].check:GetChecked())
    toggle(panel.rows[4][2].check)
    f.wear(4, 404)
    f.advance(.5)
    assert(not Gear.review)
    panel:click("Save changes")
    assert(#f.saves == 0 and #f.calls == 0 and panel.save.blocked)
    assert(Gear.editor.worn[4].id == 404)
    panel:click("Cancel")
    f.advance(.5)
    assert(Gear.review.change.slots[1] == 4)
    Gear.choose()
    f.advance()
    steady()
end

function tests.include_editor_never_overwrites_a_missing_set()
    f.missing[201] = true
    f.login()
    local panel = editor()
    assert(not panel.rows[1][2].check:IsShown() and panel.headings[2].caption:find("missing gear"))
    Gear.editInclude(2, 4, true)
    assert(panel.save.blocked)
    toggle(panel.rows[4][1].check)
    panel:click("Save changes")
    f.advance()
    assert(f.sets[0].gear[4] == 104 and f.sets[4].mask[4] and #f.saves == 1)
    steady()
end

function tests.include_editor_restores_native_mask_if_save_throws()
    f.login()
    f.mask[4], f.mask[5], f.mask[19] = true, true, true
    f.throwOnSave = 4
    local panel = editor()
    toggle(panel.rows[4][2].check)
    toggle(panel.rows[19][2].check)
    toggle(panel.rows[11][2].check)
    panel:click("Save changes")
    f.advance()
    assert(f.sets[4].mask[4] and f.sets[4].mask[19] and not f.sets[4].mask[11])
    assert(f.mask[4] and f.mask[5] and f.mask[8] and f.mask[19] and not f.mask[11])
    assert(not Gear.job and not Gear.db.recovery and #f.saves == 0 and api.GetNumEquipmentSets() == 2)
    assert(f.gear[1] == 101 and f.gear[11] == 111)
end

function tests.return_to_saved_ring_is_quiet_and_include_still_editable()
    f.gear[12] = 312
    f.login()
    f.wear(12, 112)
    f.advance()
    assert(not Gear.review and #f.calls == 0 and #f.saves == 0)
    local panel = editor()
    toggle(panel.rows[12][1].check)
    panel:click("Save changes")
    f.advance()
    assert(f.sets[0].mask[12] and f.sets[4].gear[12] == 112)
    assert(f.gear[12] == 112 and #f.calls == 0 and #f.saves == 1)
    steady()
end

function tests.include_only_flags_one_spare_set_and_no_overlay()
    MAX_EQUIPMENT_SETS_PER_PLAYER = 3
    f.login()
    local panel = editor()
    toggle(panel.rows[4][2].check)
    toggle(panel.rows[5][2].check)
    assert(not panel.save.blocked and Gear.editor.plans[2].temporary == 1)
    panel:click("Save changes")
    f.advance()
    assert(#f.calls == 2 and f.calls[1] == "Tank" and #f.deleted == 1)
    assert(f.sets[4].mask[5] and f.sets[4].gear[4] == 104 and f.gear[5] == 105)
    steady()
end

function tests.include_editor_ring_already_in_another_slot()
    f.sets[4].gear[11], f.sets[4].gear[12], f.sets[4].mask[12] = 112, nil, true
    f.login()
    local panel = editor()
    toggle(panel.rows[12][2].check)
    assert(panel.save.blocked and Gear.editor.plans[2].reason == "Slot conflict")
    toggle(panel.rows[11][2].check)
    assert(not panel.save.blocked and Gear.editor.plans[2].patch[12].id == 112)
    panel:click("Save changes")
    f.advance()
    assert(f.sets[4].gear[12] == 112 and f.sets[4].mask[11] and not f.sets[4].gear[11])
    assert(f.gear[11] == 111 and f.gear[12] == 112)
    steady()
end

function tests.include_editor_never_saves_in_combat()
    f.login()
    local panel = editor()
    toggle(panel.rows[4][2].check)
    f.fight(true)
    panel:click("Save changes")
    f.advance()
    assert(#f.calls == 0 and #f.saves == 0 and f.sets[4].mask[4])
    f.fight(false)
    f.advance()
    assert(#f.calls == 0 and #f.saves == 0 and panel:IsShown())
    panel:click("Save changes")
    f.advance()
    assert(f.sets[4].gear[4] == 104)
    steady()
end

function tests.include_never_reports_a_save_without_native_confirmation()
    f.login()
    local panel = editor()
    toggle(panel.rows[5][1].check)
    local read = api.GetIgnoredSlots
    api.GetIgnoredSlots = function(id)
        local mask = read(id)
        if id == 0 then mask[5] = false end
        return mask
    end
    panel:click("Save changes")
    f.advance(8)
    local text = table.concat(f.chat)
    assert(#f.saves == 1 and text:find("Could not verify") and not text:find("Updated Fury"))
    steady()
end

function tests.include_refused_by_native_editor_cannot_wipe_a_set()
    f.login()
    local panel = editor()
    toggle(panel.rows[4][1].check)
    f.mask[4] = true
    local allow = api.UnignoreSlotForSave
    api.UnignoreSlotForSave = function(slot) if slot ~= 4 then allow(slot) end end
    panel:click("Save changes")
    f.advance()
    assert(f.sets[0].mask[4] and not f.sets[0].gear[4] and #f.saves == 0)
    assert(f.mask[4] and f.mask[8] and not f.mask[19] and not Gear.job)
    assert(table.concat(f.chat):find("did not accept"))
end

function tests.ring_destinations_are_per_set()
    f.login()
    manual(11, 311)
    TwidsGearReview:click("Ring 2", 2)
    assert(Gear.review.plans[1].destination == 11 and Gear.review.plans[2].destination == 12)
    assert(#f.saves == 0 and #f.calls == 0 and f.gear[11] == 311)
    TwidsGearReview:click("New for both")
    local both = TwidsGearReview:buttons("Save both sets")[1]
    both.scripts.OnEnter(both)
    local body = table.concat(GameTooltip.lines, "\n")
    assert(body:match("Fury\nRing 1") and body:match("Tank\nRing 2"))
    assert(body:find("Keep Ring 1  .-Item 211") and body:find("Keep Ring 2  .-Item 112"))
    TwidsGearReview:click("Save both sets")
    f.advance()
    assert(f.sets[0].gear[11] == 311 and f.sets[0].gear[12] == 112)
    assert(f.sets[4].gear[11] == 211 and f.sets[4].gear[12] == 311)
    assert(f.gear[11] == 311 and f.gear[12] == 112 and f.gear[5] == 105)
    steady()
    f.talent(2)
    f.advance()
    assert(f.gear[11] == 211 and f.gear[12] == 311)
    f.talent(1)
    f.advance()
    assert(f.gear[11] == 311 and f.gear[12] == 112)
    steady()
end

function tests.ring2_to_ring1_with_both_sets_staged()
    f.login()
    manual(12, 312)
    TwidsGearReview:click("Ring 1", 1)
    TwidsGearReview:click("Ring 1", 2)
    Gear.choose(0)
    f.advance(5)
    assert(f.sets[0].gear[11] == 312 and f.sets[0].gear[12] == 112)
    assert(f.sets[4].gear[11] == 312 and f.sets[4].gear[12] == 112)
    assert(f.gear[11] == 111 and f.gear[12] == 312 and f.gear[5] == 105)
    steady()
end

function tests.ring_comparison_hover_exact_selected_and_unselected()
    f.login()
    manual(11, 311)
    local button = TwidsGearReview:buttons("Ring 2")[2]
    button.scripts.OnEnter(button)
    local old, new = TwidsGearBeforeTooltip, TwidsGearAfterTooltip
    assert(old:IsShown() and new:IsShown() and old.link:find("Item 112") and new.link:find("Item 311"))
    assert(old.gearLabel.caption:find("Tank") and old.gearLabel.caption:find("Ring 2"))
    assert(new.gearLabel.caption:find("If selected") and old.anchor[4] < new.anchor[4])
    button.scripts.OnLeave(button)
    assert(not old:IsShown() and not new:IsShown())
    TwidsGearReview:click("Ring 2", 2)
    TwidsGearReview:click("New item", 2)
    button.scripts.OnEnter(button)
    assert(new.gearLabel.caption:find("New item"))
    assert(old.link:find("Item 112") and new.link:find("Item 311"))
    Gear.choose()
    assert(not old:IsShown() and not new:IsShown())
    steady()
end

function tests.same_id_different_copies_in_each_comparison()
    f.ids[211], f.ids[311] = 111, 111
    f.login()
    manual(11, 311)
    local buttons = TwidsGearReview:buttons("Ring 1")
    buttons[1].scripts.OnEnter(buttons[1])
    assert(TwidsGearBeforeTooltip.link:find("Item 111"))
    buttons[2].scripts.OnEnter(buttons[2])
    assert(TwidsGearBeforeTooltip.link:find("Item 211"))
    assert(TwidsGearAfterTooltip.link:find("Item 311"))
end

function tests.ring_selection_blocked_by_repair_or_invalid_slot()
    f.login()
    f.repair = true
    manual(11, 311)
    Gear.selectSlot(2, 12)
    Gear.choose(2)
    f.advance()
    assert(#f.calls == 0 and #f.saves == 0 and not CursorHasItem())
    steady()
    f.repair, f.invalidSlot = false, true
    manual(12, 312)
    Gear.selectSlot(1, 11)
    Gear.choose(1)
    f.advance()
    assert(#f.calls == 0 and #f.saves == 0 and not CursorHasItem())
    steady()
end

function tests.ring_alternate_empty_slot_and_ignored_other_slot()
    f.sets[4].mask[11] = true
    f.sets[4].gear[12], f.gear[12] = nil, nil
    f.login()
    assert(manual(11, 311).plans[2].reason == "Ignored")
    TwidsGearReview:click("Ring 2", 2)
    Gear.choose(2)
    f.advance()
    assert(f.sets[4].gear[12] == 311 and f.sets[4].mask[11] and f.gear[11] == 311 and not f.gear[12])
    steady()
end

function tests.combat_during_alternate_slot_change()
    f.login()
    manual(11, 311)
    Gear.selectSlot(2, 12)
    Gear.choose(2)
    f.advance(.01)
    f.fight(true)
    f.advance(.3)
    f.fight(false)
    f.advance()
    assert(f.gear[11] == 311 and f.gear[12] == 112 and #f.saves == 0)
    steady()
end

function tests.trinkets_have_matching_slot_controls()
    f.login()
    manual(13, 313)
    TwidsGearReview:click("Trinket 2", 1)
    Gear.choose(1)
    f.advance()
    assert(not f.sets[0].gear[13] and f.sets[0].gear[14] == 313)
    assert(f.gear[13] == 313 and not f.gear[14])
    steady()
end

function tests.auto_swap_uses_last_group_if_player_switches_back_rapidly()
    f.login()
    f.delay = .7
    f.talent(2)
    f.advance(.35)
    assert(#f.calls == 1 and f.calls[1] == "Tank")
    f.talent(1)
    f.advance()
    assert(f.gear[1] == 101 and #f.calls == 2 and f.calls[2] == "Fury")
    steady()
end

function tests.temporary_cast_and_item_locks_delay_automatic_switch()
    f.login()
    f.casting = "Cast"
    f.talent(2)
    f.advance(.8)
    f.casting = nil
    f.locked[201] = true
    f.advance(.5)
    assert(#f.calls == 0)
    f.locked[201] = nil
    f.advance()
    assert(#f.calls == 1 and f.gear[1] == 201)
    steady()
end

function tests.set_switch_can_use_native_status_when_locations_are_unavailable()
    f.login()
    api.GetItemLocations = function() return nil end
    f.talent(2)
    f.advance()
    assert(#f.calls == 1 and f.gear[1] == 201)
    assert(manual(5, 305).plans[1].reason == "Unavailable")
    assert(#f.saves == 0)
end

function tests.manual_change_immediately_after_native_set_switch()
    f.login()
    api.UseEquipmentSet(4)
    f.advance(.15)
    local data = manual(5, 305)
    assert(data.change.before[5].id == 205 and data.change.after[5].id == 305)
    assert(data.count == 1)
end

function tests.new_change_supersedes_stale_pending_slot()
    f.login()
    manual(1, 301)
    f.wear(5, 305)
    f.advance()
    f.wear(5, 405)
    f.advance()
    f.wear(5, 305)
    f.advance()
    assert(Gear.review.count == 2)
    Gear.choose()
    f.advance()
    assert(Gear.review.count == 1 and Gear.review.change.before[5].id == 405)
    Gear.choose()
    f.advance()
    steady()
end

function tests.manual_recovery_choice_leaves_backup_untouched()
    f.login()
    f.reject = "TG Return 1"
    manual(1, 301)
    Gear.choose(2)
    f.advance()
    local backup = assert(Gear.db.recovery).backup
    local equipment = f.copy(f.gear)
    f.sets[backup.id].name = "Edited backup"
    SlashCmdList.TWIDSGEAR("restore")
    assert(#f.deleted == 0 and Gear.db.recovery)
    SlashCmdList.TWIDSGEAR("")
    assert(TwidsGearRecovery:IsShown())
    TwidsGearRecovery:click("Keep current gear")
    assert(not Gear.db.recovery and #f.deleted == 0 and f.sets[backup.id].name == "Edited backup")
    for slot = 1, 19 do assert(equipment[slot] == f.gear[slot]) end
    manual(5, 405)
end

function tests.reordered_identical_ring_pair_equips_correct_slots()
    f.sets[4].gear = f.copy(f.sets[0].gear)
    f.sets[4].gear[11], f.sets[4].gear[12] = 112, 111
    f.login()
    f.talent(2)
    f.advance()
    assert(f.gear[11] == 112 and f.gear[12] == 111)
    steady()
end

function tests.every_wearable_slot_supports_separate_review()
    f.sets[0].mask, f.sets[4].mask = {}, {}
    f.sets[0].gear = f.copy(f.gear)
    f.login()
    for slot = 1, 19 do
        local review = manual(slot, 500 + slot)
        assert(review.change.slots[1] == slot and review.count == 1)
        Gear.choose(1)
        f.advance()
        assert(f.sets[0].gear[slot] == 500 + slot)
        steady()
    end
    assert(#f.saves == 19 and #f.calls == 0)
end

function tests.combat_delays_manual_prompt()
    f.login()
    f.fight(true)
    f.wear(16, 316)
    f.advance()
    assert(not Gear.review)
    f.fight(false)
    f.advance()
    assert(Gear.review and Gear.review.change.slots[1] == 16)
    Gear.choose(1)
    f.advance()
    assert(f.sets[0].gear[16] == 316)
    steady()
end

function tests.combat_interrupts_update_and_restores()
    f.login()
    manual(5, 305)
    Gear.choose(2)
    f.advance(.16)
    assert(f.gear[5] == 205 and Gear.job)
    f.fight(true)
    f.advance(8)
    assert(#f.saves == 0 and #f.calls == 1)
    f.fight(false)
    f.advance()
    assert(f.gear[5] == 305 and f.gear[1] == 101 and #f.saves == 0)
    steady()
end

function tests.interrupted_before_swap_lands()
    f.login()
    f.delay = .55
    manual(5, 305)
    Gear.choose(2)
    f.advance(.02)
    f.fight(true)
    f.advance(.16)
    f.fight(false)
    f.advance()
    assert(f.gear[1] == 101 and f.gear[5] == 305 and #f.saves == 0)
    steady()
end

function tests.talent_switch_while_busy_supersedes_save()
    f.login()
    f.delay = .35
    manual(1, 301)
    Gear.choose(2)
    f.talent(2)
    f.advance(5)
    assert(#f.saves == 0 and f.gear[1] == 201)
    steady()
end

function tests.in_group_talent_edits_and_zoning_are_quiet()
    f.login()
    f.fire("PLAYER_TALENT_UPDATE")
    f.fire("ACTIVE_TALENT_GROUP_CHANGED", 1, 1)
    f.fire("PLAYER_SPECIALIZATION_CHANGED", "player")
    f.fire("PLAYER_LEAVING_WORLD")
    f.gear[1] = 399
    f.fire("PLAYER_ENTERING_WORLD", false, false)
    f.advance()
    assert(#f.calls == 0)
    steady()
end

function tests.late_talent_tab_update_and_event_burst()
    f.login()
    f.fire("ACTIVE_TALENT_GROUP_CHANGED", 2, 1)
    f.fire("PLAYER_TALENT_UPDATE")
    f.advance(.45)
    f.group = 2
    f.advance()
    assert(f.gear[1] == 201 and #f.calls == 1)
    steady()
end

function tests.manual_equipment_manager_swap_no_popup()
    f.login()
    api.UseEquipmentSet(4)
    f.advance()
    assert(#f.saves == 0 and f.gear[16] == 216)
    steady()
    assert(manual(1, 301).change.before[1].id == 201)
end

function tests.automatic_and_prompts_can_be_disabled_independently()
    f.login()
    Gear.configure(Gear.db.names, false, true)
    f.talent(2)
    f.advance()
    assert(#f.calls == 0)
    manual(1, 301)
    Gear.configure(Gear.db.names, true, false)
    f.wear(5, 305)
    f.advance()
    steady()
    f.talent(1)
    f.advance()
    assert(#f.calls == 1 and f.gear[1] == 101)
    steady()
end

function tests.active_only_same_item_id_distinct_instance()
    f.ids[311] = 111
    f.login()
    local change = manual(11, 311).change
    assert(change.before[11].id == change.after[11].id)
    assert(change.before[11].guid ~= change.after[11].guid)
    Gear.choose(1)
    f.advance()
    assert(f.sets[0].gear[11] == 311)
    steady()
end

function tests.unequip_is_explicit()
    f.login()
    local review = manual(5, nil)
    assert(review.change.after[5].id == 0)
    Gear.choose(0)
    f.advance()
    assert(not f.sets[0].gear[5] and not f.sets[4].gear[5] and not f.gear[5])
    assert(f.sets[4].gear[16] == 216)
    steady()
end

function tests.swapped_rings_share_a_single_question()
    f.login()
    f.wear(11, 112)
    f.wear(12, 111)
    f.advance()
    assert(Gear.review.count == 1 and #Gear.review.change.slots == 2)
    Gear.choose(0)
    f.advance()
    assert(f.sets[4].gear[11] == 112 and f.sets[4].gear[12] == 111)
    steady()
end

function tests.existing_ring_in_other_slot_is_protected()
    f.sets[4].gear[12] = 311
    f.login()
    local review = manual(11, 311)
    assert(review.plans[2].reason == "Slot conflict")
    TwidsGearReview:click("New for both")
    assert(not next(review.actions))
    TwidsGearReview:click("New item", 2)
    assert(TwidsGearReview:buttons("Save Tank only")[1].blocked)
    TwidsGearReview:click("Save Tank only")
    assert(Gear.review and #f.calls == 0 and #f.saves == 0)
    Gear.choose(1)
    f.advance()
    assert(f.sets[4].gear[12] == 311)
    steady()
end

function tests.two_hander_removes_offhand_even_if_it_started_empty()
    f.sets[0].gear[17], f.gear[17] = nil, nil
    f.twoHand[316] = true
    f.login()
    local review = manual(16, 316)
    assert(review.change.slots[2] == 17 and review.plans[2].patch[17].id == 0)
    Gear.choose(0)
    f.advance()
    assert(f.sets[4].gear[16] == 316 and not f.sets[4].gear[17])
    steady()
end

function tests.ignored_slots_require_explicit_include()
    f.sets[4].mask[11] = true
    f.login()
    local review = manual(11, 311)
    assert(review.plans[2].reason == "Ignored")
    Gear.choose(1)
    f.advance()
    assert(f.sets[4].mask[11] and f.sets[4].gear[11] == 211)
    steady()
end

function tests.refuse_stale_review_or_changed_set()
    f.login()
    manual(5, 305)
    f.sets[4].gear[1] = 401
    Gear.choose(0)
    f.advance()
    assert(#f.calls == 0 and #f.saves == 0 and Gear.review)
    f.gear[5] = 405
    Gear.choose(1)
    f.advance()
    assert(#f.calls == 0 and #f.saves == 0)
    assert(Gear.review.change.after[5].id == 405)
    Gear.choose(1)
    f.advance()
    assert(f.sets[0].gear[5] == 405)
    steady()
end

function tests.renamed_or_reused_set_id()
    f.login()
    f.sets[4].name = "Something else"
    f.fire("EQUIPMENT_SETS_CHANGED")
    f.talent(2)
    f.advance()
    assert(#f.calls == 0)
    local review = manual(5, 305)
    assert(review.plans[2].reason == "Unavailable")
    Gear.choose(0)
    assert(#f.saves == 0)
end

function tests.missing_gear_blocks_swap()
    f.login()
    f.missing[201] = true
    f.talent(2)
    f.advance()
    assert(#f.calls == 0)
    local review = manual(1, 301)
    assert(review.plans[2].reason == "Missing gear")
    assert(not review.plans[1].reason)
end

function tests.no_spare_set_slots_still_allows_direct_save()
    f.login()
    MAX_EQUIPMENT_SETS_PER_PLAYER = 3
    local review = manual(1, 301)
    assert(review.plans[2].reason == "No room" and not review.plans[1].reason)
    Gear.choose(1)
    f.advance()
    assert(f.sets[0].gear[1] == 301)
    steady()
end

function tests.rejected_partial_and_false_positive_swaps_never_save()
    f.login()
    f.reject = "Tank"
    manual(1, 301)
    Gear.choose(2)
    f.advance()
    assert(#f.saves == 0 and f.gear[1] == 301)
    steady()
    f.reject, f.omit = nil, 5
    manual(1, 401)
    Gear.choose(2)
    f.advance(9)
    assert(f.gear[1] == 401 and f.gear[5] == 105)
    assert(#f.saves == 0)
    steady()
end

function tests.failed_overlay_never_writes_base_set()
    f.login()
    f.fail = "TG Edit 1"
    manual(1, 301)
    Gear.choose(2)
    f.advance()
    assert(#f.saves == 0 and f.gear[1] == 301 and f.sets[4].gear[1] == 201)
    steady()
end

function tests.temp_sets_can_start_full_and_missing_finish_falls_back_to_verification()
    f.login()
    f.createFull, f.quiet = true, true
    manual(5, 305)
    Gear.choose(2)
    f.advance()
    assert(f.sets[4].gear[5] == 305 and f.sets[4].gear[1] == 201)
    steady()
end

function tests.save_exception_restores_equipment_and_previous_mask()
    f.login()
    f.throwOnSave = 4
    manual(1, 301)
    Gear.choose(2)
    f.advance()
    assert(f.gear[1] == 301 and f.gear[5] == 105 and f.sets[4].gear[1] == 201)
    steady()
end

function tests.unverified_save_is_never_reported_as_success()
    f.login()
    f.noSave = 4
    manual(1, 301)
    Gear.choose(2)
    f.advance(10)
    assert(f.sets[4].gear[1] == 201 and f.gear[1] == 301)
    assert(not table.concat(f.chat):find("Updated Tank", 1, true))
    steady()
end

function tests.failed_return_can_be_retried()
    f.login()
    f.reject = "TG Return 1"
    manual(1, 301)
    Gear.choose(2)
    f.advance()
    assert(Gear.db.recovery and #f.deleted == 0 and not Gear.job)
    f.reject = nil
    SlashCmdList.TWIDSGEAR("restore")
    f.advance()
    assert(f.gear[1] == 301 and f.gear[5] == 105)
    steady()
end

function tests.temporary_names_never_delete_user_sets()
    f.sets[7] = { name = "TG Return 1", gear = {}, mask = {} }
    f.sets[8] = { name = "TG Edit 1", gear = {}, mask = {} }
    f.login()
    manual(1, 301)
    Gear.choose(2)
    f.advance()
    assert(f.calls[2] == "TG Edit 2" and f.calls[3] == "TG Return 2")
    assert(f.sets[7] and f.sets[8] and #f.deleted == 2)
end

function tests.action_tooltips_are_explicit()
    f.login()
    manual(11, 311)
    TwidsGearReview:click("New item", 2)
    local only = TwidsGearReview:buttons("Save Tank only")[1]
    only.scripts.OnEnter(only)
    local text = table.concat(GameTooltip.lines)
    assert(text:find("Update Tank only") and text:find("Item 211") and text:find("Item 311") and text:find("restores"))
    assert(text:find("Keep Fury unchanged") and text:find("Item 111"))
    TwidsGearReview:click("New for both")
    local both = TwidsGearReview:buttons("Save both sets")[1]
    both.scripts.OnEnter(both)
    text = table.concat(GameTooltip.lines)
    assert(text:find("Fury") and text:find("Tank") and text:find("Item 111") and text:find("Item 211"))
    local skip = TwidsGearReview:buttons("Skip")[1]
    skip.scripts.OnEnter(skip)
    assert(GameTooltip.lines[1] == "Keep both sets unchanged")
end

function tests.swap_links_from_setup_and_confirm()
    f.login(true)
    TwidsGearSettings:click("Fury")
    f.menu.Tank()
    TwidsGearSettings:click("Save links")
    assert(Gear.db.names[1] == "Tank" and Gear.db.names[2] == "Fury")
    assert(#f.calls == 0 and #f.saves == 0)
    f.talent(2)
    f.advance()
    assert(#f.calls == 0 and f.gear[1] == 101)
    f.talent(1)
    f.advance()
    assert(#f.calls == 1 and f.gear[1] == 201)
    steady()
end
