--
-- TyrePressureEvent
--
-- Server to client: the pressure step of a vehicle, for the look of its tyres and for the menu.
--
-- OGW
--

TyrePressureEvent = {}

local TyrePressureEvent_mt = Class(TyrePressureEvent, Event)
InitEventClass(TyrePressureEvent, "TyrePressureEvent")

TyrePressureEvent.STEP_BITS = 5
TyrePressureEvent.TARGET_BITS = 2

local TARGETS = { -1, 1 }

function TyrePressureEvent.emptyNew()
    return Event.new(TyrePressureEvent_mt)
end

function TyrePressureEvent.new(vehicle, step, target)
    local self = TyrePressureEvent.emptyNew()
    self.vehicle = vehicle
    self.step = step
    self.target = target
    return self
end

-- 0 stands for the original and for no target.
function TyrePressureEvent.writeState(streamId, step, target)
    local value = step ~= nil and step + TyrePressure.NUM_STEPS + 1 or 0
    streamWriteUIntN(streamId, value, TyrePressureEvent.STEP_BITS)
    streamWriteUIntN(streamId, target ~= nil and (target < 0 and 1 or 2) or 0, TyrePressureEvent.TARGET_BITS)
end

function TyrePressureEvent.readState(streamId)
    local value = streamReadUIntN(streamId, TyrePressureEvent.STEP_BITS)
    local target = TARGETS[streamReadUIntN(streamId, TyrePressureEvent.TARGET_BITS)]
    if value == 0 then
        return nil, nil
    end
    return math.min(value - TyrePressure.NUM_STEPS - 1, TyrePressure.NUM_STEPS), target
end

function TyrePressureEvent:writeStream(streamId, connection)
    NetworkUtil.writeNodeObject(streamId, self.vehicle)
    TyrePressureEvent.writeState(streamId, self.step, self.target)
end

function TyrePressureEvent:readStream(streamId, connection)
    self.vehicle = NetworkUtil.readNodeObject(streamId)
    self.step, self.target = TyrePressureEvent.readState(streamId)
    self:run(connection)
end

function TyrePressureEvent:run(connection)
    local vehicle = self.vehicle
    if not connection:getIsServer() or vehicle == nil or not vehicle:getIsSynchronized() then
        return
    end

    local spec = DrivingFeelVehicle.getSpec(vehicle)
    if spec ~= nil and spec.pressure ~= nil then
        local hasNewTarget = self.target ~= spec.pressure.target
        spec.pressure.target = self.target
        TyrePressure.setStep(vehicle, spec.pressure, self.step)
        if hasNewTarget then
            PressureKey.onTargetChanged(vehicle, spec.pressure)
        end
    end
end
