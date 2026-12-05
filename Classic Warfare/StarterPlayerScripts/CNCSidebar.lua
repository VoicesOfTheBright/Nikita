-- CNCSidebar.lua (LocalScript)
-- Боковая панель в стиле C&C3: Tiberium Wars.
--   * Пять вкладок: Постройки / Оборона / Пехота / Наземная техника / Воздушная техника.
--   * Цвет панели зависит от фракции (Noobs: синий→зелёный, Guests: красный→чёрный).
--   * Рендеры кнопок берутся из data.Render или ReplicatedStorage.Renders.
--   * ЛКМ по своей производящей постройке — выбор; ПКМ по земле — точка сбора.
--   * Флажок точки сбора виден ТОЛЬКО владельцу (рисуется локально).
--   * Круг вокруг постройки окрашен в цвет КОМАНДЫ (TeamColor), не фракции.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local CollectionService = game:GetService("CollectionService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local TeamColors = require(ReplicatedStorage:WaitForChild("TeamColors"))
local InterfaceTheme = require(ReplicatedStorage:WaitForChild("InterfaceTheme"))
local BuildingTypes = require(ReplicatedStorage:WaitForChild("BuildingTypes"))
local UnitTypes = require(ReplicatedStorage:WaitForChild("UnitTypes"))
local UpgradeTypes = require(ReplicatedStorage:WaitForChild("UpgradeTypes"))
local Progression = require(ReplicatedStorage:WaitForChild("Progression"))
local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig"))

local remotes = ReplicatedStorage:WaitForChild("Remotes")

local function getRemote(name)
    local remote = remotes:FindFirstChild(name)
    while not (remote and remote:IsA("RemoteEvent")) do
        task.wait(0.2)
        remote = remotes:FindFirstChild(name)
    end
    return remote
end

local placeBuildingRemote = getRemote("PlaceBuilding")
local trainUnitRemote = getRemote("TrainUnit")
local cancelProductionRemote = getRemote("CancelProduction")
local setRallyPointRemote = getRemote("SetRallyPoint")
local purchaseUpgradeRemote = getRemote("PurchaseUpgrade")
local useSuperAbilityRemote = getRemote("UseSuperAbility")

-- ============================================================
--  Мелкие хелперы
-- ============================================================
local function newInstance(className, properties, parent)
    local instance = Instance.new(className)
    if properties then
        for key, value in pairs(properties) do
            instance[key] = value
        end
    end
    if parent then
        instance.Parent = parent
    end
    return instance
end

local function addCorner(gui, radius)
    return newInstance("UICorner", { CornerRadius = UDim.new(0, radius or 8) }, gui)
end

local function addStroke(gui, color, thickness, transparency, mode)
    return newInstance("UIStroke", {
        Color = color,
        Thickness = thickness or 1,
        Transparency = transparency or 0,
        ApplyStrokeMode = mode or Enum.ApplyStrokeMode.Border,
    }, gui)
end

local function formatNumber(value)
    local text = tostring(math.floor(tonumber(value) or 0))
    local result, count
    repeat
        text, count = string.gsub(text, "^(-?%d+)(%d%d%d)", "%1 %2")
    until count == 0
    return text
end

local function iconRect(container, position, size, color, radius)
    local frame = newInstance("Frame", {
        Position = UDim2.fromScale(position.X, position.Y),
        Size = UDim2.fromScale(size.X, size.Y),
        BackgroundColor3 = color,
        BackgroundTransparency = 0,
        BorderSizePixel = 0,
    }, container)
    if radius then
        addCorner(frame, radius)
    end
    return frame
end

-- Процедурные иконки вкладок (рисуются из Frame, без внешних ассетов).
local function paintIcon(container, kind, color, dimColor)
    if kind == "structure" then
        iconRect(container, Vector2.new(0.16, 0.34), Vector2.new(0.68, 0.14), color, 1)
        iconRect(container, Vector2.new(0.24, 0.48), Vector2.new(0.52, 0.34), dimColor, 1)
        iconRect(container, Vector2.new(0.45, 0.64), Vector2.new(0.1, 0.18), color, 1)
    elseif kind == "defense" then
        iconRect(container, Vector2.new(0.28, 0.14), Vector2.new(0.1, 0.1), color, 1)
        iconRect(container, Vector2.new(0.45, 0.14), Vector2.new(0.1, 0.1), color, 1)
        iconRect(container, Vector2.new(0.62, 0.14), Vector2.new(0.1, 0.1), color, 1)
        iconRect(container, Vector2.new(0.3, 0.24), Vector2.new(0.4, 0.1), color, 1)
        iconRect(container, Vector2.new(0.34, 0.34), Vector2.new(0.32, 0.42), dimColor, 1)
        iconRect(container, Vector2.new(0.44, 0.52), Vector2.new(0.12, 0.16), color, 1)
    elseif kind == "infantry" then
        local head = iconRect(container, Vector2.new(0.41, 0.12), Vector2.new(0.18, 0.18), color)
        addCorner(head, 999)
        iconRect(container, Vector2.new(0.34, 0.36), Vector2.new(0.32, 0.3), dimColor, 1)
        iconRect(container, Vector2.new(0.36, 0.68), Vector2.new(0.1, 0.22), color, 1)
        iconRect(container, Vector2.new(0.54, 0.68), Vector2.new(0.1, 0.22), color, 1)
    elseif kind == "vehicle" then
        iconRect(container, Vector2.new(0.16, 0.5), Vector2.new(0.68, 0.2), color, 1)
        local turret = iconRect(container, Vector2.new(0.42, 0.32), Vector2.new(0.2, 0.2), dimColor)
        addCorner(turret, 999)
        iconRect(container, Vector2.new(0.6, 0.38), Vector2.new(0.26, 0.06), color, 1)
        local wheel1 = iconRect(container, Vector2.new(0.26, 0.7), Vector2.new(0.14, 0.14), dimColor)
        addCorner(wheel1, 999)
        local wheel2 = iconRect(container, Vector2.new(0.58, 0.7), Vector2.new(0.14, 0.14), dimColor)
        addCorner(wheel2, 999)
    elseif kind == "aircraft" then
        iconRect(container, Vector2.new(0.1, 0.5), Vector2.new(0.8, 0.08), color, 1)
        iconRect(container, Vector2.new(0.43, 0.3), Vector2.new(0.14, 0.4), dimColor, 1)
        iconRect(container, Vector2.new(0.32, 0.66), Vector2.new(0.36, 0.07), color, 1)
        iconRect(container, Vector2.new(0.47, 0.23), Vector2.new(0.06, 0.1), color, 1)
    elseif kind == "super" then
        -- Корона супер-юнита.
        iconRect(container, Vector2.new(0.18, 0.62), Vector2.new(0.64, 0.16), dimColor, 1)
        iconRect(container, Vector2.new(0.24, 0.4), Vector2.new(0.12, 0.24), color, 1)
        iconRect(container, Vector2.new(0.44, 0.3), Vector2.new(0.12, 0.34), color, 1)
        iconRect(container, Vector2.new(0.64, 0.4), Vector2.new(0.12, 0.24), color, 1)
        iconRect(container, Vector2.new(0.3, 0.78), Vector2.new(0.4, 0.07), color, 1)
    end
end

-- ============================================================
--  Состояние
-- ============================================================
local SIDEBAR_WIDTH = 304
local BASE_HEIGHT = 900

local state = {
    faction = player:GetAttribute("Faction") or "Noobs",
    tab = "Structures",
    cards = {},
    selected = nil,
    placing = nil,
    queue = {},
    hover = nil,
    lastPlace = 0,
    ownedBuildings = {},
    selectedUpgrades = nil,
    superType = nil,
    abilityData = nil,
    abilityTargeting = false,
    abilityTarget = nil,
    bottomMode = "help",
}

local theme = InterfaceTheme.Get(state.faction)
local currentTeamColor = TeamColors.GetPlayerColor(player)

local showTooltip
local hideTooltip
local setTab
local onCardActivated
local applyTheme
local updateTabs
local updateVisibility
local updateGhost
local updateQueueProgress
local updateMinimap
local updateMoney
local validateSelection
local syncRallyFlags
local clearGhost
local updateBottomPanels
local refreshUpgradePanel
local refreshAbilityPanel
local cancelAbilityTargeting

-- ============================================================
--  Корневой интерфейс
-- ============================================================
local screenGui = newInstance("ScreenGui", {
    Name = "CNCSidebar",
    ResetOnSpawn = false,
    IgnoreGuiInset = true,
    DisplayOrder = 30,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}, playerGui)

local root = newInstance("Frame", {
    Name = "Root",
    Size = UDim2.fromScale(1, 1),
    BackgroundTransparency = 1,
    Visible = false,
}, screenGui)

local sidebar = newInstance("Frame", {
    Name = "Sidebar",
    AnchorPoint = Vector2.new(1, 0),
    Position = UDim2.fromScale(1, 0),
    Size = UDim2.new(0, SIDEBAR_WIDTH, 1, 0),
    BackgroundColor3 = theme.Panel,
    BorderSizePixel = 0,
    ClipsDescendants = true,
}, root)

local uiScale = newInstance("UIScale", {}, sidebar)

local sidebarGradient = newInstance("UIGradient", {
    Color = InterfaceTheme.SidebarSequence(theme),
    Rotation = 0,
}, sidebar)

-- Затемнение поверх градиента, чтобы текст всегда читался.
newInstance("Frame", {
    Size = UDim2.fromScale(1, 1),
    BackgroundColor3 = Color3.fromRGB(3, 5, 7),
    BackgroundTransparency = 0.52,
    BorderSizePixel = 0,
}, sidebar)

local sidebarStroke = addStroke(sidebar, theme.Border, 1.5, 0.1)

-- Светящаяся кромка панели.
local edgeBar = newInstance("Frame", {
    Size = UDim2.new(0, 3, 1, 0),
    BackgroundColor3 = theme.Accent,
    BorderSizePixel = 0,
}, sidebar)
local edgeGradient = newInstance("UIGradient", {
    Color = InterfaceTheme.AccentSequence(theme),
    Rotation = 90,
}, edgeBar)

-- ============================================================
--  Шапка: эмблема фракции
-- ============================================================
local header = newInstance("Frame", {
    Position = UDim2.fromOffset(10, 8),
    Size = UDim2.new(1, -20, 0, 34),
    BackgroundColor3 = theme.Panel,
    BackgroundTransparency = 0.25,
    BorderSizePixel = 0,
}, sidebar)
addCorner(header, 4)
local headerGradient = newInstance("UIGradient", {
    Color = InterfaceTheme.AccentSequence(theme),
    Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0.72),
        NumberSequenceKeypoint.new(0.5, 0.88),
        NumberSequenceKeypoint.new(1, 0.72),
    }),
    Rotation = 0,
}, header)
local headerStroke = addStroke(header, theme.Border, 1, 0.35)

