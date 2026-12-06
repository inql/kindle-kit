-- Private values from a profile's config/local.lua (ignored by git), see
-- config/local.example.lua. M.file or KK_LOCAL point to another file (tests).
local M = {}

-- config_dir: the profile's config folder.
function M.load(config_dir)
    local ok, t = pcall(dofile, M.file or os.getenv("KK_LOCAL") or (config_dir .. "/local.lua"))
    return ok and type(t) == "table" and t or {}
end

return M
