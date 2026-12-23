local _, ns = ...

-- One member of the party list, drawn inside their secure button (Party.lua), laid out as FFXIV's: the job (class)
-- icon top left with the enmity order on your target under it ("A" for the one it's attacking, then 2, 3...) and a
-- small bar of how much; a line with their place in a gold box, "Lv60 Name" and the leader's crown; the HP and MP
-- gauges under it (flat, in a thin light border) with each number under its gauge's end; status effects to the right.
-- All the text is FFXIV's light blue. A cast fills a bar over the name line, the spell's name in the name's place. A
-- hit's loss drains away in red past the HP fill. Anything the game may keep secret (health, power, names, range,
-- auras, casts) only goes into widgets that take it.

local issecret, Safe = FrogLib.issecret, FrogLib.Safe
local Color, Unit, Cast, Icons, AuraKit = FrogLib.Color, FrogLib.Unit, FrogLib.Cast, FrogLib.Icons, FrogLib.Auras
local UI = ns.UI

local DISC = "Interface\\CharacterFrame\\TempPortraitAlphaMask" -- a soft-edged white circle
local GREY = { 0.45, 0.45, 0.45 }
local MARK_SIZE = 12
local SORT = AuraContainerSortMethod and AuraContainerSortMethod.Default
local SORT_DIR = AuraContainerSortDirection and AuraContainerSortDirection.Normal
local DEBUFF_BORDER = { 0.75, 0.12, 0.08 }
-- The rim and dark track of the framed styles reach this far past the gauge's own edges.
local RIM = { framed = 4, pale = 1, line = 1 }
local TEXT = { 0.68, 0.82, 0.98 }       -- FFXIV's party list text: light blue
local CAST_TEXT = { 0.95, 0.88, 0.90 }  -- a cast's name: a warm white
local SHADOW = { 0, 0.07, 0.2, 1 }      -- under it all: a dark blue
local SAMPLE_CAST = { label = "Greater Heal", value = 0.6, time = "" }
-- The enmity bar: the one it's attacking, the next, everyone else.
local ENMITY_COLORS = { A = { 0.90, 0.25, 0.20 }, ["2"] = { 0.95, 0.55, 0.20 }, other = { 0.40, 0.45, 0.55 } }

local Row = {}
Row.__index = Row
ns.Row = Row

-- What each of the row's own unit events redraws, and the setting it needs on (NEEDS; others always listened to).
-- Power: UNIT_POWER_UPDATE, as Blizzard's raid frames take it (UNIT_POWER_FREQUENT on fifteen rows was every tick of
-- everyone's regen). A name can bring the class with it, so the job icon too. Coming into range, or into your phase,
-- the statuses are read again: the game sends no aura events for someone out of sight.
local HANDLERS = {
    UNIT_HEALTH = "UpdateHealth", UNIT_MAXHEALTH = "UpdateHealth", UNIT_FLAGS = "UpdateHealth",
    UNIT_CONNECTION = "UpdateAll", UNIT_HEAL_PREDICTION = "UpdateShields", UNIT_ABSORB_AMOUNT_CHANGED = "UpdateShields",
    UNIT_POWER_UPDATE = "UpdatePower", UNIT_MAXPOWER = "UpdatePower", UNIT_DISPLAYPOWER = "UpdatePower",
    UNIT_NAME_UPDATE = "UpdateIdentity", UNIT_LEVEL = "UpdateName", UNIT_IN_RANGE_UPDATE = "RangeChanged",
    UNIT_PHASE = "RangeChanged", UNIT_THREAT_SITUATION_UPDATE = "UpdateAggro",
    INCOMING_SUMMON_CHANGED = "UpdateCenter", INCOMING_RESURRECT_CHANGED = "UpdateCenter",
}
local NEEDS = {
    UNIT_HEAL_PREDICTION = "heals", UNIT_ABSORB_AMOUNT_CHANGED = "absorb", UNIT_POWER_UPDATE = "showMP",
    UNIT_MAXPOWER = "showMP", UNIT_DISPLAYPOWER = "showMP", UNIT_THREAT_SITUATION_UPDATE = "aggro",
    INCOMING_SUMMON_CHANGED = "centerIcons", INCOMING_RESURRECT_CHANGED = "centerIcons",
}

-- Whether a number's text shows the percent (as FrogLib's Text reads it, any case; compiled once per text): only
-- then is it worked out.
local function UsesPercent(template)
    return type(template) == "string" and FrogLib.Text.Compile(template).uses.percent == true
end

