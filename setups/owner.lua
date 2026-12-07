-- Owner text (private.owner_message, e.g. name and phone) near the bottom of the
-- sleep screen. Not set: no change.
local _, private = ...
local owner = private.owner_message

return {
    reader = {
        screensaver_show_message = owner and true or nil,
        screensaver_message = owner,
        screensaver_message_vertical_position = owner and 10 or nil,
    },
}
