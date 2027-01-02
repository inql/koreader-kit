-- All authors or all series in the library, and the books of one of them.
-- The facts come from CoverBrowser's cache; books that are not in it yet are
-- read in the background. The books show in KOReader's search results view, so
-- covers and the long-press menu are the same as in the library.
local BookList = require("ui/widget/booklist")
local FileSearcher = require("apps/filemanager/filemanagerfilesearcher")
local Menu = require("ui/widget/menu")
local UIManager = require("ui/uimanager")
local ffiUtil = require("ffi/util")
local filemanagerutil = require("apps/filemanager/filemanagerutil")
local cache = require("bookinfomanager")
local model = require("kkhome/model")

local Lists = { titles = { authors = "Authors", series = "Series" } }
Lists.__index = Lists

local function count(n) return n == 1 and "1 book" or n .. " books" end

-- Every book below the library folder, by the file search of KOReader.
local function find_books()
    local path, text = FileSearcher.search_path, FileSearcher.search_string
    FileSearcher.search_path, FileSearcher.search_string = filemanagerutil.getHomeFolder(), "*"
    local search = setmetatable({ include_subfolders = true, include_metadata = false }, { __index = FileSearcher })
    local _, files = search:getList()
    FileSearcher.search_path, FileSearcher.search_string = path, text
    return files
end

function Lists.open(ui, key, on_close)
    local self = setmetatable({ ui = ui, key = key }, Lists)
    self.menu = Menu:new{
        title = Lists.titles[key], subtitle = "", item_table = {}, covers_fullscreen = true,
        is_borderless = true, is_popout = false, title_bar_fm_style = true, is_enable_shortcut = false,
        onMenuSelect = function(_, item) self:open_shelf(item.group) end,   -- and stay open below it
        close_callback = function() self:stop(); on_close() end,
    }
    self.poll = function() self:read_missing() end
    UIManager:show(self.menu)
    self:load()
    return self
end

function Lists:load()
    self.books, self.missing, self.runs = {}, find_books(), 0
    self.total = #self.missing
    self:read_missing()
end

-- Take the books that are in the cache by now, and have the others read.
function Lists:read_missing()
    local missing = {}
    for _, found in ipairs(self.missing) do
        local name, file, attr = unpack(found)
        local info = cache:getBookInfo(file, false)
        if not info or tonumber(info.in_progress or 0) ~= 0 then
            missing[#missing + 1] = found
        elseif not info._no_provider then
            self.books[#self.books + 1] = { name = name, file = file, attr = attr,
                title = info.title or model.title(file), authors = info.authors,
                series = info.series, series_index = tonumber(info.series_index) }
        end
    end
    local news = #missing < #self.missing or self.runs == 0
    self.missing = missing
    -- Opening a shelf stops the job, because the covers come first. Give up on
    -- books that stay unread in three runs.
    if #missing > 0 and not cache:isExtractingInBackground() then
        if news then self.runs = 0 end
        self.runs = self.runs + 1
        if self.runs > 3 then
            self.missing = {}
        else
            local jobs = {}
            for i, found in ipairs(missing) do jobs[i] = { filepath = found[2] } end
            cache:extractInBackground(jobs)
        end
    end
    if news or #self.missing == 0 then self:show() end
    if #self.missing > 0 then UIManager:scheduleIn(2, self.poll) end
end

function Lists:show()
    local items = {}
    for i, group in ipairs(model.groups(self.books, self.key, ffiUtil.strcoll)) do
        items[i] = { text = group.name or "Unknown author", mandatory = tostring(#group.books), group = group }
    end
    local state = count(#self.books)
    if #self.missing > 0 then
        state = ("Reading books: %d of %d"):format(self.total - #self.missing, self.total)
    end
    self.menu:switchItemTable(nil, items, -1, nil, state)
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
        return BookList.switchItemTable(menu, nil, list, (...), nil, count(n))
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
        if changed and not self.closed then self:load() end
    end
    self.shelf, search.booklist_menu = shelf, shelf
    search:updateItemTable(items)
    UIManager:show(shelf)
end

function Lists:stop()
    self.closed = true
    UIManager:unschedule(self.poll)
    if self.shelf then self.shelf.close_callback() end
end

function Lists:close()
    self:stop()
    UIManager:close(self.menu)
end

return Lists
