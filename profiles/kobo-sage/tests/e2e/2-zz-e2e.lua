-- e2e check, installed only into the desktop test KOReader: are ZenOS and Ink Away
-- loaded, with the settings the deploy wrote, and does a book open with the
-- dictionary, and does Home in the top menu close it? Logs, takes screenshots, then quits.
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
    UIManager:forceRePaint()
    Screen:shot(OUT .. "/home.png")
end)

local function shot_tab(id, name)
    local fm = require("apps/filemanager/filemanager").instance
    rawget(_G, "__ZEN_UI_NAVBAR_OPEN_TAB")(id)
    UIManager:forceRePaint()
    Screen:shot(OUT .. "/" .. name .. ".png")
    return fm
end

UIManager:scheduleIn(8, function() L("library", shot_tab("books", "library").file_chooser.path) end)

UIManager:scheduleIn(9, function() L("news", shot_tab("news", "news").file_chooser.path) end)

UIManager:scheduleIn(10, function()
    local fm = shot_tab("folder", "files")
    L("files", fm.file_chooser.path)
    for _, item in ipairs(fm.file_chooser.item_table) do L("file-row", item.text) end
    fm.menu:onShowMenu()
    local ids = {}
    for _, tab in ipairs(fm.menu.tab_item_table) do ids[#ids + 1] = tostring(tab.id or tab.icon) end
    L("menu", table.concat(ids, " "))
end)

UIManager:scheduleIn(12, function()
    local fm = require("apps/filemanager/filemanager").instance
    UIManager:forceRePaint()
    Screen:shot(OUT .. "/menu.png")
    fm.menu:onCloseFileManagerMenu()
    require("apps/reader/readerui"):showReader(os.getenv("KK_E2E_BOOK"))
end)

UIManager:scheduleIn(18, function()
    local ui = require("apps/reader/readerui").instance
    L("reader-font", tostring(ui.font.font_face))
    local dict = ui.dictionary
    local show = dict.showDict
    function dict:showDict(word, results, ...)
        local found = 0
        for _, r in ipairs(results or {}) do if not r.no_result then found = found + 1 end end
        L("dict", tostring(found))
        return show(self, word, results, ...)
    end
    dict:onLookupWord("dom")
end)

UIManager:scheduleIn(23, function()
    UIManager:forceRePaint()
    Screen:shot(OUT .. "/dict.png")
    local ReaderUI = require("apps/reader/readerui")
    local ui = ReaderUI.instance
    UIManager:close(ui.dictionary.dict_window)
    UIManager:forceRePaint()
    Screen:shot(OUT .. "/book.png")
    ui.menu:onShowMenu()
    UIManager:forceRePaint()
    Screen:shot(OUT .. "/book-menu.png")
    for _, tab in ipairs(ui.menu.tab_item_table) do
        if tab.id == "zen_library_home" then tab.callback() break end
    end
end)

UIManager:scheduleIn(26, function()
    L("home-closes-book", tostring(require("apps/reader/readerui").instance == nil
        and require("apps/filemanager/filemanager").instance ~= nil))
    L("appstore-loaded", tostring(require("pluginloader"):getPluginInstance("appstore") ~= nil))
    UIManager:quit()
end)
