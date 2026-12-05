-- UnitService.lua (Script)
-- Юниты RTS: тиры, пехота/техника/авиация/супер-юниты, апгрейды, бой,
-- способности супер-юнитов, кровотечение, отбрасывание и выход к точке сбора.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local UnitTypes = require(ReplicatedStorage:WaitForChild("UnitTypes"))
local UpgradeTypes = require(ReplicatedStorage:WaitForChild("UpgradeTypes"))
local TeamColors = require(ReplicatedStorage:WaitForChild("TeamColors"))
local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig"))
local RemoteSetup = require(script.Parent:WaitForChild("ServerModules"):WaitForChild("RemoteSetup"))
local Visuals = require(script.Parent:WaitForChild("ServerModules"):WaitForChild("Visuals"))
local UpgradeService = require(script.Parent:WaitForChild("ServerModules"):WaitForChild("UpgradeService"))
local ProductionService = require(script.Parent:WaitForChild("ServerModules"):WaitForChild("ProductionService"))

local UnitService = {}

local units = {}
local unitsByModel = {}
local defenseClock = {}
local abilityReadyAt = {} -- [userId] = os.clock()

local AIR_ALTITUDE = GameConfig.AircraftAltitude or 10
local AGGRO_RANGE = 34
local GROUND_OFFSET_INFANTRY = 1.95

-- ============================================================
--  Хелперы моделей
-- ============================================================
local function makePart(model, name, size, cframe, color, material, options)
    options = options or {}

    local part = Instance.new("Part")
    part.Name = name
    part.Size = size
    part.CFrame = cframe
    part.Anchored = true
    part.CanCollide = false
    part.CanQuery = false
    part.CanTouch = false
    part.CastShadow = options.CastShadow ~= false
    part.Color = color
    part.Material = material or Enum.Material.SmoothPlastic
    part.Transparency = options.Transparency or 0
    if options.Shape then
        part.Shape = options.Shape
    end
    part.Parent = model

    if options.TeamColorPart then
        part:SetAttribute("TeamColorPart", true)
    end

    return part
end

-- Часть, привязанная к текущей позе модели (для апгрейдов уже созданных юнитов).
local function pivotPart(model, name, size, offset, color, material, rotation, shape)
    local part = Instance.new("Part")
    part.Name = name
    part.Size = size
    part.CFrame = model:GetPivot() * CFrame.new(offset) * (rotation or CFrame.identity)
    part.Anchored = true
    part.CanCollide = false
    part.CanQuery = false
    part.CanTouch = false
    part.CastShadow = false
    part.Color = color
    part.Material = material or Enum.Material.Metal
    if shape then
        part.Shape = shape
    end
    part.Parent = model
    return part
end

local function addHealthBar(model, root, color, height)
    local billboard = Instance.new("BillboardGui")
    billboard.Name = "UnitHealth"
    billboard.Size = UDim2.fromOffset(58, 13)
    billboard.StudsOffset = Vector3.new(0, height, 0)
    billboard.AlwaysOnTop = true
    billboard.MaxDistance = 110
    billboard.Adornee = root
    billboard.Parent = root

    local back = Instance.new("Frame")
    back.Size = UDim2.fromScale(1, 1)
    back.BackgroundColor3 = Color3.fromRGB(25, 25, 30)
    back.BorderSizePixel = 0
    back.Parent = billboard

    local fill = Instance.new("Frame")
    fill.Name = "Fill"
    fill.Size = UDim2.fromScale(1, 1)
    fill.BackgroundColor3 = color
    fill.BorderSizePixel = 0
    fill.Parent = back

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(1, 0)
    corner.Parent = back
end

local function addHumanoid(model, data)
    local humanoid = Instance.new("Humanoid")
    humanoid.MaxHealth = data.Health or 100
    humanoid.Health = data.Health or 100
    humanoid.BreakJointsOnDeath = false
    humanoid.RequiresNeck = false
    humanoid.Parent = model
    return humanoid
end

-- ========== ПЕХОТА ==========
local function buildInfantryModel(model, data, color)
    local root = makePart(model, "HumanoidRootPart", Vector3.new(2, 2, 1), CFrame.new(), color, Enum.Material.SmoothPlastic, {
        Transparency = 1,
        CastShadow = false,
    })

    local brute = data.VisualStyle == "Brute"
    local torsoSize = brute and Vector3.new(2.6, 2.6, 1.4) or Vector3.new(2, 2, 1)
    local armOffset = brute and 1.85 or 1.5
    local armSize = brute and Vector3.new(1.2, 2.4, 1.2) or Vector3.new(1, 2, 1)

    makePart(model, "Torso", torsoSize, CFrame.new(0, 1.2, 0), color, Enum.Material.SmoothPlastic, {
        TeamColorPart = true,
    })
    makePart(model, "Head", Vector3.new(1.2, 1.2, 1.2), CFrame.new(0, 2.8, 0), Color3.fromRGB(255, 220, 170), Enum.Material.SmoothPlastic, {
        TeamColorPart = true,
    })
    makePart(model, "LeftArm", armSize, CFrame.new(-armOffset, 1.2, 0), color, Enum.Material.SmoothPlastic, {
        TeamColorPart = true,
    })
    makePart(model, "RightArm", armSize, CFrame.new(armOffset, 1.2, 0), color, Enum.Material.SmoothPlastic, {
        TeamColorPart = true,
    })
    makePart(model, "LeftLeg", Vector3.new(1, 2, 1), CFrame.new(-0.5, -0.9, 0), Color3.fromRGB(50, 50, 58), Enum.Material.SmoothPlastic)
    makePart(model, "RightLeg", Vector3.new(1, 2, 1), CFrame.new(0.5, -0.9, 0), Color3.fromRGB(50, 50, 58), Enum.Material.SmoothPlastic)

    if data.Range and data.Range > 5 then
        makePart(model, "Bow", Vector3.new(0.2, 2.6, 0.2), CFrame.new(2.1, 1.5, -0.3), Color3.fromRGB(110, 75, 40), Enum.Material.Wood, {
            CastShadow = false,
        })
    elseif data.VisualStyle == "Fanatic" then
        makePart(model, "Knife", Vector3.new(0.12, 1.3, 0.12), CFrame.new(1.9, 1.5, -0.4), Color3.fromRGB(205, 210, 220), Enum.Material.Metal, {
            CastShadow = false,
        })
    else
        local swordSize = data.VisualStyle == "Warden" and Vector3.new(0.22, 3, 0.22) or Vector3.new(0.18, 2.4, 0.18)
        makePart(model, "Sword", swordSize, CFrame.new(1.9, 1.5, -0.4), Color3.fromRGB(190, 195, 205), Enum.Material.Metal, {
            CastShadow = false,
        })
    end

    addHealthBar(model, root, color, 4)
    return root
