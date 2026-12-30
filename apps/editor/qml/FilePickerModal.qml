import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Item {
    id: root

    property bool darkMode: true
    property string mode: "open" // "open" | "save"
    property string currentDir: EditorBackend.currentWorkingDir()
    property string selectedFilePath: ""
    property bool showHidden: false
    property var entries: []
    property var filteredEntries: []

    signal fileChosen(string filePath)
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

    function openPicker(startDir) {
        mode = "open"
        selectedFilePath = ""
        filterInput.text = ""
        fileNameInput.text = ""
        navigate(startDir && startDir.length > 0 ? startDir : EditorBackend.currentWorkingDir())
        visible = true
        filterInput.forceActiveFocus()
    }

    function openSavePicker(startDir, suggestedName) {
        mode = "save"
        selectedFilePath = ""
        filterInput.text = ""
        fileNameInput.text = (suggestedName && suggestedName.length > 0 && suggestedName !== "Untitled")
            ? suggestedName : "untitled.txt"
        navigate(startDir && startDir.length > 0 ? startDir : EditorBackend.currentWorkingDir())
        visible = true
        fileNameInput.forceActiveFocus()
        const dot = fileNameInput.text.lastIndexOf(".")
        if (dot > 0) fileNameInput.select(0, dot)
        else fileNameInput.selectAll()
    }

    function navigate(dirPath) {
        currentDir = dirPath
        entries = EditorBackend.listDirectory(currentDir, showHidden)
        applyFilter()
    }

    function applyFilter() {
        const q = filterInput.text.trim().toLowerCase()
        if (q.length === 0) {
            filteredEntries = entries
            return
        }
        const out = []
        for (let i = 0; i < entries.length; i++) {
            if (entries[i].name.toLowerCase().indexOf(q) >= 0) {
                out.push(entries[i])
            }
        }
        filteredEntries = out
    }

    function confirmChoice() {
        if (mode === "open") {
            if (selectedFilePath.length === 0) return
            visible = false
            fileChosen(selectedFilePath)
        } else {
            const name = fileNameInput.text.trim()
            if (name.length === 0) return
            const target = name.startsWith("/") ? name : EditorBackend.joinPath(currentDir, name)
            visible = false
            fileChosen(target)
        }
    }

    function close() {
        visible = false
        cancelled()
    }

    // Backdrop scrim
    Rectangle {
        anchors.fill: parent
        color: root.darkMode ? "#78050914" : "#440B162C"
        MouseArea {
            anchors.fill: parent
            onClicked: root.close()
        }
    }

    // Centered Modal Card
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
                Layout.preferredHeight: 50
                color: root.sidebarBg

                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    height: 1
                    color: root.borderCol
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 16
                    anchors.rightMargin: 14
                    spacing: 10

                    Text {
                        text: root.mode === "open" ? "Open File" : "Save File As"
                        font.family: root.uiFont
                        font.pixelSize: 15
                        font.weight: Font.DemiBold
                        color: root.textPrimary
                    }

                    // Up directory button
                    Rectangle {
                        Layout.preferredWidth: 28
                        Layout.preferredHeight: 28
                        radius: 8
                        color: upMa.containsMouse ? root.hoverBg : root.inputBg
                        border.width: 1
                        border.color: root.borderCol

                        Text {
                            anchors.centerIn: parent
                            text: "↑"
                            font.pixelSize: 13
                            color: root.textPrimary
                        }

                        MouseArea {
                            id: upMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.navigate(EditorBackend.parentDir(root.currentDir))
                        }
                    }

                    // Current Path Display
                    Text {
                        Layout.fillWidth: true
                        text: root.currentDir
                        font.family: root.uiFont
                        font.pixelSize: 12
                        color: root.textSecondary
                        elide: Text.ElideMiddle
                    }

                    // Filter Box
                    Rectangle {
                        Layout.preferredWidth: 160
                        Layout.preferredHeight: 28
                        radius: 8
                        color: root.inputBg
                        border.width: 1
                        border.color: filterInput.activeFocus ? root.accent : root.borderCol

                        Item {
                            anchors.fill: parent
                            anchors.leftMargin: 8
                            anchors.rightMargin: 8

                            Text {
                                visible: filterInput.text.length === 0
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Filter..."
                                font.family: root.uiFont
                                font.pixelSize: 11
                                color: root.textSecondary
                                opacity: 0.7
                            }

                            TextInput {
                                id: filterInput
                                anchors.fill: parent
                                verticalAlignment: TextInput.AlignVCenter
                                font.family: root.uiFont
                                font.pixelSize: 11
                                color: root.textPrimary
                                selectionColor: root.accent
                                selectedTextColor: "#FFFFFF"
                                clip: true
                                onTextChanged: root.applyFilter()
                                Keys.onEscapePressed: root.close()
                            }
                        }
                    }

                    // Close X
                    Rectangle {
                        Layout.preferredWidth: 26
                        Layout.preferredHeight: 26
                        radius: 13
                        color: closeBtnMa.containsMouse ? root.hoverBg : "transparent"

                        Text {
                            anchors.centerIn: parent
                            text: "✕"
                            font.pixelSize: 11
                            color: root.textSecondary
                        }

                        MouseArea {
                            id: closeBtnMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.close()
                        }
                    }
                }
            }

            // Body: Places Sidebar + File List
            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 0

                // Quick Places Sidebar
                Rectangle {
                    Layout.preferredWidth: 158
                    Layout.fillHeight: true
                    color: root.sidebarBg

                    Rectangle {
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        anchors.right: parent.right
                        width: 1
                        color: root.borderCol
                    }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 4

                        Repeater {
                            model: EditorBackend.quickPlaces()

                            delegate: Rectangle {
                                required property var modelData
                                readonly property bool active: root.currentDir === modelData.path

                                Layout.fillWidth: true
                                Layout.preferredHeight: 32
                                radius: 9
                                color: active
                                    ? root.accentSoft
                                    : (pMa.containsMouse ? root.hoverBg : "transparent")

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.leftMargin: 10
                                    anchors.rightMargin: 8
                                    text: modelData.name
                                    font.family: root.uiFont
                                    font.pixelSize: 12
                                    font.weight: active ? Font.DemiBold : Font.Normal
                                    color: active ? root.accent : root.textPrimary
                                    elide: Text.ElideRight
                                }

                                MouseArea {
                                    id: pMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.navigate(modelData.path)
                                }
                            }
                        }

                        Item { Layout.fillHeight: true }

                        // Hidden files toggle
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 28
                            radius: 8
                            color: root.showHidden ? root.accentSoft : (hidMa.containsMouse ? root.hoverBg : "transparent")

                            Text {
                                anchors.centerIn: parent
                                text: root.showHidden ? "Hidden: On" : "Hidden: Off"
                                font.family: root.uiFont
                                font.pixelSize: 11
                                color: root.showHidden ? root.accent : root.textSecondary
                            }

                            MouseArea {
                                id: hidMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.showHidden = !root.showHidden
                                    root.navigate(root.currentDir)
                                }
                            }
                        }
                    }
                }

                // File List
                ListView {
                    id: fileList
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    topMargin: 6
                    bottomMargin: 6
                    spacing: 2
                    model: root.filteredEntries
                    ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                    delegate: Rectangle {
                        required property var modelData
                        readonly property bool selected: !modelData.isDir && root.selectedFilePath === modelData.filePath

                        width: fileList.width - 16
                        x: 8
                        height: 34
                        radius: 8
                        color: selected
                            ? root.accentSoft
                            : (rowMa.containsMouse ? root.hoverBg : "transparent")
                        border.width: selected ? 1 : 0
                        border.color: root.accent

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            spacing: 10

                            Text {
                                text: modelData.isDir ? "📁" : "📄"
                                font.pixelSize: 14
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
                            id: rowMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (modelData.isDir) {
                                    root.navigate(modelData.filePath)
                                } else {
                                    root.selectedFilePath = modelData.filePath
                                    if (root.mode === "save") {
                                        fileNameInput.text = modelData.name
                                    }
                                }
                            }
                            onDoubleClicked: {
                                if (modelData.isDir) {
                                    root.navigate(modelData.filePath)
                                } else {
                                    root.selectedFilePath = modelData.filePath
                                    if (root.mode === "save") {
                                        fileNameInput.text = modelData.name
                                    }
                                    root.confirmChoice()
                                }
                            }
                        }
                    }

                    Text {
                        visible: fileList.count === 0
                        anchors.centerIn: parent
                        text: "No files in this folder"
                        font.family: root.uiFont
                        font.pixelSize: 12
                        color: root.textSecondary
                    }
                }
            }

            // Footer Bar (Filename input for Save As + Cancel / Confirm)
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 54
                color: root.sidebarBg

                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    height: 1
                    color: root.borderCol
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 14
                    anchors.rightMargin: 14
                    spacing: 10

                    // Filename input (visible in Save As mode)
                    Text {
                        visible: root.mode === "save"
                        text: "Name:"
                        font.family: root.uiFont
                        font.pixelSize: 12
                        color: root.textSecondary
                    }

                    Rectangle {
                        visible: root.mode === "save"
                        Layout.fillWidth: true
                        Layout.preferredHeight: 32
                        radius: 9
                        color: root.inputBg
                        border.width: fileNameInput.activeFocus ? 1.5 : 1
                        border.color: fileNameInput.activeFocus ? root.accent : root.borderCol

                        TextInput {
                            id: fileNameInput
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            verticalAlignment: TextInput.AlignVCenter
                            font.family: root.uiFont
                            font.pixelSize: 12
                            color: root.textPrimary
                            selectionColor: root.accent
                            selectedTextColor: "#FFFFFF"
                            clip: true
                            Keys.onReturnPressed: root.confirmChoice()
                            Keys.onEnterPressed: root.confirmChoice()
                            Keys.onEscapePressed: root.close()
                        }
                    }

                    // Selected file label (visible in Open mode)
                    Text {
                        visible: root.mode === "open"
                        Layout.fillWidth: true
                        text: root.selectedFilePath.length > 0
                            ? ("Selected: " + EditorBackend.fileName(root.selectedFilePath))
                            : "Click a folder to browse or double-click a file to open"
                        font.family: root.uiFont
                        font.pixelSize: 12
                        color: root.textSecondary
                        elide: Text.ElideRight
                    }

                    Rectangle {
                        Layout.preferredWidth: 76
                        Layout.preferredHeight: 32
                        radius: 9
                        color: cnlMa.containsMouse ? root.hoverBg : "transparent"
                        border.width: 1
                        border.color: root.borderCol

                        Text {
                            anchors.centerIn: parent
                            text: "Cancel"
                            font.family: root.uiFont
                            font.pixelSize: 12
                            color: root.textSecondary
                        }

                        MouseArea {
                            id: cnlMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.close()
                        }
                    }

                    Rectangle {
                        readonly property bool canSubmit: root.mode === "open"
                            ? root.selectedFilePath.length > 0
                            : fileNameInput.text.trim().length > 0
                        Layout.preferredWidth: 86
                        Layout.preferredHeight: 32
                        radius: 9
                        color: canSubmit
                            ? (okMa.containsMouse ? Qt.lighter(root.accent, 1.08) : root.accent)
                            : root.hoverBg
                        opacity: canSubmit ? 1.0 : 0.55

                        Text {
                            anchors.centerIn: parent
                            text: root.mode === "open" ? "Open" : "Save"
                            font.family: root.uiFont
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                            color: parent.canSubmit ? "#FFFFFF" : root.textSecondary
                        }

                        MouseArea {
                            id: okMa
                            anchors.fill: parent
                            enabled: parent.canSubmit
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.confirmChoice()
                        }
                    }
                }
            }
        }
    }
}
