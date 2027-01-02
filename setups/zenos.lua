-- ZenOS as the home screen: night mode from 21:00. Its night schedule needs
-- KOReader's autowarmth plugin off (setups/base.lua).
return {
    zenos = {
        features = { night_mode_schedule = true },
        night_mode_schedule = { night_on_h = 21 },
    },
}
