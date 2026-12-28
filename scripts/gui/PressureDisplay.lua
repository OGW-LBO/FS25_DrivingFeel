--
-- PressureDisplay
--
-- Shows the tyre pressure in the dial of the speed meter. The Coworker HUD has a bar of its own for such
-- values: it asks for the text and takes the display over as soon as its bar is drawn.
--
-- OGW
--

PressureDisplay = {}

-- Reference pixels of the dial, between the speed and the scale of the engine speed.
PressureDisplay.DIAL_SIZE = 232
PressureDisplay.TEXT_SIZE = 10
PressureDisplay.OFFSET_Y = 31

PressureDisplay.isTakenOver = false


function PressureDisplay.reset()
    PressureDisplay.isTakenOver = false
end

-- Called by the Coworker HUD while it draws its bar.
function PressureDisplay.takeOver()
    PressureDisplay.isTakenOver = true
end

-- Nil for vehicles without a pressure system and with the original tyres.
function PressureDisplay.getText(vehicle)
    local spec = vehicle ~= nil and DrivingFeelVehicle.getSpec(vehicle) or nil
    local bar = spec ~= nil and TyrePressure.getBar(spec.pressure) or nil
    if bar == nil then
        return nil
    end
    return string.format(g_i18n:getText("fg_hud_pressure"), g_i18n:formatNumber(bar, 1))
end

function PressureDisplay.draw()
    local hud = g_currentMission.hud
    if PressureDisplay.isTakenOver or hud == nil or not hud.isVisible or g_gui:getIsGuiVisible() then
        return
    end

    local speedMeter = hud.speedMeter
    local dial = speedMeter ~= nil and speedMeter.vehicle ~= nil and speedMeter.speedBg or nil
    if dial == nil or dial.height <= 0 then
        return
    end
    local text = PressureDisplay.getText(speedMeter.vehicle)
    if text == nil then
        return
    end

    local scale = dial.height / PressureDisplay.DIAL_SIZE
    local x = dial.x + (speedMeter.speedGaugeCenterOffsetX or dial.width * 0.5)
    local y = dial.y + (speedMeter.speedGaugeCenterOffsetY or dial.height * 0.5)
    setTextBold(false)
    setTextAlignment(RenderText.ALIGN_CENTER)
    setTextColor(1, 1, 1, 1)
    renderText(x, y + PressureDisplay.OFFSET_Y * scale, PressureDisplay.TEXT_SIZE * scale, text)
    setTextAlignment(RenderText.ALIGN_LEFT)
end
