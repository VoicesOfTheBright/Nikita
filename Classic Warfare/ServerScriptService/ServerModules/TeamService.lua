-- TeamService.lua (ModuleScript)
-- Выдаёт игрокам цвета.
-- FFA: каждому игроку уникальный случайный цвет из 8.
-- Teams: Noobs — синие, Guests — красные.
-- Нейтральные постройки всегда белые (см. TeamColors.Neutral).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig"))
local TeamColors = require(ReplicatedStorage:WaitForChild("TeamColors"))
local Factions = require(ReplicatedStorage:WaitForChild("Factions"))
local RemoteSetup = require(script.Parent:WaitForChild("RemoteSetup"))

local TeamService = {}

TeamService.Mode = GameConfig.DefaultGameMode or "FFA"

local assignments = {}      -- [userId] = {entry = paletteEntry, index = n, faction = "Noobs"/"Guests"}
local availableColors = {}  -- имена свободных цветов
local characterConnections = {}
local modeLoadedFromTeleport = false
local started = false
local rng = Random.new()

local function shuffle(list)
    for i = #list, 2, -1 do
        local j = rng:NextInteger(1, i)
        list[i], list[j] = list[j], list[i]
    end
end

local function refillColors()
    availableColors = {}
    for index, entry in ipairs(TeamColors.Palette) do
        table.insert(availableColors, { name = entry.Name, index = index })
    end
    shuffle(availableColors)
end

local function applyCharacter(player, character)
    local entry = assignments[player.UserId]
    if not entry or not character then
        return
    end

    local color = entry.entry.Color

    local oldHighlight = character:FindFirstChild("TeamHighlight")
    if oldHighlight then
        oldHighlight:Destroy()
    end

    local highlight = Instance.new("Highlight")
    highlight.Name = "TeamHighlight"
    highlight.FillColor = color
    highlight.OutlineColor = color
    highlight.FillTransparency = 0.78
    highlight.OutlineTransparency = 0.15
    highlight.DepthMode = Enum.HighlightDepthMode.Occluded
    highlight.Parent = character

    local root = character:FindFirstChild("HumanoidRootPart")
    if root then
        local oldRing = root:FindFirstChild("TeamRing")
        if oldRing then
            oldRing:Destroy()
        end

        local ring = Instance.new("Part")
        ring.Name = "TeamRing"
        ring.Shape = Enum.PartType.Cylinder
        ring.Size = Vector3.new(0.2, 5.5, 5.5)
        ring.CFrame = root.CFrame * CFrame.new(0, -2.7, 0) * CFrame.Angles(0, 0, math.rad(90))
        ring.Anchored = false
        ring.CanCollide = false
        ring.CanQuery = false
        ring.CanTouch = false
        ring.CastShadow = false
        ring.Material = Enum.Material.Neon
        ring.Color = color
        ring.Transparency = 0.35
        ring.Massless = true
        ring.Parent = root

        local weld = Instance.new("WeldConstraint")
        weld.Part0 = root
        weld.Part1 = ring
        weld.Parent = ring
    end

    local oldTag = character:FindFirstChild("TeamNameTag")
    if oldTag then
        oldTag:Destroy()
    end

    local head = character:FindFirstChild("Head")
    if head then
        local billboard = Instance.new("BillboardGui")
        billboard.Name = "TeamNameTag"
        billboard.Size = UDim2.fromOffset(150, 44)
        billboard.StudsOffset = Vector3.new(0, 2.4, 0)
        billboard.AlwaysOnTop = true
        billboard.MaxDistance = 90
        billboard.Adornee = head
        billboard.Parent = head

        local stripe = Instance.new("Frame")
        stripe.Size = UDim2.new(1, 0, 0, 5)
        stripe.Position = UDim2.new(0, 0, 1, -5)
        stripe.BackgroundColor3 = color
        stripe.BorderSizePixel = 0
        stripe.Parent = billboard

        local label = Instance.new("TextLabel")
        label.Size = UDim2.new(1, 0, 0, 26)
        label.BackgroundTransparency = 1
        label.Text = player.DisplayName
        label.TextColor3 = color
        label.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
        label.TextStrokeTransparency = 0.2
        label.TextScaled = true
        label.Font = Enum.Font.GothamBold
        label.Parent = billboard
    end
end

local function bindCharacter(player)
    if characterConnections[player.UserId] then
        return
    end

    characterConnections[player.UserId] = true

    player.CharacterAdded:Connect(function(character)
        task.wait(0.15)
        applyCharacter(player, character)
        character:WaitForChild("Humanoid", 5)
        task.wait(0.5)
        applyCharacter(player, character)
    end)

    if player.Character then
        task.defer(applyCharacter, player, player.Character)
    end
end

