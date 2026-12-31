--[[
    PaladinBuffs - ui.lua
    Окно статуса группы и окно настроек (простые текстовые кнопки, без зависимостей).
--]]

local PB = _G.PB
local L = PB.L
PB.UI = PB.UI or {}

local ROW_H = 20

local COLOR_TANK = "FFCC8800"
local COLOR_HEALER = "FF66FF66"
local COLOR_DPS = "FFD8D8D8"
local COLOR_MISS = "FFFF5050"
local COLOR_OK = "FF66FF66"
local COLOR_NA = "FF888888"
local COLOR_HEAD = "FFFFD27F"
local COLOR_DIM = "FFAAAAAA"

local backdrop = {
    bgFile = "Interface\\Tooltip\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltip\\UI-Tooltip-Border",
    tile = true,
    tileSize = 16,
    edgeSize = 16,
}

local function C()
    return PB_Config
end

-- конверция hex цвета "AARRGGBB" в аргументы SetTextColor
local function textColor(hex)
    local r, g, b, a = hex:match("^(..)(..)(..)(..)")
    return tonumber(r, 16) / 255, tonumber(g, 16) / 255, tonumber(b, 16) / 255, tonumber(a, 16) / 255
end

local function roleColor(role)
    if role == "tank" then
        return COLOR_TANK
    elseif role == "healer" then
        return COLOR_HEALER
    end
    return COLOR_DPS
end

local function roleText(role)
    if role == "tank" then return L("roleTank")
    elseif role == "healer" then return L("roleHealer")
    elseif role == "dps" then return L("roleDps")
    end
    return L("roleUnknown")
end

local function specText(spec)
    if spec == "holy" then return L("specHoly")
    elseif spec == "protection" then return L("specProtection")
    elseif spec == "retribution" then return L("specRetribution")
    end
    return L("specUnknown")
end

