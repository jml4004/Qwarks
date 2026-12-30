import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ApplicationWindow {
    id: win
    width: 980
    height: 660
    minimumWidth: 780
    minimumHeight: 540
    visible: true
    title: "Qwarks Capture"
    color: darkMode ? "#13161C" : "#F3F5F8"

    property bool darkMode: false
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

    Component.onCompleted: {
        console.log("qwarks-capture ready: saveDir=" + captureBackend.saveDirectory + " captures=" + captureBackend.recentCaptures.length)
    }

    RowLayout {
        anchors.fill: parent
        spacing: 0

        // ── Left Controls Sidebar ───────────────────────────────────────────
        Rectangle {
            Layout.preferredWidth: 290
            Layout.fillHeight: true
            color: win.bgPanel

            Rectangle {
                anchors.right: parent.right
                width: 1
                height: parent.height
                color: win.borderCol
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 18
                spacing: 16

                // Header
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Rectangle {
                        width: 34
                        height: 34
                        radius: 10
                        color: win.accent
                        Text {
                            anchors.centerIn: parent
                            text: "◎"
                            color: "#FFFFFF"
                            font.pixelSize: 18
                            font.bold: true
                        }
                    }

                    ColumnLayout {
                        spacing: 1
                        Layout.fillWidth: true
                        Text {
                            text: "Capture"
                            color: win.textPrimary
                            font.pixelSize: 17
                            font.weight: Font.DemiBold
                        }
                        Text {
                            text: "Screenshots & Video"
                            color: win.textSecondary
                            font.pixelSize: 11
                        }
                    }

                    Rectangle {
                        width: 32
                        height: 32
                        radius: 9
                        color: themeMa.containsMouse ? win.bgCard : "transparent"
                        border.color: win.borderCol
                        border.width: 1
                        Text {
                            anchors.centerIn: parent
                            text: win.darkMode ? "☀" : "☾"
                            color: win.textPrimary
                            font.pixelSize: 14
                        }
                        MouseArea {
                            id: themeMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: win.darkMode = !win.darkMode
                        }
                    }
                }

                // Mode selector
                Text {
                    text: "CAPTURE MODE"
                    color: win.textSecondary
                    font.pixelSize: 11
                    font.weight: Font.DemiBold
                    font.letterSpacing: 0.8
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Repeater {
                        model: [
                            { mode: 0, glyph: "▣", title: "Fullscreen", desc: "Capture the entire display" },
                            { mode: 1, glyph: "⬚", title: "Select Region", desc: "Drag a custom area (slurp)" },
                            { mode: 2, glyph: "●", title: "Screen Record", desc: "Record MP4 video (wf-recorder)" }
                        ]

                        delegate: Rectangle {
                            required property var modelData
                            readonly property bool active: captureBackend.captureMode === modelData.mode
                            Layout.fillWidth: true
                            height: 58
                            radius: 12
                            color: active
                                   ? (win.darkMode ? "#1E3A5F" : "#EBF5FF")
                                   : (modeMa.containsMouse ? win.bgCard : "transparent")
                            border.width: active ? 1.5 : 1
                            border.color: active ? win.accent : win.borderCol

                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: 12
                                spacing: 12

                                Text {
                                    text: modelData.glyph
                                    color: modelData.mode === 2 ? win.danger : (active ? win.accent : win.textSecondary)
                                    font.pixelSize: 18
                                    font.bold: true
                                }

                                ColumnLayout {
                                    spacing: 2
                                    Layout.fillWidth: true
                                    Text {
                                        text: modelData.title
                                        color: win.textPrimary
                                        font.pixelSize: 13
                                        font.weight: Font.DemiBold
                                    }
                                    Text {
                                        text: modelData.desc
                                        color: win.textSecondary
                                        font.pixelSize: 11
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                    }
                                }
                            }

                            MouseArea {
                                id: modeMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: captureBackend.captureMode = modelData.mode
                            }
                        }
                    }
                }

                // Delay options
                Text {
                    text: "DELAY TIMER"
                    color: win.textSecondary
                    font.pixelSize: 11
                    font.weight: Font.DemiBold
                    font.letterSpacing: 0.8
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Repeater {
                        model: [0, 3, 5, 10]
                        delegate: Rectangle {
                            required property int modelData
                            readonly property bool selected: captureBackend.delaySeconds === modelData
                            Layout.fillWidth: true
                            height: 34
                            radius: 9
                            color: selected ? win.accent : win.bgCard
                            border.width: selected ? 0 : 1
                            border.color: win.borderCol

                            Text {
                                anchors.centerIn: parent
                                text: modelData === 0 ? "Now" : (modelData + "s")
                                color: selected ? "#FFFFFF" : win.textPrimary
                                font.pixelSize: 12
                                font.weight: Font.Medium
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: captureBackend.delaySeconds = modelData
                            }
                        }
                    }
                }

                // Audio toggle for Screen Record
                Rectangle {
                    visible: captureBackend.captureMode === 2
                    Layout.fillWidth: true
                    height: 44
                    radius: 10
                    color: win.bgCard
                    border.color: win.borderCol
                    border.width: 1

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        Text {
                            text: "Include System Audio"
                            color: win.textPrimary
                            font.pixelSize: 12
                            Layout.fillWidth: true
                        }
                        Rectangle {
                            width: 40
                            height: 22
                            radius: 11
                            color: captureBackend.includeAudio ? win.accent : win.borderCol
                            Rectangle {
                                width: 16
                                height: 16
                                radius: 8
                                y: 3
                                x: captureBackend.includeAudio ? 21 : 3
                                color: "#FFFFFF"
                                Behavior on x { NumberAnimation { duration: 140 } }
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: captureBackend.includeAudio = !captureBackend.includeAudio
                            }
                        }
                    }
                }

                // Primary Capture Button
                Rectangle {
                    Layout.fillWidth: true
                    height: 48
                    radius: 12
                    color: captureBackend.recording
                           ? win.danger
                           : (captureBackend.countdownRemaining > 0 ? "#F59E0B" : win.accent)

                    RowLayout {
                        anchors.centerIn: parent
                        spacing: 8
                        Text {
                            text: captureBackend.recording
                                  ? ("■  Stop Recording (" + captureBackend.recordingElapsed + ")")
                                  : (captureBackend.countdownRemaining > 0
                                     ? ("Cancel (" + captureBackend.countdownRemaining + "s)")
                                     : (captureBackend.captureMode === 2 ? "●  Start Recording" : "◎  Take Screenshot"))
                            color: "#FFFFFF"
                            font.pixelSize: 14
                            font.weight: Font.DemiBold
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: captureBackend.captureNow()
                    }
                }

                Item { Layout.fillHeight: true }

                // Backend tool status pills
                Rectangle {
                    Layout.fillWidth: true
                    radius: 10
                    color: win.bgCard
                    border.color: win.borderCol
                    border.width: 1
                    implicitHeight: toolsCol.implicitHeight + 16

                    ColumnLayout {
                        id: toolsCol
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 5

                        Text {
                            text: "WAYLAND TOOLS"
                            color: win.textSecondary
                            font.pixelSize: 10
                            font.weight: Font.DemiBold
                            font.letterSpacing: 0.6
                        }

                        RowLayout {
                            spacing: 6
                            Repeater {
                                model: [
                                    { name: "grim", ok: captureBackend.hasGrim },
                                    { name: "slurp", ok: captureBackend.hasSlurp },
                                    { name: "wf-recorder", ok: captureBackend.hasWfRecorder }
                                ]
                                delegate: Rectangle {
                                    required property var modelData
                                    height: 22
                                    radius: 6
                                    implicitWidth: pillLbl.implicitWidth + 14
                                    color: modelData.ok
                                           ? (win.darkMode ? "#123524" : "#DCFCE7")
                                           : (win.darkMode ? "#2E251A" : "#FEF3C7")
                                    Text {
                                        id: pillLbl
                                        anchors.centerIn: parent
                                        text: (modelData.ok ? "✓ " : "• ") + modelData.name
                                        color: modelData.ok
                                               ? (win.darkMode ? "#4ADE80" : "#15803D")
                                               : (win.darkMode ? "#FBBF24" : "#B45309")
                                        font.pixelSize: 10
                                        font.weight: Font.Medium
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // ── Right Preview & Recent Gallery ──────────────────────────────────
        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 0

            // Top action bar
            Rectangle {
                Layout.fillWidth: true
                height: 54
                color: win.bgPanel

                Rectangle {
                    anchors.bottom: parent.bottom
                    width: parent.width
                    height: 1
                    color: win.borderCol
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 18
                    anchors.rightMargin: 18
                    spacing: 8

                    Text {
                        text: captureBackend.selectedIndex >= 0
                              ? (captureBackend.selectedCapture.name || "Capture")
                              : "Recent Captures"
                        color: win.textPrimary
                        font.pixelSize: 14
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }

                    // Action buttons for selected item
                    Repeater {
                        model: [
                            { id: "copy", label: "Copy", show: captureBackend.selectedIndex >= 0 && !captureBackend.selectedCapture.isVideo },
                            { id: "edit", label: "Edit in Photos", show: captureBackend.selectedIndex >= 0 && !captureBackend.selectedCapture.isVideo },
                            { id: "play", label: "Play Video", show: captureBackend.selectedIndex >= 0 && captureBackend.selectedCapture.isVideo },
                            { id: "folder", label: "Open Folder", show: true },
                            { id: "refresh", label: "↻", show: true },
                            { id: "delete", label: "Delete", show: captureBackend.selectedIndex >= 0 }
                        ]

                        delegate: Rectangle {
                            required property var modelData
                            visible: modelData.show
                            height: 32
                            radius: 8
                            implicitWidth: actTxt.implicitWidth + 20
                            color: actMa.containsMouse ? win.bgCard : "transparent"
                            border.color: modelData.id === "delete" ? win.danger : win.borderCol
                            border.width: 1

                            Text {
                                id: actTxt
                                anchors.centerIn: parent
                                text: modelData.label
                                color: modelData.id === "delete" ? win.danger : win.textPrimary
                                font.pixelSize: 12
                                font.weight: Font.Medium
                            }

                            MouseArea {
                                id: actMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    var path = captureBackend.selectedCapture.path || ""
                                    if (modelData.id === "copy") captureBackend.copyImageToClipboard(path)
                                    else if (modelData.id === "edit") captureBackend.openInPhotos(path)
                                    else if (modelData.id === "play") captureBackend.openInVideos(path)
                                    else if (modelData.id === "folder") captureBackend.openSaveFolder()
                                    else if (modelData.id === "refresh") captureBackend.refreshCaptures()
                                    else if (modelData.id === "delete") captureBackend.deleteCapture(path)
                                }
                            }
                        }
                    }
                }
            }

            // Main preview stage
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 18
                    radius: 14
                    color: win.bgPanel
                    border.color: win.borderCol
                    border.width: 1
                    clip: true

                    // Image preview
                    Image {
                        anchors.fill: parent
                        anchors.margins: 14
                        visible: captureBackend.selectedIndex >= 0 && !captureBackend.selectedCapture.isVideo
                        source: (captureBackend.selectedIndex >= 0 && !captureBackend.selectedCapture.isVideo)
                                ? (captureBackend.selectedCapture.url || "")
                                : ""
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                        asynchronous: true
                    }

                    // Video placeholder
                    ColumnLayout {
                        anchors.centerIn: parent
                        spacing: 10
                        visible: captureBackend.selectedIndex >= 0 && captureBackend.selectedCapture.isVideo

                        Rectangle {
                            Layout.alignment: Qt.AlignHCenter
                            width: 68
                            height: 68
                            radius: 34
                            color: win.accent
                            Text {
                                anchors.centerIn: parent
                                text: "▶"
                                color: "#FFFFFF"
                                font.pixelSize: 28
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: captureBackend.openInVideos(captureBackend.selectedCapture.path)
                            }
                        }

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: captureBackend.selectedCapture.name || ""
                            color: win.textPrimary
                            font.pixelSize: 15
                            font.weight: Font.DemiBold
                        }

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: (captureBackend.selectedCapture.sizeText || "") + "  ·  Click to open in Qwarks Videos"
                            color: win.textSecondary
                            font.pixelSize: 12
                        }
                    }

                    // Empty state
                    ColumnLayout {
                        anchors.centerIn: parent
                        spacing: 8
                        visible: captureBackend.recentCaptures.length === 0

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: "◎"
                            color: win.textSecondary
                            font.pixelSize: 42
                        }
                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: "No captures yet"
                            color: win.textPrimary
                            font.pixelSize: 16
                            font.weight: Font.DemiBold
                        }
                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: "Take a fullscreen screenshot, select a region, or record a video."
                            color: win.textSecondary
                            font.pixelSize: 12
                        }
                    }

                    // Countdown overlay
                    Rectangle {
                        anchors.fill: parent
                        visible: captureBackend.countdownRemaining > 0
                        color: "#AA0F172A"
                        Text {
                            anchors.centerIn: parent
                            text: captureBackend.countdownRemaining
                            color: "#FFFFFF"
                            font.pixelSize: 88
                            font.weight: Font.Bold
                        }
                    }
                }
            }

            // Recent Captures filmstrip
            Rectangle {
                Layout.fillWidth: true
                height: 112
                color: win.bgPanel

                Rectangle {
                    anchors.top: parent.top
                    width: parent.width
                    height: 1
                    color: win.borderCol
                }

                ListView {
                    anchors.fill: parent
                    anchors.margins: 12
                    orientation: ListView.Horizontal
                    spacing: 10
                    clip: true
                    model: captureBackend.recentCaptures

                    delegate: Rectangle {
                        required property int index
                        required property var modelData
                        readonly property bool isSelected: captureBackend.selectedIndex === index
                        width: 128
                        height: 86
                        radius: 10
                        color: win.bgCard
                        border.width: isSelected ? 2 : 1
                        border.color: isSelected ? win.accent : win.borderCol
                        clip: true

                        Image {
                            anchors.fill: parent
                            anchors.margins: 2
                            visible: !modelData.isVideo
                            source: modelData.isVideo ? "" : modelData.url
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                        }

                        Text {
                            anchors.centerIn: parent
                            visible: modelData.isVideo
                            text: "▶ VIDEO"
                            color: win.accent
                            font.pixelSize: 12
                            font.weight: Font.Bold
                        }

                        Rectangle {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            height: 22
                            color: "#B00F172A"
                            Text {
                                anchors.fill: parent
                                anchors.leftMargin: 6
                                anchors.rightMargin: 6
                                verticalAlignment: Text.AlignVCenter
                                text: modelData.name
                                color: "#FFFFFF"
                                font.pixelSize: 10
                                elide: Text.ElideMiddle
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: captureBackend.selectedIndex = index
                        }
                    }
                }
            }

            // Status bar
            Rectangle {
                Layout.fillWidth: true
                height: 28
                color: win.bgMain
                Rectangle {
                    anchors.top: parent.top
                    width: parent.width
                    height: 1
                    color: win.borderCol
                }
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 14
                    anchors.rightMargin: 14
                    Text {
                        text: captureBackend.statusText
                        color: win.textSecondary
                        font.pixelSize: 11
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                    Text {
                        text: captureBackend.recentCaptures.length + " item(s)"
                        color: win.textSecondary
                        font.pixelSize: 11
                    }
                }
            }
        }
    }
}
