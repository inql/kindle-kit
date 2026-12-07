-- Battery warning while reading (built-in device status alarm); battery saver:
-- sleep after 10 idle minutes, Wi-Fi off when idle.
return {
    reader = {
        device_status_battery_alarm = true,
        device_status_battery_threshold = 15,
        auto_suspend_timeout_seconds = 600,
        auto_disable_wifi = true,
    },
}
