-- ProductionService.lua (ModuleScript)
-- Очередь производства в стиле C&C3:
--   * юнит заказывается из боковой панели и списывается сразу;
--   * постройка выпускает юнитов по одному с учётом BuildTime;
--   * после выпуска юнит идёт к точке сбора постройки (RallyPoint).
-- Запускается из UnitService: ProductionService.Start(UnitServiceHost).

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig"))
local UnitTypes = require(ReplicatedStorage:WaitForChild("UnitTypes"))
local Progression = require(ReplicatedStorage:WaitForChild("Progression"))
local RemoteSetup = require(script.Parent:WaitForChild("RemoteSetup"))
local EconomyService = require(script.Parent:WaitForChild("EconomyService"))

local ProductionService = {}

local queues = {}            -- [buildingModel] = { ownerUserId = n, entries = {...} }
local lastEnqueue = {}       -- [userId] = os.clock()
local nextEntryId = 0
local host = nil
local nextPublish = 0

local MAX_QUEUE = GameConfig.BuildQueuePerBuilding or 5

local function parseCanTrain(building)
    local result = {}
    local raw = building:GetAttribute("CanTrain")
    if type(raw) ~= "string" then
        return result
    end
    for token in string.gmatch(raw, "[^,]+") do
        result[token] = true
    end
    return result
end

local function isProducerOf(player, building, unitName)
    if not building or not building.Parent then
        return false
    end
    if typeof(building) ~= "Instance" or not building:IsA("Model") then
        return false
    end
    if not CollectionService:HasTag(building, "Building") then
        return false
    end
    if building:GetAttribute("OwnerUserId") ~= player.UserId then
        return false
    end
    if building:GetAttribute("ProducesUnits") ~= true then
        return false
    end
    return parseCanTrain(building)[unitName] == true
end

local function queueSize(building)
    local q = queues[building]
    return q and #q.entries or 0
end

local function countQueued(player, unitName)
    local count = 0
    for _, q in pairs(queues) do
        if q.ownerUserId == player.UserId then
            for _, entry in ipairs(q.entries) do
                if entry.unitName == unitName then
                    count += 1
                end
            end
        end
    end
    return count
end

-- Ищем постройку, которая умеет производить этого юнита.
-- Если игрок выбрал подходящую постройку — используем её,
-- иначе берём самую свободную очередь.
local function findProducer(player, unitName, requested)
    if requested and isProducerOf(player, requested, unitName) then
        return requested
    end

    local best, bestCount = nil, math.huge
    for _, building in ipairs(CollectionService:GetTagged("Building")) do
        if isProducerOf(player, building, unitName) then
            local count = queueSize(building)
            if count < bestCount then
                best = building
                bestCount = count
            end
        end
    end
    return best
end

local function buildPayload(player, now)
    local payload = {}

    for building, q in pairs(queues) do
        if q.ownerUserId == player.UserId and building.Parent and #q.entries > 0 then
            for index, entry in ipairs(q.entries) do
                table.insert(payload, {
                    id = entry.id,
                    building = building,
                    unitName = entry.unitName,
                    displayName = entry.data.Name,
                    category = entry.data.Category,
                    duration = entry.duration,
                    remaining = math.max(0, entry.finishesAt - now),
                    active = (index == 1),
                    index = index,
                    cost = entry.data.Cost and entry.data.Cost.Tix or 0,
                })
            end
        end
    end

    table.sort(payload, function(a, b)
        if a.building == b.building then
            return a.index < b.index
        end
        return a.building.Name < b.building.Name
    end)

    return payload
end