-- The small role badge on the job icon's corner (Blizzard's own art).
local ROLE_ATLAS = { TANK = "roleicon-tiny-tank", HEALER = "roleicon-tiny-healer", DAMAGER = "roleicon-tiny-dps" }
-- Over the job icon while a summon or a resurrection is coming to them: Blizzard's raid frame icons.
-- By Enum.SummonStatus: 1 pending, 2 accepted, 3 declined.
local SUMMON_ATLAS = { "RaidFrame-Icon-SummonPending", "RaidFrame-Icon-SummonAccepted",
    "RaidFrame-Icon-SummonDeclined" }
local REZ_ATLAS = "RaidFrame-Icon-Rez"

-- A member's role: the one the group finder or the leader gave them, or the raid's main tank mark where none was
-- given (on a Classic server roles are often left unset). nil: none (or the game keeps it secret).
function Row.Role(unit)
    if not unit then return nil end
    local role = Safe(UnitGroupRolesAssigned and UnitGroupRolesAssigned(unit))
    if ROLE_ATLAS[role] then return role end
    if IsInRaid() and GetPartyAssignment and Safe(GetPartyAssignment("MAINTANK", unit)) == true then return "TANK" end
    return nil
end
local CAST_EVENT = {}
for _, event in ipairs(Cast.EVENTS) do CAST_EVENT[event] = true end

function Row.IconSize(db)
    return math.max(10, math.min(db.nameSize + 6, db.rowHeight - 12))
end

-- The column before the name and gauges: the icon over the enmity order and its bar.
local function IconColumn(db)
    return math.max(Row.IconSize(db), 26) + 4
end

-- Light blue over a dark blue shadow, as FFXIV's party list.
local function Tint(fontString, color)
    color = color or TEXT
    fontString:SetTextColor(color[1], color[2], color[3])
    fontString:SetShadowColor(SHADOW[1], SHADOW[2], SHADOW[3], SHADOW[4])
end

-- How far the gauges reach from the row's left edge.
function Row.Width(db)
    return IconColumn(db) + db.hpWidth + (db.showMP and (db.gap + db.mpWidth) or 0)
end

-- root: the member's secure button; unit: its token ("player", "party1"; a raid member's comes from the header
-- through SetUnit); index: its place in the list.
function Row.New(root, unit, index)
    local row = setmetatable({ root = root, index = index }, Row)
    local content = CreateFrame("Frame", nil, root)
    content:SetAllPoints()
    row.content = content

    row.targeted = ns.Band(content, 0.35, 0.6, 1, 0.4, 1)
    row.hover = ns.Band(content, 1, 1, 1, 0.12, 2)

    row.glow = content:CreateTexture(nil, "ARTWORK", nil, -1)
    row.glow:SetTexture(DISC)
    row.glow:SetBlendMode("ADD")
    row.glow:SetVertexColor(1, 0.15, 0.1, 0.9)
    row.glow:Hide()
    row.icon = content:CreateTexture(nil, "ARTWORK")
    row.role = content:CreateTexture(nil, "OVERLAY", nil, 1)
    row.role:Hide()
    row.center = content:CreateTexture(nil, "OVERLAY", nil, 2)
    row.center:Hide()
    -- The enmity order on a frame of its own: where the game hides the numbers it's shown from a secret yes/no
    -- (SetAlphaFromBoolean), which draws nothing on a font string (EllesmereUI).
    row.enmityFrame = CreateFrame("Frame", nil, content)
    row.enmityFrame:SetAllPoints()
    row.enmity = FrogLib.Text.Shadowed(row.enmityFrame)
    row.enmity:SetJustifyH("LEFT")
    Tint(row.enmity)
    local enmityBar = CreateFrame("StatusBar", nil, content)
    enmityBar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
    enmityBar:SetMinMaxValues(0, 1)
    enmityBar.track = enmityBar:CreateTexture(nil, "BACKGROUND")
    enmityBar.track:SetAllPoints()
    enmityBar.track:SetColorTexture(0, 0, 0, 0.6)
    enmityBar:Hide()
    row.enmityBar = enmityBar

    -- The place number in its small gold box.
    local box = CreateFrame("Frame", nil, content)
    box.edge = box:CreateTexture(nil, "BACKGROUND")
    box.edge:SetAllPoints()
    box.edge:SetColorTexture(0.93, 0.82, 0.55, 1)
    box.fill = box:CreateTexture(nil, "BORDER")
    box.fill:SetPoint("TOPLEFT", 1, -1)
    box.fill:SetPoint("BOTTOMRIGHT", -1, 1)
    box.fill:SetTexture("Interface\\Buttons\\WHITE8X8")
    box.fill:SetGradient("VERTICAL", CreateColor(0.55, 0.40, 0.18, 1), CreateColor(0.80, 0.64, 0.36, 1))
    box.text = FrogLib.Text.Shadowed(box) -- a font up front: the number can be written before the layout's
    box.text:SetPoint("CENTER", 0, 0)
    box.text:SetTextColor(1, 1, 1)
    row.box = box

    row.name = FrogLib.Text.Shadowed(content)
    row.name:SetJustifyH("LEFT")
    row.name:SetWordWrap(false)
    Tint(row.name)
    row.leader = content:CreateTexture(nil, "OVERLAY")
    row.mark = content:CreateFontString(nil, "OVERLAY")
    row.mark:SetFont(STANDARD_TEXT_FONT, 12, "")
    row.mark:SetSize(MARK_SIZE, MARK_SIZE)

    row.hp = FrogLib.Gauge.New(content)
    row.hp:EnableLag()
    row.hp:EnableHeal()
    row.hp:EnableAbsorb()
    row.mp = FrogLib.Gauge.New(content)
    row.hpText = FrogLib.Text.Shadowed(content)
    row.hpText:SetJustifyH("RIGHT")
    Tint(row.hpText)
    row.mpText = FrogLib.Text.Shadowed(content)
    row.mpText:SetJustifyH("RIGHT")
    Tint(row.mpText)

    -- The cast: a bar over the name line, the name giving way to the spell's name on the right.
    local holder = CreateFrame("Frame", nil, content)
    holder:Hide()
    holder:SetScript("OnShow", function() row.name:SetAlpha(0) end)
    holder:SetScript("OnHide", function() row.name:SetAlpha(1) end)
    local castGauge = FrogLib.Gauge.New(holder)
    castGauge:SetStyle("pale")
    castGauge:SetHeight(3)
    row.castGauge = castGauge
    row.castLabel = FrogLib.Text.Shadowed(holder)
    row.castLabel:SetJustifyH("RIGHT")
    row.castLabel:SetWordWrap(false)
    Tint(row.castLabel, CAST_TEXT)
    row.castTime = FrogLib.Text.Shadowed(holder)
    row.castTime:Hide()
    row.castHolder = holder
    row.cast = Cast.NewLine({
        bar = castGauge.bar, gauge = castGauge, label = row.castLabel, time = row.castTime, holder = holder, showTime = function() return false end, sample = SAMPLE_CAST,
    })

    content:SetScript("OnEvent", function(_, event, ...) row:OnEvent(event, ...) end)
    row:SetUnit(unit)
    return row
