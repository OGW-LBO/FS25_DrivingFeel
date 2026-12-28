--
-- NearbySound
--
-- The game plays rolling tyres, air brake, compressor, fan, power take-off and rattling implements for the
-- driver only. In multiplayer this opens them for everybody near a vehicle. Every client decides on its own
-- which vehicles are near enough, nothing is sent for it.
--
-- OGW
--

NearbySound = {}

-- Distance to the camera in m. An open vehicle counts as closer, so it does not switch at the limit.
NearbySound.RANGE = 60
NearbySound.HYSTERESIS = 10

NearbySound.MAX_VEHICLES = 12
NearbySound.INTERVAL = 250

-- Slower than this in km/h a vehicle does not roll.
NearbySound.MIN_SPEED = 0.5

-- Sounds that are quieter outside are made for the cab.
NearbySound.MIN_OUTDOOR_VOLUME = 0.2

NearbySound.timer = 0

-- vehicle -> list of its opened samples
NearbySound.openVehicles = {}


local function getIsMotorRunning(vehicle)
    return vehicle.getIsMotorStarted ~= nil and vehicle:getIsMotorStarted()
end

local function getIsPowerTakeOffRunning(vehicle)
    return vehicle.spec_powerTakeOffs ~= nil and vehicle.spec_powerTakeOffs.lastIsPowerTakeOffActive == true
end

local function getIsRattling(vehicle)
    return vehicle.spec_attachable.isActiveSamplePlaying == true
end

local function getIsAudible(vehicle)
    return getIsMotorRunning(vehicle) or getIsPowerTakeOffRunning(vehicle)
        or vehicle:getLastSpeed() > NearbySound.MIN_SPEED
end

-- A sample with getIsRunning is a loop the game only starts once, it has to be started later if necessary.
local function addSample(entries, sample, getIsRunning)
    if sample ~= nil and sample.isLocalSound and sample.outdoorAttributes ~= nil
            and sample.outdoorAttributes.volume >= NearbySound.MIN_OUTDOOR_VOLUME then
        table.insert(entries, { sample = sample, getIsRunning = getIsRunning })
    end
end

local function addSamples(entries, samples, getIsRunning)
    for _, sample in pairs(samples or {}) do
        addSample(entries, sample, getIsRunning)
    end
end

local function collectSamples(vehicle)
    local entries = {}

    local motorized = vehicle.spec_motorized
    if motorized ~= nil then
        addSamples(entries, motorized.motorSamples, getIsMotorRunning)
        if motorized.samples ~= nil then
            addSample(entries, motorized.samples.compressedAir)
            addSample(entries, motorized.samples.airCompressorStart)
            addSample(entries, motorized.samples.airCompressorRun)
            addSample(entries, motorized.samples.airCompressorStop)
        end
    end

    local powerTakeOffs = vehicle.spec_powerTakeOffs
    if powerTakeOffs ~= nil and powerTakeOffs.samples ~= nil then
        addSamples(entries, powerTakeOffs.samples.turnedOn, getIsPowerTakeOffRunning)
    end

    local attachable = vehicle.spec_attachable
    if attachable ~= nil and attachable.samples ~= nil then
        addSamples(entries, attachable.samples.active, getIsRattling)
    end

    if vehicle.spec_wheels ~= nil then
        addSamples(entries, vehicle.spec_wheels.surfaceSounds)
    end
    return entries
end


local function open(vehicle)
    local entries = collectSamples(vehicle)
    NearbySound.openVehicles[vehicle] = entries

    for _, entry in ipairs(entries) do
        entry.sample.isLocalSound = false
        if entry.getIsRunning ~= nil and entry.getIsRunning(vehicle)
                and not g_soundManager:getIsSamplePlaying(entry.sample) then
            g_soundManager:playSample(entry.sample)
        end
    end
end

-- Whoever drives the vehicle keeps the sounds the game plays for the driver anyway.
local function close(vehicle)
    local entries = NearbySound.openVehicles[vehicle]
    NearbySound.openVehicles[vehicle] = nil

    for _, entry in ipairs(entries) do
        entry.sample.isLocalSound = true
        if not vehicle.isActiveForLocalSound and g_soundManager:getIsSamplePlaying(entry.sample) then
            g_soundManager:stopSample(entry.sample)
        end
    end
end

local function getDistance(vehicle, camera)
    if vehicle.isDeleted or vehicle.rootNode == nil or vehicle.getLastSpeed == nil then
        return nil
    end

    local distance = calcDistanceFrom(vehicle.rootNode, camera)
    if NearbySound.openVehicles[vehicle] ~= nil then
        distance = distance - NearbySound.HYSTERESIS
    end
    if distance < NearbySound.RANGE and getIsAudible(vehicle) then
        return distance
    end
    return nil
end

local function selectVehicles(camera)
    local candidates = {}
    for _, vehicle in pairs(g_currentMission.vehicleSystem.vehicles) do
        local distance = getDistance(vehicle, camera)
        if distance ~= nil then
            table.insert(candidates, { vehicle = vehicle, distance = distance })
        end
    end
    table.sort(candidates, function(a, b) return a.distance < b.distance end)

    local selected = {}
    for index = 1, math.min(#candidates, NearbySound.MAX_VEHICLES) do
        selected[candidates[index].vehicle] = true
    end
    return selected
end

local function apply(selected)
    local toClose = {}
    for vehicle in pairs(NearbySound.openVehicles) do
        if not selected[vehicle] then
            table.insert(toClose, vehicle)
        end
    end
    for _, vehicle in ipairs(toClose) do
        close(vehicle)
    end

    for vehicle in pairs(selected) do
        if NearbySound.openVehicles[vehicle] == nil then
            open(vehicle)
        end
    end
end

function NearbySound.update(dt)
    if g_dedicatedServer ~= nil or g_currentMission == nil or g_currentMission.vehicleSystem == nil then
        return
    end

    NearbySound.timer = NearbySound.timer + dt
    if NearbySound.timer < NearbySound.INTERVAL then
        return
    end
    NearbySound.timer = 0

    local camera = nil
    if DrivingFeelSettings.getIsMultiplayer() and DrivingFeelSettings.server.nearbySound then
        camera = g_cameraManager:getActiveCamera()
    end
    apply(camera ~= nil and selectVehicles(camera) or {})
end

function NearbySound.reset()
    NearbySound.openVehicles = {}
    NearbySound.timer = 0
end


-- Overwritten function of the vehicle.
function NearbySound.getAreSurfaceSoundsActive(vehicle, superFunc)
    return superFunc(vehicle)
        or (NearbySound.openVehicles[vehicle] ~= nil and vehicle:getLastSpeed() > NearbySound.MIN_SPEED)
end
