-- HarvesterService.lua (ModuleScript)
-- Сборщики: спавн, автоматический поиск свободного склада,
-- привязка (максимум 3 на склад), добыча tix и отвязка при истощении склада.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local TeamColors = require(ReplicatedStorage:WaitForChild("TeamColors"))
local ResourceConfig = require(ReplicatedStorage:WaitForChild("ResourceConfig"))
local RemoteSetup = require(script.Parent:WaitForChild("RemoteSetup"))
local EconomyService = require(script.Parent:WaitForChild("EconomyService"))
local NodeService = require(script.Parent:WaitForChild("NodeService"))
local Visuals = require(script.Parent:WaitForChild("Visuals"))

local HarvesterService = {}

HarvesterService.Harvesters = {}   -- [model] = data
HarvesterService.Folder = nil

local started = false
local random = Random.new()
local lastHire = {}                -- [userId] = os.clock()
local lastEmptyNotice = {}         -- [userId] = os.clock()

local function makePart(parent, props)
    local p = Instance.new("Part")
    p.Name = props.Name or "Part"
    p.Size = props.Size or Vector3.one
    p.CFrame = props.CFrame or CFrame.new()
    p.Anchored = true
    p.CanCollide = false
    p.CanQuery = false
    p.CanTouch = false
    p.CastShadow = props.CastShadow == true
    p.Material = props.Material or Enum.Material.Metal
    p.Color = props.Color or Color3.fromRGB(90, 90, 100)
    p.Shape = props.Shape or Enum.PartType.Block
    p.Transparency = props.Transparency or 0
    p.TopSurface = Enum.SurfaceType.Smooth
    p.BottomSurface = Enum.SurfaceType.Smooth
    p.Parent = parent

    if props.TeamColorPart then
        p:SetAttribute("TeamColorPart", true)
    end

    return p
end

local function createHarvesterModel(player)
    local color = TeamColors.GetPlayerColor(player)

    local model = Instance.new("Model")
    model.Name = "Harvester"

    local chassis = makePart(model, {
        Name = "Chassis",
        Size = Vector3.new(3.6, 1.1, 4.4),
        CFrame = CFrame.new(),
        Color = Color3.fromRGB(58, 60, 66),
        Material = Enum.Material.DiamondPlate,
    })

    for _, x in ipairs({ -1.85, 1.85 }) do
        makePart(model, {
            Name = "Tread",
            Size = Vector3.new(0.8, 1, 4.8),
            CFrame = CFrame.new(x, -0.1, 0),
            Color = Color3.fromRGB(28, 28, 32),
            Material = Enum.Material.SmoothPlastic,
        })
    end

    makePart(model, {
        Name = "Cab",
        Size = Vector3.new(2, 1.1, 1.8),
        CFrame = CFrame.new(0, 1.05, -0.7),
        Color = Color3.fromRGB(78, 82, 90),
        Material = Enum.Material.Metal,
    })

    makePart(model, {
        Name = "Cargo",
        Size = Vector3.new(2.2, 1.1, 1.6),
        CFrame = CFrame.new(0, 1.05, 1.2),
        Color = Color3.fromRGB(110, 80, 45),
        Material = Enum.Material.WoodPlanks,
    })

    local core = makePart(model, {
        Name = "Core",
        Size = Vector3.new(1.1, 1.1, 1.1),
        CFrame = CFrame.new(0, 2.1, 0.4),
        Color = color,
        Material = Enum.Material.Neon,
        Shape = Enum.PartType.Ball,
        Transparency = 0.05,
        TeamColorPart = true,
    })

    makePart(model, {
        Name = "Antenna",
        Size = Vector3.new(0.16, 2.2, 0.16),
        CFrame = CFrame.new(-1.2, 2.4, -1.4),
        Color = Color3.fromRGB(45, 45, 50),
        Material = Enum.Material.Metal,
    })

    makePart(model, {
        Name = "AntennaTip",
        Size = Vector3.new(0.34, 0.34, 0.34),
        CFrame = CFrame.new(-1.2, 3.55, -1.4),
        Color = color,
        Material = Enum.Material.Neon,
        Shape = Enum.PartType.Ball,
        TeamColorPart = true,
        CastShadow = false,
    })

    local light = Instance.new("PointLight")
    light.Name = "CoreLight"
    light.Color = color
    light.Range = 10
    light.Brightness = 1.2
    light.Shadows = false
    light.Parent = core

    model.PrimaryPart = chassis
    model:SetAttribute("OwnerUserId", player.UserId)
    model:SetAttribute("OwnerName", player.DisplayName)
    model:SetAttribute("OwnerColor", color)
    model:SetAttribute("State", "Unbound")
    model:SetAttribute("BoundNodeId", "")
    model:SetAttribute("GatherPerSecond", ResourceConfig.Harvester.GatherPerSecond)

    return model
