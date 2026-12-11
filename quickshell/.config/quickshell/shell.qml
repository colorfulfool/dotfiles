import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import "plugins"

Scope {
    Variants {
        model: Quickshell.screens

        PanelWindow {
            required property var modelData
            screen: modelData

            anchors {
                top: true
            }
            margins {
                top: 0
            }
            color: "transparent"
            exclusionMode: ExclusionMode.Normal
            exclusiveZone: BarTheme.barHeight + BarTheme.barMarginTop
            implicitWidth: modelData.width
            implicitHeight: mainPill.implicitHeight + 28
            mask: Region {
                item: mainPill.pillItem
                Region {
                    item: pluginsPill.pillItem
                }
                Region {
                    item: jobsRow.active || recRow.active ? jobsPill.pillItem : maskNull
                }
                Region {
                    item: mediaRow.hasMedia ? mediaPill.pillItem : maskNull
                }
                Region {
                    item: weatherPill.pillItem
                }
            }
            BackgroundEffect.blurRegion: Region {
                item: mainPill.pillItem
                shape: RegionShape.Rect
                radius: 16
                Region {
                    item: pluginsPill.pillItem
                    shape: RegionShape.Rect
                    radius: 16
                }
                Region {
                    item: jobsRow.active || recRow.active ? jobsPill.pillItem : maskNull
                    shape: RegionShape.Rect
                    radius: 16
                }
                Region {
                    item: mediaRow.hasMedia ? mediaPill.pillItem : maskNull
                    shape: RegionShape.Rect
                    radius: 16
                }
                Region {
                    item: weatherPill.pillItem
                    shape: RegionShape.Rect
                    radius: 16
                }
            }

            Item {
                id: maskNull
                width: 0
                height: 0
            }

            Item {
                id: pillsRow
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: parent.top
                anchors.topMargin: BarTheme.barMarginTop
                width: mainPill.implicitWidth
                height: mainPill.implicitHeight

                Pill {
                    id: mainPill
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.verticalCenter: parent.verticalCenter

                    WorkspaceModule {
                        screen: modelData
                    }
                    TrayModule {
                    }
                    CpuModule {
                    }
                    MemoryModule {
                    }

                    RowLayout {
                        spacing: 8

                        NetworkModule {
                        }
                        BluetoothModule {
                        }
                        AudioModule {
                        }
                    }

                    BatteryModule {
                    }
                }

                Pill {
                    id: pluginsPill
                    anchors.left: mainPill.right
                    anchors.leftMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    padding: 16

                    PluginsModule {
                    }
                }

                Pill {
                    id: jobsPill
                    anchors.right: mainPill.left
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    padding: 13
                    spacing: 8
                    active: jobsRow.active || recRow.active

                    KdeJobsPlugin {
                        id: jobsRow
                    }

                    ScreenRecordPlugin {
                        id: recRow
                    }
                }

                Pill {
                    id: mediaPill
                    anchors.left: pluginsPill.right
                    anchors.leftMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    padding: 13
                    active: mediaRow.hasMedia

                    RemovableMediaModule {
                        id: mediaRow
                    }
                }

                Pill {
                    id: weatherPill
                    anchors.left: mediaRow.hasMedia ? mediaPill.right : pluginsPill.right
                    anchors.leftMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    padding: 16

                    OutsidePlugin {
                    }
                }
            }
        }
    }

    Notifications {
    }

    ReloadPopup {
    }
}

