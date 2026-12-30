import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Item {
    id: root

    property bool darkMode: true
    property string currentDir: Music.homeDir()
    property var subdirs: []

    signal folderSelected(string dirPath)
    signal cancelled()

    readonly property color accent: darkMode ? "#2697FF" : "#0081FF"
    readonly property color accentSoft: darkMode ? "#362697FF" : "#220081FF"
    readonly property color panelBg: darkMode ? "#131C30" : "#F8FAFE"
    readonly property color sidebarBg: darkMode ? "#101829" : "#EBF0F8"
    readonly property color hoverBg: darkMode ? "#22FFFFFF" : "#120F172A"
    readonly property color borderCol: darkMode ? "#28FFFFFF" : "#180F172A"
    readonly property color textPrimary: darkMode ? "#F1F5FC" : "#141B29"
    readonly property color textSecondary: darkMode ? "#8E9FB9" : "#56637A"
    readonly property string uiFont: "Inter"

    anchors.fill: parent
    visible: false
    z: 95

    function openPicker() {
        navigate(Music.musicDir())
        visible = true
    }

    function navigate(path) {
        currentDir = path
        subdirs = Music.listSubdirectories(currentDir)
    }

    Rectangle {
        anchors.fill: parent
        color: root.darkMode ? "#78050914" : "#440B162C"
        MouseArea { anchors.fill: parent; onClicked: { root.visible = false; root.cancelled() } }
    }

    Rectangle {
        anchors.centerIn: parent
        width: Math.min(parent.width - 80, 560)
        height: Math.min(parent.height - 80, 440)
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
                    anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 14; spacing: 10

                    Text { text: "Add Music Folder"; font.family: root.uiFont; font.pixelSize: 14; font.weight: Font.DemiBold; color: root.textPrimary }

                    Rectangle {
                        Layout.preferredWidth: 28; Layout.preferredHeight: 28; radius: 8
                        color: upMa.containsMouse ? root.hoverBg : root.panelBg
                        border.width: 1; border.color: root.borderCol
                        Text { anchors.centerIn: parent; text: "↑"; font.pixelSize: 13; color: root.textPrimary }
                        MouseArea { id: upMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.navigate(Music.parentDir(root.currentDir)) }
                    }

                    Text { Layout.fillWidth: true; text: root.currentDir; font.family: root.uiFont; font.pixelSize: 11; color: root.textSecondary; elide: Text.ElideMiddle }
                }
            }

            // Quick Places Row
            RowLayout {
                Layout.fillWidth: true
                Layout.margins: 10
                spacing: 6

                Repeater {
                    model: Music.quickPlaces()
                    delegate: Rectangle {
                        required property var modelData
                        Layout.preferredHeight: 28
                        Layout.preferredWidth: plLbl.implicitWidth + 18
                        radius: 8
                        color: root.currentDir === modelData.path ? root.accentSoft : root.sidebarBg
                        border.width: 1; border.color: root.currentDir === modelData.path ? root.accent : root.borderCol
                        Text { id: plLbl; anchors.centerIn: parent; text: modelData.name; font.family: root.uiFont; font.pixelSize: 11; color: root.currentDir === modelData.path ? root.accent : root.textPrimary }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.navigate(modelData.path) }
                    }
                }
                Item { Layout.fillWidth: true }
            }

            // Subdirectories list
            ListView {
                id: dirList
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 2
                model: root.subdirs
                ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                delegate: Rectangle {
                    required property var modelData
                    width: dirList.width - 16
                    x: 8
                    height: 34
                    radius: 8
                    color: dMa.containsMouse ? root.hoverBg : "transparent"

                    RowLayout {
                        anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10; spacing: 10
                        Rectangle {
                            Layout.preferredWidth: 20; Layout.preferredHeight: 20; radius: 5; color: root.accentSoft
                            Text { anchors.centerIn: parent; text: "▤"; font.pixelSize: 11; color: root.accent }
                        }
                        Text { Layout.fillWidth: true; text: modelData.name; font.family: root.uiFont; font.pixelSize: 12; color: root.textPrimary; elide: Text.ElideRight }
                        Text { text: "›"; font.pixelSize: 15; color: root.textSecondary }
                    }

                    MouseArea {
                        id: dMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: root.navigate(modelData.path)
                    }
                }

                Text {
                    visible: dirList.count === 0
                    anchors.centerIn: parent
                    text: "No subfolders — click 'Add This Folder' below"
                    font.family: root.uiFont; font.pixelSize: 12; color: root.textSecondary
                }
            }

            // Footer
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 52
                color: root.sidebarBg
                Rectangle { anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; height: 1; color: root.borderCol }

                RowLayout {
                    anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 14; spacing: 8
                    Item { Layout.fillWidth: true }

                    Rectangle {
                        Layout.preferredWidth: 74; Layout.preferredHeight: 32; radius: 9
                        color: cMa.containsMouse ? root.hoverBg : "transparent"
                        border.width: 1; border.color: root.borderCol
                        Text { anchors.centerIn: parent; text: "Cancel"; font.family: root.uiFont; font.pixelSize: 12; color: root.textSecondary }
                        MouseArea { id: cMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { root.visible = false; root.cancelled() } }
                    }

                    Rectangle {
                        Layout.preferredWidth: 128; Layout.preferredHeight: 32; radius: 9
                        color: aMa.containsMouse ? Qt.lighter(root.accent, 1.08) : root.accent
                        Text { anchors.centerIn: parent; text: "Add This Folder"; font.family: root.uiFont; font.pixelSize: 12; font.weight: Font.DemiBold; color: "#FFFFFF" }
                        MouseArea {
                            id: aMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: { root.visible = false; root.folderSelected(root.currentDir) }
                        }
                    }
                }
            }
        }
    }
}
