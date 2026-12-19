local _, Gear = ...
local UI = {}
Gear.UI = UI

local gold, white = { 1, .81, .46 }, { .96, .96, .94 }
local muted, mint = { .73, .78, .82 }, { .44, .91, .77 }
local edge, dark, card = { .34, .29, .20 }, { .055, .068, .087, .98 }, { .095, .12, .15 }
local function place(frame, x, y, w, h)
    frame:SetPoint("TOPLEFT", x, -y)
    frame:SetSize(w, h)
    return frame
end

local function fill(frame, color, layer, offset, level)
    local tex = frame:CreateTexture(nil, layer or "BACKGROUND", nil, level or 0)
    local inset = offset or 0
    tex:SetPoint("TOPLEFT", inset, -inset)
    tex:SetPoint("BOTTOMRIGHT", -inset, inset)
    tex:SetColorTexture(unpack(color))
    return tex
end

local function label(frame, x, y, w, h, text, color, font)
    local f = place(frame:CreateFontString(nil, "ARTWORK", font or "GameFontHighlight"), x, y, w, h)
    f:SetJustifyH("LEFT")
    f:SetWordWrap(false)
    f:SetTextColor(unpack(color or white))
    f:SetText(text)
    return f
end

local function icon(frame, x, y, size)
    local tex = place(frame:CreateTexture(nil, "ARTWORK"), x, y, size, size)
    tex:SetTexCoord(.07, .93, .07, .93)
    return tex
end

local function hover(frame, show)
    local function leave(self)
        if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
    end
    frame:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:ClearLines()
        show(self, GameTooltip)
        GameTooltip:Show()
    end)
    frame:SetScript("OnLeave", leave)
    frame:HookScript("OnHide", leave)
end

local function tip(title, body)
    GameTooltip:SetText(title, unpack(gold))
    if body then GameTooltip:AddLine(body, .93, .94, .96, true) end
end

local function button(parent, w, h, title, onClick, onEnter, primary)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w, h)
    b.border = fill(b, primary and { .80, .62, .31 } or { .32, .39, .46 })
    b.bg = fill(b, primary and { .37, .255, .105 } or { .13, .17, .21 }, "BACKGROUND", 1, 1)
    fill(b, { 1, .85, .55, .17 }, "HIGHLIGHT", 1)
    b.text = label(b, 5, 0, w - 10, h, title, primary and gold or white)
    b.text:SetJustifyH("CENTER")
    b:SetScript("OnClick", function(self)
        if not self.blocked then
            GameTooltip:Hide()
            onClick(self)
        end
    end)
    hover(b, onEnter)
    return b
end

local function enable(buttonFrame, enabled)
    buttonFrame.blocked = not enabled
    buttonFrame:SetAlpha(enabled and 1 or .57)
end

