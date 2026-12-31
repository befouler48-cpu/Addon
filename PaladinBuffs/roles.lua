--[[
    PaladinBuffs - roles.lua
    Определение роли сопартийца:
      1) ручное фиксирование (/pb override)
      2) роль из кэша поиска подземелий (LFD) - C_LFG.GetRolesForPlayer
      3) определяем по талантам (InspectUnit + подсчёт очков в деревьях)
--]]

local PB = _G.PB
local L = PB.L
PB.Roles = PB.Roles or {}

-- LFG role bits (search queue roles).
local LFG_TANK, LFG_HEALER, LFG_DPS = 1, 2, 4

-- Таблица "класс -> роль по доминирующему талант-табу".
-- Табу нумеруются 1..3 в стандартном порядке класса.
local SPEC_ROLE_BY_CLASS = {
    [1]  = { "dps", "dps", "tank" },     -- Warrior: Arms, Fury, Protection
    [2]  = { "healer", "tank", "dps" },  -- Paladin: Holy, Protection, Retribution
    [3]  = { "dps", "dps", "dps" },      -- Hunter
    [4]  = { "dps", "dps", "dps" },      -- Rogue
    [5]  = { "healer", "healer", "dps" },-- Priest: Discipline, Holy, Shadow
    [6]  = { "tank", "dps", "dps" },     -- Death Knight: Blood, Frost, Unholy
    [7]  = { "dps", "dps", "healer" },   -- Shaman: Elemental, Enhancement, Restoration
    [8]  = { "dps", "dps", "dps" },      -- Mage
    [9]  = { "dps", "dps", "dps" },      -- Warlock
    [10] = { "dps", "dps", "healer" },   -- Druid: Balance, Feral, Restoration
}

-- Кэш талантов членов группы (InspectUnit ограничен по частоте).
local talentCache = {}
local CACHE_TTL = 300 -- 5 минут

-- Доминирующее талант-таб собственного персонажа (нужно для выбора ауры).
function PB.Roles.GetOwnSpec()
    local best, bestTab = 0, nil
    for tab = 1, 3 do
        local points = GetNumTalents(tab) or 0
        if points > best then
            best, bestTab = points, tab
        end
    end
    if bestTab == 1 then
        return "holy"
    elseif bestTab == 2 then
        return "protection"
    elseif bestTab == 3 then
        return "retribution"
    end
    return "unknown"
end

-- Подсчёт очков талантов в трёх талант-табах units (нужно сначала InspectUnit).
function PB.Roles.GetTalentTabs(unit)
    InspectUnit(unit)
    local tabs, ok = {}, true
    for tab = 1, 3 do
        local n = GetNumTalents(tab)
        if n == nil then
            ok = false
            break
        end
        tabs[tab] = n
    end
    return ok and tabs or nil
end

function PB.Roles.Invalidate(name)
    if name then
        talentCache[name] = nil
    else
        talentCache = {}
    end
end

-- Роль по талантам (кэшировано). Возвращает "tank"/"healer"/"dps" или nil.
function PB.Roles.GetTalentRole(unit, name)
    local cached = talentCache[name]
    if cached and cached.expires > GetTime() then
        return cached.role
    end

    local tabs = PB.Roles.GetTalentTabs(unit)
    local role = nil
    if tabs then
        local classID = select(2, UnitClass(unit))
        local specRoles = SPEC_ROLE_BY_CLASS[classID]
        local best, bestTab = 0, nil
        for tab, points in pairs(tabs) do
            if points > best then
                best, bestTab = points, tab
            end
        end
        if bestTab and specRoles then
            role = specRoles[bestTab]
        end
    end

    talentCache[name] = {
        expires = GetTime() + CACHE_TTL,
        role = role,
        tabs = tabs,
    }
    return role
end

-- Кастера-ДПС или физ-ДПС (для выбора Might/Wisdom). Только если роль = dps.
function PB.Roles.IsCasterDPS(unit, name)
    local classID = select(2, UnitClass(unit))
    if classID == 5 or classID == 8 or classID == 9 then -- priest / mage / warlock
        return true
    end

    local tabs = nil
    local cached = talentCache[name]
    if cached and cached.expires > GetTime() then
        tabs = cached.tabs
    end
    if not tabs then
        tabs = PB.Roles.GetTalentTabs(unit)
    end
    if not tabs then
        return false
    end

    if classID == 10 then -- druid: Balance (tab 1) dominant -> caster
        local b = tabs[1] or 0
        return b > 0 and b >= (tabs[2] or 0) and b >= (tabs[3] or 0)
    end
    if classID == 7 then -- shaman: Elemental (tab 1) dominant -> caster
        local b = tabs[1] or 0
        return b > 0 and b >= (tabs[2] or 0) and b >= (tabs[3] or 0)
    end
    return false
end

-- Роль из кэша поиска подземелий (LFD) для произвольного игрока.
local function LFGRoleFor(name)
    if type(C_LFG) == "table" and type(C_LFG.GetRolesForPlayer) == "function" then
        local ok, bits = pcall(C_LFG.GetRolesForPlayer, name)
        if ok and type(bits) == "number" and bits > 0 then
            if band(bits, LFG_TANK) ~= 0 then
                return "tank"
            elseif band(bits, LFG_HEALER) ~= 0 then
                return "healer"
            elseif band(bits, LFG_DPS) ~= 0 then
                return "dps"
            end
        end
    end
    return nil
end

-- Собственная роль в кэше LFD.
function PB.Roles.GetOwnLFGRole()
    if type(GetLFGRoles) == "function" then
        local ok, _, isTank, isHealer, isDPS = pcall(GetLFGRoles)
        if ok then
            if isTank then return "tank" end
            if isHealer then return "healer" end
            if isDPS then return "dps" end
        end
    end
    return LFGRoleFor(UnitName("player"))
end

-- Полная проверка роли для члена группы.
function PB.Roles.GetRole(unit, name)
    -- 1. ручное фиксирование
    if PB_Overrides and PB_Overrides[name] and PB_Overrides[name] ~= "none" then
        return PB_Overrides[name]
    end
    -- 2. LFD-роль из поиска подземелий
    local role = LFGRoleFor(name)
    if role then
        return role
    end
    -- 3. по талантам
    return PB.Roles.GetTalentRole(unit, name)
end
