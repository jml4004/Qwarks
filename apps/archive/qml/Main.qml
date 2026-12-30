import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ApplicationWindow {
    id: win
    width: 960
    height: 640
    minimumWidth: 740
    minimumHeight: 500
    visible: true
    title: archiveBackend.archiveName.length > 0
           ? (archiveBackend.archiveName + " — Qwarks Archive Manager")
           : "Qwarks Archive Manager"
    color: darkMode ? "#13161C" : "#F3F5F8"

    property bool darkMode: false
    property bool showCreateModal: false
    property string createFormat: "zip"

    readonly property color bgMain: darkMode ? "#13161C" : "#F3F5F8"
    readonly property color bgPanel: darkMode ? "#1B2029" : "#FFFFFF"
    readonly property color bgCard: darkMode ? "#232936" : "#F6F8FB"
    readonly property color borderCol: darkMode ? "#2C3444" : "#E2E8F0"
    readonly property color textPrimary: darkMode ? "#F1F5F9" : "#0F172A"
    readonly property color textSecondary: darkMode ? "#94A3B8" : "#64748B"
    readonly property color accent: darkMode ? "#2697FF" : "#0081FF"
    readonly property color danger: "#EF4444"

    onClosing: Qt.quit()

    Shortcut {
        sequence: "Ctrl+Q"
        onActivated: Qt.quit()
    }

    Shortcut {
        sequence: "Ctrl+O"
        onActivated: {
            filePicker.mode = "open"
            filePicker.open = true
        }
    }

    Component.onCompleted: {
        console.log("qwarks-archive ready: browsePath=" + archiveBackend.browsePath)
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        // ── Top Toolbar ─────────────────────────────────────────────────────
        Rectangle {
            Layout.fillWidth: true
            height: 58
            color: win.bgPanel
            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: win.borderCol }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 18
                anchors.rightMargin: 18
                spacing: 10

                Rectangle {
                    width: 34; height: 34; radius: 10; color: win.accent
                    Text { anchors.centerIn: parent; text: "▤"; color: "#FFFFFF"; font.pixelSize: 16; font.bold: true }
                }

                ColumnLayout {
                    spacing: 1
                    Text {
                        text: archiveBackend.archiveName.length > 0 ? archiveBackend.archiveName : "Archive Manager"
                        color: win.textPrimary
                        font.pixelSize: 15
                        font.weight: Font.DemiBold
                    }
                    Text {
                        text: archiveBackend.archivePath.length > 0
                              ? (archiveBackend.archiveFormat + "  ·  " + archiveBackend.archiveSizeText + "  ·  " + archiveBackend.totalEntries + " items")
                              : "ZIP, TAR, GZ, XZ, BZ2 & 7Z"
                        color: win.textSecondary
                        font.pixelSize: 11
                    }
                }

                Item { Layout.fillWidth: true }

                // Open Archive button
                Rectangle {
                    height: 34; radius: 9; implicitWidth: 96
                    color: openMa.containsMouse ? win.bgCard : "transparent"
                    border.color: win.borderCol; border.width: 1
                    Text { anchors.centerIn: parent; text: "Open..."; color: win.textPrimary; font.pixelSize: 12; font.weight: Font.Medium }
                    MouseArea {
                        id: openMa
                        anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            filePicker.mode = "open"
                            filePicker.open = true
                        }
                    }
                }

                // Extract All button
                Rectangle {
                    visible: archiveBackend.archivePath.length > 0
                    height: 34; radius: 9; implicitWidth: 108
                    color: win.accent
                    Text { anchors.centerIn: parent; text: "Extract All..."; color: "#FFFFFF"; font.pixelSize: 12; font.weight: Font.DemiBold }
                    MouseArea {
                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            filePicker.mode = "extract"
                            filePicker.open = true
                        }
                    }
                }

                // Create Archive button
                Rectangle {
                    height: 34; radius: 9; implicitWidth: 116
                    color: createBtnMa.containsMouse ? win.bgCard : "transparent"
                    border.color: win.accent; border.width: 1
                    Text { anchors.centerIn: parent; text: "+ New Archive"; color: win.accent; font.pixelSize: 12; font.weight: Font.DemiBold }
                    MouseArea {
                        id: createBtnMa
                        anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: win.showCreateModal = true
                    }
                }

                // Theme toggle
                Rectangle {
                    width: 34; height: 34; radius: 9
                    color: themeMa.containsMouse ? win.bgCard : "transparent"
                    border.color: win.borderCol; border.width: 1
                    Text { anchors.centerIn: parent; text: win.darkMode ? "☀" : "☾"; color: win.textPrimary; font.pixelSize: 14 }
                    MouseArea { id: themeMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.darkMode = !win.darkMode }
                }
            }
        }

        // ── Search Bar (when archive loaded) ────────────────────────────────
        Rectangle {
            visible: archiveBackend.archivePath.length > 0
            Layout.fillWidth: true
            height: 48
            color: win.bgMain

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 18
                anchors.rightMargin: 18
                spacing: 10

                Rectangle {
                    Layout.fillWidth: true
                    height: 32
                    radius: 8
                    color: win.bgPanel
                    border.color: win.borderCol
                    border.width: 1

                    TextInput {
                        id: filterInput
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        verticalAlignment: TextInput.AlignVCenter
                        color: win.textPrimary
                        font.pixelSize: 12
                        onTextChanged: archiveBackend.setSearchQuery(text)
                        Text {
                            anchors.fill: parent
                            verticalAlignment: Text.AlignVCenter
                            text: "Filter files inside archive..."
                            color: win.textSecondary
                            visible: filterInput.text.length === 0
                            font.pixelSize: 12
                        }
                    }
                }

                Rectangle {
                    visible: archiveBackend.lastExtractedDir.length > 0
                    height: 32; radius: 8; implicitWidth: openExtLbl.implicitWidth + 22
                    color: win.darkMode ? "#123524" : "#DCFCE7"
                    Text {
                        id: openExtLbl
                        anchors.centerIn: parent
                        text: "Open Extracted Folder"
                        color: win.darkMode ? "#4ADE80" : "#15803D"
                        font.pixelSize: 11
                        font.weight: Font.Medium
                    }
                    MouseArea {
                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                        onClicked: archiveBackend.openFolderInFiles(archiveBackend.lastExtractedDir)
                    }
                }
            }
        }

        // ── Main Content: Entries Table or Welcome State ────────────────────
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            // Entries table
            Rectangle {
                visible: archiveBackend.archivePath.length > 0
                anchors.fill: parent
                anchors.leftMargin: 18
                anchors.rightMargin: 18
                anchors.bottomMargin: 14
                radius: 14
                color: win.bgPanel
                border.color: win.borderCol
                border.width: 1
                clip: true

                ColumnLayout {
                    anchors.fill: parent
                    spacing: 0

                    // Table header
                    Rectangle {
                        Layout.fillWidth: true
                        height: 36
                        color: win.bgCard
                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 14
                            anchors.rightMargin: 14
                            spacing: 10
                            Text { text: "Name"; color: win.textSecondary; font.pixelSize: 11; font.weight: Font.DemiBold; Layout.fillWidth: true }
                            Text { text: "Size"; color: win.textSecondary; font.pixelSize: 11; font.weight: Font.DemiBold; Layout.preferredWidth: 90; horizontalAlignment: Text.AlignRight }
                            Text { text: "Packed"; color: win.textSecondary; font.pixelSize: 11; font.weight: Font.DemiBold; Layout.preferredWidth: 90; horizontalAlignment: Text.AlignRight }
                            Text { text: "Modified"; color: win.textSecondary; font.pixelSize: 11; font.weight: Font.DemiBold; Layout.preferredWidth: 120; horizontalAlignment: Text.AlignRight }
                        }
                        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: win.borderCol }
                    }

                    ListView {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        model: archiveBackend.entries

                        delegate: Rectangle {
                            required property int index
                            required property var modelData
                            width: ListView.view.width
                            height: 36
                            color: index % 2 === 0 ? "transparent" : (win.darkMode ? "#1E2430" : "#FAFBFD")

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 14
                                anchors.rightMargin: 14
                                spacing: 10

                                Text {
                                    text: modelData.isDir ? "▸" : "·"
                                    color: modelData.isDir ? win.accent : win.textSecondary
                                    font.bold: true
                                    Layout.preferredWidth: 14
                                }
                                Text {
                                    text: modelData.name
                                    color: win.textPrimary
                                    font.pixelSize: 12
                                    elide: Text.ElideMiddle
                                    Layout.fillWidth: true
                                }
                                Text {
                                    text: modelData.sizeText
                                    color: win.textSecondary
                                    font.pixelSize: 12
                                    Layout.preferredWidth: 90
                                    horizontalAlignment: Text.AlignRight
                                }
                                Text {
                                    text: modelData.compressedText
                                    color: win.textSecondary
                                    font.pixelSize: 12
                                    Layout.preferredWidth: 90
                                    horizontalAlignment: Text.AlignRight
                                }
                                Text {
                                    text: modelData.modifiedText
                                    color: win.textSecondary
                                    font.pixelSize: 11
                                    Layout.preferredWidth: 120
                                    horizontalAlignment: Text.AlignRight
                                }
                            }
                        }
                    }
                }
            }

            // Welcome / Empty state
            ColumnLayout {
                visible: archiveBackend.archivePath.length === 0
                anchors.centerIn: parent
                spacing: 14

                Rectangle {
                    Layout.alignment: Qt.AlignHCenter
                    width: 68; height: 68; radius: 20
                    color: win.darkMode ? "#1E3A5F" : "#EBF5FF"
                    Text { anchors.centerIn: parent; text: "▤"; color: win.accent; font.pixelSize: 30; font.bold: true }
                }

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: "Qwarks Archive Manager"
                    color: win.textPrimary
                    font.pixelSize: 20
                    font.weight: Font.DemiBold
                }

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: "Inspect, extract, and create .zip, .tar.gz, .tar.xz, .tar.bz2, and .7z archives."
                    color: win.textSecondary
                    font.pixelSize: 13
                }

                RowLayout {
                    Layout.alignment: Qt.AlignHCenter
                    spacing: 12

                    Rectangle {
                        height: 40; radius: 10; implicitWidth: 142
                        color: win.accent
                        Text { anchors.centerIn: parent; text: "Open Archive"; color: "#FFFFFF"; font.pixelSize: 13; font.weight: Font.DemiBold }
                        MouseArea {
                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                filePicker.mode = "open"
                                filePicker.open = true
                            }
                        }
                    }

                    Rectangle {
                        height: 40; radius: 10; implicitWidth: 152
                        color: win.bgPanel; border.color: win.borderCol; border.width: 1
                        Text { anchors.centerIn: parent; text: "+ Create Archive"; color: win.textPrimary; font.pixelSize: 13; font.weight: Font.Medium }
                        MouseArea {
                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            onClicked: win.showCreateModal = true
                        }
                    }
                }
            }
        }

        // ── Status Bar ──────────────────────────────────────────────────────
        Rectangle {
            Layout.fillWidth: true
            height: 28
            color: win.bgPanel
            Rectangle { anchors.top: parent.top; width: parent.width; height: 1; color: win.borderCol }
            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 16
                anchors.rightMargin: 16
                Text {
                    text: archiveBackend.busy ? ("Working... " + archiveBackend.statusText) : archiveBackend.statusText
                    color: win.textSecondary
                    font.pixelSize: 11
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
                Text {
                    visible: archiveBackend.archivePath.length > 0
                    text: "Uncompressed: " + archiveBackend.totalUncompressedText
                    color: win.textSecondary
                    font.pixelSize: 11
                }
            }
        }
    }

    // ── Create New Archive Modal ────────────────────────────────────────────
    Rectangle {
        anchors.fill: parent
        visible: win.showCreateModal
        enabled: win.showCreateModal
        color: "#800F172A"
        z: 60

        MouseArea { anchors.fill: parent; onClicked: win.showCreateModal = false }

        Rectangle {
            anchors.centerIn: parent
            width: 520
            height: 460
            radius: 16
            color: win.bgPanel
            border.color: win.borderCol
            border.width: 1

            MouseArea { anchors.fill: parent }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 20
                spacing: 12

                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        text: "Create New Archive"
                        color: win.textPrimary
                        font.pixelSize: 16
                        font.weight: Font.DemiBold
                        Layout.fillWidth: true
                    }
                    Rectangle {
                        width: 28; height: 28; radius: 8; color: win.bgCard
                        Text { anchors.centerIn: parent; text: "✕"; color: win.textPrimary }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.showCreateModal = false }
                    }
                }

                // Archive name + format
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Rectangle {
                        Layout.fillWidth: true
                        height: 36; radius: 9
                        color: win.bgCard; border.color: win.borderCol; border.width: 1
                        TextInput {
                            id: newArchiveName
                            anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12
                            verticalAlignment: TextInput.AlignVCenter
                            text: "my-archive"
                            color: win.textPrimary
                            font.pixelSize: 13
                            selectByMouse: true
                        }
                    }

                    Repeater {
                        model: ["zip", "tar.gz", "tar.xz"]
                        delegate: Rectangle {
                            required property string modelData
                            readonly property bool active: win.createFormat === modelData
                            height: 36; radius: 9; implicitWidth: 66
                            color: active ? win.accent : win.bgCard
                            border.color: active ? win.accent : win.borderCol
                            border.width: 1
                            Text {
                                anchors.centerIn: parent
                                text: "." + modelData
                                color: active ? "#FFFFFF" : win.textPrimary
                                font.pixelSize: 11
                                font.weight: Font.Medium
                            }
                            MouseArea {
                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                onClicked: win.createFormat = modelData
                            }
                        }
                    }
                }

                // Staged items list
                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        text: "FILES & FOLDERS (" + archiveBackend.stagedPaths.length + ")"
                        color: win.textSecondary
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                        Layout.fillWidth: true
                    }
                    Rectangle {
                        height: 28; radius: 7; implicitWidth: 110
                        color: win.accent
                        Text { anchors.centerIn: parent; text: "+ Add Item"; color: "#FFFFFF"; font.pixelSize: 11; font.weight: Font.Medium }
                        MouseArea {
                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                filePicker.mode = "add"
                                filePicker.open = true
                            }
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: 10
                    color: win.bgCard
                    border.color: win.borderCol
                    border.width: 1
                    clip: true

                    ListView {
                        anchors.fill: parent
                        anchors.margins: 8
                        spacing: 4
                        model: archiveBackend.stagedPaths

                        delegate: Rectangle {
                            required property int index
                            required property var modelData
                            width: ListView.view.width
                            height: 34
                            radius: 7
                            color: win.bgPanel
                            RowLayout {
                                anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10; spacing: 8
                                Text { text: modelData.isDir ? "▸" : "·"; color: win.accent; font.bold: true }
                                Text { text: modelData.name; color: win.textPrimary; font.pixelSize: 12; elide: Text.ElideRight; Layout.fillWidth: true }
                                Text {
                                    text: "✕"
                                    color: win.danger
                                    font.pixelSize: 12
                                    MouseArea {
                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        onClicked: archiveBackend.removeStagedPath(index)
                                    }
                                }
                            }
                        }

                        Text {
                            anchors.centerIn: parent
                            visible: archiveBackend.stagedPaths.length === 0
                            text: "Click '+ Add Item' to stage files or folders"
                            color: win.textSecondary
                            font.pixelSize: 12
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        text: "Saves in: " + archiveBackend.browsePath
                        color: win.textSecondary
                        font.pixelSize: 11
                        elide: Text.ElideLeft
                        Layout.fillWidth: true
                    }
                    Rectangle {
                        height: 36; radius: 9; implicitWidth: 132
                        opacity: archiveBackend.stagedPaths.length > 0 ? 1.0 : 0.45
                        color: win.accent
                        Text { anchors.centerIn: parent; text: "Create Archive"; color: "#FFFFFF"; font.pixelSize: 12; font.weight: Font.DemiBold }
                        MouseArea {
                            anchors.fill: parent
                            enabled: archiveBackend.stagedPaths.length > 0
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                archiveBackend.createArchive(archiveBackend.browsePath, newArchiveName.text, win.createFormat)
                                win.showCreateModal = false
                            }
                        }
                    }
                }
            }
        }
    }

    // ── Safe In-App File / Folder Picker ────────────────────────────────────
    ArchiveFilePicker {
        id: filePicker
        darkMode: win.darkMode
        onPathChosen: function(chosenPath) {
            if (mode === "open") {
                archiveBackend.openArchive(chosenPath)
            } else if (mode === "extract") {
                archiveBackend.extractAll(chosenPath)
            } else if (mode === "add") {
                archiveBackend.addStagedPath(chosenPath)
            }
        }
    }
}
