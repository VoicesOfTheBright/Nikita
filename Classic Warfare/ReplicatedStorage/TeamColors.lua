-- TeamColors.lua
-- Единая палитра цветов для режима «каждый сам за себя».
-- 8 цветов = максимальное число игроков в раунде + белый для нейтральных построек.

local TeamColors = {}

TeamColors.MaxPlayers = 8

-- Порядок цветов соответствует слотам 1..8.
-- Name используется в атрибутах и коде, DisplayName — в интерфейсе.
TeamColors.Palette = {
    { Name = "Red",    DisplayName = "Красный",      Color = Color3.fromRGB(235,  55,  55) },
    { Name = "Blue",   DisplayName = "Синий",        Color = Color3.fromRGB( 45, 120, 235) },
    { Name = "Green",  DisplayName = "Зелёный",      Color = Color3.fromRGB( 45, 180,  85) },
    { Name = "Yellow", DisplayName = "Жёлтый",       Color = Color3.fromRGB(245, 210,  65) },
    { Name = "Pink",   DisplayName = "Розовый",      Color = Color3.fromRGB(255, 120, 190) },
    { Name = "Purple", DisplayName = "Фиолетовый",   Color = Color3.fromRGB(150,  80, 220) },
    { Name = "Orange", DisplayName = "Оранжевый",    Color = Color3.fromRGB(255, 140,  35) },
    { Name = "Lime",   DisplayName = "Ярко-зелёный", Color = Color3.fromRGB(145, 255,  70) },
}

-- Нейтральные (ничьи) постройки всегда белые.
TeamColors.Neutral = {
    Name = "Neutral",
    DisplayName = "Нейтральный",
    Color = Color3.fromRGB(255, 255, 255),
}

local byName = {}
for _, entry in ipairs(TeamColors.Palette) do
    byName[entry.Name] = entry
end
byName[TeamColors.Neutral.Name] = TeamColors.Neutral

function TeamColors.Get(name)
    return byName[name] or TeamColors.Neutral
end

function TeamColors.GetByIndex(index)
    return TeamColors.Palette[index] or TeamColors.Neutral
end

function TeamColors.GetNeutralColor()
    return TeamColors.Neutral.Color
end

-- Цвет игрока хранится в атрибуте TeamColor (Color3).
-- Если игрок ещё не получил цвет — возвращаем белый, чтобы ничего не сломать.
function TeamColors.GetPlayerColor(player)
    if not player then
        return TeamColors.Neutral.Color
    end

    local color = player:GetAttribute("TeamColor")
    if typeof(color) == "Color3" then
        return color
    end

    return TeamColors.Neutral.Color
end

function TeamColors.GetPlayerColorName(player)
    if not player then
        return TeamColors.Neutral.Name
    end
    return player:GetAttribute("TeamColorName") or TeamColors.Neutral.Name
end

-- Перекрашивает только те части модели, которые помечены атрибутом
-- TeamColorPart = true. Так не задеваются металл, дерево и декор.
function TeamColors.TintModel(model, color)
    if not model or not color then
        return
    end

    for _, descendant in ipairs(model:GetDescendants()) do
        if descendant:IsA("BasePart") and descendant:GetAttribute("TeamColorPart") == true then
            descendant.Color = color
        end
    end
end

-- Плавная перекраска (для захвата). Возвращает функцию отмены.
function TeamColors.TintModelSmooth(model, color, duration)
    local TweenService = game:GetService("TweenService")
    local tweens = {}

    for _, descendant in ipairs(model:GetDescendants()) do
        if descendant:IsA("BasePart") and descendant:GetAttribute("TeamColorPart") == true then
            local tween = TweenService:Create(
                descendant,
                TweenInfo.new(duration or 0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
                { Color = color }
            )
            tween:Play()
            table.insert(tweens, tween)
        end
    end

    return function()
        for _, tween in ipairs(tweens) do
            tween:Cancel()
        end
    end
end

-- Находит первый цвет, который ещё не занят.
-- Используется как страховка, если перемешивание недоступно.
function TeamColors.FindFreeColor(takenNames)
    for _, entry in ipairs(TeamColors.Palette) do
        if not takenNames[entry.Name] then
            return entry
        end
    end
    return nil
end

return TeamColors
