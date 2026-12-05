-- BuildingService.lua (Script)
-- Размещение построек: экономика, цвет владельца, категории для боковой панели,
-- точка выхода юнитов (SpawnPoint) и радиус точки сбора (RallyRadius).
-- Метка Defense позволяет UnitService вести огонь оборонительных зданий.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local BuildingTypes = require(ReplicatedStorage:WaitForChild("BuildingTypes"))
local TeamColors = require(ReplicatedStorage:WaitForChild("TeamColors"))
local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig"))
local Progression = require(ReplicatedStorage:WaitForChild("Progression"))
local RemoteSetup = require(script.Parent:WaitForChild("ServerModules"):WaitForChild("RemoteSetup"))
local EconomyService = require(script.Parent:WaitForChild("ServerModules"):WaitForChild("EconomyService"))
local Visuals = require(script.Parent:WaitForChild("ServerModules"):WaitForChild("Visuals"))

local placeBuilding = RemoteSetup.Get("PlaceBuilding")

local function makePart(parent, name, size, cframe, color, material, options)
    options = options or {}

    local part = Instance.new("Part")
    part.Name = name
    part.Size = size
    part.CFrame = cframe
    part.Anchored = true
    part.CanCollide = options.CanCollide == true
    part.CanQuery = false
    part.CanTouch = false
    part.CastShadow = options.CastShadow ~= false
    part.Color = color
    part.Material = material or Enum.Material.SmoothPlastic
    part.Transparency = options.Transparency or 0
    part.TopSurface = Enum.SurfaceType.Smooth
    part.BottomSurface = Enum.SurfaceType.Smooth
    part.Parent = parent

    if options.TeamColorPart then
        part:SetAttribute("TeamColorPart", true)
    end

    return part
end

local function groundYAt(position, ignoreList)
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = ignoreList or {}
    params.IgnoreWater = true

    local hit = workspace:Raycast(position + Vector3.new(0, 90, 0), Vector3.new(0, -240, 0), params)
    if hit then
        return hit.Position.Y
    end
    return position.Y
end

