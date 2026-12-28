--
-- DrivingFeelSettings
--
-- Holds the server values and the personal values, and decides which of them a vehicle uses.
--
-- OGW
--

DrivingFeelSettings = {}

DrivingFeelSettings.SCOPE_SERVER = 1
DrivingFeelSettings.SCOPE_PERSONAL = 2

DrivingFeelSettings.DRIVER_AUTOMATIC = -1
DrivingFeelSettings.DRIVER_NONE = 0

DrivingFeelSettings.server = SettingPresets.createDefaults()
DrivingFeelSettings.personal = SettingPresets.createDefaults()
DrivingFeelSettings.personal.active = false

-- user id -> personal values, filled on the server only
DrivingFeelSettings.playerValues = {}


function DrivingFeelSettings.getIsServer()
    return g_currentMission ~= nil and g_currentMission:getIsServer()
end

function DrivingFeelSettings.getIsMultiplayer()
    return g_currentMission ~= nil and g_currentMission.missionDynamicInfo ~= nil
        and g_currentMission.missionDynamicInfo.isMultiplayer == true
end

function DrivingFeelSettings.getLocalUserId()
    if g_dedicatedServer == nil and g_localPlayer ~= nil then
        return g_localPlayer.userId
    end
    return nil
end

function DrivingFeelSettings.getValues(scope)
    if scope == DrivingFeelSettings.SCOPE_PERSONAL then
        return DrivingFeelSettings.personal
    end
    return DrivingFeelSettings.server
end

function DrivingFeelSettings.getCanEdit(scope)
    if scope == DrivingFeelSettings.SCOPE_PERSONAL then
        return DrivingFeelSettings.server.allowPersonal
    end
    return DrivingFeelSettings.getIsServer()
        or (g_currentMission ~= nil and g_currentMission.isMasterUser == true)
end

-- Personal values count only while the mod is switched on for the server.
function DrivingFeelSettings.getHasEffect(scope)
    return scope == DrivingFeelSettings.SCOPE_SERVER or DrivingFeelSettings.server.active
end


-- A preset moves all the other values, and changing a single one makes the preset fall back to custom.
function DrivingFeelSettings.assign(values, definition, value)
    local newValue = SettingDefinitions.sanitize(definition, value)
    if newValue == nil then
        return false
    end

    if definition.id == "preset" then
        values.preset = newValue
        SettingPresets.apply(values, newValue)
    else
        values[definition.id] = newValue
    end
    values.preset = SettingPresets.detect(values)
    return true
end

function DrivingFeelSettings.change(scope, definition, value)
    local newValue = SettingDefinitions.sanitize(definition, value)
    if newValue == nil or not DrivingFeelSettings.getCanEdit(scope) then
        return false
    end

    if scope == DrivingFeelSettings.SCOPE_PERSONAL then
        return DrivingFeelSettings.changePersonal(definition, newValue)
    end

    if DrivingFeelSettings.getIsServer() then
        return DrivingFeelSettings.changeOnServer(definition, newValue)
    end

    -- shown at once, the answer of the server has the last word
    DrivingFeelSettings.assign(DrivingFeelSettings.server, definition, newValue)
    g_client:getServerConnection():sendEvent(ServerSettingsEvent.newChange(definition, newValue))
    return true
end

function DrivingFeelSettings.changeOnServer(definition, value)
    if not DrivingFeelSettings.assign(DrivingFeelSettings.server, definition, value) then
        return false
    end

    SettingsStorage.saveServer()
    DrivingFeelSettings.publishServer()
    return true
end

-- A topic covers up to 30 values, they travel and take effect in one step.
function DrivingFeelSettings.changeTopic(scope, topic, level)
    if not DrivingFeelSettings.getCanEdit(scope) then
        return false
    end

    if scope == DrivingFeelSettings.SCOPE_PERSONAL then
        SettingTopics.apply(DrivingFeelSettings.personal, topic, level)
        DrivingFeelSettings.onPersonalChanged()
    elseif DrivingFeelSettings.getIsServer() then
        DrivingFeelSettings.changeTopicOnServer(topic, level)
    else
        SettingTopics.apply(DrivingFeelSettings.server, topic, level)
        g_client:getServerConnection():sendEvent(ServerSettingsEvent.newTopic(topic, level))
    end
    return true
