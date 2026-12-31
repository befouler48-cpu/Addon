--[[
    PaladinBuffs - config.lua
    Справочник заклинаний и настройки по умолчанию.

    Все ID заклинаний привязаны к World of Warcraft: Wrath of the Lich King 3.3.5
    и работают независимо от локали клиента (ruRU / enUS).
    Чтобы внести свои правки - редактируйте PB.DEFAULTS ниже или меняйте
    значения в окне настроек (/pb config).
--]]

local PB = _G.PB or {}
_G.PB = PB

-- Сохраняемые переменные (объявлены в .toc)
_G.PB_Config = _G.PB_Config or {}
_G.PB_Overrides = _G.PB_Overrides or {}

-- Справочник заклинаний. Каждый элемент - список ID ranks одного заклинания,
-- от самого низкого до самого высокого rank. Аддон выбирает highest known rank.
PB.SPELLS = {
    -- Благословения (баф на одного игрока, 10 мин)
    blessingKings      = {20217},                                            -- Blessing of Kings
    blessingMight      = {19740, 19834, 19835, 19836, 19837, 19838, 25291, 27140, 48931, 48932}, -- Blessing of Might
    blessingWisdom     = {19742, 19850, 19852, 19853, 19854, 25290, 27142, 48935, 48936},        -- Blessing of Wisdom
    blessingSanctuary  = {20911},                                            -- Blessing of Sanctuary

    -- Ауры (пассивный баф на паладина, действует на сопартийцев в 40 ярдах)
    auraDevotion       = {465, 10290, 643, 10291, 1032, 10292, 10293, 27149, 48942},              -- Devotion Aura
    auraRetribution    = {7294, 10298, 10300, 27150, 54043},                                     -- Retribution Aura
    auraConcentration  = {19746},                                                             -- Concentration Aura
    auraShadowResist   = {19895, 27151, 48943},                                                -- Shadow Resistance Aura
    auraFrostResist    = {19888, 19897, 19898, 27152, 48945},                                   -- Frost Resistance Aura
    auraFireResist     = {19891, 27153, 48947},                                                -- Fire Resistance Aura
    auraCrusader       = {32223},                                                             -- Crusader Aura

    -- Ruka (времённые утилитарные бафы, по умолчанию выключены)
    handSalvation      = {1038},                                            -- Hand of Salvation
    handFreedom        = {1044},                                            -- Hand of Freedom
    handProtection     = {1022, 10278},                                    -- Hand of Protection
    handSacrifice      = {6940},                                            -- Hand of Sacrifice
}

-- Localized names of the spell groups (для интерфейса и сообщений).
PB.SPELL_NAMES = {
    blessingKings      = { en = "Blessing of Kings",      ru = "Благословение монарха" },
    blessingMight      = { en = "Blessing of Might",      ru = "Благословение могущества" },
    blessingWisdom     = { en = "Blessing of Wisdom",     ru = "Благословение мудрости" },
    blessingSanctuary  = { en = "Blessing of Sanctuary",  ru = "Благословение убежища" },
    auraDevotion       = { en = "Devotion Aura",          ru = "Аура преданности" },
    auraRetribution    = { en = "Retribution Aura",       ru = "Аура воздаяния" },
    auraConcentration  = { en = "Concentration Aura",     ru = "Аура концентрации" },
    auraShadowResist   = { en = "Shadow Resistance Aura", ru = "Аура магического сопротивления" },
    auraFrostResist    = { en = "Frost Resistance Aura",  ru = "Аура ледяного сопротивления" },
    auraFireResist     = { en = "Fire Resistance Aura",   ru = "Аура огненного сопротивления" },
    auraCrusader       = { en = "Crusader Aura",          ru = "Аура крестоносца" },
    handSalvation      = { en = "Hand of Salvation",      ru = "Рука спасения" },
    handFreedom        = { en = "Hand of Freedom",         ru = "Рука свободы" },
    handProtection     = { en = "Hand of Protection",      ru = "Рука защиты" },
    handSacrifice      = { en = "Hand of Sacrifice",       ru = "Рука самопожертвования" },
}

