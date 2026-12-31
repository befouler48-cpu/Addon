--[[
    PaladinBuffs - init.lua
    Основная логика: отслеживание группы, определение ролей,
    наложение благословений/рук/ауры и команды.
--]]

local PB = _G.PB
local L = PB.L

local function C()
    return PB_Config
end

local function roleText(role)
    if role == "tank" then return L("roleTank")
    elseif role == "healer" then return L("roleHealer")
    elseif role == "dps" then return L("roleDps")
    end
    return L("roleUnknown")
end

local function Say(msg, r, g, b)
    DEFAULT_CHAT_FRAME:AddMessage(msg, r or 1, g or 1, b or 1)
end

--==================================================================
-- Core: buffing
--==================================================================

-- Накладывает заклинание из списка ids на юнит (если выучено и бафа ещё нет).
function PB.ApplySpellList(unit, ids, targetName)
    if not ids then
        return false
    end
    for _, id in ipairs(ids) do
        if PB.IsKnown(id) then
            local info = PB.GetSpellInfo(id)
            if info and not UnitIsDeadOrGhost(unit) and not UnitBuff(unit, info.name) then
                PB.Cast(unit, id)
                if C().announce then
                    Say(string.format(L("applied"), info.name, targetName), 1, 0.9, 0)
                end
                return true
            end
        end
    end
    return false
end

-- Благословение + рука для одного члена группы.
function PB.BuffMember(unit)
    local name = UnitName(unit)
    if not name or name == UnitName("player") then
        return
    end
    local role, blessingKey = PB.GetBlessingKeyFor(unit, name)
    if not role then
        return
    end

    local cfg = C()
    if blessingKey and blessingKey ~= 0 then
        PB.ApplySpellList(unit, PB.SPELLS[blessingKey], name)
    end

    local handKey = cfg.roleHands[role]
    if handKey and handKey ~= 0 then
        PB.ApplySpellList(unit, PB.SPELLS[handKey], name)
    end
end

-- Проверка, что нужная аура активна (по специализации паладина).
function PB.EnsureAura()
    local cfg = C()
    if not cfg.enabled or not cfg.autoAura then
        return
    end
    if UnitIsDeadOrGhost("player") then
        return
    end
    local inCombat = pcall(InCombat)
    if inCombat and InCombat() then
        return
    end

    local spec = PB.Roles.GetOwnSpec()
    local key = cfg.auraBySpec[spec]
    if not key or key == 0 then
        return
    end
    local ids = PB.SPELLS[key]
    for _, id in ipairs(ids or {}) do
        if PB.IsKnown(id) then
            local info = PB.GetSpellInfo(id)
            if info and not UnitBuff("player", info.name) then
                PB.Cast("player", id)
                return
            end
        end
    end
end

-- Полный прогон группы.
function PB.Update(force)
    local cfg = C()
    if not cfg.enabled then
        PB.UI.RefreshStatus()
        return
    end
    if UnitIsDeadOrGhost("player") then
        PB.UI.RefreshStatus()
        return
    end

    PB.UI.RefreshStatus()

    if IsInGroup() then
        for i = 1, 5 do
            local unit = "PARTY" .. i
            if UnitExists(unit) then
                PB.BuffMember(unit)
            end
        end
    end

    PB.EnsureAura()
end

--==================================================================
-- Polling & events
--==================================================================

local ticker = nil

function PB.StartPolling()
    if ticker then
        ticker:Stop()
        ticker = nil
    end
    local interval = C().pollInterval or 15
    if type(C_Timer) == "table" and type(C_Timer.NewTicker) == "function" then
        ticker = C_Timer.NewTicker(interval, PB.Update)
    end
end

local function OnEvent(_, event)
    -- LFD-роли и ручные фиксации не требуют кэша; кэш талантов живёт по TTL,
    -- поэтому сбрасываем его только при изменении состава группы.
    if event == "PLAYER_ENTERING_WORLD" or event == "GROUP_MEMBER_CHANGED"
        or event == "GROUP_SIZE_CHANGED" or event == "GROUP_ROLE_CHANGED" then
        PB.Update()
    end
end

--==================================================================
-- Overrides & commands
--==================================================================

