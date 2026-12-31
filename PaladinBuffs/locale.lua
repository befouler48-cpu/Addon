--[[
    PaladinBuffs - locale.lua
    Lokale strings for the UI and announcements (ruRU / enUS).
--]]

local PB = _G.PB

PB.locale = (GetLocale():sub(1, 2)) == "ru" and "ru" or "en"

local strings = {
    ru = {
        title = "Паладинские бафы",
        -- status frame
        selfLine = "Вы: %s | спец: %s | роль: %s | аура: %s",
        roleTank = "Танк",
        roleHealer = "Хилер",
        roleDps = "ДПС",
        roleUnknown = "?",
        specHoly = "Святость",
        specProtection = "Защита",
        specRetribution = "Воздаяние",
        specUnknown = "?",
        on = "ВКЛ",
        off = "ВЫКЛ",
        buffOk = "OK",
        buffMissing = "—",
        buffNoRole = "н/д",
        notInGroup = "Нет группы",
        -- config frame
        configTitle = "Настройки PaladinBuffs",
        sectionGeneral = "Общие",
        sectionBlessings = "Благословения по роли",
        sectionHands = "Ruka по роли",
        sectionAuras = "Ауры по специализации",
        toggleEnabled = "Включен",
        toggleShowFrame = "Окно статуса",
        toggleAutoAura = "Авто-аура",
        toggleAnnounce = "Анонс в чат",
        toggleCasterLogic = "Кастера-ДПС: Wisdom, физ: Might",
        labelPoll = "Проверка (сек):",
        labelTank = "Танк:",
        labelHealer = "Хилер:",
        labelDpsPhysical = "Физ. ДПС:",
        labelDpsCaster = "Каст. ДПС:",
        labelHandTank = "Танк:",
        labelHandHealer = "Хилер:",
        labelHandDps = "ДПС:",
        labelAuraProtection = "Защита:",
        labelAuraHoly = "Святость:",
        labelAuraRetribution = "Воздаяние:",
        btnReset = "Сбросить настройки",
        btnClose = "Закрыть",
        btnRefresh = "Обновить",
        btnClearOverride = "Сбросить роль",
        -- messages
        loaded = "PaladinBuffs активирован. /pb - команды, /pb config - настройки.",
        applied = "Накладываю %s на %s.",
        disabled = "PaladinBuffs отключён (/pb).",
        overrideSet = "Роль %s зафиксирована как %s.",
        overrideCleared = "Роль для %s сброшена.",
        resetDone = "Настройки сброшены к defaults.",
        wrongUsage = "Неверный формат. /pb help",
        help = {
            "PaladinBuffs - авто-бафы паладина для группы:",
            "  /pb             - открыть/скрыть окно статуса",
            "  /pb config      - окно настроек",
            "  /pb buff        - принудительно обновить бафы сейчас",
            "  /pb override <имя> <tank|healer|dps|none> - зафиксировать роль",
            "  /pb reset       - сбросить настройки",
            "  /pb help        - это справка",
        },
        defaults = "нет",
    },
    en = {
        title = "Paladin Buffs",
        selfLine = "You: %s | spec: %s | role: %s | aura: %s",
        roleTank = "Tank",
        roleHealer = "Healer",
        roleDps = "DPS",
        roleUnknown = "?",
        specHoly = "Holy",
        specProtection = "Protection",
        specRetribution = "Retribution",
        specUnknown = "?",
        on = "ON",
        off = "OFF",
        buffOk = "OK",
        buffMissing = "-",
        buffNoRole = "n/a",
        notInGroup = "No group",
        configTitle = "PaladinBuffs settings",
        sectionGeneral = "General",
        sectionBlessings = "Blessings by role",
        sectionHands = "Hands by role",
        sectionAuras = "Auras by spec",
        toggleEnabled = "Enabled",
        toggleShowFrame = "Status window",
        toggleAutoAura = "Auto aura",
        toggleAnnounce = "Chat announce",
        toggleCasterLogic = "Caster DPS: Wisdom, melee: Might",
        labelPoll = "Check interval (s):",
        labelTank = "Tank:",
        labelHealer = "Healer:",
        labelDpsPhysical = "Melee DPS:",
        labelDpsCaster = "Caster DPS:",
        labelHandTank = "Tank:",
        labelHandHealer = "Healer:",
        labelHandDps = "DPS:",
        labelAuraProtection = "Protection:",
        labelAuraHoly = "Holy:",
        labelAuraRetribution = "Retribution:",
        btnReset = "Reset settings",
        btnClose = "Close",
        btnRefresh = "Refresh",
        btnClearOverride = "Clear role",
        loaded = "PaladinBuffs loaded. /pb for commands, /pb config for settings.",
        applied = "Applying %s to %s.",
        disabled = "PaladinBuffs is disabled (/pb).",
        overrideSet = "Role of %s locked as %s.",
        overrideCleared = "Role override for %s cleared.",
        resetDone = "Settings reset to defaults.",
        wrongUsage = "Wrong format. /pb help",
        help = {
            "PaladinBuffs - automatic paladin buffs for the group:",
            "  /pb             - show/hide status window",
            "  /pb config      - settings window",
            "  /pb buff        - force buff refresh now",
            "  /pb override <name> <tank|healer|dps|none> - lock role",
            "  /pb reset       - reset settings",
            "  /pb help        - this help",
        },
        defaults = "none",
    },
}

-- L("key") -> localized string; unknown keys fall back to English then to the key.
function PB.L(key)
    local table = strings[PB.locale]
    local s = table[key]
    if not s then
        s = strings.en[key]
    end
    return s or key
end