end

-- ========== НАЗЕМНАЯ ТЕХНИКА ==========
local function buildVehicleModel(model, data, color)
    local root = makePart(model, "HumanoidRootPart", Vector3.new(2, 2, 4), CFrame.new(), color, Enum.Material.SmoothPlastic, {
        Transparency = 1,
        CastShadow = false,
    })

    makePart(model, "Hull", Vector3.new(3.6, 1.3, 5.6), CFrame.new(0, 1.5, 0), color, Enum.Material.Metal, {
        TeamColorPart = true,
    })
    makePart(model, "Skirt", Vector3.new(3.9, 0.7, 5.9), CFrame.new(0, 0.8, 0), Color3.fromRGB(42, 44, 50), Enum.Material.DiamondPlate)

    for _, x in ipairs({ -1.85, 1.85 }) do
        for _, z in ipairs({ -1.8, 1.8 }) do
            makePart(
                model,
                "Wheel",
                Vector3.new(0.7, 1.7, 1.7),
                CFrame.new(x, 0.9, z) * CFrame.Angles(0, 0, math.rad(90)),
                Color3.fromRGB(28, 28, 32),
                Enum.Material.Rubber
            )
        end
    end

    makePart(model, "Turret", Vector3.new(2.2, 1.1, 2.2), CFrame.new(0, 2.4, 0.5), Color3.fromRGB(58, 60, 68), Enum.Material.Metal)
    makePart(model, "Barrel", Vector3.new(0.32, 0.32, 3.2), CFrame.new(0, 2.5, -2.2), Color3.fromRGB(78, 80, 88), Enum.Material.Metal)

    local lamp = makePart(model, "Lamp", Vector3.new(0.6, 0.25, 0.3), CFrame.new(0, 1.9, -2.85), color, Enum.Material.Neon, {
        TeamColorPart = true,
        CastShadow = false,
    })
    lamp.Transparency = 0.1

    addHealthBar(model, root, color, 4.6)
    return root
end

-- ========== ВОЗДУШНАЯ ТЕХНИКА ==========
local function buildAircraftModel(model, data, color)
    local root = makePart(model, "HumanoidRootPart", Vector3.new(2, 1, 4), CFrame.new(), color, Enum.Material.SmoothPlastic, {
        Transparency = 1,
        CastShadow = false,
    })

    makePart(model, "Body", Vector3.new(2.2, 1.1, 5.2), CFrame.new(0, 0, 0), color, Enum.Material.Metal, {
        TeamColorPart = true,
    })
    makePart(model, "Wing", Vector3.new(8, 0.3, 1.7), CFrame.new(0, 0.15, 0.4), color, Enum.Material.Metal, {
        TeamColorPart = true,
    })
    makePart(model, "TailWing", Vector3.new(3, 0.25, 0.9), CFrame.new(0, 0.2, 2.2), color, Enum.Material.Metal, {
        TeamColorPart = true,
    })
    makePart(model, "Cockpit", Vector3.new(1.3, 0.8, 1.4), CFrame.new(0, 0.62, -1.3), Color3.fromRGB(24, 52, 66), Enum.Material.Glass, {
        Transparency = 0.15,
        CastShadow = false,
    })
    local engine = makePart(model, "Engine", Vector3.new(0.9, 0.4, 0.9), CFrame.new(0, 0, 2.7), color, Enum.Material.Neon, {
        TeamColorPart = true,
        CastShadow = false,
    })
    engine.Transparency = 0.15

    local light = Instance.new("PointLight")
    light.Color = color
    light.Range = 12
    light.Brightness = 0.8
    light.Shadows = false
    light.Parent = root

    addHealthBar(model, root, color, 4.2)
    return root
end

-- ========== СУПЕР-ЮНИТ: GREAT SWORDMASTER ==========
local function buildSwordmasterModel(model, data, color)
    local root = makePart(model, "HumanoidRootPart", Vector3.new(4, 1, 2), CFrame.new(0, 0, 0), color, Enum.Material.SmoothPlastic, {
        Transparency = 1,
        CastShadow = false,
    })

    local armor = color
    local dark = Color3.fromRGB(44, 46, 54)
    local steel = Color3.fromRGB(180, 184, 196)

    makePart(model, "LeftLeg", Vector3.new(1.8, 3.6, 1.8), CFrame.new(-1.3, 1.8, 0), armor, Enum.Material.Metal, { TeamColorPart = true })
    makePart(model, "RightLeg", Vector3.new(1.8, 3.6, 1.8), CFrame.new(1.3, 1.8, 0), armor, Enum.Material.Metal, { TeamColorPart = true })
    makePart(model, "Hip", Vector3.new(5.4, 1.1, 3.2), CFrame.new(0, 4.0, 0), dark, Enum.Material.Metal)
    makePart(model, "Torso", Vector3.new(5, 4.4, 3), CFrame.new(0, 6.2, 0), armor, Enum.Material.Metal, { TeamColorPart = true })
    makePart(model, "ChestPlate", Vector3.new(3.4, 2.2, 0.5), CFrame.new(0, 6.6, -1.7), steel, Enum.Material.Metal)
    makePart(model, "Head", Vector3.new(2.2, 2.2, 2.2), CFrame.new(0, 9.5, 0), armor, Enum.Material.Metal, { TeamColorPart = true })
    makePart(model, "HelmetCrest", Vector3.new(0.5, 1.4, 2.8), CFrame.new(0, 10.9, 0), steel, Enum.Material.Metal)

    for _, x in ipairs({ -3.5, 3.5 }) do
        makePart(model, "Shoulder", Vector3.new(2.2, 1.2, 2.8), CFrame.new(x, 8.0, 0), armor, Enum.Material.Metal, { TeamColorPart = true })
        makePart(model, "Arm", Vector3.new(1.8, 4, 1.8), CFrame.new(x, 5.9, 0), dark, Enum.Material.Metal)
        makePart(model, "Hand", Vector3.new(1.4, 1.4, 1.4), CFrame.new(x, 3.7, 0), dark, Enum.Material.Metal)
        -- Два огромных меча.
        makePart(model, "SwordBlade", Vector3.new(0.36, 6.4, 0.36), CFrame.new(x, 5.4, -0.2), steel, Enum.Material.Metal, { CastShadow = false })
        makePart(model, "SwordGuard", Vector3.new(1.6, 0.3, 0.4), CFrame.new(x, 8.5, -0.2), dark, Enum.Material.Metal, { CastShadow = false })
    end

    makePart(model, "Cape", Vector3.new(4.8, 5, 0.2), CFrame.new(0, 5.8, 1.6), dark, Enum.Material.Fabric, { CastShadow = false })

    local light = Instance.new("PointLight")
    light.Color = color
    light.Range = 20
    light.Brightness = 1.2
    light.Shadows = false
    light.Parent = root

    addHealthBar(model, root, color, 13)
    return root
