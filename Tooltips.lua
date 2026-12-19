local _, Gear = ...
local before, after

local function itemLink(item)
    if not item or not item.id or item.id == 0 then return end
    return item.link or (item.guid and C_Item.GetItemLinkByGUID(item.guid))
end

function Gear.itemText(item)
    if not item then return "Not linked" end
    if item.ignored then return "Ignored slot" end
    if item.missing then return "Missing item" end
    if item.id == 0 then return "Empty slot" end
    return itemLink(item) or C_Item.GetItemInfo(item.id) or ("Item #" .. item.id)
end

-- Don't use the standard Shift comparison. It would compare to worn gear,
-- which may be a different item from the one saved in the selected set.
local function tooltip(name, r, g, b)
    local tip = CreateFrame("GameTooltip", name, UIParent, "GameTooltipTemplate")
    tip:SetFrameStrata("TOOLTIP")
    tip:EnableMouse(false)
    tip:SetClampedToScreen(true)
    local bar = CreateFrame("Frame", nil, tip)
    bar:SetPoint("BOTTOMLEFT", tip, "TOPLEFT", 0, 1)
    bar:SetPoint("BOTTOMRIGHT", tip, "TOPRIGHT", 0, 1)
    bar:SetHeight(25)
    local bg = bar:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(.045, .055, .075, .98)
    local text = bar:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    text:SetPoint("CENTER")
    text:SetTextColor(r, g, b)
    tip.gearLabel = text
    tip:Hide()
    return tip
end

local function populate(tip, owner, item, title)
    tip:SetScale(1)
    tip:SetOwner(owner, "ANCHOR_NONE")
    tip:ClearLines()
    GameTooltip_SuppressAutomaticCompareItem(tip)
    local link = itemLink(item)
    if link then
        tip:SetHyperlink(link)
    elseif item and item.id and item.id > 0 and tip.SetItemByGUID then
        tip:SetItemByGUID(item.guid)
    else
        tip:SetText(Gear.itemText(item), .94, .94, .94)
    end
    tip.gearLabel:SetText(title)
    tip:SetMinimumWidth(math.max(210, tip.gearLabel:GetUnboundedStringWidth() + 24))
    tip:Show()
end

function Gear.hideComparison()
    if before then before:Hide() after:Hide() end
end

function Gear.compare(panel, owner, old, new, leftLabel, rightLabel)
    if not before then
        before = tooltip("TwidsGearBeforeTooltip", 1, .77, .44)
        after = tooltip("TwidsGearAfterTooltip", .47, .98, .81)
    end
    GameTooltip:Hide()
    populate(before, owner, old, leftLabel)
    populate(after, owner, new, rightLabel)

    -- Flank the review panel when possible. Keep both tooltips on screen
    -- when the player drags the panel to an edge or uses a large UI scale.
    local w, h = UIParent:GetWidth(), UIParent:GetHeight()
    local a, b = before:GetWidth(), after:GetWidth()
    local height = math.max(before:GetHeight(), after:GetHeight())
    local scale = math.min(1, (w - 30) / (a + b), (h - 48) / height)
    a, b, height = a * scale, b * scale, height * scale
    local left = math.max(10, math.min(panel:GetLeft() - a - 8, w - a - b - 20))
    local right = math.max(left + a + 10, math.min(panel:GetRight() + 8, w - b - 10))
    local top = math.min(h - 36, math.max(panel:GetTop(), height + 10))
    for i, tip in ipairs({ before, after }) do
        tip:SetScale(scale)
        tip:ClearAllPoints()
        tip:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", (i == 1 and left or right) / scale, top / scale)
    end
end
