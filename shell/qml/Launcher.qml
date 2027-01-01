import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "components"

Item {
    id: root

    required property var theme
    property Item blurSource: null
    property bool open: false

    signal closeRequested()
    signal appLaunched(string execCmd)

    opacity: open ? 1.0 : 0.0
    visible: opacity > 0.01 || open
    enabled: open

    Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

    onOpenChanged: {
        if (open) {
            AppModel.reload()
            searchField.forceActiveFocus()
        } else {
            AppModel.searchQuery = ""
            AppModel.selectedCategory = "All"
        }
    }

    // Subtle frosted backdrop click-to-dismiss
    Rectangle {
        anchors.fill: parent
        color: root.theme.darkMode ? "#66090D16" : "#440B162C"

        MouseArea {
            anchors.fill: parent
            enabled: root.open
            onClicked: root.closeRequested()
        }
    }

    GlassPanel {
        id: modal
        theme: root.theme
        blurSource: root.blurSource
        cornerRadius: 26
        width: Math.min(parent.width - 80, 760)
        height: Math.min(parent.height - 140, 520)
        anchors.centerIn: parent
        anchors.verticalCenterOffset: root.open ? -20 : 12
        scale: root.open ? 1.0 : 0.96

        Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
        Behavior on anchors.verticalCenterOffset { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

        // Prevent clicks inside card from dismissing launcher
        MouseArea {
            anchors.fill: parent
            enabled: root.open
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 24
            spacing: 16

            // Search bar
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 44
                radius: 22
                color: root.theme.glassCard
                border.width: 1
                border.color: searchField.activeFocus ? root.theme.accent : root.theme.glassBorder

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 16
                    anchors.rightMargin: 14
                    spacing: 10

                    Text {
                        text: "⌕"
                        font.pixelSize: 18
                        color: root.theme.textSecondary
                    }

                    TextField {
                        id: searchField
                        Layout.fillWidth: true
                        placeholderText: "Search applications..."
                        placeholderTextColor: root.theme.textSecondary
                        color: root.theme.textPrimary
                        font.family: root.theme.fontFamily
                        font.pixelSize: 14
                        text: AppModel.searchQuery
                        background: Item {}
                        onTextChanged: AppModel.searchQuery = text
                        Keys.onEscapePressed: root.closeRequested()
                    }

                    Text {
                        visible: searchField.text.length > 0
                        text: "✕"
                        font.pixelSize: 13
                        color: root.theme.textSecondary

                        MouseArea {
                            anchors.fill: parent
                            anchors.margins: -6
                            cursorShape: Qt.PointingHandCursor
                            onClicked: searchField.text = ""
                        }
                    }
                }
            }

            // Category filter pills
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Repeater {
                    model: AppModel.categories

                    delegate: Rectangle {
                        required property string modelData
                        readonly property bool selected: AppModel.selectedCategory === modelData

                        Layout.preferredHeight: 30
                        Layout.preferredWidth: catLabel.implicitWidth + 24
                        radius: 15
                        color: selected ? root.theme.accent : (catMa.containsMouse ? root.theme.glassHover : root.theme.glassCard)

                        Behavior on color { ColorAnimation { duration: 140 } }

                        Text {
                            id: catLabel
                            anchors.centerIn: parent
                            text: modelData
                            font.family: root.theme.fontFamily
                            font.pixelSize: 12
                            font.weight: selected ? Font.DemiBold : Font.Normal
                            color: selected ? "#FFFFFF" : root.theme.textPrimary
                        }

                        MouseArea {
                            id: catMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: AppModel.selectedCategory = modelData
                        }
                    }
                }

                Item { Layout.fillWidth: true }
            }

            // Application Grid
            GridView {
                id: appGrid
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                cellWidth: Math.floor(width / 5)
                cellHeight: 108
                model: AppModel

                delegate: Item {
                    id: gridItem
                    required property string name
                    required property string iconName
                    required property string execCmd

                    width: appGrid.cellWidth
                    height: appGrid.cellHeight

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 6
                        radius: 16
                        color: itemMa.containsMouse ? root.theme.glassHover : "transparent"

                        Behavior on color { ColorAnimation { duration: 120 } }

                        ColumnLayout {
                            anchors.centerIn: parent
                            width: parent.width - 12
                            spacing: 8

                            Image {
                                Layout.alignment: Qt.AlignHCenter
                                Layout.preferredWidth: 46
                                Layout.preferredHeight: 46
                                source: "image://theme/" + gridItem.iconName
                                sourceSize: Qt.size(92, 92)
                                smooth: true
                                scale: itemMa.containsMouse ? 1.08 : 1.0
                                Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }
                            }

                            Text {
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignHCenter
                                text: gridItem.name
                                elide: Text.ElideRight
                                maximumLineCount: 1
                                font.family: root.theme.fontFamily
                                font.pixelSize: 12
                                color: root.theme.textPrimary
                            }
                        }

                        MouseArea {
                            id: itemMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.appLaunched(gridItem.execCmd)
                                root.closeRequested()
                            }
                        }
                    }
                }

                Text {
                    visible: appGrid.count === 0
                    anchors.centerIn: parent
                    text: "No matching applications"
                    font.family: root.theme.fontFamily
                    font.pixelSize: 14
                    color: root.theme.textSecondary
                }
            }
        }
    }
}