end

------------------------------------------------------------------------------
-- Layout (out of combat: Party.lua sizes the secure button)
------------------------------------------------------------------------------

local function StyleGauge(gauge, db, width)
    gauge:SetStyle(db.style)
    gauge:SetHeight(db.gaugeHeight)
    gauge:SetTexture(db.texture)
    gauge.bar:SetWidth(width)
end

function Row:Layout(db)
    local media, content = ns.Media, self.content
    local x = IconColumn(db)
    -- The name line, gauges and numbers stacked and centred in the row's height.
    local rim = RIM[db.style] or 1
    local block = db.nameSize + 1 + rim + db.gaugeHeight + rim + math.max(db.hpSize, db.mpSize)
    local top = math.floor((db.rowHeight - block) / 2 + 0.5)
    local span = db.hpWidth + (db.showMP and (db.gap + db.mpWidth) or 0)

    -- The icon at the top of its column, the enmity order and bar under it.
    local iconSize = Row.IconSize(db)
    self.icon:ClearAllPoints()
    self.icon:SetSize(iconSize, iconSize)
    self.icon:SetPoint("TOP", content, "TOPLEFT", (x - 4) / 2, -top + 2)
    self.glow:ClearAllPoints()
    self.glow:SetSize(iconSize * 1.8, iconSize * 1.8)
    self.glow:SetPoint("CENTER", self.icon, "CENTER")
    local badge = math.max(8, math.floor(iconSize * 0.55 + 0.5))
    self.role:ClearAllPoints()
    self.role:SetSize(badge, badge)
    self.role:SetPoint("CENTER", self.icon, "BOTTOMRIGHT", -1, 2)
    self.center:ClearAllPoints()
    self.center:SetSize(iconSize + 4, iconSize + 4)
    self.center:SetPoint("CENTER", self.icon, "CENTER")
    media:SetFont(self.enmity, db.numberFont, math.max(7, db.mpSize - 2), db.outline)
    self.enmity:ClearAllPoints()
    self.enmity:SetPoint("BOTTOMLEFT", content, "BOTTOMLEFT", 0, math.max(0, top - 2))
    self.enmityBar:ClearAllPoints()
    self.enmityBar:SetPoint("BOTTOMLEFT", self.enmity, "BOTTOMRIGHT", 2, 2)
    self.enmityBar:SetSize(math.max(10, x - 18), 3)

    local box, boxSize = self.box, db.nameSize
    box:ClearAllPoints()
    box:SetSize(boxSize, boxSize)
    box:SetPoint("TOPLEFT", content, "TOPLEFT", x, -top)
    box:SetShown(db.number)
    media:SetFont(box.text, db.numberFont, math.max(7, db.nameSize - 3), db.outline)
    local nameLeft = x + (db.number and (boxSize + 3) or 0)

    self.name:ClearAllPoints()
    self.name:SetPoint("TOPLEFT", content, "TOPLEFT", nameLeft, -top)
    self.name:SetWidth(x + span - nameLeft - MARK_SIZE * 2 - 4)
    media:SetNameFont(self.name, db.font, db.nameSize, db.outline)
    self.leader:ClearAllPoints()
    self.leader:SetSize(db.nameSize, db.nameSize)
    self.leader:SetPoint("TOPRIGHT", content, "TOPLEFT", x + span, -top)
    self.mark:ClearAllPoints()
    self.mark:SetPoint("RIGHT", self.leader, "LEFT", -1, 0)

    local gaugeTop = top + db.nameSize + 1 + rim
    StyleGauge(self.hp, db, db.hpWidth)
    self.hp.bar:ClearAllPoints()
    self.hp.bar:SetPoint("TOPLEFT", content, "TOPLEFT", x, -gaugeTop)
    StyleGauge(self.mp, db, db.mpWidth)
    self.mp.bar:ClearAllPoints()
    self.mp.bar:SetPoint("LEFT", self.hp.bar, "RIGHT", db.gap, 0)
    self.mp.bar:SetShown(db.showMP)

    media:SetFont(self.hpText, db.numberFont, db.hpSize, db.outline)
    media:SetFont(self.mpText, db.numberFont, db.mpSize, db.outline)
    self.hpText:ClearAllPoints()
    self.hpText:SetPoint("TOPRIGHT", self.hp.bar, "BOTTOMRIGHT", 0, -rim)
    self.mpText:ClearAllPoints()
    self.mpText:SetPoint("TOPRIGHT", self.mp.bar, "BOTTOMRIGHT", 0, -rim)
    self.mpText:SetShown(db.showMP)

    local holder = self.castHolder
    holder:ClearAllPoints()
    holder:SetPoint("TOPLEFT", content, "TOPLEFT", nameLeft, -top)
    holder:SetSize(x + span - nameLeft, db.nameSize + 1)
    media:SetFont(self.castLabel, db.font, db.nameSize, db.outline)
    self.castLabel:ClearAllPoints()
    self.castLabel:SetPoint("TOPLEFT")
    self.castLabel:SetPoint("TOPRIGHT")
    -- The bar over the name line, from the place box to the end of the gauges.
    self.castGauge:SetTexture(db.texture)
    self.castGauge.bar:ClearAllPoints()
    self.castGauge.bar:SetPoint("BOTTOMLEFT", content, "TOPLEFT", x, -top + 2)
    self.castGauge.bar:SetPoint("RIGHT", holder, "RIGHT", 0, 0)
