--
-- WheelTuning
--
-- Tyres, brakes and wheel suspension on the server. Everything is calculated from the values the vehicle
-- came with, so a change never builds on an earlier one.
--
-- OGW
--

WheelTuning = {}

WheelTuning.MIN_FACTOR = 0.25
WheelTuning.MAX_FACTOR = 2.50

-- Wheels closer together than this, in m, are one axle.
WheelTuning.MIN_AXLE_DISTANCE = 0.5

-- Multiple of the rated tyre load at which a wheel counts as fully loaded.
WheelTuning.FULL_LOAD = 2

-- The load swings with every bump, only its slow part decides about the spring rate. In ms.
WheelTuning.LOAD_SMOOTHING_TIME = 900

-- Every new spring rate rebuilds the wheel shape, smaller load changes are not worth it.
WheelTuning.LOAD_THRESHOLD = 0.04

-- Share of the travel a spring may use up at rest.
WheelTuning.MAX_STATIC_COMPRESSION = 0.85

WheelTuning.GROUND_SMOOTHING_TIME = 300
WheelTuning.GROUND_THRESHOLD = 0.01

local KEYS = {}
for _, class in ipairs({ "vehicle", "trailer", "implement" }) do
    KEYS[class] = {
        lateralGrip = class .. "LateralGrip",
        traction = class .. "Traction",
        friction = class .. "Friction",
        brake = class .. "Brake",
        spring = class .. "Spring",
        springLoaded = class .. "SpringLoaded",
        damping = class .. "Damping",
        dampingLoaded = class .. "DampingLoaded",
    }
end

local function clampFactor(factor)
    return math.clamp(factor, WheelTuning.MIN_FACTOR, WheelTuning.MAX_FACTOR)
end

local function getSmoothingFactor(dt, time)
    return 1 - math.exp(-dt / time)
end

local function getStaticCompression(physics)
    if physics.suspTravel == nil or physics.suspTravel <= 0 then
        return 0
    end
    return math.clamp(1 - physics.deltaYOriginal / physics.suspTravel, 0, 1)
end


function WheelTuning.initialize(vehicle, spec)
    spec.wheels = {}
    if vehicle.spec_wheels == nil then
        return
    end

    -- Axles with their own load-dependent suspension set the same multipliers every frame.
    local hasOwnSuspension = {}
    for _, axle in ipairs(vehicle.spec_wheels.axles or {}) do
        if axle.dynamicSuspension ~= nil then
            hasOwnSuspension[axle.wheel1] = true
            hasOwnSuspension[axle.wheel2] = true
        end
    end

    local minZ, maxZ = math.huge, -math.huge
    for _, wheel in ipairs(vehicle.spec_wheels.wheels) do
        local physics = wheel.physics
        minZ = math.min(minZ, physics.positionZ)
        maxZ = math.max(maxZ, physics.positionZ)

        table.insert(spec.wheels, {
            physics = physics,
            lateralStiffness = physics.maxLatStiffness,
            longitudinalStiffness = physics.maxLongStiffness,
            frictionScale = physics.frictionScale,
            brakeFactor = physics.brakeFactor,
            autoHoldBrakeFactor = physics.autoHoldBrakeFactor,
            suspTravel = physics.suspTravel,
            staticCompression = getStaticCompression(physics),
            hasOwnSuspension = hasOwnSuspension[wheel] == true,
            groundFactor = 1,
            driveFactor = 1,
            pressureState = 0,
            lateralFactor = 1,
            tractionFactor = 1,
            load = 0,
        })
    end

    -- 0 is the rearmost axle, 1 the front one
    if maxZ - minZ > WheelTuning.MIN_AXLE_DISTANCE then
        for _, wheel in ipairs(spec.wheels) do
            wheel.axlePosition = (wheel.physics.positionZ - minZ) / (maxZ - minZ)
        end
    end

    DriveTuning.initialize(vehicle, spec)
end

function WheelTuning.apply(vehicle, spec)
    local values, keys = spec.values, KEYS[spec.class]

    for _, wheel in ipairs(spec.wheels) do
        WheelTuning.applyTyre(spec, wheel, values, keys)
        WheelTuning.applyBrake(wheel, values[keys.brake])
        WheelTuning.applySuspension(wheel, values, keys)
    end
end

-- The grip per axle belongs to the vehicle that steers.
function WheelTuning.applyTyre(spec, wheel, values, keys)
    local lateral, longitudinal = values[keys.lateralGrip], values[keys.traction]
    if spec.class == DrivingFeelVehicle.CLASS_VEHICLE and wheel.axlePosition ~= nil then
        lateral = lateral * MathUtil.lerp(values.rearLateralGrip, values.frontLateralGrip, wheel.axlePosition)
        longitudinal = longitudinal * MathUtil.lerp(values.rearTraction, values.frontTraction, wheel.axlePosition)
    end

    if values == SettingPresets.STOCK_VALUES then
        wheel.groundFactor = 1
        wheel.driveFactor = 1
    end

    wheel.lateralFactor = clampFactor(lateral)
    wheel.tractionFactor = clampFactor(longitudinal)

    local physics = wheel.physics
    physics.maxLatStiffness = wheel.lateralStiffness * wheel.lateralFactor * TyrePressure.getLateralFactor(wheel)
    physics.maxLongStiffness = wheel.longitudinalStiffness * wheel.tractionFactor
    WheelTuning.applyFriction(wheel, values, keys)
end