end

-- ========== СУПЕР-ЮНИТ: S1X3R ==========
local function buildS1X3RModel(model, data, color)
    local root = makePart(model, "HumanoidRootPart", Vector3.new(4, 1, 2), CFrame.new(0, 0, 0), color, Enum.Material.SmoothPlastic, {
        Transparency = 1,
        CastShadow = false,
    })

    local dark = Color3.fromRGB(32, 30, 36)
    local metal = Color3.fromRGB(72, 70, 78)
    local glow = Color3.fromRGB(255, 62, 52)

    makePart(model, "LeftLeg", Vector3.new(1.9, 5.4, 2.3), CFrame.new(-1.6, 2.7, 0), dark, Enum.Material.Metal)
    makePart(model, "RightLeg", Vector3.new(1.9, 5.4, 2.3), CFrame.new(1.6, 2.7, 0), dark, Enum.Material.Metal)
    makePart(model, "Hip", Vector3.new(4.6, 1.4, 2.8), CFrame.new(0, 5.7, 0), metal, Enum.Material.Metal)
    makePart(model, "Torso", Vector3.new(5.2, 5, 3.6), CFrame.new(0, 8.7, 0), dark, Enum.Material.Metal, { TeamColorPart = true })
    makePart(model, "ChestPlate", Vector3.new(3.8, 3.2, 0.5), CFrame.new(0, 8.9, -1.9), color, Enum.Material.Metal, { TeamColorPart = true })

    local core = makePart(model, "Core", Vector3.new(1.6, 1.6, 0.6), CFrame.new(0, 8.9, -2.15), glow, Enum.Material.Neon, { CastShadow = false })
    core.Transparency = 0.05

    makePart(model, "Head", Vector3.new(2.6, 2.2, 2.2), CFrame.new(0, 12.0, 0), metal, Enum.Material.Metal)
    for _, x in ipairs({ -1.2, 1.2 }) do
        makePart(
            model,
            "Horn",
            Vector3.new(0.5, 2.2, 0.5),
            CFrame.new(x, 13.4, 0) * CFrame.Angles(0, 0, math.rad(x > 0 and -22 or 22)),
            Color3.fromRGB(220, 216, 205),
            Enum.Material.Slate,
            { CastShadow = false }
        )
        makePart(model, "Eye", Vector3.new(0.5, 0.25, 0.2), CFrame.new(x * 0.5, 12.25, -1.15), glow, Enum.Material.Neon, { CastShadow = false })
    end

    for _, x in ipairs({ -3.5, 3.5 }) do
        makePart(model, "Shoulder", Vector3.new(2.3, 1.5, 2.6), CFrame.new(x, 10.5, 0), color, Enum.Material.Metal, { TeamColorPart = true })
        makePart(model, "Arm", Vector3.new(2, 5, 2), CFrame.new(x, 8.2, 0), dark, Enum.Material.Metal)
        makePart(
            model,
            "Claw",
            Vector3.new(0.6, 2.6, 0.6),
            CFrame.new(x, 5.2, -0.4) * CFrame.Angles(math.rad(18), 0, 0),
            glow,
            Enum.Material.Neon,
            { CastShadow = false }
        )
    end

    local light = Instance.new("PointLight")
    light.Color = glow
    light.Range = 22
    light.Brightness = 1.4
    light.Shadows = false
    light.Parent = root

    addHealthBar(model, root, color, 15)
    return root
end

-- ============================================================
--  Создание модели и апгрейды внешнего вида
-- ============================================================
local function createUnitModel(unitData, position, owner, typeName)
    local color = TeamColors.GetPlayerColor(owner)
    local model = Instance.new("Model")
    model.Name = unitData.Name

    local root
    if unitData.Category == "Vehicle" then
        root = buildVehicleModel(model, unitData, color)
    elseif unitData.Category == "Aircraft" then
        root = buildAircraftModel(model, unitData, color)
    elseif unitData.Category == "Super" then
        if unitData.SuperType == "S1X3R" then
            root = buildS1X3RModel(model, unitData, color)
        else
            root = buildSwordmasterModel(model, unitData, color)
        end
    else
        root = buildInfantryModel(model, unitData, color)
    end

    local humanoid = addHumanoid(model, unitData)

    model.PrimaryPart = root
    model:PivotTo(CFrame.new(position))
    model:SetAttribute("OwnerUserId", owner.UserId)
    model:SetAttribute("OwnerName", owner.DisplayName)
    model:SetAttribute("OwnerColor", color)
    model:SetAttribute("UnitName", unitData.Name)
    model:SetAttribute("UnitTypeId", typeName)
    model:SetAttribute("UnitCategory", unitData.Category or "Infantry")
    model:SetAttribute("UnitTier", unitData.Tier or 1)
    model:SetAttribute("Alive", true)
    model:SetAttribute("MaxHealth", unitData.Health or 100)

    local billboard = root:FindFirstChild("UnitHealth")
    if billboard then
        local back = billboard:FindFirstChild("Frame")
        local fill = back and back:FindFirstChild("Fill")
        if fill then
            humanoid.HealthChanged:Connect(function(health)
                fill.Size = UDim2.fromScale(math.clamp(health / math.max(1, humanoid.MaxHealth), 0, 1), 1)
            end)
        end
    end

    Visuals.SetHighlight(model, color)
    CollectionService:AddTag(model, "Unit")
    model.Parent = workspace

    return model