local emblem = newInstance("Frame", {
    Position = UDim2.fromOffset(5, 4),
    Size = UDim2.fromOffset(26, 26),
    BackgroundColor3 = theme.Accent,
    BorderSizePixel = 0,
}, header)
addCorner(emblem, 4)
local emblemLabel = newInstance("TextLabel", {
    Size = UDim2.fromScale(1, 1),
    BackgroundTransparency = 1,
    Text = string.sub(theme.DisplayName, 1, 1),
    Font = Enum.Font.GothamBlack,
    TextSize = 16,
    TextColor3 = theme.Panel,
}, emblem)

local factionLabel = newInstance("TextLabel", {
    Position = UDim2.fromOffset(38, 3),
    Size = UDim2.new(1, -50, 0, 16),
    BackgroundTransparency = 1,
    Text = theme.DisplayName,
    Font = Enum.Font.GothamBlack,
    TextSize = 14,
    TextColor3 = theme.Text,
    TextXAlignment = Enum.TextXAlignment.Left,
}, header)

local playerLabel = newInstance("TextLabel", {
    Position = UDim2.fromOffset(38, 18),
    Size = UDim2.new(1, -50, 0, 13),
    BackgroundTransparency = 1,
    Text = player.DisplayName,
    Font = Enum.Font.Gotham,
    TextSize = 10,
    TextColor3 = theme.SubText,
    TextXAlignment = Enum.TextXAlignment.Left,
    TextTruncate = Enum.TextTruncate.AtEnd,
}, header)

local teamChip = newInstance("Frame", {
    AnchorPoint = Vector2.new(1, 0),
    Position = UDim2.new(1, -6, 0, 4),
    Size = UDim2.fromOffset(5, 26),
    BackgroundColor3 = currentTeamColor,
    BorderSizePixel = 0,
}, header)
addCorner(teamChip, 2)

-- ============================================================
--  Миникарта / радар
-- ============================================================
local minimapPanel = newInstance("Frame", {
    Position = UDim2.fromOffset(10, 48),
    Size = UDim2.new(1, -20, 0, 150),
    BackgroundColor3 = theme.Panel,
    BackgroundTransparency = 0.08,
    BorderSizePixel = 0,
}, sidebar)
addCorner(minimapPanel, 4)
local minimapStroke = addStroke(minimapPanel, theme.Border, 1, 0.25)

local minimapTitle = newInstance("TextLabel", {
    Position = UDim2.fromOffset(7, 2),
    Size = UDim2.new(1, -14, 0, 12),
    BackgroundTransparency = 1,
    Text = "ТАКТИЧЕСКАЯ КАРТА",
    Font = Enum.Font.GothamBold,
    TextSize = 9,
    TextColor3 = theme.SubText,
    TextXAlignment = Enum.TextXAlignment.Left,
}, minimapPanel)

local minimapView = newInstance("Frame", {
    Position = UDim2.fromOffset(5, 16),
    Size = UDim2.new(1, -10, 1, -21),
    BackgroundColor3 = theme.Minimap,
    BorderSizePixel = 0,
    ClipsDescendants = true,
}, minimapPanel)
addCorner(minimapView, 2)
local minimapViewStroke = addStroke(minimapView, theme.Border, 1, 0.55)

local mapGridLines = {}
for i = 1, 3 do
    table.insert(mapGridLines, newInstance("Frame", {
        Position = UDim2.fromScale(i / 4, 0),
        Size = UDim2.new(0, 1, 1, 0),
        BackgroundColor3 = theme.Border,
        BackgroundTransparency = 0.8,
        BorderSizePixel = 0,
    }, minimapView))
end
for i = 1, 2 do
    table.insert(mapGridLines, newInstance("Frame", {
        Position = UDim2.fromScale(0, i / 3),
        Size = UDim2.new(1, 0, 0, 1),
        BackgroundColor3 = theme.Border,
        BackgroundTransparency = 0.8,
        BorderSizePixel = 0,
    }, minimapView))
end

local mapDots = newInstance("Frame", {
    Size = UDim2.fromScale(1, 1),
    BackgroundTransparency = 1,
}, minimapView)

local minimapCorner = newInstance("TextLabel", {
    AnchorPoint = Vector2.new(1, 1),
    Position = UDim2.new(1, -4, 1, -2),
    Size = UDim2.fromOffset(22, 10),
    BackgroundTransparency = 1,
    Text = "N",
    Font = Enum.Font.GothamBlack,
    TextSize = 9,
    TextColor3 = theme.SubText,
    TextTransparency = 0.35,
}, minimapView)

-- ============================================================
--  Казна
-- ============================================================
local creditsPanel = newInstance("Frame", {
    Position = UDim2.fromOffset(10, 202),
    Size = UDim2.new(1, -20, 0, 44),
    BackgroundColor3 = theme.Panel,
    BackgroundTransparency = 0.12,
    BorderSizePixel = 0,
}, sidebar)
addCorner(creditsPanel, 4)
local creditsStroke = addStroke(creditsPanel, theme.Border, 1, 0.3)
local creditsGradient = newInstance("UIGradient", {
    Color = InterfaceTheme.ButtonSequence(theme),
    Rotation = 0,
}, creditsPanel)

local tixCaption = newInstance("TextLabel", {
    Position = UDim2.fromOffset(8, 3),
    Size = UDim2.new(1, -16, 0, 11),
    BackgroundTransparency = 1,
    Text = "КАЗНА · TIX",
    Font = Enum.Font.GothamBold,
    TextSize = 9,
    TextColor3 = theme.SubText,
    TextXAlignment = Enum.TextXAlignment.Left,
}, creditsPanel)

local moneyLabel = newInstance("TextLabel", {
    Position = UDim2.fromOffset(8, 12),
    Size = UDim2.new(1, -140, 0, 28),
    BackgroundTransparency = 1,
    Text = "0",
    Font = Enum.Font.GothamBlack,
    TextSize = 24,
    TextColor3 = theme.Money,
    TextXAlignment = Enum.TextXAlignment.Left,
}, creditsPanel)

local incomeLabel = newInstance("TextLabel", {
    AnchorPoint = Vector2.new(1, 0),
    Position = UDim2.new(1, -8, 0, 8),
    Size = UDim2.fromOffset(130, 14),
    BackgroundTransparency = 1,
    Text = "+0/сек",
    Font = Enum.Font.GothamBold,
    TextSize = 11,
    TextColor3 = theme.Success,
    TextXAlignment = Enum.TextXAlignment.Right,
}, creditsPanel)

local harvesterLabel = newInstance("TextLabel", {
    AnchorPoint = Vector2.new(1, 0),
    Position = UDim2.new(1, -8, 0, 24),
    Size = UDim2.fromOffset(150, 12),
    BackgroundTransparency = 1,
    Text = "СБОРЩИКИ 0/0",
    Font = Enum.Font.Gotham,
    TextSize = 9,
    TextColor3 = theme.SubText,
    TextXAlignment = Enum.TextXAlignment.Right,
}, creditsPanel)

-- ============================================================
--  Вертикальные вкладки (левая кромка панели)
-- ============================================================
local tabColumn = newInstance("Frame", {
    Position = UDim2.fromOffset(10, 262),
    Size = UDim2.fromOffset(44, 300),
    BackgroundTransparency = 1,
}, sidebar)

local tabButtons = {}
local TAB_HEIGHT = 46
local TAB_GAP = 4

for index, categoryId in ipairs(InterfaceTheme.TabOrder) do
    local definition = InterfaceTheme.Categories[categoryId]

    local button = newInstance("TextButton", {
        Name = categoryId,
        Position = UDim2.fromOffset(0, (index - 1) * (TAB_HEIGHT + TAB_GAP)),
        Size = UDim2.fromOffset(44, TAB_HEIGHT),
        BackgroundColor3 = theme.TabIdle,
        BackgroundTransparency = 0.05,
        Text = "",
        AutoButtonColor = false,
        BorderSizePixel = 0,
    }, tabColumn)
    addCorner(button, 4)
    local stroke = addStroke(button, theme.Border, 1, 0.5)

    local icon = newInstance("Frame", {
        Position = UDim2.fromOffset(13, 4),
        Size = UDim2.fromOffset(18, 18),
        BackgroundTransparency = 1,
    }, button)
    paintIcon(icon, definition.Icon, theme.Accent, theme.SubText)

    local label = newInstance("TextLabel", {
        Position = UDim2.fromOffset(0, 30),
        Size = UDim2.new(1, 0, 0, 11),
        BackgroundTransparency = 1,
        Text = definition.Short,
        Font = Enum.Font.GothamBold,
        TextSize = 7,
        TextColor3 = theme.SubText,
        TextXAlignment = Enum.TextXAlignment.Center,
    }, button)

    local marker = newInstance("Frame", {
        Position = UDim2.fromOffset(1, 7),
        Size = UDim2.fromOffset(3, 32),
        BackgroundColor3 = theme.Accent,
        BorderSizePixel = 0,
        Visible = false,
    }, button)
    addCorner(marker, 2)

    tabButtons[categoryId] = {
        button = button,
        stroke = stroke,
        icon = icon,
        label = label,
        marker = marker,
        definition = definition,
    }

    button.MouseButton1Click:Connect(function()
        if setTab then
            setTab(categoryId)
        end
    end)

    button.MouseEnter:Connect(function()
        if showTooltip then
            showTooltip({
                title = definition.Label,
                subtitle = "ВКЛАДКА",
                stats = "",
                description = definition.Hint,
                cost = "",
                hint = "Нажмите, чтобы открыть категорию",
            })
        end
    end)
    button.MouseLeave:Connect(function()
        if hideTooltip then
            hideTooltip()
        end
    end)
end

-- Заголовок текущей вкладки.
local categoryHeader = newInstance("Frame", {
    Position = UDim2.fromOffset(60, 262),
    Size = UDim2.new(0, 234, 0, 18),
    BackgroundTransparency = 1,
}, sidebar)

local categoryLabel = newInstance("TextLabel", {
    Size = UDim2.new(0.62, 0, 1, 0),
    BackgroundTransparency = 1,
    Text = "ПОСТРОЙКИ",
    Font = Enum.Font.GothamBlack,
    TextSize = 12,
    TextColor3 = theme.Accent,
    TextXAlignment = Enum.TextXAlignment.Left,
    TextTruncate = Enum.TextTruncate.AtEnd,
}, categoryHeader)

local categoryHint = newInstance("TextLabel", {
    AnchorPoint = Vector2.new(1, 0),
    Position = UDim2.new(1, 0, 0, 1),
    Size = UDim2.new(0.38, 0, 1, 0),
    BackgroundTransparency = 1,
    Text = "ЛКМ — выбрать",
    Font = Enum.Font.Gotham,
    TextSize = 8,
    TextColor3 = theme.SubText,
    TextXAlignment = Enum.TextXAlignment.Right,
    TextTruncate = Enum.TextTruncate.AtEnd,
}, categoryHeader)

