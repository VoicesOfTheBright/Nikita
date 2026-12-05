-- UpgradeTypes.lua
-- Улучшения юнитов, которые покупаются в технологических зданиях.
-- Эффекты применяются к юнитам на сервере (в т.ч. к уже созданным).
-- Visual — какой визуальный элемент добавить/заменить в модели.

local UpgradeTypes = {}

UpgradeTypes.NoobDualSwords = {
    Name = "Второй меч",
    Faction = "Noobs",
    Building = "NoobHQ",
    TargetUnit = "NoobKnight",
    Cost = { Tix = 300 },
    AttackSpeedMultiplier = 1.4,
    Visual = "SecondSword",
    Description = "Мечники получают второй меч: +40% к скорости атаки.",
}

UpgradeTypes.GuestMachete = {
    Name = "Мачете",
    Faction = "Guests",
    Building = "GuestTemple",
    TargetUnit = "GuestFanatic",
    Cost = { Tix = 300 },
    DamageBonus = 10,
    Bleed = { Damage = 5, Duration = 6, Interval = 1.5 },
    Visual = "Machete",
    Description = "Фанатики меняют нож на мачете: +10 урона и кровотечение на 6 секунд.",
}

UpgradeTypes.NoobBruteRage = {
    Name = "Боевая ярость",
    Faction = "Noobs",
    Building = "NoobArmory",
    TargetUnit = "NoobBrute",
    Cost = { Tix = 450 },
    DamageMultiplier = 1.3,
    AttackSpeedMultiplier = 1.15,
    Visual = "RageAura",
    Description = "Громилы впадают в ярость: +30% урона и +15% скорости атаки.",
}

UpgradeTypes.GuestIroncladBlood = {
    Name = "Кровавый котёл",
    Faction = "Guests",
    Building = "GuestRitualHall",
    TargetUnit = "GuestIronclad",
    Cost = { Tix = 450 },
    DamageMultiplier = 1.25,
    Bleed = { Damage = 8, Duration = 5, Interval = 1.5 },
    Visual = "BloodAura",
    Description = "Паровые танки получают +25% урона и поджигают цель кровотечением.",
}

-- ============================================================
--  Хелперы
-- ============================================================
function UpgradeTypes.Get(id)
    return UpgradeTypes[id]
end

function UpgradeTypes.GetForFaction(factionName)
    local list = {}
    for id, data in pairs(UpgradeTypes) do
        if type(data) == "table" and data.Faction == factionName then
            table.insert(list, { Id = id, Data = data })
        end
    end
    table.sort(list, function(a, b)
        return (a.Data.Cost and a.Data.Cost.Tix or 0) < (b.Data.Cost and b.Data.Cost.Tix or 0)
    end)
    return list
end

function UpgradeTypes.GetForBuilding(buildingName)
    local list = {}
    for id, data in pairs(UpgradeTypes) do
        if type(data) == "table" and data.Building == buildingName then
            table.insert(list, { Id = id, Data = data })
        end
    end
    table.sort(list, function(a, b)
        return (a.Data.Cost and a.Data.Cost.Tix or 0) < (b.Data.Cost and b.Data.Cost.Tix or 0)
    end)
    return list
end

function UpgradeTypes.GetForTargetUnit(unitName)
    local list = {}
    for id, data in pairs(UpgradeTypes) do
        if type(data) == "table" and data.TargetUnit == unitName then
            table.insert(list, { Id = id, Data = data })
        end
    end
    return list
end

return UpgradeTypes