end

local function hasVisualUpgrade(player, typeName, visual)
    if not player or not visual then
        return false
    end
    for _, entry in ipairs(UpgradeTypes.GetForTargetUnit(typeName)) do
        if entry.Data.Visual == visual and UpgradeService.Has(player, entry.Id) then
            return true
        end
    end
    return false
end

local function addAura(model, name, color)
    if model:FindFirstChild(name) then
        return
    end
    local aura = pivotPart(
        model,
        name,
        Vector3.new(0.16, 5.4, 5.4),
        Vector3.new(0, 0.1, 0),
        color,
        Enum.Material.Neon,
        CFrame.Angles(0, 0, math.rad(90)),
        Enum.PartType.Cylinder
    )
    aura.Transparency = 0.55
end

local function applyVisualUpgrades(unit)
    local model = unit.model
    local player = unit.owner
    local typeName = unit.typeName
    local data = unit.data

    if data.VisualStyle == "Swordsman" and hasVisualUpgrade(player, typeName, "SecondSword") then
        if not model:FindFirstChild("SecondSword") then
            pivotPart(
                model,
                "SecondSword",
                Vector3.new(0.18, 2.4, 0.18),
                Vector3.new(-1.9, 1.5, -0.4),
                Color3.fromRGB(190, 195, 205),
                Enum.Material.Metal
            )
        end
    end

    if data.VisualStyle == "Fanatic" and hasVisualUpgrade(player, typeName, "Machete") then
        local knife = model:FindFirstChild("Knife")
        if knife then
            knife:Destroy()
        end
        if not model:FindFirstChild("Machete") then
            pivotPart(
                model,
                "Machete",
                Vector3.new(0.26, 2.1, 0.38),
                Vector3.new(1.9, 1.45, -0.4),
                Color3.fromRGB(225, 228, 235),
                Enum.Material.Metal
            )
        end
    end

    if hasVisualUpgrade(player, typeName, "RageAura") then
        addAura(model, "RageAura", Color3.fromRGB(255, 112, 58))
    end
    if hasVisualUpgrade(player, typeName, "BloodAura") then
        addAura(model, "BloodAura", Color3.fromRGB(200, 30, 30))
    end
end

-- ============================================================
--  Спавн, точка сбора
-- ============================================================
local refreshSuperAttributes

local function spawnUnit(unitName, position, owner)
    local data = UnitTypes.Get(unitName)
    if not data or not owner or not owner.Parent then
        return nil
    end

    local spawnPosition = position
    local groundOffset = 0
    if data.Category == "Aircraft" then
        spawnPosition = Vector3.new(position.X, position.Y + AIR_ALTITUDE, position.Z)
    elseif data.Category == "Infantry" then
        groundOffset = GROUND_OFFSET_INFANTRY
        spawnPosition = position + Vector3.new(0, groundOffset, 0)
    end

    local model = createUnitModel(data, spawnPosition, owner, unitName)
    if not model then
        return nil
    end

    local unit = {
        model = model,
        owner = owner,
        data = data,
        typeName = unitName,
        lastAttack = 0,
        target = nil,
        rally = nil,
        rallyOffset = Vector3.zero,
        groundOffset = groundOffset,
        arrived = false,
        phase = math.random() * math.pi * 2,
        attackInterval = data.AttackInterval or 1.1,
        attackBuffUntil = 0,
        attackBuffMultiplier = 1,
        buffAura = nil,
        bleed = nil,
        jump = nil,
        knockback = nil,
    }

    table.insert(units, unit)
    unitsByModel[model] = unit

    applyVisualUpgrades(unit)

    if data.Unique then
        refreshSuperAttributes(owner)
    end

    Visuals.CaptureBurst(position, TeamColors.GetPlayerColor(owner))
    return model
end

local function setUnitRally(model, position)
    local unit = unitsByModel[model]
    if not unit or typeof(position) ~= "Vector3" then
        return
    end

    local angle = math.random() * math.pi * 2
    local radius = math.random() * 3
    unit.rally = position
    unit.rallyOffset = Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius)
    unit.arrived = false
    unit.target = nil
end

-- ============================================================
--  Базовые боевые проверки
-- ============================================================
local function isAlive(unit)
    if not unit.model.Parent then
        return false
    end

    local humanoid = unit.model:FindFirstChildOfClass("Humanoid")
    return humanoid ~= nil and humanoid.Health > 0
end

local function sameTeam(playerA, playerB)
    if playerA == playerB then
        return true
    end
    if not playerA or not playerB then
        return false
    end
    if playerA:GetAttribute("GameMode") == "Teams" then
        return playerA:GetAttribute("TeamColorName") == playerB:GetAttribute("TeamColorName")
    end
    return false
end

local function isEnemy(ownerA, ownerB)
    return not sameTeam(ownerA, ownerB)
end

