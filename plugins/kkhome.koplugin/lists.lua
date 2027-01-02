-- All authors or all series in the library, and the books of one of them.
-- The books show in KOReader's search results view, so covers and the long-press
-- menu are the same as in the library.
local BookList = require("ui/widget/booklist")
local FileSearcher = require("apps/filemanager/filemanagerfilesearcher")
local Menu = require("ui/widget/menu")
local UIManager = require("ui/uimanager")
local ffiUtil = require("ffi/util")
local Books = require("kkhome/books")
local model = require("kkhome/model")

local Lists = { titles = { authors = "Authors", series = "Series" } }
Lists.__index = Lists

function Lists.open(ui, key, on_close)
    local self = setmetatable({ ui = ui, key = key }, Lists)
    self.menu = Menu:new{
        title = Lists.titles[key], subtitle = "", item_table = {}, covers_fullscreen = true,
        is_borderless = true, is_popout = false, title_bar_fm_style = true, is_enable_shortcut = false,
        onMenuSelect = function(_, item) self:open_shelf(item.group) end,   -- and stay open below it
        close_callback = function() self:stop(); on_close() end,
    }
    self.books = Books.new(function() self:show() end)
    UIManager:show(self.menu)
    self.books:load()
    return self
end

function Lists:show()
    local items = {}
    for i, group in ipairs(model.groups(self.books.list, self.key, ffiUtil.strcoll)) do
        items[i] = { text = group.name or "Unknown author", mandatory = tostring(#group.books), group = group }
    end
    self.menu:switchItemTable(nil, items, -1, nil, self.books:state(#self.books.list))
end

-- The books of one author or series.
function Lists:open_shelf(group)
    local search, chooser, items, copy = self.ui.filesearcher, self.ui.file_chooser, {}, {}
    for i, book in ipairs(group.books) do
        items[i] = chooser:getListItem(nil, book.name, book.file, book.attr, chooser:getCollate())
        copy[i] = items[i]
    end
    local shelf = BookList:new{
        name = "filesearcher",   -- the name CoverBrowser knows
        title = group.name or "Unknown author", subtitle = "", title_bar_fm_style = true, is_enable_shortcut = false,
        onMenuSelect = search.onMenuSelect, onMenuHold = search.onMenuHold,
        ui = self.ui, _manager = search,
    }
    -- The search would write its own title.
    shelf.switchItemTable = function(menu, _, list, ...)
        local n = #(list or menu.item_table)
        return BookList.switchItemTable(menu, nil, list, (...), nil, model.count(n))
    end
    -- "Delete" in the long-press menu also removes the book from the last search.
    local last_search = FileSearcher.search_results
    FileSearcher.search_results = copy
    shelf.close_callback = function()
        if not self.shelf then return end
        self.shelf = nil
        local changed = search.files_updated
        search:refreshFileManager()
        UIManager:close(shelf)
        search.booklist_menu = nil
        FileSearcher.search_results = last_search
        if changed and not self.closed then self.books:load() end
    end
    self.shelf, search.booklist_menu = shelf, shelf
    search:updateItemTable(items)
    UIManager:show(shelf)
end

function Lists:stop()
    self.closed = true
    self.books:stop()
    if self.shelf then self.shelf.close_callback() end
end

function Lists:close()
    self:stop()
    UIManager:close(self.menu)
end

return Lists