end

------------------------------------------------------------------------------
-- Status effects: one of 12.1's AuraContainers, the engine picking and drawing them where addons can't read
-- them (FrogLib's Auras). Built out of combat only; where it sits is part of what it's built with.
------------------------------------------------------------------------------

local function StyleStatus(slot)
    local cfg, db = ns.db.statuses, ns.db
    if slot.size ~= cfg.size and pcall(slot.button.SetSize, slot.button, cfg.size, cfg.size) then
        slot.size = cfg.size
    end
    -- Their own font (narrow to start with, whatever the names are in), so "15m" fits under its icon; fitted, the size
    -- follows the icon's.
    local size = (cfg.timerSize or 0) > 0 and cfg.timerSize or math.max(7, math.floor(cfg.size * 0.42))
    local font = cfg.font or db.font
    ns.Media:SetFont(slot.stack, font, size, db.outline)
    ns.Media:SetFont(slot.duration, font, size, db.outline)
    slot.duration:SetShown(cfg.showTimer)
end

-- Each mode's groups: debuffs, then your buffs or everyone's; the buffs picked to come first go before them all.
-- The filter of each, and its place in the row.
local GROUP_FILTER = { first = "HELPFUL", harm = "HARMFUL", mine = "HELPFUL|PLAYER", help = "HELPFUL" }
local GROUP_ORDER = { "harm", "mine", "help", "first" } -- the order they're added (once, as they're first wanted)
local GROUP_PLACE = { first = 1, harm = 2, mine = 3, help = 4 }
local MODES = { debuffs = { harm = true }, mine = { harm = true, mine = true }, all = { harm = true, help = true } }