local function findNearestEnemy(unit, origin)
    local best, bestDistance = nil, AGGRO_RANGE
    local unitRange = unit.data.Range or 2

    for _, other in ipairs(units) do
        if other ~= unit and isEnemy(other.owner, unit.owner) and isAlive(other) then
            local otherIsAir = other.data.Category == "Aircraft"
            local canHitAir = unit.data.Category == "Aircraft" or unitRange >= 6
            if not otherIsAir or canHitAir then
                local otherRoot = other.model.PrimaryPart
                if otherRoot then
                    local distance = (otherRoot.Position - origin).Magnitude
                    if distance < bestDistance then
                        best = other
                        bestDistance = distance
                    end
                end
            end
        end
    end

    return best, bestDistance
end

local function fireBolt(fromPosition, toPosition, color, thickness)
    local bolt = Instance.new("Part")
    bolt.Anchored = true
    bolt.CanCollide = false
    bolt.CanQuery = false
    bolt.CanTouch = false
    bolt.CastShadow = false
    bolt.Material = Enum.Material.Neon
    bolt.Color = color
    bolt.Size = Vector3.new(thickness or 0.25, thickness or 0.25, (fromPosition - toPosition).Magnitude)
    bolt.CFrame = CFrame.lookAt((fromPosition + toPosition) / 2, toPosition)
    bolt.Transparency = 0.3
    bolt.Parent = workspace
    task.delay(0.12, function()
        bolt:Destroy()
    end)
end

local function moveUnit(unit, targetPosition, dt)
    local root = unit.model.PrimaryPart
    if not root then
        return
    end

    local position = root.Position
    local isAir = unit.data.Category == "Aircraft"
    local target = targetPosition

    if isAir then
        target = Vector3.new(targetPosition.X, position.Y, targetPosition.Z)
    end

    local delta = target - position
    local distance = delta.Magnitude
    if distance < 0.05 then
        return
    end

    local speed = unit.data.Speed or 8
    local step = math.min(distance, speed * dt)
    local direction = delta.Unit
    local newPosition = position + direction * step

    local lookTarget = newPosition + direction
    if isAir then
        lookTarget = newPosition + Vector3.new(direction.X, 0, direction.Z)
    end

    unit.model:PivotTo(CFrame.lookAt(newPosition, lookTarget))
end

-- ============================================================
--  Кровотечение
-- ============================================================
local function spawnBleedMark(position, color)
    local part = Instance.new("Part")
    part.Name = "BleedMark"
    part.Anchored = true
    part.CanCollide = false
    part.CanQuery = false
    part.CanTouch = false
    part.CastShadow = false
    part.Material = Enum.Material.Neon
    part.Color = color
    part.Size = Vector3.new(0.28, 0.28, 0.28)
    part.CFrame = CFrame.new(position + Vector3.new(math.random(-10, 10) / 20, 1.2, math.random(-10, 10) / 20))
    part.Transparency = 0.2
    part.Parent = workspace
    TweenService:Create(part, TweenInfo.new(0.4), { Transparency = 1, Size = Vector3.new(0.05, 0.05, 0.05) }):Play()
    task.delay(0.45, function()
        part:Destroy()
    end)
end

local function applyBleed(targetUnit, definition, now)
    if not definition then
        return
    end
    targetUnit.bleed = {
        untilTime = now + (definition.Duration or 4),
        nextTick = now + (definition.Interval or 1),
        interval = definition.Interval or 1,
        damage = definition.Damage or 3,
    }
end

local function processBleed(unit, now)
    local bleed = unit.bleed
    if not bleed then
        return
    end

    if now >= bleed.untilTime then
        unit.bleed = nil
        return
    end

    if now >= bleed.nextTick then
        bleed.nextTick += bleed.interval
        local humanoid = unit.model:FindFirstChildOfClass("Humanoid")
        if humanoid then
            humanoid:TakeDamage(bleed.damage)
        end
        local root = unit.model.PrimaryPart
        if root then
            spawnBleedMark(root.Position, Color3.fromRGB(210, 34, 34))
        end
    end
end

-- ============================================================
--  Атака, апгрейды, урон по площади
-- ============================================================
local function attackIntervalFor(unit, mods, now)
    local interval = unit.attackInterval or 1.1
    interval /= math.max(0.1, mods.AttackSpeedMultiplier or 1)
    if unit.attackBuffUntil and now < unit.attackBuffUntil then
        interval /= math.max(0.1, unit.attackBuffMultiplier or 1)
    end
    return math.max(0.25, interval)
end

local function attackUnit(unit, enemy, now)
    local mods = UpgradeService.GetModifiers(unit.owner, unit.typeName)
    local interval = attackIntervalFor(unit, mods, now)
    if now - unit.lastAttack <= interval then
        return
    end

    local enemyHumanoid = enemy.model:FindFirstChildOfClass("Humanoid")
    if not enemyHumanoid then
        return
    end

    unit.lastAttack = now

    local damage = (unit.data.Damage or 10) * (mods.DamageMultiplier or 1) + (mods.DamageBonus or 0)
    enemyHumanoid:TakeDamage(damage)

    if mods.Bleed then
        applyBleed(enemy, mods.Bleed, now)
    end

    local root = unit.model.PrimaryPart
    local targetRoot = enemy.model.PrimaryPart
    local attackHeight = unit.data.Category == "Super" and 7 or 1.5

    if root and targetRoot then
        fireBolt(root.Position + Vector3.new(0, attackHeight, 0), targetRoot.Position + Vector3.new(0, 1.2, 0), TeamColors.GetPlayerColor(unit.owner), 0.25)
    end

    -- Great Swordmaster рубит по площади.
    if unit.data.CleaveRadius and targetRoot then
        local cleaveDamage = unit.data.CleaveDamage or damage * 0.5
        for _, other in ipairs(units) do
            if other ~= unit and other ~= enemy and isEnemy(other.owner, unit.owner) and isAlive(other) then
                local otherRoot = other.model.PrimaryPart
                if otherRoot and (otherRoot.Position - targetRoot.Position).Magnitude <= unit.data.CleaveRadius then
                    local otherHumanoid = other.model:FindFirstChildOfClass("Humanoid")
                    if otherHumanoid then
                        otherHumanoid:TakeDamage(cleaveDamage)
                    end
                end
            end
        end

        local wave = Instance.new("Part")
        wave.Name = "CleaveWave"
        wave.Shape = Enum.PartType.Cylinder
        wave.Anchored = true
        wave.CanCollide = false
        wave.CanQuery = false
        wave.CanTouch = false
        wave.CastShadow = false
        wave.Material = Enum.Material.Neon
        wave.Color = TeamColors.GetPlayerColor(unit.owner)
        wave.Size = Vector3.new(0.15, 4, 4)
        wave.CFrame = CFrame.new(targetRoot.Position + Vector3.new(0, 0.2, 0)) * CFrame.Angles(0, 0, math.rad(90))
        wave.Transparency = 0.35
        wave.Parent = workspace
        TweenService:Create(wave, TweenInfo.new(0.45), {
            Size = Vector3.new(0.1, unit.data.CleaveRadius * 2, unit.data.CleaveRadius * 2),
            Transparency = 1,
        }):Play()
        task.delay(0.5, function()
            wave:Destroy()
        end)
    end
