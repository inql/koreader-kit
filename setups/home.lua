-- Our own home screen, plugins/kkhome.koplugin, in place of ZenOS: News (dev.news)
-- and Files (dev.files) as tiles. The light by the clock has each device's own
-- levels, so it is in the profile's config (kkhome.light). The row of tiles is
-- picked on the device.
local S = require("kk.settings")
local dev = ...

local folders = {}
if dev.news then folders[#folders + 1] = { id = "news", label = "News", path = dev.news } end
if dev.files then folders[#folders + 1] = { id = "files", label = "Files", path = dev.files } end

return {
    reader = {
        kkhome = { folders = S.replace(folders) },
        -- ZenOS, from older deploys, set this to a page of its own, and then nothing would happen.
        end_document_action = "pop-up",
    },
}
