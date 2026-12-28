--
-- SimpleRows
--
-- The simple view of the settings page: one choice for the driving behaviour and one row per topic.
--
-- OGW
--

SimpleRows = {}

local SimpleRows_mt = Class(SimpleRows)

SimpleRows.PRESET_TEXTS = { "fg_opt_serie", "fg_opt_sanft", "fg_opt_deutlich", "fg_opt_realistisch" }
SimpleRows.LEVEL_TEXTS = { "fg_opt_serie", "fg_opt_light", "fg_opt_medium", "fg_opt_strong" }

SimpleRows.LIKE_SERVER = -1

function SimpleRows.new(page)
    local self = setmetatable({}, SimpleRows_mt)
    self.page = page
    self.topicRows = {}

    self.presetRow = page:createRow("simplePreset", function(_, state)
        self:onPresetChanged(state)
    end)
    self.presetRow.title:setText(g_i18n:getText("fg_ui_behaviour"))

    for _, topic in ipairs(SettingTopics.LIST) do
        local row = page:createRow("topic_" .. topic.id, function(_, state)
            if state <= SettingTopics.NUM_LEVELS then
                DrivingFeelSettings.changeTopic(page.scope, topic, state)
            end
            page:updateRows()
        end)
        row.topic = topic
        row.title:setText(g_i18n:getText(topic.label))
        row.tooltip:setText(g_i18n:getText(topic.tooltip))
        table.insert(self.topicRows, row)
    end
    return self
end

function SimpleRows:onPresetChanged(state)
    local preset = self.presets[state]
    local scope = self.page.scope

    if preset == SimpleRows.LIKE_SERVER then
        DrivingFeelSettings.change(scope, SettingDefinitions.BY_ID.active, false)
    elseif preset ~= SettingPresets.CUSTOM then
        DrivingFeelSettings.change(scope, SettingDefinitions.BY_ID.preset, preset)
        if not DrivingFeelSettings.getValues(scope).active then
            DrivingFeelSettings.change(scope, SettingDefinitions.BY_ID.active, true)
        end
    end
    self.page:updateRows()
end

-- "Custom" is only offered while it applies, nobody could choose it.
function SimpleRows:updatePresetRow(preset, isPersonal)
    local texts = {}
    self.presets = {}

    if isPersonal then
        table.insert(self.presets, SimpleRows.LIKE_SERVER)
        table.insert(texts, g_i18n:getText("fg_opt_likeServer"))
    end
    for index, text in ipairs(SimpleRows.PRESET_TEXTS) do
        table.insert(self.presets, index)
        table.insert(texts, g_i18n:getText(text))
    end
    if preset == SettingPresets.CUSTOM then
        table.insert(self.presets, SettingPresets.CUSTOM)
        table.insert(texts, g_i18n:getText("fg_opt_eigene"))
    end

    self.presetRow.option:setTexts(texts)
    for state, value in ipairs(self.presets) do
        if value == preset then
            self.presetRow.option:setState(state)
        end
    end
end

local PRESET_TOOLTIPS = {
    [SimpleRows.LIKE_SERVER] = "fg_ui_behaviour_server",
    [SettingPresets.CUSTOM] = "fg_ui_behaviour_custom",
    [SettingPresets.STOCK] = "fg_ui_behaviour_stock",
    [SettingPresets.GENTLE] = "fg_ui_behaviour_gentle",
    [SettingPresets.NOTICEABLE] = "fg_ui_behaviour_noticeable",
    [SettingPresets.REALISTIC] = "fg_ui_behaviour_realistic",
}

-- Switched off means the server values for a player and the original vehicles for the server.
function SimpleRows:update(isVisible)
    local scope = self.page.scope
    local values = DrivingFeelSettings.getValues(scope)
    local isPersonal = scope == DrivingFeelSettings.SCOPE_PERSONAL
    local isLocked = self.page:getIsLocked()

    self.presetRow.box:setVisible(isVisible)
    for _, row in ipairs(self.topicRows) do
        row.box:setVisible(isVisible)
    end
    if not isVisible then
        return
    end

    local preset = values.preset
    if not values.active then
        preset = isPersonal and SimpleRows.LIKE_SERVER or SettingPresets.STOCK
    end
    self:updatePresetRow(preset, isPersonal)
    local hasEffect = DrivingFeelSettings.getHasEffect(scope)
    self.presetRow.tooltip:setText(g_i18n:getText(hasEffect and PRESET_TOOLTIPS[preset]
        or SettingsPage.getOffTooltip()))
    self.presetRow.option:setDisabled(isLocked)

    local shownValues = values
    if not values.active then
        shownValues = isPersonal and DrivingFeelSettings.server.active and DrivingFeelSettings.server
            or SettingPresets.STOCK_VALUES
    end
    for _, row in ipairs(self.topicRows) do
        self:updateTopicRow(row, SettingTopics.getLevel(shownValues, row.topic))
        row.option:setDisabled(isLocked or not values.active)
    end
end

function SimpleRows:updateTopicRow(row, level)
    local texts = {}
    for _, text in ipairs(SimpleRows.LEVEL_TEXTS) do
        table.insert(texts, g_i18n:getText(text))
    end
    if level == nil then
        table.insert(texts, g_i18n:getText("fg_opt_eigene"))
    end

    row.option:setTexts(texts)
    row.option:setState(level or #texts)
end
