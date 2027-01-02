-- Small building blocks for the pages and the panel.
local CenterContainer = require("ui/widget/container/centercontainer")
local Font = require("ui/font")
local Geom = require("ui/geometry")
local GestureRange = require("ui/gesturerange")
local ImageWidget = require("ui/widget/imagewidget")
local InputContainer = require("ui/widget/container/inputcontainer")
local Screen = require("device").screen
local TextWidget = require("ui/widget/textwidget")
local VerticalGroup = require("ui/widget/verticalgroup")
local VerticalSpan = require("ui/widget/verticalspan")

local DIR = debug.getinfo(1, "S").source:match("^@(.*)/[^/]*$")
local M = {}

-- A font face whose size is `px` pixels on every screen.
function M.face(name, px)
    return Font:getFace(name, math.max(1, math.floor(px * 100 / Screen:scaleBySize(100))))
end

function M.text(str, px, opts)
    opts = opts or {}
    return TextWidget:new{ text = str, face = M.face(opts.bold and "tfont" or "cfont", px), max_width = opts.width }
end

function M.centered(w, h, widget)
    return CenterContainer:new{ dimen = Geom:new{ w = w, h = h }, widget }
end

-- An icon from icons/ with a label under it, in a box of w x h.
function M.icon(l, id, label, w, h)
    return M.centered(w, h, VerticalGroup:new{
        ImageWidget:new{ file = DIR .. "/icons/" .. id .. ".svg", width = l.icon, height = l.icon,
            alpha = true, is_icon = true },
        VerticalSpan:new{ width = l.gap / 4 },
        M.text(label, l.label_font, { width = w - l.gap / 2 }),
    })
end

-- Anything that can be tapped, and held if it has a hold_callback.
M.Tap = InputContainer:extend{}
function M.Tap:init()
    local size = self[1]:getSize()
    self.dimen = Geom:new{ w = size.w, h = size.h }
    local function range() return self.dimen end
    self.ges_events = { Tap = { GestureRange:new{ ges = "tap", range = range } } }
    if self.hold_callback then self.ges_events.Hold = { GestureRange:new{ ges = "hold", range = range } } end
end
function M.Tap:onTap()
    self.callback()
    return true
end
function M.Tap:onHold()
    self.hold_callback()
    return true
end

return M
