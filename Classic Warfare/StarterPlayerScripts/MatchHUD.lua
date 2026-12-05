-- MatchHUD.lua (LocalScript)
-- Интерфейс матча: Tix, доход, список шахт/складов, прогресс захвата,
-- панель сборщиков и уведомления.
-- Обучение юнитов и постройки вынесены в CNCSidebar.lua (панель в стиле C&C3).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local CollectionService = game:GetService("CollectionService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local TeamColors = require(ReplicatedStorage:WaitForChild("TeamColors"))
local ResourceConfig = require(ReplicatedStorage:WaitForChild("ResourceConfig"))
local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig"))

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

local notifyRemote = getRemote("Notify")
local buildHarvesterRemote = getRemote("BuildHarvester")

local function formatNumber(value)
    local text = tostring(math.floor(tonumber(value) or 0))
    local result, count
    repeat
        text, count = string.gsub(text, "^(-?%d+)(%d%d%d)", "%1 %2")
    until count == 0
    return text
end

local function addCorner(instance, radius)
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, radius or 10)
    corner.Parent = instance
    return corner
end

local function addStroke(instance, color, thickness, transparency)
    local stroke = Instance.new("UIStroke")
    stroke.Color = color
    stroke.Thickness = thickness or 1
    stroke.Transparency = transparency or 0
    stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    stroke.Parent = instance
    return stroke
end

local function makePanel(parent, size, position, anchorPoint)
    local frame = Instance.new("Frame")
    frame.Size = size
    frame.Position = position
    frame.AnchorPoint = anchorPoint or Vector2.new(0, 0)
    frame.BackgroundColor3 = Color3.fromRGB(16, 17, 23)
    frame.BackgroundTransparency = 0.12
    frame.BorderSizePixel = 0
    frame.Parent = parent
    addCorner(frame, 12)
    addStroke(frame, Color3.fromRGB(85, 90, 115), 1.5, 0.35)
    return frame
end

-- ============================================================
--  Корневой интерфейс
-- ============================================================
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "MatchHUD"
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = true
screenGui.DisplayOrder = 20
screenGui.Parent = playerGui

local root = Instance.new("Frame")
root.Name = "HUD"
root.Size = UDim2.fromScale(1, 1)
root.BackgroundTransparency = 1
root.Visible = false
root.Parent = screenGui

-- ============================================================
--  Карточка ресурсов
-- ============================================================
local resourceCard = makePanel(root, UDim2.fromOffset(310, 118), UDim2.fromOffset(18, 18))
resourceCard.BackgroundTransparency = 0.05

local cardGradient = Instance.new("UIGradient")
cardGradient.Color = ColorSequence.new{
    ColorSequenceKeypoint.new(0, Color3.fromRGB(18, 19, 26)),
    ColorSequenceKeypoint.new(1, Color3.fromRGB(30, 28, 20)),
}
cardGradient.Rotation = 35
cardGradient.Transparency = NumberSequence.new({
    NumberSequenceKeypoint.new(0, 0.05),
    NumberSequenceKeypoint.new(1, 0.25),
})
cardGradient.Parent = resourceCard

local tixCaption = Instance.new("TextLabel")
tixCaption.Size = UDim2.fromOffset(180, 16)
tixCaption.Position = UDim2.fromOffset(16, 10)
tixCaption.BackgroundTransparency = 1
tixCaption.Text = "TIX  ·  КАЗНА"
tixCaption.TextColor3 = Color3.fromRGB(255, 210, 100)
tixCaption.Font = Enum.Font.GothamBold
tixCaption.TextSize = 12
tixCaption.TextXAlignment = Enum.TextXAlignment.Left
tixCaption.Parent = resourceCard

local tixValue = Instance.new("TextLabel")
tixValue.Size = UDim2.fromOffset(190, 40)
tixValue.Position = UDim2.fromOffset(14, 26)
tixValue.BackgroundTransparency = 1
tixValue.Text = "0"
tixValue.TextColor3 = Color3.fromRGB(255, 245, 215)
tixValue.Font = Enum.Font.GothamBlack
tixValue.TextSize = 32
tixValue.TextXAlignment = Enum.TextXAlignment.Left
tixValue.Parent = resourceCard