local function assignFFA(player)
    if not player:GetAttribute("Faction") then
        player:SetAttribute("Faction", "Noobs")
    end

    if #availableColors == 0 then
        player:SetAttribute("Spectator", true)
        player:SetAttribute("TeamColor", TeamColors.Neutral.Color)
        player:SetAttribute("TeamColorName", TeamColors.Neutral.Name)
        player:SetAttribute("TeamColorDisplay", TeamColors.Neutral.DisplayName)
        RemoteSetup.NotifyPlayer(player, "Все 8 цветов заняты — вы наблюдатель.", TeamColors.Neutral.Color, "warning")
        return
    end

    local slot = table.remove(availableColors, 1)
    local entry = TeamColors.GetByIndex(slot.index)

    assignments[player.UserId] = {
        entry = entry,
        index = slot.index,
        faction = player:GetAttribute("Faction") or "Noobs",
    }

    player:SetAttribute("Spectator", false)
    player:SetAttribute("TeamColor", entry.Color)
    player:SetAttribute("TeamColorName", entry.Name)
    player:SetAttribute("TeamColorDisplay", entry.DisplayName)
    player:SetAttribute("TeamIndex", slot.index)
    player:SetAttribute("GameMode", "FFA")

    RemoteSetup.NotifyPlayer(player, "Ваш цвет: " .. entry.DisplayName, entry.Color, "color")
end

local function assignTeams(player)
    local faction = player:GetAttribute("Faction")
    if faction ~= "Noobs" and faction ~= "Guests" then
        faction = "Noobs"
        player:SetAttribute("Faction", faction)
    end

    -- В командном режиме белый не используем: он зарезервирован за нейтралами.
    local colorName = (faction == "Guests") and "Red" or "Blue"
    local entry = TeamColors.Get(colorName)
    local factionData = Factions.Get(faction)
    local factionDisplay = factionData and factionData.DisplayName or faction

    assignments[player.UserId] = {
        entry = entry,
        index = (colorName == "Red") and 1 or 2,
        faction = faction,
    }

    player:SetAttribute("Spectator", false)
    player:SetAttribute("TeamColor", entry.Color)
    player:SetAttribute("TeamColorName", entry.Name)
    player:SetAttribute("TeamColorDisplay", entry.DisplayName .. " · " .. factionDisplay)
    player:SetAttribute("TeamIndex", (colorName == "Red") and 1 or 2)
    player:SetAttribute("GameMode", "Teams")

    RemoteSetup.NotifyPlayer(
        player,
        factionDisplay .. " — " .. entry.DisplayName,
        entry.Color,
        "color"
    )
end

function TeamService.GetMode()
    return TeamService.Mode
end

function TeamService.GetAssignment(player)
    return player and assignments[player.UserId] or nil
end

function TeamService.GetPlayerColor(player)
    return TeamColors.GetPlayerColor(player)
end

function TeamService.GetPlayerColorEntry(player)
    local assignment = TeamService.GetAssignment(player)
    if assignment then
        return assignment.entry
    end
    return TeamColors.Neutral
end

function TeamService.IsSpectator(player)
    return player and player:GetAttribute("Spectator") == true
end

function TeamService.Assign(player)
    if not player or not player.Parent then
        return
    end

    if assignments[player.UserId] then
        applyCharacter(player, player.Character)
        return
    end

    if TeamService.Mode == "FFA" then
        assignFFA(player)
    else
        assignTeams(player)
    end

    bindCharacter(player)
    applyCharacter(player, player.Character)
end

function TeamService.SetMode(mode, silent)
    if not GameConfig.GameModes[mode] then
        mode = GameConfig.DefaultGameMode
    end

    if TeamService.Mode == mode then
        return
    end

    TeamService.Mode = mode
    assignments = {}
    refillColors()

    for _, player in ipairs(Players:GetPlayers()) do
        TeamService.Assign(player)
        player:SetAttribute("GameMode", mode)
    end

    if not silent then
        RemoteSetup.NotifyAll(
            "Режим: " .. GameConfig.GetGameMode(mode).DisplayName,
            Color3.fromRGB(255, 220, 120),
            "mode"
        )
    end
end

function TeamService.Release(player)
    local assignment = assignments[player.UserId]
    if assignment then
        table.insert(availableColors, { name = assignment.entry.Name, index = assignment.index })
        assignments[player.UserId] = nil
    end

    characterConnections[player.UserId] = nil
    player:SetAttribute("TeamColor", nil)
    player:SetAttribute("TeamColorName", nil)
    player:SetAttribute("TeamColorDisplay", nil)
    player:SetAttribute("TeamIndex", nil)
    player:SetAttribute("Spectator", nil)
end

function TeamService.Start()
    if started then
        return
    end
    started = true

    refillColors()

    for _, player in ipairs(Players:GetPlayers()) do
        TeamService.Assign(player)
    end

    Players.PlayerAdded:Connect(function(player)
        -- Режим и фракция матча приходят из лобби через TeleportData.
        local ok, joinData = pcall(function()
            return player:GetJoinData()
        end)
        local teleportData = ok and joinData and joinData.TeleportData or nil

        if type(teleportData) == "table" then
            if not modeLoadedFromTeleport and GameConfig.GameModes[teleportData.matchMode] then
                TeamService.Mode = teleportData.matchMode
                modeLoadedFromTeleport = true
                refillColors()
            end

            local faction = teleportData.faction
            if teleportData.factions then
                faction = teleportData.factions[tostring(player.UserId)] or faction
            end

            if faction == "Noobs" or faction == "Guests" then
                player:SetAttribute("Faction", faction)
            end
        end

        TeamService.Assign(player)
    end)

    Players.PlayerRemoving:Connect(function(player)
        TeamService.Release(player)
    end)
end

return TeamService
