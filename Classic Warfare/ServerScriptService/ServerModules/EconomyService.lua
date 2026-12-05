-- EconomyService.lua (ModuleScript)
-- Единый кошелёк игрока: Tix (новая экономика) + Gold/Lumber (старые цены).
-- Значения реплицируются через атрибуты игрока, поэтому HUD работает без спама.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig"))
local ResourceConfig = require(ReplicatedStorage:WaitForChild("ResourceConfig"))

local EconomyService = {}

local balances = {}       -- [userId] = {Tix, Gold, Lumber, IncomePerSecond}
local flushAccumulator = 0

local function makeBalance()
    return {
        Tix = ResourceConfig.StartingTix,
        Gold = GameConfig.StartingGold,
        Lumber = GameConfig.StartingLumber,
        IncomePerSecond = 0,
    }
end

local function publish(player, balance)
    player:SetAttribute("Tix", math.floor(balance.Tix + 0.5))
    player:SetAttribute("Gold", math.floor(balance.Gold + 0.5))
    player:SetAttribute("Lumber", math.floor(balance.Lumber + 0.5))
    player:SetAttribute("IncomePerSecond", math.floor(balance.IncomePerSecond + 0.5))
end

function EconomyService.Ensure(player)
    if not player or not player.Parent then
        return nil
    end

    local balance = balances[player.UserId]
    if not balance then
        balance = makeBalance()
        balances[player.UserId] = balance
        publish(player, balance)
    end

    return balance
end

function EconomyService.Get(player)
    return EconomyService.Ensure(player)
end

function EconomyService.GetPlayer(userId)
    return Players:GetPlayerByUserId(userId)
end

function EconomyService.GetTix(player)
    local balance = EconomyService.Ensure(player)
    return balance and balance.Tix or 0
end

function EconomyService.AddTix(player, amount, source)
    amount = tonumber(amount) or 0
    if amount <= 0 then
        return 0
    end

    local balance = EconomyService.Ensure(player)
    if not balance then
        return 0
    end

    balance.Tix += amount
    balance.LastSource = source
    publish(player, balance)
    return amount
end

function EconomyService.TrySpendTix(player, amount)
    amount = tonumber(amount) or 0
    if amount <= 0 then
        return true
    end

    local balance = EconomyService.Ensure(player)
    if not balance or balance.Tix < amount then
        return false
    end

    balance.Tix -= amount
    publish(player, balance)
    return true
end

-- Совместимость со старыми ценами {Gold = ..., Lumber = ...}.
function EconomyService.CanAfford(player, cost)
    local balance = EconomyService.Ensure(player)
    if not balance then
        return false
    end

    for resource, amount in pairs(cost or {}) do
        if (balance[resource] or 0) < amount then
            return false
        end
    end

    return true
end

function EconomyService.TrySpend(player, cost)
    if not EconomyService.CanAfford(player, cost) then
        return false
    end

    local balance = EconomyService.Ensure(player)
    for resource, amount in pairs(cost or {}) do
        balance[resource] = (balance[resource] or 0) - amount
    end

    publish(player, balance)
    return true
end

function EconomyService.SetIncome(player, incomePerSecond)
    local balance = EconomyService.Ensure(player)
    if not balance then
        return
    end

    balance.IncomePerSecond = math.max(0, tonumber(incomePerSecond) or 0)
    publish(player, balance)
end

function EconomyService.GetIncome(player)
    local balance = EconomyService.Ensure(player)
    return balance and balance.IncomePerSecond or 0
end

function EconomyService.RemovePlayer(player)
    balances[player.UserId] = nil
end

function EconomyService.Start()
    -- Игроки, которые уже были на сервере до запуска сервиса.
    for _, player in ipairs(Players:GetPlayers()) do
        EconomyService.Ensure(player)
    end

    Players.PlayerAdded:Connect(function(player)
        EconomyService.Ensure(player)
    end)

    Players.PlayerRemoving:Connect(function(player)
        EconomyService.RemovePlayer(player)
    end)

    -- Раз в 0.5 секунды обновляем атрибуты, чтобы доход выглядел живым,
    -- но не создавал лавину репликаций.
    RunService.Heartbeat:Connect(function(dt)
        flushAccumulator += dt
        if flushAccumulator < 0.5 then
            return
        end
        flushAccumulator = 0

        for _, player in ipairs(Players:GetPlayers()) do
            local balance = balances[player.UserId]
            if balance then
                publish(player, balance)
            end
        end
    end)
end

return EconomyService
