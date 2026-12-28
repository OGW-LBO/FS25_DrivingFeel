--
-- VehicleAnalysis
--
-- Finds out what a vehicle really has: tyres that can flex, axles with a suspension of their own and
-- hydraulics. Runs on the server, and only for a vehicle somebody wants to set up or has set up.
--
-- OGW
--

VehicleAnalysis = {}

-- kN/m per unit of the spring value in the vehicle file
VehicleAnalysis.SPRING_UNIT = 10
VehicleAnalysis.GRAVITY = 9.81

VehicleAnalysis.MIN_AXLE_DISTANCE = 0.5

-- How far a wheel is pressed in by its design load, per level, in m. Soft ends up at about 1.4 Hz, very
-- soft at 1.2 Hz. Below that a vehicle starts to float.
VehicleAnalysis.TARGET_COMPRESSIONS = { 0, 0.06, 0.09, 0.13, 0.18 }

-- An axle that carries next to nothing would drop to the same rate on every level without this.
VehicleAnalysis.MIN_TYRE_FACTORS = { 1, 0.45, 0.25, 0.15, 0.10 }

-- Less damping lets the vehicle swing on after a bump. Below the minimum ratio it would not settle.
VehicleAnalysis.TYRE_DAMPING_FACTORS = { 1, 0.9, 0.75, 0.6, 0.45 }
VehicleAnalysis.MIN_DAMPING_RATIO = 0.2

-- How much further up the wheel may travel, in m and as the largest share of its radius.
VehicleAnalysis.RAISES = { 0, 0, 0, 0, 0.06 }
VehicleAnalysis.MAX_RAISE_SHARE = 0.12

-- An axle with a component of its own that weighs less than this share of what it carries starts to shake on
-- the softest level. It stops one level before.
VehicleAnalysis.LIGHT_AXLE_SHARE = 0.5

-- Way up to the bump stop, in m. With less than this a softer tyre would not show.
VehicleAnalysis.MIN_ROOM = 0.02

-- Above this factor nobody would notice the softest level, so the tyre does not count as adjustable.
VehicleAnalysis.MAX_USEFUL_FACTOR = 0.92

-- Springs of a real axle suspension are far below this. Everything above holds the machine together.
VehicleAnalysis.MAX_AXLE_SPRING = 2000


local function setLightAxles(vehicle, wheels)
    for _, component in ipairs(vehicle.components) do
        local load = 0
        for _, wheel in ipairs(wheels) do
            if wheel.entry.physics.wheel.node == component.node then
                load = load + wheel.ownLoad
            end
        end
        for _, wheel in ipairs(wheels) do
            if wheel.entry.physics.wheel.node == component.node then
                wheel.isOnLightAxle = component.defaultMass < load * VehicleAnalysis.LIGHT_AXLE_SHARE
            end
        end
    end
end

local function getHasFlexibleTyre(physics)
    for _, visualWheel in ipairs(physics.wheel.visualWheels or {}) do
        for _, part in ipairs(visualWheel.visualParts) do
            if (part.maxDeformation or 0) > 0 then
                return true
            end
        end
    end
    return false
end

local function getWheelZ(vehicle, physics)
    local _, _, z = localToLocal(physics.wheel.node, vehicle.rootNode,
        physics.positionX, physics.positionY, physics.positionZ)
    return z
end

-- Mass and centre of the empty vehicle without anything attached to it.
local function getOwnMass(vehicle)
    local mass, moment = 0, 0
    for _, component in ipairs(vehicle.components) do
        local _, _, z = localToLocal(component.node, vehicle.rootNode, getCenterOfMass(component.node))
        mass = mass + component.defaultMass
        moment = moment + component.defaultMass * z
    end
    return mass, moment
end

