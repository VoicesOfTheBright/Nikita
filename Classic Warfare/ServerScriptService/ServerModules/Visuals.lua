-- Visuals.lua (ModuleScript)
-- Серверные 3D-эффекты: волны захвата, вспышки, лучи между сборщиком и складом.

local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")

local Visuals = {}

local function makeEffectPart(position, color)
    local part = Instance.new("Part")
    part.Name = "CaptureWave"
    part.Anchored = true
    part.CanCollide = false
    part.CanQuery = false
    part.CanTouch = false
    part.CastShadow = false
    part.Material = Enum.Material.Neon
    part.Color = color
    part.Shape = Enum.PartType.Cylinder
    part.Size = Vector3.new(0.35, 6, 6)
    part.CFrame = CFrame.new(position - Vector3.new(0, 0.4, 0)) * CFrame.Angles(0, 0, math.rad(90))
    part.Transparency = 0.15
    part.Parent = workspace
    return part
end

-- Расходящееся кольцо по земле при захвате точки.
function Visuals.CaptureBurst(position, color)
    local ring = makeEffectPart(position, color)
    Debris:AddItem(ring, 2)

    local tween = TweenService:Create(
        ring,
        TweenInfo.new(1.1, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
        {
            Size = Vector3.new(0.25, 34, 34),
            Transparency = 1,
        }
    )
    tween:Play()

    task.delay(0.15, function()
        if not ring.Parent then
            return
        end
        local inner = makeEffectPart(position, Color3.fromRGB(255, 255, 255))
        Debris:AddItem(inner, 1.5)
        TweenService:Create(
            inner,
            TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
            { Size = Vector3.new(0.2, 18, 18), Transparency = 1 }
        ):Play()
    end)
end

-- Вертикальная вспышка над точкой.
function Visuals.CapturePillar(position, color)
    local pillar = Instance.new("Part")
    pillar.Name = "CapturePillar"
    pillar.Anchored = true
    pillar.CanCollide = false
    pillar.CanQuery = false
    pillar.CanTouch = false
    pillar.CastShadow = false
    pillar.Material = Enum.Material.Neon
    pillar.Color = color
    pillar.Size = Vector3.new(2, 34, 2)
    pillar.CFrame = CFrame.new(position + Vector3.new(0, 17, 0))
    pillar.Transparency = 0.35
    pillar.Parent = workspace
    Debris:AddItem(pillar, 1.6)

    TweenService:Create(
        pillar,
        TweenInfo.new(1.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
        { Size = Vector3.new(0.2, 42, 0.2), Transparency = 1 }
    ):Play()
end

-- Луч-привязка сборщика к складу. Возвращает Beam, чтобы потом удалить.
function Visuals.CreateTether(harvesterModel, warehouseModel, color)
    local harvesterPart = harvesterModel and harvesterModel.PrimaryPart
    local warehousePart = warehouseModel and warehouseModel.PrimaryPart

    if not harvesterPart or not warehousePart then
        return nil
    end

    local a0 = Instance.new("Attachment")
    a0.Name = "TetherA"
    a0.Parent = harvesterPart

    local a1 = Instance.new("Attachment")
    a1.Name = "TetherB"
    a1.Parent = warehousePart

    local beam = Instance.new("Beam")
    beam.Name = "HarvesterTether"
    beam.Attachment0 = a0
    beam.Attachment1 = a1
    beam.Width0 = 0.22
    beam.Width1 = 0.55
    beam.FaceCamera = true
    beam.LightEmission = 0.85
    beam.LightInfluence = 0.2
    beam.Color = ColorSequence.new(color)
    beam.Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0.15),
        NumberSequenceKeypoint.new(0.5, 0.4),
        NumberSequenceKeypoint.new(1, 0.1),
    })
    beam.Parent = harvesterPart

    return beam
end

function Visuals.RemoveTether(beam)
    if not beam then
        return
    end

    if beam.Attachment0 then
        beam.Attachment0:Destroy()
    end
    if beam.Attachment1 then
        beam.Attachment1:Destroy()
    end
    beam:Destroy()
end

-- Подсветка владельца для моделей (юниты, постройки, точки).
function Visuals.SetHighlight(model, color)
    local highlight = model:FindFirstChild("OwnerHighlight")
    if not highlight then
        highlight = Instance.new("Highlight")
        highlight.Name = "OwnerHighlight"
        highlight.DepthMode = Enum.HighlightDepthMode.Occluded
        highlight.Parent = model
    end

    highlight.FillColor = color
    highlight.OutlineColor = color
    highlight.FillTransparency = 0.82
    highlight.OutlineTransparency = 0.25
    return highlight
end

return Visuals
