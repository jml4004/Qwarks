import QtQuick
import QtQuick.Layouts
import "components"

Item {
    id: root

    required property var theme
    property Item blurSource: null
    property bool launcherOpen: false
    property bool controlCenterOpen: false
    property int unreadNotifications: 0

    signal toggleLauncher()
    signal toggleControlCenter()
    signal launchApp(string execCmd)
    signal contextMenuRequested(var itemData, real anchorX)

    implicitWidth: Math.max(460, dockPanel.implicitWidth + 32)
    implicitHeight: 108

    // Reusable floating tooltip pill
    component DockTooltip: Rectangle {
        property string label: ""
        property bool shown: false

        visible: shown && label.length > 0
        anchors.bottom: parent.top
        anchors.bottomMargin: 10
        anchors.horizontalCenter: parent.horizontalCenter
        width: tipText.implicitWidth + 20
        height: 28
        radius: 14
        z: 50
        color: root.theme.darkMode ? "#EB141C2B" : "#F2FFFFFF"
        border.width: 1
        border.color: root.theme.glassBorder

        Text {
            id: tipText
            anchors.centerIn: parent
            text: parent.label
            font.family: root.theme.fontFamily
            font.pixelSize: 11
            font.weight: Font.Medium
            color: root.theme.textPrimary
        }
    }

    GlassPanel {
        id: dockPanel
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 2
        theme: root.theme
        blurSource: root.blurSource
        cornerRadius: root.theme.radiusDock
        height: 64
        implicitWidth: dockRow.implicitWidth + 24

        RowLayout {
            id: dockRow
            anchors.centerIn: parent
            spacing: 6

            // Qwarks / Deepin-style Launcher Orb
            Item {
                Layout.preferredWidth: 46
                Layout.preferredHeight: 48

                Rectangle {
                    id: launcherBtn
                    anchors.centerIn: parent
                    width: 44
                    height: 44
                    radius: 14
                    color: root.launcherOpen
                        ? root.theme.accent
                        : (launcherMa.containsMouse ? root.theme.glassHover : root.theme.accentSoft)
                    scale: launcherMa.pressed ? 0.92 : (launcherMa.containsMouse ? 1.08 : 1.0)

                    Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }
                    Behavior on color { ColorAnimation { duration: 140 } }

                    Grid {
                        anchors.centerIn: parent
                        columns: 2
                        spacing: 4

                        Repeater {
                            model: 4
                            Rectangle {
                                width: 7
                                height: 7
                                radius: 2.5
                                color: root.launcherOpen ? "#FFFFFF" : root.theme.accent
                            }
                        }
                    }
                }

                DockTooltip {
                    label: "Applications"
                    shown: launcherMa.containsMouse
                }

                MouseArea {
                    id: launcherMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.toggleLauncher()
                }
            }

            // Soft glass divider
            Rectangle {
                Layout.preferredWidth: 1
                Layout.preferredHeight: 28
                color: root.theme.glassDivider
            }

            // Pinned + Live Running Applications
            Repeater {
                model: AppModel.dockApps

                delegate: RowLayout {
                    id: appSlot
                    required property var modelData
                    spacing: 6

                    // Subtle divider before the first unpinned running app
                    Rectangle {
                        visible: appSlot.modelData.isFirstUnpinned === true
                        Layout.preferredWidth: 1
                        Layout.preferredHeight: 26
                        color: root.theme.glassDivider
                    }

                    Item {
                        id: appTile
                        Layout.preferredWidth: 48
                        Layout.preferredHeight: 50

                        readonly property bool isRunning: appSlot.modelData.running === true
                        readonly property bool isActive: appSlot.modelData.active === true
                        readonly property bool isMinimized: appSlot.modelData.minimized === true

                        Rectangle {
                            anchors.fill: parent
                            anchors.topMargin: 1
                            anchors.bottomMargin: 3
                            radius: 14
                            color: appTile.isActive
                                ? root.theme.accentSoft
                                : (appMa.containsMouse ? root.theme.glassHover : "transparent")
                            border.width: appTile.isActive ? 1 : 0
                            border.color: root.theme.accent
                            Behavior on color { ColorAnimation { duration: 120 } }
                        }

                        Image {
                            id: appIcon
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: appMa.containsMouse ? 2 : 5
                            width: 36
                            height: 36
                            source: "image://theme/" + appSlot.modelData.iconName
                            sourceSize: Qt.size(72, 72)
                            smooth: true
                            opacity: appTile.isMinimized ? 0.72 : 1.0
                            scale: appMa.pressed ? 0.90 : (appMa.containsMouse ? 1.14 : 1.0)

                            Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutBack } }
                            Behavior on y { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                        }

                        // Running / Active / Minimized indicator bar beneath icon
                        Rectangle {
                            visible: appTile.isRunning
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 1
                            width: appTile.isActive ? 16 : 6
                            height: 4
                            radius: 2
                            color: appTile.isActive
                                ? root.theme.accent
                                : (appTile.isMinimized ? root.theme.textSecondary : Qt.lighter(root.theme.accent, 1.25))
                            opacity: appTile.isMinimized ? 0.6 : 1.0

                            Behavior on width { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                        }

                        DockTooltip {
                            label: {
                                var base = appSlot.modelData.name || appSlot.modelData.appId || "App"
                                if (appTile.isMinimized) return base + " (Minimized)"
                                return base
                            }
                            shown: appMa.containsMouse
                        }

                        MouseArea {
                            id: appMa
                            anchors.fill: parent
                            hoverEnabled: true
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            cursorShape: Qt.PointingHandCursor
                            onClicked: function(mouse) {
                                if (mouse.button === Qt.RightButton) {
                                    var pt = appTile.mapToItem(root, appTile.width / 2, 0)
                                    root.contextMenuRequested(appSlot.modelData, pt.x)
                                } else {
                                    AppModel.activateDockItem(
                                        appSlot.modelData.appId || "",
                                        appSlot.modelData.execCmd || "",
                                        appSlot.modelData.windowId || 0
                                    )
                                }
                            }
                        }
                    }
                }
            }

            // Soft glass divider
            Rectangle {
                Layout.preferredWidth: 1
                Layout.preferredHeight: 28
                color: root.theme.glassDivider
            }

            // Status tray + Clock + Control Center pill
            Item {
                Layout.preferredHeight: 48
                Layout.preferredWidth: statusRow.implicitWidth + 20

                Rectangle {
                    id: statusPill
                    anchors.centerIn: parent
                    width: parent.width
                    height: 44
                    radius: 15
                    color: root.controlCenterOpen
                        ? root.theme.accentSoft
                        : (statusMa.containsMouse ? root.theme.glassHover : "transparent")
                    border.width: root.controlCenterOpen ? 1 : 0
                    border.color: root.theme.accent

                    Behavior on color { ColorAnimation { duration: 140 } }

                    RowLayout {
                        id: statusRow
                        anchors.centerIn: parent
                        spacing: 10

                        Text {
                            text: SystemBackend.wifiEnabled ? "◉" : "○"
                            font.pixelSize: 13
                            color: SystemBackend.wifiEnabled ? root.theme.accent : root.theme.textSecondary
                        }

                        Text {
                            text: SystemBackend.muted ? "🔇" : (SystemBackend.volume > 50 ? "🔊" : "🔉")
                            font.pixelSize: 13
                            color: root.theme.textPrimary

                            WheelHandler {
                                onWheel: function(event) {
                                    if (event.angleDelta.y > 0) {
                                        OsdManager.VolumeUp(5)
                                    } else if (event.angleDelta.y < 0) {
                                        OsdManager.VolumeDown(5)
                                    }
                                }
                            }
                        }

                        Text {
                            visible: SystemBackend.hasBattery
                            text: (SystemBackend.batteryCharging ? "⚡" : "🔋") + SystemBackend.batteryPercent + "%"
                            font.family: root.theme.fontFamily
                            font.pixelSize: 11
                            font.weight: Font.Medium
                            color: root.theme.textPrimary
                        }

                        ColumnLayout {
                            spacing: 0

                            Text {
                                text: SystemBackend.timeString
                                font.family: root.theme.fontFamily
                                font.pixelSize: 13
                                font.weight: Font.DemiBold
                                color: root.theme.textPrimary
                                Layout.alignment: Qt.AlignRight
                            }

                            Text {
                                text: SystemBackend.dateString
                                font.family: root.theme.fontFamily
                                font.pixelSize: 10
                                color: root.theme.textSecondary
                                Layout.alignment: Qt.AlignRight
                            }
                        }

                        // Control Center drawer chevron badge + notification dot
                        Rectangle {
                            Layout.preferredWidth: 26
                            Layout.preferredHeight: 26
                            radius: 8
                            color: root.controlCenterOpen ? root.theme.accent : root.theme.glassCard

                            Text {
                                anchors.centerIn: parent
                                text: "☰"
                                font.pixelSize: 12
                                color: root.controlCenterOpen ? "#FFFFFF" : root.theme.textPrimary
                            }

                            Rectangle {
                                visible: root.unreadNotifications > 0 && !root.controlCenterOpen
                                width: 8
                                height: 8
                                radius: 4
                                color: root.theme.accent
                                border.width: 1
                                border.color: "#FFFFFF"
                                anchors.top: parent.top
                                anchors.right: parent.right
                                anchors.topMargin: -2
                                anchors.rightMargin: -2
                            }
                        }
                    }
                }

                DockTooltip {
                    label: "Control Center"
                    shown: statusMa.containsMouse
                }

                MouseArea {
                    id: statusMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.toggleControlCenter()
                }
            }
        }
    }
}
