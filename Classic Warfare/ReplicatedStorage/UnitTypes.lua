-- UnitTypes.lua
-- Каталог юнитов. Стоимость указана в Tix — единой валюте матча.
-- Category определяет вкладку боковой панели:
--   "Infantry" — пехота, "Vehicle" — техника, "Aircraft" — авиация,
--   "Super" — эксклюзивный супер-юнит (только 1 экземпляр).
-- Tier — тир юнита (1..4). T1 доступен со старта, T2/T3/T4 требуют
-- определённую постройку (RequiredBuilding).
-- BuildTime — время производства в очереди (секунды).
-- AttackInterval — базовая пауза между атаками.
-- Render — необязательный ID рендера: "rbxassetid://123" или число.

local UnitTypes = {}

-- ============================================================
--  NOOBS: ТИР 1 — доступны со старта
-- ============================================================
UnitTypes.NoobRecruit = {
    Name = "Noob Recruit", Faction = "Noobs", Category = "Infantry", Tier = 1,
    Cost = { Tix = 50 },
    Health = 100, Damage = 12, Range = 2, Speed = 8, BuildTime = 3, AttackInterval = 1.1,
    ModelName = "NoobRecruitModel",
    Description = "Дёшевый боец ближнего боя со стартового штаба.",
    Render = nil,
}

UnitTypes.NoobSlinger = {
    Name = "Noob Slinger", Faction = "Noobs", Category = "Infantry", Tier = 1,
    Cost = { Tix = 100 },
    Health = 70, Damage = 18, Range = 12, Speed = 7, BuildTime = 4, AttackInterval = 1.4,
    ModelName = "NoobSlingerModel",
    Description = "Дальний бой. Слаб в ближнем.",
    Render = nil,
}

-- ============================================================
--  NOOBS: ТИР 2 — открывается Штабом (NoobHQ)
-- ============================================================
UnitTypes.NoobKnight = {
    Name = "Noob Swordsman", Faction = "Noobs", Category = "Infantry", Tier = 2,
    RequiredBuilding = "NoobHQ",
    Cost = { Tix = 160 },
    Health = 180, Damage = 22, Range = 2, Speed = 10, BuildTime = 6, AttackInterval = 1.0,
    ModelName = "NoobKnightModel",
    Description = "Мечник. Улучшение «Второй меч» в Штабе ускоряет его атаку.",
    VisualStyle = "Swordsman",
    Render = nil,
}

UnitTypes.NoobBrute = {
    Name = "Noob Brute", Faction = "Noobs", Category = "Infantry", Tier = 2,
    RequiredBuilding = "NoobHQ",
    Cost = { Tix = 300 },
    Health = 350, Damage = 35, Range = 2, Speed = 6, BuildTime = 10, AttackInterval = 1.4,
    ModelName = "NoobBruteModel",
    Description = "Тяжёлая пехота. Медленный, но живучий.",
    VisualStyle = "Brute",
    Render = nil,
}

UnitTypes.NoobKart = {
    Name = "Noob Kart", Faction = "Noobs", Category = "Vehicle", Tier = 2,
    RequiredBuilding = "NoobHQ",
    Cost = { Tix = 140 },
    Health = 140, Damage = 10, Range = 10, Speed = 14, BuildTime = 5, AttackInterval = 1.0,
    ModelName = "NoobKartModel",
    Description = "Разведывательный карт с лёгким пулемётом.",
    Render = nil,
}

-- ============================================================
--  NOOBS: ТИР 3 — открывается Оружейной (NoobArmory)
-- ============================================================
UnitTypes.NoobSteamTank = {
    Name = "Noob Steam Tank", Faction = "Noobs", Category = "Vehicle", Tier = 3,
    RequiredBuilding = "NoobArmory",
    Cost = { Tix = 360 },
    Health = 520, Damage = 46, Range = 13, Speed = 8, BuildTime = 12, AttackInterval = 1.5,
    ModelName = "NoobSteamTankModel",
    Description = "Основной танк поздней игры. Толстая броня и орудие.",
    Render = nil,
}

UnitTypes.NoobGlider = {
    Name = "Noob Glider", Faction = "Noobs", Category = "Aircraft", Tier = 3,
    RequiredBuilding = "NoobArmory",
    Cost = { Tix = 170 },
    Health = 90, Damage = 14, Range = 12, Speed = 16, BuildTime = 6, AttackInterval = 1.0,
    ModelName = "NoobGliderModel",
    Description = "Быстрый планер-разведчик.",
    Render = nil,
}