function WheelTuning.applyFriction(wheel, values, keys)
    local physics = wheel.physics
    physics.frictionScale = wheel.frictionScale * clampFactor(values[keys.friction])
        * wheel.groundFactor * wheel.driveFactor
    physics.isFrictionDirty = true
end

-- Vehicle animations may write the brake factors too, a foreign value becomes the new original.
function WheelTuning.applyBrake(wheel, factor)
    local physics = wheel.physics
    if wheel.appliedBrakeFactor ~= nil and physics.brakeFactor ~= wheel.appliedBrakeFactor then
        wheel.brakeFactor = physics.brakeFactor
    end

    physics.brakeFactor = wheel.brakeFactor * factor
    physics.autoHoldBrakeFactor = wheel.autoHoldBrakeFactor * factor
    wheel.appliedBrakeFactor = physics.brakeFactor
end

function WheelTuning.getSuspensionFactors(wheel, values, keys)
    if wheel.tyreLevel ~= nil then
        return ProfileTuning.getTyreSuspension(wheel)
    end

    local spring = MathUtil.lerp(values[keys.spring], values[keys.springLoaded], wheel.load)
    local damping = MathUtil.lerp(values[keys.damping], values[keys.dampingLoaded], wheel.load)

    -- the damping ratio only stays the same if the damping follows the square root of the spring rate
    if wheel.axlePosition ~= nil then
        local axleFactor = MathUtil.lerp(values.rearSpring, values.frontSpring, wheel.axlePosition)
        spring = spring * axleFactor
        damping = damping * math.sqrt(axleFactor)
    end

    -- Softer than this, the wheel would rest on its bump stop. Never asks for more than the stock rate.
    local minSpring = wheel.staticCompression * (1 + wheel.load) / WheelTuning.MAX_STATIC_COMPRESSION
    spring = math.max(spring, math.min(minSpring, 1))

    return clampFactor(spring), clampFactor(damping), wheel.suspTravel, 0
end

function WheelTuning.getSuspension(wheel, values, keys)
    local spring, damping, travel, raise = WheelTuning.getSuspensionFactors(wheel, values, keys)
    spring, damping = TyrePressure.adjustSuspension(wheel, spring, damping, travel, raise)
    return spring, damping, travel, raise
end

function WheelTuning.applySuspension(wheel, values, keys)
    if wheel.hasOwnSuspension then
        return
    end

    local spring, damping, travel, raise = WheelTuning.getSuspension(wheel, values, keys)
    local isRaised = BumpStop.set(wheel.physics, raise)
    if isRaised or spring ~= wheel.appliedSpring or damping ~= wheel.appliedDamping
            or travel ~= wheel.physics.suspTravel then
        wheel.physics.suspTravel = travel
        wheel.physics:setSuspensionMultipliers(spring, damping)
        wheel.appliedSpring, wheel.appliedDamping = spring, damping
    end
    wheel.appliedLoad = wheel.load
end


function WheelTuning.measure(spec, dt)
    local values, keys = spec.values, KEYS[spec.class]
    local wetness = g_currentMission.environment.weather:getGroundWetness()
    local loadFactor = getSmoothingFactor(dt, WheelTuning.LOAD_SMOOTHING_TIME)
    local groundFactor = getSmoothingFactor(dt, WheelTuning.GROUND_SMOOTHING_TIME)
    local pull = DriveTuning.getPull(spec.motor)

    for _, wheel in ipairs(spec.wheels) do
        local driveFactor = DriveTuning.getFactor(wheel, pull, dt)
        WheelTuning.measureGround(wheel, values, keys, wetness, groundFactor, driveFactor)
        if not wheel.hasOwnSuspension then
            WheelTuning.measureLoad(wheel, values, keys, loadFactor)
        end
    end
end

-- 0 is the rated load of the tyre, 1 the full load
function WheelTuning.measureLoad(wheel, values, keys, smoothingFactor)
    local physics = wheel.physics
    local tireLoad = physics:getTireLoad()
    if tireLoad <= 0 or physics.restLoad <= 0 then
        return
    end

    wheel.tireLoad = MathUtil.lerp(wheel.tireLoad or tireLoad, tireLoad, smoothingFactor)
    if wheel.tyreLevel ~= nil then
        local spring = WheelTuning.getSuspension(wheel, values, keys)
        if math.abs(spring - wheel.appliedSpring) > WheelTuning.LOAD_THRESHOLD * wheel.appliedSpring then
            WheelTuning.applySuspension(wheel, values, keys)
        end
        return
    end

    local load = math.clamp((tireLoad / physics.restLoad - 1) / (WheelTuning.FULL_LOAD - 1), 0, 1)
    wheel.load = wheel.load + (load - wheel.load) * smoothingFactor

    if math.abs(wheel.load - (wheel.appliedLoad or 0)) > WheelTuning.LOAD_THRESHOLD then
        WheelTuning.applySuspension(wheel, values, keys)
    end
end

function WheelTuning.measureGround(wheel, values, keys, wetness, smoothingFactor, driveFactor)
    local target = GroundTuning.getFactor(wheel.physics, values, wetness) * TyrePressure.getGripFactor(wheel)
    local factor = wheel.groundFactor + (target - wheel.groundFactor) * smoothingFactor
    if math.abs(factor - target) < WheelTuning.GROUND_THRESHOLD then
        factor = target
    end

    if factor ~= wheel.groundFactor or driveFactor ~= wheel.driveFactor then
        wheel.groundFactor = factor
        wheel.driveFactor = driveFactor
        WheelTuning.applyFriction(wheel, values, keys)
    end
end