local function buildBuildingModel(player, buildingName, data, position)
    local color = TeamColors.GetPlayerColor(player)
    local size = data.Size
    local model = Instance.new("Model")
    model.Name = buildingName

    local isDefense = data.Category == "Defense"
    local wallColor = isDefense and Color3.fromRGB(74, 70, 66) or Color3.fromRGB(126, 118, 106)

    local base = makePart(
        model,
        "Base",
        Vector3.new(size.X + 2, 0.8, size.Z + 2),
        CFrame.new(position.X, position.Y + 0.4, position.Z),
        Color3.fromRGB(92, 88, 82),
        Enum.Material.Concrete,
        { CanCollide = true }
    )

    local body = makePart(
        model,
        "Body",
        Vector3.new(size.X, size.Y - 1, size.Z),
        CFrame.new(position.X, position.Y + 0.8 + (size.Y - 1) / 2, position.Z),
        wallColor,
        isDefense and Enum.Material.Slate or Enum.Material.SmoothPlastic,
        { CanCollide = true }
    )

    makePart(
        model,
        "Roof",
        Vector3.new(size.X + 1.5, 0.8, size.Z + 1.5),
        CFrame.new(position.X, position.Y + size.Y + 0.4, position.Z),
        Color3.fromRGB(64, 60, 62),
        Enum.Material.Slate,
        { CanCollide = true }
    )

    -- Дверь и окна.
    makePart(
        model,
        "Door",
        Vector3.new(2.4, 3.8, 0.3),
        CFrame.new(position.X, position.Y + 2.7, position.Z - size.Z / 2 - 0.16),
        Color3.fromRGB(52, 42, 34),
        Enum.Material.WoodPlanks
    )

    for _, offset in ipairs({ -size.X / 3, size.X / 3 }) do
        makePart(
            model,
            "Window",
            Vector3.new(1.4, 1.4, 0.25),
            CFrame.new(position.X + offset, position.Y + size.Y * 0.55, position.Z - size.Z / 2 - 0.17),
            color,
            Enum.Material.Neon,
            { TeamColorPart = true, Transparency = 0.15, CastShadow = false }
        )
    end

    -- Флаг владельца.
    makePart(
        model,
        "FlagPole",
        Vector3.new(0.25, 7, 0.25),
        CFrame.new(position.X + size.X / 2 + 0.8, position.Y + 4.2, position.Z + size.Z / 2 - 0.8),
        Color3.fromRGB(60, 60, 66),
        Enum.Material.Metal
    )
    local flag = makePart(
        model,
        "Flag",
        Vector3.new(0.2, 2.2, 3.2),
        CFrame.new(position.X + size.X / 2 + 1.1, position.Y + 6.6, position.Z + size.Z / 2 - 2.2),
        color,
        Enum.Material.Fabric,
        { TeamColorPart = true, Transparency = 0.05 }
    )

    local ring = makePart(
        model,
        "OwnerRing",
        Vector3.new(0.3, size.X + 6, size.Z + 6),
        CFrame.new(position.X, position.Y + 0.9, position.Z) * CFrame.Angles(0, 0, math.rad(90)),
        color,
        Enum.Material.Neon,
        {
            TeamColorPart = true,
            Transparency = 0.5,
            CastShadow = false,
        }
    )
    ring.Shape = Enum.PartType.Cylinder

    -- Антенна/ствол для оборонительных зданий, чтобы силуэт отличался.
    if isDefense then
        makePart(
            model,
            "Mast",
            Vector3.new(0.3, math.max(3, size.Y * 0.6), 0.3),
            CFrame.new(position.X, position.Y + size.Y + 1.5, position.Z),
            Color3.fromRGB(58, 60, 66),
            Enum.Material.Metal
        )
        makePart(
            model,
            "Muzzle",
            Vector3.new(0.8, 0.8, 2.4),
            CFrame.new(position.X, position.Y + size.Y * 0.72, position.Z - size.Z / 2 - 0.9),
            color,
            Enum.Material.Metal,
            { TeamColorPart = true }
        )
    end

    local light = Instance.new("PointLight")
    light.Name = "BuildingLight"
    light.Color = color
    light.Range = 18
    light.Brightness = 1.1
    light.Shadows = false
    light.Parent = body

    model.PrimaryPart = body
    model:SetAttribute("BuildingName", buildingName)
    model:SetAttribute("BuildingDisplayName", data.Name)
    model:SetAttribute("Faction", data.Faction)
    model:SetAttribute("Category", data.Category or "Structures")
    model:SetAttribute("Tier", data.Tier or 1)
    model:SetAttribute("TechTier", data.Tier or 0)
    model:SetAttribute("RequiresBuilding", data.RequiresBuilding or "")
    model:SetAttribute("Upgrades", data.Upgrades and table.concat(data.Upgrades, ",") or "")
    model:SetAttribute("OwnerUserId", player.UserId)
    model:SetAttribute("OwnerName", player.DisplayName)
    model:SetAttribute("OwnerColor", color)
    model:SetAttribute("Health", data.Health)
    model:SetAttribute("MaxHealth", data.Health)
    model:SetAttribute("RallyRadius", GameConfig.RallyRadius or 55)

    local canTrain = data.CanTrain or {}
    model:SetAttribute("CanTrain", table.concat(canTrain, ","))
    model:SetAttribute("ProducesUnits", #canTrain > 0)

    if data.AttackRange then
        model:SetAttribute("AttackRange", data.AttackRange)
        model:SetAttribute("AttackDamage", data.AttackDamage or 10)
        model:SetAttribute("AttackInterval", data.AttackInterval or 1.1)
        model:SetAttribute("AntiAirOnly", data.AntiAirOnly == true)
        CollectionService:AddTag(model, "Defense")
    end

    -- Точка выхода юнитов: перед дверью (-Z), на земле.
    local spawnXZ = Vector3.new(position.X, position.Y, position.Z - size.Z / 2 - 4)
    local spawnIgnore = { model }
    if player.Character then
        table.insert(spawnIgnore, player.Character)
    end
    local spawnY = groundYAt(spawnXZ, spawnIgnore)
    local spawnPoint = Vector3.new(spawnXZ.X, spawnY + 0.1, spawnXZ.Z)
    model:SetAttribute("SpawnPoint", spawnPoint)

    local pad = makePart(
        model,
        "SpawnPad",
        Vector3.new(0.15, 3.4, 3.4),
        CFrame.new(spawnPoint.X, spawnPoint.Y + 0.08, spawnPoint.Z) * CFrame.Angles(0, 0, math.rad(90)),
        color,
        Enum.Material.Neon,
        { TeamColorPart = true, Transparency = 0.65, CastShadow = false }
    )
    pad.Shape = Enum.PartType.Cylinder

    local billboard = Instance.new("BillboardGui")
    billboard.Name = "HealthBar"
    billboard.Size = UDim2.fromOffset(110, 34)
    billboard.StudsOffset = Vector3.new(0, size.Y / 2 + 2.2, 0)
    billboard.AlwaysOnTop = true
    billboard.MaxDistance = 90
    billboard.Adornee = body
    billboard.Parent = body

    local title = Instance.new("TextLabel")
    title.Size = UDim2.new(1, 0, 0, 16)
    title.BackgroundTransparency = 1
    title.Text = data.Name
    title.TextColor3 = color
    title.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
    title.TextStrokeTransparency = 0.3
    title.TextScaled = true
    title.Font = Enum.Font.GothamBold
    title.Parent = billboard

    local barBack = Instance.new("Frame")
    barBack.Size = UDim2.new(1, 0, 0, 6)
    barBack.Position = UDim2.new(0, 0, 0, 19)
    barBack.BackgroundColor3 = Color3.fromRGB(20, 20, 24)
    barBack.BorderSizePixel = 0
    barBack.Parent = billboard

    local bar = Instance.new("Frame")
    bar.Name = "Fill"
    bar.Size = UDim2.fromScale(1, 1)
    bar.BackgroundColor3 = color
    bar.BorderSizePixel = 0
    bar.Parent = barBack

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(1, 0)
    corner.Parent = barBack

    model.Parent = workspace
    CollectionService:AddTag(model, "Building")
    Visuals.SetHighlight(model, color)

    return model, flag
end

placeBuilding.OnServerEvent:Connect(function(player, buildingName, position)
    local data = BuildingTypes.Get(buildingName)
    if not data then
        return
    end

    if typeof(position) ~= "Vector3" then
        return
    end

    if player:GetAttribute("Spectator") == true then
        return
    end

    local faction = player:GetAttribute("Faction")
    if faction and data.Faction ~= faction then
        RemoteSetup.NotifyPlayer(player, "Эта постройка другой фракции.", Color3.fromRGB(255, 130, 100), "warning")
        return
    end

    local unlocked, requirementLabel = Progression.IsBuildingUnlocked(player, data)
    if not unlocked then
        RemoteSetup.NotifyPlayer(
            player,
            string.format("Сначала постройте «%s».", requirementLabel or "техническое здание"),
            Color3.fromRGB(255, 150, 110),
            "warning"
        )
        return
    end

    local character = player.Character
    if not character then
        return
    end
    local root = character:FindFirstChild("HumanoidRootPart")
    if not root then
        return
    end

    local range = GameConfig.PlacementRange or 45
    if (root.Position - position).Magnitude > range then
        RemoteSetup.NotifyPlayer(player, "Слишком далеко от персонажа.", Color3.fromRGB(255, 130, 100), "warning")
        return
    end

    if not EconomyService.TrySpend(player, data.Cost) then
        RemoteSetup.NotifyPlayer(player, "Недостаточно ресурсов для постройки.", Color3.fromRGB(255, 130, 100), "warning")
        return
    end

    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = { character }
    params.IgnoreWater = true
    local hit = workspace:Raycast(position + Vector3.new(0, 30, 0), Vector3.new(0, -80, 0), params)
    local groundY = hit and hit.Position.Y or position.Y

    local spawnPosition = Vector3.new(position.X, groundY + 0.05, position.Z)
    local model, flag = buildBuildingModel(player, buildingName, data, spawnPosition)

    local flagBase = flag.CFrame
    task.spawn(function()
        local t = 0
        while model.Parent do
            t += task.wait(0.1)
            if flag.Parent then
                flag.CFrame = flagBase * CFrame.Angles(0, math.sin(t * 2) * 0.18, 0)
            end
        end
    end)

    Visuals.CaptureBurst(spawnPosition, TeamColors.GetPlayerColor(player))
    RemoteSetup.NotifyPlayer(
        player,
        string.format("Построено: %s", data.Name),
        TeamColors.GetPlayerColor(player),
        "building"
    )
end)

-- ============================================================
--  Бесплатный стартовый штаб (T1-юниты доступны со старта)
-- ============================================================
local starterSpawned = {}

local function spawnStarterHQ(player)
    if not GameConfig.SpawnStarterHQ then
        return
    end
    if starterSpawned[player.UserId] then
        return
    end
    if not player.Parent or player:GetAttribute("Spectator") == true then
        return
    end

    local character = player.Character
    if not character then
        local ok = pcall(function()
            character = player.CharacterAdded:Wait()
        end)
        if not ok or not character then
            return
        end
    end

    local root = character:WaitForChild("HumanoidRootPart", 10)
    if not root then
        return
    end

    task.wait(0.7)

    character = player.Character
    root = character and character:FindFirstChild("HumanoidRootPart")
    if not root then
        return
    end

    local faction = player:GetAttribute("Faction") or "Noobs"
    local buildingName = (faction == "Guests") and "GuestCamp" or "NoobHut"
    local data = BuildingTypes.Get(buildingName)
    if not data then
        return
    end

    local distance = GameConfig.StarterHQDistance or 12
    local flat = root.Position + root.CFrame.RightVector * distance

    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = { character }
    params.IgnoreWater = true
    local hit = workspace:Raycast(flat + Vector3.new(0, 80, 0), Vector3.new(0, -200, 0), params)

    local groundY = hit and hit.Position.Y or (root.Position.Y - 2.5)
    local position = Vector3.new(flat.X, groundY + 0.05, flat.Z)

    local model = buildBuildingModel(player, buildingName, data, position)
    if model then
        starterSpawned[player.UserId] = true
        model:SetAttribute("StarterHQ", true)
        RemoteSetup.NotifyPlayer(
            player,
            "Стартовый штаб выдан. Юниты Т1 доступны сразу.",
            TeamColors.GetPlayerColor(player),
            "building"
        )
    end
end

local function bindStarterHQ(player)
    task.spawn(function()
        if not player.Parent then
            return
        end
        spawnStarterHQ(player)
    end)
end

Players.PlayerAdded:Connect(bindStarterHQ)
for _, player in ipairs(Players:GetPlayers()) do
    bindStarterHQ(player)
end
