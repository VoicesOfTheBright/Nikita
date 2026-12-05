-- NodeService.lua (ModuleScript)
-- Шахты и склады: генерация моделей, захват, пассивный доход,
-- запас tix на складе, регенерация и статус «Истощён/Empty».

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local TweenService = game:GetService("TweenService")

local TeamColors = require(ReplicatedStorage:WaitForChild("TeamColors"))
local ResourceConfig = require(ReplicatedStorage:WaitForChild("ResourceConfig"))
local RemoteSetup = require(script.Parent:WaitForChild("RemoteSetup"))
local EconomyService = require(script.Parent:WaitForChild("EconomyService"))
local TeamService = require(script.Parent:WaitForChild("TeamService"))
local Visuals = require(script.Parent:WaitForChild("Visuals"))

local NodeService = {}

NodeService.Nodes = {}          -- [model] = data
NodeService.ByOwner = {}        -- [userId] = {[model] = data}
NodeService.WarehouseEmptied = Instance.new("BindableEvent")
NodeService.WarehouseRevived = Instance.new("BindableEvent")
NodeService.WarehouseCaptured = Instance.new("BindableEvent")
NodeService.OwnerChanged = Instance.new("BindableEvent")

local initialized = false
local nextNodeNumber = 0
local captureAccumulator = 0
local incomeAccumulator = 0
local regenAccumulator = 0
local random = Random.new()

-- ============================================================
--  Утилиты
-- ============================================================

local function part(parent, props)
    local p = Instance.new("Part")
    p.Name = props.Name or "Part"
    p.Size = props.Size or Vector3.one
    p.CFrame = props.CFrame or CFrame.new()
    p.Anchored = true
    p.CanCollide = props.CanCollide == true
    p.CanQuery = false
    p.CanTouch = false
    p.CastShadow = props.CastShadow ~= false
    p.Material = props.Material or Enum.Material.SmoothPlastic
    p.Color = props.Color or Color3.fromRGB(120, 120, 130)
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

local function makeNodeId(nodeType)
    nextNodeNumber += 1
    return nodeType .. "_" .. nextNodeNumber
end

local function nodeCenter(node)
    if node.model.PrimaryPart then
        return node.model.PrimaryPart.Position + Vector3.new(0, 2, 0)
    end
    return node.model:GetPivot().Position
end

local function setAttribute(model, name, value)
    if model:GetAttribute(name) ~= value then
        model:SetAttribute(name, value)
    end
end

-- Ключ команды: в FFA каждый игрок сам за себя, в Teams союзники объединяются.
local function teamKeyFor(player)
    if not player then
        return nil
    end

    if TeamService.GetMode() == "Teams" then
        return player:GetAttribute("TeamColorName") or ("P_" .. tostring(player.UserId))
    end

    return "P_" .. tostring(player.UserId)
end

-- ============================================================
--  Модели
-- ============================================================

