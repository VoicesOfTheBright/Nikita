-- NodeVisuals.lua (LocalScript)
-- Мирные визуальные эффекты: таблички над шахтами/складами, кольцо выбора,
-- луч захвата, всплывающие +Tix и эффект захвата.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local CollectionService = game:GetService("CollectionService")

local player = Players.LocalPlayer

local TeamColors = require(ReplicatedStorage:WaitForChild("TeamColors"))
local ResourceConfig = require(ReplicatedStorage:WaitForChild("ResourceConfig"))

local remotes = ReplicatedStorage:WaitForChild("Remotes")

local function getRemote(name)
    local remote
    while not remote do
        local candidate = remotes:FindFirstChild(name)
        if candidate and candidate:IsA("RemoteEvent") then
            remote = candidate
        else
            task.wait(0.25)
        end
    end
    return remote
end

local captureRemote = getRemote("CaptureEvent")
local harvesterRemote = getRemote("HarvesterEvent")

local billboards = {}
local lastPopup = {}

local function addCorner(instance, radius)
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, radius or 8)
    corner.Parent = instance
end

local function getNodeCenter(node)
    local primary = node.PrimaryPart
    if primary then
        return primary.Position
    end
    local cf = node:GetBoundingBox()
    return cf.Position
end

-- ============================================================
--  Таблички над точками
-- ============================================================
local function createBillboard(node)
    local primary = node.PrimaryPart
    if not primary then
        return nil
    end

    local gui = Instance.new("BillboardGui")
    gui.Name = "NodeWorldInfo"
    gui.Size = UDim2.fromOffset(200, 78)
    gui.StudsOffset = Vector3.new(0, 7.5, 0)
    gui.AlwaysOnTop = true
    gui.MaxDistance = 240
    gui.Adornee = primary
    gui.Parent = primary

    local frame = Instance.new("Frame")
    frame.Size = UDim2.fromScale(1, 1)
    frame.BackgroundColor3 = Color3.fromRGB(14, 15, 21)
    frame.BackgroundTransparency = 0.18
    frame.BorderSizePixel = 0
    frame.Parent = gui
    addCorner(frame, 9)

    local stroke = Instance.new("UIStroke")
    stroke.Color = TeamColors.Neutral.Color
    stroke.Thickness = 1.6
    stroke.Transparency = 0.35
    stroke.Parent = frame

    local title = Instance.new("TextLabel")
    title.Size = UDim2.new(1, -16, 0, 18)
    title.Position = UDim2.fromOffset(8, 6)
    title.BackgroundTransparency = 1
    title.Text = "ШАХТА"
    title.TextColor3 = TeamColors.Neutral.Color
    title.Font = Enum.Font.GothamBold
    title.TextSize = 12
    title.TextXAlignment = Enum.TextXAlignment.Left
    title.Parent = frame

    local owner = Instance.new("TextLabel")
    owner.Size = UDim2.new(1, -16, 0, 16)
    owner.Position = UDim2.fromOffset(8, 24)
    owner.BackgroundTransparency = 1
    owner.Text = "Нейтральный"
    owner.TextColor3 = Color3.fromRGB(215, 218, 228)
    owner.Font = Enum.Font.Gotham
    owner.TextSize = 11
    owner.TextXAlignment = Enum.TextXAlignment.Left
    owner.TextTruncate = Enum.TextTruncate.AtEnd
    owner.Parent = frame

    local info = Instance.new("TextLabel")
    info.Size = UDim2.new(1, -16, 0, 16)
    info.Position = UDim2.fromOffset(8, 40)
    info.BackgroundTransparency = 1
    info.Text = ""
    info.TextColor3 = Color3.fromRGB(255, 220, 130)
    info.Font = Enum.Font.GothamBold
    info.TextSize = 10
    info.TextXAlignment = Enum.TextXAlignment.Left
    info.Parent = frame

    local barBack = Instance.new("Frame")
    barBack.Size = UDim2.new(1, -16, 0, 5)
    barBack.Position = UDim2.new(0, 8, 1, -10)
    barBack.BackgroundColor3 = Color3.fromRGB(28, 28, 36)
    barBack.BorderSizePixel = 0
    barBack.Parent = frame
    addCorner(barBack, 3)

    local fill = Instance.new("Frame")
    fill.Size = UDim2.fromScale(1, 1)
    fill.BackgroundColor3 = TeamColors.Neutral.Color
    fill.BorderSizePixel = 0
    fill.Parent = barBack
    addCorner(fill, 3)

    return {
        gui = gui,
        frame = frame,
        stroke = stroke,
        title = title,
        owner = owner,
        info = info,
        barBack = barBack,
        fill = fill,
    }
