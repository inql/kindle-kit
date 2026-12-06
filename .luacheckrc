std = "luajit"
max_line_length = false
globals = { "G_reader_settings" }
files["tests/unit"] = { std = "+busted" }
files["profiles/*/tests/unit"] = { std = "+busted" }
files[".busted"] = { std = "+busted" }