local function buildMineModel(cframe, nodeId, index, parent)
    local model = Instance.new("Model")
    model.Name = "Mine_" .. index

    local base = part(model, {
        Name = "Base",
        Size = Vector3.new(20, 2, 20),
        CFrame = cframe + Vector3.new(0, 1, 0),
        Color = Color3.fromRGB(64, 61, 68),
        Material = Enum.Material.Slate,
        CanCollide = true,
    })

    part(model, {
        Name = "OreFloor",
        Size = Vector3.new(0.7, 15, 15),
        CFrame = cframe + Vector3.new(0, 2.15, 0) * CFrame.Angles(0, 0, math.rad(90)),
        Color = Color3.fromRGB(34, 33, 38),
        Material = Enum.Material.Metal,
        Shape = Enum.PartType.Cylinder,
    })

    -- Светящиеся кристаллы — главный цветовой акцент шахты.
    local crystalPositions = {
        Vector3.new(-5.5, 3.8, -2.5),
        Vector3.new(4.8, 4.6, -3.6),
        Vector3.new(0.6, 5.2, 2.2),
        Vector3.new(-3.2, 4.2, 4.6),
        Vector3.new(6.4, 3.4, 3.2),
    }

    for crystalIndex, offset in ipairs(crystalPositions) do
        local height = 4 + random:NextNumber(0, 3) + (crystalIndex == 3 and 1.5 or 0)
        part(model, {
            Name = "Crystal" .. crystalIndex,
            Size = Vector3.new(1.5, height, 1.5),
            CFrame = cframe * CFrame.new(offset) * CFrame.Angles(
                math.rad(random:NextNumber(-16, 16)),
                math.rad(random:NextNumber(0, 180)),
                math.rad(random:NextNumber(-16, 16))
            ),
            Color = ResourceConfig.Mine.Color,
            Material = Enum.Material.Neon,
            Transparency = 0.08,
            TeamColorPart = true,
            CastShadow = false,
        })
    end

    -- Вход в шахту.
    part(model, {
        Name = "PillarLeft",
        Size = Vector3.new(1.6, 7, 1.6),
        CFrame = cframe * CFrame.new(-5.5, 5.5, 7),
        Color = Color3.fromRGB(48, 44, 50),
        Material = Enum.Material.Concrete,
        CanCollide = true,
    })
    part(model, {
        Name = "PillarRight",
        Size = Vector3.new(1.6, 7, 1.6),
        CFrame = cframe * CFrame.new(5.5, 5.5, 7),
        Color = Color3.fromRGB(48, 44, 50),
        Material = Enum.Material.Concrete,
        CanCollide = true,
    })
    part(model, {
        Name = "Lintel",
        Size = Vector3.new(12.6, 1.4, 1.8),
        CFrame = cframe * CFrame.new(0, 9.2, 7),
        Color = Color3.fromRGB(58, 53, 60),
        Material = Enum.Material.Metal,
        CanCollide = true,
    })

    -- Вагонетка.
    part(model, {
        Name = "OreCart",
        Size = Vector3.new(4.4, 2, 2.6),
        CFrame = cframe * CFrame.new(-7, 2.4, -5.5),
        Color = Color3.fromRGB(120, 78, 45),
        Material = Enum.Material.WoodPlanks,
    })
    for _, x in ipairs({ -8.3, -5.7 }) do
        part(model, {
            Name = "CartWheel",
            Size = Vector3.new(1.5, 1.5, 0.5),
            CFrame = cframe * CFrame.new(x, 1.4, -4.2) * CFrame.Angles(0, math.rad(90), 0),
            Color = Color3.fromRGB(35, 35, 38),
            Material = Enum.Material.Metal,
            Shape = Enum.PartType.Cylinder,
        })
    end

    -- Полотнище цвета владельца.
    local banner = part(model, {
        Name = "Banner",
        Size = Vector3.new(4.2, 2.2, 0.3),
        CFrame = cframe * CFrame.new(0, 5.8, 8.2),
        Color = TeamColors.Neutral.Color,
        Material = Enum.Material.Fabric,
        TeamColorPart = true,
        Transparency = 0.05,
    })

    local ring = part(model, {
        Name = "OwnerRing",
        Size = Vector3.new(0.35, 27, 27),
        CFrame = cframe + Vector3.new(0, 2.25, 0) * CFrame.Angles(0, 0, math.rad(90)),
        Color = TeamColors.Neutral.Color,
        Material = Enum.Material.Neon,
        Shape = Enum.PartType.Cylinder,
        Transparency = 0.45,
        TeamColorPart = true,
        CastShadow = false,
    })

    local light = Instance.new("PointLight")
    light.Name = "CrystalLight"
    light.Color = TeamColors.Neutral.Color
    light.Range = 22
    light.Brightness = 1.6
    light.Shadows = false
    light.Parent = base

    local sparks = Instance.new("ParticleEmitter")
    sparks.Name = "OreSparks"
    sparks.Color = ColorSequence.new(ResourceConfig.Mine.Color)
    sparks.LightEmission = 0.7
    sparks.Size = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0.35),
        NumberSequenceKeypoint.new(1, 0),
    })
    sparks.Lifetime = NumberRange.new(0.8, 1.6)
    sparks.Rate = 5
    sparks.Speed = NumberRange.new(1, 3)
    sparks.SpreadAngle = Vector2.new(35, 35)
    sparks.Transparency = NumberSequence.new(0.1)
    sparks.Parent = base

    model.PrimaryPart = base
    model:SetAttribute("NodeId", nodeId)
    model:SetAttribute("NodeType", "Mine")
    model:SetAttribute("NodeTitle", ResourceConfig.Mine.DisplayName)
    model:SetAttribute("OwnerColor", TeamColors.Neutral.Color)
    model:SetAttribute("OwnerUserId", 0)
    model:SetAttribute("OwnerName", "Нейтральный")
    model:SetAttribute("State", "Neutral")
    model:SetAttribute("CaptureProgress", 0)
    model:SetAttribute("CaptureUserId", 0)
    model:SetAttribute("IncomePerSecond", ResourceConfig.Mine.IncomePerSecond)

    CollectionService:AddTag(model, "ResourceNode")
    CollectionService:AddTag(model, "Mine")
    model.Parent = parent or workspace

    -- Пульсирующая подсветка, чтобы точку было видно издалека.
    task.spawn(function()
        local t = 0
        while model.Parent do
            t += task.wait(0.08)
            light.Brightness = 1.3 + math.sin(t * 2.2) * 0.5
            ring.Transparency = 0.42 + math.sin(t * 1.7) * 0.08
            banner.Transparency = 0.02 + math.sin(t * 1.2) * 0.05
        end
    end)

    return model
end

