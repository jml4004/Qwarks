import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "components"

Item {
    id: root

    required property var theme
    property Item blurSource: null
    property bool open: false

    property bool contextOpen: false
    property string ctxAppId: ""
    property string ctxAppName: ""
    property string ctxExecCmd: ""
    property real ctxX: 0
    property real ctxY: 0

    signal closeRequested()
    signal appLaunched(string execCmd)

    opacity: open ? 1.0 : 0.0
    visible: opacity > 0.01 || open
    enabled: open

    Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

    onOpenChanged: {
        contextOpen = false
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
            onClicked: {
                if (root.contextOpen) {
                    root.contextOpen = false
                } else {
                    root.closeRequested()
                }
            }
        }
    }

    GlassPanel {
        id: modal
        theme: root.theme
        blurSource: root.blurSource
        cornerRadius: 26
        width: Math.min(parent.width - 80, 780)
        height: Math.min(parent.height - 140, 540)
        anchors.centerIn: parent
        anchors.verticalCenterOffset: root.open ? -20 : 12
        scale: root.open ? 1.0 : 0.96

        Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
        Behavior on anchors.verticalCenterOffset { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

        // Prevent clicks inside card from dismissing launcher (but dismiss context menu)
        MouseArea {
            anchors.fill: parent
            enabled: root.open
            onClicked: root.contextOpen = false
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
                border.width: searchField.activeFocus ? 1.5 : 1
                border.color: searchField.activeFocus ? root.theme.accent : root.theme.glassBorder

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 16
                    anchors.rightMargin: 16
                    spacing: 10

                    Text {
                        text: "⌕"
                        font.pixelSize: 18
                        color: root.theme.textSecondary
                    }

                    TextInput {
                        id: searchField
                        Layout.fillWidth: true
                        font.family: root.theme.fontFamily
                        font.pixelSize: 14
                        color: root.theme.textPrimary
                        selectByMouse: true
                        clip: true
                        text: AppModel.searchQuery
                        onTextChanged: AppModel.searchQuery = text
                        Keys.onEscapePressed: {
                            if (root.contextOpen) root.contextOpen = false
                            else root.closeRequested()
                        }

                        Text {
                            visible: searchField.text.length === 0
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Search Qwarks apps... (Right-click an app to Pin to Dock)"
                            font.family: root.theme.fontFamily
                            font.pixelSize: 13
                            color: root.theme.textSecondary
                            opacity: 0.78
                        }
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
                        color: selected
                            ? root.theme.accent
                            : (catMa.containsMouse ? root.theme.glassHover : root.theme.glassCard)
                        border.width: selected ? 0 : 1
                        border.color: root.theme.glassBorder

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
                    required property string appId
                    required property string name
                    required property string iconName
                    required property string execCmd

                    readonly property string resolvedIcon: {
                        var idL = appId.toLowerCase()
                        if (idL.indexOf("qwarks-") === 0 || idL.indexOf("horizon") >= 0 || idL === "install-qwarks") {
                            return appId
                        }
                        return iconName
                    }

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
                                source: "image://theme/" + gridItem.resolvedIcon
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
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            cursorShape: Qt.PointingHandCursor
                            onClicked: function(mouse) {
                                if (mouse.button === Qt.RightButton) {
                                    var p = gridItem.mapToItem(modal, mouse.x, mouse.y)
                                    root.ctxAppId = gridItem.appId
                                    root.ctxAppName = gridItem.name
                                    root.ctxExecCmd = gridItem.execCmd
                                    root.ctxX = Math.max(12, Math.min(p.x, modal.width - 208))
                                    root.ctxY = Math.max(12, Math.min(p.y, modal.height - 150))
                                    root.contextOpen = true
                                } else {
                                    root.contextOpen = false
                                    AppModel.launchOrFocus(gridItem.appId, gridItem.execCmd)
                                    root.closeRequested()
                                }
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

        // Right-click Context Menu inside Launcher
        Rectangle {
            visible: root.contextOpen
            x: root.ctxX
            y: root.ctxY
            width: 196
            height: ctxCol.implicitHeight + 16
            radius: 14
            z: 60
            color: root.theme.darkMode ? "#F2151D2C" : "#F8FFFFFF"
            border.width: 1
            border.color: root.theme.glassBorder

            ColumnLayout {
                id: ctxCol
                anchors.fill: parent
                anchors.margins: 8
                spacing: 4

                Text {
                    text: root.ctxAppName
                    font.family: root.theme.fontFamily
                    font.pixelSize: 11
                    font.weight: Font.DemiBold
                    color: root.theme.textSecondary
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                    leftPadding: 8
                    bottomPadding: 2
                }

                Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: root.theme.glassDivider }

                Repeater {
                    model: [
                        { id: "open", label: "Open / Focus" },
                        { id: "new",  label: "New Window" },
                        { id: "pin",  label: AppModel.isPinned(root.ctxAppId) ? "Unpin from Dock" : "Pin to Dock" }
                    ]
                    delegate: Rectangle {
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.preferredHeight: 30
                        radius: 8
                        color: cMa.containsMouse ? root.theme.accentSoft : "transparent"

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            anchors.leftMargin: 10
                            text: modelData.label
                            font.family: root.theme.fontFamily
                            font.pixelSize: 12
                            color: cMa.containsMouse ? root.theme.accent : root.theme.textPrimary
                        }

                        MouseArea {
                            id: cMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (modelData.id === "open") {
                                    AppModel.launchOrFocus(root.ctxAppId, root.ctxExecCmd)
                                    root.closeRequested()
                                } else if (modelData.id === "new") {
                                    AppModel.launch(root.ctxExecCmd)
                                    root.closeRequested()
                                } else if (modelData.id === "pin") {
                                    AppModel.togglePin(root.ctxAppId)
                                }
                                root.contextOpen = false
                            }
                        }
                    }
                }
            }
        }
    }
}
