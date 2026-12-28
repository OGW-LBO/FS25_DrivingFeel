--
-- MultiplayerSound
--
-- Some engine sounds depend on values the game only keeps on the server: the pedal for the blow-off valve and
-- the refill of the compressed air. Every client works them out on its own from what it already receives,
-- nothing is sent for it. The load stays as transferred, it is too coarse to tell engine braking from idling.
--
-- OGW
--

MultiplayerSound = {}

-- Transferred levels are rounded, a full tank may arrive slightly below 1.
MultiplayerSound.FULL_LEVEL = 0.999

-- This mod sends the compressor and the blow-off valve itself, so both are left to it.
MultiplayerSound.OTHER_MOD = "FS25_soundExpansionMP"


local function getHasOtherMod()
    return g_modIsLoaded ~= nil and g_modIsLoaded[MultiplayerSound.OTHER_MOD] == true
end

-- Nil if this computer cannot know the pedal.
local function getAcceleratorPedal(vehicle)
    if vehicle.getAccelerationAxis == nil or vehicle:getIsAIActive() then
        return nil
    end
    if vehicle.getCruiseControlState ~= nil
            and vehicle:getCruiseControlState() ~= Drivable.CRUISECONTROL_STATE_OFF then
        return 1
    end
    return vehicle:getAccelerationAxis()
end

function MultiplayerSound.updateSmoothLoadPercentage(motor, superFunc, dt, load)
    if not motor.vehicle.isServer and not getHasOtherMod() then
        local pedal = nil
        if DrivingFeelSettings.server.engineSound then
            pedal = getAcceleratorPedal(motor.vehicle)
        end
        motor.lastAcceleratorPedal = pedal or 0
    end
    return superFunc(motor, dt, load)
end

VehicleMotor.updateSmoothLoadPercentage = Utils.overwrittenFunction(VehicleMotor.updateSmoothLoadPercentage,
    MultiplayerSound.updateSmoothLoadPercentage)


-- Runs on clients only, with the limits the server uses for the compressor.
function MultiplayerSound.updateCompressor(vehicle)
    local motorized = vehicle.spec_motorized
    if motorized == nil or motorized.consumersByFillTypeName == nil then
        return
    end

    local consumer = motorized.consumersByFillTypeName["AIR"]
    if consumer == nil or getHasOtherMod() then
        return
    end

    if not DrivingFeelSettings.server.engineSound then
        consumer.doRefill = nil
        return
    end

    local level = vehicle:getFillUnitFillLevelPercentage(consumer.fillUnitIndex)
    if level < consumer.refillCapacityPercentage then
        consumer.doRefill = true
    elseif level >= MultiplayerSound.FULL_LEVEL then
        consumer.doRefill = false
    end
end