end

local function updateUnit(unit, dt, now)
    local root = unit.model.PrimaryPart
    if not root then
        return
    end

    local enemy, distance = findNearestEnemy(unit, root.Position)
    unit.target = enemy

    if enemy and enemy.model.PrimaryPart then
        local attackRange = math.max(2, unit.data.Range or 2)
        if distance > attackRange then
            moveUnit(unit, enemy.model.PrimaryPart.Position, dt)
        else
            attackUnit(unit, enemy, now)
        end
        return
    end

    if unit.rally then
        local target = unit.rally + unit.rallyOffset + Vector3.new(0, unit.groundOffset or 0, 0)
        local flatDistance = Vector3.new(target.X - root.Position.X, 0, target.Z - root.Position.Z).Magnitude
        if flatDistance > 2.4 then
            unit.arrived = false
            moveUnit(unit, target, dt)
        else
            unit.arrived = true
        end
    end
end

-- ============================================================
--  Оборона построек
-- ============================================================
local function updateDefenses(now)
    for _, building in ipairs(CollectionService:GetTagged("Defense")) do
        if building.Parent then
            local range = building:GetAttribute("AttackRange")
            local damage = building:GetAttribute("AttackDamage")
            local ownerUserId = building:GetAttribute("OwnerUserId")

            if range and damage and ownerUserId and ownerUserId ~= 0 then
                local interval = building:GetAttribute("AttackInterval") or 1.1
                if now - (defenseClock[building] or 0) >= interval then
                    local owner = Players:GetPlayerByUserId(ownerUserId)
                    local primary = building.PrimaryPart
                    if owner and primary then
                        local antiAirOnly = building:GetAttribute("AntiAirOnly") == true
                        local best, bestDistance = nil, range

                        for _, unit in ipairs(units) do
                            if isEnemy(unit.owner, owner) and isAlive(unit) then
                                local unitRoot = unit.model.PrimaryPart
                                local isAir = unit.data.Category == "Aircraft"
                                if unitRoot and (not antiAirOnly or isAir) then
                                    local d = (unitRoot.Position - primary.Position).Magnitude
                                    if d <= bestDistance then
                                        best = unit
                                        bestDistance = d
                                    end
                                end
                            end
                        end

                        if best then
                            defenseClock[building] = now
                            local enemyHumanoid = best.model:FindFirstChildOfClass("Humanoid")
                            if enemyHumanoid then
                                enemyHumanoid:TakeDamage(damage)
                            end
                            local targetRoot = best.model.PrimaryPart
                            if targetRoot then
                                fireBolt(primary.Position + Vector3.new(0, 3, 0), targetRoot.Position, TeamColors.GetPlayerColor(owner), 0.35)
                            end
                        end
                    end
                end
            end
        end
    end
end

-- ============================================================
--  Супер-юниты: атрибуты, визуал, способности
-- ============================================================
refreshSuperAttributes = function(owner)
    if not owner or not owner.Parent then
        return
    end

    local foundType = nil
    for _, unit in ipairs(units) do
        if unit.owner == owner and unit.data.Unique and isAlive(unit) then
            foundType = unit.typeName
            break
        end
    end

    if foundType then
        owner:SetAttribute("SuperUnitType", foundType)
        if owner:GetAttribute("SuperAbilityReadyAt") == nil then
            owner:SetAttribute("SuperAbilityReadyAt", 0)
        end
    else
        owner:SetAttribute("SuperUnitType", nil)
        owner:SetAttribute("SuperAbilityReadyAt", nil)
    end
end

local function findOwnSuper(player)
    for _, unit in ipairs(units) do
        if unit.owner == player and unit.data.Tier == 4 and isAlive(unit) then
            return unit
        end
    end
    return nil
end

local function spawnRingPulse(position, color, radius, duration)
    local ring = Instance.new("Part")
    ring.Name = "AbilityPulse"
    ring.Shape = Enum.PartType.Cylinder
    ring.Anchored = true
    ring.CanCollide = false
    ring.CanQuery = false
    ring.CanTouch = false
    ring.CastShadow = false
    ring.Material = Enum.Material.Neon
    ring.Color = color
    ring.Size = Vector3.new(0.15, 4, 4)
    ring.CFrame = CFrame.new(position + Vector3.new(0, 0.2, 0)) * CFrame.Angles(0, 0, math.rad(90))
    ring.Transparency = 0.2
    ring.Parent = workspace

    TweenService:Create(ring, TweenInfo.new(duration or 0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
        Size = Vector3.new(0.08, radius * 2, radius * 2),
        Transparency = 1,
    }):Play()

    task.delay((duration or 0.7) + 0.1, function()
        ring:Destroy()
    end)
end

local function createBuffAura(unit, color)
    if unit.buffAura and unit.buffAura.Parent then
        unit.buffAura:Destroy()
    end

    local offsetY = (unit.data.Category == "Infantry") and -1.6 or 0.1
    local aura = pivotPart(
        unit.model,
        "WarcryAura",
        Vector3.new(0.14, 6, 6),
        Vector3.new(0, offsetY, 0),
        color,
        Enum.Material.Neon,
        CFrame.Angles(0, 0, math.rad(90)),
        Enum.PartType.Cylinder
    )
    aura.Transparency = 0.6
    unit.buffAura = aura
