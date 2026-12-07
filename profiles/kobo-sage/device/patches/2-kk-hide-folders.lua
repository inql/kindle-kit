-- kk-hide-folders: the file browser stops listing folders that Kobo's own
-- software keeps in the storage root (notebooks, exports, fonts). The folders
-- stay on the device. KOReader has no setting for this, only a fixed list.
local FileChooser = require("ui/widget/filechooser")
local logger = require("logger")

local HIDDEN = { "My Notebooks", "Exported Annotations", "Exported Notebooks", "fonts" }

for _, name in ipairs(HIDDEN) do
    table.insert(FileChooser.exclude_dirs, "^" .. name .. "$")
end
logger.info("kk-hide-folders: hiding", table.concat(HIDDEN, ", "))