UnitTypes.NoobBlimp = {
    Name = "Noob Blimp", Faction = "Noobs", Category = "Aircraft", Tier = 3,
    RequiredBuilding = "NoobArmory",
    Cost = { Tix = 420 },
    Health = 300, Damage = 55, Range = 16, Speed = 5, BuildTime = 15, AttackInterval = 1.8,
    ModelName = "NoobBlimpModel",
    Description = "Медленный дирижабль-бомбардировщик.",
    Render = nil,
}

-- ============================================================
--  NOOBS: ТИР 4 — супер-юнит, открывается Цитаделью (NoobCitadel)
-- ============================================================
UnitTypes.GreatSwordmaster = {
    Name = "Great Swordmaster", Faction = "Noobs", Category = "Super", Tier = 4,
    RequiredBuilding = "NoobCitadel", Unique = true, SuperType = "Swordmaster",
    Cost = { Tix = 1200 },
    Health = 2800, Damage = 90, Range = 5, Speed = 6, BuildTime = 30, AttackInterval = 1.6,
    CleaveRadius = 9, CleaveDamage = 65,
    ModelName = "GreatSwordmasterModel",
    Description = "Гигант в броне с двумя мечами. Огромный запас здоровья и урон по площади.",
    Ability = {
        Id = "Warcry",
        Name = "Боевой клич",
        Description = "Поднимает меч и ускоряет атаку всей пехоты в радиусе 45 м на 8 секунд.",
        Cooldown = 25, Radius = 45, Duration = 8, AttackSpeedMultiplier = 1.45,
        Targeted = false,
    },
    Render = nil,
}

-- ============================================================
--  GUESTS: ТИР 1
-- ============================================================
UnitTypes.GuestRecruit = {
    Name = "Guest Recruit", Faction = "Guests", Category = "Infantry", Tier = 1,
    Cost = { Tix = 50 },
    Health = 90, Damage = 14, Range = 2, Speed = 9, BuildTime = 3, AttackInterval = 1.1,
    ModelName = "GuestRecruitModel",
    Description = "Быстрый дешёвый боец со стартового лагеря.",
    Render = nil,
}

UnitTypes.GuestHunter = {
    Name = "Guest Hunter", Faction = "Guests", Category = "Infantry", Tier = 1,
    Cost = { Tix = 110 },
    Health = 65, Damage = 22, Range = 14, Speed = 8, BuildTime = 4, AttackInterval = 1.4,
    ModelName = "GuestHunterModel",
    Description = "Снайпер дальнего боя.",
    Render = nil,
}

-- ============================================================
--  GUESTS: ТИР 2 — открывается Храмом (GuestTemple)
-- ============================================================
UnitTypes.GuestFanatic = {
    Name = "Guest Fanatic", Faction = "Guests", Category = "Infantry", Tier = 2,
    RequiredBuilding = "GuestTemple",
    Cost = { Tix = 150 },
    Health = 160, Damage = 20, Range = 2, Speed = 10, BuildTime = 5, AttackInterval = 0.9,
    ModelName = "GuestFanaticModel",
    Description = "Фанатик с ножом. Улучшение «Мачете» в Храме добавляет урон и кровотечение.",
    VisualStyle = "Fanatic",
    Render = nil,
}

UnitTypes.GuestWarden = {
    Name = "Guest Warden", Faction = "Guests", Category = "Infantry", Tier = 2,
    RequiredBuilding = "GuestTemple",
    Cost = { Tix = 175 },
    Health = 200, Damage = 24, Range = 2, Speed = 9, BuildTime = 6, AttackInterval = 1.1,
    ModelName = "GuestWardenModel",
    Description = "Страж с тяжёлым клинком.",
    VisualStyle = "Warden",
    Render = nil,
}

UnitTypes.GuestOverseer = {
    Name = "Guest Overseer", Faction = "Guests", Category = "Infantry", Tier = 2,
    RequiredBuilding = "GuestTemple",
    Cost = { Tix = 340 },
    Health = 320, Damage = 40, Range = 3, Speed = 7, BuildTime = 10, AttackInterval = 1.4,
    ModelName = "GuestOverseerModel",
    Description = "Элитная тяжёлая пехота.",
    VisualStyle = "Brute",
    Render = nil,
}

