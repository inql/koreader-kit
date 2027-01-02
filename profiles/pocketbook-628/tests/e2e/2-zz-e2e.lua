-- e2e check, installed only into the desktop test KOReader: is our home screen shown, with
-- the settings the deploy wrote? Logs, takes screenshots, then quits.
local Device = require("device")
local UIManager = require("ui/uimanager")
local Screen = Device.screen

local OUT = os.getenv("KK_E2E_OUT")
local log = io.open(OUT .. "/log.txt", "a")
local function L(...) log:write(table.concat({ ... }, " "), "\n"); log:flush() end
local function shot(name) UIManager:forceRePaint(); Screen:shot(OUT .. "/" .. name .. ".png") end

Device.canSuspend = function() return false end   -- as KOReader says on a PocketBook

UIManager:scheduleIn(6, function()
    local fm = require("apps/filemanager/filemanager").instance
    L("home", tostring(UIManager:getTopmostVisibleWidget().name))
    L("opds-path", tostring(require("opdsbrowser"):getLocalDownloadPath("Test - Tester", "epub")))
    local FileChooser = require("ui/widget/filechooser")
    for _, d in ipairs({ "applications", "system", "Books" }) do
        L("show-dir", d, tostring(FileChooser:show_dir(d)))
    end
    local sleep = false
    for _, button in ipairs(fm.kkhome:buttons()[1]) do sleep = sleep or button.id == "sleep" end
    L("sleep-button", tostring(sleep))
    shot("home")
    fm.kkhome.page.home.library()
    L("library", fm.file_chooser.path)
    UIManager:scheduleIn(2, function()
        shot("library")
        UIManager:quit()
    end)
end)