local function buildWarehouseModel(cframe, nodeId, index, parent)
    local model = Instance.new("Model")
    model.Name = "Warehouse_" .. index

    local base = part(model, {
        Name = "Foundation",
        Size = Vector3.new(22, 1.5, 18),
        CFrame = cframe + Vector3.new(0, 0.75, 0),
        Color = Color3.fromRGB(72, 66, 60),
        Material = Enum.Material.Concrete,
        CanCollide = true,
    })

    part(model, {
        Name = "FloorPlate",
        Size = Vector3.new(20, 0.4, 16),
        CFrame = cframe + Vector3.new(0, 1.55, 0),
        Color = Color3.fromRGB(112, 103, 93),
        Material = Enum.Material.DiamondPlate,
    })

    -- Стены с проёмом спереди.
    part(model, {
        Name = "BackWall",
        Size = Vector3.new(22, 6.5, 1),
        CFrame = cframe * CFrame.new(0, 4.8, -8.5),
        Color = Color3.fromRGB(88, 77, 66),
        Material = Enum.Material.WoodPlanks,
        CanCollide = true,
    })
    part(model, {
        Name = "LeftWall",
        Size = Vector3.new(1, 6.5, 17),
        CFrame = cframe * CFrame.new(-10.5, 4.8, 0),
        Color = Color3.fromRGB(84, 73, 62),
        Material = Enum.Material.WoodPlanks,
        CanCollide = true,
    })
    part(model, {
        Name = "RightWall",
        Size = Vector3.new(1, 6.5, 17),
        CFrame = cframe * CFrame.new(10.5, 4.8, 0),
        Color = Color3.fromRGB(84, 73, 62),
        Material = Enum.Material.WoodPlanks,
        CanCollide = true,
    })
    part(model, {
        Name = "FrontWallLeft",
        Size = Vector3.new(7.5, 6.5, 1),
        CFrame = cframe * CFrame.new(-7.25, 4.8, 8.5),
        Color = Color3.fromRGB(90, 79, 68),
        Material = Enum.Material.WoodPlanks,
        CanCollide = true,
    })
    part(model, {
        Name = "FrontWallRight",
        Size = Vector3.new(7.5, 6.5, 1),
        CFrame = cframe * CFrame.new(7.25, 4.8, 8.5),
        Color = Color3.fromRGB(90, 79, 68),
        Material = Enum.Material.WoodPlanks,
        CanCollide = true,
    })

    part(model, {
        Name = "Roof",
        Size = Vector3.new(24, 1, 20),
        CFrame = cframe * CFrame.new(0, 8.6, 0),
        Color = Color3.fromRGB(52, 48, 46),
        Material = Enum.Material.Metal,
        CanCollide = true,
    })

    -- Светящееся ядро — цвет владельца.
    local core = part(model, {
        Name = "Core",
        Size = Vector3.new(4.4, 4.4, 4.4),
        CFrame = cframe * CFrame.new(0, 4.8, 0),
        Color = TeamColors.Neutral.Color,
        Material = Enum.Material.Neon,
        Shape = Enum.PartType.Ball,
        Transparency = 0.12,
        TeamColorPart = true,
        CastShadow = false,
    })

    local coreLight = Instance.new("PointLight")
    coreLight.Name = "CoreLight"
    coreLight.Color = TeamColors.Neutral.Color
    coreLight.Range = 26
    coreLight.Brightness = 2
    coreLight.Shadows = false
    coreLight.Parent = core

    -- Ящики.
    local cratePositions = {
        { Vector3.new(-7.2, 2.8, -5.2), Vector3.new(3.4, 3.4, 3.4) },
        { Vector3.new(-3.4, 2.8, -6.2), Vector3.new(3, 3, 3) },
        { Vector3.new(-7.4, 5.9, -5.2), Vector3.new(2.6, 2.6, 2.6) },
        { Vector3.new(7.3, 2.6, -5.8), Vector3.new(3.6, 3.2, 3.6) },
    }
    for crateIndex, crate in ipairs(cratePositions) do
        part(model, {
            Name = "Crate" .. crateIndex,
            Size = crate[2],
            CFrame = cframe * CFrame.new(crate[1]) * CFrame.Angles(0, math.rad(random:NextNumber(-12, 12)), 0),
            Color = Color3.fromRGB(132, 92, 52),
            Material = Enum.Material.WoodPlanks,
            CanCollide = true,
        })
    end

    -- Труба и дым.
    part(model, {
        Name = "Chimney",
        Size = Vector3.new(2.2, 7, 2.2),
        CFrame = cframe * CFrame.new(7.8, 11, -6.5),
        Color = Color3.fromRGB(58, 54, 52),
        Material = Enum.Material.Metal,
        CanCollide = true,
    })

    local smoke = Instance.new("ParticleEmitter")
    smoke.Name = "Smoke"
    smoke.Color = ColorSequence.new(Color3.fromRGB(160, 160, 165))
    smoke.Size = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 1.2),
        NumberSequenceKeypoint.new(1, 3.2),
    })
    smoke.Lifetime = NumberRange.new(2.4, 4)
    smoke.Rate = 4
    smoke.Speed = NumberRange.new(1.5, 3)
    smoke.SpreadAngle = Vector2.new(12, 12)
    smoke.Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0.45),
        NumberSequenceKeypoint.new(1, 1),
    })
    smoke.Parent = model.Chimney

    -- Вывеска-полотнище.
    part(model, {
        Name = "Banner",
        Size = Vector3.new(5.4, 2.4, 0.25),
        CFrame = cframe * CFrame.new(0, 6.6, 9.15),
        Color = TeamColors.Neutral.Color,
        Material = Enum.Material.Fabric,
        TeamColorPart = true,
        Transparency = 0.05,
    })

    -- Две неоновые полосы по бокам.
    for _, x in ipairs({ -11.05, 11.05 }) do
        part(model, {
            Name = "NeonStrip",
            Size = Vector3.new(0.25, 6.2, 0.35),
            CFrame = cframe * CFrame.new(x, 4.8, 8.6),
            Color = TeamColors.Neutral.Color,
            Material = Enum.Material.Neon,
            TeamColorPart = true,
            Transparency = 0.1,
            CastShadow = false,
        })
    end

    local ring = part(model, {
        Name = "OwnerRing",
        Size = Vector3.new(0.35, 27, 27),
        CFrame = cframe + Vector3.new(0, 1.75, 0) * CFrame.Angles(0, 0, math.rad(90)),
        Color = TeamColors.Neutral.Color,
        Material = Enum.Material.Neon,
        Shape = Enum.PartType.Cylinder,
        Transparency = 0.45,
        TeamColorPart = true,
        CastShadow = false,
    })

    model.PrimaryPart = base
    model:SetAttribute("NodeId", nodeId)
    model:SetAttribute("NodeType", "Warehouse")
    model:SetAttribute("NodeTitle", ResourceConfig.Warehouse.DisplayName)
    model:SetAttribute("OwnerColor", TeamColors.Neutral.Color)
    model:SetAttribute("OwnerUserId", 0)
    model:SetAttribute("OwnerName", "Нейтральный")
    model:SetAttribute("State", "Neutral")
    model:SetAttribute("CaptureProgress", 0)
    model:SetAttribute("CaptureUserId", 0)
    model:SetAttribute("Tix", ResourceConfig.Warehouse.Capacity)
    model:SetAttribute("Capacity", ResourceConfig.Warehouse.Capacity)
    model:SetAttribute("HarvesterCount", 0)
    model:SetAttribute("MaxHarvesters", ResourceConfig.Warehouse.MaxHarvesters)

    CollectionService:AddTag(model, "ResourceNode")
    CollectionService:AddTag(model, "Warehouse")
    model.Parent = parent or workspace

    task.spawn(function()
        local t = 0
        while model.Parent do
            t += task.wait(0.08)
            coreLight.Brightness = 1.7 + math.sin(t * 2) * 0.5
            ring.Transparency = 0.42 + math.sin(t * 1.5) * 0.08
        end
    end)

    return model