end

local function applyWarcry(unit, now)
    local ability = unit.data.Ability
    if not ability then
        return
    end

    local root = unit.model.PrimaryPart
    if not root then
        return
    end

    local center = root.Position
    local color = Color3.fromRGB(255, 212, 96)

    -- Поднятый меч-голограмма и ударная волна.
    local sword = Instance.new("Part")
    sword.Name = "WarcrySword"
    sword.Anchored = true
    sword.CanCollide = false
    sword.CanQuery = false
    sword.CanTouch = false
    sword.CastShadow = false
    sword.Material = Enum.Material.Neon
    sword.Color = color
    sword.Size = Vector3.new(0.65, 7, 0.65)
    sword.CFrame = CFrame.new(center + Vector3.new(0, 8, 0))
    sword.Transparency = 0.15
    sword.Parent = workspace
    TweenService:Create(sword, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
        CFrame = sword.CFrame + Vector3.new(0, 7, 0),
        Transparency = 1,
    }):Play()
    task.delay(1, function()
        sword:Destroy()
    end)

    local billboard = Instance.new("BillboardGui")
    billboard.Name = "WarcryLabel"
    billboard.Size = UDim2.fromOffset(180, 24)
    billboard.StudsOffset = Vector3.new(0, 15, 0)
    billboard.AlwaysOnTop = true
    billboard.MaxDistance = 120
    billboard.Adornee = root
    billboard.Parent = root

    local label = Instance.new("TextLabel")
    label.Size = UDim2.fromScale(1, 1)
    label.BackgroundTransparency = 1
    label.Text = "БОЕВОЙ КЛИЧ!"
    label.Font = Enum.Font.GothamBlack
    label.TextSize = 16
    label.TextColor3 = color
    label.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
    label.TextStrokeTransparency = 0.25
    label.TextScaled = true
    label.Parent = billboard

    task.delay(2, function()
        billboard:Destroy()
    end)

    spawnRingPulse(center, color, ability.Radius or 45, 0.9)
    Visuals.CaptureBurst(center, color)

    -- Ускоряем всю свою пехоту в радиусе.
    for _, other in ipairs(units) do
        if other.data.Category == "Infantry"
            and sameTeam(other.owner, unit.owner)
            and isAlive(other) then
            local otherRoot = other.model.PrimaryPart
            if otherRoot and (otherRoot.Position - center).Magnitude <= (ability.Radius or 45) then
                other.attackBuffUntil = now + (ability.Duration or 8)
                other.attackBuffMultiplier = ability.AttackSpeedMultiplier or 1.4
                createBuffAura(other, color)
            end
        end
    end
end

local function groundYAt(position, fallbackY)
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = {}
    params.IgnoreWater = true
    local hit = workspace:Raycast(
        Vector3.new(position.X, (fallbackY or position.Y) + 90, position.Z),
        Vector3.new(0, -260, 0),
        params
    )
    return hit and hit.Position.Y or fallbackY or position.Y
end

local function startLeap(unit, target, now)
    local ability = unit.data.Ability
    local root = unit.model.PrimaryPart
    if not ability or not root then
        return
    end

    local landingY = groundYAt(target, target.Y)
    unit.jump = {
        from = root.Position,
        to = Vector3.new(target.X, landingY, target.Z),
        startedAt = now,
        duration = ability.Duration or 0.8,
    }
    unit.rally = nil
    unit.target = nil
    unit.lastAttack = now
end

local function startKnockback(unit, landing, distance, now)
    local root = unit.model.PrimaryPart
    if not root then
        return
    end

    local horizontal = Vector3.new(root.Position.X - landing.X, 0, root.Position.Z - landing.Z)
    if horizontal.Magnitude < 0.5 then
        local angle = math.random() * math.pi * 2
        horizontal = Vector3.new(math.cos(angle), 0, math.sin(angle))
    end
    horizontal = horizontal.Unit

    local destination = landing + horizontal * (distance + math.random() * 5)
    local y = groundYAt(destination, landing.Y) + (unit.groundOffset or 0) + 0.2

    unit.knockback = {
        from = root.Position,
        to = Vector3.new(destination.X, y, destination.Z),
        startedAt = now,
        duration = 0.55,
    }
end

local function finishLeap(unit, now)
    local ability = unit.data.Ability
    local jump = unit.jump
    if not ability or not jump then
        return
    end

    local landing = jump.to
    unit.model:PivotTo(CFrame.new(landing + Vector3.new(0, unit.groundOffset or 0, 0)))

    local color = TeamColors.GetPlayerColor(unit.owner)
    spawnRingPulse(landing, color, ability.ImpactRadius or 24, 0.65)
    spawnRingPulse(landing, Color3.fromRGB(255, 90, 70), (ability.ImpactRadius or 24) * 0.7, 0.5)
    Visuals.CaptureBurst(landing, color)

    local damaged = 0
    for _, other in ipairs(units) do
        if other ~= unit and isEnemy(other.owner, unit.owner) and isAlive(other) then
            local otherRoot = other.model.PrimaryPart
            if otherRoot then
                local distance = (Vector3.new(otherRoot.Position.X, landing.Y, otherRoot.Position.Z) - landing).Magnitude
                if distance <= (ability.ImpactRadius or 24) then
                    local humanoid = other.model:FindFirstChildOfClass("Humanoid")
                    if humanoid then
                        humanoid:TakeDamage(ability.Damage or 150)
                        damaged += 1
                    end
                    if isAlive(other)
                        and other.data.Category ~= "Aircraft"
                        and (other.data.Tier or 1) < 4 then
                        startKnockback(other, landing, ability.Knockback or 20, now)
                    end
                end
            end
        end
    end

    local owner = unit.owner
    if owner and owner.Parent then
        RemoteSetup.NotifyPlayer(
            owner,
            string.format("S1X3R приземлился: задето врагов — %d.", damaged),
            TeamColors.GetPlayerColor(owner),
            "ability"
        )
    end
