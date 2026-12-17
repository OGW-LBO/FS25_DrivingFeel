--
-- DriveTuning
--
-- Lets driven wheels spin under load. The longitudinal stiffness only decides how directly a tyre builds up
-- its force, where it lets go is up to the friction. That has no direction, so the traction value lowers it
-- only while the engine pulls and leaves coasting and braking alone.
--
-- OGW
--

DriveTuning = {}

-- Share of the available engine torque at the wheels from which the traction value counts in full.
DriveTuning.FULL_PULL = 0.5

DriveTuning.SMOOTHING_TIME = 300


function DriveTuning.initialize(vehicle, spec)
    local drivenWheels = {}
    local motorized = vehicle.spec_motorized
    for _, differential in pairs(motorized ~= nil and motorized.differentials or {}) do
        for i = 1, 2 do
            if differential["diffIndex" .. i .. "IsWheel"] then
                local wheel = vehicle:getWheelFromWheelIndex(differential["diffIndex" .. i])
                if wheel ~= nil then
                    drivenWheels[wheel.physics] = true
                end
            end
        end
    end

    for _, wheel in ipairs(spec.wheels) do
        wheel.isDriven = drivenWheels[wheel.physics] == true
    end
end

-- 0 is coasting, braking or standing, 1 is full pull. The torque of the power take-off does not reach the wheels.
function DriveTuning.getPull(motor)
    if motor == nil or motor.lastAcceleratorPedal == 0 then
        return 0
    end

    local availableTorque = motor:getMotorAvailableTorque()
    if availableTorque <= 0 then
        return 0
    end

    local share = (motor:getMotorAppliedTorque() - motor:getMotorExternalTorque()) / availableTorque
    return math.clamp(share / DriveTuning.FULL_PULL, 0, 1)
end

-- Full grip is back at once when the pull ends, so it never lags behind the brake.
function DriveTuning.getFactor(wheel, pull, dt)
    if not wheel.isDriven or pull == 0 then
        return 1
    end

    local target = MathUtil.lerp(1, wheel.tractionFactor, pull)
    return wheel.driveFactor + (target - wheel.driveFactor) * (1 - math.exp(-dt / DriveTuning.SMOOTHING_TIME))
end