local function window(name, w, h, title)
    local f = CreateFrame("Frame", name, UIParent)
    f:Hide()
    f:SetFrameStrata("DIALOG")
    f:SetClampedToScreen(true)
    f:SetPoint("CENTER", 0, 60)
    f:SetSize(w, h)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    fill(f, edge)
    fill(f, dark, "BACKGROUND", 1, 1)
    local line = place(f:CreateTexture(nil, "BORDER"), 1, 1, w - 2, 2)
    line:SetColorTexture(.82, .64, .31, .9)
    icon(f, 18, 14, 26):SetTexture(132607)
    f.heading = label(f, 55, 14, w - 134, 26, title, gold, "GameFontNormalLarge")
    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -6, -7)
    close:SetScript("OnClick", function() f:Hide() end)
    UISpecialFrames[#UISpecialFrames + 1] = name
    return f
end

local function setTooltip(tooltip, info, help)
    if info then
        tooltip:SetEquipmentSet(info.id)
        tooltip:AddLine(" ")
        tooltip:AddLine(help, unpack(gold))
    else
        tip("Equipment Manager", help)
    end
end

local function manager()
    if InCombatLockdown() then return Gear.message("Open Equipment Manager after combat.") end
    ToggleCharacter("PaperDollFrame", true)
    if CharacterFrame:IsRightPaneCollapsed() then CharacterFrame:SetRightPaneCollapsed(false) end
    PaperDollFrame_SetSidebar(PaperDollSidebarTabs, 2)
end

local settings = window("TwidsGearSettings", 486, 392, "Twids Gear")
local draft, linkedRows = nil, {}
label(settings, 18, 46, 450, 21, "Link an Equipment Manager set to each talent group.", muted)
local hint = label(settings, 18, 308, 450, 25, "", gold, "GameFontHighlightSmall")

local function selectSet(self, group)
    MenuUtil.CreateContextMenu(self, function(_, menu)
        local function assign(name)
            local other = 3 - group
            if name and draft.names[other] == name then draft.names[other] = draft.names[group] end
            draft.names[group] = name
            draft.suggested = false
            UI.refreshSetup()
        end
        menu:CreateTitle(Gear.groups[group] .. " gear")
        for _, info in ipairs(Gear.list()) do
            local choice = menu:CreateRadio(info.name, function() return draft.names[group] == info.name end,
                function() assign(info.name) end)
            choice:SetTooltip(function(tooltip)
                local text = "Link to " .. Gear.groups[group] .. "."
                if draft.names[3 - group] == info.name then text = "Swap the two links." end
                setTooltip(tooltip, info, text)
            end)
        end
        menu:CreateRadio("Not linked", function() return not draft.names[group] end, function() assign(nil) end)
    end)
end

for group = 1, 2 do
    local row = place(CreateFrame("Frame", nil, settings), 18, 79 + (group - 1) * 59, 450, 53)
    linkedRows[group] = row
    fill(row, card)
    row.title = label(row, 12, 6, 104, 22, Gear.groups[group], white)
    row.state = label(row, 12, 27, 105, 17, "", mint, "GameFontHighlightSmall")
    row.pick = button(row, 226, 35, "", function(self) selectSet(self, group) end, function()
        local info = Gear.find(draft.names[group])
        setTooltip(GameTooltip, info, "Select a set for " .. Gear.groups[group] .. ".")
    end)
    row.pick:SetPoint("LEFT", 118, 0)
    row.pick.text:ClearAllPoints()
    row.pick.text:SetPoint("LEFT", 37, 0)
    row.pick.text:SetWidth(161)
    row.pick.text:SetJustifyH("LEFT")
    row.pick.icon = icon(row.pick, 6, 6, 23)
    local arrow = place(row.pick:CreateTexture(nil, "ARTWORK"), 198, 6, 22, 22)
    arrow:SetTexture("Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up")
    row.equip = button(row, 87, 35, "Equip", function()
        local name = draft.names[group]
        settings:Hide()
        Gear.equipNow(name)
    end, function()
        local name = draft.names[group]
        if not name then return tip("No set linked", "Pick a set first.") end
        tip("Equip " .. name, "Put this set on now. Your talents and saved sets stay unchanged.")
    end)
    row.equip:SetPoint("RIGHT", -10, 0)
end

local function option(y, title, help)
    local toggle = place(CreateFrame("CheckButton", nil, settings, "UICheckButtonTemplate"), 12, y, 29, 29)
    label(toggle, 34, 0, 404, 29, title)
    toggle:SetHitRectInsets(0, -409, 0, 0)
    hover(toggle, function() tip(title, help) end)
    return toggle
end

local auto = option(201, "Equip the linked set when I switch specs",
    "Switch between Primary and Secondary to change gear. If you are in combat, the swap waits until combat ends.")
local ask = option(232, "Ask before saving manual gear changes",
    "Review new gear. Items saved in the active set's exact slot, ignored items and full set swaps skip the question.")

local ignoredButton = button(settings, 158, 32, "Ignored items", function() Gear.openIgnored() end, function()
    tip("Ignored items", "Manage items that skip the question on this character. You can also use /tg ignored.")
end)
ignoredButton:SetPoint("TOPLEFT", 18, -270)
local ignoredCount = label(settings, 190, 270, 278, 32, "", muted)

local openManager = button(settings, 158, 34, "Equipment Manager", function()
    settings:Hide()
    manager()
end, function() tip("Equipment Manager", "Create or edit your sets, then click Twids Gear to link them.") end)
openManager:SetPoint("BOTTOMLEFT", 18, 16)

local includeSlots = button(settings, 132, 34, "Include slots", function() Gear.openIncludes() end, function(self)
    tip("Include slots", self.blocked and "Save your set links first."
        or "Choose which slots each set controls. You can also use /tg include.")
end)
includeSlots:SetPoint("BOTTOMLEFT", 189, 16)

local save = button(settings, 134, 34, "Save links", function()
    Gear.configure(draft.names, auto:GetChecked(), ask:GetChecked())
    settings:Hide()
    Gear.message("Links saved for this character. Use /tg to change them.")
end, function()
    tip("Save links", "Remember these settings for this character. This does not equip or overwrite any items.")
end, true)
save:SetPoint("BOTTOMRIGHT", -18, 16)
settings:SetScript("OnHide", function() Gear.configClosed() end)

function UI.refreshSetup()
    if not draft or not settings:IsShown() then return end
    local valid = Gear.db.configured or draft.names[1] or draft.names[2]
    local message = "You can change these links at any time with /tg."
    if draft.suggested then message = "Suggested from your worn set. Check both links before saving." end
    if not draft.names[1] or not draft.names[2] then message = "An unlinked talent group will keep your current gear." end
    if C_EquipmentSet.GetNumEquipmentSets() == 0 then message = "Create a set in Equipment Manager first." end
    for group, row in ipairs(linkedRows) do
        local name = draft.names[group]
        local info = Gear.find(name)
        if name and not info then
            valid, message = false, "A linked set was renamed or removed. Choose a set again."
        end
        row.state:SetText(Gear.group() == group and "ACTIVE" or "")
        row.pick.icon:SetTexture(info and info.icon or 134400)
        row.pick.text:SetText(info and name or (name and "Link again" or "Choose set"))
        enable(row.equip, info and not Gear.db.recovery)
    end
    hint:SetText(message)
    local count = #Gear.ignoredList()
    local status = count == 1 and "1 item" or (count .. " items")
    if Gear.db.skipFishingPoles then status = count == 0 and "All fishing poles" or ("All fishing poles + " .. status) end
    ignoredCount:SetText(status)
    enable(save, valid)
    enable(includeSlots, valid and (draft.names[1] or draft.names[2])
        and draft.names[1] == Gear.db.names[1] and draft.names[2] == Gear.db.names[2])
end

function UI.setup()
    local names = Gear.db.names
    draft = { names = { names[1], names[2] } }
    local group, list = Gear.group(), Gear.list()
    if not Gear.db.configured and group and #list == 2 and list[1].equipped ~= list[2].equipped then
        local worn = list[1].equipped and 1 or 2
        draft.names[group], draft.names[3 - group] = list[worn].name, list[3 - worn].name
        draft.suggested = true
    end
    auto:SetChecked(Gear.db.automatic)
    ask:SetChecked(Gear.db.ask)
    settings:Show()
    UI.refreshSetup()
end

local ignored
function UI.configuring()
    return settings:IsShown() or Gear.editor ~= nil or (ignored and ignored:IsShown())
end

local function refreshIgnored(page, confirm)
    local items = Gear.ignoredList()
    local total, size = #items, #ignored.rows
    local pages = math.max(1, math.ceil(total / size))
    page = math.max(1, math.min(page or ignored.page, pages))
    ignored.page, ignored.confirming = page, confirm
    local height = 240 + 40 * math.min(size, math.max(total, 2))
    ignored:SetHeight(height)
    ignored:SetScale(math.min(1, (UIParent:GetWidth() - 24) / 536, (UIParent:GetHeight() - 24) / height))
    ignored.fishing:SetChecked(Gear.db.skipFishingPoles)
    ignored.header:SetShown(total > 0)
    ignored.empty:SetShown(total == 0)
    ignored.instructions:SetShown(total == 0)
    for i, row in ipairs(ignored.rows) do
        local item = items[(page - 1) * size + i]
        row.item = item
        row:SetShown(item ~= nil)
        if item then
            row.icon:SetTexture(item.icon or C_Item.GetItemIconByID(item.id) or 134400)
            row.title:SetText(Gear.itemText(item))
            row.id:SetText("#" .. item.id)
        end
    end
    ignored.prev:SetShown(not confirm and pages > 1)
    ignored.next:SetShown(not confirm and pages > 1)
    enable(ignored.prev, page > 1)
    enable(ignored.next, page < pages)
    local count = total == 1 and "1 item" or (total .. " items")
    local info = pages > 1 and (count .. "  ·  Page " .. page .. " of " .. pages) or count
    ignored.status:SetText(confirm and "Ask again for every item, including fishing poles?" or info)
    ignored.status:SetTextColor(unpack(confirm and gold or muted))
    ignored.clear.text:SetText(confirm and "Confirm clear" or "Clear all")
    enable(ignored.clear, total > 0 or Gear.db.skipFishingPoles)
    ignored.done.text:SetText(confirm and "Cancel" or (ignored.back and "Back" or "Done"))
end

local function makeIgnored()
    local panel = window("TwidsGearIgnored", 536, 480, "Ignored items")
    label(panel, 18, 48, 500, 22, "Skip the save question for this character. Your sets stay unchanged.", muted)
    panel.fishing = place(CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate"), 12, 78, 29, 29)
    label(panel.fishing, 34, 0, 420, 29, "Skip all fishing poles")
    panel.fishing:SetHitRectInsets(0, -180, 0, 0)
    panel.fishing:SetScript("OnClick", function(self)
        Gear.db.skipFishingPoles = not not self:GetChecked()
        refreshIgnored()
    end)
    hover(panel.fishing, function()
        tip("Skip all fishing poles", "Applies immediately. Individual items below stay ignored even if you turn this off.")
    end)
    panel.header = place(CreateFrame("Frame", nil, panel), 18, 112, 500, 20)
    label(panel.header, 2, 0, 325, 20, "INDIVIDUAL ITEMS", muted, "GameFontHighlightSmall")
    label(panel.header, 301, 0, 90, 20, "ITEM ID", muted, "GameFontHighlightSmall")
    panel.empty = label(panel, 18, 134, 500, 28, "No individual items yet.")
    panel.empty:SetJustifyH("CENTER")
    panel.instructions = label(panel, 18, 162, 500, 30,
        "Check Never ask about an item, then click Skip & remember.", muted)
    panel.instructions:SetJustifyH("CENTER")
    panel.instructions:SetWordWrap(true)
    panel.rows = {}
    for i = 1, 6 do
        local row = place(CreateFrame("Frame", nil, panel), 18, 136 + (i - 1) * 40, 500, 38)
        panel.rows[i] = row
        fill(row, card)
        row.icon = icon(row, 6, 5, 28)
        row.title = label(row, 42, 0, 250, 38, "")
        row.title:SetWordWrap(true)
        row.title:SetMaxLines(2)
        row.id = label(row, 301, 0, 85, 38, "", muted, "GameFontHighlightSmall")
        local preview = place(CreateFrame("Button", nil, row), 0, 0, 385, 38)
        hover(preview, function(_, tooltip)
            if row.item then tooltip:SetHyperlink(row.item.link or ("item:" .. row.item.id)) end
        end)
        row.remove = button(row, 103, 28, "Remove", function()
            Gear.db.ignoredItems[row.item.id] = nil
            refreshIgnored()
        end, function()
            tip("Remove from this list", "Allow questions for every copy of " .. Gear.itemText(row.item) .. ".")
        end)
        row.remove:SetPoint("RIGHT", -6, 0)
    end
    panel.status = label(panel, 18, 0, 500, 32, "", muted)
    panel.status:ClearAllPoints()
    panel.status:SetPoint("BOTTOMLEFT", 18, 67)
    panel.status:SetJustifyH("CENTER")
    panel.prev = button(panel, 91, 28, "Previous", function() refreshIgnored(panel.page - 1) end,
        function() tip("Previous page") end)
    panel.next = button(panel, 91, 28, "Next", function() refreshIgnored(panel.page + 1) end,
        function() tip("Next page") end)
    panel.prev:SetPoint("BOTTOMLEFT", 18, 69)
    panel.next:SetPoint("BOTTOMRIGHT", -18, 69)
    panel.clear = button(panel, 142, 34, "Clear all", function()
        if not panel.confirming then return refreshIgnored(nil, true) end
        Gear.db.ignoredItems, Gear.db.skipFishingPoles = {}, false
        Gear.resetReturns()
        refreshIgnored(1)
    end, function()
        tip("Clear all exceptions", "Remove all items and turn off automatic skipping for fishing poles. Your saved gear is unaffected.")
    end)
    panel.clear:SetPoint("BOTTOMLEFT", 18, 16)
    panel.done = button(panel, 120, 34, "Done", function()
        if panel.confirming then return refreshIgnored() end
        panel:Hide()
        if panel.back then settings:Show() UI.refreshSetup() end
    end, function()
        tip(panel.confirming and "Keep all exceptions" or "Close", "Changes to this list apply immediately.")
    end, true)
    panel.done:SetPoint("BOTTOMRIGHT", -18, 16)
    panel:SetScript("OnHide", function() Gear.configClosed() end)
    return panel
end

function UI.hideIgnored()
    if ignored then ignored:Hide() end
end

function UI.showIgnored()
    if not ignored then ignored = makeIgnored() end
    if not ignored:IsShown() then ignored.back = settings:IsShown() end
    settings:Hide()
    refreshIgnored(1)
    ignored:Show()
end

local recover
function UI.recovery()
    if not recover then
        recover = window("TwidsGearRecovery", 486, 189, "Finish interrupted gear change")
        recover.message = label(recover, 18, 54, 450, 20, "")
        label(recover, 18, 81, 450, 20, "If you keep your gear, the backup stays in Equipment Manager.", muted)
        local keep = button(recover, 183, 34, "Keep current gear", function()
            recover:Hide()
            Gear.keepWorn()
        end, function() tip("Keep current gear", "Resume normal operation without equipping or deleting any sets.") end)
        keep:SetPoint("BOTTOMLEFT", 18, 16)
        local restore = button(recover, 165, 34, "Restore gear", function()
            recover:Hide()
            Gear.recover()
        end, function() tip("Restore gear", "Equip the verified backup and remove the temporary sets once your items are back.") end, true)
        restore:SetPoint("BOTTOMRIGHT", -18, 16)
    end
    recover.message:SetText("Your gear before the interruption was saved in " .. Gear.db.recovery.backup.name .. ".")
    recover:Show()
end

function UI.attach()
    local pane = PaperDollFrame and PaperDollFrame.EquipmentManagerPane
    if not pane or UI.shortcut then return end
    UI.shortcut = button(pane, 112, 28, "Twids Gear", function() Gear.open() end, function()
        tip("Twids Gear", "Link Primary and Secondary to equipment sets. You can also use /tg.")
    end, true)
    UI.shortcut:SetPoint("TOPLEFT", pane, "TOPRIGHT", 12, -3)
end

-- A side-by-side editor for native Equipment Manager flags. It is built on
-- demand, and only explicit changes are passed to the normal save worker.
local editor

local function includeCell(row, group, slot)
    local cell = place(CreateFrame("Frame", nil, row), 112 + (group - 1) * 286, 0, 284, 25)
    cell.tint = fill(cell, { 0, 0, 0, 0 })
    cell.icon = icon(cell, 32, 3, 19)
    cell.text = label(cell, 59, 0, 217, 25, "")
    cell.badge = label(cell, 222, 0, 53, 25, "", gold, "GameFontHighlightSmall")
    cell.badge:SetJustifyH("RIGHT")
    local check = place(CreateFrame("CheckButton", nil, cell, "UICheckButtonTemplate"), 1, 0, 25, 25)
    cell.check = check
    check:SetHitRectInsets(0, -256, 0, 0)
    check:SetScript("OnClick", function(self)
        Gear.editInclude(group, slot, not not self:GetChecked())
    end)
    check:SetScript("OnEnter", function(self)
        local data = Gear.editor
        if not data then return end
        local set = data.sets[group]
        local saved = set.items[slot]
        local other = cell.result.ignored and not saved.ignored and cell.result or data.worn[slot]
        local title = "Currently worn"
        if saved.ignored then title = cell.result.ignored and "If included" or "Include on save"
        elseif cell.result.ignored then title = "Leave slot alone" end
        Gear.compare(editor, self, saved, other, set.name .. "  ·  " .. Gear.slots[slot] .. "  ·  Saved",
            title .. "  ·  " .. Gear.slots[slot])
    end)
    check:SetScript("OnLeave", Gear.hideComparison)
    return cell
end

local function explainIncludes()
    local data = Gear.editor
    if not data then return end
    tip("Save included slots", "Only the highlighted slots change. Other saved items stay as they are.")
    for group = 1, 2 do
        local plan = data.plans[group]
        if plan and #plan.edits > 0 then
            GameTooltip:AddLine(plan.name, unpack(mint))
            for i, slot in ipairs(plan.edits) do
                if i > 6 then
                    GameTooltip:AddLine("+" .. (#plan.edits - 6) .. " more changes", 1, 1, 1)
                    break
                end
                local item = plan.desired[slot]
                local result = item.ignored and "Ignore slot" or Gear.itemText(item)
                GameTooltip:AddLine(Gear.slots[slot] .. "  >  " .. result, 1, 1, 1, true)
            end
        end
    end
end

local function makeEditor()
    local panel = window("TwidsGearIncludes", 720, 674, "Include slots")
    panel:ClearAllPoints()
    panel:SetPoint("CENTER")
    panel:SetScale(math.min(1, (UIParent:GetHeight() - 24) / 674, (UIParent:GetWidth() - 24) / 720))
    label(panel, 18, 45, 684, 21, "Checked slots are managed by the set. Unchecked slots keep whatever you are wearing.")
    label(panel, 18, 66, 684, 21, "Newly checked slots save what you wear now, even if the slot is empty. Hover to compare.", muted)
    label(panel, 28, 91, 94, 24, "SLOT", muted, "GameFontHighlightSmall")
    panel.headings, panel.rows = {}, {}
    for group = 1, 2 do
        panel.headings[group] = label(panel, 134 + (group - 1) * 286, 91, 277, 24, "", gold)
    end
    for slot, title in ipairs(Gear.slots) do
        local row = place(CreateFrame("Frame", nil, panel), 18, 117 + (slot - 1) * 25, 684, 25)
        fill(row, slot % 2 == 1 and card or { .071, .09, .11 })
        label(row, 10, 0, 100, 25, title, muted)
        panel.rows[slot] = { includeCell(row, 1, slot), includeCell(row, 2, slot) }
    end
    panel.notice = label(panel, 18, 596, 684, 21, "", muted, "GameFontHighlightSmall")
    local cancel = button(panel, 121, 34, "Cancel", function() panel:Hide() end, function()
        tip("Cancel", "Close without changing any saved slots. Escape does the same.")
    end)
    cancel:SetPoint("BOTTOMLEFT", 18, 15)
    panel.save = button(panel, 165, 34, "Save changes", function() Gear.saveIncludes() end, explainIncludes, true)
    panel.save:SetPoint("BOTTOMRIGHT", -18, 15)
    panel:SetScript("OnHide", function()
        Gear.hideComparison()
        Gear.editor = nil
        Gear.configClosed()
    end)
    return panel
end

function UI.hideIncludes()
    if editor then editor:Hide() end
end

function UI.showIncludes(data)
    if not editor then editor = makeEditor() end
    settings:Hide()
    Gear.hideComparison()
    local count, swaps, errorText = 0, false, nil
    for group = 1, 2 do
        local set, plan = data.sets[group], data.plans[group]
        local editable = set and not set.missing and set.lost == 0
        local title = set and set.name or "Not linked"
        if set and not editable then title = title .. " (missing gear)" end
        editor.headings[group]:SetText(Gear.groups[group] .. "  ·  " .. title)
        if plan and #plan.edits > 0 then
            count = count + #plan.edits
            swaps = swaps or plan.swap
            if plan.reason then errorText = plan.name .. "  ·  " .. plan.detail end
        end
        for slot, row in ipairs(editor.rows) do
            local cell = row[group]
            local old = set and set.items[slot]
            local item = plan and plan.desired[slot] or old
            cell.result = item
            local changed = item and not Gear.same(old, item)
            local visible = changed and item.ignored and old or item
            cell.check:SetShown(not not editable)
            cell.check:SetChecked(item and not item.ignored or false)
            cell.icon:SetShown(visible and visible.icon ~= nil or false)
            if visible and visible.icon then cell.icon:SetTexture(visible.icon) end
            cell.text:SetWidth(changed and 161 or 217)
            cell.text:SetText(visible and Gear.itemText(visible) or "-")
            cell.text:SetTextColor(unpack(item and not item.ignored and white or muted))
            cell.badge:SetText(changed and (item.ignored and "Ignore" or "Include") or "")
            cell.badge:SetTextColor(unpack(item and item.ignored and gold or mint))
            cell.tint:SetColorTexture(unpack(item and item.ignored and { .31, .19, .06 } or { .05, .23, .19 }))
            cell.tint:SetShown(not not changed)
        end
    end
    local message = count == 0 and "No pending changes." or (count == 1 and "1 change." or (count .. " changes."))
    if swaps then message = message .. " A brief swap will restore your gear after saving." end
    editor.notice:SetText(errorText or message)
    editor.notice:SetTextColor(unpack(errorText and gold or muted))
    enable(editor.save, count > 0 and not errorText)
    editor:Show()
end

local review = window("TwidsGearReview", 800, 410, "Twids Gear")
review.heading:SetWidth(110)
place(review:CreateTexture(nil, "BORDER"), 166, 17, 1, 21):SetColorTexture(unpack(edge))
local subject = label(review, 180, 14, 432, 26, "", white)
local count = label(review, 634, 14, 110, 26, "", muted, "GameFontHighlightSmall")
count:SetJustifyH("RIGHT")
local comparisons, rows = {}, {}
local help = label(review, 18, 108, 764, 26, "", muted)
help:SetJustifyH("CENTER")

local function compareOnHover(box, pair)
    box:SetScript("OnEnter", function(self)
        if pair.oldItem and pair.newItem then
            Gear.compare(review, self, pair.oldItem, pair.newItem, pair.leftLabel, pair.rightLabel)
        end
    end)
    box:SetScript("OnLeave", Gear.hideComparison)
    box:HookScript("OnHide", Gear.hideComparison)
end

local function itemBox(pair, x, y)
    local box = place(CreateFrame("Button", nil, pair), x, y, 350 - x, 39)
    box.icon = icon(box, 2, 7, 25)
    box.text = label(box, 33, 0, box:GetWidth() - 33, 39, "")
    box.text:SetWordWrap(true)
    box.text:SetMaxLines(2)
    fill(box, { .7, .82, 1, .1 }, "HIGHLIGHT")
    compareOnHover(box, pair)
    return box
end

local function paintItem(box, item, statusText)
    local hasIcon = not statusText and item and not item.ignored and item.id ~= 0
    box.icon:SetShown(not not hasIcon)
    box.icon:SetTexture(item and item.icon or 134400)
    if not box.title then
        local inset = hasIcon and 33 or 2
        box.text:ClearAllPoints()
        place(box.text, inset, 0, box:GetWidth() - inset, 39)
    end
    box.text:SetTextColor(unpack(hasIcon and white or muted))
    box.text:SetText(statusText or Gear.itemText(item))
end

local function comparisonBox(pair, current)
    local box = place(CreateFrame("Button", nil, pair), current and 401 or 0, 0, 363, 55)
    local color = current and mint or gold
    fill(box, current and { .065, .155, .155 } or card)
    place(box:CreateTexture(nil, "BORDER"), 0, 0, 2, 55):SetColorTexture(unpack(color))
    box.icon = icon(box, 10, 9, 37)
    box.title = label(box, 56, 4, 299, 17, "", color, "GameFontHighlightSmall")
    box.text = label(box, 56, 19, 299, 32, "")
    box.text:SetWordWrap(true)
    box.text:SetMaxLines(2)
    fill(box, { .7, .82, 1, .1 }, "HIGHLIGHT")
    compareOnHover(box, pair)
    return box
end

for i = 1, 2 do
    local pair = place(CreateFrame("Frame", nil, review), 18, 48 + (i - 1) * 60, 764, 55)
    pair.old = comparisonBox(pair, false)
    pair.new = comparisonBox(pair, true)
    local arrow = label(pair, 363, 0, 38, 55, ">", gold, "GameFontNormalLarge")
    arrow:SetJustifyH("CENTER")
    comparisons[i] = pair
end

local function shortName(name, group, limit)
    if not name or #name > limit then return Gear.groups[group] end
    return name
end

local function explain(group, actions)
    local data = Gear.review
    if not data then return end
    actions = actions or data.plans
    local plan = actions[group]
    for i = 1, 2 do
        local current = actions[i]
        if (group == 0 or group == i) and current and current.reason then
            return tip(current.reason, current.detail)
        end
    end
    tip(plan and ("Update " .. plan.name .. " only") or "Update both sets")
    local temporary = 0
    for i = 1, 2 do
        local current = actions[i]
        if current and (group == i or group == 0) then
            GameTooltip:AddLine(current.name, unpack(mint))
            for _, slot in ipairs(current.edits) do
                local old, new = current.set.items[slot], current.desired[slot]
                local result = new.ignored and "Ignore slot (leave worn gear alone)" or Gear.itemText(new)
                if old.ignored and not new.ignored then result = "Include  " .. result end
                GameTooltip:AddLine(Gear.slots[slot] .. "  " .. Gear.itemText(old) .. "  >  " .. result, 1, 1, 1, true)
            end
            if current.destination then
                local base = Gear.pair(data.change)
                local kept = base + (base + 1 - current.destination)
                GameTooltip:AddLine("Keep " .. Gear.slots[kept] .. "  " .. Gear.itemText(current.set.items[kept]), .78, .82, .86, true)
            end
            if current.keepMain then
                GameTooltip:AddLine("Keep Main hand  " .. Gear.itemText(current.set.items[16]), .78, .82, .86, true)
            end
            temporary = math.max(temporary, current.temporary)
        end
    end
    if plan then
        local other = data.plans[3 - group]
        if other.set then
            GameTooltip:AddLine("Keep " .. other.name .. " unchanged", unpack(gold))
            for _, slot in ipairs(data.change.slots) do
                local dest = other.destination or slot
                GameTooltip:AddLine(Gear.slots[dest] .. "  " .. Gear.itemText(other.set.items[dest]), .88, .9, .92, true)
            end
        end
    end
    if temporary > 0 then
        local slots = temporary == 1 and "one temporary set slot." or "two temporary set slots."
        GameTooltip:AddLine("Briefly equips the set, saves the change and restores your gear. Uses " .. slots, 1, .81, .46, true)
    end
end

local function makeLine(row, group)
    local line = CreateFrame("Frame", nil, row)
    line:SetSize(350, 39)
    local function choose()
        if line.canSelect then Gear.selectSlot(group, line.slot) end
    end
    line.option = button(line, 92, 30, "", choose, function() end)
    line.option:SetPoint("LEFT", 0, 0)
    line.option.mark = icon(line.option, 2, 6, 18)
    line.option.mark:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
    compareOnHover(line.option, line)
    line.fixed = label(line, 0, 0, 100, 39, "", muted)
    line.include = CreateFrame("CheckButton", nil, line, "UICheckButtonTemplate")
    line.include:SetSize(30, 30)
    line.include.title = label(line.include, 30, 0, 115, 30, "Include")
    line.include:SetScript("OnClick", function(self)
        GameTooltip:Hide()
        Gear.setIncluded(group, line.slot, not not self:GetChecked())
    end)
    hover(line.include, function(self)
        local plan = Gear.review.plans[group]
        tip("Include " .. Gear.slots[line.slot] .. " in " .. plan.name,
            self:GetChecked() and "Uncheck to stop managing this slot. Equipping the set will leave it alone."
            or "Check to save the new item in this slot.")
        GameTooltip:AddLine("Saved now  " .. Gear.itemText(line.oldItem), .85, .87, .92, true)
        GameTooltip:AddLine("If included  " .. Gear.itemText(line.candidate), .47, .98, .81, true)
    end)
    line.old = itemBox(line, 104, 0)
    line.new = itemBox(line, 104, 39)
    line.old:SetScript("OnClick", choose)
    line.new:SetScript("OnClick", choose)
    line.after = label(line, 0, 39, 101, 39, "After saving", mint)
    return line
end

local function explainPick(group, kind)
    local data = Gear.review
    if not data or not data.options then return end
    local option, set = data.options[group], data.plans[group].set
    if not set then return tip("Not linked", "Use /tg to link this set.") end
    local saved, slot = set.items[option.slot], Gear.slots[option.slot]
    if kind == "keep" then
        tip("Keep " .. set.name .. " unchanged", slot .. "  " .. Gear.itemText(saved))
        if saved.ignored then GameTooltip:AddLine("This set will leave the slot alone.", .85, .87, .92, true) end
        return
    end
    local plan = option[kind]
    if not plan then return tip("No previous item", "This slot was empty before the change.") end
    local item = data.change[kind == "previous" and "before" or "after"][data.from]
    tip(set.name .. "  ·  " .. slot, Gear.itemText(item))
    if plan.reason then GameTooltip:AddLine(plan.detail, unpack(gold)) end
    if kind == "previous" and not plan.reason and not Gear.bagPosition(item) then
        GameTooltip:AddLine("The previous item must be unlocked in your bags.", 1, .73, .4, true)
    end
    if saved.ignored then GameTooltip:AddLine("Turns on Include for this slot.", .47, .98, .81, true) end
    if kind == "previous" then
        local other = data.options[3 - group]
        if other.new and not data.change.picks[3 - group][other.slot] then
            GameTooltip:AddLine("Also suggests the new item for " .. other.new.name .. ".", .47, .98, .81, true)
        end
    end
    GameTooltip:AddLine("Review both sets before saving.", .85, .87, .92, true)
end

local function makePicker(row, group)
    local picker = CreateFrame("Frame", nil, row)
    picker:SetSize(350, 34)
    picker:SetPoint("BOTTOMLEFT", 13, 12)
    local widths, x = { 112, 125, 107 }, 0
    for i, key in ipairs({ "keep", "previous", "new" }) do
        local b = button(picker, widths[i], 34, "", function() Gear.pickItem(group, key) end,
            function() explainPick(group, key) end)
        b:SetPoint("TOPLEFT", x, 0)
        x = x + widths[i] + 3
        b.mark = icon(b, 3, 8, 18)
        b.mark:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
        picker[key] = b
    end
    return picker
end

local function selectButton(b, title, selected, enabled)
    b.text:SetText(title)
    b.text:ClearAllPoints()
    b.text:SetWidth(b:GetWidth() - (selected and 21 or 8))
    b.text:SetPoint("CENTER", selected and 7 or 0, 0)
    b.mark:SetShown(selected)
    b.text:SetTextColor(unpack(selected and mint or white))
    b.bg:SetColorTexture(unpack(selected and { .065, .23, .21 } or { .13, .17, .21 }))
    b.border:SetColorTexture(unpack(selected and mint or { .32, .39, .46 }))
    enable(b, enabled)
end

for group = 1, 2 do
    local row = CreateFrame("Frame", nil, review)
    rows[group] = row
    fill(row, { .21, .26, .31 })
    fill(row, card, "BACKGROUND", 1, 1)
    row.accent = place(row:CreateTexture(nil, "BORDER"), 1, 1, 374, 2)
    place(row:CreateTexture(nil, "BORDER"), 13, 51, 350, 1):SetColorTexture(.21, .26, .31)
    row.set = place(CreateFrame("Button", nil, row), 13, 7, 205, 40)
    row.icon = icon(row.set, 0, 4, 32)
    row.name = label(row.set, 42, 0, 163, 23, "", white, "GameFontNormalLarge")
    row.group = label(row.set, 42, 22, 163, 16, "", muted, "GameFontHighlightSmall")
    row.hint = label(row, 221, 12, 142, 30, "Check to include", muted, "GameFontHighlightSmall")
    row.hint:SetJustifyH("RIGHT")
    hover(row.set, function()
        local plan = Gear.review and Gear.review.plans[group]
        if plan then setTooltip(GameTooltip, plan.set, Gear.groups[group] .. " gear") end
    end)
    row.lines = { makeLine(row, group), makeLine(row, group) }
    row.picker = makePicker(row, group)
    row.action = button(row, 350, 34, "", function() Gear.choose(group) end, function() explain(group) end)
    row.action:SetPoint("BOTTOMLEFT", 13, 12)
    row.action.text:ClearAllPoints()
    place(row.action.text, 4, 0, 145, 34)
    row.action.detail = label(row.action, 149, 0, 197, 34, "", mint, "GameFontHighlightSmall")
    row.action.detail:SetJustifyH("CENTER")
end

local note = label(review, 18, 0, 764, 22, "", muted, "GameFontHighlightSmall")
note:ClearAllPoints()
note:SetPoint("BOTTOMLEFT", 18, 59)
local skip = button(review, 114, 34, "Skip", function() Gear.skip() end, function()
    if Gear.review and next(Gear.review.silence) then
        tip("Skip & remember", "Leave both sets unchanged and stop asking about the checked items on this character. Undo with /tg ignored.")
    else
        tip("Keep both sets unchanged", "Keep wearing your current gear. Escape also skips this change.")
    end
end)
skip:SetPoint("BOTTOMLEFT", 18, 16)
local temporaryHint = label(review, 0, 0, 306, 34, "Wear it without saving", muted)
temporaryHint:ClearAllPoints()
temporaryHint:SetPoint("BOTTOMLEFT", 145, 16)

local both = button(review, 188, 34, "Update both sets", function() Gear.choose(0) end,
    function() explain(0) end, true)
both:SetPoint("BOTTOMRIGHT", -18, 16)

local share = button(review, 154, 34, "New for both", function() Gear.shareNew() end, function()
    if Gear.review and Gear.review.options then
        for _, option in ipairs(Gear.review.options) do
            if not option.new then return tip("Not linked", "Use /tg to link both equipment sets.") end
            if option.new.reason and option.new.reason ~= "Up to date" then
                return tip(option.new.name .. "  ·  " .. option.new.reason, option.new.detail)
            end
        end
    end
    tip("Select the new item for both sets", "Turns on Include for both selected slots. Review the result before saving.")
end)
share:SetPoint("BOTTOMRIGHT", -250, 16)
local confirm = button(review, 220, 34, "Save changes", function() Gear.savePicks() end, function()
    local data = Gear.review
    if not data or not data.actions then return end
    if data.problem then return tip("Cannot save", data.problem) end
    local a, b = data.actions[1], data.actions[2]
    if not a and not b then return tip("No changes", "Choose an item for a set, or skip this change.") end
    explain(a and b and 0 or (a and 1 or 2), data.actions)
end, true)
confirm:SetPoint("BOTTOMRIGHT", -18, 16)

-- A separate decision from Include. Checking the box only stages the
-- exception. Skip & remember commits it, while Esc just skips this change.
review.exceptions = {}
for i = 1, 2 do
    local check = place(CreateFrame("CheckButton", nil, review, "UICheckButtonTemplate"), 0, 0, 30, 30)
    review.exceptions[i] = check
    check:ClearAllPoints()
    check:SetPoint("BOTTOMLEFT", 13 + (i - 1) * 388, 84)
    label(check, 32, 0, 110, 30, "Never ask about")
    check.icon = icon(check, 143, 4, 22)
    check.itemName = label(check, 172, 0, 206, 30, "")
    check.itemName:SetWordWrap(true)
    check.itemName:SetMaxLines(2)
    check:SetScript("OnClick", function(self)
        local data = Gear.review
        if not data or not self.item then return end
        data.silence[self.item.id] = self:GetChecked() and true or nil
        GameTooltip:Hide()
        UI.showReview(data)
    end)
    hover(check, function(self, tooltip)
        local item = self.item
        if not item then return end
        if item.link then tooltip:SetHyperlink(item.link) else tip(Gear.itemText(item)) end
        tooltip:AddLine("Skip & remember", unpack(gold))
        tooltip:AddLine("Stop asking for all copies of item #" .. item.id .. " on this character. Your sets stay unchanged.", 1, 1, 1, true)
        tooltip:AddLine("Manage exceptions with /tg ignored.", .47, .98, .81, true)
    end)
end

local function showExceptions(data)
    for i, check in ipairs(review.exceptions) do
        local item = data.items[i]
        check.item = item
        check:SetShown(item ~= nil)
        if item then
            check:SetChecked(data.silence[item.id] == true)
            check.icon:SetTexture(item.icon or 134400)
            check.itemName:SetWidth(#data.items == 1 and 590 or 206)
            check.itemName:SetText(Gear.itemText(item))
            check:SetHitRectInsets(0, #data.items == 1 and -730 or -350, 0, 0)
        end
    end
    local marked = next(data.silence) ~= nil
    skip:SetWidth(marked and 172 or 114)
    skip.text:SetWidth(marked and 162 or 104)
    skip.text:SetText(marked and "Skip & remember" or "Skip")
    skip.bg:SetColorTexture(unpack(marked and { .37, .255, .105 } or { .13, .17, .21 }))
    skip.border:SetColorTexture(unpack(marked and gold or { .32, .39, .46 }))
    temporaryHint:SetShown(marked or data.from ~= nil)
    temporaryHint:ClearAllPoints()
    temporaryHint:SetPoint("BOTTOMLEFT", marked and 198 or 145, 16)
    temporaryHint:SetWidth(marked and 420 or 235)
    temporaryHint:SetText(marked and "Manage these items with /tg ignored" or "Wear it without saving")
    for _, row in ipairs(rows) do
        row:SetAlpha(marked and .5 or 1)
        for _, line in ipairs(row.lines) do
            line.include:SetEnabled(not marked)
            if marked then
                line.canSelect = false
                enable(line.option, false)
            end
        end
    end
    if marked then
        both:Hide()
        share:Hide()
        confirm:Hide()
        for _, row in ipairs(rows) do
            enable(row.action, false)
            enable(row.picker.keep, false)
            enable(row.picker.previous, false)
            enable(row.picker.new, false)
        end
        note:SetText("Both sets will stay unchanged. Uncheck to edit your sets, or press Escape to skip just this once.")
        note:SetTextColor(unpack(gold))
    end
end

local function positionLine(line, index, pair, double, pick)
    local y = 52 + (index - 1) * (pair and 39 or 78)
    line:ClearAllPoints()
    line:SetPoint("TOPLEFT", 13, -y)
    -- Both ring slots stay visible. The selected slot's result is always
    -- below them, even when the first slot is selected.
    local after = pair and (130 - y) or 39
    line.after:ClearAllPoints()
    line.after:SetPoint("TOPLEFT", 0, -after)
    line.new:ClearAllPoints()
    line.new:SetPoint("TOPLEFT", 104, -after)
    local inline = double and not pick
    line.fixed:ClearAllPoints()
    place(line.fixed, inline and 26 or 0, 0, inline and 78 or 101, 39)
    line.include:ClearAllPoints()
    line.include.title:SetShown(not inline)
    if inline then
        line.include:SetPoint("TOPLEFT", -5, -4)
        line.include:SetHitRectInsets(0, -76, 0, 0)
    else
        local titleWidth = (pair or double) and 126 or 60
        line.include.title:SetWidth(titleWidth)
        line.include:SetPoint("TOPLEFT", 320 - titleWidth, y - 12)
        line.include:SetHitRectInsets(0, -titleWidth, 0, 0)
    end
end

local function showLine(line, plan, slot, item, selectable, pick, action)
    local old = plan.set and plan.set.items[slot]
    local selected = not selectable or plan.destination == slot
    local slotName = Gear.slots[slot]
    local desired = plan.desired[slot] or old
    if pick then desired = action and action.desired[slot] or old end
    local removing = selected and old and not old.ignored and desired.ignored
    local keepMain = plan.keepMain and slot == 16
    local previous = pick and pick.pick == "previous" and slot == pick.slot
    if previous then item = Gear.review.change.before[Gear.review.from] end
    line.slot, line.oldItem, line.candidate = slot, old, item
    line.newItem = (keepMain or removing) and desired or item
    if pick and selected and action then line.newItem = desired end
    line.leftLabel = (plan.name or "Not linked") .. "  ·  " .. slotName .. "  ·  Saved"
    local role = previous and "Previous item" or (removing or keepMain) and "After saving"
        or (pick and not action and "If selected") or (desired and desired.ignored and "If included")
        or (selected and "New item" or "If selected")
    line.rightLabel = role .. "  ·  " .. slotName
    line.canSelect = selectable and old and not old.missing
    line.include:SetShown(not keepMain and selected and (not pick or slot == pick.slot)
        and old ~= nil and not plan.set.missing and plan.set.lost == 0)
    line.include:SetChecked(desired and not desired.ignored or false)
    line.fixed:SetShown(not selectable)
    local double = #Gear.review.change.slots == 2
    line.fixed:SetText(double and slotName or "Saved now")
    line.include.title:SetText((selectable or double) and ("Include " .. slotName) or "Include")
    local option = line.option
    option:SetShown(selectable)
    if selectable then
        selectButton(option, slotName, selected, line.canSelect)
    end
    local status
    if not old then status = "Not linked"
    elseif old.missing then status = "Missing item"
    elseif keepMain then status = "Keep main hand"
    elseif removing then status = "Ignore slot"
    elseif desired.ignored then status = pick and "Still ignored" or (selected and "Check Include" or "Keep ignored")
    elseif not selected then status = slot < 13 and "Keep this ring" or "Keep this trinket"
    elseif pick and (not action or Gear.same(old, desired)) then status = "Unchanged"
    elseif pick then item = desired
    elseif Gear.same(old, item) then status = "Already saved"
    elseif plan.reason then status = "No change" end
    line.new:SetShown(selected)
    line.after:SetShown(selected)
    line.after:SetText(selectable and ("After · " .. slotName) or "After saving")
    line.after:SetTextColor(unpack(removing and gold or status and muted or mint))
    paintItem(line.old, old)
    paintItem(line.new, item, status)
    if removing then line.new.text:SetTextColor(unpack(gold)) end
end

local function showPicks(data)
    local problem, swappable, canShare, ignored = nil, false, true, true
    for group, row in ipairs(rows) do
        local option, current = data.options[group], data.actions[group]
        local old, new = option.previous, option.new
        local saved = data.plans[group].set and data.plans[group].set.items[option.slot]
        local previousAvailable = old and (old.reason == "Up to date" or Gear.bagPosition(data.change.before[data.from]))
        local picker = row.picker
        selectButton(picker.keep, saved and saved.ignored and "Keep ignored" or "Keep saved",
            option.pick == "keep", saved ~= nil)
        selectButton(picker.previous, "Previous item", option.pick == "previous", previousAvailable)
        selectButton(picker.new, "New item", option.pick == "new", new ~= nil)
        if not saved or not saved.ignored then ignored = false end
        if not new or (new.reason and new.reason ~= "Up to date") then canShare = false end
        if current then
            if current.reason then problem = current.name .. "  ·  " .. current.detail end
            if current.bagSlot and not previousAvailable then problem = "Keep the previous item unlocked in your bags." end
            if current.swap then swappable = true end
        end
    end
    local a, b = data.actions[1], data.actions[2]
    local title, message = "Save changes", "No changes selected. Skip keeps your current gear and both saved sets."
    if ignored then message = "Both sets still ignore this slot. Skip keeps it that way." end
    if a and b then
        title = "Save both sets"
        message = "Both sets will change. Check the items and slots above before saving."
        if data.options[1].suggested or data.options[2].suggested then
            local first = data.options[1].suggested and b or a
            local second = first == a and b or a
            message = first.name .. " gets the previous item. " .. second.name .. " gets the new item."
        end
    elseif a or b then
        local group = a and 1 or 2
        local name = shortName((a or b).name, group, 18)
        local other = data.plans[3 - group].name
        title = "Save " .. name .. " only"
        message = "Save only to " .. name .. "." .. (other and (" Keep " .. other .. " unchanged.") or "")
    end
    if swappable then message = message .. " Your gear is restored after a brief swap." end
    data.problem = problem
    note:SetText(problem or message)
    note:SetTextColor(unpack(problem and gold or (a or b) and mint or muted))
    confirm.text:SetText(title)
    enable(confirm, (a or b) and not problem)
    enable(share, canShare)
end

function UI.showReview(data)
    Gear.hideComparison()
    local change = data.change
    if data.from then Gear.reviewActions(data) end
    both:SetShown(not data.from)
    share:SetShown(data.from ~= nil)
    confirm:SetShown(data.from ~= nil)
    local slots, first = change.slots, change.slots[1]
    local pair = Gear.pair(change)
    local double = #slots == 2
    local title = double and ({ [11] = "Rings", [13] = "Trinkets", [16] = "Main hand and off hand" })[first]
    local location = pair and ("Equipped in " .. Gear.slots[first]) or title or Gear.slots[first]
    subject:SetText(location .. "  ·  " .. (data.from and "Choose an item for each set" or "Update equipment sets"))
    count:SetText(data.count > 1 and (data.count .. " changes") or "")
    comparisons[2]:SetShown(double)
    for i, slot in ipairs(slots) do
        local strip = comparisons[i]
        strip.oldItem, strip.newItem = change.before[slot], change.after[slot]
        strip.leftLabel = "Previously worn  ·  " .. Gear.slots[slot]
        strip.rightLabel = "Now equipped  ·  " .. Gear.slots[slot]
        strip.old.title:SetText(double and strip.leftLabel or "Previously worn")
        strip.new.title:SetText(double and strip.rightLabel or "Now equipped")
        paintItem(strip.old, strip.oldItem)
        paintItem(strip.new, strip.newItem)
    end
    local top = double and 178 or pair and 142 or 118
    local height = double and 263 or pair and 224 or 185
    review:SetHeight(top + height + 121)
    review:SetScale(math.min(1, (UIParent:GetWidth() - 24) / 800, (UIParent:GetHeight() - 24) / review:GetHeight()))
    help:SetShown(pair ~= nil)
    if pair then
        help:SetText("Choose a slot for each set. " .. Gear.slots[pair] .. " is the upper slot and " ..
            Gear.slots[pair + 1] .. " is the lower slot. Hover to compare.")
    end
    local swaps, available = {}, 0
    for group, row in ipairs(rows) do
        local plan = data.plans[group]
        local set = plan.set
        row:ClearAllPoints()
        place(row, 18 + (group - 1) * 388, top, 376, height)
        local active = Gear.group() == group
        row.accent:SetColorTexture(unpack(active and mint or { .32, .39, .46 }))
        row.hint:SetShown(double and not data.from)
        local nameWidth = (pair or double) and 145 or 205
        row.set:SetWidth(nameWidth + 42)
        row.name:SetWidth(nameWidth)
        row.group:SetWidth(nameWidth)
        row.group:SetText(Gear.groups[group] .. (active and "  ·  ACTIVE" or ""))
        row.group:SetTextColor(unpack(active and mint or muted))
        row.icon:SetTexture(set and set.icon or 134400)
        row.name:SetText(plan.name or "Not linked")
        for i, line in ipairs(row.lines) do
            local slot = pair and (pair + i - 1) or slots[i]
            line:SetShown(slot ~= nil)
            if slot then
                positionLine(line, i, pair, double, data.from)
                showLine(line, plan, slot, change.after[plan.source or slot], pair ~= nil,
                    data.options and data.options[group], data.actions and data.actions[group])
            end
        end
        row.picker:SetShown(data.from ~= nil)
        row.action:SetShown(not data.from)
        local text = row.action.text
        text:SetText(plan.reason or (shortName(plan.name, group, 18) .. " only"))
        local other = data.plans[3 - group].name
        row.action.detail:SetText(plan.reason and "Hover for details" or
            (other and ("Keep " .. shortName(other, 3 - group, 10) .. " unchanged") or "Save this change"))
        enable(row.action, not plan.reason)
        if not plan.reason then
            available = available + 1
            if plan.swap then swaps[#swaps + 1] = plan.name end
        end
    end
    if data.from then
        showPicks(data)
        showExceptions(data)
        review:Show()
        return
    end
    note:SetTextColor(unpack(muted))
    enable(both, available == 2)
    local function canToggle(plan)
        return plan.reason == "Up to date" or plan.reason == "Ignored"
    end
    if available == 0 and (canToggle(data.plans[1]) or canToggle(data.plans[2])) then
        note:SetText("Change Include to manage this slot separately for each set, or choose Skip to keep both sets unchanged.")
    elseif available == 0 then
        note:SetText("Hover over a status to see why this change is unavailable.")
    elseif #swaps > 0 then
        note:SetText("Updating " .. table.concat(swaps, " or ") .. " briefly swaps gear, then restores what you are wearing.")
    else
        note:SetText("Only the changes shown here will be saved. All other slots stay as they are.")
    end
    showExceptions(data)
    review:Show()
end

review:SetScript("OnHide", function()
    Gear.hideComparison()
    if Gear.review then Gear.choose() end -- Escape or close button.
end)

function UI.hideReview()
    review:Hide()
end

local progress = CreateFrame("Frame", nil, UIParent)
progress:SetSize(328, 40)
progress:SetPoint("CENTER", 0, 155)
progress:SetFrameStrata("DIALOG")
fill(progress, edge)
fill(progress, dark, "BACKGROUND", 1, 1)
local status = label(progress, 10, 0, 308, 40, "", gold)
status:SetJustifyH("CENTER")
progress:Hide()

function UI.progress(text)
    if text then status:SetText(text .. "...") end
    progress:SetShown(text ~= nil)
end