UnitTypes.GuestWagon = {
    Name = "Guest Wagon", Faction = "Guests", Category = "Vehicle", Tier = 2,
    RequiredBuilding = "GuestTemple",
    Cost = { Tix = 145 },
    Health = 130, Damage = 12, Range = 10, Speed = 15, BuildTime = 5, AttackInterval = 1.0,
    ModelName = "GuestWagonModel",
    Description = "Бронированный фургон-разведчик.",
    Render = nil,
}

-- ============================================================
--  GUESTS: ТИР 3 — открывается Ритуальным залом (GuestRitualHall)
-- ============================================================
UnitTypes.GuestIronclad = {
    Name = "Guest Ironclad", Faction = "Guests", Category = "Vehicle", Tier = 3,
    RequiredBuilding = "GuestRitualHall",
    Cost = { Tix = 380 },
    Health = 560, Damage = 50, Range = 14, Speed = 7, BuildTime = 13, AttackInterval = 1.6,
    ModelName = "GuestIroncladModel",
    Description = "Тяжёлый паровой танк Guests.",
    Render = nil,
}

UnitTypes.GuestKite = {
    Name = "Guest Kite", Faction = "Guests", Category = "Aircraft", Tier = 3,
    RequiredBuilding = "GuestRitualHall",
    Cost = { Tix = 175 },
    Health = 85, Damage = 16, Range = 12, Speed = 17, BuildTime = 6, AttackInterval = 1.0,
    ModelName = "GuestKiteModel",
    Description = "Воздушный змей-перехватчик.",
    Render = nil,
}

UnitTypes.GuestZeppelin = {
    Name = "Guest Zeppelin", Faction = "Guests", Category = "Aircraft", Tier = 3,
    RequiredBuilding = "GuestRitualHall",
    Cost = { Tix = 430 },
    Health = 320, Damage = 58, Range = 16, Speed = 4.5, BuildTime = 15, AttackInterval = 1.8,
    ModelName = "GuestZeppelinModel",
    Description = "Тяжёлый дирижабль. Медленный, но мощный.",
    Render = nil,
}

-- ============================================================
--  GUESTS: ТИР 4 — супер-юнит, открывается Бездной (GuestAbyss)
-- ============================================================
UnitTypes.S1X3R = {
    Name = "S1X3R", Faction = "Guests", Category = "Super", Tier = 4,
    RequiredBuilding = "GuestAbyss", Unique = true, SuperType = "S1X3R",
    Cost = { Tix = 1300 },
    Health = 2200, Damage = 140, Range = 7, Speed = 7, BuildTime = 32, AttackInterval = 1.9,
    ModelName = "S1X3RModel",
    Description = "Гигантский демон-робот. Огромный урон по одной цели и ударная волна.",
    Ability = {
        Id = "Leap",
        Name = "Прыжок демона",
        Description = "Круг под курсором. Повторное нажатие — прыжок в область и ударная волна с отбрасыванием.",
        Cooldown = 30, Range = 120, ImpactRadius = 24, Damage = 180, Knockback = 22,
        Duration = 0.8, Targeted = true,
    },
    Render = nil,
}

-- ============================================================
--  Хелперы
-- ============================================================
function UnitTypes.Get(name)
    return UnitTypes[name]
end

function UnitTypes.GetForFaction(factionName)
    local list = {}
    for key, data in pairs(UnitTypes) do
        if type(data) == "table" and data.Faction == factionName then
            list[key] = data
        end
    end
    return list
end

function UnitTypes.GetByCategory(factionName, category)
    local list = {}
    for key, data in pairs(UnitTypes) do
        if type(data) == "table"
            and data.Faction == factionName
            and data.Category == category then
            table.insert(list, { Name = key, Data = data })
        end
    end
    table.sort(list, function(a, b)
        return (a.Data.Cost and a.Data.Cost.Tix or 0) < (b.Data.Cost and b.Data.Cost.Tix or 0)
    end)
    return list
end

function UnitTypes.IsAircraft(name)
    local data = UnitTypes.Get(name)
    return data ~= nil and data.Category == "Aircraft"
end

function UnitTypes.GetTier(name)
    local data = UnitTypes.Get(name)
    return data and data.Tier or 1
end

return UnitTypes
