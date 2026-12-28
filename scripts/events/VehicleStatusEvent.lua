--
-- VehicleStatusEvent
--
-- Client to server: the question which values a vehicle uses. Server to client: the answer, for the log.
-- Only the server knows them, because it alone calculates the wheels.
--
-- OGW
--

VehicleStatusEvent = {}

local VehicleStatusEvent_mt = Class(VehicleStatusEvent, Event)
InitEventClass(VehicleStatusEvent, "VehicleStatusEvent")

VehicleStatusEvent.SOURCE_STOCK = 0
VehicleStatusEvent.SOURCE_SERVER = 1
VehicleStatusEvent.SOURCE_PERSONAL = 2
VehicleStatusEvent.SOURCE_VEHICLE = 3
VehicleStatusEvent.SOURCE_NAMES = {
    [0] = "stock values", "server values", "values of the driver", "own values for this vehicle",
}

VehicleStatusEvent.WHEEL_BITS = 6
VehicleStatusEvent.WHEEL_FIELDS = { "friction", "traction", "lateral", "spring", "slip" }

function VehicleStatusEvent.emptyNew()
    return Event.new(VehicleStatusEvent_mt)
end

function VehicleStatusEvent.newRequest(vehicle)
    local self = VehicleStatusEvent.emptyNew()
    self.vehicle = vehicle
    return self
end

function VehicleStatusEvent.newAnswer(vehicle)
    local self = VehicleStatusEvent.newRequest(vehicle)
    self.status = VehicleStatusEvent.collect(vehicle)
    return self
end


function VehicleStatusEvent.collect(vehicle)
    local spec = DrivingFeelVehicle.getSpec(vehicle)

    local source = VehicleStatusEvent.SOURCE_PERSONAL
    if spec.profile ~= nil then
        source = VehicleStatusEvent.SOURCE_VEHICLE
    elseif spec.values == SettingPresets.STOCK_VALUES then
        source = VehicleStatusEvent.SOURCE_STOCK
    elseif spec.values == DrivingFeelSettings.server then
        source = VehicleStatusEvent.SOURCE_SERVER
    end

    local status = {
        source = source,
        preset = source == VehicleStatusEvent.SOURCE_STOCK and SettingPresets.STOCK or spec.values.preset,
        pull = DriveTuning.getPull(spec.motor),
        wheels = {},
    }
    for i = 1, math.min(#spec.wheels, 2 ^ VehicleStatusEvent.WHEEL_BITS - 1) do
        local wheel = spec.wheels[i]
        status.wheels[i] = {
            isDriven = wheel.isDriven,
            friction = wheel.physics.frictionScale / wheel.frictionScale,
            traction = wheel.tractionFactor,
            lateral = wheel.lateralFactor,
            spring = wheel.appliedSpring or 1,
            slip = wheel.physics.netInfo.slip,
        }
    end
    return status
end

function VehicleStatusEvent.print(vehicle, status)
    Logging.info("%s%s: %s, preset %s, pull %d %%", DrivingFeel.LOG_PREFIX, vehicle:getName(),
        VehicleStatusEvent.SOURCE_NAMES[status.source], SettingPresets.NAMES[status.preset],
        math.floor(status.pull * 100 + 0.5))

    for i, wheel in ipairs(status.wheels) do
        Logging.info("%s  wheel %d%s: friction %.2f, traction %.2f, lateral %.2f, spring %.2f, slip %d %%",
            DrivingFeel.LOG_PREFIX, i, wheel.isDriven and " (driven)" or "", wheel.friction, wheel.traction,
            wheel.lateral, wheel.spring, math.floor(wheel.slip * 100 + 0.5))
    end
end


function VehicleStatusEvent:writeStream(streamId, connection)
    NetworkUtil.writeNodeObject(streamId, self.vehicle)

    local status = self.status
    if streamWriteBool(streamId, status ~= nil) then
        streamWriteUIntN(streamId, status.source, 2)
        streamWriteUIntN(streamId, status.preset, 3)
        streamWriteFloat32(streamId, status.pull)
        streamWriteUIntN(streamId, #status.wheels, VehicleStatusEvent.WHEEL_BITS)
        for _, wheel in ipairs(status.wheels) do
            streamWriteBool(streamId, wheel.isDriven)
            for _, field in ipairs(VehicleStatusEvent.WHEEL_FIELDS) do
                streamWriteFloat32(streamId, wheel[field])
            end
        end
    end
end

function VehicleStatusEvent:readStream(streamId, connection)
    self.vehicle = NetworkUtil.readNodeObject(streamId)

    if streamReadBool(streamId) then
        local status = { wheels = {} }
        status.source = streamReadUIntN(streamId, 2)
        status.preset = streamReadUIntN(streamId, 3)
        status.pull = streamReadFloat32(streamId)
        for i = 1, streamReadUIntN(streamId, VehicleStatusEvent.WHEEL_BITS) do
            local wheel = { isDriven = streamReadBool(streamId) }
            for _, field in ipairs(VehicleStatusEvent.WHEEL_FIELDS) do
                wheel[field] = streamReadFloat32(streamId)
            end
            status.wheels[i] = wheel
        end
        self.status = status
    end

    self:run(connection)
end

function VehicleStatusEvent:run(connection)
    local vehicle = self.vehicle
    if vehicle == nil or not vehicle:getIsSynchronized() then
        return
    end

    if connection:getIsServer() then
        if self.status ~= nil then
            VehicleStatusEvent.print(vehicle, self.status)
        end
        return
    end

    local spec = DrivingFeelVehicle.getSpec(vehicle)
    if spec ~= nil and spec.isReady then
        connection:sendEvent(VehicleStatusEvent.newAnswer(vehicle))
    end
end
