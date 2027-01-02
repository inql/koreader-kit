-- Test steps, copied only into the test KOReader by run.sh. Taps go through
-- KOReader's own input events, at the place where the widget was drawn.
local Event = require("ui/event")
local Geom = require("ui/geometry")
local Screen = require("device").screen
local UIManager = require("ui/uimanager")
local OUT = os.getenv("KK_E2E_OUT")
local BOOKS = G_reader_settings:readSetting("home_dir")
local log = io.open(OUT .. "/log.txt", "a")
local function L(...) log:write(table.concat({ ... }, " "), "\n"); log:flush() end

local function top()
    for i = #UIManager._window_stack, 1, -1 do
        local w = UIManager._window_stack[i].widget
        if not w.toast then return w end
    end
end
local function fm() return require("apps/filemanager/filemanager").instance end
local function name(w) return w and (w == fm() and "library" or tostring(w.name)) end
local function reader() return require("apps/reader/readerui").instance end
local function shot(n)
    UIManager:forceRePaint()
    Screen:shot(OUT .. "/" .. n .. ".png")
end
-- Is the screen the same after everything is drawn again? If not, something was left on it.
local function clean()
    local function pixels() return require("ffi").string(Screen.bb.data, Screen.bb.stride * Screen.bb.h) end
    local before = pixels()
    UIManager:setDirty("all", "full")
    UIManager:forceRePaint()
    return tostring(before == pixels())
end
local function point(x, y) return Geom:new{ x = x, y = y, w = 0, h = 0 } end
local function gesture(ges, pos, direction, end_pos)
    UIManager:sendEvent(Event:new("Gesture", { ges = ges, time = require("ui/time").now(), pos = pos,
        direction = direction, end_pos = end_pos, distance = Screen:getWidth() / 3 }))
