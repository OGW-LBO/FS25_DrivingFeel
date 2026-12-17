--
-- WheelSync
--
-- Wheel physics only exists on the server. The game sends the wheels in coarse steps and lets the client
-- guess the slip, and it cuts off the negative motor load of a vehicle that brakes with its engine. This
-- sends both as the server calculated them, as part of the normal vehicle update.
--
-- OGW
--

WheelSync = {}

WheelSync.SPEED_BITS, WheelSync.MAX_SPEED = 12, 128          -- rad/s in both directions
WheelSync.SLIP_BITS = 6
WheelSync.HEIGHT_BITS, WheelSync.MAX_HEIGHT = 12, 2.048      -- m around the lowest wheel position
WheelSync.SUSPENSION_BITS, WheelSync.MAX_SUSPENSION = 10, 1.28
WheelSync.LOAD_BITS = 8

-- ticks a vehicle keeps sending after the last change, so the final state survives a lost packet
WheelSync.HOLD_TICKS = 3

local function quantize(value, min, max, numBits)
    local maxInteger = 2 ^ numBits - 1
    return math.floor(math.clamp((value - min) / (max - min), 0, 1) * maxInteger + 0.5)
end

local function dequantize(integer, min, max, numBits)
    return min + integer / (2 ^ numBits - 1) * (max - min)
end

-- One step less than the bits allow, so that zero is a step of its own and a standing wheel stands still.
local function quantizeSigned(value, limit, numBits)
    local maxInteger = 2 ^ (numBits - 1) - 1
    return math.floor(math.clamp(value / limit, -1, 1) * maxInteger + 0.5) + maxInteger
end

local function dequantizeSigned(integer, limit, numBits)
    local maxInteger = 2 ^ (numBits - 1) - 1
    return (integer - maxInteger) / maxInteger * limit
end

local function getWheelIntegers(entry)
    local netInfo = entry.physics.netInfo
    return quantizeSigned(netInfo.xDriveSpeed, WheelSync.MAX_SPEED, WheelSync.SPEED_BITS),
        quantize(netInfo.slip, 0, 1, WheelSync.SLIP_BITS),
        quantizeSigned(netInfo.y - entry.baseHeight, WheelSync.MAX_HEIGHT, WheelSync.HEIGHT_BITS),
        quantize(netInfo.suspensionLength, 0, WheelSync.MAX_SUSPENSION, WheelSync.SUSPENSION_BITS)
end

local function getLoadInteger(motor)
    return quantizeSigned(motor.rawLoadPercentage, 1, WheelSync.LOAD_BITS)
end


function WheelSync.initialize(vehicle, spec)
    spec.syncWheels = {}
    spec.motor = vehicle.spec_motorized ~= nil and vehicle.spec_motorized.motor or nil
    spec.syncTicks = 0

    for _, wheel in ipairs(vehicle.spec_wheels ~= nil and vehicle.spec_wheels.wheels or {}) do
        if wheel.physics.isSynchronized then
            local entry = { physics = wheel.physics, baseHeight = wheel.physics.netInfo.yMin }
            if not vehicle.isServer then
                entry.speed = InterpolatorValue.new(0)
                entry.slip = InterpolatorValue.new(0)
                entry.height = InterpolatorValue.new(0)
                entry.suspension = InterpolatorValue.new(0)
                wheel.physics.drivingFeelSync = entry
            end
            table.insert(spec.syncWheels, entry)
        end
    end

    if not vehicle.isServer then
        spec.networkTimeInterpolator = InterpolationTime.new(1.2)
    end
end

function WheelSync.updateServer(vehicle, spec)
    if #spec.syncWheels == 0 or not DrivingFeelSettings.server.wheelSync
            or not DrivingFeelSettings.getIsMultiplayer() then
        return
    end

    local hasChanged = false
    for _, entry in ipairs(spec.syncWheels) do
        local speed, slip, height, suspension = getWheelIntegers(entry)
        if speed ~= entry.sentSpeed or slip ~= entry.sentSlip or height ~= entry.sentHeight
                or suspension ~= entry.sentSuspension then
            entry.sentSpeed, entry.sentSlip, entry.sentHeight, entry.sentSuspension = speed, slip, height, suspension
            hasChanged = true
        end
    end

    if spec.motor ~= nil then
        local load = getLoadInteger(spec.motor)
        hasChanged = hasChanged or load ~= spec.sentLoad
        spec.sentLoad = load
    end

    if hasChanged then
        spec.syncTicks = WheelSync.HOLD_TICKS
    end
    if spec.syncTicks > 0 then
        spec.syncTicks = spec.syncTicks - 1
        vehicle:raiseDirtyFlags(spec.dirtyFlag)
    end