local incomeLabel = Instance.new("TextLabel")
incomeLabel.Size = UDim2.fromOffset(120, 18)
incomeLabel.Position = UDim2.fromOffset(178, 44)
incomeLabel.BackgroundTransparency = 1
incomeLabel.Text = "+0/сек"
incomeLabel.TextColor3 = Color3.fromRGB(130, 230, 150)
incomeLabel.Font = Enum.Font.GothamBold
incomeLabel.TextSize = 14
incomeLabel.TextXAlignment = Enum.TextXAlignment.Right
incomeLabel.Parent = resourceCard

local colorSwatch = Instance.new("Frame")
colorSwatch.Size = UDim2.fromOffset(14, 14)
colorSwatch.Position = UDim2.fromOffset(16, 82)
colorSwatch.BackgroundColor3 = TeamColors.Neutral.Color
colorSwatch.BorderSizePixel = 0
colorSwatch.Parent = resourceCard
addCorner(colorSwatch, 7)
addStroke(colorSwatch, Color3.fromRGB(255, 255, 255), 1, 0.35)

local colorLabel = Instance.new("TextLabel")
colorLabel.Size = UDim2.fromOffset(124, 18)
colorLabel.Position = UDim2.fromOffset(38, 80)
colorLabel.BackgroundTransparency = 1
colorLabel.Text = "Цвет: —"
colorLabel.TextColor3 = Color3.fromRGB(220, 220, 235)
colorLabel.Font = Enum.Font.GothamBold
colorLabel.TextSize = 13
colorLabel.TextXAlignment = Enum.TextXAlignment.Left
colorLabel.Parent = resourceCard

local modeLabel = Instance.new("TextLabel")
modeLabel.Size = UDim2.fromOffset(130, 18)
modeLabel.Position = UDim2.fromOffset(168, 80)
modeLabel.BackgroundTransparency = 1
modeLabel.Text = "FFA"
modeLabel.TextColor3 = Color3.fromRGB(160, 170, 200)
modeLabel.Font = Enum.Font.Gotham
modeLabel.TextSize = 13
modeLabel.TextXAlignment = Enum.TextXAlignment.Right
modeLabel.Parent = resourceCard

-- ============================================================
--  Список точек захвата
-- ============================================================
local nodesPanel = makePanel(root, UDim2.fromOffset(310, 300), UDim2.fromOffset(18, 146))
nodesPanel.BackgroundTransparency = 0.08

local nodesTitle = Instance.new("TextLabel")
nodesTitle.Size = UDim2.new(1, -28, 0, 22)
nodesTitle.Position = UDim2.fromOffset(14, 10)
nodesTitle.BackgroundTransparency = 1
nodesTitle.Text = "ТОЧКИ ЗАХВАТА"
nodesTitle.TextColor3 = Color3.fromRGB(230, 225, 200)
nodesTitle.Font = Enum.Font.GothamBold
nodesTitle.TextSize = 14
nodesTitle.TextXAlignment = Enum.TextXAlignment.Left
nodesTitle.Parent = nodesPanel

local scroll = Instance.new("ScrollingFrame")
scroll.Size = UDim2.new(1, -20, 1, -45)
scroll.Position = UDim2.fromOffset(10, 38)
scroll.BackgroundTransparency = 1
scroll.BorderSizePixel = 0
scroll.ScrollBarThickness = 4
scroll.ScrollBarImageColor3 = Color3.fromRGB(100, 105, 130)
scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
scroll.ScrollingDirection = Enum.ScrollingDirection.Y
scroll.Parent = nodesPanel

local listLayout = Instance.new("UIListLayout")
listLayout.Padding = UDim.new(0, 5)
listLayout.SortOrder = Enum.SortOrder.LayoutOrder
listLayout.Parent = scroll

