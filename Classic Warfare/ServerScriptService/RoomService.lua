-- RoomService.lua (Script)
-- Приватные комнаты: резервирование сервера, код доступа и передача режима матча.

local DataStoreService = game:GetService("DataStoreService")
local TeleportService = game:GetService("TeleportService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig"))
local RemoteSetup = require(script.Parent:WaitForChild("ServerModules"):WaitForChild("RemoteSetup"))

local createRoom = RemoteSetup.Get("CreateRoom")
local joinRoom = RemoteSetup.Get("JoinRoom")

local roomStore = DataStoreService:GetDataStore(GameConfig.RoomStoreName)

local function generateCode()
    local chars = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
    local code = ""
    for _ = 1, GameConfig.RoomCodeLength do
        local index = math.random(1, #chars)
        code ..= string.sub(chars, index, index)
    end
    return code
end

local function normalizeFaction(factionName)
    return (factionName == "Guests") and "Guests" or "Noobs"
end

local function normalizeMode(modeName)
    return GameConfig.GameModes[modeName] and modeName or GameConfig.DefaultGameMode
end

createRoom.OnServerEvent:Connect(function(player, factionName, modeName)
    factionName = normalizeFaction(factionName)
    local mode = normalizeMode(modeName)

    RemoteSetup.NotifyPlayer(player, "Резервирую сервер...", Color3.fromRGB(120, 190, 255), "info")

    local accessCode
    local reserveOk = pcall(function()
        accessCode = TeleportService:ReserveServerAsync(GameConfig.MatchPlaceId)
    end)

    if not reserveOk or type(accessCode) ~= "string" then
        RemoteSetup.NotifyPlayer(player, "Не удалось создать комнату. Попробуйте позже.", Color3.fromRGB(255, 120, 120), "warning")
        return
    end

    local code = generateCode()
    local record = {
        hostUserId = player.UserId,
        hostFaction = factionName,
        hostMode = mode,
        accessCode = accessCode,
        createdAt = os.time(),
        expiresAt = os.time() + 3600,
    }

    local saveOk = pcall(function()
        roomStore:SetAsync("room_" .. code, record)
    end)

    if not saveOk then
        RemoteSetup.NotifyPlayer(player, "Не удалось сохранить комнату.", Color3.fromRGB(255, 120, 120), "warning")
        return
    end

    local options = Instance.new("TeleportOptions")
    options.ReservedServerAccessCode = accessCode
    options:SetTeleportData({
        roomCode = code,
        isHost = true,
        matchMode = mode,
        faction = factionName,
        factions = { [tostring(player.UserId)] = factionName },
    })

    local teleportOk = pcall(function()
        TeleportService:TeleportAsync(GameConfig.MatchPlaceId, { player }, options)
    end)

    if not teleportOk then
        RemoteSetup.NotifyPlayer(player, "Телепортация не удалась.", Color3.fromRGB(255, 120, 120), "warning")
    end
end)

joinRoom.OnServerEvent:Connect(function(player, code, factionName)
    if type(code) ~= "string" then
        return
    end

    code = string.upper(string.gsub(code, "%s", ""))
    if #code < 4 then
        return
    end

    factionName = normalizeFaction(factionName)

    local record
    local ok = pcall(function()
        record = roomStore:GetAsync("room_" .. code)
    end)

    if not ok or type(record) ~= "table" then
        RemoteSetup.NotifyPlayer(player, "Комната не найдена.", Color3.fromRGB(255, 120, 120), "warning")
        return
    end

    if (record.expiresAt or 0) < os.time() then
        RemoteSetup.NotifyPlayer(player, "Срок действия комнаты истёк.", Color3.fromRGB(255, 120, 120), "warning")
        return
    end

    local options = Instance.new("TeleportOptions")
    options.ReservedServerAccessCode = record.accessCode
    options:SetTeleportData({
        roomCode = code,
        matchMode = record.hostMode or GameConfig.DefaultGameMode,
        faction = factionName,
        factions = { [tostring(player.UserId)] = factionName },
    })

    local teleportOk = pcall(function()
        TeleportService:TeleportAsync(GameConfig.MatchPlaceId, { player }, options)
    end)

    if not teleportOk then
        RemoteSetup.NotifyPlayer(player, "Телепортация не удалась.", Color3.fromRGB(255, 120, 120), "warning")
    end
end)

