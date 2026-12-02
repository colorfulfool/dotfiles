pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// Shared weather readout for the bar widgets: apparent temperature and US AQI
// for the configured omarchy weather location (or IP auto-detect when unset).
Item {
    id: root

    property real temperature: NaN
    property real apparentTemperature: NaN
    property real aqi: NaN
    property int weatherCode: -1
    property bool isDay: true
    property bool refreshQueued: false

    // Apply a JSON payload from either the on-disk cache or a live fetch.
    function apply(raw) {
        raw = String(raw || "").trim();
        if (!raw)
            return;
        try {
            var data = JSON.parse(raw);
            var temp = parseFloat(data.temperature);
            var apparent = parseFloat(data.apparent);
            var aqi = parseFloat(data.aqi);
            var weather = parseInt(data.weather, 10);
            if (!isNaN(temp))
                root.temperature = temp;
            if (!isNaN(apparent))
                root.apparentTemperature = apparent;
            if (!isNaN(aqi))
                root.aqi = aqi;
            if (!isNaN(weather))
                root.weatherCode = weather;
            if (data.day !== null && data.day !== undefined)
                root.isDay = Number(data.day) !== 0;
        } catch (e) {
        }
    }

    // Stale-while-revalidate: show the last successful read immediately on
    // startup, then let weatherProc fetch and overwrite it in the background.
    FileView {
        id: cacheFile
        path: Quickshell.cachePath("weather.json")
        blockLoading: true
    }
    Component.onCompleted: root.apply(cacheFile.text())

    function refresh() {
        if (weatherProc.running) {
            root.refreshQueued = true;
            return;
        }
        weatherProc.running = true;
    }

    Process {
        id: weatherProc
        command: ["bash", Quickshell.shellPath("weather-data.sh"), Quickshell.cachePath("weather.json")]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                root.apply(text);
                if (root.refreshQueued) {
                    root.refreshQueued = false;
                    Qt.callLater(root.refresh);
                }
            }
        }
    }

    Timer {
        interval: 10 * 60 * 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }
}
