--
-- PressureSwitchEvent
--
-- Asks the server to switch the tyre pressure between field and road. Only the driver may do that.
--
-- OGW
--

PressureSwitchEvent = {}

local PressureSwitchEvent_mt = Class(PressureSwitchEvent, Event)
InitEventClass(PressureSwitchEvent, "PressureSwitchEvent")

function PressureSwitchEvent.emptyNew()
    return Event.new(PressureSwitchEvent_mt)
end

function PressureSwitchEvent.new(vehicle)
    local self = PressureSwitchEvent.emptyNew()
    self.vehicle = vehicle
    return self
end

function PressureSwitchEvent:writeStream(streamId, connection)
    NetworkUtil.writeNodeObject(streamId, self.vehicle)
end

function PressureSwitchEvent:readStream(streamId, connection)
    self.vehicle = NetworkUtil.readNodeObject(streamId)
    self:run(connection)
end

function PressureSwitchEvent:run(connection)
    local vehicle = self.vehicle
    if connection:getIsServer() or vehicle == nil or not vehicle:getIsSynchronized() then
        return
    end

    local spec = DrivingFeelVehicle.getSpec(vehicle)
    local userId = g_currentMission.userManager:getUserIdByConnection(connection)
    if spec ~= nil and spec.isReady and userId ~= nil and userId == DrivingFeelSettings.getDriver(vehicle) then
        TyrePressure.switch(vehicle, spec)
    end
end
