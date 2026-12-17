--
-- GroundTuning
--
-- Grip factor for the ground below a wheel. It comes on top of the friction the tyre types of the game
-- already have for road, terrain and field.
--
-- OGW
--

GroundTuning = {}

GroundTuning.ASPHALT = 1
GroundTuning.DIRT = 2
GroundTuning.FIELD = 3
GroundTuning.OTHER = 4

-- depth above which the terrain counts as soft, the same limit as in WheelsUtil.getGroundType
GroundTuning.SOFT_DEPTH = 0.8

GroundTuning.PAVED_MATERIAL = "asphalt"


-- Maps number their terrain materials freely, the name comes from the surface sounds.
function GroundTuning.getIsPaved(materialId)
    if GroundTuning.pavedMaterials == nil then
        GroundTuning.pavedMaterials = {}
        for _, surfaceSound in pairs(g_currentMission.surfaceSounds or {}) do
            if surfaceSound.name == GroundTuning.PAVED_MATERIAL and surfaceSound.materialId ~= nil then
                GroundTuning.pavedMaterials[surfaceSound.materialId] = true
            end
        end
    end
    return materialId ~= nil and GroundTuning.pavedMaterials[materialId] == true
end

function GroundTuning.getGround(physics)
    if physics.contact == WheelContactType.OBJECT then
        return GroundTuning.ASPHALT
    elseif physics.contact ~= WheelContactType.GROUND then
        return GroundTuning.OTHER
    elseif physics.densityType ~= FieldGroundType.NONE then
        return GroundTuning.FIELD
    elseif GroundTuning.getIsPaved(physics.lastTerrainAttribute) then
        return GroundTuning.ASPHALT
    elseif (physics.groundDepth or 0) > GroundTuning.SOFT_DEPTH then
        return GroundTuning.FIELD
    end
    return GroundTuning.DIRT
end

function GroundTuning.getFactor(physics, values, wetness)
    local ground = GroundTuning.getGround(physics)
    if ground == GroundTuning.ASPHALT then
        return values.groundAsphalt * MathUtil.lerp(1, values.wetRoad, wetness)
    elseif ground == GroundTuning.DIRT then
        return values.groundDirt * MathUtil.lerp(1, values.wetRoad, wetness)
    elseif ground == GroundTuning.FIELD then
        return values.groundField * MathUtil.lerp(1, values.wetField, wetness)
    end
    return 1
end