end

function DrivingFeelSettings.changeTopicOnServer(topic, level)
    SettingTopics.apply(DrivingFeelSettings.server, topic, level)
    SettingsStorage.saveServer()
    DrivingFeelSettings.publishServer()
end

function DrivingFeelSettings.publishServer()
    DrivingFeel.refreshAllVehicles()
    if g_server ~= nil then
        g_server:broadcastEvent(ServerSettingsEvent.newSnapshot(), false)
    end
end

function DrivingFeelSettings.changePersonal(definition, value)
    if definition.isServerOnly
            or not DrivingFeelSettings.assign(DrivingFeelSettings.personal, definition, value) then
        return false
    end

    DrivingFeelSettings.onPersonalChanged()
    return true
end

function DrivingFeelSettings.onPersonalChanged()
    SettingsStorage.savePersonal()
    DrivingFeelSettings.publishPersonal()
    CabSuspension.applyToAll()
end

-- The host has no connection to itself, its personal values are read directly.
function DrivingFeelSettings.publishPersonal()
    if not DrivingFeelSettings.getIsMultiplayer() then
        return
    end

    if DrivingFeelSettings.getIsServer() then
        DrivingFeel.refreshVehiclesOfUser(DrivingFeelSettings.getLocalUserId())
    else
        g_client:getServerConnection():sendEvent(PersonalSettingsEvent.new(DrivingFeelSettings.personal))
    end
end

function DrivingFeelSettings.setPlayerValues(userId, values)
    DrivingFeelSettings.playerValues[userId] = values
    DrivingFeel.refreshVehiclesOfUser(userId)
end

function DrivingFeelSettings.onUserRemoved(_, removedUser)
    local userManager = g_currentMission.userManager
    for userId in pairs(DrivingFeelSettings.playerValues) do
        local user = userManager:getUserByUserId(userId)
        if user == nil or user == removedUser then
            DrivingFeelSettings.playerValues[userId] = nil
        end
    end
    for userId in pairs(VehicleProfiles.playerProfiles) do
        local user = userManager:getUserByUserId(userId)
        if user == nil or user == removedUser then
            VehicleProfiles.playerProfiles[userId] = nil
        end
    end
end


-- Attached vehicles follow the one that pulls them.
function DrivingFeelSettings.getDriver(vehicle)
    local rootVehicle = vehicle.rootVehicle or vehicle
    if AutopilotMonitor.getIsAutomated(rootVehicle) then
        return DrivingFeelSettings.DRIVER_AUTOMATIC
    end

    local enterable = rootVehicle.spec_enterable
    if enterable ~= nil and enterable.isControlled then
        return enterable.controllerUserId or DrivingFeelSettings.DRIVER_NONE
    end
    return DrivingFeelSettings.DRIVER_NONE
end

local function getPersonalValues(userId)
    if not DrivingFeelSettings.server.allowPersonal or not DrivingFeelSettings.getIsMultiplayer() then
        return nil
    end

    local values = DrivingFeelSettings.playerValues[userId]
    if userId == DrivingFeelSettings.getLocalUserId() then
        values = DrivingFeelSettings.personal
    end
    if values ~= nil and values.active then
        return values
    end
    return nil
end

function DrivingFeelSettings.getValuesForDriver(driver)
    if not DrivingFeelSettings.server.active or driver == DrivingFeelSettings.DRIVER_AUTOMATIC then
        return SettingPresets.STOCK_VALUES
    end
    if driver == DrivingFeelSettings.DRIVER_NONE then
        return DrivingFeelSettings.server
    end
    return getPersonalValues(driver) or DrivingFeelSettings.server
end

-- Every computer moves the cabs for itself, so the local player decides and not the driver.
function DrivingFeelSettings.getLocalValues()
    if not DrivingFeelSettings.server.active then
        return SettingPresets.STOCK_VALUES
    end

    local userId = DrivingFeelSettings.getLocalUserId()
    if userId ~= nil then
        return getPersonalValues(userId) or DrivingFeelSettings.server
    end
    return DrivingFeelSettings.server
end
