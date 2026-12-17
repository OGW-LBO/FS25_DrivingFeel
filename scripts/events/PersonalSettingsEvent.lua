--
-- PersonalSettingsEvent
--
-- Client to server: the personal values of a player. The server takes the user from the connection, so
-- nobody can change the values of someone else.
--
-- OGW
--

PersonalSettingsEvent = {}

local PersonalSettingsEvent_mt = Class(PersonalSettingsEvent, Event)
InitEventClass(PersonalSettingsEvent, "PersonalSettingsEvent")

function PersonalSettingsEvent.emptyNew()
    return Event.new(PersonalSettingsEvent_mt)
end

function PersonalSettingsEvent.new(values)
    local self = PersonalSettingsEvent.emptyNew()
    self.values = values
    return self
end

function PersonalSettingsEvent:writeStream(streamId, connection)
    for _, definition in ipairs(SettingDefinitions.LIST) do
        if not definition.isServerOnly then
            ServerSettingsEvent.writeValue(streamId, definition, self.values[definition.id])
        end
    end
end

function PersonalSettingsEvent:readStream(streamId, connection)
    self.values = {}
    for _, definition in ipairs(SettingDefinitions.LIST) do
        if not definition.isServerOnly then
            local value = ServerSettingsEvent.readValue(streamId, definition)
            if value == nil then
                value = definition.neutral
            end
            self.values[definition.id] = value
        end
    end

    self:run(connection)
end

function PersonalSettingsEvent:run(connection)
    if connection:getIsServer() then
        return
    end

    local userId = g_currentMission.userManager:getUserIdByConnection(connection)
    if userId ~= nil and userId ~= 0 then
        DrivingFeelSettings.setPlayerValues(userId, self.values)
    end
end