end

local function updateBillboard(node, billboard)
    local color = node:GetAttribute("OwnerColor")
    if typeof(color) ~= "Color3" then
        color = TeamColors.Neutral.Color
    end

    local nodeType = node:GetAttribute("NodeType") or "Mine"
    local nodeId = node:GetAttribute("NodeId") or ""
    local shortId = string.match(nodeId, "_(%d+)$") or "?"
    local ownerUserId = node:GetAttribute("OwnerUserId") or 0
    local state = node:GetAttribute("State") or "Neutral"

    billboard.title.Text = (nodeType == "Warehouse" and "СКЛАД #" or "ШАХТА #") .. shortId
    billboard.title.TextColor3 = color
    billboard.stroke.Color = color
    billboard.stroke.Transparency = (ownerUserId == player.UserId) and 0.1 or 0.4

    if ownerUserId == 0 then
        billboard.owner.Text = "НЕЙТРАЛЬНЫЙ"
        billboard.owner.TextColor3 = Color3.fromRGB(220, 222, 230)
    elseif ownerUserId == player.UserId then
        billboard.owner.Text = "ВАША ТОЧКА"
        billboard.owner.TextColor3 = color
    else
        billboard.owner.Text = node:GetAttribute("OwnerName") or "Игрок"
        billboard.owner.TextColor3 = color
    end

    if nodeType == "Warehouse" then
        local tix = node:GetAttribute("Tix") or 0
        local capacity = node:GetAttribute("Capacity") or ResourceConfig.Warehouse.Capacity
        local harvesters = node:GetAttribute("HarvesterCount") or 0
        local maxHarvesters = node:GetAttribute("MaxHarvesters") or ResourceConfig.Warehouse.MaxHarvesters
        local ratio = math.clamp(tix / math.max(1, capacity), 0, 1)

        if state == "Empty" then
            billboard.info.Text = "ИСТОЩЁН / EMPTY · +500/мин"
            billboard.info.TextColor3 = Color3.fromRGB(255, 150, 70)
        else
            billboard.info.Text = string.format("%s / %s Tix · %d/%d", tostring(math.floor(tix)), tostring(capacity), harvesters, maxHarvesters)
            billboard.info.TextColor3 = Color3.fromRGB(150, 220, 255)
        end

        billboard.fill.Size = UDim2.fromScale(ratio, 1)
        billboard.fill.BackgroundColor3 = state == "Empty" and Color3.fromRGB(255, 140, 70) or color
        billboard.barBack.Visible = true
    else
        billboard.info.Text = string.format("+%d Tix/сек", ResourceConfig.Mine.IncomePerSecond)
        billboard.info.TextColor3 = Color3.fromRGB(255, 220, 120)
        billboard.fill.Size = UDim2.fromScale(1, 1)
        billboard.fill.BackgroundColor3 = color
        billboard.barBack.Visible = true
    end
end

-- ============================================================
--  Кольцо выбора ближайшей точки
-- ============================================================
local selectionRing = Instance.new("Part")
selectionRing.Name = "NodeSelectionRing"
selectionRing.Anchored = true
selectionRing.CanCollide = false
selectionRing.CanQuery = false
selectionRing.CanTouch = false
selectionRing.CastShadow = false
selectionRing.Material = Enum.Material.Neon
selectionRing.Shape = Enum.PartType.Cylinder
selectionRing.Size = Vector3.new(0.25, 34, 34)
selectionRing.Transparency = 1
selectionRing.Parent = workspace