-- The spell-ID filters the lists make, shared by every row and made again only when a list changes: the picked
-- buffs alone in their group, and left out of the other buff groups with the hidden ones. Every rank of each
-- (FrogLib's Ranks), so another druid's Rejuvenation counts as yours does. The game takes spell IDs only for
-- buffs on group members, so debuffs keep no list.
-- Each set is made again only when its own lists change: a new one makes every row's group read its auras again.
local firstKey, buffKey, firstFilters, buffFilters
local function ListFilters(cfg)
    local Ranks = FrogLib.Ranks
    local first, hide = table.concat(cfg.first, ","), table.concat(cfg.hide, ",")
    if first ~= firstKey then
        firstKey = first
        firstFilters = #cfg.first > 0 and { includeSpellIDs = Ranks.Set(cfg.first) } or nil
    end
    local key = first .. "|" .. hide
    if key ~= buffKey then
        buffKey = key
        local left = Ranks.Set(cfg.hide, Ranks.Set(cfg.first))
        buffFilters = next(left) and { excludeSpellIDs = left } or nil
    end
    return key
end

local function GroupFilters(key)
    if key == "first" then return firstFilters end
    if key ~= "harm" then return buffFilters end
end

local function StatusSignature(db)
    local cfg = db.statuses
    return table.concat({ tostring(cfg.enabled), cfg.mode, cfg.max, cfg.size, cfg.spacing, tostring(cfg.showTimer),
        Row.Width(db), db.rowHeight, ListFilters(cfg) }, "|")
end

-- One container per row for the whole session: the engine never frees an aura group's buttons (ten at a time), so a
-- new one for each settings change left the old one's behind. Groups are added the first time a mode wants them, then
-- switched on and off, resized, moved and given new filters in place. false when it has to wait for the end of combat.
function Row:BuildStatuses(db)
    local signature = StatusSignature(db)
    if self.statusSignature == signature then
        for _, slot in ipairs(self.statusSlots or {}) do pcall(StyleStatus, slot) end
        return true
    end
    if InCombatLockdown() then return false end
    local cfg = db.statuses
    local container = self.statuses
    if not container then
        self.statusSignature = signature
        if not cfg.enabled then return true end -- made the first time it's wanted
        container = AuraKit.NewContainer(self.content)
        if not container then return true end
        -- Pinned to a holder of ours, which is what moves: a container is placed once, before its groups.
        local holder = CreateFrame("Frame", nil, self.content)
        holder:SetSize(1, 1)
        self.statusHolder = holder
        container:SetPoint("TOPLEFT", holder, "TOPLEFT")
        AuraKit.Flow(container, "TOPLEFT", "RIGHT", "DOWN")
        self.statuses, self.statusOn, self.statusSlots, self.statusGiven = container, {}, {}, {}
    end
    self.statusSignature = signature
    -- Centred in the row with the timers under the icons.
    local tall = cfg.size + (cfg.showTimer and 10 or 0)
    local holder = self.statusHolder
    holder:ClearAllPoints()
    holder:SetPoint("TOPLEFT", self.content, "TOPLEFT", Row.Width(db) + 8,
        -math.max(0, math.floor((db.rowHeight - tall) / 2 + 0.5)))
    local wanted = cfg.enabled and (MODES[cfg.mode] or MODES.mine) or {}
    local slots, on, given = self.statusSlots, self.statusOn, self.statusGiven
    local shown = 0
    for _, key in ipairs(GROUP_ORDER) do
        local want = (key == "first" and cfg.enabled and firstFilters ~= nil) or wanted[key] or false
        local filters = GroupFilters(key)
        local layout = { elementWidth = cfg.size, elementHeight = cfg.size, elementSpacing = cfg.spacing,
            lineSpacing = cfg.spacing + (cfg.showTimer and 12 or 0), layoutIndex = GROUP_PLACE[key] }
        if want then shown = shown + 1 end
        if on[key] == nil then
            local harmful = key == "harm"
            if want and pcall(container.AddAuraGroup, container, key, GROUP_FILTER[key], {
                maxFrameCount = cfg.max, sortMethod = SORT, sortDirection = SORT_DIR, layout = layout,
                candidateFilters = filters,
                initializeFrame = function(button)
                    slots[#slots + 1] = AuraKit.InitButton(button, { border = harmful and DEBUFF_BORDER or nil,
                        style = StyleStatus })
                end,
            }) then
                on[key], given[key] = true, filters
            end
        else
            if want then
                pcall(container.SetAuraGroupMaxFrameCount, container, key, cfg.max)
                pcall(container.SetAuraGroupLayout, container, key, layout)
                -- Each new set makes the engine read every aura again: only on a change.
                if given[key] ~= filters and pcall(container.SetAuraGroupCandidateFilters, container, key, filters) then
                    given[key] = filters
                end
            end
            if on[key] ~= want and pcall(container.SetAuraGroupEnabled, container, key, want) then on[key] = want end
        end
    end
    for _, slot in ipairs(slots) do pcall(StyleStatus, slot) end
    -- One line, as long as every shown group at its fullest.
    AuraKit.SetLineSize(container, (cfg.size + cfg.spacing) * cfg.max * math.max(shown, 1) + 1)
    -- Hidden while off: a hidden container hears no aura events.
    container:SetShown(cfg.enabled and true or false)
    self:BindStatuses()
    if cfg.enabled then pcall(container.UpdateAllAuras, container) end
    return true