local nodeEntries = {}

local function createNodeEntry(node)
    local frame = Instance.new("Frame")
    frame.Size = UDim2.new(1, -6, 0, 44)
    frame.BackgroundColor3 = Color3.fromRGB(32, 33, 42)
    frame.BackgroundTransparency = 0.1
    frame.BorderSizePixel = 0
    frame.Parent = scroll
    addCorner(frame, 7)

    local stroke = addStroke(frame, TeamColors.Neutral.Color, 1, 0.5)

    local title = Instance.new("TextLabel")
    title.Size = UDim2.fromOffset(108, 16)
    title.Position = UDim2.fromOffset(8, 5)
    title.BackgroundTransparency = 1
    title.Text = "—"
    title.TextColor3 = Color3.fromRGB(240, 240, 245)
    title.Font = Enum.Font.GothamBold
    title.TextSize = 12
    title.TextXAlignment = Enum.TextXAlignment.Left
    title.Parent = frame

    local owner = Instance.new("TextLabel")
    owner.Size = UDim2.fromOffset(160, 16)
    owner.Position = UDim2.fromOffset(8, 22)
    owner.BackgroundTransparency = 1
    owner.Text = "Нейтральный"
    owner.TextColor3 = Color3.fromRGB(200, 200, 210)
    owner.Font = Enum.Font.Gotham
    owner.TextSize = 11
    owner.TextXAlignment = Enum.TextXAlignment.Left
    owner.TextTruncate = Enum.TextTruncate.AtEnd
    owner.Parent = frame

    local info = Instance.new("TextLabel")
    info.Size = UDim2.fromOffset(140, 16)
    info.Position = UDim2.new(1, -150, 0, 5)
    info.BackgroundTransparency = 1
    info.Text = ""
    info.TextColor3 = Color3.fromRGB(150, 220, 255)
    info.Font = Enum.Font.GothamBold
    info.TextSize = 10
    info.TextXAlignment = Enum.TextXAlignment.Right
    info.Parent = frame

    local barBack = Instance.new("Frame")
    barBack.Size = UDim2.new(1, -16, 0, 4)
    barBack.Position = UDim2.new(0, 8, 1, -8)
    barBack.BackgroundColor3 = Color3.fromRGB(18, 18, 24)
    barBack.BorderSizePixel = 0
    barBack.Parent = frame
    addCorner(barBack, 2)

    local fill = Instance.new("Frame")
    fill.Size = UDim2.fromScale(1, 1)
    fill.BackgroundColor3 = TeamColors.Neutral.Color
    fill.BorderSizePixel = 0
    fill.Parent = barBack
    addCorner(fill, 2)

    return {
        frame = frame,
        stroke = stroke,
        title = title,
        owner = owner,
        info = info,
        barBack = barBack,
        fill = fill,
    }
end

