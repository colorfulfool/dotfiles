import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Layouts

RowLayout {
    id: memRoot

    Layout.minimumWidth: 40
    spacing: 5

    property string memValue: "--.-GB"

    BarText {
        text: ""
        // U+EFC5 is also claimed by the URW C059 font (as a blank), so
        // fontconfig fallback picks that before the Nerd Font and the icon
        // renders broken. Pin the icon to the Nerd Font.
        font.family: "JetBrainsMono Nerd Font"
        opacity: BarTheme.dim
        Layout.alignment: Qt.AlignBaseline
    }

    BarText {
        text: memRoot.memValue
        opacity: BarTheme.dim
        horizontalAlignment: Text.AlignLeft
        Layout.alignment: Qt.AlignBaseline
    }

    Process {
        id: memProc
        running: true
        command: ["sh", "-c", "awk '/MemTotal:/{t=$2}/MemAvailable:/{a=$2}END{printf \"%.1f\",(t-a)/1048576}' /proc/meminfo"]
        stdout: StdioCollector {
            onStreamFinished: {
                const gb = parseFloat(text.trim());
                if (!isNaN(gb))
                    memRoot.memValue = gb.toFixed(1) + "GB";
            }
        }
    }

    Timer {
        interval: 5000
        running: true
        repeat: true
        onTriggered: memProc.running = true
    }

    TapHandler {
        onTapped: Quickshell.execDetached(["toggle-better-control", "-B"])
    }

    HoverHandler {
        cursorShape: Qt.PointingHandCursor
    }
}