end

-- ============================================================
--  Размещение
-- ============================================================

local function groundPosition(x, z, folder)
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = { folder }
    params.IgnoreWater = true

    local result = workspace:Raycast(Vector3.new(x, 600, z), Vector3.new(0, -1200, 0), params)
    if result then
        return result.Position + Vector3.new(0, 0.05, 0)
    end

    return Vector3.new(x, ResourceConfig.Layout.FallbackHeight or 0, z)
end

local function markerCFrame(marker)
    local position = marker.Position
    local target = Vector3.new(0, position.Y, 0)

    if (position - target).Magnitude < 1 then
        return CFrame.new(position)
    end

    return CFrame.lookAt(position, target)
end

local function createNode(nodeType, cframe, index, parent)
    local nodeId = makeNodeId(nodeType)
    local model

    if nodeType == "Mine" then
        model = buildMineModel(cframe, nodeId, index, parent)
    else
        model = buildWarehouseModel(cframe, nodeId, index, parent)
    end

    local data = {
        model = model,
        nodeId = nodeId,
        nodeType = nodeType,
        config = ResourceConfig.GetNodeConfig(nodeType),
        ownerUserId = nil,
        ownerName = "Нейтральный",
        ownerTeamKey = nil,
        state = "Neutral",
        captureProgress = 0,
        captureUserId = nil,
        harvesters = {},
        harvesterCount = 0,
        pool = (nodeType == "Warehouse") and ResourceConfig.Warehouse.Capacity or 0,
        lastProgressAttribute = -1,
        lastPoolAttribute = -1,
    }

    NodeService.Nodes[model] = data
    return data
