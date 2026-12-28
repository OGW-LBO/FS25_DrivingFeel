--
-- SettingDefinitions
--
-- Single source for every setting: limits, neutral value, menu texts and the names used by settings
-- files up to version 1.4.
--
-- OGW
--

SettingDefinitions = {}

SettingDefinitions.KIND_BOOL = 1
SettingDefinitions.KIND_CHOICE = 2
SettingDefinitions.KIND_FACTOR = 3
SettingDefinitions.KIND_SECONDS = 4
SettingDefinitions.KIND_METRES = 5
SettingDefinitions.KIND_PERCENT = 6
SettingDefinitions.KIND_AMOUNT = 7

SettingDefinitions.LIST = {}
SettingDefinitions.BY_ID = {}
SettingDefinitions.BY_LEGACY_NAME = {}

SettingDefinitions.GROUPS = {
    { id = "general",     title = "fg_sec_allgemein" },
    { id = "vehicle",     title = "fg_sec_zug" },
    { id = "trailer",     title = "fg_sec_trailer" },
    { id = "implement",   title = "fg_sec_implement" },
    { id = "axles",       title = "fg_sec_axles" },
    { id = "ground",      title = "fg_sec_ground" },
    { id = "controls",    title = "fg_sec_controls" },
    { id = "cab",         title = "fg_sec_kabine" },
    { id = "multiplayer", title = "fg_sec_mp", isMultiplayerOnly = true },
    { id = "messages",    title = "fg_sec_meldungen" },
}

local function add(group, id, kind, options)
    local definition = {
        group = group,
        id = id,
        kind = kind,
        min = options.min,
        max = options.max,
        step = options.step,
        neutral = options.neutral,
        texts = options.texts,
        label = options.label,
        tooltip = options.tooltip or (options.label .. "_t"),
        legacyName = options.legacyName,
        isServerOnly = options.isServerOnly == true,
    }

    table.insert(SettingDefinitions.LIST, definition)
    definition.index = #SettingDefinitions.LIST
    SettingDefinitions.BY_ID[id] = definition

    -- Trailers and implements shared one set of values up to 1.4, the first entry wins.
    if options.legacyName ~= nil and SettingDefinitions.BY_LEGACY_NAME[options.legacyName] == nil then
        SettingDefinitions.BY_LEGACY_NAME[options.legacyName] = definition
    end
end

local function addFactor(group, id, label, legacyName, min, max, tooltip)
    add(group, id, SettingDefinitions.KIND_FACTOR, {
        min = min or 0.25, max = max or 2.50, step = 0.05, neutral = 1,
        label = label, tooltip = tooltip, legacyName = legacyName,
    })
end

local function addVehicleClass(class, legacyPrefix, tooltipSuffix)
    addFactor(class, class .. "LateralGrip", "fg_ui_seite", legacyPrefix .. "Seite", nil, nil,
        "fg_ui_seite" .. tooltipSuffix)
    addFactor(class, class .. "Traction", "fg_ui_antrieb", legacyPrefix .. "Antrieb", nil, nil,
        "fg_ui_antrieb" .. tooltipSuffix)
    addFactor(class, class .. "Friction", "fg_ui_reibung", legacyPrefix .. "Reibung", nil, nil,
        "fg_ui_reibung" .. tooltipSuffix)
    addFactor(class, class .. "Brake", "fg_ui_bremse", legacyPrefix .. "Bremse", nil, nil,
        "fg_ui_bremse" .. tooltipSuffix)

    addFactor(class, class .. "Spring", "fg_ui_feder", "feder")
    addFactor(class, class .. "SpringLoaded", "fg_ui_federVoll", "federVoll")
    addFactor(class, class .. "Damping", "fg_ui_daempfung", "daempfung")
    addFactor(class, class .. "DampingLoaded", "fg_ui_daempfungVoll", "daempfungVoll")

    add(class, class .. "MassHeight", SettingDefinitions.KIND_METRES, {
        min = -0.50, max = 0.50, step = 0.05, neutral = 0, label = "fg_ui_massHeight" })
    addFactor(class, class .. "Inertia", "fg_ui_inertia", nil, 0.50, 3.00)

    if class ~= "vehicle" then
        add(class, class .. "DrawbarLoad", SettingDefinitions.KIND_PERCENT, {
            min = 0, max = 0.30, step = 0.01, neutral = 0, label = "fg_ui_drawbarLoad" })
        addFactor(class, class .. "Coupling", "fg_ui_coupling")
        add(class, class .. "SwayDamping", SettingDefinitions.KIND_AMOUNT, {
            min = 0, max = 2, step = 0.10, neutral = 0, label = "fg_ui_swayDamping" })
    end
