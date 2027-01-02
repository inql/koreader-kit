-- Every book in the library folder and its subfolders, with the facts from
-- CoverBrowser's cache. What is not in the cache yet is read in the background.
local BookList = require("ui/widget/booklist")
local FileSearcher = require("apps/filemanager/filemanagerfilesearcher")
local UIManager = require("ui/uimanager")
local cache = require("bookinfomanager")
local filemanagerutil = require("apps/filemanager/filemanagerutil")
local model = require("kkhome/model")

-- CoverBrowser looks every 10 seconds whether its job has ended, and the next one waits for that.
cache.subprocesses_collect_interval = 1

local Books = {}
Books.__index = Books

-- By the file search of KOReader.
local function find_files()
    local path, text = FileSearcher.search_path, FileSearcher.search_string
    FileSearcher.search_path, FileSearcher.search_string = filemanagerutil.getHomeFolder(), "*"
    local search = setmetatable({ include_subfolders = true, include_metadata = false }, { __index = FileSearcher })
    local _, files = search:getList()
    FileSearcher.search_path, FileSearcher.search_string = path, text
    return files
end

-- The covers of `files` that are not there yet or too small: the library keeps
-- them in the size of its own grid. Also a text that changes when one is ready.
function Books.missing_covers(files, specs)
    local missing, state = {}, {}
    for i, file in ipairs(files) do
        local info = cache:getBookInfo(file, false) or {}
        state[i] = tostring(info.cover_w)
        if not info.cover_fetched or info.has_cover and cache.isCachedCoverInvalid(info, specs) then
            missing[#missing + 1] = { filepath = file, cover_specs = specs }
        end
    end
    return missing, table.concat(state, " ")
end

-- `changed` is called when there is something new to show. With `specs`, a cover
-- size, the covers are made too. Without load() it is only for covers.
function Books.new(changed, specs)
    local self = setmetatable({ changed = changed, specs = specs,
        list = {}, files = {}, missing = {}, runs = 0, loaded = true }, Books)
    self.poll = function() self:read() end
    return self
end

function Books:load()
    self.list, self.files, self.missing, self.runs, self.loaded = {}, {}, find_files(), 0, false
    self.total = #self.missing
    self:read()
end

-- These covers are on the screen now. `hurry`: the page was turned, so they go
-- before a job that is running.
function Books:show_covers(files, hurry)
    local missing, covers = Books.missing_covers(files, self.specs)
    local other = covers ~= self.covers or table.concat(files, "\n") ~= table.concat(self.files, "\n")
    self.files, self.covers = files, covers
    if other and #missing > 0 then
        self.hurry, self.runs = hurry, 0
        self:again(1)
    end
end

function Books:again(seconds)
    UIManager:unschedule(self.poll)
    UIManager:scheduleIn(seconds, self.poll)
end

-- Take the books that are in the cache by now, and have the others read.
function Books:read()
    local missing = {}
    for _, found in ipairs(self.missing) do
        local name, file, attr = unpack(found)
        local info = cache:getBookInfo(file, false)
        if not info or tonumber(info.in_progress or 0) ~= 0 then
            missing[#missing + 1] = found
        elseif not info._no_provider then
            self.list[#self.list + 1] = { name = name, file = file, attr = attr, added = attr.modification,
                title = not info.ignore_meta and info.title or model.title(file),
                authors = not info.ignore_meta and info.authors or nil,
                series = info.series, series_index = tonumber(info.series_index) }
        end
    end
    local jobs, covers = Books.missing_covers(self.files, self.specs)
    local news = not self.loaded or #missing < #self.missing or covers ~= self.covers
    self.missing, self.covers, self.loaded = missing, covers, true
    for _, found in ipairs(missing) do jobs[#jobs + 1] = { filepath = found[2], cover_specs = self.specs } end
    if news then self.runs = 0 end
    -- Another list of covers stops the job, because its covers come first. Give up
    -- on books that stay unread in three runs.
    if #jobs > 0 and (self.hurry or not cache:isExtractingInBackground()) then
        self.hurry = false
        self.runs = self.runs + 1
        if self.runs > 3 then
            self.missing, jobs, news = {}, {}, true
        else
            cache:extractInBackground(jobs)
        end
    end
    if #jobs > 0 then self:again(2) end
    if news then self.changed() end
end

-- "12 books" for the `n` books on show, or how far the reading is.
function Books:state(n)
    if #self.missing > 0 then
        return ("Reading books: %d of %d"):format(self.total - #self.missing, self.total)
    end
    return model.count(n)
end

-- What changes when books are read: status, progress and when it was open last.
function Books:add_progress()
    local read = {}
    for _, item in ipairs(require("readhistory").hist) do read[item.file] = item.time end
    for _, book in ipairs(self.list) do
        book.status = BookList.getBookStatus(book.file)
        book.percent = BookList.getBookInfo(book.file).percent_finished
        book.read = read[book.file]
    end
end

function Books:stop() UIManager:unschedule(self.poll) end

return Books