end

local function spawnFromMarkers(folder)
    local markerFolder = workspace:FindFirstChild(ResourceConfig.Layout.MarkerFolderName)
    if not markerFolder then
        return false
    end

    local mines, warehouses = {}, {}

    for _, marker in ipairs(markerFolder:GetChildren()) do
        if marker:IsA("BasePart") then
            local nodeType = marker:GetAttribute("NodeType")
            local lowerName = string.lower(marker.Name)
            if nodeType ~= "Mine" and nodeType ~= "Warehouse" then
                if string.find(lowerName, "warehouse") or string.find(lowerName, "склад") then
                    nodeType = "Warehouse"
                elseif string.find(lowerName, "mine") or string.find(lowerName, "шахт") then
                    nodeType = "Mine"
                end
            end

            if nodeType == "Mine" then
                table.insert(mines, marker)
            elseif nodeType == "Warehouse" then
                table.insert(warehouses, marker)
            end
        end
    end

    if #mines == 0 and #warehouses == 0 then
        return false
    end

    for index, marker in ipairs(warehouses) do
        marker.Transparency = 1
        marker.CanCollide = false
        marker.CanQuery = false
        createNode("Warehouse", markerCFrame(marker), index, folder)
    end

    for index, marker in ipairs(mines) do
        marker.Transparency = 1
        marker.CanCollide = false
        marker.CanQuery = false
        createNode("Mine", markerCFrame(marker), index, folder)
    end

    return true
end

local function spawnFromLayout(folder)
    local layout = ResourceConfig.Layout

    for index = 1, layout.WarehouseCount do
        local angle = (index - 1) / layout.WarehouseCount * math.pi * 2
        local x = math.cos(angle) * layout.WarehouseRadius
        local z = math.sin(angle) * layout.WarehouseRadius
        local position = groundPosition(x, z, folder)
        local cframe
        if Vector3.new(x, 0, z).Magnitude < 1 then
            cframe = CFrame.new(position)
        else
            cframe = CFrame.lookAt(position, Vector3.new(0, position.Y, 0))
        end
        createNode("Warehouse", cframe, index, folder)
    end

    for index = 1, layout.MineCount do
        local angle = (index - 1) / layout.MineCount * math.pi * 2 + math.pi / layout.MineCount
        local x = math.cos(angle) * layout.MineRadius
        local z = math.sin(angle) * layout.MineRadius
        local position = groundPosition(x, z, folder)
        local cframe = CFrame.lookAt(position, Vector3.new(0, position.Y, 0))
        createNode("Mine", cframe, index, folder)
    end
end

-- ============================================================
--  Владение и статусы
-- ============================================================

local function updateOwnerIndex(oldUserId, newUserId, node)
    if oldUserId then
        local list = NodeService.ByOwner[oldUserId]
        if list then
            list[node.model] = nil
            if next(list) == nil then
                NodeService.ByOwner[oldUserId] = nil
            end
        end
    end

    if newUserId then
        local list = NodeService.ByOwner[newUserId]
        if not list then
            list = {}
            NodeService.ByOwner[newUserId] = list
        end
        list[node.model] = node
    end
end

local function syncStateAttributes(node)
    local model = node.model
    if node.nodeType == "Warehouse" then
        setAttribute(model, "Tix", math.floor(node.pool + 0.5))
        setAttribute(model, "Capacity", ResourceConfig.Warehouse.Capacity)
        setAttribute(model, "HarvesterCount", node.harvesterCount)
        setAttribute(model, "MaxHarvesters", ResourceConfig.Warehouse.MaxHarvesters)
        setAttribute(model, "State", node.state)
    else
        setAttribute(model, "State", node.ownerUserId and "Active" or "Neutral")
        setAttribute(model, "IncomePerSecond", ResourceConfig.Mine.IncomePerSecond)
    end
end

