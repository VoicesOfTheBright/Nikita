-- ResourceConfig.lua
-- Все настройки экономики и точек захвата в одном месте.
-- Меняйте значения здесь, не трогая серверную логику.

local ResourceConfig = {}

ResourceConfig.Currency = "Tix"
ResourceConfig.StartingTix = 350

-- ========== ШАХТА ==========
ResourceConfig.Mine = {
    Name = "Шахта",
    DisplayName = "ШАХТА",
    IncomePerSecond = 10,       -- пассивный доход владельцу
    CaptureTime = 5,            -- секунд непрерывного присутствия
    CaptureRadius = 24,         -- радиус захвата
    Health = 1200,
    Color = Color3.fromRGB(255, 205, 90),
}

-- ========== СКЛАД ==========
ResourceConfig.Warehouse = {
    Name = "Склад",
    DisplayName = "СКЛАД",
    Capacity = 30000,           -- максимум tix внутри
    RegenerationPerMinute = 500,-- пассивное пополнение
    MaxHarvesters = 3,          -- сборщиков на один склад
    CaptureTime = 7,
    CaptureRadius = 24,
    Health = 1500,
    -- Ниже этого порога склад считается «Истощён/Empty».
    -- После восстановления выше порога он снова становится активным.
    EmptyRecoveryThreshold = 500,
    Color = Color3.fromRGB(120, 210, 255),
}

-- ========== СБОРЩИК (HARVESTER) ==========
ResourceConfig.Harvester = {
    Name = "Сборщик",
    DisplayName = "СБОРЩИК",
    CostTix = 200,
    GatherPerSecond = 15,       -- сколько tix/сек выкачивает из склада
    Speed = 18,                 -- скорость перемещения
    MaxPerPlayer = 6,
    RescanInterval = 1.25,      -- как часто ищет свободный склад
    OrbitRadius = 9,            -- на каком расстоянии «работает» у склада
    Health = 300,
}

-- ========== ЗАХВАТ ==========
ResourceConfig.Capture = {
    TickInterval = 0.2,
    CommanderWeight = 2,        -- вес персонажа игрока в зоне
    UnitWeight = 1,             -- вес юнита игрока в зоне
    DecayPerSecond = 0.35,      -- прогресс остывает, если никого нет
    ContestDecayPerSecond = 0.6,-- прогресс остывает при споре
    -- Минимальное присутствие, чтобы захват вообще начался.
    MinPresence = 1,
}

-- ========== РАЗМЕЩЕНИЕ ТОЧЕК ==========
-- Если в workspace есть папка ResourcePoints с частями Mine1/ Warehouse1 и т.п.,
-- точки будут созданы по их позициям. Иначе карта генерируется кольцами.
ResourceConfig.Layout = {
    UseMapMarkers = true,
    MarkerFolderName = "ResourcePoints",
    WarehouseCount = 8,
    MineCount = 8,
    WarehouseRadius = 72,
    MineRadius = 138,
    FallbackHeight = 0,
}

-- ========== ВИЗУАЛ ==========
ResourceConfig.Visuals = {
    NeutralColor = Color3.fromRGB(255, 255, 255),
    CaptureBeamColor = Color3.fromRGB(255, 255, 255),
    IncomePopupCooldown = 1.5,
    TetherThickness = 0.35,
}

function ResourceConfig.GetNodeConfig(nodeType)
    if nodeType == "Mine" then
        return ResourceConfig.Mine
    elseif nodeType == "Warehouse" then
        return ResourceConfig.Warehouse
    end
    return nil
end

return ResourceConfig
