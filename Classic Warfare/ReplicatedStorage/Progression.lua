-- Progression.lua (ModuleScript, ReplicatedStorage)
-- Проверки открытия тиров. Используется и сервером, и клиентом:
--   * T1 доступен сразу;
--   * T2/T3/T4 требуют определённую постройку (RequiredBuilding);
--   * супер-юнит уникален — одновременно только один.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UnitTypes = require(ReplicatedStorage:WaitForChild("UnitTypes"))
local BuildingTypes = require(ReplicatedStorage:WaitForChild("BuildingTypes"))

local Progression = {}

local function normalizeUnit(dataOrName)
    if type(dataOrName) == "string" then
        return UnitTypes.Get(dataOrName), dataOrName
    end
    return dataOrName, nil
end

function Progression.HasBuilding(player, buildingName)
    if not player or not buildingName then
        return false
    end

    for _, building in ipairs(CollectionService:GetTagged("Building")) do
        if building.Parent
            and building:GetAttribute("OwnerUserId") == player.UserId
            and building:GetAttribute("BuildingName") == buildingName then
            return true
        end
    end

    return false
end

function Progression.GetOwnedBuildingSet(player)
    local set = {}
    if not player then
        return set
    end

    for _, building in ipairs(CollectionService:GetTagged("Building")) do
        if building.Parent and building:GetAttribute("OwnerUserId") == player.UserId then
            local name = building:GetAttribute("BuildingName")
            if name then
                set[name] = (set[name] or 0) + 1
            end
        end
    end

    return set
end

function Progression.IsUnitUnlocked(player, dataOrName)
    local data = normalizeUnit(dataOrName)
    if not data then
        return false, "Неизвестный юнит."
    end

    local tier = data.Tier or 1
    local required = data.RequiredBuilding
    if tier <= 1 or not required then
        return true, nil
    end

    if Progression.HasBuilding(player, required) then
        return true, nil
    end

    return false, Progression.GetRequirementLabel(required)
end

function Progression.IsBuildingUnlocked(player, dataOrName)
    local data = dataOrName
    if type(dataOrName) == "string" then
        data = BuildingTypes.Get(dataOrName)
    end
    if not data then
        return false, "Неизвестная постройка."
    end

    local required = data.RequiresBuilding
    if not required then
        return true, nil
    end

    if Progression.HasBuilding(player, required) then
        return true, nil
    end

    return false, Progression.GetRequirementLabel(required)
end

function Progression.GetRequirementLabel(buildingName)
    local data = BuildingTypes.Get(buildingName)
    if data then
        return data.Name
    end
    return tostring(buildingName)
end

function Progression.CountUnits(player, unitName)
    if not player then
        return 0
    end

    local count = 0
    for _, unit in ipairs(CollectionService:GetTagged("Unit")) do
        if unit.Parent and unit:GetAttribute("OwnerUserId") == player.UserId then
            local typeId = unit:GetAttribute("UnitTypeId")
            local displayName = unit:GetAttribute("UnitName")
            if typeId == unitName or (typeId == nil and displayName == unitName) then
                count += 1
            end
        end
    end
    return count
end

function Progression.IsUniqueLimitReached(player, dataOrName)
    local data = normalizeUnit(dataOrName)
    if not data or not data.Unique then
        return false
    end
    if type(dataOrName) ~= "string" then
        return false
    end
    return Progression.CountUnits(player, dataOrName) >= 1
end

return Progression