-- ============================================================
--  Сетка кнопок постройки/производства
-- ============================================================
local grid = newInstance("ScrollingFrame", {
    Position = UDim2.fromOffset(60, 284),
    Size = UDim2.new(0, 234, 0, 252),
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    ScrollBarThickness = 3,
    ScrollBarImageColor3 = theme.Border,
    CanvasSize = UDim2.new(0, 0, 0, 0),
    AutomaticCanvasSize = Enum.AutomaticSize.Y,
    ScrollingDirection = Enum.ScrollingDirection.Y,
    ClipsDescendants = true,
}, sidebar)

local gridLayout = newInstance("UIGridLayout", {
    CellSize = UDim2.fromOffset(72, 72),
    CellPadding = UDim2.fromOffset(4, 4),
    SortOrder = Enum.SortOrder.LayoutOrder,
    HorizontalAlignment = Enum.HorizontalAlignment.Left,
}, grid)

-- Строка состояния выбранной постройки.
local selectionBar = newInstance("Frame", {
    Position = UDim2.fromOffset(60, 540),
    Size = UDim2.new(0, 234, 0, 20),
    BackgroundColor3 = theme.Panel,
    BackgroundTransparency = 0.25,
    BorderSizePixel = 0,
}, sidebar)
addCorner(selectionBar, 3)
local selectionStroke = addStroke(selectionBar, theme.Border, 1, 0.5)

local selectionLabel = newInstance("TextLabel", {
    Position = UDim2.fromOffset(6, 0),
    Size = UDim2.new(1, -12, 1, 0),
    BackgroundTransparency = 1,
    Text = "ПОСТРОЙКА НЕ ВЫБРАНА",
    Font = Enum.Font.GothamBold,
    TextSize = 9,
    TextColor3 = theme.SubText,
    TextXAlignment = Enum.TextXAlignment.Left,
    TextTruncate = Enum.TextTruncate.AtEnd,
}, selectionBar)

-- ============================================================
--  Очередь производства
-- ============================================================
local queuePanel = newInstance("Frame", {
    Position = UDim2.fromOffset(10, 564),
    Size = UDim2.new(1, -20, 0, 60),
    BackgroundColor3 = theme.Panel,
    BackgroundTransparency = 0.15,
    BorderSizePixel = 0,
}, sidebar)
addCorner(queuePanel, 4)
local queueStroke = addStroke(queuePanel, theme.Border, 1, 0.35)

local queueTitle = newInstance("TextLabel", {
    Position = UDim2.fromOffset(7, 1),
    Size = UDim2.new(1, -14, 0, 12),
    BackgroundTransparency = 1,
    Text = "ОЧЕРЕДЬ ПРОИЗВОДСТВА",
    Font = Enum.Font.GothamBold,
    TextSize = 9,
    TextColor3 = theme.SubText,
    TextXAlignment = Enum.TextXAlignment.Left,
}, queuePanel)

local queueHint = newInstance("TextLabel", {
    AnchorPoint = Vector2.new(1, 0),
    Position = UDim2.new(1, -7, 0, 1),
    Size = UDim2.fromOffset(120, 12),
    BackgroundTransparency = 1,
    Text = "ЛКМ — отменить",
    Font = Enum.Font.Gotham,
    TextSize = 8,
    TextColor3 = theme.SubText,
    TextXAlignment = Enum.TextXAlignment.Right,
}, queuePanel)

local queueSlots = {}
for index = 1, 5 do
    local slot = newInstance("TextButton", {
        Position = UDim2.fromOffset(6 + (index - 1) * 55, 17),
        Size = UDim2.fromOffset(51, 38),
        BackgroundColor3 = theme.ButtonBase,
        BackgroundTransparency = 0.05,
        Text = "",
        AutoButtonColor = false,
        BorderSizePixel = 0,
        ClipsDescendants = true,
        Visible = false,
    }, queuePanel)
    addCorner(slot, 3)
    local stroke = addStroke(slot, theme.Border, 1, 0.4)

    local thumb = newInstance("Frame", {
        Position = UDim2.fromOffset(2, 2),
        Size = UDim2.new(1, -4, 0, 23),
        BackgroundTransparency = 0.35,
        BackgroundColor3 = Color3.fromRGB(6, 10, 8),
        BorderSizePixel = 0,
        ClipsDescendants = true,
    }, slot)
    addCorner(thumb, 2)

    local progressBack = newInstance("Frame", {
        Position = UDim2.new(0, 2, 1, -9),
        Size = UDim2.new(1, -4, 0, 5),
        BackgroundColor3 = Color3.fromRGB(8, 10, 12),
        BorderSizePixel = 0,
    }, slot)
    addCorner(progressBack, 2)

    local progress = newInstance("Frame", {
        Size = UDim2.new(0, 0, 1, 0),
        BackgroundColor3 = theme.Accent,
        BorderSizePixel = 0,
    }, progressBack)
    addCorner(progress, 2)

    local indexLabel = newInstance("TextLabel", {
        AnchorPoint = Vector2.new(1, 0),
        Position = UDim2.new(1, -2, 0, 18),
        Size = UDim2.fromOffset(14, 12),
        BackgroundTransparency = 1,
        Text = "",
        Font = Enum.Font.GothamBlack,
        TextSize = 9,
        TextColor3 = theme.SubText,
        TextXAlignment = Enum.TextXAlignment.Right,
    }, slot)

    slot.MouseButton1Click:Connect(function()
        local entry = queueSlots[index].entry
        if entry then
            cancelProductionRemote:FireServer(entry.building, entry.id)
        end
    end)

    slot.MouseEnter:Connect(function()
        if showTooltip and queueSlots[index].entry then
            local entry = queueSlots[index].entry
            showTooltip({
                title = entry.displayName,
                subtitle = "В ОЧЕРЕДИ",
                stats = string.format("Осталось %.1f с", math.max(0, entry.remaining)),
                description = "Нажмите, чтобы отменить производство и вернуть Tix.",
                cost = "",
                hint = "ЛКМ — отменить",
            })
        end
    end)
    slot.MouseLeave:Connect(function()
        if hideTooltip then
            hideTooltip()
        end
    end)

    queueSlots[index] = {
        button = slot,
        stroke = stroke,
        thumb = thumb,
        progress = progress,
        progressBack = progressBack,
        indexLabel = indexLabel,
        entry = nil,
        unitName = nil,
        receivedAt = 0,
    }
end

-- ============================================================
--  Подсказка по управлению
-- ============================================================
local helpPanel = newInstance("Frame", {
    Position = UDim2.new(0, 10, 1, -96),
    Size = UDim2.new(1, -20, 0, 86),
    BackgroundColor3 = theme.Panel,
    BackgroundTransparency = 0.35,
    BorderSizePixel = 0,
}, sidebar)
addCorner(helpPanel, 4)
local helpStroke = addStroke(helpPanel, theme.Border, 1, 0.55)

local helpTitle = newInstance("TextLabel", {
    Position = UDim2.fromOffset(7, 3),
    Size = UDim2.new(1, -14, 0, 12),
    BackgroundTransparency = 1,
    Text = "УПРАВЛЕНИЕ",
    Font = Enum.Font.GothamBold,
    TextSize = 9,
    TextColor3 = theme.SubText,
    TextXAlignment = Enum.TextXAlignment.Left,
}, helpPanel)

local helpLines = {}
local helpTexts = {
    "ЛКМ — выбрать производящую постройку",
    "ПКМ — поставить флажок точки сбора",
    "ПКМ / ESC — отменить размещение",
    "Юниты выходят из постройки и идут к флажку",
}
for index, text in ipairs(helpTexts) do
    local line = newInstance("TextLabel", {
        Position = UDim2.fromOffset(7, 18 + (index - 1) * 15),
        Size = UDim2.new(1, -14, 0, 14),
        BackgroundTransparency = 1,
        Text = "· " .. text,
        Font = Enum.Font.Gotham,
        TextSize = 9,
        TextColor3 = theme.SubText,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
    }, helpPanel)
    table.insert(helpLines, line)
end

-- ============================================================
--  Всплывающие подсказки (tooltip)
-- ============================================================
local tooltip = newInstance("Frame", {
    Size = UDim2.fromOffset(246, 156),
    BackgroundColor3 = Color3.fromRGB(7, 10, 12),
    BackgroundTransparency = 0.05,
    BorderSizePixel = 0,
    Visible = false,
    ZIndex = 60,
}, root)
addCorner(tooltip, 4)
local tooltipStroke = addStroke(tooltip, theme.Accent, 1.5, 0.15)

local tooltipAccent = newInstance("Frame", {
    Size = UDim2.new(1, 0, 0, 3),
    BackgroundColor3 = theme.Accent,
    BorderSizePixel = 0,
}, tooltip)
local tooltipAccentGradient = newInstance("UIGradient", {
    Color = InterfaceTheme.AccentSequence(theme),
    Rotation = 0,
}, tooltipAccent)

local function tooltipLabel(positionY, height, textSize, color, font)
    return newInstance("TextLabel", {
        Position = UDim2.fromOffset(8, positionY),
        Size = UDim2.new(1, -16, 0, height),
        BackgroundTransparency = 1,
        Text = "",
        Font = font or Enum.Font.Gotham,
        TextSize = textSize,
        TextColor3 = color,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Top,
        TextWrapped = true,
    }, tooltip)
end

local tooltipTitle = tooltipLabel(8, 16, 13, theme.Text, Enum.Font.GothamBold)
tooltipTitle.TextWrapped = false
tooltipTitle.TextTruncate = Enum.TextTruncate.AtEnd

local tooltipSub = tooltipLabel(24, 11, 9, theme.SubText)
local tooltipStats = tooltipLabel(37, 24, 9, theme.SubText)
local tooltipDesc = tooltipLabel(63, 52, 10, theme.Text)
local tooltipCost = tooltipLabel(118, 14, 11, theme.Money, Enum.Font.GothamBold)
local tooltipHint = tooltipLabel(134, 14, 9, theme.Accent)
tooltipHint.TextWrapped = false

showTooltip = function(payload)
    payload = payload or {}
    state.hover = payload

    tooltipTitle.Text = payload.title or ""
    tooltipSub.Text = payload.subtitle or ""
    tooltipStats.Text = payload.stats or ""
    tooltipStats.Visible = (payload.stats or "") ~= ""
    tooltipDesc.Text = payload.description or ""
    tooltipCost.Text = payload.cost or ""
    tooltipCost.Visible = (payload.cost or "") ~= ""
    tooltipHint.Text = payload.hint or ""
    tooltip.Visible = true
