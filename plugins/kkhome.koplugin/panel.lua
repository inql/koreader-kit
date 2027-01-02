-- The panel that comes down from the top: time and battery, buttons, light.
-- It lies over a page of ours or over a book.
local Blitbuffer = require("ffi/blitbuffer")
local Device = require("device")
local FrameContainer = require("ui/widget/container/framecontainer")
local Geom = require("ui/geometry")
local GestureRange = require("ui/gesturerange")
local HorizontalGroup = require("ui/widget/horizontalgroup")
local HorizontalSpan = require("ui/widget/horizontalspan")
local InputContainer = require("ui/widget/container/inputcontainer")
local LeftContainer = require("ui/widget/container/leftcontainer")
local OverlapGroup = require("ui/widget/overlapgroup")
local ProgressWidget = require("ui/widget/progresswidget")
local RightContainer = require("ui/widget/container/rightcontainer")
local UIManager = require("ui/uimanager")
local VerticalGroup = require("ui/widget/verticalgroup")
local VerticalSpan = require("ui/widget/verticalspan")
local time = require("ui/time")
local model = require("kkhome/model")
local widgets = require("kkhome/widgets")
local Screen = Device.screen
local centered, text, Tap = widgets.centered, widgets.text, widgets.Tap

-- A light bar: tap or drag on it. `set` gets the new value.
local Bar = InputContainer:extend{}
function Bar:init()
    self.dimen = Geom:new{ w = self.width, h = self.height }
    local function range() return self.dimen end
    self.ges_events = {}
    for _, ges in ipairs({ "tap", "pan", "pan_release", "swipe" }) do
        self.ges_events["Bar_" .. ges] = { GestureRange:new{ ges = ges, range = range }, event = "Bar" }
    end
    self[1] = ProgressWidget:new{ width = self.width, height = self.height, percentage = 0,
        margin_h = 0, margin_v = 0, bordersize = self.line, radius = 0, fillcolor = Blitbuffer.COLOR_BLACK }
end
function Bar:onBar(_, ev)
    local sideways = ev.direction == "east" or ev.direction == "west"
    if (ev.ges == "pan" or ev.ges == "swipe") and not sideways then return false end   -- a swipe up closes the panel
    if ev.ges == "pan_release" and not self.dragging then return true end
    self.dragging = ev.ges == "pan"
    local pos = ev.end_pos or ev.pos
    self.set(model.bar_value(pos.x - self.dimen.x, self.dimen.w, self.light.min, self.light.max), self.dragging)
    return true
end

local Panel = InputContainer:extend{ name = "kkhome_panel" }

function Panel:init()
    local w, h = Screen:getWidth(), Screen:getHeight()
    self.dimen = Geom:new{ x = 0, y = 0, w = w, h = h }
    self.l = model.layout(w, h)
    if Device:isTouchDevice() then
        self.ges_events = {
            Outside = { GestureRange:new{ ges = "tap", range = self.dimen } },
            Up = { GestureRange:new{ ges = "swipe", range = self.dimen } },
        }
    end
    if Device:hasKeys() then self.key_events = { Back = { { Device.input.group.Back } } } end
    self:build()
end

function Panel:build()
    local l = self.l
    local group = VerticalGroup:new{
        VerticalSpan:new{ width = l.gap },
        self:sides(text(self.home.time(), l.head_font, { bold = true }), text(self.home.battery(), l.label_font)),
        VerticalSpan:new{ width = l.gap },
        self:buttons(),
    }
    for _, light in ipairs(self.home.lights()) do
        table.insert(group, VerticalSpan:new{ width = l.gap })
        table.insert(group, self:light(light))
    end
    table.insert(group, VerticalSpan:new{ width = l.margin })
    local size = group:getSize()
    self.box = Geom:new{ x = 0, y = 0, w = self.dimen.w, h = size.h + l.line }
    self[1] = VerticalGroup:new{
        FrameContainer:new{ background = Blitbuffer.COLOR_WHITE, bordersize = 0, padding = 0,
            centered(self.dimen.w, size.h, group) },
        FrameContainer:new{ background = Blitbuffer.COLOR_BLACK, bordersize = 0, padding = 0,
            HorizontalSpan:new{ width = self.dimen.w }, height = l.line },
    }
