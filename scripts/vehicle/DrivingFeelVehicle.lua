--
-- DrivingFeelVehicle
--
-- Specialization for everything with wheels or hydraulics. The server changes the physics, every client
-- only changes its own cabs and shows the wheels the way the server calculated them.
--
-- OGW
--

DrivingFeelVehicle = {}

DrivingFeelVehicle.CLASS_VEHICLE = "vehicle"
DrivingFeelVehicle.CLASS_TRAILER = "trailer"
DrivingFeelVehicle.CLASS_IMPLEMENT = "implement"

-- how often an active vehicle looks at its wheel load and the ground, in ms
DrivingFeelVehicle.MEASURE_INTERVAL = 150

local TRAILER_SPECS = {
    "spec_trailer", "spec_livestockTrailer", "spec_baleLoader", "spec_manureBarrel", "spec_mixerWagon",
    "spec_semiTrailerFront", "spec_waterTrailer", "spec_hookLiftTrailer",
}

local TOWED_JOINTS = { "trailer", "trailerLow", "trailerCar", "semitrailer", "semitrailerCar" }


function DrivingFeelVehicle.prerequisitesPresent(specializations)
    return SpecializationUtil.hasSpecialization(Wheels, specializations)
        or SpecializationUtil.hasSpecialization(Cylindered, specializations)
end

function DrivingFeelVehicle.registerOverwrittenFunctions(vehicleType)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "loadComponentFromXML",
        DrivingFeelVehicle.loadComponentFromXML)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "getAreSurfaceSoundsActive",
        NearbySound.getAreSurfaceSoundsActive)
end

function DrivingFeelVehicle.registerEventListeners(vehicleType)
    for _, name in ipairs({
        "onLoad", "onLoadFinished", "onReadStream", "onWriteStream", "onUpdateInterpolation", "onUpdateTick",
        "onReadUpdateStream", "onWriteUpdateStream", "onEnterVehicle", "onLeaveVehicle", "onRootVehicleChanged", "onAIImplementStart",
        "onRegisterActionEvents", "onDelete",
    }) do
        SpecializationUtil.registerEventListener(vehicleType, name, DrivingFeelVehicle)
    end
end

function DrivingFeelVehicle.getSpec(vehicle)
    return vehicle["spec_" .. DrivingFeel.SPECIALIZATION_NAME]
end


-- The engine has no getter for the inertia scale, so the factory value is kept while loading.
function DrivingFeelVehicle:loadComponentFromXML(superFunc, component, xmlFile, key, ...)
    if not superFunc(self, component, xmlFile, key, ...) then
        return false
    end

    local x, y, z = xmlFile:getValue(key .. "#inertiaScale")
    component.drivingFeelInertia = { x or 1, y or 1, z or 1 }
    return true
end

function DrivingFeelVehicle:onLoad()
    local spec = DrivingFeelVehicle.getSpec(self)
    spec.generalValues = SettingPresets.STOCK_VALUES
    spec.values = SettingPresets.STOCK_VALUES
    spec.profile = nil
    spec.analysis = nil
    spec.dirtyFlag = self:getNextDirtyFlag()
    spec.syncWheels = {}
    spec.isReady = false
    TyrePressure.detect(self, spec)
    if spec.pressure ~= nil then
        PressureSound.initialize(self, spec.pressure)
    end
end

function DrivingFeelVehicle:onDelete()
    PressureSound.delete(DrivingFeelVehicle.getSpec(self).pressure)
end

function DrivingFeelVehicle:onLoadFinished()
    local spec = DrivingFeelVehicle.getSpec(self)

    spec.fileName = VehicleProfiles.getFileName(self)
    spec.isTowed = DrivingFeelVehicle.getIsTowed(self)
    spec.class = DrivingFeelVehicle.getClass(self, spec.isTowed)

    if self.isServer then
        WheelTuning.initialize(self, spec)
        BodyTuning.initialize(self, spec)
        HydraulicTuning.initialize(self, spec)
    end
    if self.isClient then
        CabSuspension.initialize(self, spec)
    end
    WheelSync.initialize(self, spec)
    TyrePressure.initialize(self, spec)

    -- spreads the measurements of many vehicles over the frames
    spec.measureTimer = math.random() * DrivingFeelVehicle.MEASURE_INTERVAL
    spec.isReady = true
    DrivingFeelVehicle.refresh(self)

    if self.isServer then
        SpecializationUtil.removeEventListener(self, "onUpdateInterpolation", DrivingFeelVehicle)
    else
        SpecializationUtil.removeEventListener(self, "onUpdateTick", DrivingFeelVehicle)
    end
end

function DrivingFeelVehicle.getIsTowed(vehicle)
    if vehicle.getInputAttacherJoints == nil then
        return false
    end

    for _, inputJoint in pairs(vehicle:getInputAttacherJoints()) do
        for _, name in ipairs(TOWED_JOINTS) do
            if inputJoint.jointType ~= nil and inputJoint.jointType == AttacherJoints.jointTypeNameToInt[name] then
                return true
            end
        end
    end
    return false
end

-- Machines that work the ground or the crop count as implements, even if they are pulled.
function DrivingFeelVehicle.getClass(vehicle, isTowed)
    if vehicle.spec_motorized ~= nil then
        return DrivingFeelVehicle.CLASS_VEHICLE
    end

    for _, name in ipairs(TRAILER_SPECS) do
        if vehicle[name] ~= nil then
            return DrivingFeelVehicle.CLASS_TRAILER
        end
    end

    if isTowed and vehicle.spec_workArea == nil then
        return DrivingFeelVehicle.CLASS_TRAILER
    end
    return DrivingFeelVehicle.CLASS_IMPLEMENT
