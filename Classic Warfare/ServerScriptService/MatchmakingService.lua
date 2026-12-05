-- MatchmakingService.lua (Script)
-- Очередь быстрого матча до 8 игроков, комната на ReserveServerAsync,
-- передача режима и фракций через TeleportData.

local TeleportService = game:GetService("TeleportService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig"))
local RemoteSetup = require(script.Parent:WaitForChild("ServerModules"):WaitForChild("RemoteSetup"))

local startMatch = RemoteSetup.Get("StartMatch")

local queue = {}
local teleporting = false

local function normalizeFaction(factionName)
    return (factionName == "Guests") and "Guests" or "Noobs"
end

local function normalizeMode(modeName)
    return GameConfig.GameModes[modeName] and modeName or GameConfig.DefaultGameMode
end

local function isQueued(player)
    for _, entry in ipairs(queue) do
        if entry.player == player then
            return true
        end
    end
    return false
end

local function tryStartMatch()
    if teleporting then
        return
    end
    if #queue < GameConfig.MaxPlayersPerMatch then
        return
    end

    teleporting = true

    local batch = {}
    local factions = {}
    local playersToTeleport = {}

    for _ = 1, GameConfig.MaxPlayersPerMatch do
        local entry = table.remove(queue, 1)
        if entry and entry.player and entry.player.Parent then
            table.insert(batch, entry)
            table.insert(playersToTeleport, entry.player)
            factions[tostring(entry.player.UserId)] = entry.faction
        end
    end

    if #playersToTeleport == 0 then
        teleporting = false
        return
    end

    local mode = batch[1] and batch[1].mode or GameConfig.DefaultGameMode

    local reserveOk, accessCode = pcall(function()
        return select(1, TeleportService:ReserveServerAsync(GameConfig.MatchPlaceId))
    end)

    if not reserveOk or type(accessCode) ~= "string" then
        -- Возвращаем игроков в очередь, чтобы они не потеряли место.
        for index, entry in ipairs(batch) do
            table.insert(queue, index, entry)
        end
        teleporting = false
        for _, entry in ipairs(batch) do
            RemoteSetup.NotifyPlayer(entry.player, "Не удалось найти сервер. Попробуйте ещё раз.", Color3.fromRGB(255, 120, 120), "warning")
        end
        return
    end

    local options = Instance.new("TeleportOptions")
    options.ReservedServerAccessCode = accessCode
    options:SetTeleportData({
        matchStartedAt = os.time(),
        isMatch = true,
        matchMode = mode,
        factions = factions,
    })

    local teleportOk = pcall(function()
        TeleportService:TeleportAsync(GameConfig.MatchPlaceId, playersToTeleport, options)
    end)

    if not teleportOk then
        for _, entry in ipairs(batch) do
            RemoteSetup.NotifyPlayer(entry.player, "Телепортация не удалась. Попробуйте ещё раз.", Color3.fromRGB(255, 120, 120), "warning")
        end
    end

    teleporting = false
end

startMatch.OnServerEvent:Connect(function(player, factionName, modeName)
    if isQueued(player) then
        return
    end

    local faction = normalizeFaction(factionName)
    local mode = normalizeMode(modeName)
    player:SetAttribute("Faction", faction)

    table.insert(queue, {
        player = player,
        faction = faction,
        mode = mode,
    })

    RemoteSetup.NotifyPlayer(
        player,
        string.format("В очереди: %d/%d", #queue, GameConfig.MaxPlayersPerMatch),
        Color3.fromRGB(130, 200, 255),
        "queue"
    )

    tryStartMatch()
end)

Players.PlayerRemoving:Connect(function(player)
    for index = #queue, 1, -1 do
        if queue[index].player == player then
            table.remove(queue, index)
        end
    end
end)
