--
-- PressureSound
--
-- Sound of the air while the tyre pressure moves. Every computer plays it on its own from the pressure and
-- the direction the server sends, so everybody near the vehicle hears it. The files come from the vehicle,
-- vehicles without any use sounds of the base game.
--
-- OGW
--

PressureSound = {}

PressureSound.FILE_NAME = "sounds/tyrePressure.xml"
PressureSound.DEFAULT_RANGE = 25

-- The sound runs for up to two minutes, in the cab it stays in the background.
PressureSound.INDOOR_VOLUME = 0.5

local VEHICLE_KEY = "vehicle.variableTirePressure"
local DEFAULT_KEY = "tyrePressure"

local SAMPLES = {
    { id = "deflate", element = "emptySound", loops = 0 },
    { id = "inflate", element = "fillSound", loops = 0 },
    { id = "stop", element = "stopSound", loops = 1 },
}


local function loadSample(vehicle, xmlFile, key, baseDirectory, definition, range)
    local sample = g_soundManager:loadSampleFromXML(xmlFile, key, definition.element, baseDirectory,
        vehicle.components, definition.loops, AudioGroup.VEHICLE, vehicle.i3dMappings, vehicle)
    if sample == nil then
        return nil
    end

    sample.indoorAttributes.volume = math.min(sample.indoorAttributes.volume, PressureSound.INDOOR_VOLUME)
    if sample.outerRadius ~= range then
        sample.outerRadius = range
        g_soundManager:createAudioSource(sample, sample.filename)
    end
    return sample
end

-- Without both loops the vehicle counts as one without sounds, a mix would not fit together.
local function getHasOwnSounds(xmlFile)
    return xmlFile:hasProperty(VEHICLE_KEY .. ".emptySound#file") and xmlFile:hasProperty(VEHICLE_KEY .. ".fillSound#file")
end


-- The vehicle file is only sure to be there while loading.
function PressureSound.initialize(vehicle, pressure)
    pressure.samples = {}
    pressure.playingSample = nil
    if g_dedicatedServer ~= nil or not vehicle.isClient then
        return
    end

    local range = vehicle.xmlFile:getFloat(VEHICLE_KEY .. "#soundMaxDistance", PressureSound.DEFAULT_RANGE)
    if getHasOwnSounds(vehicle.xmlFile) then
        for _, definition in ipairs(SAMPLES) do
            pressure.samples[definition.id] = loadSample(vehicle, vehicle.xmlFile, VEHICLE_KEY,
                vehicle.baseDirectory, definition, range)
        end
        return
    end

    local xmlFile = XMLFile.loadIfExists("drivingFeelTyrePressure", DrivingFeel.MOD_DIRECTORY .. PressureSound.FILE_NAME)
    if xmlFile ~= nil then
        for _, definition in ipairs(SAMPLES) do
            pressure.samples[definition.id] = loadSample(vehicle, xmlFile, DEFAULT_KEY,
                DrivingFeel.MOD_DIRECTORY, definition, range)
        end
        xmlFile:delete()
    end
end

function PressureSound.delete(pressure)
    if pressure ~= nil and pressure.samples ~= nil then
        g_soundManager:deleteSamples(pressure.samples)
        pressure.samples = {}
        pressure.playingSample = nil
    end
end


-- The server only moves the pressure of an active vehicle. Once the driver has left, the pressure rests.
local function getCurrentSample(vehicle, pressure)
    if not vehicle.isActive or pressure.step == nil or pressure.target == nil then
        return nil
    end

    local targetStep = pressure.target * TyrePressure.NUM_STEPS
    if targetStep < pressure.step then
        return pressure.samples.deflate
    elseif targetStep > pressure.step and TyrePressure.getCanInflate(vehicle) then
        return pressure.samples.inflate
    end
    return nil
end

-- A vehicle that makes a sound stays awake, so the sound also ends when nobody uses the vehicle any more.
function PressureSound.update(vehicle, pressure)
    if pressure == nil then
        return
    end

    local sample = getCurrentSample(vehicle, pressure)
    if sample ~= pressure.playingSample then
        if pressure.playingSample ~= nil then
            g_soundManager:stopSample(pressure.playingSample)
        end
        if sample ~= nil then
            g_soundManager:playSample(sample)
        elseif pressure.samples.stop ~= nil then
            g_soundManager:playSample(pressure.samples.stop)
        end
        pressure.playingSample = sample
    end
    if sample ~= nil then
        vehicle:raiseActive()
    end
end
