-- Light by the clock, in a book too. The setting, with levels as the quick panel shows them:
--   kkhome.light = { day = { at = "07:00", brightness = 12, warmth = 0, night_mode = false },
--                    night = { at = "21:00", brightness = 6, warmth = 6, night_mode = true } }
-- Each part is set once, when it starts or at the next wake: what the reader changes
-- by hand stays until the next part. A light that is off stays off.
local Device = require("device")
local Event = require("ui/event")
local UIManager = require("ui/uimanager")
local model = require("kkhome/model")

local M = {}

local function set(part)
    local powerd = Device:getPowerDevice()
    if part.brightness and Device:hasFrontlight() then
        if powerd:isFrontlightOn() then
            powerd:setIntensity(part.brightness)
        else   -- the level for when it is turned on, also by KOReader after a wake
            powerd.fl_intensity = powerd:normalizeIntensity(part.brightness)
        end
    end
    if part.warmth and Device:hasNaturalLight() then powerd:setWarmth(powerd:fromNativeWarmth(part.warmth)) end
    if part.night_mode ~= nil then UIManager:broadcastEvent(Event:new("SetNightMode", part.night_mode)) end
end

function M.stop() UIManager:unschedule(M.check) end

function M.check()
    M.stop()
    local plan = (G_reader_settings:readSetting("kkhome") or {}).light
    if not plan then return end
    local part, since, next_at = model.light_part(plan, os.time())
    if G_reader_settings:readSetting("kkhome_light_since") ~= since then
        G_reader_settings:saveSetting("kkhome_light_since", since)
        set(part)
    end
    UIManager:scheduleIn(next_at - os.time(), M.check)
end

return M
