std = "luajit"
max_line_length = false
globals = { "G_reader_settings", "G_defaults" }
files["tests/unit"] = { std = "+busted" }
files["profiles/*/tests/unit"] = { std = "+busted" }
files["plugins/*/tests"] = { std = "+busted" }
files[".busted"] = { std = "+busted" }
