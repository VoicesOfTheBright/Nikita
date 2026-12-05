-- InterfaceTheme.lua (ModuleScript)
-- Единая палитра интерфейса в стиле C&C3: Tiberium Wars.
-- Цвета боковой панели зависят от фракции игрока:
--   Noobs  — синий по краям, зелёный в центре;
--   Guests — красный по краям, чёрный в центре.
-- Здесь же описаны вкладки строительства и правила поиска рендеров.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local InterfaceTheme = {}

-- ============================================================
--  Вкладки боковой панели
-- ============================================================
InterfaceTheme.TabOrder = { "Structures", "Defense", "Infantry", "Vehicle", "Aircraft", "Super" }

InterfaceTheme.Categories = {
    Structures = {
        Id = "Structures",
        Label = "ПОСТРОЙКИ",
        Short = "ПОСТ",
        Kind = "Building",
        Icon = "structure",
        Hint = "Возведение зданий базы",
    },
    Defense = {
        Id = "Defense",
        Label = "ОБОРОНА",
        Short = "ОБОР",
        Kind = "Building",
        Icon = "defense",
        Hint = "Турели, стены и ПВО",
    },
    Infantry = {
        Id = "Infantry",
        Label = "ПЕХОТА",
        Short = "ПЕХ",
        Kind = "Unit",
        Icon = "infantry",
        Hint = "Обучение пехоты",
    },
    Vehicle = {
        Id = "Vehicle",
        Label = "НАЗЕМНАЯ ТЕХНИКА",
        Short = "ТЕХ",
        Kind = "Unit",
        Icon = "vehicle",
        Hint = "Сборка наземной техники",
    },
    Aircraft = {
        Id = "Aircraft",
        Label = "ВОЗДУШНАЯ ТЕХНИКА",
        Short = "АВИА",
        Kind = "Unit",
        Icon = "aircraft",
        Hint = "Сборка воздушных машин",
    },
    Super = {
        Id = "Super",
        Label = "СУПЕР-ЮНИТ",
        Short = "СУПЕР",
        Kind = "Unit",
        Icon = "super",
        Hint = "Эксклюзивный юнит фракции (только один)",
    },
}

-- ============================================================
--  Тиры юнитов
-- ============================================================
InterfaceTheme.TierNames = {
    [1] = "ТИР 1 · СТАРТ",
    [2] = "ТИР 2",
    [3] = "ТИР 3",
    [4] = "ТИР 4 · СУПЕР",
}

InterfaceTheme.TierShort = {
    [1] = "T1",
    [2] = "T2",
    [3] = "T3",
    [4] = "T4",
}

InterfaceTheme.TierColors = {
    [1] = Color3.fromRGB(150, 200, 220),
    [2] = Color3.fromRGB(110, 222, 132),
    [3] = Color3.fromRGB(190, 144, 255),
    [4] = Color3.fromRGB(255, 196, 72),
}

function InterfaceTheme.GetTierColor(tier)
    return InterfaceTheme.TierColors[tier] or InterfaceTheme.TierColors[1]
end

function InterfaceTheme.GetTierLabel(tier)
    return InterfaceTheme.TierNames[tier] or InterfaceTheme.TierNames[1]
end

-- ============================================================
--  Темы фракций
-- ============================================================
InterfaceTheme.Factions = {
    Noobs = {
        Name = "Noobs",
        DisplayName = "NOOBS",
        -- Синий по краям, зелёный внутри.
        Edge = Color3.fromRGB(32, 104, 196),
        Inner = Color3.fromRGB(52, 148, 86),
        EdgeDeep = Color3.fromRGB(12, 36, 62),
        InnerDeep = Color3.fromRGB(14, 48, 30),
        Accent = Color3.fromRGB(128, 232, 156),
        Glow = Color3.fromRGB(88, 216, 128),
        Panel = Color3.fromRGB(12, 24, 20),
        ButtonBase = Color3.fromRGB(16, 34, 28),
        ButtonHover = Color3.fromRGB(28, 58, 46),
        Border = Color3.fromRGB(72, 136, 100),
        Text = Color3.fromRGB(232, 248, 238),
        SubText = Color3.fromRGB(160, 198, 178),
        Money = Color3.fromRGB(255, 222, 128),
        Danger = Color3.fromRGB(255, 108, 88),
        Success = Color3.fromRGB(132, 240, 160),
        Minimap = Color3.fromRGB(10, 22, 18),
        TabIdle = Color3.fromRGB(10, 22, 18),
        TabActive = Color3.fromRGB(36, 92, 62),
    },
    Guests = {
        Name = "Guests",
        DisplayName = "GUESTS",
        -- Красный по краям, чёрный внутри.
        Edge = Color3.fromRGB(198, 38, 46),
        Inner = Color3.fromRGB(10, 9, 11),
        EdgeDeep = Color3.fromRGB(52, 8, 12),
        InnerDeep = Color3.fromRGB(6, 6, 8),
        Accent = Color3.fromRGB(255, 92, 82),
        Glow = Color3.fromRGB(235, 62, 54),
        Panel = Color3.fromRGB(10, 8, 10),
        ButtonBase = Color3.fromRGB(18, 12, 14),
        ButtonHover = Color3.fromRGB(38, 20, 22),
        Border = Color3.fromRGB(118, 44, 48),
        Text = Color3.fromRGB(244, 234, 234),
        SubText = Color3.fromRGB(186, 160, 160),
        Money = Color3.fromRGB(255, 214, 150),
        Danger = Color3.fromRGB(255, 96, 82),
        Success = Color3.fromRGB(240, 150, 120),
        Minimap = Color3.fromRGB(12, 8, 9),
        TabIdle = Color3.fromRGB(12, 8, 9),
        TabActive = Color3.fromRGB(82, 20, 24),
    },
}

