--
-- AutopilotMonitor
--
-- Tells whether a vehicle drives by itself. Helpers of the game report it. Traffic and followers of other
-- mods do not, but they all steer through AIVehicleUtil.
--
-- OGW
--

AutopilotMonitor = {}

-- ms without a steering command until the vehicle counts as parked
AutopilotMonitor.HOLD_TIME = 1000

function AutopilotMonitor.onDrive(vehicle)
    vehicle.drivingFeelAutopilotTime = g_time
end

function AutopilotMonitor.getIsAutomated(rootVehicle)
    if rootVehicle:getIsAIActive() then
        return true
    end

    local lastTime = rootVehicle.drivingFeelAutopilotTime
    if lastTime == nil or g_time - lastTime > AutopilotMonitor.HOLD_TIME then
        return false
    end
    return rootVehicle.spec_enterable == nil or not rootVehicle.spec_enterable.isControlled
end

for _, name in ipairs({ "driveToPoint", "driveAlongCurvature", "driveInDirection" }) do
    AIVehicleUtil[name] = Utils.prependedFunction(AIVehicleUtil[name], AutopilotMonitor.onDrive)
end
