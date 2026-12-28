--
-- SettingPresets
--
-- The presets and the recognition of settings files written by version 1.4 and older.
--
-- OGW
--

SettingPresets = {}

SettingPresets.CUSTOM = 0
SettingPresets.STOCK = 1
SettingPresets.GENTLE = 2
SettingPresets.NOTICEABLE = 3
SettingPresets.REALISTIC = 4

SettingPresets.DEFAULT = SettingPresets.STOCK
SettingPresets.NAMES = { [0] = "custom", "stock", "gentle", "noticeable", "realistic" }
SettingPresets.TOLERANCE = 0.001

-- Switches that decide whether and for whom the values apply are not part of a preset.
local EXCLUDED = {
    active = true, preset = true, cabActive = true, allowPersonal = true, wheelSync = true, engineSound = true,
    nearbySound = true, debug = true,
}

-- The tables only list what differs from stock.
local GENTLE = {
    vehicleLateralGrip = 0.75, vehicleTraction = 0.85,
    vehicleSpring = 0.70, vehicleSpringLoaded = 0.95, vehicleDampingLoaded = 1.15,
    trailerSpring = 0.70, trailerSpringLoaded = 0.95, trailerDampingLoaded = 1.15,
    implementSpring = 0.70, implementSpringLoaded = 0.95, implementDampingLoaded = 1.15,
    groundDirt = 0.95, groundField = 0.95, wetRoad = 0.90, wetField = 0.90,
    pedalResponse = 0.85, hydraulicRampUp = 0.20,
    cabSpring = 1.10, cabDamping = 1.20, cabTravel = 0.85,
}

local NOTICEABLE = {
    vehicleLateralGrip = 0.60, vehicleTraction = 0.75, vehicleFriction = 0.95,
    vehicleSpring = 0.55, vehicleSpringLoaded = 0.85, vehicleDamping = 0.90, vehicleDampingLoaded = 1.10,
    vehicleMassHeight = 0.05, vehicleInertia = 1.15,
    trailerLateralGrip = 0.90, trailerFriction = 0.95,
    trailerSpring = 0.55, trailerSpringLoaded = 0.85, trailerDamping = 0.90, trailerDampingLoaded = 1.10,
    trailerMassHeight = 0.05, trailerInertia = 1.15, trailerDrawbarLoad = 0.03, trailerSwayDamping = 0.10,
    implementLateralGrip = 0.90, implementFriction = 0.95,
    implementSpring = 0.55, implementSpringLoaded = 0.85, implementDamping = 0.90, implementDampingLoaded = 1.10,
    implementInertia = 1.10,
    frontLateralGrip = 0.95, frontSpring = 0.95, rearSpring = 1.05,
    groundDirt = 0.90, groundField = 0.90, wetRoad = 0.85, wetField = 0.80,
    pedalResponse = 0.70, hydraulicRampUp = 0.35,
    cabSpring = 1.20, cabDamping = 1.35, cabTravel = 0.70,
}

-- The suspension is calculated: base game vehicles ride at 3.15 Hz on average, a suspended tractor front
-- axle at 2.0 to 2.5 Hz. The frequency follows the square root of the spring rate, so 0.60 gives 2.44 Hz.
-- Twice the rate at twice the load keeps it there, the damping follows the square root. Spring and front
-- axle multiply: 0.60 * 0.85 = 0.51 stays above 0.50, where the firmest vehicles run out of travel.
local REALISTIC = {
    vehicleLateralGrip = 0.75, vehicleTraction = 0.85,
    vehicleSpring = 0.60, vehicleSpringLoaded = 1.20, vehicleDamping = 0.75, vehicleDampingLoaded = 1.55,
    vehicleMassHeight = 0.10, vehicleInertia = 1.30,
    trailerSpring = 0.60, trailerSpringLoaded = 1.20, trailerDamping = 0.75, trailerDampingLoaded = 1.55,
    trailerMassHeight = 0.10, trailerInertia = 1.30, trailerDrawbarLoad = 0.05, trailerCoupling = 0.90,
    trailerSwayDamping = 0.10,
    implementSpring = 0.60, implementSpringLoaded = 1.20, implementDamping = 0.75, implementDampingLoaded = 1.55,
    implementInertia = 1.15,
    frontLateralGrip = 0.90, frontTraction = 0.95, frontSpring = 0.85, rearSpring = 1.10,
    groundDirt = 0.90, groundField = 0.90, wetRoad = 0.80, wetField = 0.75,
    pedalResponse = 0.75, hydraulicRampUp = 0.45,
    cabSpring = 1.50, cabDamping = 1.50, cabTravel = 0.80,
}

