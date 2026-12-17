--
-- BodyTuning
--
-- Centre of mass, inertia and sway damping of the vehicle body on the server. The weight itself is never
-- changed, load, price and display depend on it.
--
-- OGW
--

BodyTuning = {}

-- Lighter components are axles, drawbars and flaps. They keep their values.
BodyTuning.MIN_MASS_SHARE = 0.3

BodyTuning.TOLERANCE = 0.0001

local KEYS = {}
for _, class in ipairs({ "vehicle", "trailer", "implement" }) do
    KEYS[class] = {
        massHeight = class .. "MassHeight",
        inertia = class .. "Inertia",
        drawbarLoad = class .. "DrawbarLoad",
        swayDamping = class .. "SwayDamping",
    }
end


function BodyTuning.initialize(vehicle, spec)
    spec.bodies = {}
    for _, component in ipairs(vehicle.components) do
        if component.isDynamic and component.defaultMass >= vehicle.defaultMass * BodyTuning.MIN_MASS_SHARE then
            table.insert(spec.bodies, {
                node = component.node,
                inertia = component.drivingFeelInertia or { 1, 1, 1 },
                angularDamping = getAngularDamping(component.node),
            })
        end
    end
end

-- z of the coupling in the space of the body, nil if the vehicle hangs on no drawbar at the moment
local function getCouplingZ(vehicle, spec, body)
    if not spec.isTowed or vehicle:getAttacherVehicle() == nil then
        return nil
    end

    local inputJoint = vehicle:getActiveInputAttacherJoint()
    if inputJoint == nil or inputJoint.node == nil then
        return nil
    end

    local _, _, z = localToLocal(inputJoint.node, body.node, 0, 0, 0)
    return z
end

function BodyTuning.apply(vehicle, spec)
    local values, keys = spec.values, KEYS[spec.class]

    for _, body in ipairs(spec.bodies) do
        BodyTuning.applyCentreOfMass(body, values[keys.massHeight],
            values[keys.drawbarLoad] or 0, getCouplingZ(vehicle, spec, body))
        BodyTuning.applyInertia(body, values[keys.inertia])
        BodyTuning.applySwayDamping(body, values[keys.swayDamping] or 0)
    end
end

local function getIsOwnCentre(body, x, y, z)
    return body.appliedX ~= nil
        and math.abs(x - body.appliedX) < BodyTuning.TOLERANCE
        and math.abs(y - body.appliedY) < BodyTuning.TOLERANCE
        and math.abs(z - body.appliedZ) < BodyTuning.TOLERANCE
end

-- Animations, object changes and wheel weights move the centre as well. Whatever is found there and was
-- not set from here is the new starting point.
function BodyTuning.applyCentreOfMass(body, height, drawbarLoad, couplingZ)
    local x, y, z = getCenterOfMass(body.node)
    if not getIsOwnCentre(body, x, y, z) then
        body.centreX, body.centreY, body.centreZ = x, y, z
    end

    local newY = body.centreY + height
    local newZ = body.centreZ
    if couplingZ ~= nil then
        newZ = newZ + (couplingZ - newZ) * drawbarLoad
    end

    if math.abs(newY - y) > BodyTuning.TOLERANCE or math.abs(newZ - z) > BodyTuning.TOLERANCE then
        setCenterOfMass(body.node, body.centreX, newY, newZ)
    end
    body.height, body.drawbarLoad, body.couplingZ = height, drawbarLoad, couplingZ
    body.appliedX, body.appliedY, body.appliedZ = body.centreX, newY, newZ
end

function BodyTuning.applyInertia(body, factor)
    if factor ~= (body.appliedInertia or 1) then
        setInertiaScale(body.node, body.inertia[1] * factor, body.inertia[2] * factor, body.inertia[3] * factor)
        body.appliedInertia = factor
    end
end

function BodyTuning.applySwayDamping(body, amount)
    if amount ~= (body.appliedSwayDamping or 0) then
        setAngularDamping(body.node, body.angularDamping + amount)
        body.appliedSwayDamping = amount
    end
end

function BodyTuning.checkExternalChange(spec)
    for _, body in ipairs(spec.bodies) do
        local isShifted = body.height ~= 0 or (body.drawbarLoad ~= 0 and body.couplingZ ~= nil)
        if isShifted and not getIsOwnCentre(body, getCenterOfMass(body.node)) then
            BodyTuning.applyCentreOfMass(body, body.height, body.drawbarLoad, body.couplingZ)
        end
    end
end
