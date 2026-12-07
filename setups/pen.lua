-- Ink Away (pen plugin): palm rejection on, so a resting hand does not draw; a
-- finger scrolls and turns pages ("nothing": a finger does nothing).
return {
    reader = {
        inkaway_palm_reject = true,
        inkaway_finger_mode = "navigate",
    },
}
