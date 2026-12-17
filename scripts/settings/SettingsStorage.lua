--
-- SettingsStorage
--
-- Reads and writes modSettings/FS25_DrivingFeel. Files of version 1.4 and older are only read, they stay
-- on the disk untouched in case someone goes back.
--
-- OGW
--

SettingsStorage = {}

SettingsStorage.VERSION = 2

SettingsStorage.SERVER_FILE = "serverSettings.xml"
SettingsStorage.PERSONAL_FILE = "personalSettings.xml"
SettingsStorage.LEGACY_SERVER_FILE = "settings.xml"
SettingsStorage.LEGACY_PERSONAL_FILE = "eigene.xml"

local function openFile(fileName)
    if DrivingFeel.SETTINGS_DIRECTORY == nil then
        return nil
    end
    return XMLFile.loadIfExists("drivingFeelSettings", DrivingFeel.SETTINGS_DIRECTORY .. fileName)
end

local function readFile(fileName, values)
    local xmlFile = openFile(fileName)
    if xmlFile == nil then
        return false
    end

    for _, definition in ipairs(SettingDefinitions.LIST) do
        local path = "drivingFeel.settings." .. definition.id
        local value
        if definition.kind == SettingDefinitions.KIND_BOOL then
            value = xmlFile:getBool(path)
        else
            value = xmlFile:getFloat(path)
        end

        value = SettingDefinitions.sanitize(definition, value)
        if value ~= nil then
            values[definition.id] = value
        end
    end
    xmlFile:delete()

    values.preset = SettingPresets.detect(values)
    return true
end

local function takeOverNumbers(xmlFile, rootKey, values)
    local legacyValues = {}
    for legacyName in pairs(SettingPresets.LEGACY[1]) do
        local value = xmlFile:getFloat(rootKey .. "." .. legacyName)
        if value ~= nil and value == value then
            legacyValues[legacyName] = value
        end
    end

    -- An old preset becomes the current one of the same name. Own values are kept as they are, and
    -- everything the old file did not know stays neutral.
    local preset = SettingPresets.detectLegacy(legacyValues)
    if SettingPresets.apply(values, preset) then
        return
    end

    SettingPresets.apply(values, SettingPresets.STOCK)
    for _, definition in ipairs(SettingDefinitions.LIST) do
        local legacyValue = definition.legacyName ~= nil and legacyValues[definition.legacyName] or nil
        if legacyValue ~= nil then
            values[definition.id] = SettingDefinitions.sanitize(definition, legacyValue)
        end
    end
    values.preset = SettingPresets.detect(values)
end

local function readLegacyFile(fileName, rootKey, activeKey, values)
    local xmlFile = openFile(fileName)
    if xmlFile == nil then
        return
    end

    takeOverNumbers(xmlFile, rootKey, values)

    local paths = { active = activeKey, cabActive = rootKey .. ".kabineAktiv", debug = rootKey .. ".debug" }
    for id, path in pairs(paths) do
        local value = xmlFile:getBool(path)
        if value ~= nil then
            values[id] = value
        end
    end
    xmlFile:delete()

    Logging.info("%sTook over the settings of an older version from %s", DrivingFeel.LOG_PREFIX, fileName)
end

local function writeFile(fileName, values, isPersonal)
    if DrivingFeel.SETTINGS_DIRECTORY == nil then
        return
    end

    createFolder(DrivingFeel.SETTINGS_DIRECTORY)
    local path = DrivingFeel.SETTINGS_DIRECTORY .. fileName
    local xmlFile = XMLFile.create("drivingFeelSettings", path, "drivingFeel")
    if xmlFile == nil then
        Logging.warning("%sCould not write %s", DrivingFeel.LOG_PREFIX, path)
        return
    end

    xmlFile:setInt("drivingFeel#version", SettingsStorage.VERSION)
    for _, definition in ipairs(SettingDefinitions.LIST) do
        if not (isPersonal and definition.isServerOnly) then
            local key = "drivingFeel.settings." .. definition.id
            if definition.kind == SettingDefinitions.KIND_BOOL then
                xmlFile:setBool(key, values[definition.id])
            else
                xmlFile:setFloat(key, values[definition.id])
            end
        end
    end
    xmlFile:save()
    xmlFile:delete()
end


function SettingsStorage.loadServer()
    if not readFile(SettingsStorage.SERVER_FILE, DrivingFeelSettings.server) then
        readLegacyFile(SettingsStorage.LEGACY_SERVER_FILE, "settings.regler", "settings.regler.aktiv",
            DrivingFeelSettings.server)
        SettingsStorage.saveServer()
    end
end

function SettingsStorage.loadPersonal()
    if not readFile(SettingsStorage.PERSONAL_FILE, DrivingFeelSettings.personal) then
        readLegacyFile(SettingsStorage.LEGACY_PERSONAL_FILE, "eigene", "eigene#aktiv", DrivingFeelSettings.personal)
        SettingsStorage.savePersonal()
    end
end

function SettingsStorage.saveServer()
    writeFile(SettingsStorage.SERVER_FILE, DrivingFeelSettings.server, false)
end

function SettingsStorage.savePersonal()
    writeFile(SettingsStorage.PERSONAL_FILE, DrivingFeelSettings.personal, true)
end
