--
-- TyreVisuals
--
-- Shows the tyre pressure at the tyres. Only the look changes, the wheel shapes know nothing about it. The
-- pressure arrives in steps, the look follows them smoothly on every computer that shows the vehicle.
--
-- OGW
--

TyreVisuals = {}

-- Bulge at field pressure as a share of the largest deformation the game gives this tyre, at most in m.
TyreVisuals.FIELD_SHARE = 1.4
TyreVisuals.MAX_FIELD_BULGE = 0.125

-- Share of the original bulge that is gone at road pressure.
TyreVisuals.ROAD_SHARE = 0.4

-- Time in which most of a step is shown, in ms. Below the smallest rest the look snaps to the step.
TyreVisuals.SMOOTH_TIME = 400
TyreVisuals.MIN_REST = 0.002


-- All tyres of a wheel stand on the same ground, so they share the same change.
local function getWheelTyres(wheel)
    local tyres = {}
    local maxDeformation, minBulge, maxBulge = math.huge, math.huge, 0
    for _, visualWheel in ipairs(wheel.visualWheels or {}) do
        for _, part in ipairs(visualWheel.visualParts) do
            if (part.maxDeformation or 0) > 0 and part.initialDeformation ~= nil then
                table.insert(tyres, {
                    part = part,
                    initialDeformation = part.initialDeformation,
                    maxDeformation = part.maxDeformation,
                })
                maxDeformation = math.min(maxDeformation, part.maxDeformation)
                minBulge = math.min(minBulge, part.initialDeformation)
                maxBulge = math.max(maxBulge, part.initialDeformation)
            end
        end
    end

    local fieldBulge = math.min(maxDeformation * TyreVisuals.FIELD_SHARE, TyreVisuals.MAX_FIELD_BULGE)
    for _, tyre in ipairs(tyres) do
        tyre.fieldChange = math.max(fieldBulge - maxBulge, 0)
        tyre.roadChange = -minBulge * TyreVisuals.ROAD_SHARE
    end
    return tyres
end

-- The largest deformation moves along at field pressure, so a flat tyre still gives way on a bump.
local function show(pressure, state)
    pressure.visualState = state
    for _, tyre in ipairs(pressure.tyres) do
        local change = state < 0 and -state * tyre.fieldChange or state * tyre.roadChange
        tyre.part.initialDeformation = tyre.initialDeformation + change
        tyre.part.maxDeformation = tyre.maxDeformation + math.max(change, 0)
    end
end

local function getTargetState(pressure)
    return (pressure.step or 0) / TyrePressure.NUM_STEPS
end


-- Without a transition, for vehicles that have just been loaded or received.
function TyreVisuals.showNow(pressure)
    show(pressure, getTargetState(pressure))
end

function TyreVisuals.initialize(vehicle, pressure)
    pressure.tyres = {}
    if g_dedicatedServer == nil then
        for _, wheel in ipairs(vehicle.spec_wheels.wheels) do
            for _, tyre in ipairs(getWheelTyres(wheel)) do
                table.insert(pressure.tyres, tyre)
            end
        end
    end
    TyreVisuals.showNow(pressure)
end

-- Keeps the vehicle awake until the look has reached the step, also when it is parked.
function TyreVisuals.update(vehicle, pressure, dt)
    if pressure == nil or #pressure.tyres == 0 then
        return
    end

    local target = getTargetState(pressure)
    local state = pressure.visualState
    if state == target then
        return
    end

    state = target + (state - target) * math.exp(-dt / TyreVisuals.SMOOTH_TIME)
    if math.abs(state - target) < TyreVisuals.MIN_REST then
        state = target
    end
    show(pressure, state)
    vehicle:raiseActive()
end
