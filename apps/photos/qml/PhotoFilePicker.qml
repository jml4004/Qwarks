import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Item {
    id: root

    property bool darkMode: true
    property string mode: "open" // "open" | "save"
    property string currentDir: Photo.picturesDir()
    property string selectedPath: ""
    property bool showHidden: false
    property var entries: []

    signal fileChosen(string path)
    signal cancelled()

    readonly property color accent: darkMode ? "#2697FF" : "#0081FF"
    readonly property color accentSoft: darkMode ? "#362697FF" : "#220081FF"
    readonly property color panelBg: darkMode ? "#131C30" : "#F8FAFE"
    readonly property color sidebarBg: darkMode ? "#101829" : "#EBF0F8"
    readonly property color inputBg: darkMode ? "#0C1220" : "#FFFFFF"
    readonly property color hoverBg: darkMode ? "#22FFFFFF" : "#120F172A"
    readonly property color borderCol: darkMode ? "#28FFFFFF" : "#180F172A"
    readonly property color textPrimary: darkMode ? "#F1F5FC" : "#141B29"
    readonly property color textSecondary: darkMode ? "#8E9FB9" : "#56637A"
    readonly property string uiFont: "Inter"

    anchors.fill: parent
    visible: false
    z: 95

    function openForLoad(startDir) {
        mode = "open"
        selectedPath = ""
        nameInput.text = ""
        navigate(startDir && startDir.length > 0 ? startDir : Photo.picturesDir())
        visible = true
    }

    function openForSave(startDir, suggestedName) {
        mode = "save"
        selectedPath = ""
        let defName = suggestedName || "edited-photo.png"
        if (defName.toLowerCase().endsWith(".svg")) {
            defName = defName.slice(0, -4) + ".png"
        }
        if (defName.indexOf(".") < 0) {
            defName += ".png"
        }
        nameInput.text = defName
        navigate(startDir && startDir.length > 0 ? startDir : Photo.picturesDir())
        visible = true
        nameInput.forceActiveFocus()
        const dot = nameInput.text.lastIndexOf(".")
        if (dot > 0) nameInput.select(0, dot)
        else nameInput.selectAll()
    }

    function navigate(dirPath) {
        currentDir = dirPath
        entries = Photo.listDirectory(currentDir, showHidden)
    }

    function confirm() {
        if (mode === "open") {
            if (selectedPath.length === 0) return
            visible = false
            fileChosen(selectedPath)
        } else {
            const n = nameInput.text.trim()
            if (n.length === 0) return
            const target = n.startsWith("/") ? n : Photo.joinPath(currentDir, n)
            visible = false
            fileChosen(target)
        }
    }

    function close() {
        visible = false
        cancelled()
    }

    Rectangle {
        anchors.fill: parent
        color: root.darkMode ? "#78050914" : "#440B162C"
        MouseArea { anchors.fill: parent; onClicked: root.close() }
    }

    Rectangle {
        anchors.centerIn: parent
        width: Math.min(parent.width - 64, 720)
        height: Math.min(parent.height - 64, 500)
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

                Rectangle {
                    anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                    height: 1; color: root.borderCol
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 16
                    anchors.rightMargin: 14
                    spacing: 10

                    Text {
                        text: root.mode === "open" ? "Open Photo" : "Export / Save Photo"
                        font.family: root.uiFont
                        font.pixelSize: 15
                        font.weight: Font.DemiBold
                        color: root.textPrimary
                    }

                    Rectangle {
                        Layout.preferredWidth: 28; Layout.preferredHeight: 28; radius: 8
                        color: upMa.containsMouse ? root.hoverBg : root.inputBg
                        border.width: 1; border.color: root.borderCol

                        Text { anchors.centerIn: parent; text: "↑"; font.pixelSize: 13; color: root.textPrimary }
                        MouseArea {
                            id: upMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: root.navigate(Photo.parentDir(root.currentDir))
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        text: root.currentDir
                        font.family: root.uiFont
                        font.pixelSize: 12
                        color: root.textSecondary
                        elide: Text.ElideMiddle
                    }

                    Rectangle {
                        Layout.preferredWidth: 26; Layout.preferredHeight: 26; radius: 13
                        color: xMa.containsMouse ? root.hoverBg : "transparent"
                        Text { anchors.centerIn: parent; text: "✕"; font.pixelSize: 11; color: root.textSecondary }
                        MouseArea {
                            id: xMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: root.close()
                        }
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

                    Rectangle {
                        anchors.top: parent.top; anchors.bottom: parent.bottom; anchors.right: parent.right
                        width: 1; color: root.borderCol
                    }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 4

                        Repeater {
                            model: Photo.quickPlaces()
                            delegate: Rectangle {
                                required property var modelData
                                readonly property bool active: root.currentDir === modelData.path
                                Layout.fillWidth: true; Layout.preferredHeight: 32; radius: 9
                                color: active ? root.accentSoft : (plMa.containsMouse ? root.hoverBg : "transparent")

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    anchors.left: parent.left; anchors.right: parent.right
                                    anchors.leftMargin: 10; anchors.rightMargin: 8
                                    text: modelData.name
                                    font.family: root.uiFont; font.pixelSize: 12
                                    font.weight: active ? Font.DemiBold : Font.Normal
                                    color: active ? root.accent : root.textPrimary
                                    elide: Text.ElideRight
                                }
                                MouseArea {
                                    id: plMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: root.navigate(modelData.path)
                                }
                            }
                        }

                        Item { Layout.fillHeight: true }
                    }
                }

                ListView {
                    id: listView
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    topMargin: 6
                    bottomMargin: 6
                    spacing: 2
                    model: root.entries
                    ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                    delegate: Rectangle {
                        required property var modelData
                        readonly property bool selected: !modelData.isDir && root.selectedPath === modelData.filePath

                        width: listView.width - 16
                        x: 8
                        height: modelData.isDir ? 34 : 42
                        radius: 8
                        color: selected ? root.accentSoft : (rMa.containsMouse ? root.hoverBg : "transparent")
                        border.width: selected ? 1 : 0
                        border.color: root.accent

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            spacing: 10

                            // Thumbnail for image files or crisp blue folder badge
                            Rectangle {
                                Layout.preferredWidth: modelData.isDir ? 22 : 30
                                Layout.preferredHeight: modelData.isDir ? 22 : 30
                                radius: 6
                                color: modelData.isDir ? root.accentSoft : root.inputBg
                                clip: true

                                Text {
                                    visible: modelData.isDir
                                    anchors.centerIn: parent
                                    text: "▤"
                                    font.pixelSize: 12
                                    color: root.accent
                                }

                                Image {
                                    visible: !modelData.isDir
                                    anchors.fill: parent
                                    source: !modelData.isDir ? ("file://" + modelData.filePath) : ""
                                    sourceSize: Qt.size(60, 60)
                                    fillMode: Image.PreserveAspectCrop
                                    asynchronous: true
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                text: modelData.name
                                font.family: root.uiFont
                                font.pixelSize: 12
                                font.weight: (modelData.isDir || selected) ? Font.DemiBold : Font.Normal
                                color: selected ? root.accent : root.textPrimary
                                elide: Text.ElideRight
                            }

                            Text {
                                text: modelData.sizeDisplay
                                font.family: root.uiFont
                                font.pixelSize: 11
                                color: root.textSecondary
                            }
                        }

                        MouseArea {
                            id: rMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (modelData.isDir) {
                                    root.navigate(modelData.filePath)
                                } else {
                                    root.selectedPath = modelData.filePath
                                    if (root.mode === "save") nameInput.text = modelData.name
                                }
                            }
                            onDoubleClicked: {
                                if (modelData.isDir) {
                                    root.navigate(modelData.filePath)
                                } else {
                                    root.selectedPath = modelData.filePath
                                    if (root.mode === "save") nameInput.text = modelData.name
                                    root.confirm()
                                }
                            }
                        }
                    }

                    Text {
                        visible: listView.count === 0
                        anchors.centerIn: parent
                        text: "No images in this folder"
                        font.family: root.uiFont
                        font.pixelSize: 12
                        color: root.textSecondary
                    }
                }
            }

            // Footer
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 54
                color: root.sidebarBg

                Rectangle {
                    anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                    height: 1; color: root.borderCol
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 14
                    anchors.rightMargin: 14
                    spacing: 10

                    Text {
                        visible: root.mode === "save"
                        text: "File:"
                        font.family: root.uiFont; font.pixelSize: 12; color: root.textSecondary
                    }

                    Rectangle {
                        visible: root.mode === "save"
                        Layout.fillWidth: true; Layout.preferredHeight: 32; radius: 9
                        color: root.inputBg
                        border.width: nameInput.activeFocus ? 1.5 : 1
                        border.color: nameInput.activeFocus ? root.accent : root.borderCol

                        TextInput {
                            id: nameInput
                            anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10
                            verticalAlignment: TextInput.AlignVCenter
                            font.family: root.uiFont; font.pixelSize: 12; color: root.textPrimary
                            selectionColor: root.accent; selectedTextColor: "#FFFFFF"
                            clip: true
                            Keys.onReturnPressed: root.confirm()
                            Keys.onEscapePressed: root.close()
                        }
                    }

                    Text {
                        visible: root.mode === "open"
                        Layout.fillWidth: true
                        text: root.selectedPath.length > 0 ? root.selectedPath : "Supports PNG, JPEG, WebP, BMP, GIF, and SVG"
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
                        readonly property bool ready: root.mode === "open" ? root.selectedPath.length > 0 : nameInput.text.trim().length > 0
                        Layout.preferredWidth: 84; Layout.preferredHeight: 32; radius: 9
                        color: ready ? (okMa.containsMouse ? Qt.lighter(root.accent, 1.08) : root.accent) : root.hoverBg
                        opacity: ready ? 1.0 : 0.55

                        Text {
                            anchors.centerIn: parent
                            text: root.mode === "open" ? "Open" : "Export"
                            font.family: root.uiFont; font.pixelSize: 12; font.weight: Font.DemiBold
                            color: parent.ready ? "#FFFFFF" : root.textSecondary
                        }
                        MouseArea {
                            id: okMa; anchors.fill: parent; enabled: parent.ready; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: root.confirm()
                        }
                    }
                }
            }
        }
    }
}
