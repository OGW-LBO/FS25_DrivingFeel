--
-- HydraulicTuning
--
-- Ramp-up time for arms, cylinders and flaps on the server. Cylindered knows an acceleration per moving
-- tool, but hardly any vehicle uses it. Where the author did, it stays.
--
-- OGW
--

HydraulicTuning = {}

local FIELDS = {
    { speed = "rotSpeed",   acceleration = "rotAcceleration" },
    { speed = "transSpeed", acceleration = "transAcceleration" },
    { speed = "animSpeed",  acceleration = "animAcceleration" },
}

function HydraulicTuning.initialize(vehicle, spec)
    spec.movingTools = {}
    if vehicle.spec_cylindered == nil then
        return
    end

    for _, tool in ipairs(vehicle.spec_cylindered.movingTools) do
        for _, field in ipairs(FIELDS) do
            local speed = tool[field.speed]
            if speed ~= nil and speed ~= 0 and tool[field.acceleration] == nil then
                table.insert(spec.movingTools, { tool = tool, field = field.acceleration, speed = math.abs(speed) })
            end
        end
    end
end

-- Speeds are per millisecond. Without an acceleration the tool starts and stops at once, which is what a
-- helper needs to stop exactly at its working position.
function HydraulicTuning.apply(vehicle, spec)
    local rampUpTime = spec.values.hydraulicRampUp * 1000
    if rampUpTime == (spec.appliedRampUpTime or 0) then
        return
    end
    spec.appliedRampUpTime = rampUpTime

    for _, entry in ipairs(spec.movingTools) do
        entry.tool[entry.field] = rampUpTime > 0 and entry.speed / rampUpTime or nil
    end
end
