import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ApplicationWindow {
    id: win

    visible: true
    width: 1080
    height: 700
    minimumWidth: 640
    minimumHeight: 420
    title: {
        const t = activeTabData()
        if (!t) return "Qwarks Editor"
        return (t.modified ? "● " : "") + t.title + " — Qwarks Editor"
    }
    color: editorBg

    property bool darkMode: true
    property int fontSize: 14
    property bool wordWrap: false
    property int activeTabIndex: 0
    property int nextTabId: 1

    // Find & Replace state
    property bool findOpen: false
    property bool replaceOpen: false
    property bool caseSensitive: false
    property var findPositions: []
    property int currentMatchIndex: -1

    // Unsaved changes confirmation modal state
    property int pendingCloseTabIndex: -1
    property bool pendingQuitAfterClose: false

    // Save-As pending index
    property int pendingSaveAsIndex: -1

    // Toast notification state
    property string toastText: ""
    property bool toastError: false

    // Qwarks Light / Dark Palette
    readonly property color accent: darkMode ? "#2697FF" : "#0081FF"
    readonly property color accentSoft: darkMode ? "#362697FF" : "#220081FF"
    readonly property color danger: "#F04E4E"
    readonly property color chromeBg: darkMode ? "#121B2E" : "#EBF0F8"
    readonly property color editorBg: darkMode ? "#0F1626" : "#FFFFFF"
    readonly property color gutterBg: darkMode ? "#11192B" : "#F5F7FB"
    readonly property color activeLineBg: darkMode ? "#1A2697FF" : "#120081FF"
    readonly property color hoverBg: darkMode ? "#22FFFFFF" : "#120F172A"
    readonly property color borderCol: darkMode ? "#24FFFFFF" : "#180F172A"
    readonly property color textPrimary: darkMode ? "#EEF3FC" : "#141B29"
    readonly property color textSecondary: darkMode ? "#8E9FB9" : "#56637A"
    readonly property string uiFont: "Inter"

    ListModel {
        id: tabsModel
    }

    function activeTabData() {
        if (activeTabIndex < 0 || activeTabIndex >= tabsModel.count) return null
        return tabsModel.get(activeTabIndex)
    }

    function activeEditorItem() {
        if (activeTabIndex < 0 || activeTabIndex >= editorRepeater.count) return null
        return editorRepeater.itemAt(activeTabIndex)
    }

    function showToast(msg, isErr) {
        toastText = msg
        toastError = !!isErr
        toastTimer.restart()
    }

    function focusActiveEditor() {
        const item = activeEditorItem()
        if (item && !findOpen && pendingCloseTabIndex < 0 && !filePicker.visible) {
            item.focusInput()
        }
    }

    function currentTabDirectory() {
        const t = activeTabData()
        if (t && t.filePath.length > 0) {
            return EditorBackend.parentDir(t.filePath)
        }
        return EditorBackend.currentWorkingDir()
    }

    function openFilePicker() {
        filePicker.openPicker(currentTabDirectory())
    }

    function openNewTab(filePath) {
        const path = filePath || ""
        // Reuse existing tab if file is already open
        if (path.length > 0) {
            for (let i = 0; i < tabsModel.count; i++) {
                if (tabsModel.get(i).filePath === path) {
                    activeTabIndex = i
                    Qt.callLater(focusActiveEditor)
                    return
                }
            }
        }

        let content = ""
        if (path.length > 0) {
            content = EditorBackend.readFile(path)
            if (EditorBackend.lastError().length > 0) {
                showToast("Could not open: " + EditorBackend.lastError(), true)
                return
            }
        }

        const lang = EditorBackend.detectLanguage(path)
        const title = EditorBackend.fileName(path)
        tabsModel.append({
            tabId: nextTabId++,
            filePath: path,
            title: title,
            language: lang,
            initialText: content,
            modified: false,
            cursorLine: 1,
            cursorCol: 1,
            lineCount: Math.max(1, content.split("\n").length),
            charCount: content.length
        })
        activeTabIndex = tabsModel.count - 1
        Qt.callLater(focusActiveEditor)
    }

    function saveTab(idx) {
        if (idx < 0 || idx >= tabsModel.count) return false
        const tab = tabsModel.get(idx)
        const item = editorRepeater.itemAt(idx)
        if (!item) return false

        if (tab.filePath.length === 0) {
            saveTabAs(idx)
            return false
        }

        if (!EditorBackend.writeFile(tab.filePath, item.textContent())) {
            showToast("Save failed: " + EditorBackend.lastError(), true)
            return false
        }
        tabsModel.setProperty(idx, "modified", false)
        showToast("Saved " + tab.title, false)
        return true
    }

    function saveTabAs(idx) {
        if (idx < 0 || idx >= tabsModel.count) return
        pendingSaveAsIndex = idx
        const tab = tabsModel.get(idx)
        const dir = tab.filePath.length > 0 ? EditorBackend.parentDir(tab.filePath) : currentTabDirectory()
        filePicker.openSavePicker(dir, tab.title)
    }

    function requestCloseTab(idx, quitAfter) {
        if (idx < 0 || idx >= tabsModel.count) return
        const tab = tabsModel.get(idx)
        if (tab.modified) {
            activeTabIndex = idx
            pendingCloseTabIndex = idx
            pendingQuitAfterClose = !!quitAfter
            return
        }
        forceCloseTab(idx, quitAfter)
    }

    function forceCloseTab(idx, quitAfter) {
        if (idx < 0 || idx >= tabsModel.count) return
        tabsModel.remove(idx)
        pendingCloseTabIndex = -1

        if (quitAfter) {
            // Check remaining unsaved tabs
            for (let i = 0; i < tabsModel.count; i++) {
                if (tabsModel.get(i).modified) {
                    requestCloseTab(i, true)
                    return
                }
            }
            Qt.quit()
            return
        }

        if (tabsModel.count === 0) {
            openNewTab("")
        } else if (activeTabIndex >= tabsModel.count) {
            activeTabIndex = tabsModel.count - 1
        }
        Qt.callLater(focusActiveEditor)
    }

    function requestQuit() {
        for (let i = 0; i < tabsModel.count; i++) {
            if (tabsModel.get(i).modified) {
                requestCloseTab(i, true)
                return
            }
        }
        Qt.quit()
    }

    function cycleActiveLanguage() {
        const tab = activeTabData()
        if (!tab) return
        const langs = EditorBackend.languages
        const idx = langs.indexOf(tab.language)
        const nextLang = langs[(idx + 1) % langs.length]
        tabsModel.setProperty(activeTabIndex, "language", nextLang)
        const item = activeEditorItem()
        if (item) item.refreshHighlighting()
        showToast("Syntax: " + nextLang, false)
    }

    function refreshSearch(jumpToFirst) {
        const item = activeEditorItem()
        if (!item || findInput.text.length === 0) {
            findPositions = []
            currentMatchIndex = -1
            return
        }
        findPositions = EditorBackend.findMatches(item.textContent(), findInput.text, caseSensitive)
        if (findPositions.length === 0) {
            currentMatchIndex = -1
        } else if (jumpToFirst || currentMatchIndex < 0 || currentMatchIndex >= findPositions.length) {
            currentMatchIndex = 0
            item.selectRange(findPositions[0], findPositions[0] + findInput.text.length)
        }
    }

    function jumpMatch(delta) {
        const item = activeEditorItem()
        if (!item) return
        if (findPositions.length === 0) {
            refreshSearch(true)
            return
        }
        currentMatchIndex = (currentMatchIndex + delta + findPositions.length) % findPositions.length
        const pos = findPositions[currentMatchIndex]
        item.selectRange(pos, pos + findInput.text.length)
    }

    function replaceCurrent() {
        const item = activeEditorItem()
        if (!item || findInput.text.length === 0) return
        if (currentMatchIndex < 0 || currentMatchIndex >= findPositions.length) {
            refreshSearch(true)
            return
        }
        const pos = findPositions[currentMatchIndex]
        item.replaceRange(pos, pos + findInput.text.length, replaceInput.text)
        refreshSearch(true)
    }

    function replaceAllMatches() {
        const item = activeEditorItem()
        if (!item || findInput.text.length === 0) return
        const matches = EditorBackend.findMatches(item.textContent(), findInput.text, caseSensitive)
        if (matches.length === 0) {
            showToast("No matches found", true)
            return
        }
        let text = item.textContent()
        const qLen = findInput.text.length
        for (let i = matches.length - 1; i >= 0; i--) {
            const p = matches[i]
            text = text.slice(0, p) + replaceInput.text + text.slice(p + qLen)
        }
        item.setTextContent(text)
        refreshSearch(false)
        showToast("Replaced " + matches.length + (matches.length === 1 ? " occurrence" : " occurrences"), false)
    }

    onClosing: function(close) {
        for (let i = 0; i < tabsModel.count; i++) {
            if (tabsModel.get(i).modified) {
                close.accepted = false
                requestCloseTab(i, true)
                return
            }
        }
        Qt.quit()
    }

    onDarkModeChanged: {
        for (let i = 0; i < editorRepeater.count; i++) {
            const item = editorRepeater.itemAt(i)
            if (item) item.refreshHighlighting()
        }
    }

    onActiveTabIndexChanged: {
        if (findOpen) refreshSearch(false)
        Qt.callLater(focusActiveEditor)
    }

    Component.onCompleted: {
        if (EditorBackend.initialFiles.length > 0) {
            for (let i = 0; i < EditorBackend.initialFiles.length; i++) {
                openNewTab(EditorBackend.initialFiles[i])
            }
            activeTabIndex = 0
        } else {
            openNewTab("")
        }
        console.info("Qwarks Editor ready:", width + "x" + height, "tabs=" + tabsModel.count)
    }

    Timer {
        id: toastTimer
        interval: 2400
        onTriggered: win.toastText = ""
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        // 1. Unified Multi-Tab Header Toolbar
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 46
            color: win.chromeBg

            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: 1
                color: win.borderCol
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                spacing: 6

                // Qwarks Editor emblem
                Rectangle {
                    Layout.preferredWidth: 28
                    Layout.preferredHeight: 28
                    radius: 8
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: "#38ACFF" }
                        GradientStop { position: 1.0; color: "#0073F0" }
                    }

                    Text {
                        anchors.centerIn: parent
                        text: "✎"
                        font.pixelSize: 14
                        font.weight: Font.Bold
                        color: "#FFFFFF"
                    }
                }

                // Tab Strip
                Flickable {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    contentWidth: tabRow.implicitWidth
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    RowLayout {
                        id: tabRow
                        height: parent.height
                        spacing: 4

                        Repeater {
                            model: tabsModel

                            delegate: Rectangle {
                                required property int index
                                required property string title
                                required property bool modified

                                readonly property bool active: index === win.activeTabIndex

                                Layout.preferredHeight: 33
                                Layout.preferredWidth: Math.min(210, Math.max(116, tabLbl.implicitWidth + 56))
                                Layout.alignment: Qt.AlignVCenter
                                radius: 10
                                color: active
                                    ? win.editorBg
                                    : (tabMa.containsMouse ? win.hoverBg : "transparent")
                                border.width: active ? 1 : 0
                                border.color: win.borderCol

                                Behavior on color { ColorAnimation { duration: 110 } }

                                Rectangle {
                                    visible: active
                                    anchors.top: parent.top
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    width: Math.min(parent.width - 24, 48)
                                    height: 2
                                    radius: 1
                                    color: win.accent
                                }

                                MouseArea {
                                    id: tabMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: function(mouse) {
                                        if (mouse.button === Qt.MiddleButton) {
                                            win.requestCloseTab(index, false)
                                        } else {
                                            win.activeTabIndex = index
                                        }
                                    }
                                }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 11
                                    anchors.rightMargin: 8
                                    spacing: 6

                                    Rectangle {
                                        visible: modified
                                        Layout.preferredWidth: 7
                                        Layout.preferredHeight: 7
                                        radius: 3.5
                                        color: win.accent
                                    }

                                    Text {
                                        id: tabLbl
                                        Layout.fillWidth: true
                                        text: title
                                        font.family: win.uiFont
                                        font.pixelSize: 12
                                        font.weight: active ? Font.DemiBold : Font.Normal
                                        color: active ? win.textPrimary : win.textSecondary
                                        elide: Text.ElideRight
                                    }

                                    Rectangle {
                                        Layout.preferredWidth: 18
                                        Layout.preferredHeight: 18
                                        radius: 9
                                        color: closeMa.containsMouse ? win.hoverBg : "transparent"

                                        Text {
                                            anchors.centerIn: parent
                                            text: "✕"
                                            font.pixelSize: 9
                                            color: closeMa.containsMouse ? win.textPrimary : win.textSecondary
                                        }

                                        MouseArea {
                                            id: closeMa
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: win.requestCloseTab(index, false)
                                        }
                                    }
                                }
                            }
                        }

                        // "+" New Tab Button
                        Rectangle {
                            Layout.preferredWidth: 28
                            Layout.preferredHeight: 28
                            Layout.alignment: Qt.AlignVCenter
                            radius: 9
                            color: addTabMa.containsMouse ? win.hoverBg : "transparent"

                            Text {
                                anchors.centerIn: parent
                                text: "+"
                                font.pixelSize: 17
                                color: win.textSecondary
                            }

                            MouseArea {
                                id: addTabMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: win.openNewTab("")
                            }
                        }
                    }
                }

                // Action Buttons: + New, Open, Save, Save As, Find, Wrap, Theme
                Rectangle {
                    Layout.preferredHeight: 30
                    Layout.preferredWidth: newBtnLbl.implicitWidth + 18
                    radius: 8
                    color: newBtnMa.containsMouse ? win.accentSoft : "transparent"
                    border.width: 1
                    border.color: win.borderCol

                    Text {
                        id: newBtnLbl
                        anchors.centerIn: parent
                        text: "+ New"
                        font.family: win.uiFont
                        font.pixelSize: 11
                        font.weight: Font.Medium
                        color: win.accent
                    }

                    MouseArea {
                        id: newBtnMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: win.openNewTab("")
                    }
                }

                Rectangle {
                    Layout.preferredHeight: 30
                    Layout.preferredWidth: openLbl.implicitWidth + 18
                    radius: 8
                    color: openBtnMa.containsMouse ? win.hoverBg : "transparent"
                    border.width: 1
                    border.color: win.borderCol

                    Text {
                        id: openLbl
                        anchors.centerIn: parent
                        text: "Open"
                        font.family: win.uiFont
                        font.pixelSize: 11
                        font.weight: Font.Medium
                        color: win.textPrimary
                    }

                    MouseArea {
                        id: openBtnMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: win.openFilePicker()
                    }
                }

                Rectangle {
                    readonly property bool isDirty: {
                        const t = win.activeTabData()
                        return t ? t.modified : false
                    }
                    Layout.preferredHeight: 30
                    Layout.preferredWidth: saveLbl.implicitWidth + 20
                    radius: 8
                    color: isDirty
                        ? (saveBtnMa.containsMouse ? Qt.lighter(win.accent, 1.08) : win.accent)
                        : (saveBtnMa.containsMouse ? win.hoverBg : "transparent")
                    border.width: isDirty ? 0 : 1
                    border.color: win.borderCol

                    Text {
                        id: saveLbl
                        anchors.centerIn: parent
                        text: "Save"
                        font.family: win.uiFont
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                        color: parent.isDirty ? "#FFFFFF" : win.textPrimary
                    }

                    MouseArea {
                        id: saveBtnMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: win.saveTab(win.activeTabIndex)
                    }
                }

                Rectangle {
                    Layout.preferredHeight: 30
                    Layout.preferredWidth: saveAsLbl.implicitWidth + 16
                    radius: 8
                    color: saveAsMa.containsMouse ? win.hoverBg : "transparent"
                    border.width: 1
                    border.color: win.borderCol

                    Text {
                        id: saveAsLbl
                        anchors.centerIn: parent
                        text: "Save As"
                        font.family: win.uiFont
                        font.pixelSize: 11
                        font.weight: Font.Medium
                        color: win.textSecondary
                    }

                    MouseArea {
                        id: saveAsMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: win.saveTabAs(win.activeTabIndex)
                    }
                }

                Rectangle {
                    Layout.preferredWidth: 30
                    Layout.preferredHeight: 30
                    radius: 8
                    color: win.findOpen
                        ? win.accentSoft
                        : (findBtnMa.containsMouse ? win.hoverBg : "transparent")

                    Text {
                        anchors.centerIn: parent
                        text: "⌕"
                        font.pixelSize: 15
                        color: win.findOpen ? win.accent : win.textSecondary
                    }

                    MouseArea {
                        id: findBtnMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            win.findOpen = !win.findOpen
                            if (win.findOpen) {
                                findInput.forceActiveFocus()
                                findInput.selectAll()
                            } else {
                                win.focusActiveEditor()
                            }
                        }
                    }
                }

                Rectangle {
                    Layout.preferredHeight: 30
                    Layout.preferredWidth: wrapLbl.implicitWidth + 14
                    radius: 8
                    color: win.wordWrap
                        ? win.accentSoft
                        : (wrapMa.containsMouse ? win.hoverBg : "transparent")

                    Text {
                        id: wrapLbl
                        anchors.centerIn: parent
                        text: "Wrap"
                        font.family: win.uiFont
                        font.pixelSize: 11
                        font.weight: win.wordWrap ? Font.DemiBold : Font.Normal
                        color: win.wordWrap ? win.accent : win.textSecondary
                    }

                    MouseArea {
                        id: wrapMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            win.wordWrap = !win.wordWrap
                            win.focusActiveEditor()
                        }
                    }
                }

                Rectangle {
                    Layout.preferredWidth: 30
                    Layout.preferredHeight: 30
                    radius: 8
                    color: themeMa.containsMouse ? win.hoverBg : "transparent"
                    border.width: 1
                    border.color: win.borderCol

                    Text {
                        anchors.centerIn: parent
                        text: win.darkMode ? "☀" : "☾"
                        font.pixelSize: 13
                        color: win.textPrimary
                    }

                    MouseArea {
                        id: themeMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            win.darkMode = !win.darkMode
                            win.focusActiveEditor()
                        }
                    }
                }
            }
        }

        // 2. Collapsible Find & Replace Bar (Ctrl+F / Ctrl+H)
        Rectangle {
            visible: win.findOpen
            Layout.fillWidth: true
            Layout.preferredHeight: win.replaceOpen ? 76 : 42
            color: win.chromeBg

            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: 1
                color: win.borderCol
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                anchors.topMargin: 6
                anchors.bottomMargin: 6
                spacing: 6

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Rectangle {
                        Layout.preferredWidth: 260
                        Layout.preferredHeight: 28
                        radius: 8
                        color: win.editorBg
                        border.width: 1
                        border.color: findInput.activeFocus ? win.accent : win.borderCol

                        Item {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10

                            Text {
                                visible: findInput.text.length === 0
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Find in file..."
                                font.family: win.uiFont
                                font.pixelSize: 12
                                color: win.textSecondary
                                opacity: 0.7
                            }

                            TextInput {
                                id: findInput
                                anchors.fill: parent
                                verticalAlignment: TextInput.AlignVCenter
                                font.family: win.uiFont
                                font.pixelSize: 12
                                color: win.textPrimary
                                selectionColor: win.accent
                                selectedTextColor: "#FFFFFF"
                                clip: true
                                onTextChanged: win.refreshSearch(true)
                                Keys.onReturnPressed: function(ev) {
                                    win.jumpMatch((ev.modifiers & Qt.ShiftModifier) ? -1 : 1)
                                }
                                Keys.onEnterPressed: win.jumpMatch(1)
                                Keys.onEscapePressed: {
                                    win.findOpen = false
                                    win.focusActiveEditor()
                                }
                            }
                        }
                    }

                    Text {
                        text: findInput.text.length === 0 ? ""
                            : (win.findPositions.length === 0 ? "No results"
                               : ((win.currentMatchIndex + 1) + " / " + win.findPositions.length))
                        font.family: win.uiFont
                        font.pixelSize: 11
                        color: win.findPositions.length === 0 && findInput.text.length > 0 ? win.danger : win.textSecondary
                        Layout.preferredWidth: 64
                    }

                    // Prev / Next / Case Sensitive / Toggle Replace
                    Repeater {
                        model: [
                            { label: "↑", action: "prev", active: false },
                            { label: "↓", action: "next", active: false },
                            { label: "Aa", action: "case", active: win.caseSensitive },
                            { label: "Replace", action: "replaceToggle", active: win.replaceOpen }
                        ]

                        delegate: Rectangle {
                            required property var modelData
                            Layout.preferredHeight: 26
                            Layout.preferredWidth: Math.max(28, btnTxt.implicitWidth + 14)
                            radius: 7
                            color: modelData.active
                                ? win.accentSoft
                                : (fBtnMa.containsMouse ? win.hoverBg : "transparent")
                            border.width: 1
                            border.color: modelData.active ? win.accent : win.borderCol

                            Text {
                                id: btnTxt
                                anchors.centerIn: parent
                                text: modelData.label
                                font.family: win.uiFont
                                font.pixelSize: 11
                                font.weight: modelData.active ? Font.DemiBold : Font.Normal
                                color: modelData.active ? win.accent : win.textPrimary
                            }

                            MouseArea {
                                id: fBtnMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (modelData.action === "prev") win.jumpMatch(-1)
                                    else if (modelData.action === "next") win.jumpMatch(1)
                                    else if (modelData.action === "case") {
                                        win.caseSensitive = !win.caseSensitive
                                        win.refreshSearch(true)
                                    } else {
                                        win.replaceOpen = !win.replaceOpen
                                    }
                                }
                            }
                        }
                    }

                    Item { Layout.fillWidth: true }

                    Text {
                        text: "✕"
                        font.pixelSize: 12
                        color: win.textSecondary
                        MouseArea {
                            anchors.fill: parent
                            anchors.margins: -4
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                win.findOpen = false
                                win.focusActiveEditor()
                            }
                        }
                    }
                }

                // Replace Row
                RowLayout {
                    visible: win.replaceOpen
                    Layout.fillWidth: true
                    spacing: 8

                    Rectangle {
                        Layout.preferredWidth: 260
                        Layout.preferredHeight: 28
                        radius: 8
                        color: win.editorBg
                        border.width: 1
                        border.color: replaceInput.activeFocus ? win.accent : win.borderCol

                        Item {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10

                            Text {
                                visible: replaceInput.text.length === 0
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Replace with..."
                                font.family: win.uiFont
                                font.pixelSize: 12
                                color: win.textSecondary
                                opacity: 0.7
                            }

                            TextInput {
                                id: replaceInput
                                anchors.fill: parent
                                verticalAlignment: TextInput.AlignVCenter
                                font.family: win.uiFont
                                font.pixelSize: 12
                                color: win.textPrimary
                                selectionColor: win.accent
                                selectedTextColor: "#FFFFFF"
                                clip: true
                                Keys.onReturnPressed: win.replaceCurrent()
                                Keys.onEscapePressed: {
                                    win.findOpen = false
                                    win.focusActiveEditor()
                                }
                            }
                        }
                    }

                    Rectangle {
                        Layout.preferredHeight: 26
                        Layout.preferredWidth: 68
                        radius: 7
                        color: repOneMa.containsMouse ? win.hoverBg : "transparent"
                        border.width: 1
                        border.color: win.borderCol

                        Text {
                            anchors.centerIn: parent
                            text: "Replace"
                            font.family: win.uiFont
                            font.pixelSize: 11
                            color: win.textPrimary
                        }

                        MouseArea {
                            id: repOneMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: win.replaceCurrent()
                        }
                    }

                    Rectangle {
                        Layout.preferredHeight: 26
                        Layout.preferredWidth: 82
                        radius: 7
                        color: repAllMa.containsMouse ? Qt.lighter(win.accent, 1.08) : win.accent

                        Text {
                            anchors.centerIn: parent
                            text: "Replace All"
                            font.family: win.uiFont
                            font.pixelSize: 11
                            font.weight: Font.DemiBold
                            color: "#FFFFFF"
                        }

                        MouseArea {
                            id: repAllMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: win.replaceAllMatches()
                        }
                    }

                    Item { Layout.fillWidth: true }
                }
            }
        }

        // 3. Multi-Tab Editor Area
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            Repeater {
                id: editorRepeater
                model: tabsModel

                delegate: Item {
                    id: tabPage
                    required property int index
                    required property string initialText
                    required property string language

                    anchors.fill: parent
                    visible: index === win.activeTabIndex

                    property bool initialized: false
                    property string gutterNumbersText: "1"

                    function textContent() { return editor.text }
                    function setTextContent(t) { editor.text = t }
                    function focusInput() { editor.forceActiveFocus() }
                    function selectRange(startPos, endPos) {
                        editor.forceActiveFocus()
                        editor.select(startPos, endPos)
                    }
                    function replaceRange(startPos, endPos, replacement) {
                        editor.remove(startPos, endPos)
                        editor.insert(startPos, replacement)
                        editor.select(startPos, startPos + replacement.length)
                    }
                    function refreshHighlighting() {
                        EditorBackend.configureHighlighter(editor.textDocument, tabPage.language, win.darkMode)
                    }

                    function updateMetrics() {
                        const lines = Math.max(1, editor.lineCount)
                        // Compute cursor line & column cleanly from text up to cursorPosition
                        const before = editor.text.slice(0, editor.cursorPosition)
                        const lastNl = before.lastIndexOf("\n")
                        const curLine = (before.match(/\n/g) || []).length + 1
                        const curCol = (lastNl < 0 ? before.length : (before.length - lastNl - 1)) + 1

                        if (index >= 0 && index < tabsModel.count) {
                            tabsModel.setProperty(index, "cursorLine", curLine)
                            tabsModel.setProperty(index, "cursorCol", curCol)
                            tabsModel.setProperty(index, "lineCount", lines)
                            tabsModel.setProperty(index, "charCount", editor.text.length)
                        }

                        // Rebuild gutter number string only when logical line count changes
                        const logicalLines = (editor.text.match(/\n/g) || []).length + 1
                        if (logicalLines !== prevLogicalLines) {
                            prevLogicalLines = logicalLines
                            let nums = ""
                            for (let i = 1; i <= logicalLines; i++) {
                                nums += (i > 1 ? "\n" : "") + i
                            }
                            gutterNumbersText = nums
                        }
                    }

                    property int prevLogicalLines: 0

                    Component.onCompleted: {
                        editor.text = initialText
                        refreshHighlighting()
                        updateMetrics()
                        initialized = true
                        if (index === win.activeTabIndex) {
                            editor.forceActiveFocus()
                        }
                    }

                    RowLayout {
                        anchors.fill: parent
                        spacing: 0

                        // Synchronized Line-Number Gutter
                        Rectangle {
                            Layout.preferredWidth: 52
                            Layout.fillHeight: true
                            color: win.gutterBg
                            clip: true

                            Rectangle {
                                anchors.top: parent.top
                                anchors.bottom: parent.bottom
                                anchors.right: parent.right
                                width: 1
                                color: win.borderCol
                            }

                            // Active line accent indicator in gutter
                            Rectangle {
                                x: 0
                                y: editor.cursorRectangle.y - flick.contentY
                                width: 3
                                height: Math.max(16, editor.cursorRectangle.height)
                                color: win.accent
                                visible: !win.wordWrap
                            }

                            Text {
                                id: gutterText
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.rightMargin: 10
                                y: editor.topPadding - flick.contentY
                                horizontalAlignment: Text.AlignRight
                                textFormat: Text.PlainText
                                text: tabPage.gutterNumbersText
                                font.family: EditorBackend.defaultMonoFont
                                font.pixelSize: win.fontSize
                                color: win.textSecondary
                                opacity: 0.72
                                visible: !win.wordWrap
                            }
                        }

                        // Main Scrollable Syntax-Highlighted Code Area
                        Flickable {
                            id: flick
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds
                            contentWidth: win.wordWrap ? width : Math.max(width, editor.implicitWidth + 32)
                            contentHeight: Math.max(height, editor.implicitHeight + 48)
                            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
                            ScrollBar.horizontal: ScrollBar { policy: win.wordWrap ? ScrollBar.AlwaysOff : ScrollBar.AsNeeded }

                            // Subtle Active Line Highlight behind editor
                            Rectangle {
                                x: 0
                                y: editor.cursorRectangle.y
                                width: flick.contentWidth
                                height: Math.max(18, editor.cursorRectangle.height)
                                color: win.activeLineBg
                                visible: editor.activeFocus
                            }

                            TextArea {
                                id: editor
                                width: win.wordWrap ? flick.width : Math.max(flick.width, implicitWidth + 32)
                                height: Math.max(flick.height, implicitHeight + 48)
                                topPadding: 12
                                bottomPadding: 24
                                leftPadding: 14
                                rightPadding: 16
                                font.family: EditorBackend.defaultMonoFont
                                font.pixelSize: win.fontSize
                                color: win.textPrimary
                                selectionColor: win.accentSoft
                                selectedTextColor: win.textPrimary
                                selectByMouse: true
                                wrapMode: win.wordWrap ? TextEdit.Wrap : TextEdit.NoWrap
                                persistentSelection: true
                                background: Item {}

                                onTextChanged: {
                                    tabPage.updateMetrics()
                                    if (tabPage.initialized && index >= 0 && index < tabsModel.count) {
                                        if (!tabsModel.get(index).modified) {
                                            tabsModel.setProperty(index, "modified", true)
                                        }
                                    }
                                }

                                onCursorPositionChanged: {
                                    tabPage.updateMetrics()
                                    // Keep cursor cleanly in view inside Flickable
                                    const r = cursorRectangle
                                    if (r.y < flick.contentY + 24) {
                                        flick.contentY = Math.max(0, r.y - 24)
                                    } else if (r.y + r.height > flick.contentY + flick.height - 24) {
                                        flick.contentY = Math.min(Math.max(0, flick.contentHeight - flick.height),
                                                                  r.y + r.height - flick.height + 24)
                                    }
                                    if (!win.wordWrap) {
                                        if (r.x < flick.contentX + 20) {
                                            flick.contentX = Math.max(0, r.x - 20)
                                        } else if (r.x + 20 > flick.contentX + flick.width) {
                                            flick.contentX = Math.min(Math.max(0, flick.contentWidth - flick.width),
                                                                      r.x - flick.width + 40)
                                        }
                                    }
                                }

                                // Smart 4-space Tab + Auto-indent on Enter
                                Keys.onTabPressed: function(event) {
                                    insert(cursorPosition, "    ")
                                    event.accepted = true
                                }

                                Keys.onReturnPressed: function(event) {
                                    const before = text.slice(0, cursorPosition)
                                    const lastNl = before.lastIndexOf("\n")
                                    const lineStart = lastNl + 1
                                    const curLineStr = before.slice(lineStart)
                                    const match = curLineStr.match(/^(\s+)/)
                                    const indent = match ? match[1] : ""
                                    insert(cursorPosition, "\n" + indent)
                                    event.accepted = true
                                }
                            }
                        }
                    }
                }
            }
        }

        // 4. Bottom Status Bar
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 30
            color: win.chromeBg

            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                height: 1
                color: win.borderCol
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 14
                anchors.rightMargin: 14
                spacing: 14

                readonly property var cur: win.activeTabData()

                Text {
                    Layout.fillWidth: true
                    text: {
                        const c = parent.cur
                        if (!c) return ""
                        return c.filePath.length > 0 ? c.filePath : "New unsaved file"
                    }
                    font.family: win.uiFont
                    font.pixelSize: 11
                    color: win.textSecondary
                    elide: Text.ElideMiddle
                }

                Text {
                    text: parent.cur ? ("Ln " + parent.cur.cursorLine + ", Col " + parent.cur.cursorCol) : ""
                    font.family: win.uiFont
                    font.pixelSize: 11
                    color: win.textSecondary
                }

                Text {
                    text: parent.cur ? (parent.cur.lineCount + " lines · " + parent.cur.charCount + " chars") : ""
                    font.family: win.uiFont
                    font.pixelSize: 11
                    color: win.textSecondary
                }

                Text {
                    text: win.fontSize + "px"
                    font.family: win.uiFont
                    font.pixelSize: 11
                    color: win.textSecondary
                }

                Text {
                    text: "UTF-8"
                    font.family: win.uiFont
                    font.pixelSize: 11
                    color: win.textSecondary
                }

                // Clickable Language Syntax Mode Pill
                Rectangle {
                    Layout.preferredHeight: 20
                    Layout.preferredWidth: langLbl.implicitWidth + 14
                    radius: 6
                    color: langMa.containsMouse ? win.accentSoft : "transparent"

                    Text {
                        id: langLbl
                        anchors.centerIn: parent
                        text: parent.parent.cur ? parent.parent.cur.language : "Plain Text"
                        font.family: win.uiFont
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                        color: win.accent
                    }

                    MouseArea {
                        id: langMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: win.cycleActiveLanguage()
                    }
                }
            }
        }
    }

    // Unsaved Changes Confirmation Modal
    Item {
        anchors.fill: parent
        visible: win.pendingCloseTabIndex >= 0
        z: 90

        Rectangle {
            anchors.fill: parent
            color: win.darkMode ? "#70000000" : "#400A1526"
            MouseArea { anchors.fill: parent; onClicked: win.pendingCloseTabIndex = -1 }
        }

        Rectangle {
            anchors.centerIn: parent
            width: 390
            height: 168
            radius: 20
            color: win.chromeBg
            border.width: 1
            border.color: win.borderCol

            MouseArea { anchors.fill: parent }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 22
                spacing: 12

                Text {
                    text: "Unsaved Changes"
                    font.family: win.uiFont
                    font.pixelSize: 16
                    font.weight: Font.DemiBold
                    color: win.textPrimary
                }

                Text {
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    text: {
                        if (win.pendingCloseTabIndex < 0 || win.pendingCloseTabIndex >= tabsModel.count) return ""
                        return "Save changes to \"" + tabsModel.get(win.pendingCloseTabIndex).title + "\" before closing?"
                    }
                    font.family: win.uiFont
                    font.pixelSize: 13
                    color: win.textSecondary
                }

                Item { Layout.fillHeight: true }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Rectangle {
                        Layout.preferredHeight: 32
                        Layout.preferredWidth: 82
                        radius: 10
                        color: discMa.containsMouse ? win.danger : "transparent"
                        border.width: 1
                        border.color: discMa.containsMouse ? win.danger : win.borderCol

                        Text {
                            anchors.centerIn: parent
                            text: "Discard"
                            font.family: win.uiFont
                            font.pixelSize: 12
                            font.weight: Font.Medium
                            color: discMa.containsMouse ? "#FFFFFF" : win.danger
                        }

                        MouseArea {
                            id: discMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: win.forceCloseTab(win.pendingCloseTabIndex, win.pendingQuitAfterClose)
                        }
                    }

                    Item { Layout.fillWidth: true }

                    Rectangle {
                        Layout.preferredHeight: 32
                        Layout.preferredWidth: 76
                        radius: 10
                        color: cnlMa.containsMouse ? win.hoverBg : "transparent"
                        border.width: 1
                        border.color: win.borderCol

                        Text {
                            anchors.centerIn: parent
                            text: "Cancel"
                            font.family: win.uiFont
                            font.pixelSize: 12
                            color: win.textSecondary
                        }

                        MouseArea {
                            id: cnlMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                win.pendingCloseTabIndex = -1
                                win.pendingQuitAfterClose = false
                            }
                        }
                    }

                    Rectangle {
                        Layout.preferredHeight: 32
                        Layout.preferredWidth: 82
                        radius: 10
                        color: svMa.containsMouse ? Qt.lighter(win.accent, 1.08) : win.accent

                        Text {
                            anchors.centerIn: parent
                            text: "Save"
                            font.family: win.uiFont
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                            color: "#FFFFFF"
                        }

                        MouseArea {
                            id: svMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                const idx = win.pendingCloseTabIndex
                                const quitAfter = win.pendingQuitAfterClose
                                if (win.saveTab(idx)) {
                                    win.forceCloseTab(idx, quitAfter)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // In-App Safe File Picker Modal (Open & Save As — no portal/Wayland dialog crash risk)
    FilePickerModal {
        id: filePicker
        darkMode: win.darkMode

        onFileChosen: function(localPath) {
            if (filePicker.mode === "open") {
                win.openNewTab(localPath)
            } else {
                const idx = win.pendingSaveAsIndex >= 0 ? win.pendingSaveAsIndex : win.activeTabIndex
                win.pendingSaveAsIndex = -1
                if (idx < 0 || idx >= tabsModel.count) return
                const item = editorRepeater.itemAt(idx)
                if (!item) return

                if (!EditorBackend.writeFile(localPath, item.textContent())) {
                    win.showToast("Save failed: " + EditorBackend.lastError(), true)
                    return
                }

                const newLang = EditorBackend.detectLanguage(localPath)
                tabsModel.setProperty(idx, "filePath", localPath)
                tabsModel.setProperty(idx, "title", EditorBackend.fileName(localPath))
                tabsModel.setProperty(idx, "language", newLang)
                tabsModel.setProperty(idx, "modified", false)
                item.refreshHighlighting()
                win.showToast("Saved " + EditorBackend.fileName(localPath), false)

                if (win.pendingCloseTabIndex === idx) {
                    win.forceCloseTab(idx, win.pendingQuitAfterClose)
                } else {
                    win.focusActiveEditor()
                }
            }
        }

        onCancelled: {
            win.pendingSaveAsIndex = -1
            win.focusActiveEditor()
        }
    }

    // Bottom-Center Status Toast
    Rectangle {
        visible: win.toastText.length > 0
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 44
        height: 34
        width: toastLbl.implicitWidth + 28
        radius: 17
        color: win.toastError ? win.danger : (win.darkMode ? "#E61E2940" : "#E6141B29")
        z: 95

        Text {
            id: toastLbl
            anchors.centerIn: parent
            text: win.toastText
            font.family: win.uiFont
            font.pixelSize: 12
            font.weight: Font.Medium
            color: "#FFFFFF"
        }
    }

    // Keyboard Shortcuts
    Shortcut { sequence: "Ctrl+N"; onActivated: win.openNewTab("") }
    Shortcut { sequence: "Ctrl+O"; onActivated: win.openFilePicker() }
    Shortcut { sequence: "Ctrl+S"; onActivated: win.saveTab(win.activeTabIndex) }
    Shortcut { sequence: "Ctrl+Shift+S"; onActivated: win.saveTabAs(win.activeTabIndex) }
    Shortcut { sequence: "Ctrl+W"; onActivated: win.requestCloseTab(win.activeTabIndex, false) }
    Shortcut {
        sequence: "Ctrl+F"
        onActivated: {
            win.findOpen = true
            win.replaceOpen = false
            findInput.forceActiveFocus()
            findInput.selectAll()
        }
    }
    Shortcut {
        sequence: "Ctrl+H"
        onActivated: {
            win.findOpen = true
            win.replaceOpen = true
            findInput.forceActiveFocus()
            findInput.selectAll()
        }
    }
    Shortcut { sequence: "Alt+Z"; onActivated: win.wordWrap = !win.wordWrap }
    Shortcut { sequences: ["Ctrl++", "Ctrl+="]; onActivated: win.fontSize = Math.min(28, win.fontSize + 1) }
    Shortcut { sequence: "Ctrl+-"; onActivated: win.fontSize = Math.max(10, win.fontSize - 1) }
    Shortcut { sequence: "Ctrl+0"; onActivated: win.fontSize = 14 }
    Shortcut {
        sequence: "Ctrl+Tab"
        onActivated: if (tabsModel.count > 1) win.activeTabIndex = (win.activeTabIndex + 1) % tabsModel.count
    }
    Shortcut { sequence: "Ctrl+Q"; onActivated: win.requestQuit() }
}
