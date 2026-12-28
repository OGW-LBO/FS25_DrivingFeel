--
-- SettingsPage
--
-- The rows of the settings page. The vehicle the player sits in comes first, then the general values: a
-- simple view with a few choices, and a switch at the end that shows all single values, sorted by area.
--
-- OGW
--

SettingsPage = {}

local SettingsPage_mt = Class(SettingsPage, FrameElement)

function SettingsPage.new()
    local self = FrameElement.new(nil, SettingsPage_mt)
    self.scope = DrivingFeelSettings.SCOPE_SERVER
    self.isScopeChosen = false
    self.isExpert = false
    self.area = SettingDefinitions.GROUPS[1].id
    self.areas = {}
    self.headers = {}
    self.rows = {}
    return self
end


local FORMATTERS = {
    [SettingDefinitions.KIND_FACTOR] = function(value)
        if value == 1 then
            return string.format("x%.2f  %s", value, g_i18n:getText("fg_opt_serienwert"))
        end
        return string.format("x%.2f", value)
    end,
    [SettingDefinitions.KIND_SECONDS] = function(value)
        return value == 0 and g_i18n:getText("fg_opt_aus") or string.format("%.2f s", value)
    end,
    [SettingDefinitions.KIND_METRES] = function(value)
        return value == 0 and g_i18n:getText("fg_opt_serienwert") or string.format("%+.2f m", value)
    end,
    [SettingDefinitions.KIND_PERCENT] = function(value)
        return value == 0 and g_i18n:getText("fg_opt_serienwert") or string.format("+%.0f %%", value * 100)
    end,
    [SettingDefinitions.KIND_AMOUNT] = function(value)
        return value == 0 and g_i18n:getText("fg_opt_aus") or string.format("%.1f", value)
    end,
}

function SettingsPage.createChoices(definition)
    if definition.kind == SettingDefinitions.KIND_BOOL then
        return { false, true }, { g_i18n:getText("fg_opt_aus"), g_i18n:getText("fg_opt_an") }
    end

    local values, texts = {}, {}
    local numSteps = math.floor((definition.max - definition.min) / definition.step + 0.5)
    for i = 0, numSteps do
        local value = SettingDefinitions.sanitize(definition, definition.min + i * definition.step)
        table.insert(values, value)
        if definition.kind == SettingDefinitions.KIND_CHOICE then
            table.insert(texts, g_i18n:getText(definition.texts[i + 1]))
        else
            table.insert(texts, FORMATTERS[definition.kind](value))
        end
    end
    return values, texts
end

function SettingsPage.getState(definition, value)
    if definition.kind == SettingDefinitions.KIND_BOOL then
        return value and 2 or 1
    end
    return math.floor((value - definition.min) / definition.step + 0.5) + 1
end


function SettingsPage:createHeader(title)
    local header = self.drivingFeelHeaderTemplate:clone(self.drivingFeelLayout)
    header:setVisible(true)
    header:setText(g_i18n:getText(title))
    header.focusId = FocusManager:serveAutoFocusId()
    return header
end

-- Clones keep the focus ids of their template, keyboard and controller would get stuck.
local function renewFocusIds(element)
    element.focusId = FocusManager:serveAutoFocusId()
    for _, child in ipairs(element.elements) do
        renewFocusIds(child)
    end
end

function SettingsPage:createRow(id, callback)
    local box = self.drivingFeelRowTemplate:clone(self.drivingFeelLayout)
    box:setVisible(true)
    renewFocusIds(box)
    box.id = "drivingFeel_" .. id .. "Box"

    local option, title = box.elements[1], box.elements[2]
    option.id = "drivingFeel_" .. id
    option.focusOnHighlight = true
    option.target = self
    option.onClickCallback = callback

    return { box = box, option = option, title = title, tooltip = option.elements[1] }
end

