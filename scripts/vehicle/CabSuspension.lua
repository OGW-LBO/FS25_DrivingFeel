--
-- CabSuspension
--
-- Suspension of cab, seat and driver. Every computer calculates it for itself and only for the picture.
--
-- OGW
--

CabSuspension = {}

local LIMITS = { "minTranslation", "maxTranslation", "minRotation", "maxRotation" }

local function copyVector(vector)
    if vector == nil then
        return nil
    end
    return { vector[1], vector[2], vector[3] }
end

local function scaleVector(target, original, factor)
    if target ~= nil and original ~= nil then
        for i = 1, 3 do
            target[i] = original[i] * factor
        end
    end
end


function CabSuspension.initialize(vehicle, spec)
    spec.cabNodes = {}
    if vehicle.spec_suspensions == nil then
        return
    end

    for _, node in ipairs(vehicle.spec_suspensions.suspensionNodes or {}) do
        if node.suspensionParameters ~= nil then
            local entry = { node = node, parameters = {}, maxVelocityDifference = node.maxVelocityDifference }
            for axis, parameters in pairs(node.suspensionParameters) do
                entry.parameters[axis] = { parameters[1], parameters[2] }
            end
            for _, name in ipairs(LIMITS) do
                entry[name] = copyVector(node[name])
            end
            table.insert(spec.cabNodes, entry)
        end
    end
end

-- Seats and cabs move, the upper body of the driver alone is not worth a setting.
function CabSuspension.getIsAvailable(spec)
    for _, entry in ipairs(spec.cabNodes or {}) do
        if not entry.node.useCharacterTorso then
            return true
        end
    end
    return false
end

function CabSuspension.getValues(spec)
    local profile = VehicleProfiles.getPersonal(spec.fileName)
    if profile ~= nil then
        return SettingPresets.LIST[SettingTopics.BY_ID.cab.presets[profile.cab]]
    end

    local values = DrivingFeelSettings.getLocalValues()
    return values.cabActive and values or SettingPresets.STOCK_VALUES
end

function CabSuspension.apply(spec)
    if spec.cabNodes == nil or #spec.cabNodes == 0 then
        return
    end

    local values = CabSuspension.getValues(spec)

    for _, entry in ipairs(spec.cabNodes) do
        local node = entry.node
        for axis, parameters in pairs(entry.parameters) do
            node.suspensionParameters[axis][1] = parameters[1] * values.cabSpring
            node.suspensionParameters[axis][2] = parameters[2] * values.cabDamping
        end
        for _, name in ipairs(LIMITS) do
            scaleVector(node[name], entry[name], values.cabTravel)
        end

        -- The only cap on single spikes. On a client they come from the steps between two network packets,
        -- so it may go down but never up.
        if entry.maxVelocityDifference ~= nil then
            node.maxVelocityDifference = entry.maxVelocityDifference * math.min(values.cabTravel, 1)
        end
    end
end

function CabSuspension.applyToAll()
    if g_dedicatedServer ~= nil or g_currentMission == nil or g_currentMission.vehicleSystem == nil then
        return
    end

    for _, vehicle in pairs(g_currentMission.vehicleSystem.vehicles) do
        local spec = DrivingFeelVehicle.getSpec(vehicle)
        if spec ~= nil and spec.isReady then
            CabSuspension.apply(spec)
        end
    end
end
