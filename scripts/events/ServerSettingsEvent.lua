--
-- ServerSettingsEvent
--
-- Client to server: a request for the values, a single change or a topic. Server to client: all values.
--
-- OGW
--

ServerSettingsEvent = {}

local ServerSettingsEvent_mt = Class(ServerSettingsEvent, Event)
InitEventClass(ServerSettingsEvent, "ServerSettingsEvent")

ServerSettingsEvent.TYPE_REQUEST = 0
ServerSettingsEvent.TYPE_CHANGE = 1
ServerSettingsEvent.TYPE_SNAPSHOT = 2
ServerSettingsEvent.TYPE_TOPIC = 3

ServerSettingsEvent.TOPIC_BITS = 3
ServerSettingsEvent.LEVEL_BITS = 3

function ServerSettingsEvent.emptyNew()
    return Event.new(ServerSettingsEvent_mt)
end

function ServerSettingsEvent.newRequest()
    local self = ServerSettingsEvent.emptyNew()
    self.type = ServerSettingsEvent.TYPE_REQUEST
    return self
end

function ServerSettingsEvent.newChange(definition, value)
    local self = ServerSettingsEvent.emptyNew()
    self.type = ServerSettingsEvent.TYPE_CHANGE
    self.definition = definition
    self.value = value
    return self
end

function ServerSettingsEvent.newTopic(topic, level)
    local self = ServerSettingsEvent.emptyNew()
    self.type = ServerSettingsEvent.TYPE_TOPIC
    self.topic = topic
    self.level = level
    return self
end

function ServerSettingsEvent.newSnapshot()
    local self = ServerSettingsEvent.emptyNew()
    self.type = ServerSettingsEvent.TYPE_SNAPSHOT
    self.values = DrivingFeelSettings.server
    return self
end

function ServerSettingsEvent.writeValue(streamId, definition, value)
    if definition.kind == SettingDefinitions.KIND_BOOL then
        streamWriteBool(streamId, value)
    else
        streamWriteFloat32(streamId, value)
    end
end

function ServerSettingsEvent.readValue(streamId, definition)
    if definition.kind == SettingDefinitions.KIND_BOOL then
        return streamReadBool(streamId)
    end
    return SettingDefinitions.sanitize(definition, streamReadFloat32(streamId))
end

function ServerSettingsEvent:writeStream(streamId, connection)
    streamWriteUIntN(streamId, self.type, 2)

    if self.type == ServerSettingsEvent.TYPE_CHANGE then
        streamWriteUIntN(streamId, self.definition.index, 8)
        ServerSettingsEvent.writeValue(streamId, self.definition, self.value)
    elseif self.type == ServerSettingsEvent.TYPE_SNAPSHOT then
        for _, definition in ipairs(SettingDefinitions.LIST) do
            ServerSettingsEvent.writeValue(streamId, definition, self.values[definition.id])
        end
    elseif self.type == ServerSettingsEvent.TYPE_TOPIC then
        streamWriteUIntN(streamId, self.topic.index, ServerSettingsEvent.TOPIC_BITS)
        streamWriteUIntN(streamId, self.level, ServerSettingsEvent.LEVEL_BITS)
    end
end

function ServerSettingsEvent:readStream(streamId, connection)
    self.type = streamReadUIntN(streamId, 2)

    if self.type == ServerSettingsEvent.TYPE_CHANGE then
        self.definition = SettingDefinitions.LIST[streamReadUIntN(streamId, 8)]
        if self.definition ~= nil then
            self.value = ServerSettingsEvent.readValue(streamId, self.definition)
        end
    elseif self.type == ServerSettingsEvent.TYPE_SNAPSHOT then
        self.values = {}
        for _, definition in ipairs(SettingDefinitions.LIST) do
            self.values[definition.id] = ServerSettingsEvent.readValue(streamId, definition)
        end
    elseif self.type == ServerSettingsEvent.TYPE_TOPIC then
        self.topic = SettingTopics.LIST[streamReadUIntN(streamId, ServerSettingsEvent.TOPIC_BITS)]
        self.level = streamReadUIntN(streamId, ServerSettingsEvent.LEVEL_BITS)
    end

    self:run(connection)
end

function ServerSettingsEvent:run(connection)
    if connection:getIsServer() then
        if self.type == ServerSettingsEvent.TYPE_SNAPSHOT then
            for id, value in pairs(self.values) do
                DrivingFeelSettings.server[id] = value
            end
            CabSuspension.applyToAll()
            DrivingFeel.refreshMenu()
        end
    elseif self.type == ServerSettingsEvent.TYPE_REQUEST then
        connection:sendEvent(ServerSettingsEvent.newSnapshot())
    elseif self.type == ServerSettingsEvent.TYPE_CHANGE then
        self:answerChange(connection, self:applyChange(connection))
    elseif self.type == ServerSettingsEvent.TYPE_TOPIC then
        self:answerChange(connection, self:applyTopic(connection))
    end
end

local function getIsAdmin(connection)
    local user = g_currentMission.userManager:getUserByConnection(connection)
    return user ~= nil and user:getIsMasterUser()
end

function ServerSettingsEvent:applyChange(connection)
    return getIsAdmin(connection) and self.definition ~= nil and self.value ~= nil
        and DrivingFeelSettings.changeOnServer(self.definition, self.value)
end

function ServerSettingsEvent:applyTopic(connection)
    if not getIsAdmin(connection) or self.topic == nil or self.topic.presets[self.level] == nil then
        return false
    end
    DrivingFeelSettings.changeTopicOnServer(self.topic, self.level)
    return true
end

function ServerSettingsEvent:answerChange(connection, hasChanged)
    if hasChanged then
        DrivingFeel.refreshMenu()
    else
        -- puts the menu of the sender back to what really applies
        connection:sendEvent(ServerSettingsEvent.newSnapshot())
    end
end