end

hideTooltip = function()
    state.hover = nil
    tooltip.Visible = false
end

-- ============================================================
--  Полоса режима размещения и локальные уведомления
-- ============================================================
local placementBar = newInstance("Frame", {
    AnchorPoint = Vector2.new(0.5, 0),
    Position = UDim2.new(0.5, 0, 0, 68),
    Size = UDim2.fromOffset(480, 34),
    BackgroundColor3 = theme.Panel,
    BackgroundTransparency = 0.06,
    BorderSizePixel = 0,
    Visible = false,
    ZIndex = 45,
}, root)
addCorner(placementBar, 5)
local placementStroke = addStroke(placementBar, theme.Accent, 1.5, 0.1)
local placementAccent = newInstance("Frame", {
    Position = UDim2.fromOffset(5, 5),
    Size = UDim2.new(0, 3, 1, -10),
    BackgroundColor3 = theme.Accent,
    BorderSizePixel = 0,
}, placementBar)
addCorner(placementAccent, 2)

local placementLabel = newInstance("TextLabel", {
    Position = UDim2.fromOffset(15, 0),
    Size = UDim2.new(1, -22, 1, 0),
    BackgroundTransparency = 1,
    Text = "",
    Font = Enum.Font.GothamBold,
    TextSize = 12,
    TextColor3 = theme.Text,
    TextXAlignment = Enum.TextXAlignment.Left,
    TextTruncate = Enum.TextTruncate.AtEnd,
}, placementBar)

local toastFrame = newInstance("Frame", {
    AnchorPoint = Vector2.new(0.5, 0),
    Position = UDim2.new(0.5, 0, 0, 112),
    Size = UDim2.fromOffset(420, 30),
    BackgroundColor3 = Color3.fromRGB(8, 10, 12),
    BackgroundTransparency = 0.08,
    BorderSizePixel = 0,
    Visible = false,
    ZIndex = 55,
}, root)
addCorner(toastFrame, 4)
local toastStroke = addStroke(toastFrame, theme.Accent, 1, 0.2)

local toastLabel = newInstance("TextLabel", {
    Position = UDim2.fromOffset(10, 0),
    Size = UDim2.new(1, -20, 1, 0),
    BackgroundTransparency = 1,
    Text = "",
    Font = Enum.Font.Gotham,
    TextSize = 12,
    TextColor3 = theme.Text,
    TextXAlignment = Enum.TextXAlignment.Center,
    TextTruncate = Enum.TextTruncate.AtEnd,
}, toastFrame)

local function showToast(text, color)
    toastLabel.Text = text
    toastStroke.Color = color or theme.Accent
    toastFrame.Visible = true
    toastFrame.BackgroundTransparency = 0.08
    task.delay(2.2, function()
        if toastFrame.Visible and toastLabel.Text == text then
            TweenService:Create(toastFrame, TweenInfo.new(0.3), { BackgroundTransparency = 1 }):Play()
            task.wait(0.32)
            toastFrame.Visible = false
            toastFrame.BackgroundTransparency = 0.08
        end
    end)
end

-- ============================================================
--  Рендеры для кнопок (картинка или 3D-модель)
-- ============================================================
local function renderThumbnail(container, data, typeName)
    local render = InterfaceTheme.ResolveRender(data, typeName)
    if not render then
        return nil
    end

    if render.Kind == "Image" then
        return newInstance("ImageLabel", {
            Size = UDim2.fromScale(1, 1),
            BackgroundTransparency = 1,
            Image = render.Image,
            ImageTransparency = 0.03,
            ScaleType = Enum.ScaleType.Fit,
        }, container)
    end

    if render.Kind == "Model" then
        local viewport = newInstance("ViewportFrame", {
            Size = UDim2.fromScale(1, 1),
            BackgroundTransparency = 1,
            Ambient = Color3.fromRGB(130, 140, 150),
            LightColor = Color3.fromRGB(255, 255, 255),
            LightDirection = Vector3.new(-1, -1, -1),
        }, container)

        local clone = render.Model:Clone()
        if not clone then
            viewport:Destroy()
            return nil
        end
        for _, descendant in ipairs(clone:GetDescendants()) do
            if descendant:IsA("BasePart") then
                descendant.Anchored = true
            elseif descendant:IsA("Script") or descendant:IsA("LocalScript") then
                descendant:Destroy()
            end
        end

        clone.Parent = viewport

        local camera = newInstance("Camera", {
            FieldOfView = 40,
        }, viewport)
        viewport.CurrentCamera = camera

        local ok, boundingCFrame, boundingSize = pcall(function()
            return clone:GetBoundingBox()
        end)

        local size = Vector3.new(6, 6, 6)
        if ok and boundingSize then
            size = boundingSize
            clone:PivotTo(CFrame.new(-boundingCFrame.Position))
        end

        local distance = math.max(size.X, size.Y, size.Z) * 1.9 + 7
        camera.CFrame = CFrame.lookAt(
            Vector3.new(distance * 0.85, distance * 0.6, distance),
            Vector3.new(0, 0, 0)
        )

        return viewport
    end

    return nil
end

-- ============================================================
--  Карточки построек и юнитов
-- ============================================================
local function cardStats(data, kind)
    local parts = {}
    if kind == "Building" then
        table.insert(parts, "HP " .. tostring(data.Health or 0))
        if data.AttackRange then
            table.insert(parts, string.format("УРОН %d · РАДИУС %d", data.AttackDamage or 0, data.AttackRange))
        end
        if data.CanTrain and #data.CanTrain > 0 then
            table.insert(parts, "ПРОИЗВОДСТВО: " .. tostring(#data.CanTrain))
        end
    else
        table.insert(parts, "HP " .. tostring(data.Health or 0))
        table.insert(parts, "УРОН " .. tostring(data.Damage or 0))
        table.insert(parts, "ДАЛЬН. " .. tostring(data.Range or 0))
        table.insert(parts, "СКОР. " .. tostring(data.Speed or 0))
        table.insert(parts, "ВРЕМЯ " .. tostring(data.BuildTime or 0) .. "с")
    end
    return table.concat(parts, "  ·  ")
end

local function createCard(typeName, data, kind)
    local category = InterfaceTheme.Categories[state.tab]
    local cost = (data.Cost and data.Cost.Tix) or 0

    local card = newInstance("TextButton", {
        Name = typeName,
        Size = UDim2.fromOffset(72, 72),
        BackgroundColor3 = theme.ButtonBase,
        BackgroundTransparency = 0.05,
        Text = "",
        AutoButtonColor = false,
        BorderSizePixel = 0,
        ClipsDescendants = true,
    }, grid)
    addCorner(card, 4)
    local stroke = addStroke(card, theme.Border, 1, 0.45)
    newInstance("UIGradient", {
        Color = InterfaceTheme.ButtonSequence(theme),
        Rotation = 90,
        Transparency = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 0.35),
            NumberSequenceKeypoint.new(1, 0.8),
        }),
    }, card)

    local thumb = newInstance("Frame", {
        Position = UDim2.fromOffset(2, 2),
        Size = UDim2.new(1, -4, 0, 44),
        BackgroundColor3 = Color3.fromRGB(5, 9, 7),
        BackgroundTransparency = 0.3,
        BorderSizePixel = 0,
        ClipsDescendants = true,
    }, card)
    addCorner(thumb, 2)

    for i = 1, 2 do
        newInstance("Frame", {
            Position = UDim2.fromScale(0, i / 3),
            Size = UDim2.new(1, 0, 0, 1),
            BackgroundColor3 = Color3.fromRGB(255, 255, 255),
            BackgroundTransparency = 0.94,
            BorderSizePixel = 0,
        }, thumb)
    end

    if not renderThumbnail(thumb, data, typeName) then
        local icon = newInstance("Frame", {
            Position = UDim2.new(0.5, -12, 0, 3),
            Size = UDim2.fromOffset(24, 24),
            BackgroundTransparency = 1,
        }, thumb)
        paintIcon(icon, category.Icon, theme.Accent, theme.SubText)

        newInstance("TextLabel", {
            Position = UDim2.new(0, 0, 0, 29),
            Size = UDim2.new(1, 0, 0, 12),
            BackgroundTransparency = 1,
            Text = InterfaceTheme.Initials(data.Name),
            Font = Enum.Font.GothamBlack,
            TextSize = 10,
            TextColor3 = theme.Text,
            TextTransparency = 0.15,
            TextXAlignment = Enum.TextXAlignment.Center,
        }, thumb)
    end

    local nameLabel = newInstance("TextLabel", {
        Position = UDim2.fromOffset(3, 47),
        Size = UDim2.new(1, -6, 0, 11),
        BackgroundTransparency = 1,
        Text = data.Name,
        Font = Enum.Font.GothamBold,
        TextSize = 9,
        TextColor3 = theme.Text,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
        ZIndex = 6,
    }, card)

    local costLabel = newInstance("TextLabel", {
        Position = UDim2.fromOffset(3, 58),
        Size = UDim2.new(1, -6, 0, 11),
        BackgroundTransparency = 1,
        Text = string.format("%d Tix", cost),
        Font = Enum.Font.GothamBold,
        TextSize = 9,
        TextColor3 = theme.Money,
        TextXAlignment = Enum.TextXAlignment.Left,
        ZIndex = 6,
    }, card)

    local badge = newInstance("TextLabel", {
        AnchorPoint = Vector2.new(1, 0),
        Position = UDim2.new(1, -2, 0, 2),
        Size = UDim2.fromOffset(16, 12),
        BackgroundColor3 = theme.Accent,
        BorderSizePixel = 0,
        Text = "",
        Font = Enum.Font.GothamBlack,
        TextSize = 9,
        TextColor3 = Color3.fromRGB(8, 12, 10),
        Visible = false,
        ZIndex = 9,
    }, card)
    addCorner(badge, 3)

    local dim = newInstance("Frame", {
        Size = UDim2.fromScale(1, 1),
        BackgroundColor3 = Color3.fromRGB(4, 6, 8),
        BackgroundTransparency = 0.62,
        BorderSizePixel = 0,
        Visible = false,
        ZIndex = 7,
    }, card)

    local tier = data.Tier or 0
    local tierBadge = nil
    if tier > 0 then
        tierBadge = newInstance("TextLabel", {
            Position = UDim2.fromOffset(2, 2),
            Size = UDim2.fromOffset(19, 11),
            BackgroundColor3 = InterfaceTheme.GetTierColor(tier),
            BorderSizePixel = 0,
            Text = InterfaceTheme.TierShort[tier] or ("T" .. tostring(tier)),
            Font = Enum.Font.GothamBlack,
            TextSize = 8,
            TextColor3 = Color3.fromRGB(10, 14, 16),
            ZIndex = 10,
        }, card)
        addCorner(tierBadge, 3)
    end

    local lockOverlay = newInstance("Frame", {
        Size = UDim2.fromScale(1, 1),
        BackgroundColor3 = Color3.fromRGB(3, 5, 8),
        BackgroundTransparency = 0.35,
        BorderSizePixel = 0,
        Visible = false,
        ZIndex = 8,
    }, card)

    local lockTitle = newInstance("TextLabel", {
        Position = UDim2.fromOffset(2, 18),
        Size = UDim2.new(1, -4, 0, 12),
        BackgroundTransparency = 1,
        Text = "ЗАКРЫТО",
        Font = Enum.Font.GothamBlack,
        TextSize = 9,
        TextColor3 = theme.Danger,
        TextXAlignment = Enum.TextXAlignment.Center,
    }, lockOverlay)

    local lockRequirement = newInstance("TextLabel", {
        Position = UDim2.fromOffset(3, 32),
        Size = UDim2.new(1, -6, 0, 26),
        BackgroundTransparency = 1,
        Text = "",
        Font = Enum.Font.GothamBold,
        TextSize = 7,
        TextColor3 = theme.Text,
        TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Center,
        TextYAlignment = Enum.TextYAlignment.Top,
    }, lockOverlay)

    card.MouseEnter:Connect(function()
        if not state.cards[typeName] then
            return
        end
        TweenService:Create(card, TweenInfo.new(0.12), {
            BackgroundColor3 = theme.ButtonHover,
            BackgroundTransparency = 0,
        }):Play()
        stroke.Color = theme.Accent
        stroke.Transparency = 0.1
        if showTooltip then
            local description = data.Description or ""
            if kind == "Unit" and data.RequiredBuilding then
                description = description .. "\nОткрывается: " .. Progression.GetRequirementLabel(data.RequiredBuilding)
            elseif kind == "Building" and data.RequiresBuilding then
                description = description .. "\nТребует: " .. Progression.GetRequirementLabel(data.RequiresBuilding)
            end
            if data.Unique then
                description = description .. "\nТолько 1 экземпляр одновременно."
            end

            showTooltip({
                title = data.Name,
                subtitle = (kind == "Building") and "ПОСТРОЙКА" or (InterfaceTheme.GetTierLabel(tier) .. " · ЮНИТ"),
                stats = cardStats(data, kind),
                description = description,
                cost = string.format("СТОИМОСТЬ: %d TIX", cost),
                hint = (kind == "Building") and "ЛКМ — выбрать место постройки" or "ЛКМ — заказать производство",
            })
        end
    end)

    card.MouseLeave:Connect(function()
        TweenService:Create(card, TweenInfo.new(0.15), {
            BackgroundColor3 = theme.ButtonBase,
            BackgroundTransparency = 0.05,
        }):Play()
        stroke.Color = theme.Border
        stroke.Transparency = 0.45
        if hideTooltip then
            hideTooltip()
        end
    end)

    card.MouseButton1Click:Connect(function()
        if onCardActivated then
            onCardActivated(typeName, data, kind)
        end
    end)

    return {
        button = card,
        stroke = stroke,
        thumb = thumb,
        nameLabel = nameLabel,
        costLabel = costLabel,
        badge = badge,
        dim = dim,
        lockOverlay = lockOverlay,
        lockTitle = lockTitle,
        lockRequirement = lockRequirement,
        tierBadge = tierBadge,
        tier = tier,
        cost = cost,
        data = data,
        kind = kind,
        typeName = typeName,
    }