-- список ключей группы заклинаний одного типа, выученных паладином
local function knownGroups(prefix)
    local out = {}
    for key, ids in pairs(PB.SPELLS) do
        if key:sub(1, #prefix) == prefix then
            for _, id in ipairs(ids) do
                if PB.IsKnown(id) then
                    out[#out + 1] = key
                    break
                end
            end
        end
    end
    table.sort(out)
    return out
end

--==================================================================
-- Status window
--==================================================================

function PB.UI.BuildStatus()
    local f = _G.PBStatusFrame
    if f then
        return f
    end

    f = CreateFrame("Frame", "PBStatusFrame", UIParent)
    f:SetSize(250, 28 + 6 * ROW_H)
    f:SetBackdrop(backdrop)
    f:SetBackdropColor(0, 0, 0, 0.85)
    f:SetBackdropBorderColor(1, 1, 1, 0.6)
    f:SetClampedToScreen(true)
    f:SetFrameStrata("DIALOG")

    -- header (drag area + buttons)
    local header = CreateFrame("Frame", nil, f)
    header:SetSize(250, 24)
    header:SetPoint("TOPLEFT", f, "TOPLEFT")
    header:RegisterForDrag("LEFTBUTTON")
    header:SetScript("OnDragStart", function() f:StartMoving() end)
    header:SetScript("OnDragStop", function() f:StopMovingOrResize() end)

    local title = header:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    title:SetPoint("LEFT", header, "LEFT", 8, 0)
    title:SetText(L("title"))

    local refreshBtn = CreateFrame("Button", nil, header)
    refreshBtn:SetSize(60, 20)
    refreshBtn:SetPoint("RIGHT", header, "RIGHT", 52, 0)
    refreshBtn:SetText(L("btnRefresh"))
    refreshBtn:SetScript("OnClick", function() PB.Update(true) end)

    local closeBtn = CreateFrame("Button", nil, header)
    closeBtn:SetSize(40, 20)
    closeBtn:SetPoint("RIGHT", header, "RIGHT", 4, 0)
    closeBtn:SetText("x")
    closeBtn:SetScript("OnClick", function() PB.UI.ShowStatus(false) end)

    -- rows: 0 = self, 1..5 = party members
    local rows = {}
    for i = 0, 5 do
        local row = CreateFrame("Button", nil, f)
        row:SetSize(250, ROW_H)
        row:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -(28 + i * ROW_H))
        local nameFS = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        nameFS:SetPoint("LEFT", row, "LEFT", 8, 0)
        nameFS:SetWidth(110)
        local roleFS = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        roleFS:SetPoint("CENTER", row, "CENTER", -10, 0)
        local buffFS = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        buffFS:SetPoint("RIGHT", row, "RIGHT", 8, 0)
        row.nameFS, row.roleFS, row.buffFS = nameFS, roleFS, buffFS
        row.rowIndex = i
        rows[i + 1] = row
        if i >= 1 then
            -- right click on member row -> cycle manual role override
            row:RegisterForClicks("RightButton")
            row:SetScript("OnClick", function(self)
                local unit = "PARTY" .. self.rowIndex
                local name = UnitName(unit)
                if not name then return end
                PB.CycleOverride(name)
            end)
        end
    end
    f.rows = rows

    _G.PBStatusFrame = f
    return f
end

function PB.UI.ShowStatus(show)
    local f = PB.UI.BuildStatus()
    f:SetShown(show)
    if show then
        PB.UI.RefreshStatus()
    end
end

-- Вычисляет ключ благословения, которое должно быть на члене группы.
function PB.GetBlessingKeyFor(unit, name)
    local cfg = C()
    local role = PB.Roles.GetRole(unit, name)
    if not role then
        return nil, nil
    end
    local key
    if role == "tank" then
        key = cfg.roleBlessings.tank
    elseif role == "healer" then
        key = cfg.roleBlessings.healer
    elseif role == "dps" then
        if cfg.useCasterLogic and PB.Roles.IsCasterDPS(unit, name) then
            key = cfg.roleBlessings.dpsCaster
        else
            key = cfg.roleBlessings.dpsPhysical
        end
    end
    return role, key
end

function PB.UI.RefreshStatus()
    local f = _G.PBStatusFrame
    if not f then
        return
    end
    local cfg = C()

    -- self row
    local selfRow = f.rows[1]
    local playerName = UnitName("player")
    local spec = PB.Roles.GetOwnSpec()
    local ownRole = PB.Roles.GetOwnLFGRole()
    local ownRoleText = ownRole and roleText(ownRole) or "—"
    local auraName = "—"
    for key, ids in pairs(PB.SPELLS) do
        if key:sub(1, 5) == "aura" then
            for _, id in ipairs(ids) do
                if PB.IsKnown(id) then
                    local info = PB.GetSpellInfo(id)
                    if info and UnitBuff("player", info.name) then
                        auraName = PB.SpellDisplayName(key)
                        break
                    end
                end
            end
            if auraName ~= "—" then
                break
            end
        end
    end
    selfRow.nameFS:SetText(playerName)
    selfRow.roleFS:SetText(string.format(L("selfLine"), specText(spec), ownRoleText, auraName))
    selfRow.roleFS:SetTextColor(1, 1, 1)
    selfRow.buffFS:SetText("")

    local inGroup = IsInGroup()
    for idx = 2, 6 do
        local row = f.rows[idx]
        local unit = "PARTY" .. (idx - 1)
        if inGroup and UnitExists(unit) and not UnitIsDeadOrGhost(unit) then
            local name = UnitName(unit)
            local classText = select(1, UnitClass(unit))
            row.nameFS:SetText(name .. " " .. classText)
            local role, key = PB.GetBlessingKeyFor(unit, name)
            row.roleFS:SetText(roleText(role))
            row.roleFS:SetTextColor(textColor(roleColor(role)))
            if not role then
                row.buffFS:SetText(L("buffNoRole"))
                row.buffFS:SetTextColor(textColor(COLOR_NA))
            elseif not key or key == 0 then
                row.buffFS:SetText("—")
                row.buffFS:SetTextColor(textColor(COLOR_NA))
            else
                local ids = PB.SPELLS[key]
                local present = false
                if ids then
                    for _, id in ipairs(ids) do
                        if PB.IsKnown(id) then
                            local info = PB.GetSpellInfo(id)
                            if info and UnitBuff(unit, info.name) then
                                present = true
                                break
                            end
                        end
                    end
                end
                if present then
                    row.buffFS:SetText(L("buffOk"))
                    row.buffFS:SetTextColor(textColor(COLOR_OK))
                else
                    row.buffFS:SetText(L("buffMissing"))
                    row.buffFS:SetTextColor(textColor(COLOR_MISS))
                end
            end
            row:Show()
        else
            row:Hide()
            if not inGroup and idx == 2 then
                -- single "no group" hint in place of the first member row
                row.nameFS:SetText(L("notInGroup"))
                row.roleFS:SetText("")
                row.buffFS:SetText("")
                row:Show()
            end
        end
    end
end

--==================================================================
-- Config window
--==================================================================

local configCycleButtons = {}

-- текстовая кнопка-переключатель (ON/OFF)
local function MakeToggle(parent, y, label, getter, setter)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(330, 22)
    b:SetPoint("TOPLEFT", parent, "TOPLEFT", 12, y)
    local function refresh()
        b:SetText(label .. ": " .. (getter() and L("on") or L("off")))
    end
    b:SetScript("OnClick", function()
        setter(not getter())
        PB.Save()
        refresh()
    end)
    b.refresh = refresh
    refresh()
    return b
end

-- кнопка-перебор значений
local function MakeCycleButton(parent, y, label, choices, getter, setter)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(330, 22)
    b:SetPoint("TOPLEFT", parent, "TOPLEFT", 12, y)
    local function refresh()
        local cur = getter()
        local name = L("defaults")
        for _, choice in ipairs(choices) do
            if choice.value == cur then
                name = choice.label
                break
            end
        end
        b:SetText(label .. " " .. name)
    end
    b:SetScript("OnClick", function()
        local cur = getter()
        local idx = 1
        for i, choice in ipairs(choices) do
            if choice.value == cur then
                idx = i + 1
                break
            end
        end
        if idx > #choices then
            idx = 1
        end
        setter(choices[idx].value)
        PB.Save()
        refresh()
    end)
    b.refresh = refresh
    refresh()
    return b
end

local function sectionHeader(parent, y, text)
    local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    fs:SetPoint("TOPLEFT", parent, "TOPLEFT", 12, y)
    fs:SetText(text)
    fs:SetTextColor(1.0, 0.85, 0.5, 1)
    return y - 18
end

function PB.UI.BuildConfig()
    local f = _G.PBConfigFrame
    if f then
        return f
    end

    f = CreateFrame("Frame", "PBConfigFrame", UIParent)
    f:SetSize(360, 580)
    f:SetBackdrop(backdrop)
    f:SetBackdropColor(0, 0, 0, 0.9)
    f:SetBackdropBorderColor(1, 1, 1, 0.6)
    f:SetClampedToScreen(true)
    f:SetFrameStrata("DIALOG")
    f:SetShown(false)

    local header = CreateFrame("Frame", nil, f)
    header:SetSize(360, 26)
    header:SetPoint("TOPLEFT", f, "TOPLEFT")
    header:RegisterForDrag("LEFTBUTTON")
    header:SetScript("OnDragStart", function() f:StartMoving() end)
    header:SetScript("OnDragStop", function() f:StopMovingOrResize() end)

    local title = header:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
    title:SetPoint("LEFT", header, "LEFT", 10, 0)
    title:SetText(L("configTitle"))

    local closeBtn = CreateFrame("Button", nil, header)
    closeBtn:SetSize(40, 22)
    closeBtn:SetPoint("RIGHT", header, "RIGHT", 6, 0)
    closeBtn:SetText("x")
    closeBtn:SetScript("OnClick", function() f:SetShown(false) end)

    local y = -38
    y = sectionHeader(f, y, L("sectionGeneral"))
    MakeToggle(f, y, L("toggleEnabled"), function() return C().enabled end, function(v) C().enabled = v end); y = y - 26
    MakeToggle(f, y, L("toggleShowFrame"), function() return C().showFrame end, function(v)
        C().showFrame = v
        PB.UI.ShowStatus(v)
    end); y = y - 26
    MakeToggle(f, y, L("toggleAutoAura"), function() return C().autoAura end, function(v) C().autoAura = v end); y = y - 26
    MakeToggle(f, y, L("toggleAnnounce"), function() return C().announce end, function(v) C().announce = v end); y = y - 26
    MakeToggle(f, y, L("toggleCasterLogic"), function() return C().useCasterLogic end, function(v) C().useCasterLogic = v end); y = y - 26

    local pollChoices = {
        { value = 10, label = "10" },
        { value = 15, label = "15" },
        { value = 30, label = "30" },
        { value = 60, label = "60" },
    }
    local pollBtn = MakeCycleButton(f, y, L("labelPoll"), pollChoices,
        function() return C().pollInterval end,
        function(v) C().pollInterval = v end)
    configCycleButtons[#configCycleButtons + 1] = pollBtn
    y = y - 26

    y = y - 12
    y = sectionHeader(f, y, L("sectionBlessings"))
    local blessingChoices = function()
        local choices = { { value = 0, label = L("defaults") } }
        for _, key in ipairs(knownGroups("blessing")) do
            choices[#choices + 1] = { value = key, label = PB.SpellDisplayName(key) }
        end
        return choices
    end
    local roleRows = {
        { label = L("labelTank"), get = function() return C().roleBlessings.tank end,
          set = function(v) C().roleBlessings.tank = v end },
        { label = L("labelHealer"), get = function() return C().roleBlessings.healer end,
          set = function(v) C().roleBlessings.healer = v end },
        { label = L("labelDpsPhysical"), get = function() return C().roleBlessings.dpsPhysical end,
          set = function(v) C().roleBlessings.dpsPhysical = v end },
        { label = L("labelDpsCaster"), get = function() return C().roleBlessings.dpsCaster end,
          set = function(v) C().roleBlessings.dpsCaster = v end },
    }
    for _, row in ipairs(roleRows) do
        local b = MakeCycleButton(f, y, row.label, blessingChoices(), row.get, row.set)
        configCycleButtons[#configCycleButtons + 1] = b
        y = y - 26
    end

    y = y - 12
    y = sectionHeader(f, y, L("sectionHands"))
    local handChoices = function()
        local choices = { { value = 0, label = L("defaults") } }
        for _, key in ipairs(knownGroups("hand")) do
            choices[#choices + 1] = { value = key, label = PB.SpellDisplayName(key) }
        end
        return choices
    end
    local handRows = {
        { label = L("labelHandTank"), get = function() return C().roleHands.tank end,
          set = function(v) C().roleHands.tank = v end },
        { label = L("labelHandHealer"), get = function() return C().roleHands.healer end,
          set = function(v) C().roleHands.healer = v end },
        { label = L("labelHandDps"), get = function() return C().roleHands.dps end,
          set = function(v) C().roleHands.dps = v end },
    }
    for _, row in ipairs(handRows) do
        local b = MakeCycleButton(f, y, row.label, handChoices(), row.get, row.set)
        configCycleButtons[#configCycleButtons + 1] = b
        y = y - 26
    end

    y = y - 12
    y = sectionHeader(f, y, L("sectionAuras"))
    local auraChoices = function()
        local choices = { { value = 0, label = L("defaults") } }
        for _, key in ipairs(knownGroups("aura")) do
            choices[#choices + 1] = { value = key, label = PB.SpellDisplayName(key) }
        end
        return choices
    end
    local auraRows = {
        { label = L("labelAuraProtection"), get = function() return C().auraBySpec.protection end,
          set = function(v) C().auraBySpec.protection = v end },
        { label = L("labelAuraHoly"), get = function() return C().auraBySpec.holy end,
          set = function(v) C().auraBySpec.holy = v end },
        { label = L("labelAuraRetribution"), get = function() return C().auraBySpec.retribution end,
          set = function(v) C().auraBySpec.retribution = v end },
    }
    for _, row in ipairs(auraRows) do
        local b = MakeCycleButton(f, y, row.label, auraChoices(), row.get, row.set)
        configCycleButtons[#configCycleButtons + 1] = b
        y = y - 26
    end

    local resetY = y - 12
    local resetBtn = CreateFrame("Button", nil, f)
    resetBtn:SetSize(330, 24)
    resetBtn:SetPoint("TOPLEFT", f, "TOPLEFT", 12, resetY)
    resetBtn:SetText(L("btnReset"))
    resetBtn:SetScript("OnClick", function() PB.ResetConfig() end)

    _G.PBConfigFrame = f
    return f
end

function PB.UI.RefreshConfig()
    for _, b in ipairs(configCycleButtons) do
        if b.refresh then
            b.refresh()
        end
    end
end

function PB.UI.ToggleConfig(show)
    local f = PB.UI.BuildConfig()
    if show == nil then
        show = not f:IsShown()
    end
    f:SetShown(show)
    if show then
        PB.UI.RefreshConfig()
    end
end