local OVERRIDE_ORDER = { "tank", "healer", "dps", "none" }

function PB.CycleOverride(name)
    local current = PB_Overrides[name]
    local newRole, found = "tank", false
    for i, role in ipairs(OVERRIDE_ORDER) do
        if role == current then
            newRole = OVERRIDE_ORDER[i + 1] or "tank"
            found = true
            break
        end
    end

    if newRole == "none" then
        PB_Overrides[name] = nil
        PB.Roles.Invalidate(name)
        Say(string.format(L("overrideCleared"), name), 1, 0.9, 0)
    else
        PB_Overrides[name] = newRole
        PB.Roles.Invalidate(name)
        Say(string.format(L("overrideSet"), name, roleText(newRole)), 1, 0.9, 0)
    end
    PB.Save()
    PB.Update()
end

function PB.SetOverride(name, role)
    if role == "none" then
        PB_Overrides[name] = nil
        PB.Roles.Invalidate(name)
        Say(string.format(L("overrideCleared"), name), 1, 0.9, 0)
    else
        PB_Overrides[name] = role
        PB.Roles.Invalidate(name)
        Say(string.format(L("overrideSet"), name, role), 1, 0.9, 0)
    end
    PB.Save()
    PB.Update()
end

function PB.ResetConfig()
    PB_Config = PB.DeepCopy(PB.DEFAULTS)
    PB_Overrides = {}
    PB.Roles.Invalidate()
    PB.Save()
    PB.UI.RefreshConfig()
    PB.UI.RefreshStatus()
    PB.StartPolling()
    PB.Update()
    Say(L("resetDone"), 1, 0.9, 0)
end

local function PrintHelp()
    for _, line in ipairs(L("help")) do
        Say(line, 1, 0.9, 0)
    end
end

SLASH_PB1 = "/pb"
SLASH_PB2 = "/paladinbuffs"

SlashCmdList["PB_SLASH"] = function(msg)
    local cmd, rest = msg:match("^(%S+)%s*(.*)$")
    cmd = cmd and cmd:lower()
    if not cmd then
        PB.UI.ShowStatus(not _G.PBStatusFrame or not _G.PBStatusFrame:IsShown())
        return
    end

    if cmd == "help" or cmd == "?" then
        PrintHelp()
    elseif cmd == "config" or cmd == "settings" then
        PB.UI.ToggleConfig()
    elseif cmd == "buff" or cmd == "update" then
        PB.Update(true)
        Say(L("btnRefresh"), 1, 0.9, 0)
    elseif cmd == "reset" then
        PB.ResetConfig()
    elseif cmd == "override" or cmd == "role" then
        local name, role = rest:match("^(%S+)%s*(%S+)%s*$")
        if name and role then
            PB.SetOverride(name, role:lower())
        else
            Say(L("wrongUsage"), 1, 0.9, 0)
        end
    elseif cmd == "toggle" or cmd == "frame" then
        local cfg = C()
        cfg.enabled = not cfg.enabled
        PB.Save()
        PB.Update()
        Say(cfg.enabled and L("toggleEnabled") or L("disabled"), cfg.enabled and 1 or 0.9, cfg.enabled and 0.9 or 0, 0)
    else
        PrintHelp()
    end
end

--==================================================================
-- Bootstrap
--==================================================================

local function OnLogin()
    PB.MergeDefaults(PB_Config, PB.DEFAULTS)
    if type(PB_Overrides) ~= "table" then
        PB_Overrides = {}
    end

    PB.UI.BuildStatus()
    PB.UI.BuildConfig()
    PB.UI.RefreshConfig()

    if C().showFrame then
        PB.UI.ShowStatus(true)
    else
        PB.UI.ShowStatus(false)
    end

    PB.StartPolling()
    PB.Update()
    Say(L("loaded"), 0.4, 0.9, 1)
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:RegisterEvent("GROUP_MEMBER_CHANGED")
frame:RegisterEvent("GROUP_SIZE_CHANGED")
frame:RegisterEvent("GROUP_ROLE_CHANGED")
frame:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGIN" then
        OnLogin()
    else
        OnEvent(nil, event)
    end
end)
