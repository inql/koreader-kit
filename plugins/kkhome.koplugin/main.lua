-- Home screen for koreader-kit: clock, the last three books and a row of apps,
-- with pages for the library, one book and all apps, and lists of authors and series. It
-- lies on top of KOReader's file manager, which shows the folders. Shown at start and
-- after a book is closed. A panel with Wi-Fi, night mode and light comes down from
-- the top, in a book too.
local DIR = debug.getinfo(1, "S").source:match("^@(.*)/[^/]*$")
-- Own module names, so another plugin's "model" or "view" is never picked up.
for _, name in ipairs({ "model", "apps", "stats", "widgets", "view", "panel", "books", "lists", "library", "book", "light" }) do
    package.preload["kkhome/" .. name] = package.preload["kkhome/" .. name] or assert(loadfile(DIR .. "/" .. name .. ".lua"))
end

local ButtonDialog = require("ui/widget/buttondialog")
local Device = require("device")
local Dispatcher = require("dispatcher")
local Event = require("ui/event")
local UIManager = require("ui/uimanager")
local WidgetContainer = require("ui/widget/container/widgetcontainer")
local datetime = require("datetime")
local filemanagerutil = require("apps/filemanager/filemanagerutil")
local lfs = require("libs/libkoreader-lfs")
local light = require("kkhome/light")
local model = require("kkhome/model")

local KKHome = WidgetContainer:extend{ name = "kkhome", is_doc_only = false }

-- KOReader makes a new file manager, and a new plugin instance, after each book.
local session = { show = true }

function KKHome:init()
    Dispatcher:registerAction("kkhome_show", { category = "none", event = "KKHome", title = "Home screen", filemanager = true })
    Dispatcher:registerAction("kkhome_panel", { category = "none", event = "KKPanel", title = "Quick panel", general = true })
    UIManager:nextTick(light.check)
    if self.ui.document then session.show = true end   -- Home comes back when the book is closed
end

-- The file manager is on the screen. Not a tick later: Rakuyomi shows its list of chapters
-- right after the book is closed, and the list has to be above this screen.
function KKHome:onShow()
    if self.ui.document then return end
    -- The house icon in the library opens this screen.
    self.ui.onHome = function() return self:onKKHome() end
    if session.show then self:onKKHome() end
end

-- In a book, a tap or a swipe down at the top opens the panel, the same along the whole
-- edge. KOReader's menu, which opens there by itself, is one tap away: Menu in the panel.
function KKHome:onReaderReady()
    local menu = self.ui.menu
    menu.onTapShowMenu = function() return self:onKKPanel() end
    -- KOReader calls this while the finger still moves, so a slow swipe works too.
    menu.onSwipeShowMenu = function(_, ges)
        if ges.direction ~= "south" then return end
        self.ui:handleEvent(Event:new("HandledAsSwipe"))   -- or the page moves with the finger
        return self:onKKPanel()
    end
    if not Device:isTouchDevice() then return end
    -- In the corners a quick swipe would set the light. Below them it still does.
    local zone = G_defaults:readSetting("DTAP_ZONE_MENU")
    self.ui:registerTouchZones({ { id = "kkhome_top", ges = "swipe",
        screen_zone = { ratio_x = zone.x, ratio_y = zone.y, ratio_w = zone.w, ratio_h = zone.h },
        handler = function(ges) return menu:onSwipeShowMenu(ges) end,
        overrides = { "one_finger_swipe_left_edge_down", "one_finger_swipe_right_edge_down" } } })
end

-- Title, progress and cover of a book. Covers come from CoverBrowser's cache.
local function book(file)
    local out = { title = model.title(file), progress = model.progress(require("ui/widget/booklist").getBookInfo(file)) }
    local ok, cache = pcall(require, "bookinfomanager")
    if not ok then return out end
    local info = cache:getBookInfo(file, true)
    if info then
        out.title = not info.ignore_meta and info.title or out.title
        out.cover = info.cover_bb
        if info.ignore_cover and out.cover then
            out.cover:free()
            out.cover = nil
        end
    end
    return out
end

