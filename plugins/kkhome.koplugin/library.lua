-- The library: a grid of covers with sort and filter, one screen at a time.
local ButtonDialog = require("ui/widget/buttondialog")
local Device = require("device")
local FileSearcher = require("apps/filemanager/filemanagerfilesearcher")
local Geom = require("ui/geometry")
local GestureRange = require("ui/gesturerange")
local HorizontalGroup = require("ui/widget/horizontalgroup")
local HorizontalSpan = require("ui/widget/horizontalspan")
local LeftContainer = require("ui/widget/container/leftcontainer")
local OverlapGroup = require("ui/widget/overlapgroup")
local RightContainer = require("ui/widget/container/rightcontainer")
local TopContainer = require("ui/widget/container/topcontainer")
local UIManager = require("ui/uimanager")
local VerticalGroup = require("ui/widget/verticalgroup")
local VerticalSpan = require("ui/widget/verticalspan")
local ffiUtil = require("ffi/util")
local Books = require("kkhome/books")
local Page = require("kkhome/view").Page
local model = require("kkhome/model")
local widgets = require("kkhome/widgets")

local centered, text, Tap = widgets.centered, widgets.text, widgets.Tap

local Library = Page:extend{ name = "kkhome_library" }

function Library.open(home)
    local self = Library:new{ home = home, list = {}, number = 1 }
    local opened
    self.books = Books.new(function()
        self:refresh(not opened)
        opened = true
    end, { max_cover_w = self.l.tile_w, max_cover_h = self.l.tile_h })
    self.books:load()
    UIManager:show(self, "ui")
    return self
end

function Library:init()
    Page.init(self)
    if Device:isTouchDevice() then
        local top = math.floor(self.dimen.h / 8)   -- belongs to the panel
        self.ges_events.Turn = { GestureRange:new{ ges = "swipe",
            range = Geom:new{ x = 0, y = top, w = self.dimen.w, h = self.dimen.h - top } } }
    end
    if Device:hasKeys() then
        self.key_events.Next = { { Device.input.group.PgFwd } }
        self.key_events.Previous = { { Device.input.group.PgBack } }
    end
end

-- New books, or another sort or filter.
function Library:refresh(hurry)
    local set = self.home.settings()
    self.books:add_progress()
    self.list = model.sort(model.filter(self.books.list, set.filter), set.sort, ffiUtil.strcoll)
    self:draw(hurry)
end

function Library:draw(hurry)
    self:rebuild()
    self.books:show_covers(self.files, hurry)
end

function Library:turn(step)
    local number = model.page(self.number + step, #self.list, self.l.per_page)
    if number ~= self.number then
        self.number = number
        self:draw(true)
    end
    return true
end
function Library:onNext() return self:turn(1) end
function Library:onPrevious() return self:turn(-1) end
function Library:onTurn(_, ges)
    if ges.direction == "west" then return self:turn(1) end
    if ges.direction == "east" then return self:turn(-1) end
end
function Library:onBack() self.home.close_library(); return true end

-- A word that opens a list of choices for the setting `key`.
function Library:choice(key, choices)
    local l, set = self.l, self.home.settings()
    local current = choices[1]
    for _, choice in ipairs(choices) do if choice.id == set[key] then current = choice end end
    local label = text(current.label .. " \u{25BE}", l.label_font)
    local tap
    -- The gap after the word can be tapped too.
    tap = Tap:new{ LeftContainer:new{ dimen = Geom:new{ w = label:getSize().w + l.margin, h = l.head }, label }, callback = function()
        local dialog
        local rows = {}
        for i, choice in ipairs(choices) do
            rows[i] = { { text = choice.label, menu_style = true, checked_func = function() return choice == current end,
                no_refresh_checkmark = true,   -- or it is drawn once more after the dialog is gone
                callback = function()
                    UIManager:close(dialog)
                    set[key] = choice.id
                    self.number = 1
                    self:refresh(true)
                end } }
        end
        dialog = ButtonDialog:new{ buttons = rows, width_factor = 0.5,
            anchor = function() return tap.dimen, true end }   -- true: below the word
        UIManager:show(dialog)
    end }
    return tap
end

function Library:tile(book)
    local l = self.l
    return self:cover(self.home.book(book.file), { w = l.tile_w, h = l.tile_h, font = l.label_font,
        label = model.label(book), callback = function() self.home.open_book(book.file) end,
        hold_callback = function() self:menu(book.file) end })
end

function Library:content()
    local l = self.l
    local first, pages
    self.number, pages, first = model.page(self.number, #self.list, l.per_page)
    self.files = {}
    local grid = VerticalGroup:new{ align = "left" }
    for i = first, math.min(first + l.per_page - 1, #self.list), l.tiles do
        local row = HorizontalGroup:new{ align = "top" }
        for j = i, math.min(i + l.tiles - 1, #self.list) do
            if j > i then table.insert(row, HorizontalSpan:new{ width = l.gap }) end
            table.insert(row, self:tile(self.list[j]))
            table.insert(self.files, self.list[j].file)
        end
        table.insert(grid, row)
        table.insert(grid, VerticalSpan:new{ width = l.tile_gap })
    end
    if #self.list == 0 and self.books and #self.books.missing == 0 then
        grid = centered(l.width, l.tile_h, text("No books here", l.date_font))
    end
    local bar = Geom:new{ w = l.width, h = l.head }
    local function arrow(sign, step, shown)
        return Tap:new{ callback = function() self:turn(step) end,
            centered(math.floor(l.width / 3), l.head, text(shown and sign or "", l.head_font)) }
    end
    return VerticalGroup:new{
        VerticalSpan:new{ width = l.status },
        self:head("Library", { { label = "Folders", callback = self.home.library },
            { label = "Home", callback = self.home.close_library } }),
        OverlapGroup:new{ dimen = bar,
            LeftContainer:new{ dimen = bar:copy(), HorizontalGroup:new{
                self:choice("sort", model.sorts), self:choice("filter", model.filters) } },
            RightContainer:new{ dimen = bar:copy(), text(self.books and self.books:state(#self.list) or "", l.label_font) },
        },
        TopContainer:new{ dimen = Geom:new{ w = l.width, h = self.dimen.h - l.status - 3 * l.head - l.tile_gap }, grid },
        HorizontalGroup:new{
            arrow("\u{2039}", -1, self.number > 1),
            centered(math.floor(l.width / 3), l.head, text(pages > 1 and self.number .. " / " .. pages or "", l.label_font)),
            arrow("\u{203A}", 1, self.number < pages),
        },
        VerticalSpan:new{ width = l.tile_gap },
    }
end

-- KOReader's long-press menu of a book, from its search results.
function Library:menu(file)
    FileSearcher.search_results = FileSearcher.search_results or {}   -- "Delete" looks into it
    FileSearcher.onMenuHold({
        ui = self.home.ui, item_table = {}, close_callback = self.home.library,
        _manager = { ui = self.home.ui, file_dialog_added_buttons = self.home.ui.filesearcher.file_dialog_added_buttons,
            updateItemTable = function()
                self.changed = true
                self.books:load()
            end },
    }, { path = file, is_file = true, idx = 0 })
end

function Library:close()
    self.books:stop()
    UIManager:close(self, "ui")
    if self.changed then self.home.ui.file_chooser:refreshPath() end
end

return Library