local function refreshNodeList()
    local seen = {}

    for _, node in ipairs(CollectionService:GetTagged("ResourceNode")) do
        if node.Parent then
            local entry = nodeEntries[node]
            if not entry then
                entry = createNodeEntry(node)
                nodeEntries[node] = entry
            end
            seen[node] = true

            local nodeType = node:GetAttribute("NodeType")
            local ownerUserId = node:GetAttribute("OwnerUserId") or 0
            local ownerColor = node:GetAttribute("OwnerColor")
            if typeof(ownerColor) ~= "Color3" then
                ownerColor = TeamColors.Neutral.Color
            end

            local state = node:GetAttribute("State") or "Neutral"
            local nodeId = node:GetAttribute("NodeId") or ""
            local shortId = string.match(nodeId, "_(%d+)$") or ""

            entry.title.Text = (nodeType == "Warehouse" and "СКЛАД " or "ШАХТА ") .. "#" .. shortId
            entry.title.TextColor3 = ownerColor

            if ownerUserId == 0 then
                entry.owner.Text = "Нейтральный"
                entry.owner.TextColor3 = Color3.fromRGB(220, 220, 225)
            elseif ownerUserId == player.UserId then
                entry.owner.Text = "ВАШ"
                entry.owner.TextColor3 = ownerColor
            else
                entry.owner.Text = node:GetAttribute("OwnerName") or "Игрок"
                entry.owner.TextColor3 = ownerColor
            end

            entry.stroke.Color = ownerColor
            entry.stroke.Transparency = (ownerUserId == player.UserId) and 0.15 or 0.55

            if nodeType == "Warehouse" then
                local maxHarvesters = node:GetAttribute("MaxHarvesters") or ResourceConfig.Warehouse.MaxHarvesters
                local harvesters = node:GetAttribute("HarvesterCount") or 0
                local tix = node:GetAttribute("Tix") or 0
                local capacity = node:GetAttribute("Capacity") or ResourceConfig.Warehouse.Capacity
                local ratio = math.clamp(tix / math.max(1, capacity), 0, 1)

                entry.fill.Size = UDim2.fromScale(ratio, 1)
                entry.fill.BackgroundColor3 = state == "Empty" and Color3.fromRGB(255, 140, 70) or ownerColor

                if state == "Empty" then
                    entry.info.Text = "ИСТОЩЁН / EMPTY"
                    entry.info.TextColor3 = Color3.fromRGB(255, 150, 70)
                    entry.owner.Text = (ownerUserId == 0) and "Нейтральный" or "Пусто · ждёт пополнения"
                else
                    entry.info.Text = string.format("Сборщики %d/%d", harvesters, maxHarvesters)
                    entry.info.TextColor3 = Color3.fromRGB(150, 220, 255)
                end
            else
                entry.info.Text = string.format("+%d Tix/сек", ResourceConfig.Mine.IncomePerSecond)
                entry.info.TextColor3 = Color3.fromRGB(255, 220, 120)
                entry.fill.Size = UDim2.fromScale(1, 1)
                entry.fill.BackgroundColor3 = ownerColor
            end
        end
    end

    for node, entry in pairs(nodeEntries) do
        if not seen[node] then
            entry.frame:Destroy()
            nodeEntries[node] = nil
        end
    end
end

-- ============================================================
--  Прогресс захвата
-- ============================================================
local capturePanel = makePanel(root, UDim2.fromOffset(410, 92), UDim2.new(0.5, 0, 1, -18), Vector2.new(0.5, 1))
capturePanel.Visible = false
capturePanel.BackgroundTransparency = 0.03

local captureTitle = Instance.new("TextLabel")
captureTitle.Size = UDim2.new(1, -24, 0, 20)
captureTitle.Position = UDim2.fromOffset(12, 8)
captureTitle.BackgroundTransparency = 1
captureTitle.Text = "ЗАХВАТ"
captureTitle.TextColor3 = Color3.fromRGB(255, 230, 160)
captureTitle.Font = Enum.Font.GothamBold
captureTitle.TextSize = 13
captureTitle.TextXAlignment = Enum.TextXAlignment.Left
captureTitle.Parent = capturePanel

local captureName = Instance.new("TextLabel")
captureName.Size = UDim2.new(1, -24, 0, 18)
captureName.Position = UDim2.fromOffset(12, 27)
captureName.BackgroundTransparency = 1
captureName.Text = ""
captureName.TextColor3 = Color3.fromRGB(230, 235, 245)
captureName.Font = Enum.Font.Gotham
captureName.TextSize = 13
captureName.TextXAlignment = Enum.TextXAlignment.Left
captureName.Parent = capturePanel

local captureBarBack = Instance.new("Frame")
captureBarBack.Size = UDim2.new(1, -24, 0, 12)
captureBarBack.Position = UDim2.fromOffset(12, 52)
captureBarBack.BackgroundColor3 = Color3.fromRGB(20, 20, 26)
captureBarBack.BorderSizePixel = 0
captureBarBack.Parent = capturePanel
addCorner(captureBarBack, 6)

