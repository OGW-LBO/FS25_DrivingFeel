--
-- VehicleProfileStorage
--
-- Reads and writes the vehicle profiles of the local player. The file first appears with the first change.
--
-- OGW
--

VehicleProfileStorage = {}

VehicleProfileStorage.VERSION = 1
VehicleProfileStorage.FILE = "vehicleSettings.xml"


function VehicleProfileStorage.loadProfiles()
    VehicleProfiles.personal = {}
    if DrivingFeel.SETTINGS_DIRECTORY == nil then
        return
    end

    local xmlFile = XMLFile.loadIfExists("drivingFeelVehicles",
        DrivingFeel.SETTINGS_DIRECTORY .. VehicleProfileStorage.FILE)
    if xmlFile == nil then
        return
    end

    xmlFile:iterate("drivingFeelVehicles.vehicle", function(_, key)
        local fileName = xmlFile:getString(key .. "#filename")
        local profile = VehicleProfiles.create()
        for _, control in ipairs(VehicleProfiles.CONTROLS) do
            local level = xmlFile:getInt(key .. "#" .. control.id)
            if VehicleProfiles.getIsValidLevel(control, level) then
                profile[control.id] = level
            end
        end
        if fileName ~= nil and not VehicleProfiles.getIsOriginal(profile) then
            VehicleProfiles.personal[fileName] = profile
        end
    end)
    xmlFile:delete()
end

function VehicleProfileStorage.saveProfiles()
    if DrivingFeel.SETTINGS_DIRECTORY == nil then
        return
    end

    createFolder(DrivingFeel.SETTINGS_DIRECTORY)
    local path = DrivingFeel.SETTINGS_DIRECTORY .. VehicleProfileStorage.FILE
    local xmlFile = XMLFile.create("drivingFeelVehicles", path, "drivingFeelVehicles")
    if xmlFile == nil then
        Logging.warning("%sCould not write %s", DrivingFeel.LOG_PREFIX, path)
        return
    end

    local fileNames = {}
    for fileName in pairs(VehicleProfiles.personal) do
        table.insert(fileNames, fileName)
    end
    table.sort(fileNames)

    xmlFile:setInt("drivingFeelVehicles#version", VehicleProfileStorage.VERSION)
    for i, fileName in ipairs(fileNames) do
        local key = string.format("drivingFeelVehicles.vehicle(%d)", i - 1)
        xmlFile:setString(key .. "#filename", fileName)
        for _, control in ipairs(VehicleProfiles.CONTROLS) do
            xmlFile:setInt(key .. "#" .. control.id, VehicleProfiles.personal[fileName][control.id])
        end
    end
    xmlFile:save()
    xmlFile:delete()
end