end

local function countForPlayer(userId)
    local count = 0
    for _, data in pairs(HarvesterService.Harvesters) do
        if data.ownerUserId == userId then
            count += 1
        end
    end
    return count
end

local function setState(data, state)
    data.state = state
    data.model:SetAttribute("State", state)
end

local function notifyOwner(data, text, color, kind)
    local player = Players:GetPlayerByUserId(data.ownerUserId)
    if player then
        RemoteSetup.NotifyPlayer(player, text, color, kind)
    end
end

local function unbind(data, reason)
    if data.node then
        NodeService.UnbindHarvester(data.node, data.model)
        data.node = nil
    end

    if data.tether then
        Visuals.RemoveTether(data.tether)
        data.tether = nil
    end

    data.model:SetAttribute("BoundNodeId", "")
    setState(data, "Unbound")
    data.nextScan = 0

    if reason == "empty" then
        local now = os.clock()
        if now - (lastEmptyNotice[data.ownerUserId] or 0) > 4 then
            lastEmptyNotice[data.ownerUserId] = now
            notifyOwner(
                data,
                "Склад истощён / Empty — сборщик отвязан и ищет новый склад.",
                Color3.fromRGB(255, 150, 70),
                "empty"
            )
        end
    end
end

local function bind(data, node)
    if NodeService.BindHarvester(node, data.model) then
        data.node = node
        data.model:SetAttribute("BoundNodeId", node.nodeId)
        setState(data, "Working")
        data.tether = Visuals.CreateTether(data.model, node.model, TeamColors.GetPlayerColor(Players:GetPlayerByUserId(data.ownerUserId)))
        data.gatherTimer = 0

        local player = Players:GetPlayerByUserId(data.ownerUserId)
        if player then
            RemoteSetup.NotifyPlayer(
                player,
                string.format("%s привязан к складу (%d/%d).", ResourceConfig.Harvester.DisplayName, node.harvesterCount, ResourceConfig.Warehouse.MaxHarvesters),
                TeamColors.GetPlayerColor(player),
                "harvester"
            )
        end

        return true
    end
    return false
end

local function currentPosition(data)
    return data.model:GetPivot().Position
end

local function moveTowards(data, target, dt)
    local position = currentPosition(data)
    local delta = target - position
    local distance = delta.Magnitude

    if distance < 0.05 then
        return position
    end

    local step = math.min(distance, ResourceConfig.Harvester.Speed * dt)
    local newPosition = position + delta.Unit * step
    local lookTarget = newPosition + delta.Unit

    data.model:PivotTo(CFrame.lookAt(newPosition, lookTarget))
    return newPosition
end

local function findOrbitPosition(data, now)
    local warehousePosition = NodeService.GetWarehousePosition(data.node)
    local angle = data.orbitAngle + now * 0.55
    local radius = ResourceConfig.Harvester.OrbitRadius

    return warehousePosition + Vector3.new(
        math.cos(angle) * radius,
        1.8 + math.sin(now * 2 + data.orbitAngle) * 0.35,
        math.sin(angle) * radius
    )
end

local function idlePosition(data)
    local player = Players:GetPlayerByUserId(data.ownerUserId)
    local character = player and player.Character
    local root = character and character:FindFirstChild("HumanoidRootPart")

    if root then
        return root.Position + Vector3.new(
            math.cos(data.orbitAngle) * 6,
            -1.5 + math.sin(os.clock() * 2 + data.orbitAngle) * 0.35,
            math.sin(data.orbitAngle) * 6
        )
    end

    return currentPosition(data)
end

