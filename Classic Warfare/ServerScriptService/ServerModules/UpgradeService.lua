-- UpgradeService.lua (ModuleScript)
-- Покупка улучшений в технологических зданиях (Штаб, Храм, Оружейная, Ритуальный зал).
-- Улучшения применяются динамически: к уже созданным юнитам тоже.
-- Факт покупки реплицируется атрибутом игрока Upgrade_<Id> (нужен интерфейсу).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UpgradeTypes = require(ReplicatedStorage:WaitForChild("UpgradeTypes"))
local EconomyService = require(script.Parent:WaitForChild("EconomyService"))
local Progression = require(ReplicatedStorage:WaitForChild("Progression"))
local RemoteSetup = require(script.Parent:WaitForChild("RemoteSetup"))

local UpgradeService = {}

UpgradeService.Purchased = Instance.new("BindableEvent")

local purchased = {} -- [userId] = { [upgradeId] = true }
local started = false

local function getSet(player)
    local set = purchased[player.UserId]
    if not set then
        set = {}
        purchased[player.UserId] = set
    end
    return set
end

function UpgradeService.GetAttributeName(upgradeId)
    return "Upgrade_" .. tostring(upgradeId)
end

function UpgradeService.Has(player, upgradeId)
    if not player or not upgradeId then
        return false
    end
    local set = purchased[player.UserId]
    return set ~= nil and set[upgradeId] == true
end

function UpgradeService.GetModifiers(player, unitName)
    local mods = {
        DamageMultiplier = 1,
        DamageBonus = 0,
        AttackSpeedMultiplier = 1,
        Bleed = nil,
    }

    local set = player and purchased[player.UserId]
    if not set then
        return mods
    end

    for upgradeId in pairs(set) do
        local definition = UpgradeTypes.Get(upgradeId)
        if definition and definition.TargetUnit == unitName then
            mods.DamageMultiplier *= definition.DamageMultiplier or 1
            mods.DamageBonus += definition.DamageBonus or 0
            mods.AttackSpeedMultiplier *= definition.AttackSpeedMultiplier or 1
            if definition.Bleed then
                mods.Bleed = definition.Bleed
            end
        end
    end

    return mods
end

function UpgradeService.GetPurchasedSet(player)
    if not player then
        return {}
    end
    return purchased[player.UserId] or {}
end

local function notify(player, text, color, kind)
    RemoteSetup.NotifyPlayer(player, text, color, kind)
end

local function buyUpgrade(player, upgradeId)
    if type(upgradeId) ~= "string" then
        return
    end
    if player:GetAttribute("Spectator") == true then
        return
    end

    local definition = UpgradeTypes.Get(upgradeId)
    if not definition then
        return
    end

    local faction = player:GetAttribute("Faction")
    if faction and definition.Faction ~= faction then
        return
    end

    local set = getSet(player)
    if set[upgradeId] then
        notify(player, "Это улучшение уже куплено.", Color3.fromRGB(190, 200, 215), "upgrade")
        return
    end

    if not Progression.HasBuilding(player, definition.Building) then
        local buildingData = require(ReplicatedStorage:WaitForChild("BuildingTypes")).Get(definition.Building)
        notify(
            player,
            string.format("Нужна постройка «%s» для этого улучшения.", buildingData and buildingData.Name or definition.Building),
            Color3.fromRGB(255, 150, 110),
            "warning"
        )
        return
    end

    if not EconomyService.TrySpend(player, definition.Cost) then
        notify(player, "Недостаточно Tix для улучшения.", Color3.fromRGB(255, 130, 100), "warning")
        return
    end

    set[upgradeId] = true
    player:SetAttribute(UpgradeService.GetAttributeName(upgradeId), true)

    UpgradeService.Purchased:Fire(player, upgradeId, definition)

    notify(
        player,
        string.format("Улучшение куплено: %s — %s", definition.Name, definition.Description),
        Color3.fromRGB(150, 240, 170),
        "upgrade"
    )
end

function UpgradeService.Start()
    if started then
        return
    end
    started = true

    RemoteSetup.Get("PurchaseUpgrade").OnServerEvent:Connect(buyUpgrade)

    Players.PlayerRemoving:Connect(function(player)
        purchased[player.UserId] = nil
    end)
end

return UpgradeService
