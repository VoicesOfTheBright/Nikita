-- BuildingTypes.lua
-- Каталог построек в стиле C&C3. Стоимость указана в Tix.
-- Category: "Structures" — база, "Defense" — оборона.
-- CanTrain — юниты, которых производит здание.
-- Upgrades — ID улучшений, которые можно купить в этом здании.
-- RequiresBuilding — какая постройка нужна для возведения этой.
-- Tier — технологический тир здания (для бейджа в интерфейсе).

local BuildingTypes = {}

-- ========== NOOBS: СТАРТОВЫЕ И ПРОИЗВОДСТВЕННЫЕ ==========
BuildingTypes.NoobHut = {
    Name = "Noob Hut", Faction = "Noobs", Category = "Structures",
    Cost = { Tix = 400 },
    Health = 800, Size = Vector3.new(8, 6, 8),
    ModelName = "NoobHutModel",
    CanTrain = { "NoobRecruit", "NoobSlinger" },
    Description = "Стартовый штаб Noobs. Обучает юнитов Т1. Один такой выдан бесплатно.",
    Render = nil,
}

BuildingTypes.NoobBarracks = {
    Name = "Noob Barracks", Faction = "Noobs", Category = "Structures",
    Cost = { Tix = 350 },
    Health = 600, Size = Vector3.new(6, 5, 6),
    ModelName = "NoobBarracksModel",
    CanTrain = { "NoobKnight" },
    Description = "Казармы: обучают мечников (Т2, нужен Штаб).",
    Render = nil,
}

BuildingTypes.NoobRange = {
    Name = "Noob Archery Range", Faction = "Noobs", Category = "Structures",
    Cost = { Tix = 310 },
    Health = 500, Size = Vector3.new(6, 5, 6),
    ModelName = "NoobRangeModel",
    CanTrain = { "NoobSlinger" },
    Description = "Стрельбище: готовит пращников.",
    Render = nil,
}

BuildingTypes.NoobStable = {
    Name = "Noob Stable", Faction = "Noobs", Category = "Structures",
    Cost = { Tix = 430 },
    Health = 550, Size = Vector3.new(6, 5, 6),
    ModelName = "NoobStableModel",
    CanTrain = { "NoobBrute" },
    Description = "Загон для тяжёлой пехоты (Т2).",
    Render = nil,
}

BuildingTypes.NoobWorkshop = {
    Name = "Noob Workshop", Faction = "Noobs", Category = "Structures",
    Cost = { Tix = 500 },
    Health = 700, Size = Vector3.new(7, 5, 7),
    ModelName = "NoobWorkshopModel",
    CanTrain = { "NoobKart", "NoobSteamTank" },
    Description = "Мастерская: карты (Т2) и паровые танки (Т3).",
    Render = nil,
}

BuildingTypes.NoobAerodrome = {
    Name = "Noob Aerodrome", Faction = "Noobs", Category = "Structures",
    Cost = { Tix = 550 },
    Health = 650, Size = Vector3.new(8, 6, 8),
    ModelName = "NoobAerodromeModel",
    CanTrain = { "NoobGlider", "NoobBlimp" },
    Description = "Аэродром: воздушная техника Т3.",
    Render = nil,
}

-- ========== NOOBS: ТЕХНОЛОГИЧЕСКИЕ ЗДАНИЯ ==========
BuildingTypes.NoobHQ = {
    Name = "Штаб", Faction = "Noobs", Category = "Structures", Tier = 2,
    Cost = { Tix = 600 },
    Health = 900, Size = Vector3.new(9, 6, 9),
    ModelName = "NoobHQModel",
    CanTrain = {},
    Upgrades = { "NoobDualSwords" },
    Description = "Открывает юнитов Т2 и улучшение мечников «Второй меч».",
    Render = nil,
}

BuildingTypes.NoobArmory = {
    Name = "Оружейная", Faction = "Noobs", Category = "Structures", Tier = 3,
    Cost = { Tix = 900 },
    Health = 1000, Size = Vector3.new(8, 6, 8),
    ModelName = "NoobArmoryModel",
    CanTrain = {},
    RequiresBuilding = "NoobHQ",
    Upgrades = { "NoobBruteRage" },
    Description = "Открывает юнитов Т3 и улучшение «Боевая ярость» для громил.",
    Render = nil,
}

BuildingTypes.NoobCitadel = {
    Name = "Цитадель", Faction = "Noobs", Category = "Structures", Tier = 4,
    Cost = { Tix = 1400 },
    Health = 1600, Size = Vector3.new(10, 8, 10),
    ModelName = "NoobCitadelModel",
    CanTrain = { "GreatSwordmaster" },
    RequiresBuilding = "NoobArmory",
    Description = "Открывает и производит супер-юнита Great Swordmaster.",
    Render = nil,
}

