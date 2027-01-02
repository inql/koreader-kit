-- e2e check, installed only into the desktop test KOReader: are our home screen and Ink
-- Away loaded, with the settings the deploy wrote, and ZenOS gone? Does a book open with the
-- dictionary, and does Home in the panel close it? Logs, takes screenshots, then quits.
local Screen = require("device").screen
local UIManager = require("ui/uimanager")

local OUT = os.getenv("KK_E2E_OUT")
local log = io.open(OUT .. "/log.txt", "a")
local function L(...) log:write(table.concat({ ... }, " "), "\n"); log:flush() end

local function top() return tostring(UIManager:getTopmostVisibleWidget().name) end

UIManager:scheduleIn(6, function()
    L("home", top())
    L("light", tostring(G_reader_settings:readSetting("kkhome_light_since")))
    local PL = require("pluginloader")
    L("inkaway-loaded", tostring(PL:getPluginInstance("ink-away") ~= nil))
    L("zenos-loaded", tostring(PL:getPluginInstance("zenos") ~= nil))
    L("palm", tostring(G_reader_settings:readSetting("inkaway_palm_reject")))
    L("finger", tostring(G_reader_settings:readSetting("inkaway_finger_mode")))
    L("opds-path", tostring(require("opdsbrowser"):getLocalDownloadPath("Test - Tester", "epub")))
    UIManager:forceRePaint()
    Screen:shot(OUT .. "/home.png")
end)

-- What the sensor sends when the Kobo is turned: 2 is upside down, 1 is sideways.
local function turn(position)
    local Input = require("device").input
    local event = Input:handleGyroEv({ value = position })
    if event then UIManager:sendEvent(event) end
    return tostring(Screen:getRotationMode())
end
UIManager:scheduleIn(7, function() L("turned", turn(2), turn(1)) end)

-- Opens a folder from the home screen, as a tap on its tile does.
local function shot_folder(name, open)
    local fm = require("apps/filemanager/filemanager").instance
    fm:onHome()
    local home = fm.kkhome.page.home
    open(home)
    UIManager:forceRePaint()
    Screen:shot(OUT .. "/" .. name .. ".png")
    L(name, fm.file_chooser.path)
    return fm
end

local function tile(id)
    return function(home)
        for _, app in ipairs(home.apps()) do if app.id == id then home.open_app(app) end end
    end
end

UIManager:scheduleIn(8, function()
    shot_folder("library", function(home)
        local ids = {}
        for _, app in ipairs(home.apps()) do ids[#ids + 1] = app.id end
        L("apps", table.concat(ids, " "))
        home.library()
    end)
end)

UIManager:scheduleIn(9, function() shot_folder("news", tile("news")) end)

UIManager:scheduleIn(10, function()
    local fm = shot_folder("files", tile("files"))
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
    local fonts = require("document/credocument"):engineInit().getFontFaces()
    L("reader-font", tostring(ui.font.font_face), tostring(require("util").arrayContains(fonts, ui.font.font_face) ~= false))
    L("turned-book", tostring(Screen:getRotationMode()))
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
    ui.kkhome:onKKPanel()
    UIManager:forceRePaint()
    Screen:shot(OUT .. "/book-panel.png")
    for _, button in ipairs(ui.kkhome:buttons()[1]) do
        if button.id == "home" then button.tap() break end
    end
end)

UIManager:scheduleIn(26, function()
    L("home-closes-book", tostring(require("apps/reader/readerui").instance == nil
        and require("apps/filemanager/filemanager").instance ~= nil and top() == "kkhome"))
    L("turned-home", tostring(Screen:getRotationMode()))
    L("appstore-loaded", tostring(require("pluginloader"):getPluginInstance("appstore") ~= nil))
    UIManager:quit()
end)