local captureFill = Instance.new("Frame")
captureFill.Size = UDim2.fromScale(0, 1)
captureFill.BackgroundColor3 = Color3.fromRGB(255, 220, 120)
captureFill.BorderSizePixel = 0
captureFill.Parent = captureBarBack
addCorner(captureFill, 6)

local capturePercent = Instance.new("TextLabel")
capturePercent.Size = UDim2.new(1, -24, 0, 16)
capturePercent.Position = UDim2.fromOffset(12, 68)
capturePercent.BackgroundTransparency = 1
capturePercent.Text = "0%"
capturePercent.TextColor3 = Color3.fromRGB(200, 205, 220)
capturePercent.Font = Enum.Font.GothamBold
capturePercent.TextSize = 12
capturePercent.TextXAlignment = Enum.TextXAlignment.Left
capturePercent.Parent = capturePanel

-- ============================================================
--  Панель сборщиков
-- ============================================================
local harvesterPanel = makePanel(root, UDim2.fromOffset(300, 132), UDim2.new(0, 18, 1, -18), Vector2.new(0, 1))

local harvesterTitle = Instance.new("TextLabel")
harvesterTitle.Size = UDim2.new(1, -24, 0, 20)
harvesterTitle.Position = UDim2.fromOffset(12, 8)
harvesterTitle.BackgroundTransparency = 1
harvesterTitle.Text = "СБОРЩИКИ"
harvesterTitle.TextColor3 = Color3.fromRGB(160, 220, 255)
harvesterTitle.Font = Enum.Font.GothamBold
harvesterTitle.TextSize = 13
harvesterTitle.TextXAlignment = Enum.TextXAlignment.Left
harvesterTitle.Parent = harvesterPanel

local harvesterInfo = Instance.new("TextLabel")
harvesterInfo.Size = UDim2.new(1, -24, 0, 20)
harvesterInfo.Position = UDim2.fromOffset(12, 30)
harvesterInfo.BackgroundTransparency = 1
harvesterInfo.Text = "0 / 0 · без склада"
harvesterInfo.TextColor3 = Color3.fromRGB(210, 215, 230)
harvesterInfo.Font = Enum.Font.Gotham
harvesterInfo.TextSize = 12
harvesterInfo.TextXAlignment = Enum.TextXAlignment.Left
harvesterInfo.Parent = harvesterPanel

local hireButton = Instance.new("TextButton")
hireButton.Size = UDim2.new(1, -24, 0, 38)
hireButton.Position = UDim2.fromOffset(12, 64)
hireButton.BackgroundColor3 = Color3.fromRGB(52, 108, 148)
hireButton.Text = string.format("НАНЯТЬ — %d TIX  [H]", ResourceConfig.Harvester.CostTix)
hireButton.TextColor3 = Color3.fromRGB(245, 250, 255)
hireButton.Font = Enum.Font.GothamBold
hireButton.TextSize = 13
hireButton.AutoButtonColor = false
hireButton.Parent = harvesterPanel
addCorner(hireButton, 8)

local harvesterHint = Instance.new("TextLabel")
harvesterHint.Size = UDim2.new(1, -24, 0, 16)
harvesterHint.Position = UDim2.fromOffset(12, 106)
harvesterHint.BackgroundTransparency = 1
harvesterHint.Text = "Сборщик сам найдёт ваш свободный склад (до 3)."
harvesterHint.TextColor3 = Color3.fromRGB(150, 155, 175)
harvesterHint.Font = Enum.Font.Gotham
harvesterHint.TextSize = 10
harvesterHint.TextXAlignment = Enum.TextXAlignment.Left
harvesterHint.Parent = harvesterPanel

-- ============================================================
--  Панель юнитов перенесена в CNCSidebar.lua (вкладки в стиле C&C3).
--  Здесь оставлены только уведомления и служебные панели.
-- ============================================================