local function nearestNode()
    local character = player.Character
    local root = character and character:FindFirstChild("HumanoidRootPart")
    if not root then
        return nil
    end

    local best, bestDistance = nil, math.huge
    for _, node in ipairs(CollectionService:GetTagged("ResourceNode")) do
        local cfg = ResourceConfig.GetNodeConfig(node:GetAttribute("NodeType"))
        if cfg and node.PrimaryPart then
            local distance = (node.PrimaryPart.Position - root.Position).Magnitude
            if distance <= cfg.CaptureRadius + 10 and distance < bestDistance then
                best = node
                bestDistance = distance
            end
        end
    end

    return best
end

local function updateSelectionRing()
    local node = nearestNode()
    local t = os.clock()

    if not node then
        selectionRing.Transparency = 1
        return
    end

    local cf, size = node:GetBoundingBox()
    local position = cf.Position - Vector3.new(0, size.Y / 2, 0) + Vector3.new(0, 0.3, 0)
    local color = node:GetAttribute("OwnerColor")
    if typeof(color) ~= "Color3" then
        color = TeamColors.Neutral.Color
    end

    selectionRing.CFrame = CFrame.new(position) * CFrame.Angles(0, 0, math.rad(90))
    selectionRing.Color = color
    selectionRing.Size = Vector3.new(0.25, 34 + math.sin(t * 2.5) * 2, 34 + math.sin(t * 2.5) * 2)
    selectionRing.Transparency = 0.55 + math.sin(t * 3) * 0.1
end

-- ============================================================
--  Луч захвата от персонажа к точке
-- ============================================================
local beam = nil
local beamNode = nil
local beamRoot = nil

local function destroyBeam()
    if beam then
        if beam.Attachment0 then
            beam.Attachment0:Destroy()
        end
        if beam.Attachment1 then
            beam.Attachment1:Destroy()
        end
        beam:Destroy()
        beam = nil
    end
    beamNode = nil
    beamRoot = nil
end

local function updateCaptureBeam()
    local character = player.Character
    local root = character and character:FindFirstChild("HumanoidRootPart")
    if not root then
        destroyBeam()
        return
    end

    local node
    local bestDistance = math.huge
    for _, candidate in ipairs(CollectionService:GetTagged("ResourceNode")) do
        if candidate.PrimaryPart
            and (candidate:GetAttribute("CaptureProgress") or 0) > 0.005
            and candidate:GetAttribute("CaptureUserId") == player.UserId
        then
            local distance = (candidate.PrimaryPart.Position - root.Position).Magnitude
            if distance < bestDistance then
                node = candidate
                bestDistance = distance
            end
        end
    end

    if not node then
        destroyBeam()
        return
    end

    if beamNode ~= node or beamRoot ~= root then
        destroyBeam()

        local a0 = Instance.new("Attachment")
        a0.Name = "LocalCaptureA"
        a0.Parent = root

        local a1 = Instance.new("Attachment")
        a1.Name = "LocalCaptureB"
        a1.Parent = node.PrimaryPart

        beam = Instance.new("Beam")
        beam.Name = "LocalCaptureBeam"
        beam.Attachment0 = a0
        beam.Attachment1 = a1
        beam.Width0 = 0.12
        beam.Width1 = 0.45
        beam.FaceCamera = true
        beam.LightEmission = 0.9
        beam.LightInfluence = 0.1
        beam.Color = ColorSequence.new(TeamColors.GetPlayerColor(player))
        beam.Transparency = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 0.25),
            NumberSequenceKeypoint.new(1, 0.05),
        })
        beam.Parent = root

        beamNode = node
        beamRoot = root
    end

    beam.Color = ColorSequence.new(TeamColors.GetPlayerColor(player))
end