end

-- The container follows the row's unit (a raid member's can change); the game may refuse in combat, and it's asked
-- again at the next redraw.
function Row:BindStatuses()
    local container = self.statuses
    if not container or not self.unit or self.statusUnit == self.unit then return end
    if pcall(container.SetUnit, container, self.unit) then self.statusUnit = self.unit end
end

------------------------------------------------------------------------------
-- The unit, shown and hidden (the game shows the button while its member exists)
------------------------------------------------------------------------------

-- A new unit, or the same token for someone else (a raid member leaving moves everyone after them down one): drawn
-- afresh, its events following. The header hands units round again on every roster change; the same person again
-- changes nothing.
function Row:SetUnit(unit)
    local guid = unit and UnitGUID(unit)
    if issecret(guid) then guid = nil end
    if unit == self.unit and guid ~= nil and guid == self.guid then return end
    local wasMe = self.isMe
    local newToken = unit ~= self.unit
    self.unit, self.guid = unit, guid
    self.isMe = unit ~= nil and Unit.IsPlayer(unit) == true
    if self.shown and not self.sample then
        -- You take no range event: registered afresh when the token, or whether it's you, changed.
        if newToken or wasMe ~= self.isMe then self:Register() end
        self:UpdateAll(true)
    end
end

function Row:Register()
    local content, unit, db = self.content, self.unit, ns.db
    content:UnregisterAllEvents()
    if not unit then return end
    for event in pairs(HANDLERS) do
        local need = NEEDS[event]
        if (not need or db[need]) and not (self.isMe and event == "UNIT_IN_RANGE_UPDATE") then
            pcall(content.RegisterUnitEvent, content, event, unit)
        end
    end
    if db.cast then
        for event in pairs(CAST_EVENT) do pcall(content.RegisterUnitEvent, content, event, unit) end
    end
end

function Row:Activate()
    self.shown = true
    if self.sample then
        self:ShowSample()
        return
    end
    self:Register()
    self:UpdateAll(true)
end

function Row:Deactivate()
    self.shown = false
    self.content:UnregisterAllEvents()
    self.cast:Hide()
end

function Row:OnEvent(event, ...)
    if CAST_EVENT[event] then
        self.cast:Update(self.unit, event, false, (select(4, ...)))
        return
    end
    local handler = HANDLERS[event]
    if handler then self[handler](self) end
end

------------------------------------------------------------------------------
-- Drawing
------------------------------------------------------------------------------

function Row:UpdateAll(instant)
    if self.sample then
        self:ShowSample()
        return
    end
    if not self.unit then return end
    self.box.text:SetText(self.index)
    self:UpdateName()
    self:UpdateIcons()
    self:UpdateHealth(instant)
    self:UpdatePower(instant)
    self:UpdateRange()
    self:UpdateTarget()
    self:UpdateAggro()
    if ns.db.cast then self.cast:Update(self.unit, nil, false) else self.cast:Hide() end
    self:BindStatuses()
    if self.statuses then pcall(self.statuses.UpdateAllAuras, self.statuses) end
end

-- FFXIV's light blue, or the class's colour with that setting on.
local function PaintName(fontString, class)
    if ns.db.classColorNames then
        ns.NameColor(fontString, class)
    else
        fontString:SetTextColor(TEXT[1], TEXT[2], TEXT[3])
    end
end

function Row:UpdateName()
    ns.SetUnitText(self.name, ns.db.nameText, self.unit)
    local _, class = UnitClass(self.unit)
    PaintName(self.name, class)
end

function Row:UpdateClassIcon()
    local _, class = UnitClass(self.unit)
    self.icon:SetShown(ns.db.classIcon and Icons.SetClass(self.icon, Safe(class)) or false)
end

