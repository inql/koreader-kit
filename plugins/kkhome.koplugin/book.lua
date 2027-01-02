-- The page of one book: cover, facts, a button to read it, its status and the description.
local BookList = require("ui/widget/booklist")
local HorizontalGroup = require("ui/widget/horizontalgroup")
local HorizontalSpan = require("ui/widget/horizontalspan")
local TextBoxWidget = require("ui/widget/textboxwidget")
local UIManager = require("ui/uimanager")
local VerticalGroup = require("ui/widget/verticalgroup")
local VerticalSpan = require("ui/widget/verticalspan")
local filemanagerutil = require("apps/filemanager/filemanagerutil")
local lfs = require("libs/libkoreader-lfs")
local util = require("util")
local Page = require("kkhome/view").Page
local model = require("kkhome/model")
local widgets = require("kkhome/widgets")

local face, text, Tap = widgets.face, widgets.text, widgets.Tap

local Book = Page:extend{ name = "kkhome_book" }

-- `back` is the name of the page below this one.
function Book.open(home, file, back)
    local self = Book:new{ home = home, file = file, back = back }
    UIManager:show(self, "ui")
    if pcall(require, "bookinfomanager") then   -- the library has smaller covers
        self.books = require("kkhome/books").new(function() self:rebuild() end,
            { max_cover_w = self.l.cover_w, max_cover_h = self.l.cover_h })
        self.books:show_covers({ file }, true)
    end
    return self
end

-- Text over as many lines as it needs, up to `h` pixels.
local function paragraph(str, font, px, w, h)
    return TextBoxWidget:new{ text = str, face = face(font, px), width = w, height = h,
        height_adjust = true, height_overflow_show_ellipsis = true }
end

function Book:facts(title, props, w)
    local l = self.l
    local group = VerticalGroup:new{ align = "left",
        paragraph(title, "tfont", l.title_font, w, math.floor(l.cover_h / 2)) }
    for _, fact in ipairs(model.facts(props, BookList.getBookInfo(self.file), BookList.getBookStatus(self.file))) do
        table.insert(group, VerticalSpan:new{ width = math.floor(l.gap / 2) })
        table.insert(group, text(fact, l.text_font, { width = w }))
    end
    return group
end

-- KOReader's own buttons for the status; the one that is set has a tick.
function Book:status()
    local l, row = self.l, HorizontalGroup:new{}
    local opened = BookList.hasBookBeenOpened(self.file)
    local buttons = filemanagerutil.genStatusButtonsRow(opened and BookList.getDocSettings(self.file) or self.file,
        function() self:update() end)
    local w = math.floor((l.width - (#buttons - 1) * l.gap) / #buttons)
    for i, button in ipairs(buttons) do
        if i > 1 then table.insert(row, HorizontalSpan:new{ width = l.gap }) end
        table.insert(row, Tap:new{ callback = function() if button.enabled then button.callback() end end,
            widgets.button(l, button.text, l.label_font, w, l.bar) })
    end
    return row
end

function Book:content()
    local l, home, file = self.l, self.home, self.file
    local function read() home.open_book(file) end
    local props, book = home.ui.bookinfo:getDocProps(file, nil, true), home.book(file)
    local page = VerticalGroup:new{ align = "left",
        VerticalSpan:new{ width = l.status },
        self:head("Book", { { label = "More", callback = function() home.book_menu(file, function() self:update() end) end },
            { label = self.back, callback = home.close_book } }),
        VerticalSpan:new{ width = l.gap },
        HorizontalGroup:new{ align = "top",
            self:cover(book, { w = l.cover_w, h = l.cover_h, font = l.head_font, label = "", callback = read }),
            HorizontalSpan:new{ width = l.margin },
            self:facts(book.title, props, l.width - l.cover_w - l.margin) },
        Tap:new{ callback = read,
            widgets.button(l, model.read_label(BookList.getBookStatus(file)), l.head_font, l.width, l.button, true) },
        VerticalSpan:new{ width = l.gap },
        self:status(),
        VerticalSpan:new{ width = l.margin },
    }
    local rest = self.dimen.h - page:getSize().h - l.margin
    if props.description then
        table.insert(page, Tap:new{ callback = function() home.ui.bookinfo:onShowBookDescription(props.description) end,
            paragraph(util.htmlToPlainTextIfHtml(props.description), "cfont", l.text_font, l.width, rest) })
        page:resetLayout()
        rest = self.dimen.h - page:getSize().h
    end
    table.insert(page, VerticalSpan:new{ width = rest })
    page:resetLayout()
    return page
end

-- Something was changed here or in the menu. The page below is told when this one closes.
function Book:update()
    self.changed = true
    if not lfs.attributes(self.file) then return self.home.close_book() end
    self:rebuild()
    if self.books then self.books:show_covers({ self.file }, true) end   -- the menu can delete the cover
end

function Book:onBack() self.home.close_book(); return true end

function Book:close()
    if self.books then self.books:stop() end
    UIManager:close(self, "ui")
end

return Book