function InterfaceTheme.Get(factionName)
    return InterfaceTheme.Factions[factionName] or InterfaceTheme.Factions.Noobs
end

-- Градиент панели: по краям — EdgeDeep, в центре — InnerDeep.
function InterfaceTheme.PanelSequence(theme)
    return ColorSequence.new({
        ColorSequenceKeypoint.new(0, theme.EdgeDeep),
        ColorSequenceKeypoint.new(0.5, theme.InnerDeep),
        ColorSequenceKeypoint.new(1, theme.EdgeDeep),
    })
end

-- Яркий градиент (заголовки, полоски): Edge → Inner → Edge.
function InterfaceTheme.AccentSequence(theme)
    return ColorSequence.new({
        ColorSequenceKeypoint.new(0, theme.Edge),
        ColorSequenceKeypoint.new(0.5, theme.Inner),
        ColorSequenceKeypoint.new(1, theme.Edge),
    })
end

function InterfaceTheme.ButtonSequence(theme)
    return ColorSequence.new({
        ColorSequenceKeypoint.new(0, theme.ButtonBase),
        ColorSequenceKeypoint.new(1, theme.TabActive),
    })
end

-- Фон самой боковой панели: яркие края фракции и центр.
-- Noobs: синий → зелёный; Guests: красный → чёрный.
function InterfaceTheme.SidebarSequence(theme)
    return ColorSequence.new({
        ColorSequenceKeypoint.new(0, theme.Edge),
        ColorSequenceKeypoint.new(0.5, theme.Inner),
        ColorSequenceKeypoint.new(1, theme.Edge),
    })
end

-- ============================================================
--  Рендеры построек и юнитов
-- ============================================================
-- Разработчик может задать рендер тремя способами:
--   1) data.Render = "rbxassetid://1234567890"  (или число 1234567890);
--   2) положить ImageLabel/Decal с нужной картинкой в ReplicatedStorage.Renders
--      и назвать объект так же, как тип (например, NoobBarracks);
--   3) положить Model в ReplicatedStorage.Renders с тем же именем —
--      тогда кнопка покажет живой 3D-превью через ViewportFrame.
InterfaceTheme.RendersFolderName = "Renders"

local function assetFromString(value)
    if string.match(value, "^%d+$") then
        return "rbxassetid://" .. value
    end
    if string.find(value, "rbxassetid://", 1, true) then
        return value
    end
    if string.match(value, "^rbxasset") then
        return value
    end
    return nil
end

local function renderFromInstance(instance)
    if not instance then
        return nil
    end

    if instance:IsA("ImageLabel") or instance:IsA("ImageButton") then
        if instance.Image ~= "" then
            return { Kind = "Image", Image = instance.Image }
        end
    elseif instance:IsA("Decal") or instance:IsA("Texture") then
        if instance.Texture ~= "" then
            return { Kind = "Image", Image = instance.Texture }
        end
    elseif instance:IsA("Model") then
        return { Kind = "Model", Model = instance }
    end

    return nil
end

function InterfaceTheme.ResolveRender(data, typeName)
    if type(data) ~= "table" then
        return nil
    end

    local render = data.Render
    if typeof(render) == "string" and render ~= "" then
        local asset = assetFromString(render)
        if asset then
            return { Kind = "Image", Image = asset }
        end
    elseif typeof(render) == "number" then
        return { Kind = "Image", Image = "rbxassetid://" .. tostring(render) }
    elseif typeof(render) == "Instance" then
        local resolved = renderFromInstance(render)
        if resolved then
            return resolved
        end
    end

    local folder = ReplicatedStorage:FindFirstChild(InterfaceTheme.RendersFolderName)
    if folder then
        local candidates = { typeName, data.ModelName }
        for _, name in ipairs(candidates) do
            if name then
                local resolved = renderFromInstance(folder:FindFirstChild(name))
                if resolved then
                    return resolved
                end
            end
        end
    end

    return nil
end

-- Короткие инициалы для фолбэка, если рендер ещё не добавлен.
function InterfaceTheme.Initials(name)
    local initials = ""
    for word in string.gmatch(tostring(name or ""), "%a+") do
        initials = initials .. string.sub(word, 1, 1)
        if #initials >= 2 then
            break
        end
    end
    if initials == "" then
        initials = string.sub(tostring(name or "?"), 1, 2)
    end
    return string.upper(initials)
end

return InterfaceTheme
