-- The full-screen pages: the home screen and the list of all apps.
local Blitbuffer = require("ffi/blitbuffer")
local CenterContainer = require("ui/widget/container/centercontainer")
local Device = require("device")
local FrameContainer = require("ui/widget/container/framecontainer")
local Geom = require("ui/geometry")
local GestureRange = require("ui/gesturerange")
local HorizontalGroup = require("ui/widget/horizontalgroup")
local HorizontalSpan = require("ui/widget/horizontalspan")
local ImageWidget = require("ui/widget/imagewidget")
local InputContainer = require("ui/widget/container/inputcontainer")
local LeftContainer = require("ui/widget/container/leftcontainer")
local OverlapGroup = require("ui/widget/overlapgroup")
local RightContainer = require("ui/widget/container/rightcontainer")
local TextBoxWidget = require("ui/widget/textboxwidget")
local UIManager = require("ui/uimanager")
local VerticalGroup = require("ui/widget/verticalgroup")
local VerticalSpan = require("ui/widget/verticalspan")
local datetime = require("datetime")
local model = require("kkhome/model")
local widgets = require("kkhome/widgets")
local Screen = Device.screen

local centered, face, text, Tap = widgets.centered, widgets.face, widgets.text, widgets.Tap

local Page = InputContainer:extend{ covers_fullscreen = true }

function Page:init()
    self.dimen = Geom:new{ x = 0, y = 0, w = Screen:getWidth(), h = Screen:getHeight() }
    self.l = model.layout(self.dimen.w, self.dimen.h)
    if Device:isTouchDevice() then
        local top = Geom:new{ x = 0, y = 0, w = self.dimen.w, h = math.floor(self.dimen.h / 8) }
        self.ges_events = {
            TopTap = { GestureRange:new{ ges = "tap", range = top } },
            TopSwipe = { GestureRange:new{ ges = "swipe", range = top } },
        }
        self.home.add_gestures(self)
    end
    if Device:hasKeys() then self.key_events = { Back = { { Device.input.group.Back } } } end
    self:build()
end

function Page:build()
    self[1] = FrameContainer:new{
        background = Blitbuffer.COLOR_WHITE, bordersize = 0, padding = 0,
        width = self.dimen.w, height = self.dimen.h,
        CenterContainer:new{ dimen = self.dimen, ignore = "height", self:content() },
    }
end

function Page:rebuild()
    if self[1] then self[1]:free() end
    self:build()
    UIManager:setDirty(self, "ui")
end

-- The screen was turned.
function Page:onSetDimensions()
    self[1]:free()
    self:init()
    UIManager:setDirty(self, "full")
end

function Page:onTopTap() self.home.open_panel(); return true end
function Page:onTopSwipe(_, ges)
    if ges.direction == "south" then self.home.open_panel() end
    return true
end