local function updateOne(data, dt, now)
    local player = Players:GetPlayerByUserId(data.ownerUserId)
    if not player or not data.model.Parent then
        return false
    end

    -- Проверяем, что привязка всё ещё действительна.
    if data.node then
        if not data.node.model.Parent
            or data.node.ownerUserId ~= data.ownerUserId
            or data.node.state ~= "Active"
        then
            unbind(data, data.node.state == "Empty" and "empty" or "lost")
        end
    end

    if not data.node then
        if now >= (data.nextScan or 0) then
            data.nextScan = now + ResourceConfig.Harvester.RescanInterval
            local warehouse = NodeService.FindWarehouseFor(player, currentPosition(data))
            if warehouse then
                bind(data, warehouse)
            else
                setState(data, "NoWarehouse")
            end
        end
    end

    if data.node then
        moveTowards(data, findOrbitPosition(data, now), dt)

        data.gatherTimer += dt
        if data.gatherTimer >= 0.5 then
            local interval = data.gatherTimer
            data.gatherTimer = 0

            local extractionNode = data.node
            local extracted = NodeService.TryExtract(
                extractionNode,
                ResourceConfig.Harvester.GatherPerSecond * interval
            )

            if extracted > 0 then
                EconomyService.AddTix(player, extracted, "Harvester")

                data.pendingShow = (data.pendingShow or 0) + extracted
                data.showTimer = (data.showTimer or 0) + interval
                if data.showTimer >= 2 then
                    RemoteSetup.Get("HarvesterEvent"):FireClient(player, {
                        nodeId = extractionNode.nodeId,
                        amount = data.pendingShow,
                    })
                    data.pendingShow = 0
                    data.showTimer = 0
                end
            end

            -- Склад мог опустеть прямо сейчас; data.node уже обнулён в unbind.
            if not data.node and data.tether then
                Visuals.RemoveTether(data.tether)
                data.tether = nil
            end
        end
    else
        moveTowards(data, idlePosition(data), dt)
    end

    return true
end

-- ============================================================
--  Публичный API
-- ============================================================

function HarvesterService.GetCount(player)
    return player and countForPlayer(player.UserId) or 0
end

function HarvesterService.GetGatherIncome(player)
    if not player then
        return 0
    end

    local count = 0
    for _, data in pairs(HarvesterService.Harvesters) do
        if data.ownerUserId == player.UserId and data.node then
            count += 1
        end
    end

    return count * ResourceConfig.Harvester.GatherPerSecond
end

function HarvesterService.Spawn(player, position, free)
    if not player or not player.Parent then
        return nil
    end

    if not HarvesterService.Folder or not HarvesterService.Folder.Parent then
        local folder = workspace:FindFirstChild("Harvesters")
        if not folder then
            folder = Instance.new("Folder")
            folder.Name = "Harvesters"
            folder.Parent = workspace
        end
        HarvesterService.Folder = folder
    end

    if countForPlayer(player.UserId) >= ResourceConfig.Harvester.MaxPerPlayer then
        RemoteSetup.NotifyPlayer(
            player,
            string.format("Лимит сборщиков: %d.", ResourceConfig.Harvester.MaxPerPlayer),
            Color3.fromRGB(255, 120, 120),
            "warning"
        )
        return nil
    end

    local spawnPosition = position
    if not spawnPosition then
        local character = player.Character
        local root = character and character:FindFirstChild("HumanoidRootPart")
        if root then
            spawnPosition = root.Position
        end
    end
    if not spawnPosition then
        local nodes = NodeService.GetOwnedNodes(player)
        if nodes[1] then
            spawnPosition = NodeService.GetWarehousePosition(nodes[1])
        end
    end
    if not spawnPosition then
        spawnPosition = Vector3.new(0, 12, 0)
    end

    local model = createHarvesterModel(player)
    local angle = random:NextNumber(0, math.pi * 2)
    local offset = Vector3.new(math.cos(angle) * 5, 3, math.sin(angle) * 5)
    model:PivotTo(CFrame.new(spawnPosition + offset) * CFrame.Angles(0, random:NextNumber(0, math.pi * 2), 0))
    model.Parent = HarvesterService.Folder

    local data = {
        model = model,
        ownerUserId = player.UserId,
        ownerName = player.DisplayName,
        node = nil,
        tether = nil,
        state = "Unbound",
        nextScan = 0,
        orbitAngle = angle,
        gatherTimer = 0,
        pendingShow = 0,
        showTimer = 0,
    }

    HarvesterService.Harvesters[model] = data

    Visuals.SetHighlight(model, TeamColors.GetPlayerColor(player))

    RemoteSetup.NotifyPlayer(
        player,
        free and "Получен сборщик. Он сам найдёт ваш склад." or "Сборщик готов к работе.",
        TeamColors.GetPlayerColor(player),
        "harvester"
    )

    return data
end

