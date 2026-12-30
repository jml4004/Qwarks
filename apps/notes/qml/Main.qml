import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ApplicationWindow {
    id: win
    width: 1120
    height: 700
    minimumWidth: 820
    minimumHeight: 540
    visible: true
    title: notesBackend.currentTitle.length > 0 ? (notesBackend.currentTitle + " — Qwarks Notes") : "Qwarks Notes"
    color: darkMode ? "#13161C" : "#F3F5F8"

    property bool darkMode: false
    property int viewMode: 1 // 0=Write, 1=Split, 2=Preview
    property bool addingFolder: false
    property bool syncingEditor: false

    readonly property color bgMain: darkMode ? "#13161C" : "#F3F5F8"
    readonly property color bgPanel: darkMode ? "#1B2029" : "#FFFFFF"
    readonly property color bgSidebar: darkMode ? "#161A22" : "#F8FAFC"
    readonly property color bgCard: darkMode ? "#232936" : "#F1F5F9"
    readonly property color borderCol: darkMode ? "#2C3444" : "#E2E8F0"
    readonly property color textPrimary: darkMode ? "#F1F5F9" : "#0F172A"
    readonly property color textSecondary: darkMode ? "#94A3B8" : "#64748B"
    readonly property color accent: darkMode ? "#2697FF" : "#0081FF"
    readonly property color danger: "#EF4444"

    onClosing: {
        notesBackend.flushSave()
        Qt.quit()
    }

    Shortcut {
        sequence: "Ctrl+Q"
        onActivated: {
            notesBackend.flushSave()
            Qt.quit()
        }
    }

    Shortcut {
        sequence: "Ctrl+N"
        onActivated: notesBackend.createNote()
    }

    Shortcut {
        sequence: "Ctrl+S"
        onActivated: notesBackend.flushSave()
    }

    function insertMarkdown(prefix, suffix) {
        if (!editorArea.visible) return
        var start = editorArea.selectionStart
        var end = editorArea.selectionEnd
        var sel = editorArea.selectedText
        editorArea.remove(start, end)
        editorArea.insert(start, prefix + sel + suffix)
        editorArea.cursorPosition = start + prefix.length + sel.length
        editorArea.forceActiveFocus()
    }

    Connections {
        target: notesBackend
        function onCurrentNoteChanged() {
            win.syncingEditor = true
            titleField.text = notesBackend.currentTitle
            editorArea.text = notesBackend.currentContent
            win.syncingEditor = false
        }
    }

    Component.onCompleted: {
        win.syncingEditor = true
        titleField.text = notesBackend.currentTitle
        editorArea.text = notesBackend.currentContent
        win.syncingEditor = false
        console.log("qwarks-notes ready: root=" + notesBackend.rootDirectory + " notes=" + notesBackend.notes.length)
    }

    RowLayout {
        anchors.fill: parent
        spacing: 0

        // ── Pane 1: Folders Sidebar ─────────────────────────────────────────
        Rectangle {
            Layout.preferredWidth: 205
            Layout.fillHeight: true
            color: win.bgSidebar

            Rectangle { anchors.right: parent.right; width: 1; height: parent.height; color: win.borderCol }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 14
                spacing: 12

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    Rectangle {
                        width: 30; height: 30; radius: 8; color: win.accent
                        Text { anchors.centerIn: parent; text: "✎"; color: "#FFFFFF"; font.pixelSize: 15; font.bold: true }
                    }
                    Text {
                        text: "Notes"
                        color: win.textPrimary
                        font.pixelSize: 16
                        font.weight: Font.DemiBold
                        Layout.fillWidth: true
                    }
                    Rectangle {
                        width: 28; height: 28; radius: 8
                        color: themeMa.containsMouse ? win.bgCard : "transparent"
                        border.color: win.borderCol; border.width: 1
                        Text { anchors.centerIn: parent; text: win.darkMode ? "☀" : "☾"; color: win.textPrimary; font.pixelSize: 12 }
                        MouseArea { id: themeMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.darkMode = !win.darkMode }
                    }
                }

                ListView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 4
                    clip: true
                    model: notesBackend.folders

                    delegate: Rectangle {
                        required property var modelData
                        readonly property bool selected: notesBackend.selectedFolder === modelData.name
                        width: ListView.view.width
                        height: 36
                        radius: 9
                        color: selected
                               ? (win.darkMode ? "#1E3A5F" : "#EBF5FF")
                               : (fldMa.containsMouse ? win.bgCard : "transparent")

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            spacing: 8

                            Text {
                                text: modelData.name === "Pinned" ? "★" : (modelData.isVirtual ? "▤" : "▸")
                                color: selected ? win.accent : (modelData.name === "Pinned" ? "#F59E0B" : win.textSecondary)
                                font.pixelSize: 12
                            }
                            Text {
                                text: modelData.name
                                color: selected ? win.accent : win.textPrimary
                                font.pixelSize: 13
                                font.weight: selected ? Font.DemiBold : Font.Normal
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                            Text {
                                text: modelData.count
                                color: win.textSecondary
                                font.pixelSize: 11
                            }
                        }

                        MouseArea {
                            id: fldMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: notesBackend.selectFolder(modelData.name)
                        }
                    }
                }

                // Inline new folder box
                Rectangle {
                    visible: win.addingFolder
                    Layout.fillWidth: true
                    height: 34
                    radius: 8
                    color: win.bgPanel
                    border.color: win.accent
                    border.width: 1

                    TextInput {
                        id: newFolderInput
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        verticalAlignment: TextInput.AlignVCenter
                        color: win.textPrimary
                        font.pixelSize: 12
                        onAccepted: {
                            if (text.trim().length > 0) {
                                notesBackend.createFolder(text.trim())
                            }
                            text = ""
                            win.addingFolder = false
                        }
                        Text {
                            anchors.fill: parent
                            verticalAlignment: Text.AlignVCenter
                            text: "Folder name + Enter"
                            color: win.textSecondary
                            visible: newFolderInput.text.length === 0
                            font.pixelSize: 11
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    height: 34
                    radius: 9
                    color: addFldMa.containsMouse ? win.bgCard : "transparent"
                    border.color: win.borderCol
                    border.width: 1
                    Text {
                        anchors.centerIn: parent
                        text: "+ New Folder"
                        color: win.textPrimary
                        font.pixelSize: 12
                        font.weight: Font.Medium
                    }
                    MouseArea {
                        id: addFldMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            win.addingFolder = !win.addingFolder
                            if (win.addingFolder) newFolderInput.forceActiveFocus()
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    height: 32
                    radius: 9
                    color: openDirMa.containsMouse ? win.bgCard : "transparent"
                    Text {
                        anchors.centerIn: parent
                        text: "Open Notes Folder"
                        color: win.textSecondary
                        font.pixelSize: 11
                    }
                    MouseArea {
                        id: openDirMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: notesBackend.openNotesFolder()
                    }
                }
            }
        }

        // ── Pane 2: Note List ───────────────────────────────────────────────
        Rectangle {
            Layout.preferredWidth: 265
            Layout.fillHeight: true
            color: win.bgPanel

            Rectangle { anchors.right: parent.right; width: 1; height: parent.height; color: win.borderCol }

            ColumnLayout {
                anchors.fill: parent
                spacing: 0

                // Search & New Note header
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.margins: 12
                    spacing: 8

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Rectangle {
                            Layout.fillWidth: true
                            height: 34
                            radius: 9
                            color: win.bgCard
                            border.color: win.borderCol
                            border.width: 1

                            TextInput {
                                id: searchInput
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                verticalAlignment: TextInput.AlignVCenter
                                color: win.textPrimary
                                font.pixelSize: 12
                                clip: true
                                onTextChanged: notesBackend.setSearchQuery(text)
                                Text {
                                    anchors.fill: parent
                                    verticalAlignment: Text.AlignVCenter
                                    text: "Search notes..."
                                    color: win.textSecondary
                                    visible: searchInput.text.length === 0
                                    font.pixelSize: 12
                                }
                            }
                        }

                        Rectangle {
                            width: 34
                            height: 34
                            radius: 9
                            color: win.accent
                            Text {
                                anchors.centerIn: parent
                                text: "+"
                                color: "#FFFFFF"
                                font.pixelSize: 18
                                font.bold: true
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: notesBackend.createNote()
                            }
                        }
                    }
                }

                Rectangle { Layout.fillWidth: true; height: 1; color: win.borderCol }

                ListView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    spacing: 6
                    topMargin: 10
                    bottomMargin: 10
                    leftMargin: 10
                    rightMargin: 10
                    model: notesBackend.notes

                    delegate: Rectangle {
                        required property var modelData
                        readonly property bool active: notesBackend.selectedNotePath === modelData.path
                        width: ListView.view.width - 20
                        height: 86
                        radius: 11
                        color: active
                               ? (win.darkMode ? "#1E3A5F" : "#EBF5FF")
                               : (noteMa.containsMouse ? win.bgCard : "transparent")
                        border.width: active ? 1.5 : 1
                        border.color: active ? win.accent : win.borderCol

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 10
                            spacing: 4

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 5
                                Text {
                                    visible: modelData.pinned
                                    text: "★"
                                    color: "#F59E0B"
                                    font.pixelSize: 12
                                }
                                Text {
                                    text: modelData.title
                                    color: win.textPrimary
                                    font.pixelSize: 13
                                    font.weight: Font.DemiBold
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                            }

                            Text {
                                text: modelData.excerpt
                                color: win.textSecondary
                                font.pixelSize: 11
                                elide: Text.ElideRight
                                maximumLineCount: 1
                                Layout.fillWidth: true
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                Text {
                                    text: modelData.folder
                                    color: win.accent
                                    font.pixelSize: 10
                                    font.weight: Font.Medium
                                }
                                Item { Layout.fillWidth: true }
                                Text {
                                    text: modelData.modifiedText
                                    color: win.textSecondary
                                    font.pixelSize: 10
                                }
                            }
                        }

                        MouseArea {
                            id: noteMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: notesBackend.selectNote(modelData.path)
                        }
                    }

                    Text {
                        anchors.centerIn: parent
                        visible: notesBackend.notes.length === 0
                        text: "No notes found"
                        color: win.textSecondary
                        font.pixelSize: 13
                    }
                }
            }
        }

        // ── Pane 3: Markdown Editor & Live Preview ──────────────────────────
        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 0

            // Formatting & View Mode Toolbar
            Rectangle {
                Layout.fillWidth: true
                height: 50
                color: win.bgPanel

                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: win.borderCol }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 14
                    anchors.rightMargin: 14
                    spacing: 6

                    Repeater {
                        model: [
                            { lbl: "H1", pre: "# ", suf: "" },
                            { lbl: "H2", pre: "## ", suf: "" },
                            { lbl: "B", pre: "**", suf: "**" },
                            { lbl: "I", pre: "*", suf: "*" },
                            { lbl: "</>", pre: "`", suf: "`" },
                            { lbl: "• List", pre: "- ", suf: "" },
                            { lbl: "☑ Task", pre: "- [ ] ", suf: "" }
                        ]
                        delegate: Rectangle {
                            required property var modelData
                            height: 28
                            radius: 7
                            implicitWidth: fmtLbl.implicitWidth + 16
                            color: fmtMa.containsMouse ? win.bgCard : "transparent"
                            border.color: win.borderCol
                            border.width: 1

                            Text {
                                id: fmtLbl
                                anchors.centerIn: parent
                                text: modelData.lbl
                                color: win.textPrimary
                                font.pixelSize: 11
                                font.weight: Font.Medium
                            }
                            MouseArea {
                                id: fmtMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: win.insertMarkdown(modelData.pre, modelData.suf)
                            }
                        }
                    }

                    Item { Layout.fillWidth: true }

                    // View mode switcher
                    Rectangle {
                        height: 30
                        radius: 8
                        color: win.bgCard
                        border.color: win.borderCol
                        border.width: 1
                        implicitWidth: modeRow.implicitWidth + 6

                        RowLayout {
                            id: modeRow
                            anchors.centerIn: parent
                            spacing: 2
                            Repeater {
                                model: ["Write", "Split", "Preview"]
                                delegate: Rectangle {
                                    required property int index
                                    required property string modelData
                                    readonly property bool active: win.viewMode === index
                                    height: 24
                                    radius: 6
                                    implicitWidth: vmTxt.implicitWidth + 16
                                    color: active ? win.accent : "transparent"
                                    Text {
                                        id: vmTxt
                                        anchors.centerIn: parent
                                        text: modelData
                                        color: active ? "#FFFFFF" : win.textSecondary
                                        font.pixelSize: 11
                                        font.weight: Font.Medium
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: win.viewMode = index
                                    }
                                }
                            }
                        }
                    }

                    // Pin button
                    Rectangle {
                        width: 30; height: 30; radius: 8
                        visible: notesBackend.selectedNotePath.length > 0
                        color: pinMa.containsMouse ? win.bgCard : "transparent"
                        border.color: win.borderCol; border.width: 1
                        Text {
                            anchors.centerIn: parent
                            text: "★"
                            color: notesBackend.currentPinned ? "#F59E0B" : win.textSecondary
                            font.pixelSize: 14
                        }
                        MouseArea {
                            id: pinMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: notesBackend.togglePin(notesBackend.selectedRelPath)
                        }
                    }

                    // Delete button
                    Rectangle {
                        width: 30; height: 30; radius: 8
                        visible: notesBackend.selectedNotePath.length > 0
                        color: delNoteMa.containsMouse ? win.bgCard : "transparent"
                        border.color: win.danger; border.width: 1
                        Text {
                            anchors.centerIn: parent
                            text: "✕"
                            color: win.danger
                            font.pixelSize: 12
                        }
                        MouseArea {
                            id: delNoteMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: notesBackend.deleteNote(notesBackend.selectedNotePath)
                        }
                    }
                }
            }

            // Title input bar
            Rectangle {
                Layout.fillWidth: true
                height: 52
                visible: notesBackend.selectedNotePath.length > 0
                color: win.bgMain

                TextInput {
                    id: titleField
                    anchors.fill: parent
                    anchors.leftMargin: 22
                    anchors.rightMargin: 22
                    verticalAlignment: TextInput.AlignVCenter
                    color: win.textPrimary
                    font.pixelSize: 22
                    font.weight: Font.Bold
                    selectByMouse: true
                    onEditingFinished: notesBackend.renameCurrentNote(text)
                }

                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: win.borderCol }
            }

            // Editor / Split / Preview content area
            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                visible: notesBackend.selectedNotePath.length > 0
                spacing: 0

                // Raw Markdown Editor
                ScrollView {
                    visible: win.viewMode === 0 || win.viewMode === 1
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true

                    TextArea {
                        id: editorArea
                        wrapMode: TextArea.Wrap
                        color: win.textPrimary
                        font.pixelSize: 14
                        font.family: "monospace"
                        leftPadding: 22
                        rightPadding: 22
                        topPadding: 18
                        bottomPadding: 24
                        selectByMouse: true
                        background: Rectangle { color: win.bgMain }
                        onTextChanged: {
                            if (!win.syncingEditor) {
                                notesBackend.updateContent(text)
                            }
                        }
                    }
                }

                Rectangle {
                    visible: win.viewMode === 1
                    Layout.fillHeight: true
                    width: 1
                    color: win.borderCol
                }

                // Live Markdown Preview
                ScrollView {
                    id: previewScroll
                    visible: win.viewMode === 1 || win.viewMode === 2
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    contentWidth: availableWidth
                    background: Rectangle { color: win.bgPanel }

                    Item {
                        width: previewScroll.availableWidth
                        implicitHeight: previewText.implicitHeight + 48

                        Text {
                            id: previewText
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.margins: 22
                            text: editorArea.text
                            textFormat: Text.MarkdownText
                            wrapMode: Text.WordWrap
                            color: win.textPrimary
                            font.pixelSize: 14
                            lineHeight: 1.45
                        }
                    }
                }
            }

            // Empty placeholder when no note selected
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true
                visible: notesBackend.selectedNotePath.length === 0

                ColumnLayout {
                    anchors.centerIn: parent
                    spacing: 10
                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: "Select a note or create a new one"
                        color: win.textSecondary
                        font.pixelSize: 15
                    }
                    Rectangle {
                        Layout.alignment: Qt.AlignHCenter
                        height: 36
                        radius: 9
                        implicitWidth: 120
                        color: win.accent
                        Text { anchors.centerIn: parent; text: "+ New Note"; color: "#FFFFFF"; font.pixelSize: 13; font.weight: Font.Medium }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: notesBackend.createNote() }
                    }
                }
            }

            // Status bar
            Rectangle {
                Layout.fillWidth: true
                height: 28
                color: win.bgSidebar
                Rectangle { anchors.top: parent.top; width: parent.width; height: 1; color: win.borderCol }
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 16
                    anchors.rightMargin: 16
                    spacing: 14
                    Text {
                        text: notesBackend.currentFolder.length > 0 ? ("Folder: " + notesBackend.currentFolder) : "Qwarks Notes"
                        color: win.textSecondary
                        font.pixelSize: 11
                    }
                    Text {
                        text: notesBackend.wordCount + " words · " + notesBackend.charCount + " chars"
                        color: win.textSecondary
                        font.pixelSize: 11
                    }
                    Item { Layout.fillWidth: true }
                    Text {
                        text: notesBackend.saveStatus
                        color: notesBackend.saveStatus === "Saved" ? "#10B981" : win.accent
                        font.pixelSize: 11
                        font.weight: Font.Medium
                    }
                }
            }
        }
    }
}
