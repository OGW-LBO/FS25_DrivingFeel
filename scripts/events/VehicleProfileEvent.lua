--
-- VehicleProfileEvent
--
-- Client to server: vehicle profiles of a player, all of them after joining and one at a time after a
-- change. The server takes the user from the connection, so nobody can change the values of someone else.
--
-- OGW
--

VehicleProfileEvent = {}

local VehicleProfileEvent_mt = Class(VehicleProfileEvent, Event)
InitEventClass(VehicleProfileEvent, "VehicleProfileEvent")

VehicleProfileEvent.COUNT_BITS = 6
VehicleProfileEvent.MAX_ENTRIES = 2 ^ VehicleProfileEvent.COUNT_BITS - 1
VehicleProfileEvent.LEVEL_BITS = 3

function VehicleProfileEvent.emptyNew()
    return Event.new(VehicleProfileEvent_mt)
end

function VehicleProfileEvent.new(entries)
    local self = VehicleProfileEvent.emptyNew()
    self.entries = entries
    return self
end

function VehicleProfileEvent:writeStream(streamId, connection)
    streamWriteUIntN(streamId, #self.entries, VehicleProfileEvent.COUNT_BITS)
    for _, entry in ipairs(self.entries) do
        streamWriteString(streamId, entry.fileName)
        for _, control in ipairs(VehicleProfiles.CONTROLS) do
            streamWriteUIntN(streamId, entry.profile[control.id] - 1, VehicleProfileEvent.LEVEL_BITS)
        end
    end
end

-- The bits hold more than there are levels, anything else counts as original.
function VehicleProfileEvent:readStream(streamId, connection)
    self.entries = {}
    for i = 1, streamReadUIntN(streamId, VehicleProfileEvent.COUNT_BITS) do
        local entry = { fileName = streamReadString(streamId), profile = {} }
        for _, control in ipairs(VehicleProfiles.CONTROLS) do
            local level = streamReadUIntN(streamId, VehicleProfileEvent.LEVEL_BITS) + 1
            local isValid = VehicleProfiles.getIsValidLevel(control, level)
            entry.profile[control.id] = isValid and level or VehicleProfiles.ORIGINAL
        end
        self.entries[i] = entry
    end

    self:run(connection)
end

function VehicleProfileEvent:run(connection)
    if connection:getIsServer() then
        return
    end

    local userId = g_currentMission.userManager:getUserIdByConnection(connection)
    if userId ~= nil and userId ~= 0 then
        VehicleProfiles.setOfPlayer(userId, self.entries)
    end
end