-- ============================================================
--  Всплывающие +Tix
-- ============================================================
local function showPopup(node, text, color)
    if not node or not node.PrimaryPart then
        return
    end

    local gui = Instance.new("BillboardGui")
    gui.Name = "IncomePopup"
    gui.Size = UDim2.fromOffset(120, 26)
    gui.StudsOffset = Vector3.new(0, 5, 0)
    gui.AlwaysOnTop = true
    gui.MaxDistance = 140
    gui.Adornee = node.PrimaryPart
    gui.Parent = node.PrimaryPart

    local label = Instance.new("TextLabel")
    label.Size = UDim2.fromScale(1, 1)
    label.BackgroundTransparency = 1
    label.Text = text
    label.TextColor3 = color or Color3.fromRGB(150, 255, 160)
    label.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
    label.TextStrokeTransparency = 0.2
    label.Font = Enum.Font.GothamBlack
    label.TextSize = 18
    label.Parent = gui

    TweenService:Create(gui, TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
        StudsOffset = Vector3.new(0, 11, 0),
    }):Play()

    TweenService:Create(label, TweenInfo.new(1.1), {
        TextTransparency = 1,
        TextStrokeTransparency = 1,
    }):Play()

    task.delay(1.2, function()
        gui:Destroy()
    end)
end

-- ============================================================
--  Эффект захвата (событие сервера)
-- ============================================================
local function spawnCaptureEffect(node, color)
    if not node or not node.PrimaryPart then
        return
    end

    local position = getNodeCenter(node)
    local ring = Instance.new("Part")
    ring.Anchored = true
    ring.CanCollide = false
    ring.CanQuery = false
    ring.CanTouch = false
    ring.CastShadow = false
    ring.Material = Enum.Material.Neon
    ring.Shape = Enum.PartType.Cylinder
    ring.Color = color
    ring.Size = Vector3.new(0.3, 8, 8)
    ring.CFrame = CFrame.new(position - Vector3.new(0, 2, 0)) * CFrame.Angles(0, 0, math.rad(90))
    ring.Transparency = 0.15
    ring.Parent = workspace

    TweenService:Create(ring, TweenInfo.new(1.2, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
        Size = Vector3.new(0.25, 46, 46),
        Transparency = 1,
    }):Play()

    task.delay(1.3, function()
        ring:Destroy()
    end)
end

captureRemote.OnClientEvent:Connect(function(payload)
    if type(payload) ~= "table" then
        return
    end

    local node
    for _, candidate in ipairs(CollectionService:GetTagged("ResourceNode")) do
        if candidate:GetAttribute("NodeId") == payload.nodeId then
            node = candidate
            break
        end
    end

    if node then
        spawnCaptureEffect(node, payload.color or TeamColors.Neutral.Color)
        showPopup(node, "ЗАХВАЧЕНО", payload.color or TeamColors.Neutral.Color)
    end
end)

harvesterRemote.OnClientEvent:Connect(function(payload)
    if type(payload) ~= "table" then
        return
    end

    for _, node in ipairs(CollectionService:GetTagged("ResourceNode")) do
        if node:GetAttribute("NodeId") == payload.nodeId then
            showPopup(node, "+" .. tostring(math.floor(payload.amount or 0)) .. " Tix", Color3.fromRGB(150, 255, 160))
            break
        end
    end
end)

-- ============================================================
--  Цикл обновления
-- ============================================================
local updateAccumulator = 0

RunService.Heartbeat:Connect(function(dt)
    updateAccumulator += dt
    if updateAccumulator < 0.2 then
        return
    end
    updateAccumulator = 0

    local seen = {}

    for _, node in ipairs(CollectionService:GetTagged("ResourceNode")) do
        if node.Parent and node.PrimaryPart then
            seen[node] = true
            local billboard = billboards[node]
            if not billboard then
                billboard = createBillboard(node)
                billboards[node] = billboard
            end
            if billboard then
                updateBillboard(node, billboard)
            end

            -- Доход шахты владельцу показываем всплывающим текстом.
            if node:GetAttribute("NodeType") == "Mine"
                and node:GetAttribute("OwnerUserId") == player.UserId
                and os.clock() - (lastPopup[node] or 0) >= ResourceConfig.Visuals.IncomePopupCooldown
            then
                lastPopup[node] = os.clock()
                showPopup(node, "+" .. tostring(ResourceConfig.Mine.IncomePerSecond) .. " Tix", Color3.fromRGB(255, 225, 130))
            end
        end
    end

    for node, billboard in pairs(billboards) do
        if not seen[node] then
            if billboard and billboard.gui then
                billboard.gui:Destroy()
            end
            billboards[node] = nil
        end
    end

    updateSelectionRing()
    updateCaptureBeam()
end)