end

local function rebuildGrid()
    if hideTooltip then
        hideTooltip()
    end
    for _, child in ipairs(grid:GetChildren()) do
        if child:IsA("GuiObject") then
            child:Destroy()
        end
    end
    state.cards = {}

    local faction = player:GetAttribute("Faction") or "Noobs"
    local category = InterfaceTheme.Categories[state.tab]
    local entries

    if category.Kind == "Building" then
        entries = BuildingTypes.GetByCategory(faction, state.tab)
    else
        entries = UnitTypes.GetByCategory(faction, state.tab)
    end

    if #entries == 0 then
        newInstance("TextLabel", {
            Size = UDim2.new(1, 0, 0, 56),
            BackgroundTransparency = 1,
            Text = "Для этой категории пока нет объектов.",
            Font = Enum.Font.Gotham,
            TextSize = 10,
            TextColor3 = theme.SubText,
            TextWrapped = true,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextYAlignment = Enum.TextYAlignment.Top,
        }, grid)
        return
    end

    for index, entry in ipairs(entries) do
        local card = createCard(entry.Name, entry.Data, category.Kind)
        card.button.LayoutOrder = index
        state.cards[entry.Name] = card
    end
end

local function queuedCountFor(unitName)
    local count = 0
    for _, entry in ipairs(state.queue or {}) do
        if entry.unitName == unitName then
            count += 1
        end
    end
    return count
end

local function getCardLock(card)
    if card.kind == "Building" then
        local unlocked, requirement = Progression.IsBuildingUnlocked(player, card.data)
        if not unlocked then
            return true, "НУЖЕН " .. string.upper(requirement or "ТЕХ")
        end
        return false, ""
    end

    local unlocked, requirement = Progression.IsUnitUnlocked(player, card.data)
    if not unlocked then
        return true, "НУЖЕН " .. string.upper(requirement or "ТЕХ")
    end

    if card.data.Unique then
        local existing = Progression.CountUnits(player, card.typeName) + queuedCountFor(card.typeName)
        if existing >= 1 then
            return true, "УЖЕ В ИГРЕ"
        end
    end

    return false, ""
end

local function updateCardsAffordability()
    local tix = player:GetAttribute("Tix") or 0
    for _, card in pairs(state.cards) do
        local affordable = tix >= card.cost
        card.dim.Visible = not affordable
        card.costLabel.TextColor3 = affordable and theme.Money or theme.Danger

        local locked, lockText = getCardLock(card)
        card.lockOverlay.Visible = locked
        card.lockRequirement.Text = lockText
        card.costLabel.Visible = not locked
        card.lockTitle.TextColor3 = card.data.Unique and Color3.fromRGB(255, 196, 72) or theme.Danger
    end
end

-- ============================================================
--  Вкладки: переключение и оформление
-- ============================================================
updateTabs = function()
    for categoryId, tab in pairs(tabButtons) do
        local active = categoryId == state.tab
        tab.button.BackgroundColor3 = active and theme.TabActive or theme.TabIdle
        tab.button.BackgroundTransparency = active and 0 or 0.08
        tab.marker.Visible = active
        tab.marker.BackgroundColor3 = theme.Accent
        tab.label.TextColor3 = active and theme.Text or theme.SubText
        tab.stroke.Color = active and theme.Accent or theme.Border
        tab.stroke.Transparency = active and 0.05 or 0.55
    end
end

setTab = function(categoryId)
    if not InterfaceTheme.Categories[categoryId] then
        return
    end
    state.tab = categoryId
    updateTabs()
    rebuildGrid()
    updateCardsAffordability()

    local definition = InterfaceTheme.Categories[categoryId]
    categoryLabel.Text = definition.Label
    categoryHint.Text = (definition.Kind == "Building") and "ЛКМ — разместить" or "ЛКМ — заказать"
end

-- ============================================================
--  Применение темы фракции
-- ============================================================
applyTheme = function(faction)
    theme = InterfaceTheme.Get(faction)
    currentTeamColor = TeamColors.GetPlayerColor(player)

    sidebarGradient.Color = InterfaceTheme.SidebarSequence(theme)
    sidebarStroke.Color = theme.Border
    edgeBar.BackgroundColor3 = theme.Accent
    edgeGradient.Color = InterfaceTheme.AccentSequence(theme)

    header.BackgroundColor3 = theme.Panel
    headerGradient.Color = InterfaceTheme.AccentSequence(theme)
    headerStroke.Color = theme.Border
    emblem.BackgroundColor3 = theme.Accent
    emblemLabel.TextColor3 = theme.Panel
    emblemLabel.Text = string.sub(theme.DisplayName, 1, 1)
    factionLabel.Text = theme.DisplayName
    factionLabel.TextColor3 = theme.Text
    playerLabel.TextColor3 = theme.SubText
    teamChip.BackgroundColor3 = currentTeamColor

    minimapPanel.BackgroundColor3 = theme.Panel
    minimapStroke.Color = theme.Border
    minimapTitle.TextColor3 = theme.SubText
    minimapView.BackgroundColor3 = theme.Minimap
    minimapViewStroke.Color = theme.Border
    minimapCorner.TextColor3 = theme.SubText
    for _, line in ipairs(mapGridLines) do
        line.BackgroundColor3 = theme.Border
    end

    creditsPanel.BackgroundColor3 = theme.Panel
    creditsStroke.Color = theme.Border
    creditsGradient.Color = InterfaceTheme.ButtonSequence(theme)
    tixCaption.TextColor3 = theme.SubText
    moneyLabel.TextColor3 = theme.Money
    harvesterLabel.TextColor3 = theme.SubText

    categoryLabel.TextColor3 = theme.Accent
    categoryHint.TextColor3 = theme.SubText

    selectionBar.BackgroundColor3 = theme.Panel
    selectionStroke.Color = theme.Border
    selectionLabel.TextColor3 = theme.SubText

    queuePanel.BackgroundColor3 = theme.Panel
    queueStroke.Color = theme.Border
    queueTitle.TextColor3 = theme.SubText
    queueHint.TextColor3 = theme.SubText
    for _, slot in ipairs(queueSlots) do
        slot.button.BackgroundColor3 = theme.ButtonBase
        slot.stroke.Color = theme.Border
        slot.progress.BackgroundColor3 = theme.Accent
        slot.indexLabel.TextColor3 = theme.SubText
    end

    helpPanel.BackgroundColor3 = theme.Panel
    helpStroke.Color = theme.Border
    helpTitle.TextColor3 = theme.SubText
    for _, line in ipairs(helpLines) do
        line.TextColor3 = theme.SubText
    end

    tooltipStroke.Color = theme.Accent
    tooltipAccent.BackgroundColor3 = theme.Accent
    tooltipAccentGradient.Color = InterfaceTheme.AccentSequence(theme)
    tooltipTitle.TextColor3 = theme.Text
    tooltipSub.TextColor3 = theme.SubText
    tooltipStats.TextColor3 = theme.SubText
    tooltipDesc.TextColor3 = theme.Text
    tooltipCost.TextColor3 = theme.Money
    tooltipHint.TextColor3 = theme.Accent

    placementBar.BackgroundColor3 = theme.Panel
    placementStroke.Color = theme.Accent
    placementAccent.BackgroundColor3 = theme.Accent
    placementLabel.TextColor3 = theme.Text

    toastFrame.BackgroundColor3 = Color3.fromRGB(8, 10, 12)
    toastStroke.Color = theme.Accent
    toastLabel.TextColor3 = theme.Text

    grid.ScrollBarImageColor3 = theme.Border

    -- Перерисовываем процедурные иконки вкладок под новую палитру.
    for _, tab in pairs(tabButtons) do
        for _, child in ipairs(tab.icon:GetChildren()) do
            child:Destroy()
        end
        paintIcon(tab.icon, tab.definition.Icon, theme.Accent, theme.SubText)
    end

    updateTabs()
    rebuildGrid()
    updateCardsAffordability()
