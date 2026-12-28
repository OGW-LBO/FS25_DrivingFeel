--
-- DrivingFeel
--
-- Entry point: adds the specialization to the vehicle types, loads the settings with the map and
-- passes changes on to the vehicles.
--
-- OGW
--

DrivingFeel = {}

DrivingFeel.LOG_PREFIX = "[DrivingFeel] "
DrivingFeel.MOD_NAME = g_currentModName
DrivingFeel.MOD_DIRECTORY = g_currentModDirectory
DrivingFeel.SETTINGS_DIRECTORY = g_currentModSettingsDirectory
DrivingFeel.SPECIALIZATION_NAME = string.format("%s.drivingFeel", g_currentModName)

-- frames to wait for the in-game menu before the settings page is given up
DrivingFeel.MAX_MENU_ATTEMPTS = 60

DrivingFeel.numMenuAttempts = 0


function DrivingFeel.addSpecialization(typeManager)
    if typeManager.typeName ~= "vehicle" then
        return
    end

    local numTypes = 0
    for typeName, typeEntry in pairs(typeManager:getTypes()) do
        if DrivingFeelVehicle.prerequisitesPresent(typeEntry.specializations)
                and typeEntry.specializationsByName[DrivingFeel.SPECIALIZATION_NAME] == nil
                and typeManager:addSpecialization(typeName, DrivingFeel.SPECIALIZATION_NAME) then
            numTypes = numTypes + 1
        end
    end
    Logging.info("%sAdded to %d vehicle types", DrivingFeel.LOG_PREFIX, numTypes)
end

TypeManager.validateTypes = Utils.prependedFunction(TypeManager.validateTypes, DrivingFeel.addSpecialization)


function DrivingFeel.refreshAllVehicles()
    if g_currentMission == nil or g_currentMission.vehicleSystem == nil then
        return
    end

    for _, vehicle in pairs(g_currentMission.vehicleSystem.vehicles) do
        DrivingFeelVehicle.refresh(vehicle)
    end
end

function DrivingFeel.refreshVehiclesOfUser(userId)
    if userId == nil or g_currentMission == nil or g_currentMission.vehicleSystem == nil then
        return
    end

    for _, vehicle in pairs(g_currentMission.vehicleSystem.vehicles) do
        if DrivingFeelSettings.getDriver(vehicle) == userId then
            DrivingFeelVehicle.refresh(vehicle)
        end
    end
end

function DrivingFeel.refreshMenu()
    if DrivingFeel.settingsPage ~= nil then
        DrivingFeel.settingsPage:updateRows()
    end
end


function DrivingFeel:loadMap()
    if DrivingFeelSettings.getIsServer() then
        SettingsStorage.loadServer()
        g_messageCenter:subscribe(MessageType.USER_REMOVED, DrivingFeelSettings.onUserRemoved, DrivingFeelSettings)
    end
    if g_dedicatedServer == nil then
        SettingsStorage.loadPersonal()
        VehicleProfileStorage.loadProfiles()
        g_messageCenter:subscribeOneshot(MessageType.OWN_PLAYER_ENTERED, DrivingFeel.onPlayerEntered, DrivingFeel)
    end

    g_messageCenter:subscribeOneshot(MessageType.CURRENT_MISSION_LOADED, DrivingFeel.onMissionLoaded, DrivingFeel)
    SettingsConsole.register()
end

function DrivingFeel:onMissionLoaded()
    if DrivingFeelSettings.getIsServer() then
        DrivingFeel.refreshAllVehicles()
    else
        g_client:getServerConnection():sendEvent(ServerSettingsEvent.newRequest())
    end
end

function DrivingFeel:onPlayerEntered()
    DrivingFeelSettings.publishPersonal()
    VehicleProfiles.publishAll()
    CabSuspension.applyToAll()
end

function DrivingFeel:deleteMap()
    g_messageCenter:unsubscribeAll(DrivingFeel)
    g_messageCenter:unsubscribeAll(DrivingFeelSettings)
    SettingsConsole.unregister()
    DrivingFeelSettings.playerValues = {}
    VehicleProfiles.reset()
    PressureDisplay.reset()
    NearbySound.reset()
end

function DrivingFeel:update(dt)
    PressureKey.update()
    NearbySound.update(dt)
    if g_dedicatedServer ~= nil or DrivingFeel.settingsPage ~= nil
            or DrivingFeel.numMenuAttempts >= DrivingFeel.MAX_MENU_ATTEMPTS or g_localPlayer == nil then
        return
    end

    DrivingFeel.numMenuAttempts = DrivingFeel.numMenuAttempts + 1
    DrivingFeel.settingsPage = SettingsTab.create()
end

function DrivingFeel:draw()
    if g_dedicatedServer == nil then
        PressureDisplay.draw()
    end
end

addModEventListener(DrivingFeel)
