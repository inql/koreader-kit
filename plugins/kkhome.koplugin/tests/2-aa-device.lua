-- Gives the emulated device of KOReader the light and sleep of the real one.
local Device = require("device")
local powerd = Device:getPowerDevice()
local no = function() return false end
powerd.fl_max = tonumber(os.getenv("KK_LIGHT_MAX"))
powerd.fl_intensity = 6
local warmth = tonumber(os.getenv("KK_WARMTH_MAX"))
if warmth == 0 then
    Device.hasNaturalLight = no
else
    powerd.fl_warmth_max, powerd.warmth_scale, powerd.fl_warmth = warmth, 100 / warmth, 0
end
if os.getenv("KK_SLEEP") == "no" then Device.canSuspend = no end
