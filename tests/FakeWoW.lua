-- A deterministic client model. Only the game is mocked. The event handler,
-- review UI, click handlers, timers and update worker come from the addon.
local function noop() end
local f = { time = 0, group = 1, chat = {}, timers = {}, listeners = {}, calls = {}, saves = {}, deleted = {},
    mask = { [8] = true }, ids = {}, missing = {}, locked = {}, twoHand = {},
    bags = {}, bagMoves = {}, fishing = {},
    sets = {
        [0] = { name = "Fury", gear = { [1] = 101, [5] = 105, [11] = 111, [12] = 112, [16] = 116, [17] = 117 },
            mask = { [4] = true, [19] = true } },
        [4] = { name = "Tank", gear = { [1] = 201, [5] = 205, [11] = 211, [12] = 112, [16] = 216, [17] = 217 },
            mask = { [4] = true, [19] = true } },
    } }
wow = f
function f.copy(t)
    local result = {}
    for k, v in pairs(t) do result[k] = v end
    return result
end
f.gear = f.copy(f.sets[0].gear)
f.gear[4], f.gear[19] = 104, 119
function print(s) f.chat[#f.chat + 1] = s end
function GetTime() return f.time end
C_Timer = { After = function(delay, fn)
    table.insert(f.timers, { at = f.time + delay, fn = fn })
end }
function f.advance(seconds)
    local finish = f.time + (seconds or 3)
    for count = 1, 2000 do
        local first
        for i, t in ipairs(f.timers) do
            if t.at <= finish and (not first or t.at < f.timers[first].at) then first = i end
        end
        if not first then f.time = finish return end
        local t = table.remove(f.timers, first)
        f.time = t.at
        t.fn()
    end
    error("unbounded timer loop")
end

local frame = {}
frame.__index = frame
function CreateFrame(kind, name, parent, template)
    local obj = setmetatable({ kind = kind, name = name, parent = parent, template = template,
        children = {}, scripts = {}, visible = true }, frame)
    if name then _G[name] = obj end
    if parent then parent.children[#parent.children + 1] = obj end
    return obj
end
for _, method in ipairs({ "SetWordWrap", "SetMovable", "RegisterForDrag", "SetClampedToScreen", "EnableMouse",
    "SetFrameStrata", "StartMoving", "StopMovingOrSizing", "SetTexCoord", "SetHitRectInsets",
    "SetMaxLines", "SetAllPoints" }) do frame[method] = noop end
function frame:CreateTexture(_, layer, _, level)
    local tex = CreateFrame("Texture", nil, self)
    tex.layer, tex.level = layer, level
    return tex
end
function frame:CreateFontString(_, _, font)
    local fontString = CreateFrame("FontString", nil, self)
    fontString.font = font
    return fontString
end
function frame:SetPoint(...) self.anchor = { ... } end
function frame:ClearAllPoints() self.anchor = nil end
function frame:SetSize(w, h) self.width, self.height = w, h end
function frame:SetWidth(w) self.width = w end
function frame:SetHeight(h) self.height = h end
function frame:GetWidth() return self.width or 280 end
function frame:GetHeight() return self.height or 370 end
function frame:GetLeft() return (UIParent.width - self.width) / 2 end
function frame:GetRight() return self:GetLeft() + self.width end
function frame:GetTop() return 620 end
function frame:GetUnboundedStringWidth() return #self.caption * 6.5 end
function frame:SetScale(scale) self.scale = scale end
function frame:SetMinimumWidth(width) self.width = math.max(width, 280) end
function frame:SetOwner(owner) self.owner = owner end
function frame:SetHyperlink(link) self.link = link end
function frame:ClearLines() self.link = nil end
GameTooltip_SuppressAutomaticCompareItem = noop
function frame:SetText(text) self.caption = text end
function frame:SetAlpha(alpha) self.alpha = alpha end
function frame:SetEnabled(value) self.disabled = not value end
function frame:SetTexture(texture) self.texture = texture end
function frame:SetJustifyH(align) self.align = align end
function frame:SetColorTexture(...) self.color = { ... } end
function frame:SetTextColor(...) self.color = { ... } end
function frame:SetChecked(value) self.checked = value end
function frame:GetChecked() return self.checked end
function frame:SetScript(key, fn) self.scripts[key] = fn end
function frame:HookScript(key, fn)
    local old = self.scripts[key]
    self.scripts[key] = function(...) if old then old(...) end fn(...) end
end
function frame:IsShown() return self.visible end
function frame:Show() self.visible = true end
function frame:Hide()
    local notify = self.visible and self.scripts.OnHide
    self.visible = false
    if notify then notify(self) end
end
function frame:SetShown(value) if value then self:Show() else self:Hide() end end
function frame:RegisterEvent(name) f.listeners[name] = self end
function frame:buttons(title)
    local result = {}
    for _, child in ipairs(self.children) do
        if child.visible then
            -- Item previews are also clickable buttons but their text is
            -- a result, not a command (e.g. "Keep ignored" on a ring row).
            if child.kind == "Button" and child.border and child.text.caption == title then result[#result + 1] = child end
            for _, b in ipairs(child:buttons(title)) do result[#result + 1] = b end
        end
    end
    return result
end
function frame:click(title, index)
    local b = assert(self:buttons(title)[index or 1], "Missing button " .. title)
    b.scripts.OnClick(b)
end

UIParent = CreateFrame("Frame")
UIParent:SetSize(1366, 768)
UISpecialFrames, SlashCmdList = {}, {}
PaperDollFrame = { EquipmentManagerPane = CreateFrame("Frame") }
GameTooltip = { Hide = function(self) self.owner = nil end, Show = noop,
    SetOwner = function(self, owner) self.owner = owner end,
    IsOwned = function(self, owner) return self.owner == owner end,
    ClearLines = function(self) self.lines = {} end,
    AddLine = function(self, text) self.lines[#self.lines + 1] = text end }
GameTooltip.SetText, GameTooltip.SetHyperlink, GameTooltip.SetEquipmentSet =
    GameTooltip.AddLine, GameTooltip.AddLine, GameTooltip.AddLine
MenuUtil = { CreateContextMenu = function(owner, create)
    f.menu = {}
    create(owner, { CreateTitle = noop, CreateRadio = function(_, name, selected, action)
        f.menu[name] = action
        return { SetTooltip = noop }
    end })
end }

C_EventUtils = { IsEventValid = function() return true end }
C_SpecializationInfo = { GetActiveSpecGroup = function() return f.group end }
function InCombatLockdown() return f.combat end
function UnitCastingInfo() return f.casting end
function UnitChannelInfo() return f.channel end
function GetCursorInfo() return f.cursor end
function InRepairMode() return f.repair end
function SpellCanTargetItem() return f.targeting end
function CursorHasItem() return f.picked ~= nil end
function ClearCursor() f.picked = nil end
C_PaperDollInfo = { CursorCanGoInSlot = function() return not f.invalidSlot end }
BACKPACK_CONTAINER, NUM_BAG_SLOTS = 0, 4
C_Container = { PickupContainerItem = function(bag, index)
    assert(not f.combat and not f.repair and not f.targeting and not f.cursor and not f.picked)
    f.bagMoves[#f.bagMoves + 1] = { bag = bag, index = index }
    if not f.rejectPickup then f.picked = { uid = f.pickWrong or index } end
end }
function PickupInventoryItem(slot)
    assert(not f.combat and not f.repair and not f.targeting and not f.cursor)
    if not f.picked then
        if f.gear[slot] then f.picked = slot end
        return
    end
    if type(f.picked) == "table" then
        local uid = f.picked.uid
        f.picked = nil
        f.bagMoves[#f.bagMoves].slot = slot
        C_Timer.After(.08, function() f.wear(slot, uid) end)
        return
    end
    local from, a, b = f.picked, f.gear[f.picked], f.gear[slot]
    f.picked = nil
    C_Timer.After(.08, function()
        f.wear(from, b)
        f.wear(slot, a)
    end)
end
function f.fire(name, ...)
    local listener = assert(f.listeners[name], name)
    listener.scripts.OnEvent(listener, name, ...)
end
function f.login(setup)
    if not setup then TwidsGearDB = { names = { "Fury", "Tank" }, configured = true, welcomed = true } end
    f.fire("ADDON_LOADED", "TwidsGear")
    f.fire("PLAYER_LOGIN")
    f.fire("PLAYER_ENTERING_WORLD", true, false)
    f.advance()
end
function f.wear(slot, id)
    local prior = f.gear[slot]
    if prior then f.bags[prior] = 0 end
    if id then f.bags[id] = nil end
    f.gear[slot] = id
    f.fire("PLAYER_EQUIPMENT_CHANGED", slot, id ~= nil)
end
function f.talent(group)
    local prior = f.group
    f.group = group
    f.fire("ACTIVE_TALENT_GROUP_CHANGED", group, prior)
    f.fire("PLAYER_TALENT_UPDATE")
end
function f.fight(value)
    f.combat = value
    f.fire(value and "PLAYER_REGEN_DISABLED" or "PLAYER_REGEN_ENABLED")
end

local function link(id)
    return "|cff62b1ff|Hitem:" .. id .. "|h[Item " .. id .. "]|h|r"
end
function GetInventoryItemID(_, slot) return f.gear[slot] end
local function equipmentOnly() return false end
local function inBag() return true end
local function getBag(self) return self.bag, self.index end
ItemLocation = {
    CreateFromEquipmentSlot = function(_, slot) return { uid = f.gear[slot], IsBagAndSlot = equipmentOnly } end,
    CreateFromBagAndSlot = function(_, bag, slot)
        return { uid = slot, bag = bag, index = slot, IsBagAndSlot = inBag, GetBagAndSlot = getBag }
    end,
}
C_Item = {
    DoesItemExist = function(loc) return loc.uid ~= nil end,
    GetItemGUID = function(loc) return "Item-" .. loc.uid end,
    GetItemLocation = function(guid)
        local uid = tonumber(guid:match("^Item%-(%d+)$"))
        for slot, worn in pairs(f.gear) do
            if uid == worn then return ItemLocation:CreateFromEquipmentSlot(slot) end
        end
        if f.bags[uid] and not f.missing[uid] then
            return ItemLocation:CreateFromBagAndSlot(f.bags[uid], f.reportWrong or uid)
        end
    end,
    GetItemID = function(loc) return f.ids[loc.uid] or loc.uid end,
    GetItemIconByID = function(id) return id end,
    IsLocked = function(loc) return f.locked[loc.uid] end,
    GetItemLink = function(loc) return link(loc.uid) end,
    GetItemLinkByGUID = function() return nil end,
    GetItemInfo = function(id) return "Item " .. id, link(id) end,
    GetItemInfoInstant = function(id)
        if f.fishing[id] then return id, "Weapon", "Fishing Pole", "INVTYPE_2HWEAPON", id, 2, 20 end
        return id, nil, nil, f.twoHand[id] and "INVTYPE_2HWEAPON" or "", id, 2, 0
    end,
}
function EquipmentManager_GetLocationData(code)
    local bags = code >= 1000
    return { isPlayer = true, isBags = bags, slot = code - (bags and 1000 or 100), bag = 0 }
end

MAX_EQUIPMENT_SETS_PER_PLAYER = 10
local api = {}
C_EquipmentSet = api
function api.CanUseEquipmentSets() return true end
function api.EquipmentSetContainsLockedItems(id)
    for _, uid in pairs(f.sets[id].gear) do if f.locked[uid] then return true end end
    return false
end
function api.GetEquipmentSetIDs()
    local ids = {}
    for id in pairs(f.sets) do ids[#ids + 1] = id end
    return ids
end
function api.GetEquipmentSetID(name)
    for id, set in pairs(f.sets) do if name == set.name then return id end end
end
function api.GetNumEquipmentSets() return #api.GetEquipmentSetIDs() end
function api.GetEquipmentSetInfo(id)
    local set = f.sets[id]
    if not set then return end
    local lost, equipped = 0, true
    for slot = 1, 19 do
        if not set.mask[slot] then
            if set.gear[slot] ~= f.gear[slot] then equipped = false end
            if f.missing[set.gear[slot]] then lost = lost + 1 end
        end
    end
    return set.name, 132607, id, equipped, 0, 0, 0, lost, 0
end
function api.GetIgnoredSlots(id) return f.copy(f.sets[id].mask) end
function api.GetItemLocations(id)
    local set, output = f.sets[id], {}
    for slot = 1, 19 do
        local uid = set.gear[slot]
        if set.mask[slot] then output[slot] = 1
        elseif not uid then output[slot] = 0
        elseif f.missing[uid] then output[slot] = -1
        else
            output[slot] = 1000 + uid
            for i, current in pairs(f.gear) do if current == uid then output[slot] = 100 + i end end
        end
    end
    return output
end
function api.IsSlotIgnoredForSave(slot) return f.mask[slot] or false end
function api.IgnoreSlotForSave(slot) f.mask[slot] = true end
function api.UnignoreSlotForSave(slot) f.mask[slot] = nil end
function api.ClearIgnoredSlotsForSave() f.mask = {} end
local function snapshot(id, name, mask)
    assert(not f.combat)
    local gear = {}
    for slot, uid in pairs(f.gear) do if not mask[slot] then gear[slot] = uid end end
    f.sets[id] = { name = name, gear = gear, mask = f.copy(mask) }
    f.fire("EQUIPMENT_SETS_CHANGED")
end
function api.CreateEquipmentSet(name)
    assert(not api.GetEquipmentSetID(name))
    local id = 0
    while f.sets[id] do id = id + 1 end
    snapshot(id, name, f.createFull and {} or f.mask)
end
function api.SaveEquipmentSet(id)
    if f.throwOnSave == id then error("simulated failure") end
    f.saves[#f.saves + 1] = id
    if f.noSave ~= id then snapshot(id, f.sets[id].name, f.mask) end
end
function api.DeleteEquipmentSet(id)
    assert(not f.combat)
    assert(id ~= 0 and id ~= 4 and f.sets[id].name:match("^TG "))
    f.deleted[#f.deleted + 1] = id
    f.sets[id] = nil
    f.fire("EQUIPMENT_SETS_CHANGED")
end
function api.UseEquipmentSet(id)
    assert(not f.combat)
    local set = assert(f.sets[id])
    table.insert(f.calls, set.name)
    if f.reject == set.name then return false end
    f.fire("EQUIPMENT_SWAP_PENDING")
    C_Timer.After(f.delay or .14, function()
        if f.fail ~= set.name then
            for slot = 1, 19 do
                if not set.mask[slot] and slot ~= f.omit and f.gear[slot] ~= set.gear[slot] then
                    f.wear(slot, set.gear[slot])
                end
            end
        end
        if not f.quiet then f.fire("EQUIPMENT_SWAP_FINISHED", f.fail ~= set.name, id) end
    end)
    return true
end
