--
-- VehicleRows
--
-- The section for the vehicle the player sits in and everything attached to it. It only shows what the
-- vehicle really has, tyres and axles one by one only together with all other single values. The values
-- belong to the player and to the model.
--
-- OGW
--

VehicleRows = {}

local VehicleRows_mt = Class(VehicleRows)

-- The measured values change while the menu is open, in ms.
VehicleRows.REFRESH_INTERVAL = 1000

function VehicleRows.new(page)
    local self = setmetatable({}, VehicleRows_mt)
    self.page = page
    self.vehicles = {}
    self.vehicle = nil
    self.info = nil
    self.timer = 0

    self.vehicleRow = page:createRow("thisVehicle", function(_, state)
        self:onVehicleChanged(self.vehicles[state])
    end)
    self.vehicleRow.title:setText(g_i18n:getText("fg_ui_vehicleThis"))

    self.suspensionRow = page:createRow("thisSuspension", function(_, state)
        self:onSuspensionChanged(state)
    end)
    self.suspensionRow.title:setText(g_i18n:getText("fg_ui_suspensionThis"))
    self.suspensionRow.tooltip:setText(g_i18n:getText("fg_ui_suspensionThis_t"))

    self.controlRows = {}
    for _, control in ipairs(VehicleProfiles.CONTROLS) do
        local row = page:createRow("this_" .. control.id, function(_, state)
            self:onControlChanged(control, state)
        end)
        row.control = control
        row.tooltip:setText(g_i18n:getText(control.label .. "_t"))
        table.insert(self.controlRows, row)
        if control.id == "pressure" then
            self.pressureRow = row
        end
    end
    return self
end

local function getVehicles()
    local current = g_localPlayer ~= nil and g_localPlayer:getCurrentVehicle() or nil
    local vehicles = {}
    if current == nil then
        return vehicles, nil
    end

    for _, vehicle in ipairs(current.rootVehicle.childVehicles) do
        local spec = DrivingFeelVehicle.getSpec(vehicle)
        if spec ~= nil and spec.isReady then
            table.insert(vehicles, vehicle)
        end
    end
    return vehicles, current
end

local function getContains(vehicles, wanted)
    for _, vehicle in ipairs(vehicles) do
        if vehicle == wanted then
            return true
        end
    end
    return false
end


function VehicleRows:onVehicleChanged(vehicle)
    if vehicle ~= self.vehicle then
        self.vehicle = vehicle
        self.info = nil
        self:requestInfo()
    end
    self.page:updateRows()
end

function VehicleRows:onOpen()
    self.vehicles, self.vehicle = getVehicles()
    if not getContains(self.vehicles, self.vehicle) then
        self.vehicle = self.vehicles[1]
    end
    self.info = nil
    self:requestInfo()
end

function VehicleRows:requestInfo()
    self.timer = 0
    if self.vehicle == nil then
        return
    end

    if DrivingFeelSettings.getIsServer() then
        self:onInfo(self.vehicle, VehicleInfoEvent.collect(self.vehicle))
    else
        g_client:getServerConnection():sendEvent(VehicleInfoEvent.newRequest(self.vehicle))
    end
end

function VehicleRows:onInfo(vehicle, info)
    if vehicle ~= self.vehicle then
        return
    end

    local isFirst = self.info == nil
    self.info = info
    if isFirst then
        self.page:updateRows()
    else
        self:updateVehicleTooltip()
    end
end

function VehicleRows:update(dt)
    self.timer = self.timer + dt
    if self.timer < VehicleRows.REFRESH_INTERVAL then
        return
    end
    self.timer = 0

    local vehicles = getVehicles()
    if self.vehicle ~= nil and not getContains(vehicles, self.vehicle) then
        self:onOpen()
        self.page:updateRows()
    else
        self:requestInfo()
    end
end


function VehicleRows:getProfile()
    return VehicleProfiles.copy(VehicleProfiles.personal[VehicleProfiles.getFileName(self.vehicle)])
end

function VehicleRows:setProfile(profile)
    VehicleProfiles.setPersonal(VehicleProfiles.getFileName(self.vehicle), profile)
    self.page:updateRows()
end

function VehicleRows:getIsLocked()
    return self.vehicle == nil or not VehicleProfiles.getIsAllowed()
end

