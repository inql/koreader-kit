-- e2e check, installed only into the desktop test KOReader: is ZenOS loaded with
-- the settings the deploy wrote? Logs, takes screenshots, then quits.
local Screen = require("device").screen
local UIManager = require("ui/uimanager")

local OUT = os.getenv("KK_E2E_OUT")
local log = io.open(OUT .. "/log.txt", "a")
local function L(...) log:write(table.concat({ ... }, " "), "\n"); log:flush() end
local function shot(name) UIManager:forceRePaint(); Screen:shot(OUT .. "/" .. name .. ".png") end

UIManager:scheduleIn(6, function()
    local PL = require("pluginloader")
    L("zenos-loaded", tostring(PL:getPluginInstance("zenos") ~= nil))
    L("opds-path", tostring(require("opdsbrowser"):getLocalDownloadPath("Test - Tester", "epub")))
    local FileChooser = require("ui/widget/filechooser")
    for _, d in ipairs({ "applications", "system", "Books" }) do
        L("show-dir", d, tostring(FileChooser:show_dir(d)))
    end
    -- The Library tab, bottom left. The first tap closes the desktop's color popup.
    local Event, Geom = require("ui/event"), require("ui/geometry")
    local pos = Geom:new{ x = math.floor(Screen:getWidth() * 0.11), y = math.floor(Screen:getHeight() * 0.95), w = 0, h = 0 }
    local function tap() UIManager:sendEvent(Event:new("Gesture", { ges = "tap", time = 0, pos = pos })) end
    tap()
    UIManager:scheduleIn(1, function() shot("home"); tap() end)
    UIManager:scheduleIn(4, function()
        shot("library")
        UIManager:quit()
    end)
end)