end

-- ============================================================
--  Казна и сборщики
-- ============================================================
local displayTix = 0
local harvesterClock = 0

updateMoney = function(dt)
    local target = player:GetAttribute("Tix") or 0
    displayTix += (target - displayTix) * math.min(1, dt * 9)
    if math.abs(target - displayTix) < 0.5 then
        displayTix = target
    end
    moneyLabel.Text = formatNumber(displayTix)

    local income = player:GetAttribute("IncomePerSecond") or 0
    incomeLabel.Text = string.format("+%d/сек", income)
    incomeLabel.TextColor3 = (income > 0) and theme.Success or theme.SubText

    harvesterClock += dt
    if harvesterClock >= 0.5 then
        harvesterClock = 0
        local total = 0
        for _, model in ipairs(CollectionService:GetTagged("Harvester")) do
            if model.Parent and model:GetAttribute("OwnerUserId") == player.UserId then
                total += 1
            end
        end
        harvesterLabel.Text = string.format("СБОРЩИКИ %d", total)
    end
end

-- ============================================================
--  Миникарта
-- ============================================================
local minimapMarkers = {}

local function markerPosition(instance)
    if instance:IsA("Model") then
        local primary = instance.PrimaryPart
        if primary then
            return primary.Position
        end
        local root = instance:FindFirstChild("HumanoidRootPart")
        if root and root:IsA("BasePart") then
            return root.Position
        end
        local any = instance:FindFirstChildWhichIsA("BasePart")
        if any then
            return any.Position
        end
    end
    return nil
end

updateMinimap = function()
    local extent = GameConfig.MapExtent or 420
    local seen = {}

    local function mark(instance, size, color)
        if not instance or not instance.Parent then
            return
        end
        local position = markerPosition(instance)
        if not position then
            return
        end

        local marker = minimapMarkers[instance]
        if not marker or not marker.Parent then
            marker = newInstance("Frame", {
                AnchorPoint = Vector2.new(0.5, 0.5),
                BorderSizePixel = 0,
                BackgroundColor3 = color,
                Size = UDim2.fromOffset(size, size),
            }, mapDots)
            addCorner(marker, 1)
            minimapMarkers[instance] = marker
        end

        marker.Position = UDim2.fromScale(
            math.clamp(0.5 + position.X / extent * 0.5, 0.02, 0.98),
            math.clamp(0.5 + position.Z / extent * 0.5, 0.02, 0.98)
        )
        marker.BackgroundColor3 = color
        marker.Size = UDim2.fromOffset(size, size)
        marker.Visible = true
        seen[instance] = true
    end

    for _, node in ipairs(CollectionService:GetTagged("ResourceNode")) do
        local color = node:GetAttribute("OwnerColor")
        if typeof(color) ~= "Color3" then
            color = TeamColors.Neutral.Color
        end
        mark(node, 5, color)
    end

    for _, building in ipairs(CollectionService:GetTagged("Building")) do
        local color = building:GetAttribute("OwnerColor")
        if typeof(color) ~= "Color3" then
            color = currentTeamColor
        end
        mark(building, 6, color)
    end

    for _, unit in ipairs(CollectionService:GetTagged("Unit")) do
        local color = unit:GetAttribute("OwnerColor")
        if typeof(color) ~= "Color3" then
            color = currentTeamColor
        end
        mark(unit, 4, color)
    end

    if player.Character then
        mark(player.Character, 4, Color3.fromRGB(255, 255, 255))
    end

    for instance, marker in pairs(minimapMarkers) do
        if not seen[instance] then
            marker:Destroy()
            minimapMarkers[instance] = nil
        end
    end
end

-- ============================================================
--  Очередь: отрисовка
-- ============================================================
updateQueueProgress = function()
    local now = os.clock()
    for _, slot in ipairs(queueSlots) do
        local entry = slot.entry
        if entry and entry.active then
            local remaining = math.max(0, entry.remaining - (now - slot.receivedAt))
            local ratio = math.clamp(1 - remaining / math.max(0.1, entry.duration), 0, 1)
            slot.progress.Size = UDim2.new(ratio, 0, 1, 0)
        elseif entry then
            slot.progress.Size = UDim2.new(0, 0, 1, 0)
        end
    end
end

local function refreshQueue(payload)
    state.queue = payload or {}
    local counts = {}

    for index, slot in ipairs(queueSlots) do
        local entry = state.queue[index]
        slot.entry = entry
        slot.receivedAt = os.clock()

        if entry then
            slot.button.Visible = true
            slot.indexLabel.Text = entry.active and "" or ("#" .. tostring(entry.index))

            if slot.unitName ~= entry.unitName then
                slot.unitName = entry.unitName
                for _, child in ipairs(slot.thumb:GetChildren()) do
                    child:Destroy()
                end

                local data = UnitTypes.Get(entry.unitName)
                if data then
                    if not renderThumbnail(slot.thumb, data, entry.unitName) then
                        local category = InterfaceTheme.Categories[data.Category or "Infantry"]
                        local icon = newInstance("Frame", {
                            Position = UDim2.new(0.5, -10, 0, 2),
                            Size = UDim2.fromOffset(20, 20),
                            BackgroundTransparency = 1,
                        }, slot.thumb)
                        paintIcon(icon, category and category.Icon or "infantry", theme.Accent, theme.SubText)
                    end
                end
            end

            local ratio = 0
            if entry.active then
                ratio = math.clamp(1 - entry.remaining / math.max(0.1, entry.duration), 0, 1)
            end
            slot.progress.Size = UDim2.new(ratio, 0, 1, 0)
            counts[entry.unitName] = (counts[entry.unitName] or 0) + 1
        else
            slot.button.Visible = false
        end
    end

    for typeName, card in pairs(state.cards) do
        local count = counts[typeName] or 0
        card.badge.Visible = count > 0
        card.badge.Text = tostring(count)
    end
end

-- ============================================================
--  Мир: клиентские подсветки, круг, флаг и призрак постройки
-- ============================================================
local overlayFolder = newInstance("Folder", { Name = "CNC_ClientOverlay" }, workspace)
local ringFolder = newInstance("Folder", { Name = "RallyRing" }, overlayFolder)
local flagFolder = newInstance("Folder", { Name = "RallyFlags" }, overlayFolder)
local ghostFolder = newInstance("Folder", { Name = "PlacementGhost" }, overlayFolder)

local ringParts = {}
local rallyFlags = {}
local selectionHighlight = nil

local function getBuildingCenter(building)
    local primary = building.PrimaryPart or building:FindFirstChildWhichIsA("BasePart")
    if primary then
        return primary.Position
    end
    return nil
end

local function buildRaycastParams()
    local ignore = { overlayFolder }
    if player.Character then
        table.insert(ignore, player.Character)
    end
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = ignore
    params.IgnoreWater = true
    return params
end

local function raycastFromMouse()
    local camera = workspace.CurrentCamera
    if not camera then
        return nil
    end
    local mouse = UserInputService:GetMouseLocation()
    local ray = camera:ViewportPointToRay(mouse.X, mouse.Y)
    return workspace:Raycast(ray.Origin, ray.Direction * 4000, buildRaycastParams())
end

local function findBuildingFromInstance(instance)
    local current = instance
    while current and current ~= workspace do
        if current:IsA("Model") and CollectionService:HasTag(current, "Building") then
            return current
        end
        current = current.Parent
    end
    return nil
end

local function clearRing()
    for _, part in ipairs(ringParts) do
        if part.Parent then
            part:Destroy()
        end
    end
    ringParts = {}
end

-- Круг точки сбора: цвет команды (TeamColor), а не темы фракции.
local function createRallyRing(building)
    clearRing()

    local center = getBuildingCenter(building)
    if not center then
        return
    end

    local radius = building:GetAttribute("RallyRadius") or GameConfig.RallyRadius or 55
    local color = TeamColors.GetPlayerColor(player)
    local segments = 48
    local segLength = (2 * math.pi * radius / segments) * 1.1

    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = { building, overlayFolder }
    params.IgnoreWater = true

    for index = 1, segments do
        local angle = (index / segments) * math.pi * 2
        local x = center.X + math.cos(angle) * radius
        local z = center.Z + math.sin(angle) * radius
        local hit = workspace:Raycast(Vector3.new(x, center.Y + 60, z), Vector3.new(0, -160, 0), params)
        local y = hit and hit.Position.Y or center.Y

        local part = newInstance("Part", {
            Name = "RallyRingSegment",
            Anchored = true,
            CanCollide = false,
            CanQuery = false,
            CanTouch = false,
            CastShadow = false,
            Material = Enum.Material.Neon,
            Color = color,
            Transparency = 0.18,
            Size = Vector3.new(0.32, 0.22, segLength),
            CFrame = CFrame.new(x, y + 0.18, z) * CFrame.Angles(0, -angle, 0),
        }, ringFolder)
        table.insert(ringParts, part)
    end

    local discHit = workspace:Raycast(Vector3.new(center.X, center.Y + 60, center.Z), Vector3.new(0, -160, 0), params)
    local discY = discHit and discHit.Position.Y or center.Y
    local disc = newInstance("Part", {
        Name = "RallyDisc",
        Shape = Enum.PartType.Cylinder,
        Anchored = true,
        CanCollide = false,
        CanQuery = false,
        CanTouch = false,
        CastShadow = false,
        Material = Enum.Material.Neon,
        Color = color,
        Transparency = 0.93,
        Size = Vector3.new(0.08, radius * 2, radius * 2),
        CFrame = CFrame.new(center.X, discY + 0.12, center.Z) * CFrame.Angles(0, 0, math.rad(90)),
    }, ringFolder)
    table.insert(ringParts, disc)
end

local function deselectBuilding()
    if selectionHighlight then
        selectionHighlight:Destroy()
        selectionHighlight = nil
    end
    state.selected = nil
    state.selectedUpgrades = nil
    clearRing()
    selectionLabel.Text = "ПОСТРОЙКА НЕ ВЫБРАНА"
    selectionLabel.TextColor3 = theme.SubText
    if refreshUpgradePanel then
        refreshUpgradePanel()
    end
    if updateBottomPanels then
        updateBottomPanels()
    end
end