-- ============================================================
--  Уведомления
-- ============================================================
local notificationStack = Instance.new("Frame")
notificationStack.Size = UDim2.fromOffset(480, 260)
notificationStack.Position = UDim2.new(0.5, 0, 0, 16)
notificationStack.AnchorPoint = Vector2.new(0.5, 0)
notificationStack.BackgroundTransparency = 1
notificationStack.Parent = root

local notificationLayout = Instance.new("UIListLayout")
notificationLayout.Padding = UDim.new(0, 6)
notificationLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
notificationLayout.Parent = notificationStack

local function showNotification(payload)
    if type(payload) ~= "table" then
        return
    end

    local color = payload.color
    if typeof(color) ~= "Color3" then
        color = Color3.fromRGB(140, 200, 255)
    end

    local frame = Instance.new("Frame")
    frame.Size = UDim2.fromOffset(430, 36)
    frame.BackgroundColor3 = Color3.fromRGB(18, 19, 26)
    frame.BackgroundTransparency = 0.1
    frame.BorderSizePixel = 0
    frame.Parent = notificationStack
    addCorner(frame, 8)
    addStroke(frame, color, 1, 0.35)

    local accent = Instance.new("Frame")
    accent.Size = UDim2.new(0, 4, 1, -8)
    accent.Position = UDim2.new(0, 8, 0, 4)
    accent.BackgroundColor3 = color
    accent.BorderSizePixel = 0
    accent.Parent = frame
    addCorner(accent, 2)

    local label = Instance.new("TextLabel")
    label.Size = UDim2.new(1, -32, 1, 0)
    label.Position = UDim2.fromOffset(20, 0)
    label.BackgroundTransparency = 1
    label.Text = payload.text or ""
    label.TextColor3 = Color3.fromRGB(240, 242, 250)
    label.Font = Enum.Font.Gotham
    label.TextSize = 13
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.TextTruncate = Enum.TextTruncate.AtEnd
    label.Parent = frame

    task.delay(3.4, function()
        if not frame.Parent then
            return
        end
        TweenService:Create(frame, TweenInfo.new(0.35), {
            BackgroundTransparency = 1,
        }):Play()
        TweenService:Create(label, TweenInfo.new(0.35), {
            TextTransparency = 1,
        }):Play()
        task.wait(0.4)
        frame:Destroy()
    end)
end

notifyRemote.OnClientEvent:Connect(showNotification)

-- ============================================================
--  Обновление данных
-- ============================================================
local displayTix = 0
local updateAccumulator = 0

local function nearestNodeInRange()
    local character = player.Character
    local rootPart = character and character:FindFirstChild("HumanoidRootPart")
    if not rootPart then
        return nil
    end

    local best, bestDistance = nil, math.huge

    for _, node in ipairs(CollectionService:GetTagged("ResourceNode")) do
        if node.Parent and node.PrimaryPart then
            local nodeType = node:GetAttribute("NodeType")
            local cfg = ResourceConfig.GetNodeConfig(nodeType)
            if cfg then
                local distance = (node.PrimaryPart.Position - rootPart.Position).Magnitude
                if distance <= cfg.CaptureRadius + 4 and distance < bestDistance then
                    best = node
                    bestDistance = distance
                end
            end
        end
    end

    return best, bestDistance
end