function SettingsPage:createRows()
    self.headers.thisVehicle = self:createHeader("fg_sec_thisVehicle")
    self.vehicleRows = VehicleRows.new(self)

    self.headers.selection = self:createHeader("fg_sec_selection")

    if DrivingFeelSettings.getIsMultiplayer() then
        self.scopeRow = self:createRow("scope", function(_, state)
            self:onScopeChanged(state)
        end)
        self.scopeRow.title:setText(g_i18n:getText("fg_ui_scope"))
        self.scopeRow.option:setTexts({ g_i18n:getText("fg_opt_scopeServer"), g_i18n:getText("fg_opt_scopePersonal") })
    end

    self.areaRow = self:createRow("area", function(_, state)
        self.area = self.areas[state]
        self:updateRows()
    end)
    self.areaRow.title:setText(g_i18n:getText("fg_ui_area"))
    self.areaRow.tooltip:setText(g_i18n:getText("fg_ui_area_t"))

    self.headers.simple = self:createHeader("fg_sec_simple")
    self.simpleRows = SimpleRows.new(self)

    for _, group in ipairs(SettingDefinitions.GROUPS) do
        if not group.isMultiplayerOnly or DrivingFeelSettings.getIsMultiplayer() then
            self.headers[group.id] = self:createHeader(group.title)
            for _, definition in ipairs(SettingDefinitions.LIST) do
                if definition.group == group.id then
                    self:createSettingRow(definition)
                end
            end
        end
    end

    self.headers.view = self:createHeader("fg_sec_view")
    self.viewRow = self:createRow("view", function(_, state)
        self.isExpert = state == 2
        self:updateRows()
    end)
    self.viewRow.title:setText(g_i18n:getText("fg_ui_view"))
    self.viewRow.tooltip:setText(g_i18n:getText("fg_ui_view_t"))
    self.viewRow.option:setTexts({ g_i18n:getText("fg_opt_aus"), g_i18n:getText("fg_opt_an") })

    self.drivingFeelHeaderTemplate:delete()
    self.drivingFeelHeaderTemplate = nil
    self.drivingFeelRowTemplate:delete()
    self.drivingFeelRowTemplate = nil

    self:updateAreas()
    self:updateRows()
end

function SettingsPage:createSettingRow(definition)
    local values, texts = SettingsPage.createChoices(definition)

    local row = self:createRow(definition.id, function(_, state)
        DrivingFeelSettings.change(self.scope, definition, values[state])
        self:updateRows()
    end)
    row.definition = definition
    row.option:setTexts(texts)
    table.insert(self.rows, row)
end


function SettingsPage:onScopeChanged(state)
    self.scope = state
    self.isScopeChosen = true
    self:updateAreas()
    self:updateRows()
end

-- Starts with the values the player may change, admin rights often arrive after the menu was built.
function SettingsPage:chooseScope()
    if self.isScopeChosen or self.scopeRow == nil then
        return
    end

    local scope = DrivingFeelSettings.SCOPE_SERVER
    if not DrivingFeelSettings.getCanEdit(scope)
            and DrivingFeelSettings.getCanEdit(DrivingFeelSettings.SCOPE_PERSONAL) then
        scope = DrivingFeelSettings.SCOPE_PERSONAL
    end
    if scope ~= self.scope then
        self.scope = scope
        self:updateAreas()
    end
end

function SettingsPage.getOffTooltip()
    return DrivingFeelSettings.getIsMultiplayer() and "fg_ui_off_server" or "fg_ui_off_single"
end

function SettingsPage:getIsLocked()
    return not DrivingFeelSettings.getCanEdit(self.scope) or not DrivingFeelSettings.getHasEffect(self.scope)
end

function SettingsPage:getScopeTooltip()
    if not DrivingFeelSettings.getHasEffect(self.scope) then
        return SettingsPage.getOffTooltip()
    end
    if DrivingFeelSettings.getCanEdit(self.scope) then
        return self.scope == DrivingFeelSettings.SCOPE_SERVER and "fg_ui_scope_server" or "fg_ui_scope_personal"
    end
    return self.scope == DrivingFeelSettings.SCOPE_SERVER and "fg_ui_scope_serverLocked"
        or "fg_ui_scope_personalLocked"
