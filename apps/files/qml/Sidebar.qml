import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Rectangle {
    id: root

    required property var theme
    color: root.theme.sidebarBg

    // Subtle right hairline divider
    Rectangle {
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.right: parent.right
        width: 1
        color: root.theme.divider
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 12

        // App Header Identity
        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: 6
            Layout.rightMargin: 4
            Layout.topMargin: 2
            spacing: 10

            Rectangle {
                Layout.preferredWidth: 30
                Layout.preferredHeight: 30
                radius: 9
                gradient: Gradient {
                    GradientStop { position: 0.0; color: "#38ACFF" }
                    GradientStop { position: 1.0; color: "#0073F0" }
                }

                Text {
                    anchors.centerIn: parent
                    text: "Q"
                    font.family: root.theme.fontFamily
                    font.pixelSize: 15
                    font.weight: Font.Bold
                    color: "#FFFFFF"
                }
            }

            ColumnLayout {
                spacing: 0
                Text {
                    text: "Qwarks Files"
                    font.family: root.theme.fontFamily
                    font.pixelSize: 14
                    font.weight: Font.DemiBold
                    color: root.theme.textPrimary
                }
                Text {
                    text: "File Explorer"
                    font.family: root.theme.fontFamily
                    font.pixelSize: 10
                    color: root.theme.textSecondary
                }
            }

            Item { Layout.fillWidth: true }
        }

        // Scrollable Places + Devices
        Flickable {
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentHeight: sidebarCol.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            ColumnLayout {
                id: sidebarCol
                width: parent.width
                spacing: 14

                // Places section
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 3

                    Text {
                        Layout.leftMargin: 10
                        Layout.bottomMargin: 4
                        text: "PLACES"
                        font.family: root.theme.fontFamily
                        font.pixelSize: 10
                        font.weight: Font.DemiBold
                        font.letterSpacing: 0.8
                        color: root.theme.textSecondary
                    }

                    Repeater {
                        model: FileModel.places

                        delegate: Rectangle {
                            required property var modelData
                            readonly property bool active: FileModel.currentPath === modelData.path

                            Layout.fillWidth: true
                            Layout.preferredHeight: 34
                            radius: 10
                            color: active
                                ? root.theme.accentSoft
                                : (placeMa.containsMouse ? root.theme.hoverBg : "transparent")

                            Behavior on color { ColorAnimation { duration: 110 } }

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                spacing: 10

                                Image {
                                    Layout.preferredWidth: 18
                                    Layout.preferredHeight: 18
                                    source: "image://fileicon/" + modelData.icon
                                    sourceSize: Qt.size(36, 36)
                                    smooth: true
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: modelData.name
                                    font.family: root.theme.fontFamily
                                    font.pixelSize: 13
                                    font.weight: active ? Font.DemiBold : Font.Normal
                                    color: active ? root.theme.accent : root.theme.textPrimary
                                    elide: Text.ElideRight
                                }
                            }

                            MouseArea {
                                id: placeMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: FileModel.navigateTo(modelData.path)
                            }
                        }
                    }
                }

                // Devices & Storage section
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4

                    Text {
                        Layout.leftMargin: 10
                        Layout.bottomMargin: 4
                        text: "DEVICES"
                        font.family: root.theme.fontFamily
                        font.pixelSize: 10
                        font.weight: Font.DemiBold
                        font.letterSpacing: 0.8
                        color: root.theme.textSecondary
                    }

                    Repeater {
                        model: FileModel.devices

                        delegate: Rectangle {
                            required property var modelData
                            readonly property bool active: FileModel.currentPath === modelData.path

                            Layout.fillWidth: true
                            Layout.preferredHeight: 54
                            radius: 11
                            color: active
                                ? root.theme.accentSoft
                                : (devMa.containsMouse ? root.theme.hoverBg : "transparent")

                            Behavior on color { ColorAnimation { duration: 110 } }

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                anchors.topMargin: 7
                                anchors.bottomMargin: 7
                                spacing: 4

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 8

                                    Image {
                                        Layout.preferredWidth: 18
                                        Layout.preferredHeight: 18
                                        source: "image://fileicon/" + modelData.icon
                                        sourceSize: Qt.size(36, 36)
                                        smooth: true
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: modelData.name
                                        font.family: root.theme.fontFamily
                                        font.pixelSize: 12
                                        font.weight: active ? Font.DemiBold : Font.Medium
                                        color: active ? root.theme.accent : root.theme.textPrimary
                                        elide: Text.ElideRight
                                    }
                                }

                                // Storage usage progress bar
                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 4
                                    radius: 2
                                    color: root.theme.divider

                                    Rectangle {
                                        width: parent.width * Math.max(0.04, Math.min(1.0, modelData.usedRatio))
                                        height: parent.height
                                        radius: 2
                                        color: modelData.usedRatio > 0.88 ? root.theme.danger : root.theme.accent
                                    }
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: modelData.freeText
                                    font.family: root.theme.fontFamily
                                    font.pixelSize: 10
                                    color: root.theme.textSecondary
                                    elide: Text.ElideRight
                                }
                            }

                            MouseArea {
                                id: devMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: FileModel.navigateTo(modelData.path)
                            }
                        }
                    }
                }
            }
        }

        // Bottom sidebar toggles (Hidden files & Light/Dark theme)
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            color: root.theme.divider
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 32
                radius: 9
                color: FileModel.showHidden
                    ? root.theme.accentSoft
                    : (hidMa.containsMouse ? root.theme.hoverBg : "transparent")

                Text {
                    anchors.centerIn: parent
                    text: FileModel.showHidden ? "Hidden: On" : "Hidden: Off"
                    font.family: root.theme.fontFamily
                    font.pixelSize: 11
                    font.weight: FileModel.showHidden ? Font.DemiBold : Font.Medium
                    color: FileModel.showHidden ? root.theme.accent : root.theme.textSecondary
                }

                MouseArea {
                    id: hidMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: FileModel.showHidden = !FileModel.showHidden
                }
            }

            Rectangle {
                Layout.preferredWidth: 34
                Layout.preferredHeight: 32
                radius: 9
                color: darkMa.containsMouse ? root.theme.hoverBg : root.theme.surfaceCard
                border.width: 1
                border.color: root.theme.border

                Text {
                    anchors.centerIn: parent
                    text: root.theme.darkMode ? "☀" : "☾"
                    font.pixelSize: 13
                    color: root.theme.textPrimary
                }

                MouseArea {
                    id: darkMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.theme.darkMode = !root.theme.darkMode
                }
            }
        }
    }
}