function VehicleRows:onControlChanged(control, level)
    if self:getIsLocked() then
        return
    end

    local profile = self:getProfile()
    profile[control.id] = level
    self:setProfile(profile)
end

-- Only moves tyres and axles, the other rows keep what is set there.
function VehicleRows:onSuspensionChanged(level)
    if self:getIsLocked() or self.info == nil or level > self:getNumSuspensionLevels() then
        self.page:updateRows()
        return
    end

    local profile = self:getProfile()
    for _, control in ipairs(VehicleProfiles.CONTROLS) do
        if control.isSuspension and self:getIsAvailable(control.id) then
            profile[control.id] = math.min(level, self:getNumLevels(control))
        end
    end
    self:setProfile(profile)
end

function VehicleRows:getIsAvailable(id)
    local info = self.info
    if self.vehicle == nil or info == nil then
        return false
    elseif id == "cab" then
        return CabSuspension.getIsAvailable(DrivingFeelVehicle.getSpec(self.vehicle))
    elseif id == "coupling" then
        return info.hasCoupling
    elseif id == "hydraulics" then
        return info.hasHydraulics
    elseif id == "pressure" then
        return DrivingFeelVehicle.getSpec(self.vehicle).pressure ~= nil
    elseif id == "tyreFront" then
        return info.front.hasTyre
    elseif id == "tyreRear" then
        return info.rear.hasTyre
    elseif id == "axleFront" then
        return info.front.hasAxle
    end
    return info.rear.hasAxle
end

-- Not every axle can take the softest tyres.
function VehicleRows:getNumLevels(control)
    if control.id == "tyreFront" then
        return self.info.front.numTyreLevels
    elseif control.id == "tyreRear" then
        return self.info.rear.numTyreLevels
    end
    return #control.texts
end

function VehicleRows:getNumSuspensionLevels()
    local numLevels = 0
    for _, control in ipairs(VehicleProfiles.CONTROLS) do
        if control.isSuspension and self:getIsAvailable(control.id) then
            numLevels = math.max(numLevels, self:getNumLevels(control))
        end
    end
    return numLevels
end

local function getLevelTexts(control, numLevels)
    local texts = {}
    for i = 1, numLevels do
        table.insert(texts, g_i18n:getText(control.texts[i]))
    end
    return texts
end

-- The common level of tyres and axles, nil if they differ. A control with fewer levels stays at its last one.
function VehicleRows:getSuspensionLevel(profile)
    local highest = VehicleProfiles.ORIGINAL
    for _, control in ipairs(VehicleProfiles.CONTROLS) do
        if control.isSuspension and self:getIsAvailable(control.id) then
            highest = math.max(highest, math.min(profile[control.id], self:getNumLevels(control)))
        end
    end

    for _, control in ipairs(VehicleProfiles.CONTROLS) do
        if control.isSuspension and self:getIsAvailable(control.id) then
            local numLevels = self:getNumLevels(control)
            if math.min(profile[control.id], numLevels) ~= math.min(highest, numLevels) then
                return nil
            end
        end
    end
    return highest
end


local SINGLE_AXLE_LABELS = { tyreRear = "fg_ui_tyreSingle", axleRear = "fg_ui_axleSingle" }

function VehicleRows:updateRows()
    self:updateVehicleRow()

    local isLocked = self:getIsLocked()
    local profile = self.vehicle ~= nil and self:getProfile() or nil
    local hasSuspension = false

    for _, row in ipairs(self.controlRows) do
        local control = row.control
        local isAvailable = self:getIsAvailable(control.id)
        local isVisible = isAvailable and (self.page.isExpert or not control.isSuspension)
        hasSuspension = hasSuspension or (isAvailable and control.isSuspension == true)
        row.box:setVisible(isVisible)
        if isVisible then
            local label = self.info.isSingleAxle and SINGLE_AXLE_LABELS[control.id] or control.label
            row.title:setText(g_i18n:getText(label))
            local numLevels = self:getNumLevels(control)
            row.option:setTexts(getLevelTexts(control, numLevels))
            row.option:setState(math.min(profile[control.id], numLevels))
            row.option:setDisabled(isLocked)
        end
    end

    self.suspensionRow.box:setVisible(hasSuspension)
    if hasSuspension then
        self:updateSuspensionRow(self:getSuspensionLevel(profile))
        self.suspensionRow.option:setDisabled(isLocked)
    end
