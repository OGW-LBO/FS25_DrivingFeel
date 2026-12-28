--
-- CouplingTuning
--
-- Stiffness of the joint between a vehicle and what it pulls or carries. Only joints whose author gave them
-- a spring or a damper react, a rigid joint has nothing to scale.
--
-- OGW
--

CouplingTuning = {}

local KEYS = { trailer = "trailerCoupling", implement = "implementCoupling" }

local function getJoint(vehicle)
    if vehicle.getAttacherVehicle == nil then
        return nil
    end

    local attacherVehicle = vehicle:getAttacherVehicle()
    local implement = attacherVehicle ~= nil and attacherVehicle:getImplementByObject(vehicle) or nil
    if implement == nil then
        return nil
    end

    local jointDesc = attacherVehicle.spec_attacherJoints.attacherJoints[implement.jointDescIndex]
    local inputJoint = vehicle.spec_attachable.inputAttacherJoints[implement.inputJointDescIndex]
    if jointDesc == nil or inputJoint == nil or (jointDesc.jointIndex or 0) == 0 then
        return nil
    end
    return jointDesc, inputJoint
end

function CouplingTuning.getHasSpring(vehicle, spec)
    local jointDesc, inputJoint = getJoint(vehicle)
    if KEYS[spec.class] == nil or jointDesc == nil then
        return false
    end

    for axis = 1, 3 do
        if math.max(jointDesc.rotLimitSpring[axis], inputJoint.rotLimitSpring[axis],
                jointDesc.transLimitSpring[axis], inputJoint.transLimitSpring[axis]) > 0 then
            return true
        end
    end
    return false
end

function CouplingTuning.apply(vehicle, spec)
    local key = KEYS[spec.class]
    local jointDesc, inputJoint = getJoint(vehicle)
    if key == nil or jointDesc == nil then
        spec.couplingJointIndex = nil
        return
    end

    local factor = spec.values[key]
    if jointDesc.jointIndex ~= spec.couplingJointIndex then
        -- AttacherJoints has just created this joint with the stock values
        spec.couplingJointIndex = jointDesc.jointIndex
        spec.couplingFactor = 1
    end
    if factor == spec.couplingFactor then
        return
    end
    spec.couplingFactor = factor

    -- the same combination of both sides as in AttacherJoints:createAttachmentJoint
    for axis = 1, 3 do
        local spring = math.max(jointDesc.rotLimitSpring[axis], inputJoint.rotLimitSpring[axis])
        local damping = math.max(jointDesc.rotLimitDamping[axis], inputJoint.rotLimitDamping[axis])
        if spring > 0 then
            setJointRotationLimitSpring(jointDesc.jointIndex, axis - 1, spring * factor, damping * factor)
        end

        spring = math.max(jointDesc.transLimitSpring[axis], inputJoint.transLimitSpring[axis])
        damping = math.max(jointDesc.transLimitDamping[axis], inputJoint.transLimitDamping[axis])
        if spring > 0 then
            setJointTranslationLimitSpring(jointDesc.jointIndex, axis - 1, spring * factor, damping * factor)
        end
    end
end

-- Attaching, hard points and a reset of the vehicle create the joint again.
function CouplingTuning.checkJoint(vehicle, spec)
    if KEYS[spec.class] == nil then
        return
    end

    local jointDesc = getJoint(vehicle)
    local jointIndex = jointDesc ~= nil and jointDesc.jointIndex or nil
    if jointIndex ~= spec.couplingJointIndex then
        CouplingTuning.apply(vehicle, spec)
    end
end
