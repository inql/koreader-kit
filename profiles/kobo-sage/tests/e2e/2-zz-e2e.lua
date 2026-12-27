-- e2e check, installed only into the desktop test KOReader: are ZenOS and Ink Away
-- loaded, with the settings the deploy wrote, and does a book open with the back
-- button and the dictionary? Logs, takes screenshots, then quits.
local Screen = require("device").screen
local UIManager = require("ui/uimanager")

local OUT = os.getenv("KK_E2E_OUT")
local log = io.open(OUT .. "/log.txt", "a")
local function L(...) log:write(table.concat({ ... }, " "), "\n"); log:flush() end

UIManager:scheduleIn(6, function()
    local PL = require("pluginloader")
    L("inkaway-loaded", tostring(PL:getPluginInstance("ink-away") ~= nil))
    L("zenos-loaded", tostring(PL:getPluginInstance("zenos") ~= nil))
    L("palm", tostring(G_reader_settings:readSetting("inkaway_palm_reject")))
    L("finger", tostring(G_reader_settings:readSetting("inkaway_finger_mode")))
    L("opds-path", tostring(require("opdsbrowser"):getLocalDownloadPath("Test - Tester", "epub")))
    local FileChooser = require("ui/widget/filechooser")
    for _, d in ipairs({ "My Notebooks", "Exported Annotations", "Exported Notebooks", "fonts", "Aso, Haro" }) do
        L("show-dir", d, tostring(FileChooser:show_dir(d)))
    end
    UIManager:forceRePaint()
    Screen:shot(OUT .. "/home.png")
    require("apps/reader/readerui"):showReader(os.getenv("KK_E2E_BOOK"))
end)

UIManager:scheduleIn(12, function()
    local dict = require("apps/reader/readerui").instance.dictionary
    local show = dict.showDict
    function dict:showDict(word, results, ...)
        local found = 0
        for _, r in ipairs(results or {}) do if not r.no_result then found = found + 1 end end
        L("dict", tostring(found))
        return show(self, word, results, ...)
    end
    dict:onLookupWord("dom")
end)

UIManager:scheduleIn(17, function()
    UIManager:forceRePaint()
    Screen:shot(OUT .. "/dict.png")
    UIManager:quit()
end)
