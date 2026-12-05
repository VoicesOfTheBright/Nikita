-- RemoteSetup.lua (ModuleScript)
-- Создаёт все RemoteEvent-ы на сервере. Безопасно вызывать повторно.
-- Пустые заглушки с теми же именами будут заменены на настоящие RemoteEvent.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RemoteSetup = {}

RemoteSetup.Names = {
    "CreateRoom",
    "JoinRoom",
    "PlaceBuilding",
    "StartMatch",
    "BuildHarvester",
    "TrainUnit",
    "CancelProduction",
    "ProductionUpdate",
    "SetRallyPoint",
    "PurchaseUpgrade",
    "UseSuperAbility",
    "SelectGameMode",
    "Notify",
    "ResourcesChanged",
    "CaptureEvent",
    "HarvesterEvent",
}

local folder = nil

function RemoteSetup.GetFolder()
    if folder and folder.Parent then
        return folder
    end

    folder = ReplicatedStorage:FindFirstChild("Remotes")
    if not folder then
        folder = Instance.new("Folder")
        folder.Name = "Remotes"
        folder.Parent = ReplicatedStorage
    end

    return folder
end

function RemoteSetup.Get(name)
    local remotes = RemoteSetup.GetFolder()
    local existing = remotes:FindFirstChild(name)

    if existing and existing:IsA("RemoteEvent") then
        return existing
    end

    -- В проекте лежали пустые .lua-заглушки. В рантайме они не нужны.
    if existing then
        existing:Destroy()
    end

    local remote = Instance.new("RemoteEvent")
    remote.Name = name
    remote.Parent = remotes
    return remote
end

function RemoteSetup.EnsureAll()
    for _, name in ipairs(RemoteSetup.Names) do
        RemoteSetup.Get(name)
    end
end

function RemoteSetup.NotifyPlayer(player, text, color, kind)
    if not player or not player.Parent then
        return
    end

    RemoteSetup.Get("Notify"):FireClient(player, {
        text = tostring(text),
        color = color,
        kind = kind or "info",
    })
end

function RemoteSetup.NotifyAll(text, color, kind)
    RemoteSetup.Get("Notify"):FireAllClients({
        text = tostring(text),
        color = color,
        kind = kind or "info",
    })
end

return RemoteSetup