end


function DrivingFeelVehicle.refresh(vehicle)
    local spec = DrivingFeelVehicle.getSpec(vehicle)
    if spec == nil or not spec.isReady then
        return
    end

    if vehicle.isServer then
        spec.driver = DrivingFeelSettings.getDriver(vehicle)
        spec.generalValues = DrivingFeelSettings.getValuesForDriver(spec.driver)
        spec.needsRefresh = false
        ProfileTuning.selectProfile(spec)
        spec.values = ProfileTuning.getValues(spec, spec.generalValues)

        ProfileTuning.apply(vehicle, spec)
        TyrePressure.select(vehicle, spec)
        WheelTuning.apply(vehicle, spec)
        BodyTuning.apply(vehicle, spec)
        CouplingTuning.apply(vehicle, spec)
        HydraulicTuning.apply(vehicle, spec)

        if DrivingFeelSettings.server.debug then
            Logging.info("%s%s: class %s, driver %d, preset %s", DrivingFeel.LOG_PREFIX, vehicle:getName(),
                spec.class, spec.driver, SettingPresets.NAMES[spec.values.preset])
        end
    end
    if vehicle.isClient then
        CabSuspension.apply(spec)
    end
end

local function refreshChain(vehicle)
    if vehicle.isServer then
        for _, childVehicle in ipairs(vehicle.rootVehicle.childVehicles) do
            DrivingFeelVehicle.refresh(childVehicle)
        end
    end
end

function DrivingFeelVehicle:onEnterVehicle()
    refreshChain(self)
end

function DrivingFeelVehicle:onLeaveVehicle()
    PressureKey.reset(DrivingFeelVehicle.getSpec(self))
    refreshChain(self)
end

-- Raised while the chain is still being rebuilt, the next tick has the final state.
function DrivingFeelVehicle:onRootVehicleChanged()
    DrivingFeelVehicle.getSpec(self).needsRefresh = true
end

-- The helper moves the tool to its working position right after this, with the stock hydraulics.
function DrivingFeelVehicle:onAIImplementStart()
    if self.isServer then
        DrivingFeelVehicle.refresh(self)
    end
end

function DrivingFeelVehicle:onRegisterActionEvents(isActiveForInput, isActiveForInputIgnoreSelection)
    PressureKey.register(self, DrivingFeelVehicle.getSpec(self), isActiveForInputIgnoreSelection)
end

function DrivingFeelVehicle:onUpdateTick(dt)
    local spec = DrivingFeelVehicle.getSpec(self)
    if not spec.isReady then
        return
    end

    if spec.needsRefresh or spec.driver ~= DrivingFeelSettings.getDriver(self) then
        DrivingFeelVehicle.refresh(self)
    end

    spec.measureTimer = spec.measureTimer + dt
    if spec.measureTimer >= DrivingFeelVehicle.MEASURE_INTERVAL then
        if self.isActive and spec.driver ~= DrivingFeelSettings.DRIVER_AUTOMATIC then
            if TyrePressure.update(self, spec, spec.measureTimer) then
                WheelTuning.apply(self, spec)
            end
            WheelTuning.measure(spec, spec.measureTimer)
            BodyTuning.checkExternalChange(spec)
            CouplingTuning.checkJoint(self, spec)
        end
        spec.measureTimer = 0
    end

    WheelSync.updateServer(self, spec)
    TyreVisuals.update(self, spec.pressure, dt)
    PressureSound.update(self, spec.pressure)
end


function DrivingFeelVehicle:onUpdateInterpolation(dt)
    local spec = DrivingFeelVehicle.getSpec(self)
    WheelSync.updateClient(self, spec, dt)
    TyreVisuals.update(self, spec.pressure, dt)
    PressureSound.update(self, spec.pressure)
    MultiplayerSound.updateCompressor(self)
end

-- A joining player gets the pressure with the vehicle, later changes come as an event.
function DrivingFeelVehicle:onReadStream(streamId, connection)
    local step, target = TyrePressureEvent.readState(streamId)
    local pressure = DrivingFeelVehicle.getSpec(self).pressure
    if pressure ~= nil then
        pressure.step = step
        pressure.target = target
        TyreVisuals.showNow(pressure)
    end
end

function DrivingFeelVehicle:onWriteStream(streamId, connection)
    local pressure = DrivingFeelVehicle.getSpec(self).pressure
    if pressure ~= nil then
        TyrePressureEvent.writeState(streamId, pressure.step, pressure.target)
    else
        TyrePressureEvent.writeState(streamId, nil, nil)
    end
end

function DrivingFeelVehicle:onReadUpdateStream(streamId, _, connection)
    if connection.isServer then
        WheelSync.read(self, DrivingFeelVehicle.getSpec(self), streamId)
    end
end

function DrivingFeelVehicle:onWriteUpdateStream(streamId, connection, dirtyMask)
    if not connection.isServer then
        local spec = DrivingFeelVehicle.getSpec(self)
        if streamWriteBool(streamId, bit32.band(dirtyMask, spec.dirtyFlag) ~= 0) then
            WheelSync.write(self, spec, streamId)
        end
    end
end
