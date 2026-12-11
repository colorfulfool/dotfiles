import Quickshell
import Quickshell.Io
import QtQuick
import ".."

// Screen recording indicator: a pulsing red dot while screenrecord.sh
// has a live gpu-screen-recorder process. The script keeps its state in
// $XDG_RUNTIME_DIR/screenrecord.state (pid on line 1, file on line 2).
Item {
    id: root
    implicitWidth: 16
    implicitHeight: 16
    visible: active

    property bool active: false

    readonly property color dotColor: BarTheme.isLight ? "#C62828" : "#FF453A"

    Rectangle {
        id: dot
        anchors.centerIn: parent
        width: 10
        height: 10
        radius: width / 2
        color: root.dotColor

        SequentialAnimation on opacity {
            loops: Animation.Infinite
            running: root.active
            NumberAnimation {
                to: 0.3
                duration: 650
                easing.type: Easing.InOutQuad
            }
            NumberAnimation {
                to: 1.0
                duration: 650
                easing.type: Easing.InOutQuad
            }
        }
    }

    // A recording is live only while the pid in the state file still exists.
    Process {
        id: probe
        command: ["bash", "-c", "state=\"${XDG_RUNTIME_DIR:-/tmp}/screenrecord.state\"; [[ -f $state ]] || exit 1; read -r pid < \"$state\"; [[ -n $pid ]] && kill -0 \"$pid\" 2>/dev/null"]
        onExited: function(exitCode, exitStatus) {
            root.active = exitCode === 0;
        }
    }

    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: if (!probe.running) probe.running = true
    }

    Component.onCompleted: if (!probe.running) probe.running = true
}
