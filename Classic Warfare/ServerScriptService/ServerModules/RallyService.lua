-- RallyService.lua (ModuleScript)
-- Точка сбора (rally point) для производящих построек.
-- Хранится в атрибуте RallyPoint (Vector3) на модели постройки:
--   * сервер использует её при выпуске юнитов;
--   * клиент рисует флажок и круг ТОЛЬКО для собственных построек,
--     поэтому противник флаг не видит.
-- Круг рисуется цветом команды игрока (TeamColor), а не цветом фракции.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig"))
local RemoteSetup = require(script.Parent:WaitForChild("RemoteSetup"))
local TeamColors = require(ReplicatedStorage:WaitForChild("TeamColors"))

local RallyService = {}

RallyService.Radius = GameConfig.RallyRadius or 55
RallyService.StoredAttribute = "RallyPoint"

local function getCenter(building)
    if not building then
        return nil
    end
    local primary = building.PrimaryPart or building:FindFirstChildWhichIsA("BasePart")
    if primary then
        return primary.Position
    end
    return nil
end

local function isOwnedProducer(player, building)
    if not player or not player.Parent then
        return false, "Игрок не найден."
    end
    if not building or typeof(building) ~= "Instance" or not building:IsA("Model") then
        return false, "Постройка не найдена."
    end
    if not building.Parent or not CollectionService:HasTag(building, "Building") then
        return false, "Это не постройка."
    end
    if building:GetAttribute("OwnerUserId") ~= player.UserId then
        return false, "Это чужая постройка."
    end
    if building:GetAttribute("ProducesUnits") ~= true then
        return false, "Эта постройка не производит юнитов."
    end
    return true
end

-- Прижимает точку к земле, чтобы флажок не висел в воздухе.
local function projectToGround(position, building)
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = { building }
    params.IgnoreWater = true

    local hit = workspace:Raycast(position + Vector3.new(0, 80, 0), Vector3.new(0, -200, 0), params)
    if hit then
        return Vector3.new(position.X, hit.Position.Y + 0.1, position.Z)
    end
    return position
end

function RallyService.Get(building)
    if not building or not building.Parent then
        return nil
    end
    local point = building:GetAttribute(RallyService.StoredAttribute)
    if typeof(point) == "Vector3" then
        return point
    end
    return nil
end

function RallyService.Clear(building)
    if building and building.Parent then
        building:SetAttribute(RallyService.StoredAttribute, nil)
    end
end

-- Возвращает true/false и текст ошибки для уведомления.
function RallyService.Set(player, building, position)
    local ok, reason = isOwnedProducer(player, building)
    if not ok then
        return false, reason
    end

    if typeof(position) ~= "Vector3" then
        return false, "Некорректная точка."
    end

    local center = getCenter(building)
    if not center then
        return false, "У постройки нет центра."
    end

    local flat = Vector3.new(position.X - center.X, 0, position.Z - center.Z).Magnitude
    if flat > RallyService.Radius + 0.5 then
        return false, string.format("Точка сбора слишком далеко (макс. %d м).", math.floor(RallyService.Radius))
    end

    local point = projectToGround(position, building)
    building:SetAttribute(RallyService.StoredAttribute, point)
    building:SetAttribute("RallyRadius", RallyService.Radius)

    return true, point
end

local started = false

function RallyService.Start()
    if started then
        return
    end
    started = true

    local remote = RemoteSetup.Get("SetRallyPoint")

    remote.OnServerEvent:Connect(function(player, building, position)
        if player:GetAttribute("Spectator") == true then
            return
        end

        -- Повторный клик в ту же точку убирает флажок? Нет: ПКМ всегда ставит.
        local ok, result = RallyService.Set(player, building, position)
        if ok then
            RemoteSetup.NotifyPlayer(
                player,
                "Точка сбора установлена.",
                TeamColors.GetPlayerColor(player),
                "rally"
            )
        else
            RemoteSetup.NotifyPlayer(player, result or "Не удалось поставить точку сбора.", Color3.fromRGB(255, 140, 110), "warning")
        end
    end)
end

return RallyService

