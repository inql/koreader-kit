-- kk-hide-folders: the file browser stops listing the PocketBook's own folders in
-- the storage root (apps and system files). The folders stay on the device.
-- KOReader has no setting for this, only a fixed list.
local FileChooser = require("ui/widget/filechooser")
local logger = require("logger")

local HIDDEN = { "applications", "system" }

for _, name in ipairs(HIDDEN) do
    table.insert(FileChooser.exclude_dirs, "^" .. name .. "$")
end
logger.info("kk-hide-folders: hiding", table.concat(HIDDEN, ", "))
