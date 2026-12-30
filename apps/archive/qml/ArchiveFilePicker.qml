import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Rectangle {
    id: picker
    anchors.fill: parent
    visible: open
    enabled: open
    color: "#800F172A"
    z: 80

    property bool open: false
    property string mode: "open" // "open" | "extract" | "add"
    property bool darkMode: false
    signal pathChosen(string chosenPath)

    readonly property color bgPanel: darkMode ? "#1B2029" : "#FFFFFF"
    readonly property color bgCard: darkMode ? "#232936" : "#F6F8FB"
    readonly property color borderCol: darkMode ? "#2C3444" : "#E2E8F0"
    readonly property color textPrimary: darkMode ? "#F1F5F9" : "#0F172A"
    readonly property color textSecondary: darkMode ? "#94A3B8" : "#64748B"
    readonly property color accent: darkMode ? "#2697FF" : "#0081FF"

    MouseArea {
        anchors.fill: parent
        onClicked: picker.open = false
    }

    Rectangle {
        anchors.centerIn: parent
        width: Math.min(parent.width - 80, 620)
        height: Math.min(parent.height - 80, 480)
        radius: 16
        color: picker.bgPanel
        border.color: picker.borderCol
        border.width: 1

        MouseArea { anchors.fill: parent }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 18
            spacing: 12

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Text {
                    text: picker.mode === "open"
                          ? "Open Archive"
                          : (picker.mode === "extract" ? "Choose Destination Folder" : "Add File or Folder to Archive")
                    color: picker.textPrimary
                    font.pixelSize: 16
                    font.weight: Font.DemiBold
                    Layout.fillWidth: true
                }

                Rectangle {
                    width: 28; height: 28; radius: 8; color: picker.bgCard
                    Text { anchors.centerIn: parent; text: "✕"; color: picker.textPrimary }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: picker.open = false }
                }
            }

            // Navigation row
            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Rectangle {
                    height: 30; radius: 8; implicitWidth: 56
                    color: picker.bgCard; border.color: picker.borderCol; border.width: 1
                    Text { anchors.centerIn: parent; text: "↑ Up"; color: picker.textPrimary; font.pixelSize: 11 }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: archiveBackend.browseUp() }
                }

                Rectangle {
                    height: 30; radius: 8; implicitWidth: 64
                    color: picker.bgCard; border.color: picker.borderCol; border.width: 1
                    Text { anchors.centerIn: parent; text: "Home"; color: picker.textPrimary; font.pixelSize: 11 }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: archiveBackend.browseHome() }
                }

                Rectangle {
                    Layout.fillWidth: true
                    height: 30
                    radius: 8
                    color: picker.bgCard
                    border.color: picker.borderCol
                    border.width: 1
                    Text {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        verticalAlignment: Text.AlignVCenter
                        text: archiveBackend.browsePath
                        color: picker.textSecondary
                        font.pixelSize: 11
                        elide: Text.ElideLeft
                    }
                }
            }

            // Entries list
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: 10
                color: picker.bgCard
                border.color: picker.borderCol
                border.width: 1
                clip: true

                ListView {
                    anchors.fill: parent
                    anchors.margins: 6
                    spacing: 2
                    model: archiveBackend.browseEntries

                    delegate: Rectangle {
                        required property var modelData
                        readonly property bool selectable: picker.mode === "open"
                                                           ? (modelData.isDir || modelData.isArchive)
                                                           : (picker.mode === "extract" ? modelData.isDir : true)
                        width: ListView.view.width
                        height: 36
                        radius: 8
                        opacity: selectable ? 1.0 : 0.45
                        color: rowMa.containsMouse && selectable ? picker.bgPanel : "transparent"

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            spacing: 10

                            Text {
                                text: modelData.isDir ? "▸" : (modelData.isArchive ? "▤" : "·")
                                color: modelData.isDir ? picker.accent : (modelData.isArchive ? "#10B981" : picker.textSecondary)
                                font.pixelSize: 13
                                font.bold: true
                            }
                            Text {
                                text: modelData.name
                                color: picker.textPrimary
                                font.pixelSize: 13
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                            Text {
                                text: modelData.sizeText
                                color: picker.textSecondary
                                font.pixelSize: 11
                            }

                            Rectangle {
                                visible: picker.mode === "add"
                                height: 24
                                radius: 6
                                implicitWidth: 50
                                color: picker.accent
                                Text { anchors.centerIn: parent; text: "+ Add"; color: "#FFFFFF"; font.pixelSize: 10; font.weight: Font.Medium }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        picker.pathChosen(modelData.path)
                                        picker.open = false
                                    }
                                }
                            }
                        }

                        MouseArea {
                            id: rowMa
                            anchors.fill: parent
                            hoverEnabled: true
                            enabled: selectable
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (modelData.isDir) {
                                    archiveBackend.browseTo(modelData.path)
                                } else if (picker.mode === "open" && modelData.isArchive) {
                                    picker.pathChosen(modelData.path)
                                    picker.open = false
                                } else if (picker.mode === "add") {
                                    picker.pathChosen(modelData.path)
                                    picker.open = false
                                }
                            }
                        }
                    }
                }
            }

            // Footer action
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Text {
                    text: picker.mode === "open"
                          ? "Click a .zip, .tar.gz, .tar.xz, .tar.bz2, or .7z archive to open"
                          : (picker.mode === "extract" ? "Navigate to a folder and click Extract Here" : "Click a folder to open it, or '+ Add' to stage it")
                    color: picker.textSecondary
                    font.pixelSize: 11
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                }

                Rectangle {
                    visible: picker.mode === "extract"
                    height: 34
                    radius: 9
                    implicitWidth: 120
                    color: picker.accent
                    Text {
                        anchors.centerIn: parent
                        text: "Extract Here"
                        color: "#FFFFFF"
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            picker.pathChosen(archiveBackend.browsePath)
                            picker.open = false
                        }
                    }
                }
            }
        }
    }
}