local function publishAll(now)
    now = now or os.clock()
    local remote = RemoteSetup.Get("ProductionUpdate")

    for _, player in ipairs(Players:GetPlayers()) do
        local payload = buildPayload(player, now)
        local previous = player:GetAttribute("ProductionQueueCount") or 0
        if #payload > 0 or previous > 0 then
            player:SetAttribute("ProductionQueueCount", #payload)
            remote:FireClient(player, payload)
        end
    end
end

local function shiftQueueAfterRemoval(q, now)
    local head = q.entries[1]
    if not head then
        return
    end

    if now >= head.finishesAt then
        return
    end

    -- Если сняли голову очереди, следующий юнит стартует сразу:
    -- сдвиг может быть отрицательным (очередь «подтягивается» вперёд).
    local shift = now - head.startedAt

    for _, entry in ipairs(q.entries) do
        entry.startedAt += shift
        entry.finishesAt += shift
    end
end

local function refund(player, cost, reason)
    if not player or not cost then
        return
    end
    local tix = tonumber(cost.Tix) or 0
    if tix > 0 then
        EconomyService.AddTix(player, tix, reason or "refund")
    end
end

local function spawnEntry(entry, building, ownerUserId)
    local owner = Players:GetPlayerByUserId(ownerUserId)
    if not owner or not owner.Parent or not host then
        return
    end

    local data = UnitTypes.Get(entry.unitName)
    if not data then
        return
    end

    local position = building:GetAttribute("SpawnPoint")
    if typeof(position) ~= "Vector3" then
        local primary = building.PrimaryPart
        if not primary then
            return
        end
        position = primary.Position + Vector3.new(0, 0, 6)
    end

    local spread = 2.5
    position += Vector3.new((math.random() - 0.5) * spread, 0, (math.random() - 0.5) * spread)

    local model = host.SpawnUnit(entry.unitName, position, owner)
    if not model then
        return
    end

    model:SetAttribute("ProducedBy", building:GetAttribute("BuildingName") or building.Name)

    local rally = building:GetAttribute("RallyPoint")
    if typeof(rally) == "Vector3" then
        host.SetUnitRally(model, rally)
    end
end

local function clearQueuesForPlayer(player)
    for building, q in pairs(queues) do
        if q.ownerUserId == player.UserId then
            queues[building] = nil
        end
    end
end

function ProductionService.GetQueueCount(building)
    return queueSize(building)
end

function ProductionService.Start(unitServiceHost)
    if host then
        return
    end

    host = unitServiceHost

    -- ========================================================
    --  Заказ юнита
    -- ========================================================
    RemoteSetup.Get("TrainUnit").OnServerEvent:Connect(function(player, unitName, requestedBuilding)
        if type(unitName) ~= "string" then
            return
        end
        if player:GetAttribute("Spectator") == true then
            return
        end

        local now = os.clock()
        if now - (lastEnqueue[player.UserId] or 0) < 0.2 then
            return
        end

        local data = UnitTypes.Get(unitName)
        if not data then
            return
        end

        local faction = player:GetAttribute("Faction")
        if faction and data.Faction ~= faction then
            RemoteSetup.NotifyPlayer(player, "Этот юнит другой фракции.", Color3.fromRGB(255, 130, 100), "warning")
            return
        end

        local unlocked, requirementLabel = Progression.IsUnitUnlocked(player, data)
        if not unlocked then
            RemoteSetup.NotifyPlayer(
                player,
                string.format("«%s» не открыт. Постройте «%s».", data.Name, requirementLabel or "техническое здание"),
                Color3.fromRGB(255, 150, 110),
                "warning"
            )
            return
        end

        if data.Unique then
            local existing = Progression.CountUnits(player, unitName) + countQueued(player, unitName)
            if existing >= 1 then
                RemoteSetup.NotifyPlayer(
                    player,
                    string.format("«%s» может быть только в одном экземпляре.", data.Name),
                    Color3.fromRGB(255, 150, 110),
                    "warning"
                )
                return
            end
        end

        local building = findProducer(player, unitName, requestedBuilding)
        if not building then
            RemoteSetup.NotifyPlayer(
                player,
                string.format("Нет постройки для «%s». Постройте её во вкладке «%s».",
                    data.Name,
                    data.Category == "Aircraft" and "Воздушная техника" or (data.Category == "Vehicle" and "Наземная техника" or "Постройки")),
                Color3.fromRGB(255, 150, 110),
                "warning"
            )
            return
        end

        local q = queues[building]
        if not q then
            q = { ownerUserId = player.UserId, entries = {} }
            queues[building] = q
        end

        if q.ownerUserId ~= player.UserId then
            q.ownerUserId = player.UserId
            q.entries = {}
        end

        if #q.entries >= MAX_QUEUE then
            RemoteSetup.NotifyPlayer(player, "Очередь производства заполнена.", Color3.fromRGB(255, 150, 110), "warning")
            return
        end

        if not EconomyService.TrySpend(player, data.Cost) then
            RemoteSetup.NotifyPlayer(player, "Недостаточно Tix для производства.", Color3.fromRGB(255, 130, 100), "warning")
            return
        end

        lastEnqueue[player.UserId] = now

        nextEntryId += 1
        local duration = math.max(0.5, tonumber(data.BuildTime) or 3)
        local startAt = now
        if #q.entries > 0 then
            startAt = q.entries[#q.entries].finishesAt
        end

        table.insert(q.entries, {
            id = nextEntryId,
            unitName = unitName,
            data = data,
            duration = duration,
            startedAt = startAt,
            finishesAt = startAt + duration,
            cost = data.Cost,
        })

        publishAll(now)
    end)

    -- ========================================================
    --  Отмена производства
    -- ========================================================
    RemoteSetup.Get("CancelProduction").OnServerEvent:Connect(function(player, building, entryId)
        if not building or typeof(building) ~= "Instance" or not building:IsA("Model") then
            return
        end
        if building:GetAttribute("OwnerUserId") ~= player.UserId then
            return
        end

        local q = queues[building]
        if not q then
            return
        end

        local index
        for i, entry in ipairs(q.entries) do
            if entry.id == entryId then
                index = i
                break
            end
        end

        if not index then
            return
        end

        local entry = table.remove(q.entries, index)
        if not entry then
            return
        end

        local now = os.clock()
        if index == 1 then
            shiftQueueAfterRemoval(q, now)
        end

        refund(player, entry.cost, "production_cancel")
        RemoteSetup.NotifyPlayer(
            player,
            string.format("Производство «%s» отменено. Tix возвращены.", entry.data.Name),
            Color3.fromRGB(210, 220, 235),
            "production"
        )
        publishAll(now)
    end)

    -- ========================================================
    --  Тик очередей
    -- ========================================================
    RunService.Heartbeat:Connect(function()
        local now = os.clock()
        local changed = false

        for building, q in pairs(queues) do
            if not building.Parent then
                local owner = Players:GetPlayerByUserId(q.ownerUserId)
                if owner then
                    for _, entry in ipairs(q.entries) do
                        refund(owner, entry.cost, "building_lost")
                    end
                    if #q.entries > 0 then
                        RemoteSetup.NotifyPlayer(
                            owner,
                            "Постройка уничтожена — производство остановлено, Tix возвращены.",
                            Color3.fromRGB(255, 150, 110),
                            "production"
                        )
                    end
                end
                queues[building] = nil
                changed = true
            else
                while q.entries[1] and now >= q.entries[1].finishesAt do
                    local entry = table.remove(q.entries, 1)
                    spawnEntry(entry, building, q.ownerUserId)
                    changed = true
                end
            end
        end

        if changed then
            publishAll(now)
        elseif now >= nextPublish then
            nextPublish = now + 0.5
            publishAll(now)
        end
    end)

    Players.PlayerRemoving:Connect(function(player)
        clearQueuesForPlayer(player)
        lastEnqueue[player.UserId] = nil
    end)
end

return ProductionService
