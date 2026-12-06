-- KOReader on the Kobo Sage, for writing in books with a pen.
-- Ink Away reads its settings from settings.reader.lua (ink/view.lua, v4.7.0).
return {
    dir = ".adds/koreader",
    reader = {
        -- Palm rejection is off by default on Kobo; on, a resting hand does not draw.
        inkaway_palm_reject = true,
        -- With palm rejection on, a finger scrolls and turns pages ("nothing": a finger does nothing).
        inkaway_finger_mode = "navigate",
    },
}
