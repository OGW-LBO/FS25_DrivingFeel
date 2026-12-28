--
-- VehicleInfoEvent
--
-- What can be set on a vehicle and how it stands on its wheels. The menu asks, the server looks and
-- answers. Only the server knows the springs and loads.
--
-- OGW
--

VehicleInfoEvent = {}

local VehicleInfoEvent_mt = Class(VehicleInfoEvent, Event)
InitEventClass(VehicleInfoEvent, "VehicleInfoEvent")

VehicleInfoEvent.GROUPS = { "front", "rear" }
VehicleInfoEvent.LEVEL_BITS = 3

function VehicleInfoEvent.emptyNew()
    return Event.new(VehicleInfoEvent_mt)
end

function VehicleInfoEvent.newRequest(vehicle)
    local self = VehicleInfoEvent.emptyNew()
    self.vehicle = vehicle
    return self
end

function VehicleInfoEvent.newAnswer(vehicle)
    local self = VehicleInfoEvent.newRequest(vehicle)
    self.info = VehicleInfoEvent.collect(vehicle)
    return self
end


-- load in t, compression in m. The extension is travel added below the original one, it does not lower the
-- vehicle.
local function measureGroup(group)
    local load, compression, extension = 0, 0, 0
    for _, wheel in ipairs(group.wheels) do
        local physics = wheel.physics
        load = load + physics:getTireLoad()
        compression = compression + math.max(physics.suspTravel - physics.netInfo.suspensionLength, 0)
        extension = extension + physics.suspTravel - wheel.suspTravel
    end
    if #group.wheels > 0 then
        compression = compression / #group.wheels
        extension = extension / #group.wheels
    end
    return {
        hasTyre = group.hasTyre,
        numTyreLevels = group.numTyreLevels,
        hasAxle = group.hasAxle,
        load = math.max(load, 0),
        compression = compression,
        extension = extension,
    }
end

function VehicleInfoEvent.collect(vehicle)
    local spec = DrivingFeelVehicle.getSpec(vehicle)
    local analysis = VehicleAnalysis.get(vehicle, spec)
    return {
        hasCoupling = CouplingTuning.getHasSpring(vehicle, spec),
        hasHydraulics = analysis.hasHydraulics,
        isSingleAxle = analysis.isSingleAxle,
        wheelbase = analysis.wheelbase,
        front = measureGroup(analysis.front),
        rear = measureGroup(analysis.rear),
    }
end


function VehicleInfoEvent:writeStream(streamId, connection)
    NetworkUtil.writeNodeObject(streamId, self.vehicle)

    local info = self.info
    if streamWriteBool(streamId, info ~= nil) then
        streamWriteBool(streamId, info.hasCoupling)
        streamWriteBool(streamId, info.hasHydraulics)
        streamWriteBool(streamId, info.isSingleAxle)
        streamWriteFloat32(streamId, info.wheelbase)
        for _, name in ipairs(VehicleInfoEvent.GROUPS) do
            local group = info[name]
            streamWriteBool(streamId, group.hasTyre)
            streamWriteUIntN(streamId, group.numTyreLevels, VehicleInfoEvent.LEVEL_BITS)
            streamWriteBool(streamId, group.hasAxle)
            streamWriteFloat32(streamId, group.load)
            streamWriteFloat32(streamId, group.compression)
            streamWriteFloat32(streamId, group.extension)
        end
    end
end

function VehicleInfoEvent:readStream(streamId, connection)
    self.vehicle = NetworkUtil.readNodeObject(streamId)

    if streamReadBool(streamId) then
        local info = {}
        info.hasCoupling = streamReadBool(streamId)
        info.hasHydraulics = streamReadBool(streamId)
        info.isSingleAxle = streamReadBool(streamId)
        info.wheelbase = streamReadFloat32(streamId)
        for _, name in ipairs(VehicleInfoEvent.GROUPS) do
            local group = {}
            group.hasTyre = streamReadBool(streamId)
            group.numTyreLevels = streamReadUIntN(streamId, VehicleInfoEvent.LEVEL_BITS)
            group.hasAxle = streamReadBool(streamId)
            group.load = streamReadFloat32(streamId)
            group.compression = streamReadFloat32(streamId)
            group.extension = streamReadFloat32(streamId)
            info[name] = group
        end
        self.info = info
    end

    self:run(connection)
end

function VehicleInfoEvent:run(connection)
    local vehicle = self.vehicle
    if vehicle == nil or not vehicle:getIsSynchronized() then
        return
    end

    if connection:getIsServer() then
        if self.info ~= nil and DrivingFeel.settingsPage ~= nil then
            DrivingFeel.settingsPage.vehicleRows:onInfo(vehicle, self.info)
        end
        return
    end

    local spec = DrivingFeelVehicle.getSpec(vehicle)
    if spec ~= nil and spec.isReady then
        connection:sendEvent(VehicleInfoEvent.newAnswer(vehicle))
    end
end
