--
-- BumpStop
--
-- Lets a wheel travel further up than its vehicle file allows. Only the wheel shape on the server knows
-- about the extra way. All values around it stay on the scale of the original, so the look of the tyres,
-- sinking into the field and the transfer to the clients need no change.
--
-- OGW
--

BumpStop = {}


-- The force of the tyre keeps acting at its original height, higher up it could tilt the axle.
local function restoreForcePoint(physics)
    if physics.vehicle.isServer and physics.vehicle.isAddedToPhysics then
        local positionY = physics.positionY - physics.directionY * physics.deltaY
        local positionZ = physics.positionZ - physics.directionZ * physics.deltaY
        setWheelShapeForcePoint(physics.wheel.node, physics.wheelShape, physics.positionX,
            positionY - physics.radius * physics.forcePointRatio, positionZ)
    end
end

-- True if the height is a new one, the wheel shape has to be rebuilt then.
function BumpStop.set(physics, height)
    if height == (physics.drivingFeelRaise or 0) then
        return false
    end
    physics.drivingFeelRaise = height > 0 and height or nil
    return true
end

function BumpStop.updateBase(physics, superFunc, ...)
    local height = physics.drivingFeelRaise or 0
    if height == 0 then
        physics.drivingFeelShapeRaise = nil
        return superFunc(physics, ...)
    end

    local deltaY, suspTravel = physics.deltaY, physics.suspTravel
    physics.deltaY, physics.suspTravel = deltaY + height, suspTravel + height
    superFunc(physics, ...)
    physics.deltaY, physics.suspTravel = deltaY, suspTravel
    physics.drivingFeelShapeRaise = height
    restoreForcePoint(physics)
end

-- The game only reads the wheel shape under these two conditions, otherwise the last value stays.
function BumpStop.updateNetInfo(physics, superFunc, ...)
    local isMeasured = physics.updateWheel and g_physicsDtNonInterpolated ~= 0
    superFunc(physics, ...)
    if isMeasured and physics.drivingFeelShapeRaise ~= nil then
        physics.netInfo.suspensionLength = physics.netInfo.suspensionLength - physics.drivingFeelShapeRaise
    end
end

WheelPhysics.updateBase = Utils.overwrittenFunction(WheelPhysics.updateBase, BumpStop.updateBase)
WheelPhysics.updateNetInfo = Utils.overwrittenFunction(WheelPhysics.updateNetInfo, BumpStop.updateNetInfo)
