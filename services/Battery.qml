pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.UPower
import qs.config

Singleton {
    id: root

    readonly property var dev: UPower.displayDevice
    readonly property bool available: dev?.isLaptopBattery ?? false
    readonly property real percent: {
        const p = dev?.percentage ?? 0
        return Math.round(p <= 1 ? p * 100 : p)
    }
    readonly property bool pluggedIn: !UPower.onBattery
    readonly property bool charging: dev?.state === UPowerDeviceState.Charging
    readonly property bool full: dev?.state === UPowerDeviceState.FullyCharged

    signal plugged()
    signal unplugged()
    signal low()

    property bool warnedLow: false

    onPluggedInChanged: {
        if (!available) return
        pluggedIn ? plugged() : unplugged()
        if (pluggedIn) warnedLow = false
    }
    onPercentChanged: {
        if (!available || percent <= 0) return
        if (!pluggedIn && percent <= Config.lowBattery && !warnedLow) {
            warnedLow = true
            low()
        } else if (percent > Config.lowBattery + 5) {
            warnedLow = false
        }
    }
}