end

-- One widget on the left, one on the right.
function Panel:sides(left, right)
    local box = Geom:new{ w = self.l.width, h = self.l.head }
    return OverlapGroup:new{ dimen = box,
        LeftContainer:new{ dimen = box:copy(), left },
        RightContainer:new{ dimen = box:copy(), right } }
end

function Panel:buttons()
    local l, row = self.l, HorizontalGroup:new{}
    local list = self.home.buttons()
    local w = math.floor((l.width - (#list - 1) * l.gap) / #list)
    -- The corners stay outside of the part that turns black.
    local pad = math.ceil(l.radius / 2)
    for i, b in ipairs(list) do
        if i > 1 then table.insert(row, HorizontalSpan:new{ width = l.gap }) end
        local edge = l.line + pad
        table.insert(row, Tap:new{ callback = b.tap, hold_callback = b.hold,
            FrameContainer:new{ bordersize = l.line, radius = l.radius, padding = pad, margin = 0,
                background = b.on and Blitbuffer.COLOR_BLACK or Blitbuffer.COLOR_WHITE,
                FrameContainer:new{ bordersize = 0, padding = 0, margin = 0, invert = b.on,
                    background = Blitbuffer.COLOR_WHITE,
                    widgets.icon(l, b.id, b.label, w - 2 * edge, l.cell - 2 * edge) } } })
    end
    return row
end

-- "Brightness  12" over a bar with - and + for single steps.
function Panel:light(light)
    local l = self.l
    local value, bar = text("", l.label_font), nil
    local drawn = 0
    local function show()
        value:setText(tostring(light.get()))
        bar[1]:setPercentage((light.get() - light.min) / (light.max - light.min))
    end
    -- While a finger drags, the light follows at once and the screen three times a second.
    local function set(v, dragging)
        v = math.max(light.min, math.min(light.max, v))
        if v ~= light.get() then light.set(v) end
        local now = time.now()
        if dragging and now - drawn < time.ms(330) then return end
        drawn = now
        show()
        UIManager:setDirty(self, function() return dragging and "fast" or "ui", self.box end)
    end
    local function step(sign, by)
        return Tap:new{ callback = function() set(light.get() + by) end,
            FrameContainer:new{ bordersize = l.line, radius = l.radius, padding = 0, margin = 0,
                centered(l.bar, l.bar, text(sign, l.head_font, { bold = true })) } }
    end
    bar = Bar:new{ light = light, set = set, line = l.line, height = l.bar + 2 * l.line,
        width = l.width - 2 * (l.bar + 2 * l.line + l.gap) }
    show()
    return VerticalGroup:new{
        self:sides(text(light.label, l.label_font), value),
        HorizontalGroup:new{ step("\u{2212}", -1), HorizontalSpan:new{ width = l.gap }, bar,
            HorizontalSpan:new{ width = l.gap }, step("+", 1) },
    }
end

function Panel:rebuild()
    self[1]:free()
    self:build()
    UIManager:setDirty(self, function() return "ui", self.box end)
end

-- Wi-Fi came up or went down, also when something else did it.
function Panel:onNetworkConnected() self:rebuild() end
Panel.onNetworkDisconnected = Panel.onNetworkConnected

function Panel:onOutside(_, ev)
    if not ev.pos:intersectWith(self.box) then self.home.close_panel() end
    return true
end
function Panel:onUp(_, ev)
    if ev.direction == "north" then self.home.close_panel() end
    return true
end
function Panel:onBack() self.home.close_panel(); return true end

return Panel