end

function VehicleRows:updateSuspensionRow(level)
    local texts = getLevelTexts(VehicleProfiles.CONTROLS[1], self:getNumSuspensionLevels())
    if level == nil then
        table.insert(texts, g_i18n:getText("fg_opt_eigene"))
    end
    self.suspensionRow.option:setTexts(texts)
    self.suspensionRow.option:setState(level or #texts)
end

function VehicleRows:updateVehicleRow()
    local texts, state = {}, 1
    for i, vehicle in ipairs(self.vehicles) do
        local name = vehicle:getName()
        if vehicle ~= vehicle.rootVehicle then
            name = string.format(g_i18n:getText("fg_opt_attached"), name)
        end
        table.insert(texts, name)
        if vehicle == self.vehicle then
            state = i
        end
    end
    if #texts == 0 then
        table.insert(texts, g_i18n:getText("fg_opt_noVehicle"))
    end

    self.vehicleRow.option:setTexts(texts)
    self.vehicleRow.option:setState(state)
    self.vehicleRow.option:setDisabled(#texts < 2)
    self:updateVehicleTooltip()
end

function VehicleRows:getHasControls()
    for _, control in ipairs(VehicleProfiles.CONTROLS) do
        if self:getIsAvailable(control.id) then
            return true
        end
    end
    return false
end

function VehicleRows:getVehicleTooltip()
    if self.vehicle == nil then
        return g_i18n:getText("fg_ui_vehicle_none")
    elseif not DrivingFeelSettings.server.active then
        return g_i18n:getText(SettingsPage.getOffTooltip())
    elseif not VehicleProfiles.getIsAllowed() then
        return g_i18n:getText("fg_ui_vehicle_locked")
    end

    local hint = #self.vehicles > 1 and "fg_ui_vehicle_switch" or "fg_ui_vehicle_attach"
    return g_i18n:getText(hint) .. " " .. self:getStateText()
end

function VehicleRows:getStateText()
    if self.info == nil then
        return g_i18n:getText("fg_ui_vehicle_wait")
    elseif not self:getHasControls() then
        return g_i18n:getText("fg_ui_vehicle_nothing")
    end
    return self:getMeasureText()
end

local function formatGroup(group)
    return g_i18n:formatNumber(group.load, 1), g_i18n:formatNumber(group.compression * 1000, 0)
end

-- The lean comes from the wheels alone, so a slope does not count.
function VehicleRows:getMeasureText()
    local info = self.info
    if info.rear.load + info.front.load <= 0 then
        return g_i18n:getText("fg_ui_vehicleThis_t")
    end

    local rearLoad, rearWay = formatGroup(info.rear)
    if info.isSingleAxle then
        return string.format(g_i18n:getText("fg_ui_vehicle_measureSingle"), rearLoad, rearWay)
    end

    local frontLoad, frontWay = formatGroup(info.front)
    local front, rear = info.front.compression - info.front.extension, info.rear.compression - info.rear.extension
    local lean = math.deg(math.atan2(front - rear, info.wheelbase))
    local leanText = lean >= 0 and "fg_ui_vehicle_leanFront" or "fg_ui_vehicle_leanRear"
    return string.format(g_i18n:getText("fg_ui_vehicle_measure"), frontLoad, frontWay, rearLoad, rearWay)
        .. " " .. string.format(g_i18n:getText(leanText), g_i18n:formatNumber(math.abs(lean), 1))
end

function VehicleRows:updateVehicleTooltip()
    local text = self:getVehicleTooltip()
    if text ~= self.tooltipText then
        self.tooltipText = text
        self.vehicleRow.tooltip:setText(text)
    end
    self:updatePressureTooltip()
end

function VehicleRows:updatePressureTooltip()
    if self.vehicle == nil then
        return
    end

    local text = g_i18n:getText("fg_ui_pressureThis_t")
    local bar = TyrePressure.getBar(DrivingFeelVehicle.getSpec(self.vehicle).pressure)
    if bar ~= nil then
        text = string.format(g_i18n:getText("fg_ui_pressure_now"), g_i18n:formatNumber(bar, 1)) .. " " .. text
    end
    if text ~= self.pressureText then
        self.pressureText = text
        self.pressureRow.tooltip:setText(text)
    end
end
