import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Item {
    id: root

    property string currentDir: VideoBackend.videosDir()
    property string selectedPath: ""
    property var entries: []

    signal fileChosen(string filePath)
    signal cancelled()

    readonly property color accent: "#2697FF"
    readonly property color accentSoft: "#362697FF"
    readonly property color panelBg: "#121A2C"
    readonly property color sidebarBg: "#0E1525"
    readonly property color inputBg: "#090E1A"
    readonly property color hoverBg: "#22FFFFFF"
    readonly property color borderCol: "#28FFFFFF"
    readonly property color textPrimary: "#F2F6FC"
    readonly property color textSecondary: "#92A3BE"
    readonly property string uiFont: "Inter"

    anchors.fill: parent
    visible: false
    z: 95

    function openPicker(startDir) {
        selectedPath = ""
        navigate(startDir && startDir.length > 0 ? startDir : VideoBackend.videosDir())
        visible = true
    }

    function navigate(dirPath) {
        currentDir = dirPath
        entries = VideoBackend.listDirectory(currentDir, false)
    }

    function confirm() {
        if (selectedPath.length === 0) return
        visible = false
        fileChosen(selectedPath)
    }

    function close() {
        visible = false
        cancelled()
    }

    Rectangle {
        anchors.fill: parent
        color: "#88040812"
        MouseArea { anchors.fill: parent; onClicked: root.close() }
    }

    Rectangle {
        anchors.centerIn: parent
        width: Math.min(parent.width - 64, 680)
        height: Math.min(parent.height - 64, 480)
        radius: 20
        color: root.panelBg
        border.width: 1
        border.color: root.borderCol
        clip: true

        MouseArea { anchors.fill: parent }

        ColumnLayout {
            anchors.fill: parent
            spacing: 0

            // Header
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 48
                color: root.sidebarBg
                Rectangle { anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom; height: 1; color: root.borderCol }

                RowLayout {
                    anchors.fill: parent; anchors.leftMargin: 16; anchors.rightMargin: 14; spacing: 10
                    Text { text: "Open Video"; font.family: root.uiFont; font.pixelSize: 15; font.weight: Font.DemiBold; color: root.textPrimary }

                    Rectangle {
                        Layout.preferredWidth: 28; Layout.preferredHeight: 28; radius: 8
                        color: upMa.containsMouse ? root.hoverBg : root.inputBg
                        border.width: 1; border.color: root.borderCol
                        Text { anchors.centerIn: parent; text: "↑"; font.pixelSize: 13; color: root.textPrimary }
                        MouseArea { id: upMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.navigate(VideoBackend.parentDir(root.currentDir)) }
                    }

                    Text { Layout.fillWidth: true; text: root.currentDir; font.family: root.uiFont; font.pixelSize: 12; color: root.textSecondary; elide: Text.ElideMiddle }

                    Rectangle {
                        Layout.preferredWidth: 26; Layout.preferredHeight: 26; radius: 13
                        color: xMa.containsMouse ? root.hoverBg : "transparent"
                        Text { anchors.centerIn: parent; text: "✕"; font.pixelSize: 11; color: root.textSecondary }
                        MouseArea { id: xMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.close() }
                    }
                }
            }

            // Body
            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 0

                Rectangle {
                    Layout.preferredWidth: 152
                    Layout.fillHeight: true
                    color: root.sidebarBg
                    Rectangle { anchors.top: parent.top; anchors.bottom: parent.bottom; anchors.right: parent.right; width: 1; color: root.borderCol }

                    ColumnLayout {
                        anchors.fill: parent; anchors.margins: 10; spacing: 4
                        Repeater {
                            model: VideoBackend.quickPlaces()
                            delegate: Rectangle {
                                required property var modelData
                                readonly property bool active: root.currentDir === modelData.path
                                Layout.fillWidth: true; Layout.preferredHeight: 32; radius: 9
                                color: active ? root.accentSoft : (plMa.containsMouse ? root.hoverBg : "transparent")
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    anchors.left: parent.left; anchors.right: parent.right
                                    anchors.leftMargin: 10; anchors.rightMargin: 8
                                    text: modelData.name; font.family: root.uiFont; font.pixelSize: 12
                                    font.weight: active ? Font.DemiBold : Font.Normal
                                    color: active ? root.accent : root.textPrimary
                                    elide: Text.ElideRight
                                }
                                MouseArea { id: plMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.navigate(modelData.path) }
                            }
                        }
                        Item { Layout.fillHeight: true }
                    }
                }

                ListView {
                    id: fileList
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    topMargin: 6; bottomMargin: 6
                    spacing: 2
                    model: root.entries
                    ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                    delegate: Rectangle {
                        required property var modelData
                        readonly property bool selected: !modelData.isDir && root.selectedPath === modelData.filePath

                        width: fileList.width - 16
                        x: 8
                        height: 38
                        radius: 8
                        color: selected ? root.accentSoft : (rMa.containsMouse ? root.hoverBg : "transparent")
                        border.width: selected ? 1 : 0; border.color: root.accent

                        RowLayout {
                            anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10; spacing: 10

                            Rectangle {
                                Layout.preferredWidth: 24; Layout.preferredHeight: 24; radius: 6
                                color: modelData.isDir ? root.accentSoft : root.inputBg
                                Text {
                                    anchors.centerIn: parent
                                    text: modelData.isDir ? "▤" : "▶"
                                    font.pixelSize: modelData.isDir ? 12 : 10
                                    color: root.accent
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                text: modelData.name
                                font.family: root.uiFont; font.pixelSize: 12
                                font.weight: (modelData.isDir || selected) ? Font.DemiBold : Font.Normal
                                color: selected ? root.accent : root.textPrimary
                                elide: Text.ElideRight
                            }

                            Rectangle {
                                visible: !modelData.isDir && modelData.format.length > 0
                                Layout.preferredHeight: 18; Layout.preferredWidth: fmtT.implicitWidth + 10; radius: 5
                                color: root.inputBg; border.width: 1; border.color: root.borderCol
                                Text { id: fmtT; anchors.centerIn: parent; text: modelData.format; font.family: root.uiFont; font.pixelSize: 9; font.weight: Font.Bold; color: root.textSecondary }
                            }

                            Text { text: modelData.sizeDisplay; font.family: root.uiFont; font.pixelSize: 11; color: root.textSecondary }
                        }

                        MouseArea {
                            id: rMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (modelData.isDir) root.navigate(modelData.filePath)
                                else root.selectedPath = modelData.filePath
                            }
                            onDoubleClicked: {
                                if (modelData.isDir) root.navigate(modelData.filePath)
                                else { root.selectedPath = modelData.filePath; root.confirm() }
                            }
                        }
                    }

                    Text {
                        visible: fileList.count === 0
                        anchors.centerIn: parent
                        text: "No video files in this folder"
                        font.family: root.uiFont; font.pixelSize: 12; color: root.textSecondary
                    }
                }
            }

            // Footer
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 52
                color: root.sidebarBg
                Rectangle { anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; height: 1; color: root.borderCol }

                RowLayout {
                    anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 14; spacing: 10
                    Text {
                        Layout.fillWidth: true
                        text: root.selectedPath.length > 0 ? root.selectedPath : "Supports MP4, MKV, WebM, MOV, AVI, FLV, OGV, TS"
                        font.family: root.uiFont; font.pixelSize: 11; color: root.textSecondary
                        elide: Text.ElideMiddle
                    }

                    Rectangle {
                        Layout.preferredWidth: 74; Layout.preferredHeight: 32; radius: 9
                        color: cMa.containsMouse ? root.hoverBg : "transparent"
                        border.width: 1; border.color: root.borderCol
                        Text { anchors.centerIn: parent; text: "Cancel"; font.family: root.uiFont; font.pixelSize: 12; color: root.textSecondary }
                        MouseArea { id: cMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.close() }
                    }

                    Rectangle {
                        readonly property bool ready: root.selectedPath.length > 0
                        Layout.preferredWidth: 84; Layout.preferredHeight: 32; radius: 9
                        color: ready ? (okMa.containsMouse ? Qt.lighter(root.accent, 1.08) : root.accent) : root.hoverBg
                        opacity: ready ? 1.0 : 0.5
                        Text { anchors.centerIn: parent; text: "Play"; font.family: root.uiFont; font.pixelSize: 12; font.weight: Font.DemiBold; color: parent.ready ? "#FFFFFF" : root.textSecondary }
                        MouseArea { id: okMa; anchors.fill: parent; enabled: parent.ready; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.confirm() }
                    }
                }
            }
        }
    }
}