-- What each wheel carries of the empty vehicle. Towed vehicles rest on their coupling as well and are built
-- for their load, an even share is close enough there.
local function setOwnLoads(vehicle, wheels)
    local mass, moment = getOwnMass(vehicle)
    local average = mass / #wheels

    local sum, squareSum = 0, 0
    for _, wheel in ipairs(wheels) do
        sum = sum + wheel.z
        squareSum = squareSum + wheel.z * wheel.z
    end

    local determinant = #wheels * squareSum - sum * sum
    local offset, slope = average, 0
    if vehicle.spec_motorized ~= nil and determinant > 0.01 then
        slope = (#wheels * moment - sum * mass) / determinant
        offset = (mass - slope * sum) / #wheels
    end
    for _, wheel in ipairs(wheels) do
        wheel.ownLoad = math.max(offset + slope * wheel.z, average * 0.25)
    end
end

-- A softer spring needs more travel for the same load. The travel grows downwards by just that much, so the
-- empty vehicle keeps its height and no wheel gets further into the body than before. At most it doubles.
local function getTyreFactor(level, travel, designCompression, ownCompression)
    local factor = math.max(designCompression / VehicleAnalysis.TARGET_COMPRESSIONS[level],
        VehicleAnalysis.MIN_TYRE_FACTORS[level], ownCompression / (ownCompression + travel))
    return math.min(factor, 1)
end

local function getDampingFactor(level, factor, stiffness, damping, load)
    local ratio = damping / (2 * math.sqrt(stiffness * load))
    local reduction = math.max(VehicleAnalysis.TYRE_DAMPING_FACTORS[level], VehicleAnalysis.MIN_DAMPING_RATIO / ratio)
    return math.sqrt(factor) * math.min(reduction, 1)
end

-- The springs of towed vehicles are made for their load, empty they would hardly move at all. There the
-- mean of the empty weight and the rated load counts.
local function setTyre(vehicle, wheel)
    local entry, physics = wheel.entry, wheel.entry.physics
    local stiffness = physics.spring / Vehicle.SPRING_SCALE * VehicleAnalysis.SPRING_UNIT
    local damping = physics.damperRelaxationLowSpeed
    if stiffness <= 0 or damping <= 0 or entry.hasOwnSuspension or not getHasFlexibleTyre(physics) then
        return
    end

    local load = wheel.ownLoad
    if vehicle.spec_motorized == nil and physics.restLoad > load then
        load = (load + physics.restLoad) * 0.5
    end

    local designCompression = load * VehicleAnalysis.GRAVITY / stiffness
    local ownCompression = wheel.ownLoad * VehicleAnalysis.GRAVITY / stiffness
    if entry.suspTravel - ownCompression < VehicleAnalysis.MIN_ROOM then
        return
    end

    local tyre = { stiffness = stiffness, factors = { 1 }, dampingFactors = { 1 }, extensions = { 0 }, raises = { 0 } }
    local numLevels = #VehicleAnalysis.TARGET_COMPRESSIONS - (wheel.isOnLightAxle and 1 or 0)
    tyre.numLevels = numLevels
    for level = 2, numLevels do
        local factor = getTyreFactor(level, entry.suspTravel, designCompression, ownCompression)
        tyre.factors[level] = factor
        tyre.dampingFactors[level] = getDampingFactor(level, factor, stiffness, damping, load)
        tyre.extensions[level] = ownCompression / factor - ownCompression
        tyre.raises[level] = math.min(VehicleAnalysis.RAISES[level], physics.radius * VehicleAnalysis.MAX_RAISE_SHARE)
    end
    if tyre.factors[numLevels] <= VehicleAnalysis.MAX_USEFUL_FACTOR then
        entry.tyre = tyre
    end
end

local function getIsAxleJoint(jointDesc)
    local spring = jointDesc.transLimitSpring
    return spring ~= nil and spring[1] == 0 and spring[3] == 0
        and spring[2] > 0 and spring[2] < VehicleAnalysis.MAX_AXLE_SPRING
end

local function addAxleJoints(vehicle, wheels)
    for _, jointDesc in ipairs(vehicle.componentJoints or {}) do
        if getIsAxleJoint(jointDesc) then
            for i = 1, 2 do
                local index = jointDesc.componentIndices[i]
                local component = vehicle.components[index]
                for _, wheel in ipairs(wheels) do
                    if index ~= 1 and component ~= nil and wheel.entry.physics.wheel.node == component.node then
                        wheel.group.joints[jointDesc] = wheel.group.joints[jointDesc] or {
                            spring = jointDesc.transLimitSpring[2],
                            damping = jointDesc.transLimitDamping[2],
                        }
                    end
                end
            end
        end
    end
end

local function createGroup()
    return { wheels = {}, joints = {}, hasTyre = false, hasAxle = false, numTyreLevels = 0 }
end

function VehicleAnalysis.create(vehicle, spec)
    local analysis = { front = createGroup(), rear = createGroup(), isSingleAxle = true, wheelbase = 0 }
    analysis.hasHydraulics = #spec.movingTools > 0
    if #spec.wheels == 0 then
        return analysis
    end

    local wheels = {}
    local minZ, maxZ = math.huge, -math.huge
    for _, entry in ipairs(spec.wheels) do
        local z = getWheelZ(vehicle, entry.physics)
        minZ, maxZ = math.min(minZ, z), math.max(maxZ, z)
        table.insert(wheels, { entry = entry, z = z })
    end
    analysis.isSingleAxle = maxZ - minZ < VehicleAnalysis.MIN_AXLE_DISTANCE

    setOwnLoads(vehicle, wheels)
    setLightAxles(vehicle, wheels)
    for _, wheel in ipairs(wheels) do
        local isFront = not analysis.isSingleAxle and wheel.z > (minZ + maxZ) * 0.5
        wheel.group = isFront and analysis.front or analysis.rear
        table.insert(wheel.group.wheels, wheel.entry)
        wheel.group.z = (wheel.group.z or 0) + wheel.z

        setTyre(vehicle, wheel)
        if wheel.entry.tyre ~= nil then
            wheel.group.hasTyre = true
            wheel.group.numTyreLevels = math.max(wheel.group.numTyreLevels, wheel.entry.tyre.numLevels)
        end
    end
    if not analysis.isSingleAxle then
        analysis.wheelbase = analysis.front.z / #analysis.front.wheels - analysis.rear.z / #analysis.rear.wheels
    end

    addAxleJoints(vehicle, wheels)
    analysis.front.hasAxle = next(analysis.front.joints) ~= nil
    analysis.rear.hasAxle = next(analysis.rear.joints) ~= nil
    return analysis
end

function VehicleAnalysis.get(vehicle, spec)
    if spec.analysis == nil then
        spec.analysis = VehicleAnalysis.create(vehicle, spec)
    end
    return spec.analysis
end