local function setOwnership(node, player)
    local model = node.model
    local oldUserId = node.ownerUserId
    local newUserId = player and player.UserId or nil
    local color = player and TeamColors.GetPlayerColor(player) or TeamColors.Neutral.Color
    local oldPlayer = oldUserId and Players:GetPlayerByUserId(oldUserId) or nil

    if oldUserId and oldPlayer and oldUserId ~= newUserId then
        RemoteSetup.NotifyPlayer(
            oldPlayer,
            "Вы потеряли: " .. node.config.DisplayName,
            Color3.fromRGB(255, 95, 95),
            "lost"
        )
    end

    node.ownerUserId = newUserId
    node.ownerName = player and player.DisplayName or "Нейтральный"
    node.ownerTeamKey = player and teamKeyFor(player) or nil
    node.captureProgress = 0
    node.captureUserId = nil

    if node.nodeType == "Warehouse" then
        node.state = (node.ownerUserId and node.pool > 0) and "Active" or (node.ownerUserId and "Empty" or "Neutral")
        if node.ownerUserId and node.pool < ResourceConfig.Warehouse.EmptyRecoveryThreshold then
            node.state = "Empty"
        end
    else
        node.state = node.ownerUserId and "Active" or "Neutral"
    end

    updateOwnerIndex(oldUserId, newUserId, node)

    setAttribute(model, "OwnerUserId", newUserId or 0)
    setAttribute(model, "OwnerName", node.ownerName)
    setAttribute(model, "OwnerColor", color)
    setAttribute(model, "CaptureProgress", 0)
    setAttribute(model, "CaptureUserId", 0)
    syncStateAttributes(node)

    for _, descendant in ipairs(model:GetDescendants()) do
        if descendant:IsA("PointLight") then
            descendant.Color = color
        end
    end

    TeamColors.TintModelSmooth(model, color, 0.5)

    if newUserId then
        Visuals.SetHighlight(model, color)
    else
        local highlight = model:FindFirstChild("OwnerHighlight")
        if highlight then
            highlight:Destroy()
        end
    end

    NodeService.OwnerChanged:Fire(model, oldUserId, newUserId)

    if newUserId and player then
        local suffix
        if node.nodeType == "Mine" then
            suffix = string.format("+%d Tix/сек", ResourceConfig.Mine.IncomePerSecond)
        else
            suffix = string.format("Запас: %d Tix", math.floor(node.pool))
        end

        RemoteSetup.NotifyPlayer(
            player,
            string.format("Захвачено: %s (%s)", node.config.DisplayName, suffix),
            color,
            "captured"
        )

        if node.nodeType == "Warehouse" then
            local ownedBefore = 0
            for _, owned in pairs(NodeService.ByOwner[newUserId] or {}) do
                if owned.nodeType == "Warehouse" and owned ~= node then
                    ownedBefore += 1
                end
            end
            NodeService.WarehouseCaptured:Fire(player, node, ownedBefore == 0)
        end
    end
end

local function setWarehouseEmpty(node)
    if node.state == "Empty" then
        return
    end

    node.state = "Empty"
    syncStateAttributes(node)
    NodeService.WarehouseEmptied:Fire(node.model)

    local player = node.ownerUserId and Players:GetPlayerByUserId(node.ownerUserId) or nil
    if player then
        RemoteSetup.NotifyPlayer(
            player,
            string.format("%s истощён / Empty — сборщики отвязаны.", node.config.DisplayName),
            Color3.fromRGB(255, 150, 70),
            "empty"
        )
    end
end

local function reviveWarehouseIfNeeded(node)
    if node.state == "Empty" and node.pool >= ResourceConfig.Warehouse.EmptyRecoveryThreshold then
        node.state = "Active"
        syncStateAttributes(node)
        NodeService.WarehouseRevived:Fire(node.model)

        local player = node.ownerUserId and Players:GetPlayerByUserId(node.ownerUserId) or nil
        if player then
            RemoteSetup.NotifyPlayer(
                player,
                string.format("%s восстановлен и снова принимает сборщиков.", node.config.DisplayName),
                Color3.fromRGB(120, 230, 140),
                "revived"
            )
        end
    end
end

-- ============================================================
--  Захват
-- ============================================================

local function collectPresence(node)
    local scores = {}
    local radius = node.config.CaptureRadius
    local center = nodeCenter(node)

    local function add(player, weight)
        if not player then
            return
        end

        -- В командном режиме союзники складывают силы, а не мешают друг другу.
        local key = teamKeyFor(player)
        local entry = scores[key]
        if not entry then
            entry = { player = player, weight = 0 }
            scores[key] = entry
        end
        entry.weight += weight
    end

    for _, player in ipairs(Players:GetPlayers()) do
        if player:GetAttribute("Spectator") ~= true then
            local character = player.Character
            local root = character and character:FindFirstChild("HumanoidRootPart")
            if root and (root.Position - center).Magnitude <= radius then
                add(player, ResourceConfig.Capture.CommanderWeight)
            end
        end
    end

    for _, unit in ipairs(CollectionService:GetTagged("Unit")) do
        if unit.Parent and unit:GetAttribute("Alive") ~= false then
            local ownerUserId = unit:GetAttribute("OwnerUserId")
            local player = ownerUserId and Players:GetPlayerByUserId(ownerUserId) or nil
            local primary = unit.PrimaryPart or unit:FindFirstChildWhichIsA("BasePart")
            if player and primary and (primary.Position - center).Magnitude <= radius then
                local humanoid = unit:FindFirstChildOfClass("Humanoid")
                if not humanoid or humanoid.Health > 0 then
                    add(player, ResourceConfig.Capture.UnitWeight)
                end
            end
        end
    end

    return scores
end