-- The lights of this device, in its own steps.
local function lights()
    local powerd, out = Device:getPowerDevice(), {}
    if Device:hasFrontlight() then
        out[#out + 1] = { label = "Brightness", min = powerd.fl_min, max = powerd.fl_max,
            get = function() return powerd:frontlightIntensity() end,
            set = function(v) powerd:setIntensity(v) end }
    end
    if Device:hasNaturalLight() then
        out[#out + 1] = { label = "Warmth", min = powerd.fl_warmth_min, max = powerd.fl_warmth_max,
            get = function() return powerd:toNativeWarmth(powerd:frontlightWarmth()) end,
            set = function(v) powerd:setWarmth(powerd:fromNativeWarmth(v)) end }
    end
    return out
end

-- The rows of buttons of the panel. `on` draws a button black.
function KKHome:buttons()
    local out = {}
    -- Opens something of KOReader in place of the panel.
    local function opens(id, label, event)
        return { id = id, label = label, tap = function()
            self:close_panel()
            self.ui:handleEvent(Event:new(event))
        end }
    end
    if self.ui.document then
        out[1] = { id = "home", label = "Home", tap = function()
            self:close_panel()
            self.ui:onHome()
        end }
    end
    if Device:hasWifiToggle() then
        local NetworkMgr = require("ui/network/manager")
        -- KOReader's own menu entry: it also asks when Wi-Fi is on without a network.
        local entry = NetworkMgr:getWifiToggleMenuTable()
        local done = { updateItems = function() if self.panel then self.panel:rebuild() end end }
        out[#out + 1] = { id = "wifi", label = "Wi-Fi", on = NetworkMgr:isWifiOn(),
            tap = function() entry.callback(done) end, hold = function() entry.hold_callback(done) end }
    end
    out[#out + 1] = { id = "night", label = "Night", on = G_reader_settings:isTrue("night_mode"), tap = function()
        self.ui:handleEvent(Event:new("ToggleNightMode"))
        self.panel:rebuild()
    end }
    if Device:canSuspend() then out[#out + 1] = opens("sleep", "Sleep", "RequestSuspend") end
    if self.ui.document then
        -- KOReader's own list of the gestures that are set.
        if Device:isTouchDevice() and self.ui.gestures then out[#out + 1] = opens("gestures", "Gestures", "ShowGestureOverview") end
        return { out, {
            opens("contents", "Contents", "ShowToc"),
            opens("bookmarks", "Bookmarks", "ShowBookmark"),
            opens("search", "Search", "ShowFulltextSearchInput"),
            opens("menu", "Menu", "ShowMenu"),
        } }
    end
    out[#out + 1] = opens("settings", "Settings", "ShowMenu")
    return { out }
end

local function settings() return G_reader_settings:readSetting("kkhome", {}) end

-- What the pages read and call.
function KKHome:actions()
    local a = { ui = self.ui, book = book, settings = settings, tiles = 4 }
    function a.recent(n) return model.recent(require("readhistory").hist, n) end
    function a.apps()
        return model.available(require("kkhome/apps"), function(module) return self.ui[module] ~= nil end,
            settings().folders, function(path) return lfs.attributes(path, "mode") == "directory" end)
    end
    function a.row() return model.row(a.apps(), settings().row, a.tiles) end
    -- The numbers change only while a book is open, or at midnight.
    local facts, facts_day
    function a.fact(id)
        local today = model.midnight(os.time(), 0)
        if facts_day ~= today then facts, facts_day = require("kkhome/stats")(os.time()), today end
        return facts[id]
    end
    -- Put an app on the home screen, or take it off.
    function a.toggle_tile(app)
        settings().row = model.toggle(a.row(), app.id)
        self.page:rebuild()
    end
    function a.ask_tile(app)
        local row, dialog = a.row(), nil
        local there = not model.without({ app }, row)[1]
        local full = not there and #row >= a.tiles
        dialog = ButtonDialog:new{ title = app.label, title_align = "center", buttons = { { {
            text = there and "Take off the home screen" or full and "No room on the home screen" or "Put on the home screen",
            enabled = not full,
            callback = function()
                UIManager:close(dialog)
                a.toggle_tile(app)
            end,
        } } } }
        UIManager:show(dialog)
    end
    function a.battery()
        local powerd = Device:getPowerDevice()
        local level = powerd:getCapacity()
        return powerd:getBatterySymbol(powerd:isCharged(), powerd:isCharging(), level) .. " " .. level .. "%"
    end
    -- KOReader's own view of the folders.
    function a.library()
        local home, chooser = filemanagerutil.getHomeFolder(), self.ui.file_chooser
        self:close()
        if not model.inside(chooser.path, home) then chooser:changeToPath(home) end   -- after News or Files
    end
    function a.library_links()
        local links = {}
        if pcall(require, "bookinfomanager") then   -- CoverBrowser is on
            local Lists = require("kkhome/lists")
            for _, key in ipairs({ "authors", "series" }) do
                links[#links + 1] = { label = Lists.titles[key], callback = function()
                    self.list = Lists.open(self.ui, key, function() self.list = nil end)
                end }
            end
        end
        links[#links + 1] = { label = "Library", callback = a.open_library }
        return links
    end
    function a.open_library()
        if not pcall(require, "bookinfomanager") then return a.library() end
        self.library = require("kkhome/library").open(a)
    end
    function a.close_library()
        local changed = self.library.changed
        self.library:close()
        self.library = nil
        if changed then self:update_page() end
    end
    function a.show_book(file)
        self.book = require("kkhome/book").open(a, file, self.library and "Library" or "Home")
    end
    function a.close_book()
        local page = self.book
        self.book = nil
        page:close()
        if not page.changed then return end
        if self.library then return self.library:update() end
        self:update_page()
        self.ui.file_chooser:refreshPath()
    end
    -- KOReader's long-press menu of a book, from its search results.
    function a.book_menu(file, update)
        local FileSearcher, searcher = require("apps/filemanager/filemanagerfilesearcher"), self.ui.filesearcher
        FileSearcher.search_results = FileSearcher.search_results or {}   -- "Delete" looks into it
        local results = { ui = self.ui, item_table = {}, close_callback = a.library,
            updateItems = update, resetBookInfoCache = require("ui/widget/booklist").resetBookInfoCache,
            _manager = { ui = self.ui, file_dialog_added_buttons = searcher.file_dialog_added_buttons, updateItemTable = update } }
        FileSearcher.onMenuHold(results, { path = file, is_file = true, idx = 0 })
        local dialog = results.file_dialog
        if not dialog then return end
        -- CoverBrowser's buttons (ignore or refresh a cover) ask the searcher for its results.
        local before, on_close = searcher.booklist_menu, dialog.onCloseWidget
        searcher.booklist_menu = results
        dialog.onCloseWidget = function(...)
            searcher.booklist_menu = before
            return on_close(...)
        end
    end
    function a.open_book(file)
        self:close()
        self.ui:openFile(file)
    end
    function a.open_app(app)
        if app.path then
            self:close()
            self.ui.file_chooser:changeToPath(app.path)
        elseif app.event then
            self.ui:handleEvent(Event:new(app.event))
        else
            local plugin = self.ui[app.module]
            plugin[app.method](plugin)
        end
    end
    function a.all_apps(pick)
        self.apps_page = require("kkhome/view").Apps:new{ home = a, pick = pick }
        UIManager:show(self.apps_page, "ui")
    end
    function a.close_apps()
        UIManager:close(self.apps_page, "ui")
        self.apps_page = nil
    end
    function a.time() return datetime.secondsToHour(os.time(), G_reader_settings:isTrue("twelve_hour_clock")) end
    function a.open_panel() self:onKKPanel() end
    function a.close_panel() self:close_panel() end
    -- The user's gestures for the library (corner taps, swipes) work on a page too. The
    -- gestures plugin registers them on the page. KOReader sends their actions only to
    -- the page on top, so the page hands them on, but not touches and keys: these
    -- would reach the library below.
    function a.add_gestures(page)
        local gestures = self.ui.gestures
        if not gestures then return end
        gestures.ui = page
        gestures:initGesture()
        gestures.ui = self.ui
        page.active_widgets = { { handleEvent = function(_, event)
            if event.handler == "onGesture" or event.handler:find("^onKey") then return end
            self.ui:handleEvent(event)
            return true -- or the page below this one hands it on a second time
        end } }
    end
    function a.buttons() return self:buttons() end
    a.lights = lights
    return a
end

-- Make missing covers in the background, and draw the screen again when one is ready.
function KKHome:fetch_covers()
    if self.poll then UIManager:unschedule(self.poll) end
    local ok, cache = pcall(require, "bookinfomanager")
    if not ok then return end
    local missing_covers = require("kkhome/books").missing_covers
    local l = self.page.l
    local specs = { max_cover_w = l.cover_w, max_cover_h = l.cover_h }
    local files = model.recent(require("readhistory").hist, 3)
    local asked, tries = false, 0
    local missing, shown = missing_covers(files, specs)
    self.poll = function()
        local state
        missing, state = missing_covers(files, specs)
        if state ~= shown then
            shown = state
            self.page:rebuild()
        end
        -- A second job would stop the one CoverBrowser runs for the library, so wait for it.
        if not asked and #missing > 0 and not cache:isExtractingInBackground() then
            asked = true
            cache:extractInBackground(missing)
        end
        tries = tries + 1
        if #missing > 0 and tries < 60 then UIManager:scheduleIn(1, self.poll) end
    end
    if #missing > 0 then UIManager:scheduleIn(1, self.poll) end
end

-- A book was changed on a page above this one.
function KKHome:update_page()
    self.page:rebuild()
    self:fetch_covers()
end

function KKHome:onKKHome()
    if self.page or self.ui.document then return true end
    session.show = false
    self.page = require("kkhome/view").Home:new{ home = self:actions() }
    UIManager:show(self.page, "full")
    self:fetch_covers()
    self.tick = function()
        self.page:tick()
        self:schedule_tick()
    end
    self:schedule_tick()
    return true
end

-- The screen was turned. KOReader tells only the book or the file manager, not the
-- windows above it.
function KKHome:onSetDimensions()
    self:close_panel()
    if self.list then self.list:close() end
    self.list = nil
    if not self.page then return end
    for _, page in ipairs({ "page", "library", "apps_page", "book" }) do
        if self[page] then self[page]:onSetDimensions() end
    end
    self:fetch_covers()
end

function KKHome:schedule_tick() UIManager:scheduleIn(model.next_minute(os.time()), self.tick) end

function KKHome:onKKPanel()
    if self.panel then return true end
    self.panel = require("kkhome/panel"):new{ home = self:actions() }
    UIManager:show(self.panel, "ui", self.panel.box)
    return true
end

function KKHome:close_panel()
    if not self.panel then return end
    local panel = self.panel
    self.panel = nil
    UIManager:close(panel, "ui", panel.box)
end

function KKHome:close()
    self:close_panel()
    for _, job in ipairs({ "tick", "poll" }) do
        if self[job] then UIManager:unschedule(self[job]) end
        self[job] = nil
    end
    if self.book then self.book:close() end
    if self.list then self.list:close() end
    if self.library then self.library:close() end
    if self.apps_page then UIManager:close(self.apps_page) end
    if self.page then UIManager:close(self.page, "full") end
    self.page, self.apps_page, self.list, self.library, self.book = nil, nil, nil, nil, nil
end

-- "Show folder" in a long-press menu: the library must be visible. The OPDS catalog goes
-- to the folder of a downloaded book too, when it closes: there the page stays.
function KKHome:onPathChanged()
    local opds = self.ui.opds
    if self.page and not (opds and opds.last_downloaded_file) then self:close() end
end

-- No clock and light updates while asleep.
function KKHome:onSuspend()
    light.stop()
    if self.tick then UIManager:unschedule(self.tick) end
end
function KKHome:onResume()
    light.check()
    if self.tick then
        UIManager:unschedule(self.tick)
        self.tick()
    end
end
function KKHome:onCloseWidget() self:close() end

return KKHome
