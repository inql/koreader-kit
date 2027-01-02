-- Numbers for the tiles with a `fact` in apps.lua, from the database of KOReader's
-- statistics plugin: the time read today, and how many days in a row.
local DataStorage = require("datastorage")
local SQ3 = require("lua-ljsqlite3/init")
local lfs = require("libs/libkoreader-lfs")
local model = require("kkhome/model")

return function(now)
    local file = DataStorage:getSettingsDir() .. "/statistics.sqlite3"
    if not lfs.attributes(file, "mode") then return { today = model.duration(0), streak = "0" } end
    local db = SQ3.open(file, "ro")
    local function number(sql, time) return tonumber((db:rowexec(sql:format(time)))) end
    local seconds = number("SELECT sum(duration) FROM page_stat_data WHERE start_time >= %d", model.midnight(now, 0))
    -- One short look into the index for each day, however long the history is.
    local days = model.streak(now, function(time)
        return number("SELECT max(start_time) FROM page_stat_data WHERE start_time < %d", time)
    end)
    db:close()
    return { today = model.duration(seconds or 0), streak = tostring(days) }
end