local function pickLeader(scores)
    local leader, leaderWeight = nil, 0
    local maxCount = 0

    for _, entry in pairs(scores) do
        if entry.weight > leaderWeight then
            leader = entry.player
            leaderWeight = entry.weight
        end
    end

    for _, entry in pairs(scores) do
        if entry.weight == leaderWeight and leaderWeight > 0 then
            maxCount += 1
        end
    end

    if leaderWeight < ResourceConfig.Capture.MinPresence then
        return nil, 0, false
    end

    return leader, leaderWeight, maxCount > 1
end

local function updateCapture(node, dt)
    local scores = collectPresence(node)
    local leader, _, contested = pickLeader(scores)

    if leader and node.ownerUserId and teamKeyFor(leader) == node.ownerTeamKey then
        -- Точка уже наша (или принадлежит союзнику): прогресс не нужен.
        if node.captureProgress ~= 0 then
            node.captureProgress = 0
            node.captureUserId = nil
            setAttribute(node.model, "CaptureProgress", 0)
            setAttribute(node.model, "CaptureUserId", 0)
        end
        return
    end

    if contested then
        node.captureProgress = math.max(0, node.captureProgress - ResourceConfig.Capture.ContestDecayPerSecond * dt)
        if node.captureProgress <= 0 then
            node.captureUserId = nil
        end
    elseif leader then
        if node.captureUserId ~= leader.UserId then
            node.captureUserId = leader.UserId
            node.captureProgress = 0
            RemoteSetup.NotifyPlayer(
                leader,
                "Захват: " .. node.config.DisplayName,
                TeamColors.GetPlayerColor(leader),
                "capturing"
            )
        end

        node.captureProgress = math.min(1, node.captureProgress + dt / math.max(0.1, node.config.CaptureTime))
    else
        node.captureProgress = math.max(0, node.captureProgress - ResourceConfig.Capture.DecayPerSecond * dt)
        if node.captureProgress <= 0 then
            node.captureUserId = nil
        end
    end

    if math.abs(node.captureProgress - node.lastProgressAttribute) >= 0.01 or node.captureProgress == 0 then
        node.lastProgressAttribute = node.captureProgress
        setAttribute(node.model, "CaptureProgress", node.captureProgress)
        setAttribute(node.model, "CaptureUserId", node.captureUserId or 0)
    end

    if node.captureProgress >= 1 and leader then
        local position = nodeCenter(node)
        local color = TeamColors.GetPlayerColor(leader)
        setOwnership(node, leader)
        Visuals.CaptureBurst(position, color)
        Visuals.CapturePillar(position, color)

        RemoteSetup.Get("CaptureEvent"):FireAllClients({
            nodeId = node.nodeId,
            nodeType = node.nodeType,
            ownerUserId = leader.UserId,
            color = color,
        })
    end
end

-- ============================================================
--  Экономика
-- ============================================================

local function updateMineIncome(dt)
    incomeAccumulator += dt
    if incomeAccumulator < 1 then
        return
    end

    local seconds = math.floor(incomeAccumulator)
    incomeAccumulator -= seconds

    for _, node in pairs(NodeService.Nodes) do
        if node.nodeType == "Mine" and node.ownerUserId then
            local player = Players:GetPlayerByUserId(node.ownerUserId)
            if player then
                EconomyService.AddTix(player, ResourceConfig.Mine.IncomePerSecond * seconds, "Mine")
            end
        end
    end
end

local function updateWarehouseRegen(dt)
    regenAccumulator += dt
    if regenAccumulator < 0.5 then
        return
    end

    local elapsed = regenAccumulator
    regenAccumulator = 0
    local perSecond = ResourceConfig.Warehouse.RegenerationPerMinute / 60

    for _, node in pairs(NodeService.Nodes) do
        if node.nodeType == "Warehouse" then
            if node.pool < ResourceConfig.Warehouse.Capacity then
                node.pool = math.min(ResourceConfig.Warehouse.Capacity, node.pool + perSecond * elapsed)
                reviveWarehouseIfNeeded(node)
            end
        end
    end
end

local function flushWarehouseAttributes()
    for _, node in pairs(NodeService.Nodes) do
        if node.nodeType == "Warehouse" then
            local tix = math.floor(node.pool + 0.5)
            if tix ~= node.lastPoolAttribute then
                node.lastPoolAttribute = tix
                setAttribute(node.model, "Tix", tix)
            end
        end
    end
end

-- ============================================================
--  Публичный API
-- ============================================================

function NodeService.GetNode(model)
    if typeof(model) == "Instance" then
        return NodeService.Nodes[model]
    end
    return nil
end

function NodeService.GetNodes()
    local list = {}
    for _, node in pairs(NodeService.Nodes) do
        table.insert(list, node)
    end
    return list
end

