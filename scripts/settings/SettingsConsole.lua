--
-- SettingsConsole
--
-- Console commands fgStatus, fgSet, fgReload and fgPressure. The setting names of version 1.4 are still accepted.
--
-- OGW
--

SettingsConsole = {}

function SettingsConsole.register()
    addConsoleCommand("fgStatus", "Writes the Driving Feel values to the log", "onStatus", SettingsConsole)
    addConsoleCommand("fgSet", "Changes a server value: fgSet <name> <value>", "onSet", SettingsConsole)
    addConsoleCommand("fgReload", "Reads the server values from the file again", "onReload", SettingsConsole)
    addConsoleCommand("fgPressure", "Does the same as the key for the tyre pressure", "onPressure", SettingsConsole)
end

function SettingsConsole.unregister()
    removeConsoleCommand("fgStatus")
    removeConsoleCommand("fgSet")
    removeConsoleCommand("fgReload")
    removeConsoleCommand("fgPressure")
end

local function logValues(title, values, isPersonal)
    Logging.info("%s%s: %s, preset %s", DrivingFeel.LOG_PREFIX, title,
        values.active and "on" or "off", SettingPresets.NAMES[values.preset])

    for _, group in ipairs(SettingDefinitions.GROUPS) do
        local parts = {}
        for _, definition in ipairs(SettingDefinitions.LIST) do
            if definition.group == group.id and not (isPersonal and definition.isServerOnly) then
                table.insert(parts, string.format("%s=%s", definition.id, tostring(values[definition.id])))
            end
        end
        if #parts > 0 then
            Logging.info("%s  %s: %s", DrivingFeel.LOG_PREFIX, group.id, table.concat(parts, " "))
        end
    end
end

function SettingsConsole:onPressure()
    local vehicle = g_localPlayer ~= nil and g_localPlayer:getCurrentVehicle() or nil
    if vehicle ~= nil and PressureKey.switch(vehicle) then
        return "The tyre pressure has been switched"
    end
    return "Needs a vehicle with a pressure system and the tyre pressure set to manual"
end

function SettingsConsole:onStatus()
    logValues("Server values", DrivingFeelSettings.server, false)
    if DrivingFeelSettings.getIsMultiplayer() and g_dedicatedServer == nil then
        logValues("My values", DrivingFeelSettings.personal, true)
    end

    local numPlayers = 0
    for _ in pairs(DrivingFeelSettings.playerValues) do
        numPlayers = numPlayers + 1
    end

    local numVehicles, numAutomated = 0, 0
    for _, vehicle in pairs(g_currentMission.vehicleSystem.vehicles) do
        local spec = DrivingFeelVehicle.getSpec(vehicle)
        if spec ~= nil then
            numVehicles = numVehicles + 1
            if DrivingFeelSettings.getDriver(vehicle) == DrivingFeelSettings.DRIVER_AUTOMATIC then
                numAutomated = numAutomated + 1
            end
        end
    end
    Logging.info("%s%d vehicles, %d of them driving by themselves, %d players with values on the server",
        DrivingFeel.LOG_PREFIX, numVehicles, numAutomated, numPlayers)
    SettingsConsole.requestVehicleStatus()
    return "The values are in the log"
end

-- Only the server knows what a vehicle really uses, a client gets the answer a moment later.
function SettingsConsole.requestVehicleStatus()
    local vehicle = nil
    if g_dedicatedServer == nil and g_localPlayer ~= nil then
        vehicle = g_localPlayer:getCurrentVehicle()
    end

    local spec = vehicle ~= nil and DrivingFeelVehicle.getSpec(vehicle) or nil
    if spec == nil or not spec.isReady then
        return
    end

    if DrivingFeelSettings.getIsServer() then
        VehicleStatusEvent.print(vehicle, VehicleStatusEvent.collect(vehicle))
    else
        g_client:getServerConnection():sendEvent(VehicleStatusEvent.newRequest(vehicle))
    end
end

function SettingsConsole:onSet(name, value)
    local definition = name ~= nil and SettingDefinitions.find(name) or nil
    if definition == nil or value == nil then
        local names = {}
        for _, entry in ipairs(SettingDefinitions.LIST) do
            table.insert(names, entry.id)
        end
        return "Usage: fgSet <name> <value>. Names: " .. table.concat(names, ", ")
    end

    if not DrivingFeelSettings.getCanEdit(DrivingFeelSettings.SCOPE_SERVER) then
        return "Only the host or an admin can change the server values"
    end
    if not DrivingFeelSettings.change(DrivingFeelSettings.SCOPE_SERVER, definition, value) then
        return string.format("'%s' is not a valid value for %s", tostring(value), definition.id)
    end
    return string.format("%s = %s", definition.id, tostring(DrivingFeelSettings.server[definition.id]))
end

function SettingsConsole:onReload()
    if not DrivingFeelSettings.getIsServer() then
        return "Only the server can read its file again"
    end

    SettingsStorage.loadServer()
    DrivingFeelSettings.publishServer()
    return "Read again: " .. SettingsStorage.SERVER_FILE
end
