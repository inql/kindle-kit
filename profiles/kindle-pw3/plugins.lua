-- Plugin catalog, read by tools/plugins.lua. url + sha256 live in vendor.lock.
--   required  always installed, not in the picker; default  picked when nothing is saved
--   modes     setups the plugin runs in; it is disabled in every other setup
--   owner     pinned: deploy.sh installs and re-pins it on every deploy
--             device: deploy.sh installs it once if missing, then never touches it
--                     (updates come from Storefront on the device)
--   config    per setup, changes that setup's config only when the plugin is picked
return {
    { id = "zenos", zip = "zenos.koplugin.zip", required = true, owner = "pinned", modes = { "adult", "kids" } },
    {
        id = "sudokuplus", zip = "sudokuplus.koplugin.zip", default = true, owner = "pinned", modes = { "adult" },
        label = "Sudoku+ game, Controls button (adult)",
        config = {
            adult = function(mode)
                local qs = mode.zenos.quick_settings
                table.insert(qs.button_order, "cb_sudoku")
                qs.show_buttons.cb_sudoku = true
                table.insert(qs.custom_buttons,
                    { id = "cb_sudoku", label = "Sudoku", icon = "quick_puzzle", action = { sudokuplus_open = true } })
            end,
        },
    },
    {
        id = "storefront", zip = "storefront.koplugin.zip", default = true, owner = "device", modes = { "adult" },
        label = "Storefront: find and update plugins on the device, Tools menu (adult)",
    },
}