function HarvesterService.BuildForPlayer(player)
    if not player or not player.Parent then
        return false
    end

    local now = os.clock()
    if now - (lastHire[player.UserId] or 0) < 1 then
        return false
    end
    lastHire[player.UserId] = now

    if countForPlayer(player.UserId) >= ResourceConfig.Harvester.MaxPerPlayer then
        RemoteSetup.NotifyPlayer(
            player,
            string.format("Лимит сборщиков: %d.", ResourceConfig.Harvester.MaxPerPlayer),
            Color3.fromRGB(255, 120, 120),
            "warning"
        )
        return false
    end

    if not EconomyService.TrySpendTix(player, ResourceConfig.Harvester.CostTix) then
        RemoteSetup.NotifyPlayer(
            player,
            string.format("Не хватает Tix: нужно %d.", ResourceConfig.Harvester.CostTix),
            Color3.fromRGB(255, 120, 120),
            "warning"
        )
        return false
    end

    local spawnPosition
    local owned = NodeService.GetOwnedNodes(player)
    for _, node in ipairs(owned) do
        if node.nodeType == "Warehouse" then
            spawnPosition = NodeService.GetWarehousePosition(node)
            break
        end
    end

    local data = HarvesterService.Spawn(player, spawnPosition, false)
    if not data then
        EconomyService.AddTix(player, ResourceConfig.Harvester.CostTix, "Refund")
        return false
    end

    return true
end

function HarvesterService.RemoveModel(model)
    local data = HarvesterService.Harvesters[model]
    if not data then
        return
    end

    if data.node then
        NodeService.UnbindHarvester(data.node, data.model)
        data.node = nil
    end
    if data.tether then
        Visuals.RemoveTether(data.tether)
        data.tether = nil
    end

    HarvesterService.Harvesters[model] = nil
    model:Destroy()
end

function HarvesterService.Start()
    if started then
        return
    end
    started = true

    local folder = workspace:FindFirstChild("Harvesters")
    if folder then
        folder:Destroy()
    end

    folder = Instance.new("Folder")
    folder.Name = "Harvesters"
    folder.Parent = workspace
    HarvesterService.Folder = folder

    -- Свободный сборщик при захвате первого склада: механика сразу видна игроку.
    NodeService.WarehouseCaptured.Event:Connect(function(player, node, isFirstWarehouse)
        if isFirstWarehouse and countForPlayer(player.UserId) == 0 then
            local position = NodeService.GetWarehousePosition(node)
            HarvesterService.Spawn(player, position, true)
        end
    end)

    -- Склад опустел: отвязываем всех его сборщиков.
    NodeService.WarehouseEmptied.Event:Connect(function(model)
        local node = NodeService.GetNode(model)
        if not node then
            return
        end

        for _, data in pairs(HarvesterService.Harvesters) do
            if data.node == node then
                unbind(data, "empty")
            end
        end
    end)

    -- Склад сменил владельца: чужие сборщики отвязываются.
    NodeService.OwnerChanged.Event:Connect(function(model, _, newOwnerUserId)
        local node = NodeService.GetNode(model)
        if not node then
            return
        end

        for _, data in pairs(HarvesterService.Harvesters) do
            if data.node == node and data.ownerUserId ~= newOwnerUserId then
                unbind(data, "lost")
            end
        end
    end)

    Players.PlayerRemoving:Connect(function(player)
        local toRemove = {}
        for model, data in pairs(HarvesterService.Harvesters) do
            if data.ownerUserId == player.UserId then
                table.insert(toRemove, model)
            end
        end
        for _, model in ipairs(toRemove) do
            if model.Parent then
                HarvesterService.RemoveModel(model)
            end
        end
        lastHire[player.UserId] = nil
        lastEmptyNotice[player.UserId] = nil
    end)

    RemoteSetup.Get("BuildHarvester").OnServerEvent:Connect(function(player)
        HarvesterService.BuildForPlayer(player)
    end)

    RunService.Heartbeat:Connect(function(dt)
        local now = os.clock()
        local toRemove = {}

        for _, data in pairs(HarvesterService.Harvesters) do
            if data.model.Parent then
                local ok = updateOne(data, dt, now)
                if not ok then
                    table.insert(toRemove, data)
                end
            else
                table.insert(toRemove, data)
            end
        end

        for _, data in ipairs(toRemove) do
            if data.node then
                NodeService.UnbindHarvester(data.node, data.model)
            end
            if data.tether then
                Visuals.RemoveTether(data.tether)
            end
            HarvesterService.Harvesters[data.model] = nil
            data.model:Destroy()
        end
    end)
end

return HarvesterService