-- What the presets looked like up to 1.4, by the names of that time.
SettingPresets.LEGACY = {
    {
        zugSeite = 1, zugAntrieb = 1, zugReibung = 1, zugBremse = 1,
        anhSeite = 1, anhAntrieb = 1, anhReibung = 1, anhBremse = 1,
        feder = 1, federVoll = 1, daempfung = 1, daempfungVoll = 1, achseVorn = 1, achseHinten = 1,
        armAnlauf = 0, kabineFeder = 1, kabineDaempfung = 1, kabineWeg = 1, pedal = 1,
    },
    {
        zugSeite = 0.75, zugAntrieb = 0.85, zugReibung = 1, zugBremse = 1,
        anhSeite = 1, anhAntrieb = 1, anhReibung = 1, anhBremse = 1,
        feder = 0.70, federVoll = 0.95, daempfung = 1, daempfungVoll = 1.15, achseVorn = 1, achseHinten = 1,
        armAnlauf = 0.20, kabineFeder = 1.10, kabineDaempfung = 1.20, kabineWeg = 0.85, pedal = 0.85,
    },
    {
        zugSeite = 0.60, zugAntrieb = 0.75, zugReibung = 0.95, zugBremse = 1,
        anhSeite = 0.90, anhAntrieb = 1, anhReibung = 0.95, anhBremse = 1,
        feder = 0.55, federVoll = 0.85, daempfung = 0.90, daempfungVoll = 1.10, achseVorn = 0.85, achseHinten = 1.05,
        armAnlauf = 0.35, kabineFeder = 1.20, kabineDaempfung = 1.35, kabineWeg = 0.70, pedal = 0.70,
    },
    {
        zugSeite = 0.75, zugAntrieb = 0.85, zugReibung = 1, zugBremse = 1,
        anhSeite = 1, anhAntrieb = 1, anhReibung = 1, anhBremse = 1,
        feder = 0.60, federVoll = 1.20, daempfung = 0.75, daempfungVoll = 1.55, achseVorn = 0.80, achseHinten = 1.10,
        armAnlauf = 0.45, kabineFeder = 1.50, kabineDaempfung = 1.50, kabineWeg = 0.80, pedal = 0.75,
    },
}

local function build(differences)
    local values = {}
    for _, definition in ipairs(SettingDefinitions.LIST) do
        if not EXCLUDED[definition.id] then
            values[definition.id] = definition.neutral
        end
    end
    for id, value in pairs(differences) do
        values[id] = value
    end
    return values
end

SettingPresets.LIST = { build({}), build(GENTLE), build(NOTICEABLE), build(REALISTIC) }


function SettingPresets.apply(values, index)
    local preset = SettingPresets.LIST[index]
    if preset == nil then
        return false
    end

    for id, value in pairs(preset) do
        values[id] = value
    end
    values.preset = index
    return true
end

-- Names without a value count as matching: the sets grew from version to version.
local function detect(values, presets)
    for index, preset in ipairs(presets) do
        local isMatching = true
        for id, value in pairs(preset) do
            if values[id] ~= nil and math.abs(values[id] - value) > SettingPresets.TOLERANCE then
                isMatching = false
                break
            end
        end
        if isMatching then
            return index
        end
    end
    return SettingPresets.CUSTOM
end

function SettingPresets.detect(values)
    return detect(values, SettingPresets.LIST)
end

function SettingPresets.detectLegacy(legacyValues)
    if next(legacyValues) == nil then
        return SettingPresets.CUSTOM
    end
    return detect(legacyValues, SettingPresets.LEGACY)
end

function SettingPresets.createDefaults()
    local values = {}
    for _, definition in ipairs(SettingDefinitions.LIST) do
        values[definition.id] = definition.neutral
    end
    SettingPresets.apply(values, SettingPresets.DEFAULT)
    return values
end

SettingPresets.STOCK_VALUES = SettingPresets.createDefaults()
SettingPresets.apply(SettingPresets.STOCK_VALUES, SettingPresets.STOCK)
