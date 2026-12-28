--
-- SettingsTab
--
-- Adds the settings page as a tab of its own to the general settings in the in-game menu.
--
-- OGW
--

SettingsTab = {}

SettingsTab.CATEGORY = "DRIVING_FEEL"
SettingsTab.TITLE = "fg_tabTitle"

local function insertElement(element, parent, position)
    if element.parent ~= nil then
        element.parent:removeElement(element)
    end
    table.insert(parent.elements, position, element)
    element.parent = parent
end

-- The frame resolves both lists by itself in every frame and knows no mod texts or images. An entry of
-- the base game keeps the log clean, the visible title is written in onUpdate.
local function insertHeaderData(position)
    local slice, title = InGameMenuSettingsFrame.HEADER_SLICES[1], InGameMenuSettingsFrame.HEADER_TITLES[1]
    table.insert(InGameMenuSettingsFrame.HEADER_SLICES, position, slice)
    table.insert(InGameMenuSettingsFrame.HEADER_TITLES, position, title)
end

local function setUpFocus(settingsFrame, page, tab)
    local lastGui = FocusManager.currentGui

    local getDescendants = settingsFrame.getDescendants
    settingsFrame.getDescendants = function()
        return page:getDescendants()
    end
    settingsFrame:exposeControlsAsFields(settingsFrame.name)
    settingsFrame.getDescendants = getDescendants

    page:setTarget(settingsFrame, page.target)
    tab:setTarget(settingsFrame, tab.target)

    FocusManager:setGui(settingsFrame.name)
    FocusManager:removeElement(page)
    FocusManager:removeElement(tab)
    FocusManager:loadElementFromCustomValues(page)
    FocusManager:loadElementFromCustomValues(tab)
    FocusManager:setGui(lastGui)
end

-- The paging state counts the visible tabs, its text is the number of the page.
local function getIsOwnState(paging, state)
    local page = InGameMenuSettingsFrame.SUB_CATEGORY[SettingsTab.CATEGORY]
    if paging.texts ~= nil and paging.texts[state] ~= nil then
        return tonumber(paging.texts[state]) == page
    end
    return state == page
end


-- Returns nil as long as the menu is not ready.
function SettingsTab.create()
    local settingsFrame = g_inGameMenu ~= nil and g_inGameMenu.pageSettings or nil
    if settingsFrame == nil or settingsFrame.subCategoryPages == nil or settingsFrame.subCategoryBox == nil then
        return nil
    end

    local settingsPage = SettingsPage.new()
    g_gui:loadGui(Utils.getFilename("gui/SettingsPage.xml", DrivingFeel.MOD_DIRECTORY), "DrivingFeelSettingsPage",
        settingsPage)

    local page, tab = settingsPage.drivingFeelPage, settingsPage.drivingFeelTab
    tab:setText(g_i18n:getText(SettingsTab.TITLE))
    -- setUpFocus makes the frame the target of the tab, so the callback cannot rely on its first argument
    tab.onClickCallback = function()
        SettingsTab.open(settingsPage)
    end
    settingsPage:createRows()
    settingsPage.name = settingsFrame.name

    local position = #settingsFrame.subCategoryPages + 1
    insertElement(page, settingsFrame.subCategoryPages[1].parent, position)
    insertElement(tab, settingsFrame.subCategoryBox, position)
    table.insert(settingsFrame.subCategoryPages, position, page)
    table.insert(settingsFrame.subCategoryTabs, position, tab)
    InGameMenuSettingsFrame.SUB_CATEGORY[SettingsTab.CATEGORY] = position
    insertHeaderData(position)
    settingsFrame:updateAbsolutePosition()

    setUpFocus(settingsFrame, page, tab)
    SettingsTab.addListeners(settingsFrame, settingsPage)

    Logging.info("%sSettings page added at position %d", DrivingFeel.LOG_PREFIX, position)
    return settingsPage
end

function SettingsTab.addListeners(settingsFrame, settingsPage)
    settingsFrame.onFrameOpen = Utils.appendedFunction(settingsFrame.onFrameOpen, function()
        settingsPage.vehicleRows:onOpen()
        settingsPage:updateRows()
    end)

    settingsFrame.update = Utils.appendedFunction(settingsFrame.update, function(frame, dt)
        if getIsOwnState(frame.subCategoryPaging, frame.subCategoryPaging.state) then
            frame.categoryHeaderText:setText(g_i18n:getText(SettingsTab.TITLE))
            settingsPage.vehicleRows:update(dt)
        end
    end)

    local paging = settingsFrame.subCategoryPaging
    paging.onClickCallback = Utils.overwrittenFunction(paging.onClickCallback, function(element, superFunc, state, ...)
        local result = superFunc(element, state, ...)
        if getIsOwnState(paging, state) then
            SettingsTab.onOpen(settingsFrame, settingsPage)
        end
        return result
    end)
end

function SettingsTab.onOpen(settingsFrame, settingsPage)
    settingsFrame:updateAbsolutePosition()
    settingsFrame.categoryHeaderText:setText(g_i18n:getText(SettingsTab.TITLE))
    settingsPage.vehicleRows:onOpen()
    settingsPage:updateRows()
    settingsFrame.settingsSlider:setDataElement(settingsPage.drivingFeelLayout)
end

function SettingsTab.open(settingsPage)
    local settingsFrame = g_inGameMenu.pageSettings
    local paging = settingsFrame.subCategoryPaging

    local ownState = InGameMenuSettingsFrame.SUB_CATEGORY[SettingsTab.CATEGORY]
    for state in ipairs(paging.texts or {}) do
        if getIsOwnState(paging, state) then
            ownState = state
            break
        end
    end

    paging:setState(ownState, true)
    SettingsTab.onOpen(settingsFrame, settingsPage)
end
