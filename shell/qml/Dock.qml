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

    implicitWidth: dockPanel.implicitWidth
    implicitHeight: 66

    GlassPanel {
        id: dockPanel
        anchors.centerIn: parent
        theme: root.theme
        blurSource: root.blurSource
        cornerRadius: root.theme.radiusDock
        height: 62
        implicitWidth: dockRow.implicitWidth + 24

        RowLayout {
            id: dockRow
            anchors.centerIn: parent
            spacing: 8

            // Qwarks / Deepin-style Launcher Orb
            Rectangle {
                id: launcherBtn
                Layout.preferredWidth: 44
                Layout.preferredHeight: 44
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

            // Pinned dock applications
            Repeater {
                model: AppModel.dockApps

                delegate: Item {
                    id: appTile
                    required property var modelData
                    Layout.preferredWidth: 46
                    Layout.preferredHeight: 46

                    Rectangle {
                        anchors.fill: parent
                        radius: 14
                        color: appMa.containsMouse ? root.theme.glassHover : "transparent"
                        Behavior on color { ColorAnimation { duration: 120 } }
                    }

                    Image {
                        id: appIcon
                        anchors.centerIn: parent
                        width: 34
                        height: 34
                        source: "image://theme/" + appTile.modelData.iconName
                        sourceSize: Qt.size(68, 68)
                        smooth: true
                        scale: appMa.pressed ? 0.90 : (appMa.containsMouse ? 1.16 : 1.0)
                        y: appMa.containsMouse ? 3 : 6

                        Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutBack } }
                        Behavior on y { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                    }

                    // Hover tooltip pill above icon
                    Rectangle {
                        visible: appMa.containsMouse
                        anchors.bottom: parent.top
                        anchors.bottomMargin: 12
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: tipText.implicitWidth + 18
                        height: 26
                        radius: 13
                        color: root.theme.glassSurface
                        border.width: 1
                        border.color: root.theme.glassBorder

                        Text {
                            id: tipText
                            anchors.centerIn: parent
                            text: appTile.modelData.name
                            font.family: root.theme.fontFamily
                            font.pixelSize: 11
                            font.weight: Font.Medium
                            color: root.theme.textPrimary
                        }
                    }

                    MouseArea {
                        id: appMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.launchApp(appTile.modelData.execCmd)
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
            Rectangle {
                id: statusPill
                Layout.preferredHeight: 44
                Layout.preferredWidth: statusRow.implicitWidth + 20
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
