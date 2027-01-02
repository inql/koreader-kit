-- Random taps and swipes in the test KOReader, started by run.sh <device> fuzz-<seed>.
-- The same seed does nearly the same again: covers load in their own time. Every touch
-- is in actions.txt, and run.sh fails on any Lua error. Look at the error: it can also
-- be a bug of KOReader in a window that is not ours.
local Event = require("ui/event")
local Geom = require("ui/geometry")
local Device = require("device")
local Screen = Device.screen
local UIManager = require("ui/uimanager")
local time = require("ui/time")
local OUT = os.getenv("KK_E2E_OUT")
local W, H = Screen:getWidth(), Screen:getHeight()
local out = io.open(OUT .. "/actions.txt", "w")
local log = io.open(OUT .. "/log.txt", "w")
local function say(file, ...)
    if file == out then file:write(("%.1f "):format(time.to_s(time.now()))) end
    file:write(table.concat({ ... }, " "), "\n")
    file:flush()
end
math.randomseed(tonumber(os.getenv("KK_SEED")))
local random = math.random

local function fm() return require("apps/filemanager/filemanager").instance end
local function reader() return require("apps/reader/readerui").instance end
local function top()
    local stack = UIManager._window_stack
    for i = #stack, 1, -1 do if not stack[i].widget.toast then return stack[i].widget end end
end
local function ours(w) return tostring(w and w.name):find("^kkhome") ~= nil end
local function touchable(w, list)
    for _, child in ipairs(w) do
        if type(child) == "table" then
            if child.ges_events and next(child.ges_events) and child.dimen and child.dimen.w and child.dimen.w > 0 then list[#list + 1] = child end
            touchable(child, list)
        end
    end
    return list
end

local kinds = { "tap", "tap", "tap", "tap", "hold", "swipe", "pan", "double_tap", "two_finger_swipe" }
local ways = { "south", "north", "east", "west", "southeast", "northwest" }
local function touch()
    local w, kind = top(), kinds[random(#kinds)]
    local list = touchable(w, {})
    local x, y, way = random(0, W - 1), random(0, H - 1), ways[random(#ways)]
    local pick = random(10)
    if pick <= 6 and #list > 0 then
        local d = list[random(#list)].dimen
        x, y = d.x + math.floor(d.w / 2), d.y + math.floor(d.h / 2)
    elseif pick == 7 then
        x, y, way = ({ 5, math.floor(W / 2), W - 5 })[random(3)], 9, "south"
        kind = ({ "tap", "swipe", "pan" })[random(3)]
    end
    say(out, tostring(w == fm() and "library" or w == reader() and "book" or w.name), kind, x, y, way)
    local function send(ges, to_y)
        UIManager:sendEvent(Event:new("Gesture", { ges = ges, time = time.now(), direction = way, distance = W / 3,
            pos = Geom:new{ x = x, y = to_y or y, w = 0, h = 0 }, end_pos = Geom:new{ x = random(0, W - 1), y = random(0, H - 1), w = 0, h = 0 },
            start_pos = Geom:new{ x = x, y = y, w = 0, h = 0 }, relative = { x = 0, y = 90 } }))
    end
    send(kind)
    if kind == "hold" then send("hold_release") end
    if kind == "pan" then send("pan", math.min(H - 1, y + 90)); send("pan_release") end
end

-- What must hold after every touch.
local said = {}
local function bad(what)
    if not said[what] then say(log, "BAD", what); say(out, "BAD", what) end
    said[what] = true
end
local function look(n)
    local count = {}
    for _, window in ipairs(UIManager._window_stack) do
        local w = window.widget
        if ours(w) then
            count[w.name] = (count[w.name] or 0) + 1
            if count[w.name] > 1 then bad("two of " .. w.name) end
            if reader() and w.name ~= "kkhome_panel" then bad(w.name .. " over a book") end
            if w.name ~= "kkhome_panel" and w[1] and w[1][1] and w[1][1][1] and w[1][1][1].getSize and w[1][1][1]:getSize().h > Screen:getHeight() then bad(w.name .. " is too high") end
        end
    end
    if #UIManager._window_stack > 25 then bad("25 windows") end
    -- Is the screen the same when everything is drawn again?
    if n % 10 == 0 and ours(top()) then
        UIManager:forceRePaint()
        local function pixels() return require("ffi").string(Screen.bb.data, Screen.bb.stride * Screen.bb.h) end
        local before = pixels()
        UIManager:setDirty("all", "full")
        UIManager:forceRePaint()
        if before ~= pixels() then bad("something was left on " .. top().name) end
    end
end

local stop, n, away, blocked, seen = time.now() + time.s(45), 0, 0, 0, {}
local step
function step()
    if time.now() > stop then
        local names = {}
        for name, times in pairs(seen) do names[#names + 1] = name .. " " .. times end
        table.sort(names)
        say(log, "touches", n)
        if n < 300 then bad("the test was stuck") end
        say(log, "seen", table.concat(names, ", "))
        say(log, "finished")
        return os.exit(0)
    end
    if Device.input._abs_ev_handler then   -- KOReader takes no touches now: a book is opening, or it sleeps
        blocked = blocked + 1
        if Device.screen_saver_mode and blocked % 15 == 0 then
            say(out, "power button")
            UIManager.event_handlers.PowerRelease()
        end
        return UIManager:scheduleIn(0.03, step)
    end
    blocked = 0
    n = n + 1
    W, H = Screen:getWidth(), Screen:getHeight()   -- KOReader also turns back by itself when a book closes
    local w = top()
    if w then
        local key = ours(w) and w.name or reader() and "book" or "KOReader"
        seen[key] = (seen[key] or 0) + 1
        if ours(w) and seen[key] % 25 == 1 then
            UIManager:forceRePaint()
            Screen:shot(OUT .. "/" .. key .. "-" .. seen[key] .. ".png")
        end
        -- KOReader's own pages are not what we test: leave them after some touches.
        away = ours(w) and 0 or away + 1
        if away > 8 then
            away = 0
            say(out, "leave", tostring(w.name))
            if w == reader() then w:onHome()
            elseif w == fm() then w.kkhome:onKKHome()
            else UIManager:close(w) end
        elseif random(60) == 1 then
            local mode = random(0, 3)
            say(out, "rotate", mode)
            UIManager:broadcastEvent(Event:new("SetRotationMode", mode))
            W, H = Screen:getWidth(), Screen:getHeight()
        else
            touch()
        end
        look(n)
    end
    UIManager:scheduleIn(0.03, step)
end
UIManager.quit = function() say(out, "quit ignored") end   -- Exit in a menu
UIManager:scheduleIn(3, function()
    if not ours(top()) then UIManager:close(top()) end   -- the statistics plugin's first message
    step()
end)