end

function WheelSync.write(_, spec, streamId)
    for _, entry in ipairs(spec.syncWheels) do
        local speed, slip, height, suspension = getWheelIntegers(entry)
        streamWriteUIntN(streamId, speed, WheelSync.SPEED_BITS)
        streamWriteUIntN(streamId, slip, WheelSync.SLIP_BITS)
        streamWriteUIntN(streamId, height, WheelSync.HEIGHT_BITS)
        streamWriteUIntN(streamId, suspension, WheelSync.SUSPENSION_BITS)
    end
    if spec.motor ~= nil then
        streamWriteUIntN(streamId, getLoadInteger(spec.motor), WheelSync.LOAD_BITS)
    end
end


function WheelSync.read(_, spec, streamId)
    if streamReadBool(streamId) then
        spec.networkTimeInterpolator:startNewPhaseNetwork()

        local setter = spec.hasReceivedWheels and "setTargetValue" or "setValue"
        for _, entry in ipairs(spec.syncWheels) do
            local speed = streamReadUIntN(streamId, WheelSync.SPEED_BITS)
            local slip = streamReadUIntN(streamId, WheelSync.SLIP_BITS)
            local height = streamReadUIntN(streamId, WheelSync.HEIGHT_BITS)
            local suspension = streamReadUIntN(streamId, WheelSync.SUSPENSION_BITS)

            entry.speed[setter](entry.speed, dequantizeSigned(speed, WheelSync.MAX_SPEED, WheelSync.SPEED_BITS))
            entry.slip[setter](entry.slip, dequantize(slip, 0, 1, WheelSync.SLIP_BITS))
            entry.height[setter](entry.height, dequantizeSigned(height, WheelSync.MAX_HEIGHT, WheelSync.HEIGHT_BITS))
            entry.suspension[setter](entry.suspension,
                dequantize(suspension, 0, WheelSync.MAX_SUSPENSION, WheelSync.SUSPENSION_BITS))
        end

        if spec.motor ~= nil then
            spec.receivedLoad = dequantizeSigned(streamReadUIntN(streamId, WheelSync.LOAD_BITS), 1, WheelSync.LOAD_BITS)
        end
        spec.hasReceivedWheels = true
    end

    -- Motorized has just written its cut off value, in every update and not only in the changed ones
    if spec.receivedLoad ~= nil and DrivingFeelSettings.server.wheelSync then
        spec.motor.rawLoadPercentage = spec.receivedLoad
    end
end

-- Runs before Wheels:onUpdate, which then finds the values of this frame.
function WheelSync.updateClient(vehicle, spec, dt)
    local isActive = spec.hasReceivedWheels == true and DrivingFeelSettings.server.wheelSync
    if isActive then
        spec.networkTimeInterpolator:update(dt)
        if spec.networkTimeInterpolator:isInterpolating() then
            vehicle:raiseActive()
        end
    end

    local alpha = isActive and spec.networkTimeInterpolator:getAlpha() or 0
    for _, entry in ipairs(spec.syncWheels) do
        entry.isActive = isActive
        entry.alpha = alpha
    end
end

-- Replaces what the game has just interpolated from its own, coarser values. The rotation is corrected by
-- the difference, so it never jumps when the transfer is switched on or off.
function WheelSync.applyToWheel(physics, dt, interpolationAlpha)
    local entry = physics.drivingFeelSync
    if entry == nil or not entry.isActive then
        return
    end

    local netInfo = physics.netInfo
    netInfo.y = entry.baseHeight + entry.height:getInterpolatedValue(entry.alpha)
    netInfo.suspensionLength = entry.suspension:getInterpolatedValue(entry.alpha)

    local speed = entry.speed:getInterpolatedValue(entry.alpha)
    local gameDiff = physics.networkInterpolators.xDriveDiff:getInterpolatedValue(interpolationAlpha)
    netInfo.xDrive = (netInfo.xDrive + (speed * 0.001 - gameDiff) * dt) % (2 * math.pi)
    netInfo.xDriveBefore = netInfo.xDrive
    netInfo.xDriveDiff = speed * 0.001
    netInfo.xDriveSpeed = speed
    netInfo.lastSpeedSmoothed = MathUtil.rpmToMps(speed / (2 * math.pi) * 60, physics.radius)
    netInfo.slip = entry.slip:getInterpolatedValue(entry.alpha)
end

WheelPhysics.updateInterpolation = Utils.appendedFunction(WheelPhysics.updateInterpolation, WheelSync.applyToWheel)