local function selectBuilding(building)
    if state.selected == building then
        return
    end

    deselectBuilding()
    state.selected = building

    local color = TeamColors.GetPlayerColor(player)
    local data = BuildingTypes.Get(building:GetAttribute("BuildingName"))
    local produces = building:GetAttribute("ProducesUnits") == true

    local label = string.upper(building:GetAttribute("BuildingDisplayName") or building.Name)
    if data and data.Upgrades and #data.Upgrades > 0 then
        label = label .. " · УЛУЧШЕНИЯ"
        state.selectedUpgrades = data.Upgrades
    else
        state.selectedUpgrades = nil
    end
    selectionLabel.Text = label
    selectionLabel.TextColor3 = color

    selectionHighlight = newInstance("Highlight", {
        Name = "CNCSelection",
        FillTransparency = 1,
        OutlineColor = color,
        OutlineTransparency = 0.05,
        DepthMode = Enum.HighlightDepthMode.AlwaysOnTop,
    }, building)

    if produces then
        createRallyRing(building)
    end

    if refreshUpgradePanel then
        refreshUpgradePanel()
    end
    if updateBottomPanels then
        updateBottomPanels()
    end
end

-- Флажок точки сбора. Создаётся только на клиенте владельца,
-- поэтому противник его не видит.
local function buildRallyFlag(point)
    local color = TeamColors.GetPlayerColor(player)
    local model = newInstance("Model", { Name = "RallyFlag" })

    local base = newInstance("Part", {
        Name = "Base",
        Shape = Enum.PartType.Cylinder,
        Anchored = true,
        CanCollide = false,
        CanQuery = false,
        CanTouch = false,
        CastShadow = false,
        Material = Enum.Material.Neon,
        Color = color,
        Transparency = 0.25,
        Size = Vector3.new(0.12, 2.4, 2.4),
        CFrame = CFrame.new(point) * CFrame.Angles(0, 0, math.rad(90)),
    }, model)

    local pole = newInstance("Part", {
        Name = "Pole",
        Anchored = true,
        CanCollide = false,
        CanQuery = false,
        CanTouch = false,
        CastShadow = false,
        Material = Enum.Material.Metal,
        Color = Color3.fromRGB(52, 54, 62),
        Size = Vector3.new(0.16, 6, 0.16),
        CFrame = CFrame.new(point + Vector3.new(0, 3, 0)),
    }, model)

    newInstance("Part", {
        Name = "Cloth",
        Anchored = true,
        CanCollide = false,
        CanQuery = false,
        CanTouch = false,
        CastShadow = false,
        Material = Enum.Material.Fabric,
        Color = color,
        Transparency = 0.05,
        Size = Vector3.new(2.1, 1.4, 0.12),
        CFrame = CFrame.new(point + Vector3.new(1.05, 5.1, 0)),
    }, model)

    newInstance("PointLight", {
        Color = color,
        Range = 14,
        Brightness = 0.9,
        Shadows = false,
    }, pole)

    local billboard = newInstance("BillboardGui", {
        Name = "RallyLabel",
        Size = UDim2.fromOffset(128, 20),
        StudsOffset = Vector3.new(0, 7.2, 0),
        AlwaysOnTop = true,
        MaxDistance = 140,
    }, pole)

    newInstance("TextLabel", {
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        Text = "ТОЧКА СБОРА",
        Font = Enum.Font.GothamBold,
        TextSize = 10,
        TextColor3 = color,
        TextStrokeColor3 = Color3.fromRGB(0, 0, 0),
        TextStrokeTransparency = 0.35,
        TextScaled = true,
    }, billboard)

    -- Точка опоры модели — основание: при переносе флажка PivotTo
    -- сохраняет позу модели (основание остаётся лежащим на земле).
    model.PrimaryPart = base
    model.Parent = flagFolder
    return model
end

syncRallyFlags = function()
    local ownBuildings = {}

    for _, building in ipairs(CollectionService:GetTagged("Building")) do
        if building.Parent and building:GetAttribute("OwnerUserId") == player.UserId then
            ownBuildings[building] = true
            local point = building:GetAttribute("RallyPoint")
            local existing = rallyFlags[building]

            if typeof(point) == "Vector3" then
                if not existing or not existing.Parent then
                    rallyFlags[building] = buildRallyFlag(point)
                else
                    -- Сохраняем поворот основания (лежащий цилиндр), иначе
                    -- PivotTo развернёт флажок набок.
                    existing:PivotTo(CFrame.new(point) * CFrame.Angles(0, 0, math.rad(90)))
                end
            elseif existing then
                existing:Destroy()
                rallyFlags[building] = nil
            end
        end
    end

    for building, model in pairs(rallyFlags) do
        if not ownBuildings[building] or not building.Parent then
            model:Destroy()
            rallyFlags[building] = nil
        end
    end
end

local function spawnPing(position, color)
    local part = newInstance("Part", {
        Name = "RallyPing",
        Shape = Enum.PartType.Cylinder,
        Anchored = true,
        CanCollide = false,
        CanQuery = false,
        CanTouch = false,
        CastShadow = false,
        Material = Enum.Material.Neon,
        Color = color,
        Transparency = 0.2,
        Size = Vector3.new(0.1, 2, 2),
        CFrame = CFrame.new(position + Vector3.new(0, 0.15, 0)) * CFrame.Angles(0, 0, math.rad(90)),
    }, overlayFolder)

    TweenService:Create(part, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
        Size = Vector3.new(0.1, 12, 12),
        Transparency = 1,
    }):Play()

    task.delay(0.8, function()
        part:Destroy()
    end)
end

-- ============================================================
--  Режим размещения постройки
-- ============================================================
clearGhost = function()
    if state.placing then
        for _, part in ipairs(state.placing.parts) do
            if part.Parent then
                part:Destroy()
            end
        end
    end
    state.placing = nil
    placementBar.Visible = false
end

local function startPlacement(typeName, data)
    if state.placing and state.placing.typeName == typeName then
        clearGhost()
        return
    end
    clearGhost()

    local color = TeamColors.GetPlayerColor(player)
    local size = data.Size or Vector3.new(4, 4, 4)

    local body = newInstance("Part", {
        Name = "GhostBody",
        Anchored = true,
        CanCollide = false,
        CanQuery = false,
        CanTouch = false,
        CastShadow = false,
        Material = Enum.Material.ForceField,
        Color = color,
        Transparency = 0.55,
        Size = size,
    }, ghostFolder)

    local pad = newInstance("Part", {
        Name = "GhostPad",
        Shape = Enum.PartType.Cylinder,
        Anchored = true,
        CanCollide = false,
        CanQuery = false,
        CanTouch = false,
        CastShadow = false,
        Material = Enum.Material.Neon,
        Color = color,
        Transparency = 0.6,
        Size = Vector3.new(0.12, size.X + 4, size.Z + 4),
        CFrame = CFrame.new() * CFrame.Angles(0, 0, math.rad(90)),
    }, ghostFolder)

    state.placing = {
        typeName = typeName,
        data = data,
        body = body,
        pad = pad,
        parts = { body, pad },
        valid = false,
        position = nil,
    }

    placementBar.Visible = true
    placementLabel.Text = string.format(
        "РАЗМЕЩЕНИЕ: %s · %d Tix — ЛКМ построить, ПКМ/ESC отмена",
        data.Name,
        (data.Cost and data.Cost.Tix) or 0
    )
end

updateGhost = function()
    local placing = state.placing
    if not placing then
        return
    end

    local result = raycastFromMouse()
    local character = player.Character
    local root = character and character:FindFirstChild("HumanoidRootPart")
    local color = TeamColors.GetPlayerColor(player)
    local valid = false

    if result and root then
        local position = result.Position
        valid = (root.Position - position).Magnitude <= (GameConfig.PlacementRange or 45)
        if not valid then
            color = Color3.fromRGB(235, 70, 60)
        end

        placing.position = position
        placing.body.CFrame = CFrame.new(position + Vector3.new(0, placing.data.Size.Y / 2 + 0.05, 0))
        placing.pad.CFrame = CFrame.new(position + Vector3.new(0, 0.12, 0)) * CFrame.Angles(0, 0, math.rad(90))
    end

    placing.valid = valid
    placing.body.Color = color
    placing.pad.Color = color
end

local function tryPlace()
    local placing = state.placing
    if not placing then
        return
    end

    if not placing.valid or not placing.position then
        showToast("Здесь нельзя строить — подойдите ближе.", theme.Danger)
        return
    end

    local now = os.clock()
    if now - state.lastPlace < 0.3 then
        return
    end
    state.lastPlace = now

    placeBuildingRemote:FireServer(placing.typeName, placing.position)
    clearGhost()
end

-- ============================================================
--  Действия с карточками
-- ============================================================
onCardActivated = function(typeName, data, kind)
    if kind == "Building" then
        local unlocked, requirement = Progression.IsBuildingUnlocked(player, data)
        if not unlocked then
            showToast(string.format("Сначала постройте «%s».", requirement or "техническое здание"), theme.Danger)
            return
        end
    else
        local unlocked, requirement = Progression.IsUnitUnlocked(player, data)
        if not unlocked then
            showToast(string.format("«%s» не открыт. Нужен «%s».", data.Name, requirement or "техническое здание"), theme.Danger)
            return
        end
        if data.Unique and (Progression.CountUnits(player, typeName) + queuedCountFor(typeName)) >= 1 then
            showToast("Супер-юнит уже существует или стоит в очереди.", Color3.fromRGB(255, 196, 72))
            return
        end
    end

    local tix = player:GetAttribute("Tix") or 0
    local cost = (data.Cost and data.Cost.Tix) or 0
    if tix < cost then
        showToast("Недостаточно Tix.", theme.Danger)
        return
    end

    if kind == "Building" then
        startPlacement(typeName, data)
    else
        trainUnitRemote:FireServer(typeName, state.selected)
    end
end

-- ============================================================
--  Выбор постройки и установка точки сбора
-- ============================================================
local function trySelect()
    local result = raycastFromMouse()
    local building = result and findBuildingFromInstance(result.Instance)

    if not building then
        deselectBuilding()
        return
    end

    local mine = building:GetAttribute("OwnerUserId") == player.UserId

    if not mine then
        showToast("Это чужая постройка.", theme.Danger)
        deselectBuilding()
        return
    end

    selectBuilding(building)
end

local function trySetRally()
    local building = state.selected
    if not building or not building.Parent then
        deselectBuilding()
        return
    end

    if building:GetAttribute("ProducesUnits") ~= true then
        showToast("Эта постройка не производит юнитов — точку сбора ставить некуда.", theme.SubText)
        return
    end

    local result = raycastFromMouse()
    if not result then
        showToast("Наведите на землю рядом с постройкой.", theme.Danger)
        return
    end

    local center = getBuildingCenter(building)
    local radius = building:GetAttribute("RallyRadius") or GameConfig.RallyRadius or 55
    if center then
        local flat = Vector3.new(result.Position.X - center.X, 0, result.Position.Z - center.Z).Magnitude
        if flat > radius then
            showToast(string.format("Флажок ставится в радиусе %d м от постройки.", math.floor(radius)), theme.Danger)
            return
        end
    end

    setRallyPointRemote:FireServer(building, result.Position)
    spawnPing(result.Position, TeamColors.GetPlayerColor(player))