-- Настройки по умолчанию. Внести свои правки можно здесь или в /pb config.
PB.DEFAULTS = {
    enabled = true,            -- вообще включен аддон
    showFrame = true,          -- показывать окно со статусом группы
    autoAura = true,           -- автоматически ставить нужную ауру по специализации
    announce = true,           -- announce в чат при наложении бафа
    useCasterLogic = true,     -- для ДПС: заклинания-кастеры (маг/волшебник/жрец) получают Wisdom, физические - Might
    pollInterval = 15,         -- частота проверки ролей и обновления бафов (сек)

    -- Благословение по роли (ключ из PB.SPELLS, 0 = не ставить).
    -- ВАЖНО: один паладин может поставить на игрока только ОДНО благословение,
    -- поэтому на каждого члена группы ставится только одно заданное благословение.
    roleBlessings = {
        tank        = "blessingKings",   -- Танк: Blessing of Kings
        healer      = "blessingWisdom", -- Хилер: Blessing of Wisdom (мана)
        dpsPhysical = "blessingMight",  -- Физический ДПС: Blessing of Might
        dpsCaster   = "blessingWisdom", -- Кастер-ДПС: Blessing of Wisdom
    },

    -- Ruka по роли (0 = не использовать, по умолчанию выключены - утилита, не универсальный баф)
    roleHands = {
        tank  = 0,
        healer = 0,
        dps   = 0,
    },

    -- Аура по специальности самого паладина (ключ из PB.SPELLS, 0 = не трогать)
    auraBySpec = {
        protection = "auraDevotion",      -- Защита: Devotion Aura
        holy       = "auraConcentration", -- Святость: Concentration Aura
        retribution = "auraRetribution",  -- Воздаяние: Retribution Aura
    },
}

-- Ключ группы заклинаний по ID (перебор в обратном порядке ряда ranks).
function PB.GroupOfSpell(id)
    for group, ids in pairs(PB.SPELLS) do
        for _, sid in ipairs(ids) do
            if sid == id then
                return group
            end
        end
    end
    return nil
end

-- Localized name of a spell group key (или ID, если ID найден в справочнике).
function PB.SpellDisplayName(key)
    local group = key
    if type(key) == "number" then
        group = PB.GroupOfSpell(key)
    end
    local name = PB.SPELL_NAMES[group]
    if not name then
        return tostring(key)
    end
    return name[PB.locale] or name.en
end

-- Глубокое слияние defaults в сохраняемую таблицу (заполняет недостающие ключи).
function PB.MergeDefaults(target, defaults)
    for key, value in pairs(defaults) do
        if type(value) == "table" then
            if type(target[key]) ~= "table" then
                target[key] = {}
            end
            PB.MergeDefaults(target[key], value)
        elseif target[key] == nil then
            target[key] = value
        end
    end
    return target
end

-- Глубокая копия таблицы.
function PB.DeepCopy(src)
    if type(src) ~= "table" then
        return src
    end
    local out = {}
    for k, v in pairs(src) do
        out[k] = PB.DeepCopy(v)
    end
    return out
end

-- Проверка, выучено ли заклинание у паладина (3.3.5: IsSpellKnown возвращает rank).
function PB.IsKnown(id)
    local ok, rank = pcall(IsSpellKnown, id)
    return ok and rank and rank > 0
end

-- Информация о заклинании по ID (название локализацией). Готов к отсутствию API.
function PB.GetSpellInfo(id)
    local ok, info = pcall(GetSpellInfo, id)
    if ok and info and info.name then
        return info
    end
    local name = PB.SpellDisplayName(id)
    if name then
        return { name = name }
    end
    return nil
end

-- Касты заклинания на юнит (с фолбэком на CastSpellByName).
function PB.Cast(unit, id)
    if type(CastSpellByUnitID) == "function" then
        CastSpellByUnitID(unit, id)
    else
        local info = PB.GetSpellInfo(id)
        if info then
            CastSpellByName(info.name, unit)
        end
    end
end

-- Сохранение настроек.
function PB.Save()
    SaveVariables()
end
