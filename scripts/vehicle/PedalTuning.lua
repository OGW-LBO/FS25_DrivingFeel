--
-- PedalTuning
--
-- All ramps of the accelerator and brake pedal depend linearly on the time step, so scaling the step
-- stretches all of them evenly.
--
-- OGW
--

PedalTuning = {}

function PedalTuning.getSmoothedPedals(vehicle, superFunc, acceleratorPedal, brakePedal, dt)
    local spec = DrivingFeelVehicle.getSpec(vehicle)
    if spec ~= nil and spec.isReady then
        dt = dt * spec.values.pedalResponse
    end
    return superFunc(vehicle, acceleratorPedal, brakePedal, dt)
end

WheelsUtil.getSmoothedAcceleratorAndBrakePedals = Utils.overwrittenFunction(
    WheelsUtil.getSmoothedAcceleratorAndBrakePedals, PedalTuning.getSmoothedPedals)
