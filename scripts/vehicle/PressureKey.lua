--
-- PressureKey
--
-- Key that switches the tyre pressure between field and road while the control is set to manual. In all
-- other cases the key is off, so it does not get in the way of anything else.
--
-- OGW
--

PressureKey = {}


-- The driver uses the own settings, so every computer knows the level of its player.
local function getIsUsable(vehicle, spec)
    if spec.pressure == nil or (vehicle.getIsAIActive ~= nil and vehicle:getIsAIActive()) then
        return false
    end
    local profile = VehicleProfiles.getPersonal(spec.fileName)
    return profile ~= nil and profile.pressure == TyrePressure.MANUAL
end

local function getCurrentVehicle()
    if g_dedicatedServer ~= nil or g_localPlayer == nil then
        return nil
    end
    return g_localPlayer:getCurrentVehicle()
end

local function showKey(spec, isUsable)
    spec.isPressureKeyUsable = isUsable
    g_inputBinding:setActionEventActive(spec.pressureKeyId, isUsable)
    g_inputBinding:setActionEventTextVisibility(spec.pressureKeyId, isUsable)
end


function PressureKey.register(vehicle, spec, isActiveForInput)
    if not vehicle.isClient or spec.pressure == nil or vehicle.getIsEntered == nil or not vehicle:getIsEntered() then
        return
    end

    spec.actionEvents = spec.actionEvents or {}
    vehicle:clearActionEventsTable(spec.actionEvents)
    spec.pressureKeyId = nil
    if not isActiveForInput then
        return
    end

    local _, eventId = vehicle:addActionEvent(spec.actionEvents, InputAction.DRIVINGFEEL_PRESSURE, vehicle,
        PressureKey.onKey, false, true, false, true, nil)
    if eventId ~= nil then
        spec.pressureKeyId = eventId
        g_inputBinding:setActionEventText(eventId, g_i18n:getText("input_DRIVINGFEEL_PRESSURE"))
        g_inputBinding:setActionEventTextPriority(eventId, GS_PRIO_LOW)
        showKey(spec, getIsUsable(vehicle, spec))
    end
end

function PressureKey.reset(spec)
    spec.pressureKeyId = nil
    spec.isPressureKeyUsable = nil
end

-- The level can change in the menu, by the switch of the admin or by a helper.
function PressureKey.update()
    local vehicle = getCurrentVehicle()
    local spec = vehicle ~= nil and DrivingFeelVehicle.getSpec(vehicle) or nil
    if spec == nil or spec.pressureKeyId == nil then
        return
    end

    local isUsable = getIsUsable(vehicle, spec)
    if isUsable ~= spec.isPressureKeyUsable then
        showKey(spec, isUsable)
    end
end

function PressureKey.switch(vehicle)
    local spec = DrivingFeelVehicle.getSpec(vehicle)
    if spec == nil or not spec.isReady or not getIsUsable(vehicle, spec) then
        return false
    end

    if vehicle.isServer then
        TyrePressure.switch(vehicle, spec)
    else
        g_client:getServerConnection():sendEvent(PressureSwitchEvent.new(vehicle))
    end
    return true
end

function PressureKey.onKey(vehicle)
    PressureKey.switch(vehicle)
end

-- Runs when the server has changed the direction, so the message always tells what really happens.
function PressureKey.onTargetChanged(vehicle, pressure)
    if pressure.target == nil or vehicle ~= getCurrentVehicle()
            or not getIsUsable(vehicle, DrivingFeelVehicle.getSpec(vehicle)) then
        return
    end

    local isField = pressure.target < 0
    local level = g_i18n:getText(isField and "fg_opt_field" or "fg_opt_road")
    local bar = g_i18n:formatNumber(isField and pressure.field or pressure.road, 1)
    g_currentMission:addIngameNotification(FSBaseMission.INGAME_NOTIFICATION_INFO,
        string.format(g_i18n:getText("fg_hud_pressureTarget"), level, bar))
end