end


add("general", "active", SettingDefinitions.KIND_BOOL, {
    neutral = true, label = "fg_ui_aktiv", legacyName = "aktiv" })
add("general", "preset", SettingDefinitions.KIND_CHOICE, {
    min = 0, max = 4, step = 1, neutral = 1, label = "fg_ui_voreinstellung", legacyName = "voreinstellung",
    texts = { "fg_opt_eigene", "fg_opt_serie", "fg_opt_sanft", "fg_opt_deutlich", "fg_opt_realistisch" } })

addVehicleClass("vehicle", "zug", "_t")
addVehicleClass("trailer", "anh", "A_t")
addVehicleClass("implement", "anh", "A_t")

addFactor("axles", "frontLateralGrip", "fg_ui_frontLateral", nil, 0.50, 1.50)
addFactor("axles", "rearLateralGrip", "fg_ui_rearLateral", nil, 0.50, 1.50)
addFactor("axles", "frontTraction", "fg_ui_frontTraction", nil, 0.50, 1.50)
addFactor("axles", "rearTraction", "fg_ui_rearTraction", nil, 0.50, 1.50)
addFactor("axles", "frontSpring", "fg_ui_achseVorn", "achseVorn", 0.50, 1.50)
addFactor("axles", "rearSpring", "fg_ui_achseHinten", "achseHinten", 0.50, 1.50)

addFactor("ground", "groundAsphalt", "fg_ui_groundAsphalt", nil, 0.40, 1.50)
addFactor("ground", "groundDirt", "fg_ui_groundDirt", nil, 0.40, 1.50)
addFactor("ground", "groundField", "fg_ui_groundField", nil, 0.40, 1.50)
addFactor("ground", "wetRoad", "fg_ui_wetRoad", nil, 0.40, 1.50)
addFactor("ground", "wetField", "fg_ui_wetField", nil, 0.40, 1.50)

addFactor("controls", "pedalResponse", "fg_ui_pedal", "pedal", 0.40, 1.50)
add("controls", "hydraulicRampUp", SettingDefinitions.KIND_SECONDS, {
    min = 0, max = 1, step = 0.05, neutral = 0, label = "fg_ui_armAnlauf", legacyName = "armAnlauf" })

add("cab", "cabActive", SettingDefinitions.KIND_BOOL, {
    neutral = true, label = "fg_ui_kabineAktiv", legacyName = "kabineAktiv" })
addFactor("cab", "cabTravel", "fg_ui_kabineWeg", "kabineWeg", 0.50, 1.50)
addFactor("cab", "cabSpring", "fg_ui_kabineFeder", "kabineFeder", 0.50, 1.50)
addFactor("cab", "cabDamping", "fg_ui_kabineDaempfung", "kabineDaempfung", 0.50, 1.50)

add("multiplayer", "allowPersonal", SettingDefinitions.KIND_BOOL, {
    neutral = true, label = "fg_ui_allowPersonal", isServerOnly = true })
add("multiplayer", "wheelSync", SettingDefinitions.KIND_BOOL, {
    neutral = true, label = "fg_ui_wheelSync", isServerOnly = true })
add("multiplayer", "engineSound", SettingDefinitions.KIND_BOOL, {
    neutral = true, label = "fg_ui_engineSound", isServerOnly = true })
add("multiplayer", "nearbySound", SettingDefinitions.KIND_BOOL, {
    neutral = true, label = "fg_ui_nearbySound", isServerOnly = true })

add("messages", "debug", SettingDefinitions.KIND_BOOL, {
    neutral = false, label = "fg_ui_debug", legacyName = "debug", isServerOnly = true })


function SettingDefinitions.find(name)
    return SettingDefinitions.BY_ID[name] or SettingDefinitions.BY_LEGACY_NAME[name]
end

-- Returns nil for anything that cannot be used. NaN passes math.min and math.max depending on the
-- argument order, so it has to be caught before clamping.
function SettingDefinitions.sanitize(definition, value)
    if definition.kind == SettingDefinitions.KIND_BOOL then
        if type(value) == "boolean" then
            return value
        elseif value == 1 or value == "1" or value == "true" then
            return true
        elseif value == 0 or value == "0" or value == "false" then
            return false
        end
        return nil
    end

    local number = tonumber(value)
    if number == nil or number ~= number then
        return nil
    end

    number = math.min(math.max(number, definition.min), definition.max)
    local numSteps = math.floor((number - definition.min) / definition.step + 0.5)
    number = definition.min + numSteps * definition.step

    -- keeps 0.8500000000000001 out of the files and comparisons
    return math.floor(number * 1000 + 0.5) / 1000
end