-- A name come in (a newcomer's can take a moment): the class came with it.
function Row:UpdateIdentity()
    if not self.unit then return end
    self:UpdateName()
    self:UpdateClassIcon()
end

function Row:UpdateIcons()
    local unit = self.unit
    self:UpdateClassIcon()
    self.leader:SetShown(Icons.SHOW.leader(self.leader, unit))
    -- The mark may be secret: written, never tested (nothing shows for "no mark").
    self.mark:SetShown(Icons.SHOW.raid(self.mark, unit, MARK_SIZE))
    self:ShowRole(Row.Role(unit))
    self:UpdateCenter()
end

function Row:ShowRole(role)
    local atlas = ns.db.roleIcon and ROLE_ATLAS[role]
    if atlas then self.role:SetAtlas(atlas) end
    self.role:SetShown(atlas and true or false)
end

-- A summon on its way (waiting, taken or turned down) or a resurrection being cast on them, over the job icon, which
-- dims under it. Read plainly or not at all: a secret answer shows nothing.
local function CenterAtlas(unit)
    if C_IncomingSummon and Safe(C_IncomingSummon.HasIncomingSummon(unit)) == true then
        local atlas = SUMMON_ATLAS[Safe(C_IncomingSummon.IncomingSummonStatus(unit))]
        if atlas then return atlas end
    end
    if UnitHasIncomingResurrection and Safe(UnitHasIncomingResurrection(unit)) == true then return REZ_ATLAS end
    return nil
end

function Row:ShowCenter(atlas)
    if atlas then self.center:SetAtlas(atlas) end
    self.center:SetShown(atlas and true or false)
    self.icon:SetAlpha(atlas and 0.35 or 1)
end

function Row:UpdateCenter()
    self:ShowCenter(ns.db.centerIcons and self.unit and CenterAtlas(self.unit) or nil)
end

local healthValues = {}

-- Dead, a ghost or offline: the gauge grey and the word in place of the number.
function Row:UpdateHealth(instant)
    local db, unit, gauge = ns.db, self.unit, self.hp
    local status, offline = Unit.Status(unit)
    self.status = status
    if status then
        gauge:SetValues(offline and 1 or 0, 1, true)
        gauge:SetColor(GREY[1], GREY[2], GREY[3])
        gauge:ShowHeal(false)
        gauge:ShowAbsorb(false)
        self.hpText:Show()
        self.hpText:SetText(status)
        self.hpText:SetTextColor(0.7, 0.7, 0.7)
        self.shieldsMax = nil -- shown again when they're back
        return
    end
    local value, max = UnitHealth(unit), UnitHealthMax(unit)
    gauge:SetValues(value, max, instant)
    local color = db.hpColor
    gauge:SetColor(color.r, color.g, color.b)
    -- Heals and shields have events of their own: on a health event only when the maximum they're measured against
    -- changed (or can't be told), or they were hidden.
    local plainMax = not issecret(max) and max or nil
    if instant or not plainMax or self.shieldsMax ~= plainMax then
        self.shieldsMax = plainMax
        self:UpdateShields(instant, max)
    elseif db.heals then
        -- Incoming heals count only up to the health missing, so they're read again whenever that changes.
        gauge:UpdateHeal(unit, instant)
    end
    self.hpText:SetTextColor(TEXT[1], TEXT[2], TEXT[3])
    -- The percent may be secret: set, never tested.
    healthValues.value, healthValues.max, healthValues.percent = value, max, nil
    if UsesPercent(db.hpText) then healthValues.percent = Unit.HealthPercent(unit) end
    UI.SetTemplateText(self.hpText, db.hpText, healthValues)
    healthValues.value, healthValues.max, healthValues.percent = nil, nil, nil
end

-- Incoming heals and shields on the HP gauge (none while dead or offline). max: the health maximum, just read.
function Row:UpdateShields(instant, max)
    if self.status or not self.unit then return end
    local db, unit, gauge = ns.db, self.unit, self.hp
    gauge:ShowHeal(db.heals)
    if db.heals then gauge:UpdateHeal(unit, instant) end
    gauge:ShowAbsorb(db.absorb)
    -- The shield can be secret: it only goes into the gauge's bars.
    if db.absorb then
        gauge:SetAbsorb((UnitGetTotalAbsorbs and UnitGetTotalAbsorbs(unit)) or 0, max or UnitHealthMax(unit))
    end
end

-- The MP gauge's colour: the party list's pale one, FFXIV's for the power, or the game's.
local function PowerColor(token, db)
    if db.colorMode == "pale" then
        local color = db.mpColor
        return color.r, color.g, color.b
    end
    local _, r, g, b = Color.XIVPower(token, db.colorMode == "wow")
    return r, g, b
end

local powerValues = {}

function Row:UpdatePower(instant)
    local db, unit = ns.db, self.unit
    if not db.showMP or not unit then return end
    local powerType, token = UnitPowerType(unit)
    powerType = Safe(powerType)
    local value, max = UnitPower(unit, powerType), UnitPowerMax(unit, powerType)
    self.mp:SetValues(value, max, instant)
    self.mp:SetColor(PowerColor(Safe(token), db))
    powerValues.value, powerValues.max, powerValues.percent = value, max, nil
    if UsesPercent(db.mpText) then powerValues.percent = Unit.PowerPercent(unit, powerType) end
    UI.SetTemplateText(self.mpText, db.mpText, powerValues)
    powerValues.value, powerValues.max, powerValues.percent = nil, nil, nil
end

-- Out of range: faded by the game itself where whether they're near is secret.
function Row:UpdateRange()
    local content = self.content
    if self.isMe or self.sample or not self.unit then
        content:SetAlpha(1)
        return
    end
    ns.FadeRange(content, self.unit)
end

-- In or out of range (or your phase): faded, and the statuses read again in case aura changes were missed while they
-- were away.
function Row:RangeChanged()
    self:UpdateRange()
    if self.statuses and self.statusUnit then pcall(self.statuses.UpdateAllAuras, self.statuses) end
end

-- Your target among them: a blue band (a secret answer counts as no).
function Row:UpdateTarget()
    self.targeted:SetShown(not self.sample and self.unit ~= nil and Safe(UnitIsUnit(self.unit, "target")) == true)
end

-- Something attacking them: situation 2 (tanking without the most threat) or 3 (tanking securely).
function Row:UpdateAggro()
    local situation = not self.sample and ns.db.aggro and self.unit and Safe(UnitThreatSituation(self.unit))
    self.glow:SetShown(type(situation) == "number" and situation >= 2)
end

-- The enmity order on your target (Party.lua works it out): "A", "2", "3"... or nothing, and how much of the top
-- enmity they have (0 to 1) for the bar. tanking: a secret yes/no where the game hides the numbers, so only "A" can
-- show, drawn by the game from it.
function Row:SetEnmity(text, tanking, share)
    local enmity, bar, holder = self.enmity, self.enmityBar, self.enmityFrame
    if tanking ~= nil then
        enmity:SetText("A")
        if not pcall(holder.SetAlphaFromBoolean, holder, tanking, 1, 0) then holder:SetAlpha(0) end
        bar:Hide()
        return
    end
    holder:SetAlpha(1)
    enmity:SetText(text or "")
    if text and share then
        local color = ENMITY_COLORS[text] or ENMITY_COLORS.other
        bar:SetStatusBarColor(color[1], color[2], color[3])
        bar:SetValue(share)
        bar:Show()
    else
        bar:Hide()
    end
end

function Row:Enter(frame)
    self.hover:Show()
    if self.sample or not self.unit or InCombatLockdown() then return end
    GameTooltip_SetDefaultAnchor(GameTooltip, frame)
    GameTooltip:SetUnit(self.unit)
    GameTooltip:Show()
end

function Row:Leave(frame)
    self.hover:Hide()
    if GameTooltip:IsOwned(frame) then GameTooltip:Hide() end
end

------------------------------------------------------------------------------
-- Samples while unlocked
------------------------------------------------------------------------------

function Row:ShowSample()
    local db, fake = ns.db, self.sample
    self.content:SetAlpha(1)
    self.box.text:SetText(self.index)
    ns.SetUnitText(self.name, db.nameText, nil, fake)
    PaintName(self.name, fake.classFile)
    self.icon:SetShown(db.classIcon and Icons.SetClass(self.icon, fake.classFile) or false)
    self.leader:SetShown(self.index == 1 and Icons.PREVIEW.leader(self.leader) or false)
    self.mark:Hide()
    self:ShowRole(fake.role)
    self:ShowCenter(ns.db.centerIcons and fake.center or nil)
    self.targeted:SetShown(self.index == 3)
    self.glow:SetShown(db.aggro and self.index == 2)
    self:SetEnmity(fake.enmity, nil, fake.share)
    local color = db.hpColor
    self.hp:SetValues(fake.value, fake.max, true)
    self.hp:SetColor(color.r, color.g, color.b)
    self.hp:ShowHeal(false)
    self.hp:ShowAbsorb(false)
    self.hpText:SetTextColor(TEXT[1], TEXT[2], TEXT[3])
    UI.SetTemplateText(self.hpText, db.hpText, { value = fake.value, max = fake.max, percent = fake.value / fake.max * 100 })
    self.mp:SetValues(fake.power, fake.powermax, true)
    self.mp:SetColor(PowerColor(fake.token, db))
    UI.SetTemplateText(self.mpText, db.mpText,
        { value = fake.power, max = fake.powermax, percent = fake.power / fake.powermax * 100 })
    if db.cast and fake.casting then self.cast:Sample() else self.cast:Hide() end
end