-- A heading with links on the right. The last link gets the arrow.
function Page:head(title, links)
    local l = self.l
    local box = Geom:new{ w = l.width, h = l.head }
    local row = HorizontalGroup:new{}
    for i, link in ipairs(links) do
        local label = text(link.label .. (i == #links and "  \u{203A}" or ""), l.head_font)
        -- The gap before the word can be tapped too.
        table.insert(row, Tap:new{ callback = link.callback, HorizontalGroup:new{
            HorizontalSpan:new{ width = l.margin }, centered(label:getSize().w, l.head, label) } })
    end
    return OverlapGroup:new{
        dimen = box,
        LeftContainer:new{ dimen = box:copy(), text(title, l.head_font, { bold = true }) },
        RightContainer:new{ dimen = box:copy(), row },
    }
end

function Page:app(app, w, h)
    return Tap:new{ callback = function() self.home.open_app(app) end, hold_callback = function() self.home.ask_tile(app) end,
        widgets.icon(self.l, app.id, app.label, w, h, app.fact and self.home.fact(app.id)) }
end

-- A book's cover, or its title in a box, with a label below.
--   o: w, h, font (size of the title), label, callback, hold_callback
function Page:cover(book, o)
    local l = self.l
    local inner
    if book.cover then
        local w, h = model.cover_size(book.cover:getWidth(), book.cover:getHeight(), o.w - 2 * l.line, o.h - 2 * l.line)
        inner = ImageWidget:new{ image = book.cover, image_disposable = true, width = w, height = h }
    else
        local pad = l.gap
        inner = centered(o.w - 2 * l.line, o.h - 2 * l.line, TextBoxWidget:new{ text = book.title,
            face = face("tfont", o.font), alignment = "center",
            width = o.w - 2 * pad, height = o.h - 2 * pad, height_adjust = true,
            height_overflow_show_ellipsis = true })
    end
    return Tap:new{
        callback = o.callback, hold_callback = o.hold_callback,
        VerticalGroup:new{
            centered(o.w, o.h, FrameContainer:new{ bordersize = l.line, padding = 0, margin = 0, radius = 0, inner }),
            centered(o.w, l.label, text(o.label, l.label_font, { width = o.w })),
        },
    }
end

local Home = Page:extend{ name = "kkhome" }

-- Battery, time and date as texts.
function Home:now()
    local now = os.time()
    return self.home.battery(), self.home.time(), datetime.secondsToDate(now, true)
end

function Home:clock()
    local l = self.l
    local battery, time, date = self:now()
    self.battery_text = text(battery, l.status_font)
    self.time_text = text(time, l.clock_font, { bold = true })
    self.date_text = text(date, l.date_font)
    return VerticalGroup:new{
        RightContainer:new{ dimen = Geom:new{ w = l.width, h = l.status }, self.battery_text },
        VerticalSpan:new{ width = l.space },
        centered(l.width, l.clock, self.time_text),
        centered(l.width, l.date, self.date_text),
    }
end

function Home:content()
    local l, home = self.l, self.home
    local files = home.recent(3)
    local covers = HorizontalGroup:new{ align = "top" }
    for i, file in ipairs(files) do
        if i > 1 then table.insert(covers, HorizontalSpan:new{ width = l.gap }) end
        local book = home.book(file)
        table.insert(covers, self:cover(book, { w = l.cover_w, h = l.cover_h, font = l.head_font,
            label = book.progress, callback = function() home.open_book(file) end,
            hold_callback = function() home.show_book(file) end }))
    end
    if #files == 0 then
        covers = centered(l.width, l.cover_h + l.label, text("No books opened yet", l.date_font))
    end
    local apps, row = home.row(), HorizontalGroup:new{}
    local inner = l.width - 2 * l.line
    for _, app in ipairs(apps) do
        table.insert(row, self:app(app, math.floor(inner / home.tiles), l.apps_h - 2 * l.line))
    end
    if #apps < home.tiles then
        table.insert(row, Tap:new{ callback = function() home.all_apps(true) end,
            widgets.icon(l, "add", "Add", math.floor(inner / home.tiles), l.apps_h - 2 * l.line) })
    end
    return VerticalGroup:new{
        self:clock(),
        VerticalSpan:new{ width = l.space },
        self:head("Reading", home.library_links()),
        LeftContainer:new{ dimen = Geom:new{ w = l.width, h = l.cover_h + l.label }, covers },
        VerticalSpan:new{ width = math.floor(l.space / 2) },
        self:head("Apps", { { label = "All", callback = function() home.all_apps() end } }),
        FrameContainer:new{ bordersize = l.line, radius = l.radius, padding = 0, margin = 0,
            LeftContainer:new{ dimen = Geom:new{ w = inner, h = l.apps_h - 2 * l.line }, row } },
        VerticalSpan:new{ width = l.margin },
    }
end

function Home:onBack() self.home.open_library(); return true end

-- Is the whole page below something else, such as an app?
function Home:covered()
    for w in UIManager:topdown_widgets_iter() do
        if w == self then return false end
        if w.covers_fullscreen then return true end
    end
end

-- The minute changed: new texts, and only the top of the screen is refreshed.
function Home:tick()
    local battery, time, date = self:now()
    self.battery_text:setText(battery)
    self.time_text:setText(time)
    self.date_text:setText(date)
    if self:covered() then return end   -- a refresh would disturb drawing in Ink Away
    local l = self.l
    UIManager:setDirty(self, function()
        return "ui", Geom:new{ x = 0, y = 0, w = self.dimen.w, h = l.status + l.space + l.clock + l.date }
    end)
end

-- With `pick`, the apps that are not on the home screen; a tap puts one there.
local Apps = Page:extend{ name = "kkhome_apps" }

function Apps:app(app, w, h)
    if not self.pick then return Page.app(self, app, w, h) end
    return Tap:new{ widgets.icon(self.l, app.id, app.label, w, h, app.fact and self.home.fact(app.id)), callback = function()
        self.home.close_apps()
        self.home.toggle_tile(app)
    end }
end

function Apps:content()
    local l = self.l
    local apps = self.home.apps()
    if self.pick then apps = model.without(apps, self.home.row()) end
    local top = l.status + l.head
    local cols, cell_h = model.apps_grid(l, self.dimen.h - top - l.gap, #apps)
    local cell = math.floor(l.width / cols)
    local grid = VerticalGroup:new{ align = "left" }
    for i = 1, #apps, cols do
        local row = HorizontalGroup:new{}
        for j = i, math.min(i + cols - 1, #apps) do table.insert(row, self:app(apps[j], cell, cell_h)) end
        table.insert(grid, row)
    end
    return VerticalGroup:new{
        VerticalSpan:new{ width = l.status },
        self:head(self.pick and "Add to the home screen" or "Apps", { { label = "Home", callback = self.home.close_apps } }),
        VerticalSpan:new{ width = l.gap },
        LeftContainer:new{ dimen = Geom:new{ w = l.width, h = grid:getSize().h }, grid },
        VerticalSpan:new{ width = math.max(0, self.dimen.h - top - l.gap - grid:getSize().h) },
    }
end

function Apps:onBack() self.home.close_apps(); return true end

return { Page = Page, Home = Home, Apps = Apps }
