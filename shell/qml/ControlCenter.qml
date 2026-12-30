import QtQuick
import QtQuick.Layouts
import "components"

GlassPanel {
    id: root

    property bool powerMenuExpanded: false

    signal closeRequested()

    implicitWidth: 348
    cornerRadius: root.theme.radiusPanel

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 20
        spacing: 16

        // Header: User Identity & Power toggle
        RowLayout {
            Layout.fillWidth: true
            spacing: 12

            Rectangle {
                Layout.preferredWidth: 42
                Layout.preferredHeight: 42
                radius: 21
                color: root.theme.accent

                Text {
                    anchors.centerIn: parent
                    text: SystemBackend.username.slice(0, 1).toUpperCase()
                    font.family: root.theme.fontFamily
                    font.pixelSize: 18
                    font.weight: Font.Bold
                    color: "#FFFFFF"
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                Text {
                    text: SystemBackend.username
                    font.family: root.theme.fontFamily
                    font.pixelSize: 15
                    font.weight: Font.DemiBold
                    color: root.theme.textPrimary
                }

                Text {
                    text: SystemBackend.hostname + " · " + SystemBackend.fullDateString
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                    font.family: root.theme.fontFamily
                    font.pixelSize: 11
                    color: root.theme.textSecondary
                }
            }

            Rectangle {
                Layout.preferredWidth: 34
                Layout.preferredHeight: 34
                radius: 17
                color: root.powerMenuExpanded
                    ? root.theme.danger
                    : (pwrMa.containsMouse ? root.theme.glassHover : root.theme.glassCard)

                Text {
                    anchors.centerIn: parent
                    text: "⏻"
                    font.pixelSize: 15
                    color: root.powerMenuExpanded ? "#FFFFFF" : root.theme.textPrimary
                }

                MouseArea {
                    id: pwrMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.powerMenuExpanded = !root.powerMenuExpanded
                }
            }
        }

        // Expandable Power Action Row
        Rectangle {
            visible: root.powerMenuExpanded
            Layout.fillWidth: true
            Layout.preferredHeight: 54
            radius: root.theme.radiusCard
            color: root.theme.glassCard
            border.width: 1
            border.color: root.theme.glassBorder

            RowLayout {
                anchors.fill: parent
                anchors.margins: 6
                spacing: 6

                Repeater {
                    model: [
                        { label: "Lock", icon: "🔒", action: "lock" },
                        { label: "Sleep", icon: "🌙", action: "suspend" },
                        { label: "Restart", icon: "↻", action: "reboot" },
                        { label: "Power", icon: "⏻", action: "poweroff" }
                    ]

                    delegate: Rectangle {
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: 10
                        color: actMa.containsMouse ? root.theme.glassHover : "transparent"

                        ColumnLayout {
                            anchors.centerIn: parent
                            spacing: 2
                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: modelData.icon
                                font.pixelSize: 13
                                color: modelData.action === "poweroff" ? root.theme.danger : root.theme.textPrimary
                            }
                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: modelData.label
                                font.family: root.theme.fontFamily
                                font.pixelSize: 10
                                color: root.theme.textSecondary
                            }
                        }

                        MouseArea {
                            id: actMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: SystemBackend.powerAction(modelData.action)
                        }
                    }
                }
            }
        }

        // 2x2 Deepin-style Quick Setting Tiles
        GridLayout {
            Layout.fillWidth: true
            columns: 2
            rowSpacing: 10
            columnSpacing: 10

            QuickToggleTile {
                Layout.fillWidth: true
                theme: root.theme
                title: "Wi-Fi"
                subtitle: SystemBackend.wifiSsid
                iconText: "◉"
                active: SystemBackend.wifiEnabled
                onClicked: SystemBackend.toggleWifi()
            }

            QuickToggleTile {
                Layout.fillWidth: true
                theme: root.theme
                title: "Bluetooth"
                subtitle: SystemBackend.bluetoothEnabled ? "On" : "Off"
                iconText: "ᛒ"
                active: SystemBackend.bluetoothEnabled
                onClicked: SystemBackend.toggleBluetooth()
            }

            QuickToggleTile {
                Layout.fillWidth: true
                theme: root.theme
                title: "Appearance"
                subtitle: root.theme.darkMode ? "Dark Glass" : "Light Glass"
                iconText: root.theme.darkMode ? "☾" : "☀"
                active: root.theme.darkMode
                onClicked: root.theme.darkMode = !root.theme.darkMode
            }

            QuickToggleTile {
                Layout.fillWidth: true
                theme: root.theme
                title: "Focus"
                subtitle: SystemBackend.doNotDisturb ? "Do Not Disturb" : "Notifications On"
                iconText: "🔕"
                active: SystemBackend.doNotDisturb
                onClicked: SystemBackend.doNotDisturb = !SystemBackend.doNotDisturb
            }
        }

        // Brightness & Audio Sliders Card
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: slidersCol.implicitHeight + 28
            radius: root.theme.radiusCard
            color: root.theme.glassCard
            border.width: 1
            border.color: root.theme.glassBorder

            ColumnLayout {
                id: slidersCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.margins: 14
                spacing: 14

                GlassSlider {
                    Layout.fillWidth: true
                    theme: root.theme
                    label: "Display Brightness"
                    iconText: "☀"
                    minValue: 5
                    maxValue: 100
                    value: SystemBackend.brightness
                    onValueMoved: function(v) { SystemBackend.setBrightness(v) }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 1
                    color: root.theme.glassDivider
                }

                GlassSlider {
                    Layout.fillWidth: true
                    theme: root.theme
                    label: "Audio Volume"
                    iconText: SystemBackend.muted ? "🔇" : "🔊"
                    minValue: 0
                    maxValue: 100
                    value: SystemBackend.volume
                    muted: SystemBackend.muted
                    onValueMoved: function(v) { SystemBackend.setVolume(v) }
                    onIconClicked: SystemBackend.toggleMute()
                }
            }
        }

        // Notifications Center section
        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 8

            RowLayout {
                Layout.fillWidth: true

                Text {
                    text: "Notifications" + (NotificationManager.historyCount > 0 ? " (" + NotificationManager.historyCount + ")" : "")
                    font.family: root.theme.fontFamily
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                    color: root.theme.textSecondary
                }

                Item { Layout.fillWidth: true }

                Text {
                    visible: NotificationManager.historyCount > 0
                    text: "Clear All"
                    font.family: root.theme.fontFamily
                    font.pixelSize: 11
                    font.weight: Font.Medium
                    color: root.theme.accent

                    MouseArea {
                        anchors.fill: parent
                        anchors.margins: -4
                        cursorShape: Qt.PointingHandCursor
                        onClicked: NotificationManager.clearHistory()
                    }
                }
            }

            ListView {
                id: notifList
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 8
                model: NotificationManager.history

                delegate: Rectangle {
                    id: histCard
                    required property var modelData
                    width: notifList.width
                    height: histRow.implicitHeight + 18
                    radius: root.theme.radiusCard
                    color: root.theme.glassCard
                    border.width: 1
                    border.color: root.theme.glassBorder

                    RowLayout {
                        id: histRow
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.margins: 10
                        spacing: 10

                        Image {
                            Layout.preferredWidth: 26
                            Layout.preferredHeight: 26
                            Layout.alignment: Qt.AlignTop
                            source: "image://theme/" + histCard.modelData.iconName
                            sourceSize: Qt.size(52, 52)
                            smooth: true
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2

                            RowLayout {
                                Layout.fillWidth: true
                                Text {
                                    text: histCard.modelData.summary
                                    font.family: root.theme.fontFamily
                                    font.pixelSize: 12
                                    font.weight: Font.DemiBold
                                    color: root.theme.textPrimary
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                                Text {
                                    text: histCard.modelData.time
                                    font.family: root.theme.fontFamily
                                    font.pixelSize: 10
                                    color: root.theme.textSecondary
                                }
                                Text {
                                    text: "✕"
                                    font.pixelSize: 10
                                    color: root.theme.textSecondary
                                    MouseArea {
                                        anchors.fill: parent
                                        anchors.margins: -4
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: NotificationManager.removeFromHistory(histCard.modelData.id)
                                    }
                                }
                            }

                            Text {
                                visible: histCard.modelData.body.length > 0
                                Layout.fillWidth: true
                                text: histCard.modelData.body
                                font.family: root.theme.fontFamily
                                font.pixelSize: 11
                                color: root.theme.textSecondary
                                wrapMode: Text.Wrap
                                maximumLineCount: 2
                                elide: Text.ElideRight
                            }
                        }
                    }
                }

                Text {
                    visible: notifList.count === 0
                    anchors.centerIn: parent
                    text: "No notifications"
                    font.family: root.theme.fontFamily
                    font.pixelSize: 12
                    color: root.theme.textSecondary
                }
            }
        }

        // Clean footer showing system identity
        RowLayout {
            Layout.fillWidth: true

            Text {
                text: "Qwarks Desktop · Debian Testing"
                font.family: root.theme.fontFamily
                font.pixelSize: 11
                color: root.theme.textSecondary
            }

            Item { Layout.fillWidth: true }

            Text {
                text: "Close"
                font.family: root.theme.fontFamily
                font.pixelSize: 11
                font.weight: Font.Medium
                color: root.theme.accent

                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -6
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.closeRequested()
                }
            }
        }
    }
}