end
local function tap(x, y) gesture("tap", point(x, y)) end
-- Every widget below `w` for which `want` is true.
local function find(w, want, out)
    out = out or {}
    if not w then return out end
    if want(w) then out[#out + 1] = w end
    for _, child in ipairs(w) do if type(child) == "table" then find(child, want, out) end end
    return out
end
-- Tap the tappable widget that holds this text.
local function tap_text(s)
    for _, t in ipairs(find(top(), function(w) return w.callback and w.ges_events end)) do
        if #find(t, function(w) return w.text and w.text:find(s, 1, true) == 1 end) > 0 then
            L("tap", s, t.dimen.x, t.dimen.y, t.dimen.w, t.dimen.h)
            tap(t.dimen.x + t.dimen.w / 2, t.dimen.y + t.dimen.h / 2)
            return
        end
    end
    L("no-tap", s)
end
-- The point at a share of the width of the brightness bar.
local function on_bar(share)
    local d = find(top(), function(w) return w.light and w.set end)[1].dimen
    return point(d.x + d.w * share, d.y + d.h / 2)
end
local function lights()
    local out = {}
    for _, bar in ipairs(find(top(), function(w) return w.light and w.set end)) do out[#out + 1] = tostring(bar.light.get()) end
    return table.concat(out, " ")
end
-- The lines of a KOReader menu: text and count.
local function entries()
    local out = {}
    for i, item in ipairs(top().item_table) do out[i] = item.text .. " " .. tostring(item.mandatory) end
    return table.concat(out, ", ")
end
local function books()
    local out = {}
    for i, item in ipairs(top().item_table) do out[i] = item.path:match("([^/]+)%.epub$") end
    return table.concat(out, " ")
end
local function tap_entry(s)
    local d = find(top(), function(w) return w.entry and w.entry.text == s and w.ges_events end)[1].dimen
    tap(d.x + d.w / 2, d.y + d.h / 2)
end
-- The labels under the covers in the library, and how many books it has.
local function tiles()
    local out = {}
    for i, tile in ipairs(find(top(), function(w) return w.hold_callback and w.ges_events end)) do out[i] = tile[1][2][1].text end
    return table.concat(out, " ")
end
local function count() return find(top(), function(w) return type(w.text) == "string" and w.text:match("^%d+ books?$") end)[1] end
local function total() return count().text end
local function swipe(direction) gesture("swipe", point(Screen:getWidth() / 2, Screen:getHeight() / 2), direction) end
local function hold_tile(s)
    for _, tile in ipairs(find(top(), function(w) return w.hold_callback and w.ges_events end)) do
        if tile[1][2][1].text:find(s, 1, true) then return gesture("hold", point(tile.dimen.x + 9, tile.dimen.y + 9)) end
    end
end
-- Close whatever an app opened, back to the page below it.
local function close_to(page)
    while top() ~= fm() and name(top()) ~= page do UIManager:close(top()) end
end

-- Set KOReader's clock to this time, and wake up as after a sleep.
local real_time = os.time
local function wake_at(day, hour, min, sec)
    local d = os.date("*t", real_time())
    local shift = real_time{ year = d.year, month = d.month, day = d.day + day, hour = hour, min = min, sec = sec } - real_time()
    rawset(os, "time", function(t) return t and real_time(t) or real_time() + shift end)
    UIManager:broadcastEvent(Event:new("Suspend"))
    UIManager:broadcastEvent(Event:new("Resume"))
end
local powerd = require("device"):getPowerDevice()
local function light_now()
    return powerd:frontlightIntensity() .. " " .. powerd:toNativeWarmth(powerd:frontlightWarmth()) .. " "
        .. tostring(G_reader_settings:isTrue("night_mode"))
end

local function images(n) return function() return #find(top(), function(w) return w.image end) >= n end end
local function opened_app() return name(top()) ~= "kkhome_apps" end
-- The texts on a page, without icons.
local function texts()
    local out = {}
    for _, w in ipairs(find(top(), function(w) return type(w.text) == "string" and w.text ~= "" end)) do out[#out + 1] = w.text end
    return table.concat(out, " | ")
end
local function closed_book() return not reader() and name(top()) == "kkhome" end

-- Read 42 minutes today, and on the two days before, and once last week.
local function history()
    local db = require("lua-ljsqlite3/init").open(require("datastorage"):getSettingsDir() .. "/statistics.sqlite3")
    local d = os.date("*t")
    db:exec("INSERT INTO book (id, title, authors, pages) VALUES (1, 'Rain', 'Ann Bell', 9)")
    for _, back in ipairs({ 0, 1, 2, 5 }) do
        db:exec(("INSERT INTO page_stat_data VALUES (1, 1, %d, 2520, 9)"):format(
            back == 0 and os.time() or os.time{ year = d.year, month = d.month, day = d.day - back, hour = 12 }))
    end
    db:close()
end

-- What to wait for, as seconds or as a function (10 seconds at most), and what to do then.
-- The labels of the tiles on the home screen or the apps page.
local function apps()
    local out = {}
    for _, tile in ipairs(find(top(), function(w) return w.hold_callback and w.ges_events and w[1][1] and #w[1][1] == 3 end)) do
        out[#out + 1] = tile[1][1][3].text
    end
    return table.concat(out, ", ")
end
local function hold_app(s)
    for _, tile in ipairs(find(top(), function(w) return w.hold_callback and w.ges_events end)) do
        if #find(tile, function(w) return w.text == s end) > 0 then
            return gesture("hold", point(tile.dimen.x + tile.dimen.w / 2, tile.dimen.y + tile.dimen.h / 2))
        end
    end
end

local function has(plugin) return require("pluginloader"):getPluginInstance(plugin) ~= nil end
local function from_top(ges) gesture(ges, point(Screen:getWidth() / 2, 9), "south") end
-- Messages that a plugin shows over its first page.
local function close_message()
    while top().name == nil and top() ~= fm() do UIManager:close(top()) end
end

local steps = {
    -- The statistics plugin shows a message at its very first start.
    { function() return fm() and name(top()) == "nil" end, function()
        if name(top()) == "nil" then UIManager:close(top()) end
        history()
    end },
    { images(3), function()
        local page = top()
        L("start", name(page))
        L("covers", #find(page, function(w) return w.image end))
        L("fits", tostring(page[1][1][1]:getSize().h <= Screen:getHeight()))
        shot("1-home")
        tap_text("All")
    end },
    { 0.5, function()
        L("all", name(top()))
        L("apps-fit", tostring(top()[1][1][1]:getSize().h <= Screen:getHeight()))
        shot("2-apps")
        tap_text("Sudoku")
    end },
    { opened_app, function()
        L("sudoku-opens", tostring(name(top()) ~= "kkhome_apps"))
        shot("3-sudoku")
        close_to("kkhome_apps")
        tap_text("Minesweeper")
    end },
    { opened_app, function()
        L("minesweeper-opens", tostring(name(top()) ~= "kkhome_apps"))
        shot("4-minesweeper")
        close_to("kkhome_apps")
        tap_text("App Store")
    end },
    { opened_app, function()
        L("appstore-opens", tostring(name(top()) ~= "kkhome_apps" and texts():find("App Store", 1, true) ~= nil))
        shot("26-appstore")
        close_to("kkhome_apps")
        tap_text("Home")
    end },
    { 0.5, function() tap(Screen:getWidth() / 2, 5) end },
    { 0.5, function()
        L("panel", name(top()))
        L("lights", lights())
        shot("5-panel")
        gesture("tap", on_bar(0.3))
        tap_text("+")
        L("after-bar", lights())
        gesture("pan", on_bar(0.4), "east")
        gesture("pan", on_bar(0.5), "east")
        gesture("pan_release", on_bar(0.5))
        L("after-drag", lights())
        tap_text("Night")
    end },
    { 1, function()
        L("night", tostring(G_reader_settings:isTrue("night_mode")), name(top()))
        shot("6-panel-night")
        tap_text("Night")
    end },
    { 0.5, function() L("day", tostring(G_reader_settings:isTrue("night_mode"))); tap_text("Wi-Fi") end },
    { function() return not require("ui/network/manager"):isWifiOn() end, function()
        L("wifi", tostring(require("ui/network/manager"):isWifiOn()))
        shot("7-panel-wifi-off")
        tap(Screen:getWidth() / 2, Screen:getHeight() - 20)
    end },
    { 0.5, function() L("panel-closed", name(top())); tap(Screen:getWidth() / 2, 5) end },
    { 0.5, function() tap_text("Settings") end },
    { 0.5, function()
        L("menu", tostring(fm().menu.menu_container ~= nil))
        fm().menu:onCloseFileManagerMenu()
        tap_text("Authors")
    end },
    { function() return entries():find("Max Roe 12, Unknown author 1", 1, true) end, function() L("authors", entries()); shot("11-authors"); tap_entry("Ann Bell") end },
    { images(3), function() L("author-books", books()); shot("12-author"); top():onClose() end },
    { 0.5, function() L("back-to-authors", tostring(entries():find("Cy Dunn", 1, true) ~= nil)); top():onClose() end },
    { 0.5, function() L("home-again", name(top())); tap_text("Series") end },
    { 0.5, function() L("series", entries()); shot("13-series"); tap_entry("Sky Tales") end },
    { images(2), function()
        L("series-books", books())
        shot("14-series-books")
        -- As "Delete" in the long-press menu: the file goes, then the menu's own clean-up.
        local shelf = top()
        os.rename(shelf.item_table[1].path, shelf.item_table[1].path .. ".gone")
        table.remove(shelf.item_table, 1)
        shelf._manager:updateItemTable()
        shelf._manager.files_updated = true
        shelf:onClose()
    end },
    { 0.5, function()
        L("deleted", entries())
        os.rename(BOOKS .. "/Sea.epub.gone", BOOKS .. "/Sea.epub")
        fm().file_chooser:changeToPath(BOOKS)   -- "Show folder"
    end },
    { 0.5, function() L("folder", name(top())); fm().title_bar.left_button.callback() end },
    { 0.5, function() tap_text("All") end },
    { 0.5, function()
        L("no-folder", tostring(#find(top(), function(w) return w.text == "No folder" end) == 0))
        tap_text("News")
    end },
    { 0.5, function() L("news", name(top()), fm().file_chooser.path); fm().title_bar.left_button.callback() end },
    { 0.5, function() tap_text("Library") end },
    { function() return images(12)() and count() end, function()
        L("grid", name(top()), total())
        L("grid-fits", tostring(top()[1][1][1]:getSize().h <= Screen:getHeight()))
        L("by-title", tiles())
        L("grid-covers", #find(top(), function(w) return w.image end))
        shot("15-library")
        swipe("west")
        L("next", tiles())
        shot("16-library-end")
        swipe("west")
        L("last", tiles())
        swipe("east")
        L("previous", (tiles():match("^%S+")))
    end },
    { 0.4, function() tap_text("Title") end },
    { 0.4, function() shot("17-sort"); tap_text("Last read") end },
    { 0.4, function() L("by-read", (tiles():match("^%S+ %S+"))); tap_text("All books") end },
    { 0.4, function() tap_text("Finished") end },
    { count, function() L("finished", tiles(), total()); L("clean", clean()); shot("18-finished"); tap_text("Finished") end },
    { 0.4, function() tap_text("All books") end },
    { 0.4, function() hold_tile("Sea") end },
    { 0.4, function()
        L("grid-menu", tostring(name(top()) ~= "kkhome_library"))
        shot("19-library-menu")
        tap_text("On hold")
    end },
    { 0.4, function() tap_text("All books") end },
    { 0.4, function() tap_text("On hold") end },
    { 0.4, function() L("on-hold", tiles()); tap_text("On hold") end },
    { 0.4, function() tap_text("All books") end },
    { 0.4, function() swipe("west") end },
    { 0.4, function() hold_tile("Lantern") end },
    { 0.4, function() tap_text("Delete") end },
    { 0.4, function() tap_text("Delete") end },
    { count, function() L("grid-deleted", total()); tap_text("All books") end },
    { 0.4, function() tap_text("On hold") end },
    { 0.4, function() UIManager:broadcastEvent(Event:new("SetRotationMode", 1)) end },
    { 0.4, function()
        local w, h, home = Screen:getWidth(), Screen:getHeight(), fm().kkhome.page
        L("sideways", tostring(w > h), tostring(top().dimen.w == w and home.dimen.w == w),
            tostring(top()[1][1][1]:getSize().h <= h and home[1][1][1]:getSize().h <= h), clean())
        shot("19-sideways")
        UIManager:broadcastEvent(Event:new("SetRotationMode", 0))
    end },
    { 0.4, function() L("upright", tostring(top().dimen.w == Screen:getWidth()), clean()) end },
    { 0.4, function() tap_text("Home") end },
    { 0.4, function() L("grid-home", name(top())); tap_text("Library") end },
    { 0.4, function() L("kept", tiles()); tap_text("43% Sea") end },
    { images(1), function()
        L("page", name(top()), (texts():gsub(" | Long ago.*", "")))
        L("page-text", tostring(texts():find("Long ago, a <small> boat", 1, true) ~= nil))
        L("page-fits", tostring(top()[1][1][1]:getSize().h <= Screen:getHeight()))
        shot("20-book-page")
        tap_text("Long ago")
    end },
    { 0.4, function() L("description", tostring(name(top()) ~= "kkhome_book")); UIManager:close(top()); tap_text("More") end },
    { 0.4, function() L("page-menu", tostring(name(top()) ~= "kkhome_book")); tap_text("Ignore cover") end },
    { 0.4, function() L("ignored", tostring(not images(1)()), name(top())); tap_text("More") end },
    { 0.4, function() tap_text("Unignore cover"); L("not-ignored", tostring(images(1)()), name(top())); tap_text("More") end },
    { 0.4, function() tap_text("Refresh cached"); L("refresh", tostring(images(1)()), name(top())) end },
    { images(1), function() L("refreshed", tostring(fm().filesearcher.booklist_menu)); tap_text("Reading") end },
    { 0.4, function() L("page-status", texts():match("Reading.*Finished")); tap_text("Library") end },
    { count, function() L("none-on-hold", tostring(texts():find("No books here", 1, true) ~= nil), total()); tap_text("On hold") end },
    { 0.4, function() tap_text("All books") end },
    { 0.4, function() tap_text("Folders") end },
    { 0.5, function() L("folders", name(top())); L("library-path", fm().file_chooser.path); shot("8-library"); fm().title_bar.left_button.callback() end },
    { 0.5, function()
        L("house", name(top()))
        local set, before = fm().gestures.gestures, powerd:frontlightIntensity()
        set.tap_left_bottom_corner, set.two_finger_swipe_north = { night_mode = true }, { increase_frontlight = 0 }
        local function swipe_up()
            local from = point(Screen:getWidth() / 2, Screen:getHeight() * 0.7)
            UIManager:sendEvent(Event:new("Gesture", { ges = "two_finger_swipe", time = require("ui/time").now(), pos = from,
                direction = "north", distance = Screen:getHeight() / 3 }))
        end
        swipe_up()
        L("two-fingers", tostring(powerd:frontlightIntensity() > before), name(top()))
        powerd:setIntensity(before)
        tap(5, Screen:getHeight() - 5)
        L("corner", tostring(G_reader_settings:isTrue("night_mode")))
        tap(5, Screen:getHeight() - 5)
        -- An empty place on the page must not open the book that lies below it in the library.
        set.tap_left_bottom_corner = nil
        for y = 1, 19 do tap(3, Screen:getHeight() * y / 20) end
        L("tap-through", name(top()), tostring(reader() ~= nil))
        set.tap_left_bottom_corner = { night_mode = true, toggle_wifi = true, settings = { show_as_quickmenu = true } }
        tap(5, Screen:getHeight() - 5)
        L("quickmenu", tostring(name(top()) ~= "kkhome"))
        local night = find(top(), function(w) return w.callback and w.text and w.text:lower():find("night") end)[1]
        night.callback()
    end },
    { 0.5, function()
        L("quickmenu-night", tostring(G_reader_settings:isTrue("night_mode")), name(top()))
        fm().gestures.gestures.tap_left_bottom_corner = { night_mode = true }
        tap(5, Screen:getHeight() - 5)
        tap_text("All")
    end },
    { 0.5, function()
        tap(5, Screen:getHeight() - 5)
        L("corner-apps", tostring(G_reader_settings:isTrue("night_mode")), name(top()))
        tap(5, Screen:getHeight() - 5)
        tap_text("Home")
    end },
    { 0.5, function() tap_text("0%") end },
    { reader, function()
        L("book", reader() and reader().document.file or "none")
        UIManager:sendEvent(Event:new("KKPanel"))   -- as the gesture does
    end },
    { 0.5, function()
        L("panel-in-book", name(top()))
        shot("9-book")
        gesture("pan", on_bar(0.9), "north")
        gesture("swipe", on_bar(0.9), "north", point(on_bar(0.9).x, 10))
        L("book-again", tostring(top() == reader()), tostring(require("device"):getPowerDevice():frontlightIntensity()))
        reader():onHome()   -- "File browser" in the reader's menu
    end },
    { closed_book, function()
        L("after-book", name(top()))
        local progress = find(top(), function(w) return w.text and (w.text:match("^%d+%%$") or w.text == "Finished") end)
        for i, w in ipairs(progress) do progress[i] = w.text end
        L("order", table.concat(progress, " "))
        shot("10-after-book")
        hold_tile("43%")
    end },
    { 0.5, function() L("home-page", name(top())); tap_text("Home") end },
    { 0.5, function() L("home-page-closed", name(top())); hold_tile("Finished") end },
    { 0.5, function() shot("21-book-page-finished"); tap_text("Read again") end },
    { reader, function() L("page-read", reader() and reader().document.file or "none"); reader():onHome() end },
    { closed_book, function() UIManager:quit() end },
}
-- The tiles on the home screen, a book from the list of authors, and the light by the clock.
local tile_steps = {
    { function() return fm() and name(top()) == "nil" end, function() UIManager:close(top()); history() end },
    { images(3), function() L("row", apps()); hold_app("Minesweeper") end },
    { 0.5, function() shot("22-take-off"); tap_text("Take off") end },
    { 0.5, function() L("row-less", apps(), "|", texts():match("Add") or ""); shot("23-free-place"); tap_text("Add") end },
    { 0.5, function()
        L("pick", name(top()), texts():match("^[^|]+"), tostring(texts():find("Sudoku", 1, true) ~= nil))
        shot("24-pick")
        tap_text("News")
    end },
    { 0.5, function() L("row-more", name(top()), apps()); shot("25-changed"); tap_text("All") end },
    { 0.5, function() hold_app("Search") end },
    { 0.5, function() tap_text("Put on") end },
    { 0.5, function() hold_app("Dictionary") end },
    { 0.5, function() L("row-full", tostring(texts():find("No room", 1, true) ~= nil)); UIManager:close(top()); hold_app("News") end },
    { 0.5, function() tap_text("Take off") end },
    { 0.5, function() L("still-apps", name(top())); tap_text("Home") end },
    { 0.5, function()
        L("row-apps-page", apps())
        tap_text("Add")
    end },
    { 0.5, function() L("facts", texts():match("[^|]+| Read today"), texts():match("[^|]+| Days in a row")); tap_text("42 min") end },
    { 0.5, function() hold_app("Search") end },
    { 0.5, function() tap_text("Take off") end },
    { 0.5, function() tap_text("Add") end },
    { 0.5, function() tap_text("3") end },
    { 0.5, function() L("row-facts", apps()); shot("27-statistics"); tap_text("42 min") end },
    { 0.5, function() L("day-view", tostring(name(top()) ~= "kkhome")); shot("28-day"); close_to("kkhome"); tap_text("Authors") end },
    { function() return top().item_table and entries():find("Unknown author 1", 1, true) end, function() tap_entry("Unknown author") end },   -- the books are read first
    { 1, function() tap_entry(top().item_table[1].text) end },
    { reader, function()
        L("list-book", reader() and reader().document.file or "none")
        G_reader_settings:readSetting("kkhome").light = { day = { at = "07:00", brightness = 12, warmth = 1, night_mode = false },
            night = { at = "21:00", brightness = 6, warmth = 6, night_mode = true } }
        wake_at(0, 20, 59, 58)
        L("light-day", light_now())
    end },
    { 4, function()
        L("light-night", light_now())
        powerd:setIntensity(9)
        wake_at(0, 23, 0, 0)
        L("light-by-hand", light_now())
        powerd:turnOffFrontlight()
        wake_at(1, 8, 0, 0)
        L("light-off", light_now())
        powerd:turnOnFrontlight()
        L("light-on", light_now())
        reader():onHome()
    end },
    { closed_book, function() L("after-list-book", name(top()), name(UIManager._window_stack[#UIManager._window_stack - 1].widget)); UIManager:quit() end },
}
-- Apps that are not ours: the catalog, notes and manga. And the panel in a book.
local app_steps = {
    { function() return fm() and name(top()) == "nil" end, function() UIManager:close(top()) end },
    { images(3), function() tap_text("All") end },
    { 0.5, function()
        L("apps-fit", tostring(top()[1][1]:getSize().h <= Screen:getHeight()))
        shot("29-apps")
        tap_text("Get books")
    end },
    { 0.5, function()
        L("catalog", tostring(fm().opds.opds_browser ~= nil and top() == fm().opds.opds_browser))
        fm().opds:showFileDownloadedDialog(BOOKS .. "/More/Birch.epub")   -- as after a download
    end },
    { 0.5, function() UIManager:close(top()); fm().opds.opds_browser.close_callback() end },
    { 0.5, function() L("catalog-closed", name(top())); tap_text("Get books") end },
    { 0.5, function() fm().opds:showFileDownloadedDialog(BOOKS .. "/More/Birch.epub") end },
    { 0.5, function() tap_text("Read now") end },
    { reader, function()
        L("catalog-book", reader() and reader().document.file or "none")
        reader():onHome()
    end },
    { closed_book, function() L("after-catalog-book", name(top())); tap_text("43%") end },
    { reader, function()
        local before = powerd:frontlightIntensity()
        gesture("swipe", point(5, Screen:getHeight() / 2), "south")
        L("book-edge", tostring(powerd:frontlightIntensity() < before), tostring(top() == reader()))
        powerd:setIntensity(before)
        -- The same panel along the whole edge, from a tap, a quick and a slow swipe.
        -- A tap that is set for a corner (KOReader sets two) goes first.
        local set, seen = reader().gestures.gestures, {}
        set.tap_top_left_corner = { night_mode = true }
        tap(5, 9)
        L("book-corner", tostring(G_reader_settings:isTrue("night_mode")), tostring(top() == reader()))
        tap(5, 9)
        set.tap_top_left_corner, set.tap_top_right_corner = nil, nil
        for _, x in ipairs({ 5, math.floor(Screen:getWidth() / 2), Screen:getWidth() - 5 }) do
            for _, ges in ipairs({ "tap", "swipe", "pan" }) do
                gesture(ges, point(x, 9), "south")
                seen[#seen + 1] = name(top()) == "kkhome_panel" and "panel" or ges .. " at " .. x
                -- The finger of a slow swipe is still down: the panel gets the rest.
                if ges == "pan" then gesture("pan", point(x, 200), "south"); gesture("swipe", point(x, 9), "south") end
                if name(top()) ~= "kkhome_panel" then seen[#seen + 1] = "closed" end
                tap(Screen:getWidth() / 2, Screen:getHeight() - 9)
            end
        end
        L("book-top", table.concat(seen, " "))
        L("book-light", tostring(powerd:frontlightIntensity() == before), tostring(top() == reader()))
        from_top("swipe")
    end },
    { 0.5, function()
        L("book-swipe", name(top()))
        shot("30-panel-in-book")
        tap_text("Gestures")
    end },
    { 0.5, function()
        L("book-gestures", tostring(top().kv_pairs ~= nil and #top().kv_pairs > 0))
        shot("30-gestures")
        UIManager:close(top())
        from_top("swipe")
    end },
    { 0.5, function() tap_text("Contents") end },
    { 0.5, function()
        L("book-contents", tostring(reader().toc.toc_menu ~= nil and name(top()) ~= "kkhome_panel"))
        UIManager:close(top())
        from_top("swipe")
    end },
    { 0.5, function() tap_text("Bookmarks") end },
    { 0.5, function()
        L("book-bookmarks", tostring(reader().bookmark.bookmark_menu ~= nil and name(top()) ~= "kkhome_panel"))
        UIManager:close(top())
        from_top("swipe")
    end },
    { 0.5, function() tap_text("Search") end },
    { 0.5, function()
        L("book-search", tostring(top() == reader().search.input_dialog))
        UIManager:close(top())
        from_top("swipe")
    end },
    { 0.5, function() tap_text("Menu") end },
    { 0.5, function()
        L("book-menu", tostring(reader().menu.menu_container ~= nil and name(top()) ~= "kkhome_panel"))
        reader().menu:onCloseReaderMenu()
        from_top("swipe")
    end },
    { 0.5, function() tap_text("Home") end },
    { closed_book, function() L("book-home", name(top())) end },
    { 0.5, function() if has("rakuyomi") then tap_text("All") end end },
    { 0.5, function() if has("ink-away") then tap_text("Notes") end end },
    { 2, function()
        if not has("ink-away") then return end
        shot("30-notes-first")
        close_message()
        L("notes", name(top()))
        shot("31-notes")
        -- The clock on the home screen moves on while Ink Away covers it.
        local home, asked = fm().kkhome.page, 0
        local setDirty = UIManager.setDirty
        UIManager.setDirty = function(...) asked = asked + 1; return setDirty(...) end
        home:tick()
        UIManager.setDirty = setDirty
        L("notes-tick", asked)
        UIManager:close(top())
    end },
    { 0.5, function() if has("rakuyomi") then L("notes-closed", name(top())); tap_text("Manga") end end },
    { opened_app, function()
        if not has("rakuyomi") then return end
        close_message()
        L("manga", name(top()))
        shot("32-manga")
        top():onClose()
    end },
    { 0.5, function()
        if not has("rakuyomi") then return end
        L("manga-closed", name(top()))
        require("MangaReader"):show{ path = BOOKS:gsub("books$", "chapter.cbz"), chapter = {}, chapters = {},
            on_return_callback = function() require("LibraryView"):fetchAndShow() end }
    end },
    { function() return reader() or not has("rakuyomi") end, function()
        if not reader() then return end
        L("manga-reader", reader().document.file)
        require("MangaReader"):onReturn()   -- "Go back to Rakuyomi" in the reader's menu
    end },
    { 2, function()
        if not has("rakuyomi") then return UIManager:quit() end
        local stack = UIManager._window_stack
        L("manga-back", name(top()), name(stack[#stack - 1].widget))
        shot("33-manga-back")
        UIManager:quit()
    end },
}
steps = ({ tiles = tile_steps, apps = app_steps })[os.getenv("KK_PART")] or steps

-- Do it after this many seconds in which KOReader had nothing else to do. A step that
-- starts late was held up by something, and what the last tap started may still run.
local function when_quiet(seconds, act)
    local now = require("ui/time").now
    local due = now() + require("ui/time").s(seconds)
    UIManager:scheduleIn(seconds, function()
        if now() - due > require("ui/time").s(0.1) then when_quiet(seconds, act) else act() end
    end)
end
local function run(i)
    local s, tries = steps[i], 0
    if not s then return end
    local wait, act = s[1], function() s[2](); run(i + 1) end
    if type(wait) == "number" then return when_quiet(wait, act) end
    local function look()
        tries = tries + 1
        -- A little longer, so that what comes with it is there too.
        if wait() or tries == 100 then when_quiet(0.5, act) else UIManager:scheduleIn(0.1, look) end
    end
    look()
end
run(1)
