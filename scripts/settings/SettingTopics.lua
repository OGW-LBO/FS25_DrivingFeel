--
-- SettingTopics
--
-- Bundles the single values into a few topics with four levels for the simple view of the menu. A level
-- takes over the values one of the presets has for the topic, so both always fit together.
--
-- OGW
--

SettingTopics = {}

SettingTopics.ORIGINAL = 1
SettingTopics.NUM_LEVELS = 4

-- the presets behind the levels, from the weakest to the strongest effect
local RISING = {
    SettingPresets.STOCK, SettingPresets.GENTLE, SettingPresets.NOTICEABLE, SettingPresets.REALISTIC,
}
-- the tyres hold better in the realistic preset than in the noticeable one
local RISING_TYRES = {
    SettingPresets.STOCK, SettingPresets.GENTLE, SettingPresets.REALISTIC, SettingPresets.NOTICEABLE,
}

SettingTopics.LIST = {
    {
        id = "tyres", label = "fg_topic_tyres", presets = RISING_TYRES,
        perClass = { "LateralGrip", "Traction", "Friction", "Brake" },
        settings = { "frontLateralGrip", "rearLateralGrip", "frontTraction", "rearTraction" },
    },
    {
        id = "body", label = "fg_topic_body", presets = RISING,
        perClass = {
            "Spring", "SpringLoaded", "Damping", "DampingLoaded", "MassHeight", "Inertia", "DrawbarLoad",
            "Coupling", "SwayDamping",
        },
        settings = { "frontSpring", "rearSpring" },
    },
    {
        id = "ground", label = "fg_topic_ground", presets = RISING,
        settings = { "groundAsphalt", "groundDirt", "groundField", "wetRoad", "wetField" },
    },
    {
        id = "controls", label = "fg_topic_controls", presets = RISING,
        settings = { "pedalResponse", "hydraulicRampUp" },
    },
    {
        id = "cab", label = "fg_topic_cab", presets = RISING, switch = "cabActive",
        settings = { "cabTravel", "cabSpring", "cabDamping" },
    },
}

SettingTopics.BY_ID = {}
for index, topic in ipairs(SettingTopics.LIST) do
    topic.index = index
    SettingTopics.BY_ID[topic.id] = topic
    topic.tooltip = topic.label .. "_t"

    for _, suffix in ipairs(topic.perClass or {}) do
        for _, class in ipairs({ "vehicle", "trailer", "implement" }) do
            if SettingDefinitions.BY_ID[class .. suffix] ~= nil then
                table.insert(topic.settings, class .. suffix)
            end
        end
    end
end


function SettingTopics.apply(values, topic, level)
    local presetValues = SettingPresets.LIST[topic.presets[level]]
    for _, id in ipairs(topic.settings) do
        values[id] = presetValues[id]
    end
    if topic.switch ~= nil then
        values[topic.switch] = true
    end
    values.preset = SettingPresets.detect(values)
end

-- Returns nil if the single values do not match any level.
function SettingTopics.getLevel(values, topic)
    if topic.switch ~= nil and not values[topic.switch] then
        return SettingTopics.ORIGINAL
    end

    for level, preset in ipairs(topic.presets) do
        local presetValues = SettingPresets.LIST[preset]
        local isMatching = true
        for _, id in ipairs(topic.settings) do
            if math.abs(values[id] - presetValues[id]) > SettingPresets.TOLERANCE then
                isMatching = false
                break
            end
        end
        if isMatching then
            return level
        end
    end
    return nil
end