function NodeService.GetOwnedNodes(player)
    local list = {}
    if not player then
        return list
    end

    for _, node in pairs(NodeService.ByOwner[player.UserId] or {}) do
        table.insert(list, node)
    end
    return list
end

function NodeService.GetMineIncome(player)
    if not player then
        return 0
    end

    local income = 0
    for _, node in pairs(NodeService.ByOwner[player.UserId] or {}) do
        if node.nodeType == "Mine" then
            income += ResourceConfig.Mine.IncomePerSecond
        end
    end
    return income
end

function NodeService.BindHarvester(nodeOrModel, harvesterModel)
    local node = NodeService.GetNode(nodeOrModel) or nodeOrModel
    if type(node) ~= "table" or not node.model then
        return false
    end
    if node.nodeType ~= "Warehouse" or not harvesterModel or not harvesterModel.Parent then
        return false
    end
    if not node.ownerUserId or node.state == "Empty" or node.state == "Neutral" then
        return false
    end
    if node.ownerUserId ~= harvesterModel:GetAttribute("OwnerUserId") then
        return false
    end
    if node.harvesterCount >= ResourceConfig.Warehouse.MaxHarvesters then
        return false
    end
    if node.harvesters[harvesterModel] then
        return true
    end

    node.harvesters[harvesterModel] = true
    node.harvesterCount = 0
    for _ in pairs(node.harvesters) do
        node.harvesterCount += 1
    end

    syncStateAttributes(node)
    return true
end

function NodeService.UnbindHarvester(nodeOrModel, harvesterModel)
    local node = NodeService.GetNode(nodeOrModel) or nodeOrModel
    if type(node) ~= "table" or not node.model or not node.harvesters then
        return
    end

    if node.harvesters[harvesterModel] then
        node.harvesters[harvesterModel] = nil
        node.harvesterCount = 0
        for _ in pairs(node.harvesters) do
            node.harvesterCount += 1
        end
        syncStateAttributes(node)
    end
end

function NodeService.FindWarehouseFor(player, fromPosition)
    if not player then
        return nil
    end

    local best, bestDistance = nil, math.huge

    for _, node in pairs(NodeService.ByOwner[player.UserId] or {}) do
        if node.nodeType == "Warehouse"
            and node.state == "Active"
            and node.harvesterCount < ResourceConfig.Warehouse.MaxHarvesters
        then
            local distance = fromPosition and (nodeCenter(node) - fromPosition).Magnitude or 0
            if distance < bestDistance then
                best = node
                bestDistance = distance
            end
        end
    end

    return best
end

function NodeService.GetWarehousePosition(node)
    return nodeCenter(node)
end

function NodeService.TryExtract(nodeOrModel, amount)
    local node = NodeService.GetNode(nodeOrModel) or nodeOrModel
    if type(node) ~= "table" or not node.model or node.nodeType ~= "Warehouse" then
        return 0
    end
    if not node.ownerUserId or node.pool <= 0 or node.state == "Empty" then
        return 0
    end

    amount = math.max(0, tonumber(amount) or 0)
    local actual = math.min(amount, node.pool)
    node.pool -= actual

    if node.pool <= 0 then
        node.pool = 0
        setAttribute(node.model, "Tix", 0)
        setWarehouseEmpty(node)
    end

    return actual
end

function NodeService.ReleasePlayer(player)
    local owned = {}
    for _, node in pairs(NodeService.ByOwner[player.UserId] or {}) do
        table.insert(owned, node)
    end

    for _, node in ipairs(owned) do
        setOwnership(node, nil)
    end
    NodeService.ByOwner[player.UserId] = nil
end

function NodeService.Init()
    if initialized then
        return
    end
    initialized = true

    local oldFolder = workspace:FindFirstChild("ResourceNodes")
    if oldFolder then
        oldFolder:Destroy()
    end

    local folder = Instance.new("Folder")
    folder.Name = "ResourceNodes"
    folder:SetAttribute("GeneratedByNodeService", true)
    folder.Parent = workspace

    local usedMarkers = false
    if ResourceConfig.Layout.UseMapMarkers then
        usedMarkers = spawnFromMarkers(folder)
    end

    if not usedMarkers then
        spawnFromLayout(folder)
    end

    for _, node in pairs(NodeService.Nodes) do
        syncStateAttributes(node)
    end

    RunService.Heartbeat:Connect(function(dt)
        captureAccumulator += dt
        if captureAccumulator >= ResourceConfig.Capture.TickInterval then
            local step = captureAccumulator
            captureAccumulator = 0
            for _, node in pairs(NodeService.Nodes) do
                if node.model.Parent then
                    updateCapture(node, step)
                end
            end
        end

        updateMineIncome(dt)
        updateWarehouseRegen(dt)
        flushWarehouseAttributes()
    end)

    Players.PlayerRemoving:Connect(function(player)
        NodeService.ReleasePlayer(player)
    end)
end

return NodeService
