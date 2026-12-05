-- GameServer.lua (Script)
-- Точка входа серверной части. Запускает сервисы и связывает RemoteEvent-ы.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local modules = script.Parent:WaitForChild("ServerModules")
local RemoteSetup = require(modules:WaitForChild("RemoteSetup"))
local TeamService = require(modules:WaitForChild("TeamService"))
local EconomyService = require(modules:WaitForChild("EconomyService"))
local NodeService = require(modules:WaitForChild("NodeService"))
local HarvesterService = require(modules:WaitForChild("HarvesterService"))
local RallyService = require(modules:WaitForChild("RallyService"))
local UpgradeService = require(modules:WaitForChild("UpgradeService"))

local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig"))

-- 1. Создаём RemoteEvent-ы (заменяя пустые заглушки, если они есть).
RemoteSetup.EnsureAll()

-- 2. Поднимаем сервисы.
TeamService.Start()
EconomyService.Start()
NodeService.Init()
HarvesterService.Start()
RallyService.Start()
UpgradeService.Start()

-- 3. Смена режима (из лобби или во время матча).
RemoteSetup.Get("SelectGameMode").OnServerEvent:Connect(function(player, mode)
    if type(mode) ~= "string" then
        return
    end
    if not GameConfig.GameModes[mode] then
        return
    end
    if player:GetAttribute("Spectator") == true then
        return
    end
    TeamService.SetMode(mode)
end)

-- 4. Раз в секунду пересчитываем суммарный доход для HUD.
task.spawn(function()
    while true do
        task.wait(1)
        for _, player in ipairs(Players:GetPlayers()) do
            local income = NodeService.GetMineIncome(player) + HarvesterService.GetGatherIncome(player)
            EconomyService.SetIncome(player, income)
        end
    end
end)

-- 5. Небольшая страховка: если игрок зашёл до старта скрипта.
for _, player in ipairs(Players:GetPlayers()) do
    TeamService.Assign(player)
    EconomyService.Ensure(player)
end
