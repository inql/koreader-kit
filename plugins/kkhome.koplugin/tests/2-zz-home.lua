-- Test steps, copied only into the test KOReader by run.sh. Taps go through
-- KOReader's own input events, at the place where the widget was drawn.
local Event = require("ui/event")
local Geom = require("ui/geometry")
local Screen = require("device").screen
local UIManager = require("ui/uimanager")
local OUT = os.getenv("KK_E2E_OUT")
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
local function tap(x, y)
    UIManager:sendEvent(Event:new("Gesture", { ges = "tap", time = require("ui/time").now(),
        pos = Geom:new{ x = x, y = y, w = 0, h = 0 } }))
end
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
-- Close whatever an app opened, back to the page below it.
local function close_to(page)
    while top() ~= fm() and name(top()) ~= page do UIManager:close(top()) end
end

local steps = {
    -- The statistics plugin shows a message at its very first start.
    { 5, function() if name(top()) == "nil" then UIManager:close(top()) end end },
    { 2, function()
        local page = top()
        L("start", name(page))
        L("covers", #find(page, function(w) return w.image end))
        L("fits", tostring(page[1][1][1]:getSize().h <= Screen:getHeight()))
        shot("1-home")
        tap_text("All")
    end },
    { 1, function() L("all", name(top())); shot("2-apps"); tap_text("Sudoku") end },
    { 2, function()
        L("sudoku-opens", tostring(name(top()) ~= "kkhome_apps"))
        shot("3-sudoku")
        close_to("kkhome_apps")
        tap_text("Minesweeper")
    end },
    { 2, function()
        L("minesweeper-opens", tostring(name(top()) ~= "kkhome_apps"))
        shot("4-minesweeper")
        close_to("kkhome_apps")
        tap_text("Home")
    end },
    { 1, function() tap(Screen:getWidth() / 2, 5) end },
    { 1, function()
        L("menu", tostring(fm().menu.menu_container ~= nil))
        shot("5-menu")
        fm().menu:onCloseFileManagerMenu()
        tap_text("Library")
    end },
    { 1, function() L("library", name(top())); shot("6-library"); fm().title_bar.left_button.callback() end },
    { 1, function() L("house", name(top())); tap_text("0%") end },
    { 5, function()
        L("book", reader() and reader().document.file or "none")
        reader():onHome()   -- "File browser" in the reader's menu
    end },
    { 3, function()
        L("after-book", name(top()))
        local progress = find(top(), function(w) return w.text and (w.text:match("^%d+%%$") or w.text == "Finished") end)
        for i, w in ipairs(progress) do progress[i] = w.text end
        L("order", table.concat(progress, " "))
        shot("7-after-book")
        UIManager:quit()
    end },
}
local function run(i)
    local s = steps[i]
    if s then UIManager:scheduleIn(s[1], function() s[2](); run(i + 1) end) end
end
run(1)
