--
-- ProfileTuning
--
-- Applies the profile of the driver to a vehicle on the server. It takes the place of the general values
-- for suspension, body, coupling and hydraulics, grip and brakes stay general.
--
-- OGW
--

ProfileTuning = {}

ProfileTuning.AXLE_FACTORS = { 1, 0.9, 0.8, 0.7 }
ProfileTuning.RAMP_UP_TIMES = { 0, 0.20, 0.35, 0.50 }
ProfileTuning.COUPLING_FACTORS = { 1, 0.85, 0.7, 0.55 }

local CLASS_NEUTRAL = {
    Spring = 1, SpringLoaded = 1, Damping = 1, DampingLoaded = 1, MassHeight = 0, Inertia = 1, DrawbarLoad = 0,
    SwayDamping = 0,
}


-- An empty vehicle keeps what it was left with, otherwise it would jerk whenever somebody gets out.
function ProfileTuning.selectProfile(spec)
    if spec.driver == DrivingFeelSettings.DRIVER_AUTOMATIC or not VehicleProfiles.getIsAllowed() then
        spec.profile = nil
    elseif spec.driver ~= DrivingFeelSettings.DRIVER_NONE then
        spec.profile = VehicleProfiles.getForDriver(spec.driver, spec.fileName)
    end
end

function ProfileTuning.getValues(spec, generalValues)
    if spec.profile == nil then
        return generalValues
    end

    local values = { frontSpring = 1, rearSpring = 1 }
    for name, value in pairs(CLASS_NEUTRAL) do
        values[spec.class .. name] = value
    end
    values[spec.class .. "Coupling"] = ProfileTuning.COUPLING_FACTORS[spec.profile.coupling]
    values.hydraulicRampUp = ProfileTuning.RAMP_UP_TIMES[spec.profile.hydraulics]
    return setmetatable(values, { __index = generalValues })
end

function ProfileTuning.apply(vehicle, spec)
    if spec.profile == nil and spec.analysis == nil then
        return
    end

    local analysis = VehicleAnalysis.get(vehicle, spec)
    local profile = spec.profile or VehicleProfiles.create()
    ProfileTuning.applyGroup(vehicle, analysis.front, profile.tyreFront, profile.axleFront)
    ProfileTuning.applyGroup(vehicle, analysis.rear, profile.tyreRear, profile.axleRear)
end

function ProfileTuning.applyGroup(vehicle, group, tyreLevel, axleLevel)
    for _, wheel in ipairs(group.wheels) do
        local isSet = wheel.tyre ~= nil and tyreLevel ~= VehicleProfiles.ORIGINAL
        wheel.tyreLevel = isSet and math.min(tyreLevel, wheel.tyre.numLevels) or nil
    end

    local factor = ProfileTuning.AXLE_FACTORS[axleLevel]
    for jointDesc, original in pairs(group.joints) do
        ProfileTuning.applyJoint(vehicle, jointDesc, original.spring * factor, original.damping * math.sqrt(factor))
    end
end

-- The game firms up some of these springs for attached weight and starts from the same two fields.
local function getGameFactors(vehicle, jointDesc)
    local control = vehicle.spec_attacherJointsCompControl
    local data = control ~= nil and control.dependentComponentJointData ~= nil
        and control.dependentComponentJointData["dependentComponentJoint_" .. getName(jointDesc.jointNode)] or nil
    if data ~= nil then
        return data.curTransSpringFactor, data.curTransDampingFactor
    end
    return 1, 1
end

function ProfileTuning.applyJoint(vehicle, jointDesc, spring, damping)
    if jointDesc.transLimitSpring[2] == spring and jointDesc.transLimitDamping[2] == damping then
        return
    end

    jointDesc.transLimitSpring[2], jointDesc.transLimitDamping[2] = spring, damping
    if (jointDesc.jointIndex or 0) ~= 0 then
        local springFactor, dampingFactor = getGameFactors(vehicle, jointDesc)
        setJointTranslationLimitSpring(jointDesc.jointIndex, 1, spring * springFactor, damping * dampingFactor)
    end
end

-- The rate stays the same whatever the vehicle carries, so weight shows. Only a wheel about to rest on its
-- bump stop gets firmer, and never firmer than the original.
function ProfileTuning.getTyreFactor(wheel)
    local tyre = wheel.tyre
    local factor = tyre.factors[wheel.tyreLevel]
    if wheel.tireLoad ~= nil then
        local maxCompression = wheel.suspTravel * WheelTuning.MAX_STATIC_COMPRESSION
            + tyre.extensions[wheel.tyreLevel] + tyre.raises[wheel.tyreLevel]
        factor = math.max(factor, wheel.tireLoad * VehicleAnalysis.GRAVITY / (maxCompression * tyre.stiffness))
    end
    return math.min(factor, 1)
end

-- Spring and damping factor, the travel and the raise of the bump stop that belong to them. Firming up keeps the damping ratio.
function ProfileTuning.getTyreSuspension(wheel)
    local tyre, level = wheel.tyre, wheel.tyreLevel
    local factor = ProfileTuning.getTyreFactor(wheel)
    local damping = tyre.dampingFactors[level] * math.sqrt(factor / tyre.factors[level])
    return factor, damping, wheel.suspTravel + tyre.extensions[level], tyre.raises[level]
end