-- ========== NOOBS: ОБОРОНА ==========
BuildingTypes.NoobTower = {
    Name = "Noob Tower", Faction = "Noobs", Category = "Defense",
    Cost = { Tix = 270 },
    Health = 400, Size = Vector3.new(4, 8, 4),
    ModelName = "NoobTowerModel",
    AttackRange = 16, AttackDamage = 12, AttackInterval = 1.1,
    Description = "Сторожевая башня. Стреляет по ближайшим врагам.",
    Render = nil,
}

BuildingTypes.NoobWall = {
    Name = "Noob Palisade", Faction = "Noobs", Category = "Defense",
    Cost = { Tix = 90 },
    Health = 900, Size = Vector3.new(6, 3, 2),
    ModelName = "NoobWallModel",
    Description = "Частокол: дешёвое прикрытие без оружия.",
    Render = nil,
}

BuildingTypes.NoobFlak = {
    Name = "Noob Flak Tower", Faction = "Noobs", Category = "Defense",
    Cost = { Tix = 320 },
    Health = 380, Size = Vector3.new(4, 6, 4),
    ModelName = "NoobFlakModel",
    AttackRange = 24, AttackDamage = 9, AttackInterval = 0.8,
    AntiAirOnly = true,
    Description = "Зенитка: сбивает только воздушные цели.",
    Render = nil,
}

-- ========== GUESTS: СТАРТОВЫЕ И ПРОИЗВОДСТВЕННЫЕ ==========
BuildingTypes.GuestCamp = {
    Name = "Guest Camp", Faction = "Guests", Category = "Structures",
    Cost = { Tix = 400 },
    Health = 750, Size = Vector3.new(8, 6, 8),
    ModelName = "GuestCampModel",
    CanTrain = { "GuestRecruit", "GuestHunter" },
    Description = "Стартовый лагерь Guests. Обучает юнитов Т1. Один выдан бесплатно.",
    Render = nil,
}

BuildingTypes.GuestBarracks = {
    Name = "Guest Barracks", Faction = "Guests", Category = "Structures",
    Cost = { Tix = 360 },
    Health = 620, Size = Vector3.new(6, 5, 6),
    ModelName = "GuestBarracksModel",
    CanTrain = { "GuestFanatic", "GuestWarden" },
    Description = "Казармы: фанатики и стражи (Т2, нужен Храм).",
    Render = nil,
}

BuildingTypes.GuestForge = {
    Name = "Guest Forge", Faction = "Guests", Category = "Structures",
    Cost = { Tix = 400 },
    Health = 560, Size = Vector3.new(6, 5, 6),
    ModelName = "GuestForgeModel",
    CanTrain = { "GuestHunter" },
    Description = "Кузня: готовит охотников.",
    Render = nil,
}

BuildingTypes.GuestStable = {
    Name = "Guest Stable", Faction = "Guests", Category = "Structures",
    Cost = { Tix = 450 },
    Health = 570, Size = Vector3.new(6, 5, 6),
    ModelName = "GuestStableModel",
    CanTrain = { "GuestOverseer" },
    Description = "Стойла: тяжёлая пехота (Т2).",
    Render = nil,
}

BuildingTypes.GuestFoundry = {
    Name = "Guest Foundry", Faction = "Guests", Category = "Structures",
    Cost = { Tix = 520 },
    Health = 720, Size = Vector3.new(7, 5, 7),
    ModelName = "GuestFoundryModel",
    CanTrain = { "GuestWagon", "GuestIronclad" },
    Description = "Литейный цех: фургоны (Т2) и паровые танки (Т3).",
    Render = nil,
}

BuildingTypes.GuestAerie = {
    Name = "Guest Aerie", Faction = "Guests", Category = "Structures",
    Cost = { Tix = 560 },
    Health = 660, Size = Vector3.new(8, 6, 8),
    ModelName = "GuestAerieModel",
    CanTrain = { "GuestKite", "GuestZeppelin" },
    Description = "Птичник: воздушная техника Т3.",
    Render = nil,
}

-- ========== GUESTS: ТЕХНОЛОГИЧЕСКИЕ ЗДАНИЯ ==========
BuildingTypes.GuestTemple = {
    Name = "Храм", Faction = "Guests", Category = "Structures", Tier = 2,
    Cost = { Tix = 600 },
    Health = 850, Size = Vector3.new(9, 6, 9),
    ModelName = "GuestTempleModel",
    CanTrain = {},
    Upgrades = { "GuestMachete" },
    Description = "Открывает юнитов Т2 и улучшение «Мачете» для фанатиков.",
    Render = nil,
}