end

-- ============================================================
--  Ввод
-- ============================================================
local function isPointerOverSidebar()
    local mouse = UserInputService:GetMouseLocation()
    local position = sidebar.AbsolutePosition
    local size = sidebar.AbsoluteSize
    return mouse.X >= position.X
        and mouse.X <= position.X + size.X
        and mouse.Y >= position.Y
        and mouse.Y <= position.Y + size.Y
end

UserInputService.InputBegan:Connect(function(input, gameProcessed)
    if gameProcessed or not root.Visible then
        return
    end

    if input.KeyCode == Enum.KeyCode.Escape then
        if state.placing then
            clearGhost()
            showToast("Размещение отменено.", theme.SubText)
        else
            deselectBuilding()
        end
        return
    end

    if input.UserInputType == Enum.UserInputType.MouseButton1 then
        if isPointerOverSidebar() then
            return
        end
        if state.placing then
            tryPlace()
        else
            trySelect()
        end
    elseif input.UserInputType == Enum.UserInputType.MouseButton2 then
        if isPointerOverSidebar() then
            return
        end
        if state.placing then
            clearGhost()
            showToast("Размещение отменено.", theme.SubText)
        elseif state.selected then
            trySetRally()
        end
    end
end)

getRemote("ProductionUpdate").OnClientEvent:Connect(refreshQueue)

-- ============================================================
--  Видимость и валидация выбора
-- ============================================================
updateVisibility = function()
    local visible = workspace:FindFirstChild("ResourceNodes") ~= nil
    if not visible then
        visible = #CollectionService:GetTagged("Building") > 0
    end

    if root.Visible ~= visible then
        root.Visible = visible
        if not visible then
            clearGhost()
            deselectBuilding()
            hideTooltip()
        end
    end
end

validateSelection = function()
    local building = state.selected
    if building and (not building.Parent or building:GetAttribute("OwnerUserId") ~= player.UserId) then
        deselectBuilding()
    end
end

-- ============================================================
--  Масштаб панели под размер экрана
-- ============================================================
local function updateScale()
    local camera = workspace.CurrentCamera
    if not camera then
        return
    end
    local viewport = camera.ViewportSize
    local scale = math.clamp(viewport.Y / 900, 0.62, 1)
    uiScale.Scale = scale
    -- Компенсируем масштаб по высоте: панель всегда занимает весь экран,
    -- а ширина и содержимое аккуратно уменьшаются вместе с UIScale.
    sidebar.Size = UDim2.new(0, SIDEBAR_WIDTH, 1 / scale, 0)

    -- На низких экранах блок подсказок перекрыл бы очередь производства.
    helpPanel.Visible = viewport.Y >= 500
end

local function bindCamera()
    local camera = workspace.CurrentCamera
    if camera then
        updateScale()
        camera:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale)
    end
end

workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(bindCamera)
bindCamera()

-- ============================================================
--  Главный цикл
-- ============================================================
local lastSlow = 0
local lastThemeFaction = nil
local lastThemeTeam = nil

RunService.Heartbeat:Connect(function(dt)
    updateMoney(dt)
    updateQueueProgress()
    updateGhost()

    if tooltip.Visible and state.hover then
        local camera = workspace.CurrentCamera
        local viewport = camera and camera.ViewportSize or Vector2.new(1280, 720)
        local mouse = UserInputService:GetMouseLocation()
        local x = mouse.X - 254
        if x < 8 then
            x = mouse.X + 18
        end
        tooltip.Position = UDim2.fromOffset(x, math.clamp(mouse.Y - 60, 8, math.max(8, viewport.Y - 168)))
    end

    local now = os.clock()
    if now - lastSlow < 0.2 then
        return
    end
    lastSlow = now

    updateVisibility()
    if not root.Visible then
        return
    end

    local faction = player:GetAttribute("Faction") or "Noobs"
    local teamColor = TeamColors.GetPlayerColor(player)
    if faction ~= lastThemeFaction or teamColor ~= lastThemeTeam then
        lastThemeFaction = faction
        lastThemeTeam = teamColor
        applyTheme(faction)

        -- Перекрашиваем мировые метки под новый цвет команды.
        for _, model in pairs(rallyFlags) do
            model:Destroy()
        end
        rallyFlags = {}
        if state.selected then
            createRallyRing(state.selected)
        end
    end

    updateMinimap()
    updateCardsAffordability()
    validateSelection()
    syncRallyFlags()
end)

-- ============================================================
--  Инициализация
-- ============================================================
lastThemeFaction = player:GetAttribute("Faction") or "Noobs"
lastThemeTeam = TeamColors.GetPlayerColor(player)

applyTheme(lastThemeFaction)
setTab(state.tab)
syncRallyFlags()
updateMinimap()
updateVisibility()


-- ============================================================
--  Панель улучшений технологического здания
-- ============================================================
local upgradePanel = newInstance("Frame", {
    Position = UDim2.new(0, 10, 1, -96),
    Size = UDim2.new(1, -20, 0, 86),
    BackgroundColor3 = theme.Panel,
    BackgroundTransparency = 0.12,
    BorderSizePixel = 0,
    Visible = false,
}, sidebar)
addCorner(upgradePanel, 4)
local upgradeStroke = addStroke(upgradePanel, theme.Accent, 1, 0.2)

local upgradeTitle = newInstance("TextLabel", {
    Position = UDim2.fromOffset(7, 3),
    Size = UDim2.new(1, -14, 0, 12),
    BackgroundTransparency = 1,
    Text = "УЛУЧШЕНИЯ",
    Font = Enum.Font.GothamBold,
    TextSize = 9,
    TextColor3 = theme.SubText,
    TextXAlignment = Enum.TextXAlignment.Left,
}, upgradePanel)

local upgradeHint = newInstance("TextLabel", {
    AnchorPoint = Vector2.new(1, 0),
    Position = UDim2.new(1, -7, 0, 3),
    Size = UDim2.fromOffset(150, 12),
    BackgroundTransparency = 1,
    Text = "",
    Font = Enum.Font.Gotham,
    TextSize = 8,
    TextColor3 = theme.SubText,
    TextXAlignment = Enum.TextXAlignment.Right,
    TextTruncate = Enum.TextTruncate.AtEnd,
}, upgradePanel)

local upgradeContainer = newInstance("Frame", {
    Position = UDim2.fromOffset(6, 17),
    Size = UDim2.new(1, -12, 1, -23),
    BackgroundTransparency = 1,
}, upgradePanel)

local upgradeLayout = newInstance("UIListLayout", {
    Padding = UDim.new(0, 5),
    FillDirection = Enum.FillDirection.Horizontal,
    SortOrder = Enum.SortOrder.LayoutOrder,
    VerticalAlignment = Enum.VerticalAlignment.Top,
}, upgradeContainer)

local upgradeButtons = {}

local function clearUpgradeButtons()
    for _, item in ipairs(upgradeButtons) do
        if item.button.Parent then
            item.button:Destroy()
        end
    end
    upgradeButtons = {}
end

-- ============================================================
--  Панель способности супер-юнита
-- ============================================================
local abilityPanel = newInstance("Frame", {
    Position = UDim2.new(0, 10, 1, -96),
    Size = UDim2.new(1, -20, 0, 86),
    BackgroundColor3 = theme.Panel,
    BackgroundTransparency = 0.1,
    BorderSizePixel = 0,
    Visible = false,
}, sidebar)
addCorner(abilityPanel, 4)
local abilityStroke = addStroke(abilityPanel, Color3.fromRGB(255, 196, 72), 1.2, 0.15)

local abilityTitle = newInstance("TextLabel", {
    Position = UDim2.fromOffset(7, 3),
    Size = UDim2.new(1, -14, 0, 12),
    BackgroundTransparency = 1,
    Text = "СУПЕР-СПОСОБНОСТЬ",
    Font = Enum.Font.GothamBold,
    TextSize = 9,
    TextColor3 = Color3.fromRGB(255, 210, 120),
    TextXAlignment = Enum.TextXAlignment.Left,
}, abilityPanel)

local abilityNameLabel = newInstance("TextLabel", {
    Position = UDim2.fromOffset(7, 16),
    Size = UDim2.new(1, -14, 0, 15),
    BackgroundTransparency = 1,
    Text = "",
    Font = Enum.Font.GothamBlack,
    TextSize = 12,
    TextColor3 = Color3.fromRGB(255, 226, 160),
    TextXAlignment = Enum.TextXAlignment.Left,
    TextTruncate = Enum.TextTruncate.AtEnd,
}, abilityPanel)

local abilityDescLabel = newInstance("TextLabel", {
    Position = UDim2.fromOffset(7, 31),
    Size = UDim2.new(1, -14, 0, 12),
    BackgroundTransparency = 1,
    Text = "",
    Font = Enum.Font.Gotham,
    TextSize = 8,
    TextColor3 = theme.SubText,
    TextXAlignment = Enum.TextXAlignment.Left,
    TextTruncate = Enum.TextTruncate.AtEnd,
}, abilityPanel)

local abilityButton = newInstance("TextButton", {
    Position = UDim2.fromOffset(7, 48),
    Size = UDim2.new(1, -14, 0, 30),
    BackgroundColor3 = Color3.fromRGB(96, 62, 18),
    Text = "",
    Font = Enum.Font.GothamBold,
    TextSize = 11,
    TextColor3 = Color3.fromRGB(255, 236, 196),
    AutoButtonColor = false,
    BorderSizePixel = 0,
}, abilityPanel)
addCorner(abilityButton, 4)
local abilityButtonStroke = addStroke(abilityButton, Color3.fromRGB(255, 200, 100), 1, 0.25)
local abilityFill = newInstance("Frame", {
    Size = UDim2.new(0, 0, 1, 0),
    BackgroundColor3 = Color3.fromRGB(255, 190, 70),
    BackgroundTransparency = 0.45,
    BorderSizePixel = 0,
}, abilityButton)
addCorner(abilityFill, 4)

local abilityLabel = newInstance("TextLabel", {
    Size = UDim2.fromScale(1, 1),
    BackgroundTransparency = 1,
    Text = "",
    Font = Enum.Font.GothamBold,
    TextSize = 11,
    TextColor3 = Color3.fromRGB(255, 240, 210),
    TextXAlignment = Enum.TextXAlignment.Center,
    ZIndex = 2,
}, abilityButton)
