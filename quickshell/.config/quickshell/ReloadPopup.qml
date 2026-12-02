import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts

// Custom replacement for Quickshell's built-in reload popup, anchored to
// the top-left corner instead of wherever the built-in one lands.
Scope {
    id: root

    property bool failed: false
    property string errorString: ""
    property bool visible: false

    Connections {
        target: Quickshell
        function onReloadCompleted() {
            Quickshell.inhibitReloadPopup();
            root.failed = false;
            root.errorString = "";
            root.visible = true;
            hideTimer.interval = 2000;
            hideTimer.restart();
        }
        function onReloadFailed(error) {
            Quickshell.inhibitReloadPopup();
            root.failed = true;
            root.errorString = String(error || "");
            root.visible = true;
            hideTimer.stop();
        }
    }

    Timer {
        id: hideTimer
        interval: 2000
        repeat: false
        onTriggered: if (!root.failed) root.visible = false
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            required property var modelData
            screen: modelData
            visible: root.visible

            WlrLayershell.namespace: "quickshell:reloadPopup"
            WlrLayershell.layer: WlrLayer.Overlay
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"

            anchors {
                top: true
                left: true
            }
            margins {
                top: 12
                left: 12
            }

            implicitWidth: popup.implicitWidth
            implicitHeight: popup.implicitHeight

            Rectangle {
                id: popup
                color: palette.active.window
                border.color: root.failed ? "#b53030" : palette.active.accent
                border.width: 1
                radius: 10
                implicitWidth: content.implicitWidth + 24
                implicitHeight: content.implicitHeight + 24

                ColumnLayout {
                    id: content
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 6

                    Text {
                        text: root.failed ? "Quickshell: Config reload failed" : "Quickshell: Config reloaded"
                        font.pixelSize: 16
                        color: palette.active.text
                    }

                    Text {
                        visible: root.failed && root.errorString !== ""
                        text: root.errorString
                        font.family: "monospace"
                        font.pixelSize: 12
                        color: palette.active.text
                        wrapMode: Text.Wrap
                        Layout.maximumWidth: 420
                    }

                    RowLayout {
                        visible: root.failed
                        spacing: 8
                        Text {
                            text: "Run"
                            color: palette.active.text
                        }
                        Rectangle {
                            color: palette.active.base
                            radius: 4
                            implicitWidth: logText.implicitWidth + 12
                            implicitHeight: logText.implicitHeight + 6
                            Text {
                                id: logText
                                anchors.centerIn: parent
                                text: "qs log -i " + Quickshell.shellId
                                font.family: "monospace"
                                font.pixelSize: 11
                                color: palette.active.text
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: Quickshell.clipboardText = logText.text
                            }
                        }
                        Text {
                            text: "to view the log."
                            color: palette.active.text
                        }
                    }

                    Rectangle {
                        visible: root.failed
                        Layout.alignment: Qt.AlignRight
                        color: "#c04040"
                        radius: 4
                        implicitWidth: 24
                        implicitHeight: 24
                        Text {
                            anchors.centerIn: parent
                            text: "×"
                            color: "white"
                            font.pixelSize: 16
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.visible = false
                        }
                    }
                }
            }
        }
    }
}