BuildingTypes.GuestRitualHall = {
    Name = "Ритуальный зал", Faction = "Guests", Category = "Structures", Tier = 3,
    Cost = { Tix = 900 },
    Health = 950, Size = Vector3.new(8, 6, 8),
    ModelName = "GuestRitualHallModel",
    CanTrain = {},
    RequiresBuilding = "GuestTemple",
    Upgrades = { "GuestIroncladBlood" },
    Description = "Открывает юнитов Т3 и улучшение «Кровавый котёл» для танков.",
    Render = nil,
}

BuildingTypes.GuestAbyss = {
    Name = "Бездна", Faction = "Guests", Category = "Structures", Tier = 4,
    Cost = { Tix = 1400 },
    Health = 1500, Size = Vector3.new(10, 8, 10),
    ModelName = "GuestAbyssModel",
    CanTrain = { "S1X3R" },
    RequiresBuilding = "GuestRitualHall",
    Description = "Открывает и производит супер-юнита S1X3R.",
    Render = nil,
}

-- ========== GUESTS: ОБОРОНА ==========
BuildingTypes.GuestWatchtower = {
    Name = "Guest Watchtower", Faction = "Guests", Category = "Defense",
    Cost = { Tix = 290 },
    Health = 430, Size = Vector3.new(4, 9, 4),
    ModelName = "GuestWatchtowerModel",
    AttackRange = 18, AttackDamage = 14, AttackInterval = 1.1,
    Description = "Дозорная башня. Бьёт наземные и воздушные цели.",
    Render = nil,
}

BuildingTypes.GuestWall = {
    Name = "Guest Barricade", Faction = "Guests", Category = "Defense",
    Cost = { Tix = 90 },
    Health = 950, Size = Vector3.new(6, 3, 2),
    ModelName = "GuestWallModel",
    Description = "Баррикада: прочная и дешёвая.",
    Render = nil,
}

BuildingTypes.GuestFlak = {
    Name = "Guest Flak Nest", Faction = "Guests", Category = "Defense",
    Cost = { Tix = 330 },
    Health = 390, Size = Vector3.new(4, 6, 4),
    ModelName = "GuestFlakModel",
    AttackRange = 24, AttackDamage = 10, AttackInterval = 0.8,
    AntiAirOnly = true,
    Description = "Зенитное гнездо: только против авиации.",
    Render = nil,
}

-- ============================================================
--  Хелперы
-- ============================================================
function BuildingTypes.Get(name)
    return BuildingTypes[name]
end

function BuildingTypes.GetForFaction(factionName)
    local list = {}
    for key, data in pairs(BuildingTypes) do
        if type(data) == "table" and data.Faction == factionName then
            list[key] = data
        end
    end
    return list
end

function BuildingTypes.GetByCategory(factionName, category)
    local list = {}
    for key, data in pairs(BuildingTypes) do
        if type(data) == "table"
            and data.Faction == factionName
            and data.Category == category then
            table.insert(list, { Name = key, Data = data })
        end
    end
    table.sort(list, function(a, b)
        local ta = a.Data.Tier or 1
        local tb = b.Data.Tier or 1
        if ta ~= tb then
            return ta < tb
        end
        return (a.Data.Cost and a.Data.Cost.Tix or 0) < (b.Data.Cost and b.Data.Cost.Tix or 0)
    end)
    return list
end

function BuildingTypes.IsProducer(name)
    local data = BuildingTypes.Get(name)
    return data ~= nil and type(data.CanTrain) == "table" and #data.CanTrain > 0
end

function BuildingTypes.CanProduce(buildingName, unitName)
    local data = BuildingTypes.Get(buildingName)
    if not data or type(data.CanTrain) ~= "table" then
        return false
    end
    for _, candidate in ipairs(data.CanTrain) do
        if candidate == unitName then
            return true
        end
    end
    return false
end

function BuildingTypes.GetProducers(factionName, unitName)
    local producers = {}
    for key, data in pairs(BuildingTypes) do
        if type(data) == "table"
            and data.Faction == factionName
            and BuildingTypes.CanProduce(key, unitName) then
            table.insert(producers, key)
        end
    end
    table.sort(producers)
    return producers
end

function BuildingTypes.GetRequirement(name)
    local data = BuildingTypes.Get(name)
    return data and data.RequiresBuilding or nil
end

function BuildingTypes.GetUpgrades(name)
    local data = BuildingTypes.Get(name)
    return data and data.Upgrades or nil
end

return BuildingTypes
