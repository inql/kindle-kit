-- Kids setup only: always show the library as big covers (2 x 3 per page).
-- bookinfomanager lives in the CoverBrowser plugin, not yet on package.path here.
package.path = "plugins/coverbrowser.koplugin/?.lua;" .. package.path
local ok, BookInfoManager = pcall(require, "bookinfomanager")
if not ok then
    require("logger").warn("kids-view: bookinfomanager not available:", BookInfoManager)
    return
end
local wanted = {
    filemanager_display_mode = "mosaic_image",
    nb_cols_portrait = 2,
    nb_rows_portrait = 3,
}
for key, value in pairs(wanted) do
    if BookInfoManager:getSetting(key) ~= value then
        BookInfoManager:saveSetting(key, value)
    end
end