local function refreshCapturePanel()
    local node = nearestNodeInRange()

    -- Если персонаж далеко, но именно мы захватываем точку — тоже показываем.
    if not node then
        for _, candidate in ipairs(CollectionService:GetTagged("ResourceNode")) do
            if candidate:GetAttribute("CaptureUserId") == player.UserId then
                node = candidate
                break
            end
        end
    end

    if not node then
        capturePanel.Visible = false
        return
    end

    local progress = node:GetAttribute("CaptureProgress") or 0
    local ownerUserId = node:GetAttribute("OwnerUserId") or 0
    if ownerUserId == player.UserId and progress <= 0.001 then
        capturePanel.Visible = false
        return
    end

    capturePanel.Visible = true

    local nodeType = node:GetAttribute("NodeType")
    local title = (nodeType == "Warehouse") and "ЗАХВАТ СКЛАДА" or "ЗАХВАТ ШАХТЫ"
    local state = node:GetAttribute("State")
    captureTitle.Text = state == "Empty" and "СКЛАД ИСТОЩЁН / EMPTY" or title
    captureName.Text = "Удерживайте позицию рядом с точкой"

    captureFill.Size = UDim2.fromScale(math.clamp(progress, 0, 1), 1)
    capturePercent.Text = string.format("%d%%", math.floor(progress * 100 + 0.5))

    local color = node:GetAttribute("OwnerColor")
    if typeof(color) ~= "Color3" or (node:GetAttribute("OwnerUserId") or 0) == 0 then
        color = TeamColors.GetPlayerColor(player)
    end
    captureFill.BackgroundColor3 = color
end

local function refreshHarvesterPanel()
    local total, bound = 0, 0
    for _, model in ipairs(CollectionService:GetTagged("Harvester")) do
        if model.Parent and model:GetAttribute("OwnerUserId") == player.UserId then
            total += 1
            if model:GetAttribute("State") == "Working" then
                bound += 1
            end
        end
    end

    harvesterInfo.Text = string.format("%d / %d · привязано: %d", total, ResourceConfig.Harvester.MaxPerPlayer, bound)

    local tix = player:GetAttribute("Tix") or 0
    local canAfford = tix >= ResourceConfig.Harvester.CostTix and total < ResourceConfig.Harvester.MaxPerPlayer
    hireButton.BackgroundColor3 = canAfford and Color3.fromRGB(52, 108, 148) or Color3.fromRGB(55, 55, 65)
    hireButton.TextColor3 = canAfford and Color3.fromRGB(245, 250, 255) or Color3.fromRGB(150, 150, 165)
end

local function updateHud()
    root.Visible = workspace:FindFirstChild("ResourceNodes") ~= nil
    if not root.Visible then
        return
    end

    local targetTix = player:GetAttribute("Tix") or 0
    displayTix += (targetTix - displayTix) * 0.35
    if math.abs(targetTix - displayTix) < 0.5 then
        displayTix = targetTix
    end
    tixValue.Text = formatNumber(displayTix)

    local income = player:GetAttribute("IncomePerSecond") or 0
    incomeLabel.Text = string.format("+%d/сек", income)
    incomeLabel.TextColor3 = income > 0 and Color3.fromRGB(130, 230, 150) or Color3.fromRGB(140, 140, 155)

    local color = player:GetAttribute("TeamColor")
    if typeof(color) ~= "Color3" then
        color = TeamColors.Neutral.Color
    end
    colorSwatch.BackgroundColor3 = color
    colorLabel.Text = "Цвет: " .. (player:GetAttribute("TeamColorDisplay") or "—")

    local mode = player:GetAttribute("GameMode") or GameConfig.DefaultGameMode
    modeLabel.Text = GameConfig.GetGameMode(mode).DisplayName
end

hireButton.MouseButton1Click:Connect(function()
    if root.Visible then
        buildHarvesterRemote:FireServer()
    end
end)

UserInputService.InputBegan:Connect(function(input, gameProcessed)
    if gameProcessed then
        return
    end
    if input.KeyCode == Enum.KeyCode.H and root.Visible then
        buildHarvesterRemote:FireServer()
    end
end)

RunService.Heartbeat:Connect(function(dt)
    updateAccumulator += dt
    if updateAccumulator < 0.2 then
        return
    end
    updateAccumulator = 0

    updateHud()
    if root.Visible then
        refreshNodeList()
        refreshCapturePanel()
        refreshHarvesterPanel()
    end
end)

-- Плавное появление HUD, когда появляются точки.
task.spawn(function()
    while screenGui.Parent do
        if root.Visible and root.BackgroundTransparency == 1 then
            root.BackgroundTransparency = 1
        end
        task.wait(0.5)
    end
end)
