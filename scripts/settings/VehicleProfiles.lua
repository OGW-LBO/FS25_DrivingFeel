--
-- VehicleProfiles
--
-- The values a player sets for a single vehicle model. Every player keeps them on the own computer, the
-- server gets a copy and uses the one of the driver. A model without an entry stays as it is.
--
-- OGW
--

VehicleProfiles = {}

VehicleProfiles.ORIGINAL = 1

-- Limit for what the server stores for one player.
VehicleProfiles.MAX_PER_PLAYER = 1000

local FIRMNESS_TEXTS = { "fg_opt_serie", "fg_opt_firm", "fg_opt_medium", "fg_opt_soft" }
local TYRE_TEXTS = { "fg_opt_serie", "fg_opt_firm", "fg_opt_medium", "fg_opt_soft", "fg_opt_verySoft" }
local PRESSURE_TEXTS = { "fg_opt_serie", "fg_opt_road", "fg_opt_field", "fg_opt_automatic", "fg_opt_manual" }
local EFFECT_TEXTS = { "fg_opt_serie", "fg_opt_light", "fg_opt_medium", "fg_opt_strong" }

-- A control has as many levels as texts.
VehicleProfiles.CONTROLS = {
    { id = "tyreFront",  label = "fg_ui_tyreFront",  texts = TYRE_TEXTS, isSuspension = true },
    { id = "tyreRear",   label = "fg_ui_tyreRear",   texts = TYRE_TEXTS, isSuspension = true },
    { id = "axleFront",  label = "fg_ui_axleFront",  texts = FIRMNESS_TEXTS, isSuspension = true },
    { id = "axleRear",   label = "fg_ui_axleRear",   texts = FIRMNESS_TEXTS, isSuspension = true },
    { id = "pressure",   label = "fg_ui_pressureThis", texts = PRESSURE_TEXTS },
    { id = "coupling",   label = "fg_ui_couplingThis", texts = FIRMNESS_TEXTS },
    { id = "cab",        label = "fg_ui_cabThis",    texts = EFFECT_TEXTS },
    { id = "hydraulics", label = "fg_ui_hydraulicsThis", texts = EFFECT_TEXTS },
}

-- network file name of the vehicle -> profile of the local player
VehicleProfiles.personal = {}

-- user id -> profiles, filled on the server only
VehicleProfiles.playerProfiles = {}


-- The same on every computer, no matter where the mods are.
function VehicleProfiles.getFileName(vehicle)
    return NetworkUtil.convertToNetworkFilename(vehicle.configFileName)
end

function VehicleProfiles.create()
    local profile = {}
    for _, control in ipairs(VehicleProfiles.CONTROLS) do
        profile[control.id] = VehicleProfiles.ORIGINAL
    end
    return profile
end

function VehicleProfiles.copy(profile)
    local copy = VehicleProfiles.create()
    for id, level in pairs(profile or {}) do
        copy[id] = level
    end
    return copy
end

function VehicleProfiles.getIsOriginal(profile)
    for _, control in ipairs(VehicleProfiles.CONTROLS) do
        if profile[control.id] ~= VehicleProfiles.ORIGINAL then
            return false
        end
    end
    return true
end

function VehicleProfiles.getIsValidLevel(control, level)
    return level ~= nil and level >= 1 and level <= #control.texts and level == math.floor(level)
end


function VehicleProfiles.getIsAllowed()
    local server = DrivingFeelSettings.server
    return server.active and (server.allowPersonal or not DrivingFeelSettings.getIsMultiplayer())
end

function VehicleProfiles.getPersonal(fileName)
    if not VehicleProfiles.getIsAllowed() then
        return nil
    end
    return VehicleProfiles.personal[fileName]
end

function VehicleProfiles.getForDriver(driver, fileName)
    if not VehicleProfiles.getIsAllowed() then
        return nil
    end
    if not DrivingFeelSettings.getIsMultiplayer() or driver == DrivingFeelSettings.getLocalUserId() then
        return VehicleProfiles.personal[fileName]
    end

    local profiles = VehicleProfiles.playerProfiles[driver]
    return profiles ~= nil and profiles[fileName] or nil
end


-- Always stores a new table, a parked vehicle keeps the one it was left with.
function VehicleProfiles.setPersonal(fileName, profile)
    if VehicleProfiles.getIsOriginal(profile) then
        VehicleProfiles.personal[fileName] = nil
    else
        VehicleProfiles.personal[fileName] = profile
    end

    VehicleProfileStorage.saveProfiles()
    VehicleProfiles.publish(fileName, profile)
    CabSuspension.applyToAll()
end

function VehicleProfiles.publish(fileName, profile)
    if not DrivingFeelSettings.getIsMultiplayer() then
        DrivingFeel.refreshAllVehicles()
    elseif DrivingFeelSettings.getIsServer() then
        DrivingFeel.refreshVehiclesOfUser(DrivingFeelSettings.getLocalUserId())
    else
        g_client:getServerConnection():sendEvent(VehicleProfileEvent.new({ { fileName = fileName, profile = profile } }))
    end
end

function VehicleProfiles.publishAll()
    if not DrivingFeelSettings.getIsMultiplayer() or DrivingFeelSettings.getIsServer() then
        return
    end

    local entries = {}
    for fileName, profile in pairs(VehicleProfiles.personal) do
        table.insert(entries, { fileName = fileName, profile = profile })
        if #entries == VehicleProfileEvent.MAX_ENTRIES then
            g_client:getServerConnection():sendEvent(VehicleProfileEvent.new(entries))
            entries = {}
        end
    end
    if #entries > 0 then
        g_client:getServerConnection():sendEvent(VehicleProfileEvent.new(entries))
    end
end

function VehicleProfiles.setOfPlayer(userId, entries)
    local profiles = VehicleProfiles.playerProfiles[userId] or {}
    VehicleProfiles.playerProfiles[userId] = profiles

    local numProfiles = 0
    for _ in pairs(profiles) do
        numProfiles = numProfiles + 1
    end

    for _, entry in ipairs(entries) do
        if VehicleProfiles.getIsOriginal(entry.profile) then
            if profiles[entry.fileName] ~= nil then
                profiles[entry.fileName] = nil
                numProfiles = numProfiles - 1
            end
        elseif profiles[entry.fileName] ~= nil then
            profiles[entry.fileName] = entry.profile
        elseif numProfiles < VehicleProfiles.MAX_PER_PLAYER then
            profiles[entry.fileName] = entry.profile
            numProfiles = numProfiles + 1
        end
    end
    DrivingFeel.refreshVehiclesOfUser(userId)
end

function VehicleProfiles.reset()
    VehicleProfiles.personal = {}
    VehicleProfiles.playerProfiles = {}
end
