-- Every KOReader setup: start in the file manager with the home folder locked,
-- no quickstart, each plugin loaded once.
local S = require("kk.settings")

return {
    reader = {
        start_with = "filemanager",
        lock_home_folder = true,
        ignore_hold_corners = true,
        full_refresh_count = 6,
        quickstart_shown_version = 209912310000,
        -- The home screen changes the light by the clock in place of "Auto warmth and night
        -- mode". ZenOS would disable it too, and ask for a restart on first start.
        plugins_disabled = S.replace({ autowarmth = true }),
        -- A second plugin path (or a symlinked KO_HOME) loads the home screen twice.
        extra_plugin_paths = S.replace({}),
    },
}
