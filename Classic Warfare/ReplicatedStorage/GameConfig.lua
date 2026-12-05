-- GameConfig.lua
local GameConfig = {}

GameConfig.GameName = "Classic Warfare"
GameConfig.MaxPlayersPerMatch = 8          -- до 8 игроков = 8 цветов в FFA
GameConfig.RoomCodeLength = 6
GameConfig.MatchPlaceId = 0                -- замените на Place ID арены

-- Режимы: "FFA" — каждый сам за себя, "Teams" — Noobs против Guests.
GameConfig.DefaultGameMode = "FFA"
GameConfig.GameModes = {
    FFA = {
        Name = "FFA",
        DisplayName = "Каждый сам за себя",
        Description = "У каждого игрока свой уникальный цвет.",
    },
    Teams = {
        Name = "Teams",
        DisplayName = "Команды",
        Description = "Noobs против Guests.",
    },
}

-- Базовые ресурсы (старая экономика построек)
GameConfig.StartingGold = 500
GameConfig.StartingLumber = 300

-- ============================================================
--  RTS-настройки (C&C3-подобный интерфейс)
-- ============================================================
-- Радиус круга точки сбора вокруг выбранной постройки (studs).
GameConfig.RallyRadius = 55
-- Максимальная дистанция установки здания от персонажа (studs).
GameConfig.PlacementRange = 45
-- Сколько юнитов можно поставить в очередь одной постройки.
GameConfig.BuildQueuePerBuilding = 5
-- Полуразмер карты для миникарты (studs от центра).
GameConfig.MapExtent = 420
-- Высота полёта воздушной техники (studs от земли).
GameConfig.AircraftAltitude = 10

-- Бесплатный стартовый штаб (T1-юниты доступны сразу).
GameConfig.SpawnStarterHQ = true
GameConfig.StarterHQDistance = 12

-- Ключи DataStore
GameConfig.RoomStoreName = "ClassicWarfare_Rooms"

function GameConfig.GetGameMode(modeName)
    return GameConfig.GameModes[modeName] or GameConfig.GameModes[GameConfig.DefaultGameMode]
end

return GameConfig
