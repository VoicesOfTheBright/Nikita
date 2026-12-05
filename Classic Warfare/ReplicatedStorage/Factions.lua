-- Factions.lua
local Factions = {}

Factions.Noobs = {
    Name = "Noobs",
    DisplayName = "NOOBS",
    Tagline = "Сила в простоте",
    Colors = {
        Primary   = Color3.fromRGB(255, 224,  96),  -- жёлтый
        Secondary = Color3.fromRGB(  0, 130, 220),  -- синий
        Accent    = Color3.fromRGB( 60, 180,  80),  -- зелёный
    },
    -- Тема боковой панели: синий по краям, зелёный внутри.
    InterfaceTheme = "Noobs",
    -- Палитра классического Noob (R6)
    CharacterPalette = {
        head    = Color3.fromRGB(255, 224,  96),
        torso   = Color3.fromRGB(  0, 130, 220),
        arm     = Color3.fromRGB(255, 224,  96),
        leg     = Color3.fromRGB( 60, 180,  80),
        accent  = nil,  -- без полоски
    },
    Units = {
        "NoobRecruit", "NoobSlinger", "NoobKnight", "NoobBrute",
        "NoobKart", "NoobSteamTank", "NoobGlider", "NoobBlimp",
    },
    Buildings = {
        "NoobHut", "NoobBarracks", "NoobRange", "NoobStable",
        "NoobWorkshop", "NoobAerodrome",
        "NoobTower", "NoobWall", "NoobFlak",
    },
}

Factions.Guests = {
    Name = "Guests",
    DisplayName = "GUESTS",
    Tagline = "Холод и дисциплина",
    Colors = {
        Primary   = Color3.fromRGB(240, 240, 240),  -- белый
        Secondary = Color3.fromRGB( 20,  20,  20),  -- чёрный
        Accent    = Color3.fromRGB(220,  30,  40),  -- красный
    },
    -- Тема боковой панели: красный по краям, чёрный внутри.
    InterfaceTheme = "Guests",
    -- Палитра классического Guest (белое тело, тёмные ноги, красный акцент)
    CharacterPalette = {
        head    = Color3.fromRGB(240, 240, 240),
        torso   = Color3.fromRGB( 25,  25,  30),
        arm     = Color3.fromRGB(240, 240, 240),
        leg     = Color3.fromRGB( 20,  20,  20),
        accent  = Color3.fromRGB(220,  30,  40),  -- красная полоса на груди
    },
    Units = {
        "GuestRecruit", "GuestHunter", "GuestWarden", "GuestOverseer",
        "GuestWagon", "GuestIronclad", "GuestKite", "GuestZeppelin",
    },
    Buildings = {
        "GuestCamp", "GuestBarracks", "GuestForge", "GuestStable",
        "GuestFoundry", "GuestAerie",
        "GuestWatchtower", "GuestWall", "GuestFlak",
    },
}

-- Итератор по фракциям
function Factions.Get(factionName)
    return Factions[factionName]
end

return Factions