end

local function updateLeap(unit, now)
    local jump = unit.jump
    local root = unit.model.PrimaryPart
    if not jump or not root then
        return
    end

    local elapsed = now - jump.startedAt
    local t = math.clamp(elapsed / math.max(0.1, jump.duration), 0, 1)
    local position = jump.from:Lerp(jump.to, t)
    position += Vector3.new(0, math.sin(t * math.pi) * 15, 0)

    local look = jump.to
    if (look - position).Magnitude < 1 then
        look = position + Vector3.new(0, 0, -1)
    end
    unit.model:PivotTo(CFrame.lookAt(position, look))

    if t >= 1 then
        unit.jump = nil
        finishLeap(unit, now)
    end
end

local function updateKnockback(unit, now)
    local knockback = unit.knockback
    if not knockback then
        return
    end

    local t = math.clamp((now - knockback.startedAt) / math.max(0.1, knockback.duration), 0, 1)
    local position = knockback.from:Lerp(knockback.to, t)
    position += Vector3.new(0, math.sin(t * math.pi) * 4.5, 0)
    unit.model:PivotTo(CFrame.new(position))

    if t >= 1 then
        unit.knockback = nil
        unit.lastAttack = now
    end
end

-- ============================================================
--  Экспорт для ProductionService
-- ============================================================
UnitService.SpawnUnit = spawnUnit
UnitService.SetUnitRally = setUnitRally

function UnitService.GetUnitCount(owner)
    local count = 0
    for _, unit in ipairs(units) do
        if unit.owner == owner and isAlive(unit) then
            count += 1
        end
    end
    return count
end

-- ============================================================
--  Главный цикл
-- ============================================================
RunService.Heartbeat:Connect(function(dt)
    local now = os.clock()

    for _, unit in ipairs(units) do
        if isAlive(unit) then
            processBleed(unit, now)

            if unit.attackBuffUntil and now >= unit.attackBuffUntil then
                unit.attackBuffUntil = 0
                unit.attackBuffMultiplier = 1
                if unit.buffAura then
                    unit.buffAura:Destroy()
                    unit.buffAura = nil
                end
            end

            if unit.jump then
                updateLeap(unit, now)
            elseif unit.knockback then
                updateKnockback(unit, now)
            else
                updateUnit(unit, dt, now)
            end
        end
    end

    updateDefenses(now)

    for index = #units, 1, -1 do
        local unit = units[index]
        local humanoid = unit.model:FindFirstChildOfClass("Humanoid")

        if not unit.model.Parent or not humanoid or humanoid.Health <= 0 then
            if unit.model.Parent then
                local deathPosition = unit.model.PrimaryPart and unit.model.PrimaryPart.Position or Vector3.zero
                Visuals.CaptureBurst(deathPosition, TeamColors.GetPlayerColor(unit.owner))
                unit.model:SetAttribute("Alive", false)
                unit.model:Destroy()
            end
            unitsByModel[unit.model] = nil
            table.remove(units, index)

            if unit.data.Unique then
                refreshSuperAttributes(unit.owner)
            end
        end
    end
end)

-- ============================================================
--  Покупка улучшения: обновляем внешний вид уже созданных юнитов
-- ============================================================
UpgradeService.Purchased.Event:Connect(function(player, upgradeId, definition)
    for _, unit in ipairs(units) do
        if unit.owner == player and unit.typeName == definition.TargetUnit then
            applyVisualUpgrades(unit)
        end
    end
end)

-- ============================================================
--  Способность супер-юнита
-- ============================================================
RemoteSetup.Get("UseSuperAbility").OnServerEvent:Connect(function(player, target)
    if player:GetAttribute("Spectator") == true then
        return
    end

    local superUnit = findOwnSuper(player)
    if not superUnit then
        RemoteSetup.NotifyPlayer(player, "У вас нет живого супер-юнита.", Color3.fromRGB(255, 150, 110), "warning")
        return
    end

    local ability = superUnit.data.Ability
    if not ability then
        return
    end

    local now = os.clock()
    local readyAt = abilityReadyAt[player.UserId] or 0
    if now < readyAt then
        RemoteSetup.NotifyPlayer(
            player,
            string.format("«%s» ещё перезаряжается (%.0f с).", ability.Name, math.max(0, readyAt - now)),
            Color3.fromRGB(255, 190, 120),
            "ability"
        )
        return
    end

    if ability.Targeted then
        if typeof(target) ~= "Vector3" then
            RemoteSetup.NotifyPlayer(player, "Укажите область для прыжка.", Color3.fromRGB(255, 190, 120), "warning")
            return
        end

        local root = superUnit.model.PrimaryPart
        if not root then
            return
        end

        local flatDistance = Vector3.new(target.X - root.Position.X, 0, target.Z - root.Position.Z).Magnitude
        if flatDistance > (ability.Range or 100) then
            RemoteSetup.NotifyPlayer(player, "Слишком далеко для прыжка.", Color3.fromRGB(255, 150, 110), "warning")
            return
        end

        startLeap(superUnit, target, now)
        RemoteSetup.NotifyPlayer(player, "S1X3R прыгает!", TeamColors.GetPlayerColor(player), "ability")
    else
        applyWarcry(superUnit, now)
        RemoteSetup.NotifyPlayer(player, "Боевой клич: пехота ускорена!", Color3.fromRGB(255, 220, 120), "ability")
    end

    local cooldown = ability.Cooldown or 20
    abilityReadyAt[player.UserId] = now + cooldown
    player:SetAttribute("SuperAbilityReadyAt", workspace:GetServerTimeNow() + cooldown)
end)

Players.PlayerRemoving:Connect(function(player)
    for index = #units, 1, -1 do
        local unit = units[index]
        if unit.owner == player then
            unitsByModel[unit.model] = nil
            unit.model:Destroy()
            table.remove(units, index)
        end
    end
    abilityReadyAt[player.UserId] = nil
end)

-- Запускаем очередь производства (юниты выходят из построек и идут к флажку).
ProductionService.Start(UnitService)