end

function SettingsPage:getIsHeaderVisible(id)
    if id == "view" or id == "thisVehicle" then
        return true
    elseif id == "simple" then
        return not self.isExpert
    elseif id == "selection" then
        return self.isExpert or self.scopeRow ~= nil
    end
    return self.isExpert and id == self.area
end

-- Areas with nothing but server settings have no personal counterpart.
function SettingsPage:updateAreas()
    local texts = {}
    self.areas = {}

    for _, group in ipairs(SettingDefinitions.GROUPS) do
        local hasRows = false
        for _, row in ipairs(self.rows) do
            hasRows = hasRows or (row.definition.group == group.id and self:getIsRowInScope(row))
        end
        if hasRows then
            table.insert(self.areas, group.id)
            table.insert(texts, g_i18n:getText(group.title))
        end
    end

    if self:getAreaState() == nil then
        self.area = self.areas[1]
    end
    self.areaRow.option:setTexts(texts)
end

function SettingsPage:getAreaState()
    for state, id in ipairs(self.areas) do
        if id == self.area then
            return state
        end
    end
    return nil
end

function SettingsPage:getIsRowInScope(row)
    return self.scope == DrivingFeelSettings.SCOPE_SERVER or not row.definition.isServerOnly
end

local PERSONAL_TEXTS = {
    active = { "fg_ui_eigenAktiv", "fg_ui_eigenAktiv_t" },
    preset = { "fg_ui_voreinstellung", "fg_ui_voreinstellungEigen_t" },
}

-- Admin rights and the server values may change while the menu is open, so all rows are read again.
function SettingsPage:updateRows()
    self:chooseScope()

    local values = DrivingFeelSettings.getValues(self.scope)
    local isLocked = self:getIsLocked()
    local isPersonal = self.scope == DrivingFeelSettings.SCOPE_PERSONAL

    if self.scopeRow ~= nil then
        self.scopeRow.option:setState(self.scope)
        self.scopeRow.tooltip:setText(g_i18n:getText(self:getScopeTooltip()))
    end
    self.areaRow.box:setVisible(self.isExpert)
    self.areaRow.option:setState(self:getAreaState())
    self.viewRow.option:setState(self.isExpert and 2 or 1)
    self.simpleRows:update(not self.isExpert)
    self.vehicleRows:updateRows()

    for id, header in pairs(self.headers) do
        header:setVisible(self:getIsHeaderVisible(id))
    end

    for _, row in ipairs(self.rows) do
        local definition = row.definition
        local isVisible = self.isExpert and definition.group == self.area and self:getIsRowInScope(row)
        row.box:setVisible(isVisible)

        if isVisible then
            local personalTexts = isPersonal and PERSONAL_TEXTS[definition.id] or nil
            row.title:setText(g_i18n:getText(personalTexts ~= nil and personalTexts[1] or definition.label))
            row.tooltip:setText(g_i18n:getText(personalTexts ~= nil and personalTexts[2] or definition.tooltip))
            row.option:setState(SettingsPage.getState(definition, values[definition.id]))
            row.option:setDisabled(isLocked)
        end
    end

    self:updateLayout()
end

function SettingsPage:updateLayout()
    local isAlternate = true
    for _, element in ipairs(self.drivingFeelLayout.elements) do
        if element.name == "sectionHeader" then
            isAlternate = true
        elseif element:getIsVisibleNonRec() then
            element:setImageColor(nil, unpack(InGameMenuSettingsFrame.COLOR_ALTERNATING[isAlternate]))
            isAlternate = not isAlternate
        end
    end
    self.drivingFeelLayout:invalidateLayout()
end
