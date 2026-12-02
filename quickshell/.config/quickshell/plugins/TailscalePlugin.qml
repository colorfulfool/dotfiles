import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import ".."

// Tailscale 3x3 mark, lit when the backend is Running, faded
// otherwise. Left click toggles up/down. Right click opens a menu with
// every logged-in tailnet ("None" first, which disconnects), the active
// one check-marked; picking another switches profiles.
Item {
    id: tailscaleCell
    implicitWidth: 16
    implicitHeight: 16
    visible: installed

    property bool installed: false
    property bool connected: false
    property bool workNetwork: false
    property bool retried: false
    property string currentTailnet: ""
    // [{ id, tailnet, account, nickname, selected }] from
    // `tailscale switch --list --json`.
    property var networks: []
    // Command replayed once the operator (polkit) grant succeeds.
    property var pendingCommand: []
    // Work tailnet color. No badge/chip: the mark itself changes color so
    // the asvla.com state is unmistakable next to the personal state.
    readonly property color workTint: BarTheme.isLight ? "#1818B2" : "#8FB3FF"
    readonly property color dotColor: workNetwork ? workTint : BarTheme.fg
    readonly property string user: Quickshell.env("USER") || Quickshell.env("LOGNAME") || ""
    readonly property bool busy: actionProc.running || operatorProc.running

    function refresh() {
        if (!installed)
            return;
        if (!tailscaleProbe.running)
            tailscaleProbe.running = true;
        if (!listProc.running)
            listProc.running = true;
    }

    // Single entry point for everything that talks to tailscaled, so the
    // "Access denied" -> pkexec -> replay handling lives in one place.
    function runAction(cmd) {
        if (!installed || busy)
            return;
        retried = false;
        pendingCommand = cmd;
        actionProc.command = cmd;
        actionProc.running = true;
    }

    function replayAction() {
        if (pendingCommand.length === 0)
            return;
        actionProc.command = pendingCommand;
        actionProc.running = true;
    }

    function runToggle() {
        runAction(connected ? ["tailscale", "down"] : ["tailscale", "up"]);
    }

    function toggle() {
        runToggle();
    }

    function switchTo(id) {
        // Profiles are addressed by their stable short ID (names contain
        // dots/at-signs). `tailscale up` after the switch brings the
        // backend up again when the old profile was stopped.
        runAction(["bash", "-c", "tailscale switch \"$1\" && tailscale up", "tailscale-switch", id]);
    }

    function disconnect() {
        runAction(["tailscale", "down"]);
    }

    function toggleMenu() {
        if (!installed)
            return;
        if (menu.menuOpen) {
            menu.menuOpen = false;
            return;
        }
        menu.dismissArmed = false;
        menu.menuOpen = true;
        menuArmTimer.restart();
        refresh();
    }

    function networkLabel(profile) {
        var tailnet = String(profile.tailnet || "");
        if (tailnet !== "")
            return tailnet;
        var account = String(profile.account || "");
        return account !== "" ? account : String(profile.id || "");
    }

    // The profile whose tailnet the backend is on right now. `selected`
    // is what tailscale itself reports; the name comparison covers older
    // tailscaled versions that omit the flag.
    function isActiveProfile(profile) {
        if (!connected)
            return false;
        if (profile.selected === true)
            return true;
        return currentTailnet !== "" && String(profile.tailnet || "").toLowerCase() === currentTailnet.toLowerCase();
    }

    Item {
        anchors.centerIn: parent
        width: 14
        height: 14
        opacity: 1.0

        Repeater {
            model: [0.24, 0.24, 0.24, 1, 1, 1, 0.24, 1, 0.24]
            Rectangle {
                required property real modelData
                required property int index
                width: 4
                height: 4
                radius: 2
                x: (index % 3) * 5
                y: Math.floor(index / 3) * 5
                color: tailscaleCell.dotColor
                opacity: tailscaleCell.connected ? modelData : 0.24
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: mouse => {
            if (mouse.button === Qt.RightButton)
                tailscaleCell.toggleMenu();
            else
                tailscaleCell.toggle();
        }
    }

    // Dismiss the menu when focus moves to another window. Events arriving
    // right at open (from the opening click itself) must be ignored, hence
    // the arming delay. Outside clicks are handled by the focus grab below
    // (same pattern as TrayModule/RemovableMediaModule).
    Timer {
        id: menuArmTimer
        interval: 600
        onTriggered: menu.dismissArmed = true
    }

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if ((event.name === "activewindow" || event.name === "activewindowv2") && menu.dismissArmed)
                menu.menuOpen = false;
        }
    }

    HyprlandFocusGrab {
        active: menu.menuOpen && menu.backingWindowVisible
        windows: [menu]
        onCleared: menu.menuOpen = false
    }

    PopupWindow {
        id: menu
        property bool menuOpen: false
        property bool dismissArmed: false

        visible: menuOpen && tailscaleCell.visible
        onVisibleChanged: {
            if (!visible)
                dismissArmed = false;
        }
        anchor.item: tailscaleCell
        anchor.rect.x: 0 - (14 + tailscaleCell.width / 2)
        // Popup bg top sits 4px below the pill's bottom edge (pill is
        // BarTheme.barHeight tall, icon centered within it). Same math as
        // the RemovableMediaModule menu.
        anchor.rect.y: (BarTheme.barHeight - tailscaleCell.height) / 2 + tailscaleCell.height + 4 - 14
        color: "transparent"
        implicitWidth: menuLayout.implicitWidth + 48
        implicitHeight: menuLayout.implicitHeight + 44

        RectangularShadow {
            anchors.fill: menuBg
            offset: Qt.vector2d(0, 2)
            color: Qt.rgba(0, 0, 0, 0.55)
            blur: 12
            spread: 0
            radius: 8
        }

        Rectangle {
            id: menuBg
            anchors.fill: parent
            anchors.margins: 14
            radius: 8
            color: BarTheme.menu
            clip: true

            ColumnLayout {
                id: menuLayout
                anchors.fill: parent
                anchors.margins: 8
                spacing: 0

                Repeater {
                    model: {
                        var rows = [{
                            kind: "none",
                            key: "",
                            label: "None",
                            checked: !tailscaleCell.connected,
                            work: false
                        }];
                        var nets = tailscaleCell.networks;
                        for (var i = 0; i < nets.length; ++i) {
                            var profile = nets[i];
                            rows.push({
                                kind: "profile",
                                key: String(profile.id || ""),
                                label: tailscaleCell.networkLabel(profile),
                                checked: tailscaleCell.isActiveProfile(profile),
                                work: String(profile.tailnet || "").toLowerCase() === "asvla.com"
                            });
                        }
                        return rows;
                    }

                    Item {
                        id: entry
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.preferredHeight: 28
                        implicitWidth: entryLabel.implicitWidth + 72

                        Rectangle {
                            anchors.fill: parent
                            radius: 4
                            color: entryMa.containsMouse ? BarTheme.hover : "transparent"
                        }

                        BarText {
                            id: entryLabel
                            anchors.left: parent.left
                            anchors.leftMargin: 10
                            anchors.right: entryCheck.left
                            anchors.rightMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            elide: Text.ElideRight
                            text: entry.modelData.label
                        }

                        BarText {
                            id: entryCheck
                            anchors.right: parent.right
                            anchors.rightMargin: 10
                            anchors.verticalCenter: parent.verticalCenter
                            width: 12
                            horizontalAlignment: Text.AlignHCenter
                            text: entry.modelData.checked ? "✓" : ""
                            color: entry.modelData.work ? tailscaleCell.workTint : BarTheme.fg
                        }

                        MouseArea {
                            id: entryMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                var row = entry.modelData;
                                menu.menuOpen = false;
                                if (row.kind === "none")
                                    tailscaleCell.disconnect();
                                else
                                    tailscaleCell.switchTo(row.key);
                            }
                        }
                    }
                }

            }
        }
    }

    // status --json reports BackendState Running/Stopped/NeedsLogin/...;
    // anything but Running reads as disconnected. CurrentTailnet.Name
    // identifies which tailnet the profile is logged into.
    Process {
        id: tailscaleProbe
        command: ["tailscale", "status", "--json"]
        stdout: StdioCollector {
            onStreamFinished: {
                var connected = false;
                var work = false;
                var tailnet = "";
                try {
                    var status = JSON.parse(text);
                    connected = status.BackendState === "Running";
                    var current = status.CurrentTailnet || {};
                    tailnet = String(current.Name || "");
                    work = connected && tailnet.toLowerCase() === "asvla.com";
                } catch (e) {
                    connected = false;
                }
                tailscaleCell.connected = connected;
                tailscaleCell.workNetwork = work;
                tailscaleCell.currentTailnet = tailnet;
            }
        }
    }

    // Every profile logged into this machine, including the selected one
    // while the backend is down.
    Process {
        id: listProc
        command: ["tailscale", "switch", "--list", "--json"]
        stdout: StdioCollector {
            onStreamFinished: {
                var nets = [];
                try {
                    var parsed = JSON.parse(text);
                    for (var i = 0; i < parsed.length; ++i) {
                        var profile = parsed[i] || {};
                        nets.push({
                            id: String(profile.id || ""),
                            tailnet: String(profile.tailnet || ""),
                            account: String(profile.account || ""),
                            nickname: String(profile.nickname || ""),
                            selected: profile.selected === true
                        });
                    }
                } catch (e) {
                    nets = [];
                }
                // Only reassign on real change so an open menu is not
                // rebuilt on every poll.
                if (JSON.stringify(nets) !== JSON.stringify(tailscaleCell.networks))
                    tailscaleCell.networks = nets;
            }
        }
    }

    Timer {
        id: tailscalePoll
        interval: 15000
        repeat: true
        running: tailscaleCell.installed
        onTriggered: tailscaleCell.refresh()
    }

    Timer {
        id: tailscaleRefreshSoon
        interval: 2500
        repeat: false
        onTriggered: tailscaleCell.refresh()
    }

    Process {
        id: actionProc
        stdout: StdioCollector {
            id: actionStdout
        }
        stderr: StdioCollector {
            id: actionStderr
        }
        onExited: function(exitCode, exitStatus) {
            var err = String(actionStderr.text || "");
            if (exitCode !== 0 && err.indexOf("Access denied") !== -1 && !tailscaleCell.retried && tailscaleCell.user !== "") {
                tailscaleCell.retried = true;
                operatorProc.running = true;
            } else if (exitCode === 0) {
                tailscaleCell.refresh();
            } else {
                tailscaleRefreshSoon.restart();
            }
        }
    }

    // One-time authorization so up/down/switch work without sudo
    // afterwards, same as omarchy's own tailscale panel. Pops a polkit
    // dialog.
    Process {
        id: operatorProc
        command: ["pkexec", "tailscale", "set", "--operator=" + tailscaleCell.user]
        onExited: function(exitCode, exitStatus) {
            if (exitCode === 0)
                tailscaleCell.replayAction();
            else
                tailscaleRefreshSoon.restart();
        }
    }

    Process {
        id: whichProc
        command: ["bash", "-c", "command -v tailscale >/dev/null"]
        onExited: function(exitCode, exitStatus) {
            tailscaleCell.installed = exitCode === 0;
            if (exitCode === 0)
                tailscaleCell.refresh();
        }
    }

    Component.onCompleted: whichProc.running = true
}
