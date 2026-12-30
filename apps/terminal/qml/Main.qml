import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Qwarks.Terminal

ApplicationWindow {
    id: win

    visible: true
    width: 960
    height: 620
    minimumWidth: 520
    minimumHeight: 340
    title: activeTabTitle.length > 0 ? (activeTabTitle + " — Qwarks Terminal") : "Qwarks Terminal"
    color: chromeBg

    property string colorScheme: "midnight" // "midnight" | "aurora" | "light"
    property int fontSize: 13
    property int activeTabIndex: 0
    property int nextTabId: 1
    property bool searchOpen: false
    property string activeTabTitle: "bash"

    // Palette synchronized with TerminalView color schemes
    readonly property bool isLight: colorScheme === "light"
    readonly property color accent: isLight ? "#0081FF" : "#2697FF"
    readonly property color accentSoft: isLight ? "#220081FF" : "#332697FF"
    readonly property color chromeBg: isLight ? "#EBF0F8" : (colorScheme === "aurora" ? "#161926" : "#121B2E")
    readonly property color termBg: isLight ? "#F7F9FD" : (colorScheme === "aurora" ? "#11131C" : "#0E1525")
    readonly property color tabActiveBg: termBg
    readonly property color hoverBg: isLight ? "#140F172A" : "#22FFFFFF"
    readonly property color borderCol: isLight ? "#180F172A" : "#24FFFFFF"
    readonly property color textPrimary: isLight ? "#141B29" : "#F1F5FC"
    readonly property color textSecondary: isLight ? "#55627A" : "#93A3BE"
    readonly property string fontFamily: "Inter"

    onClosing: Qt.quit()

    ListModel {
        id: tabsModel
    }

    function activeTerminal() {
        if (activeTabIndex < 0 || activeTabIndex >= termRepeater.count) {
            return null
        }
        return termRepeater.itemAt(activeTabIndex)
    }

    function focusActiveTerminal() {
        const term = activeTerminal()
        if (term && !searchOpen) {
            term.forceActiveFocus()
        }
    }

    function syncActiveTitle() {
        const term = activeTerminal()
        activeTabTitle = term ? term.title : "bash"
    }

    function openNewTab(startDir) {
        let dir = startDir || ""
        if (dir.length === 0) {
            const cur = activeTerminal()
            dir = cur ? cur.currentProcessCwd() : InitialWorkingDir
        }
        const id = nextTabId++
        tabsModel.append({ tabId: id, title: "bash", startDir: dir })
        activeTabIndex = tabsModel.count - 1
        Qt.callLater(focusActiveTerminal)
    }

    function closeTab(idx) {
        if (idx < 0 || idx >= tabsModel.count) return
        tabsModel.remove(idx)
        if (tabsModel.count === 0) {
            Qt.quit()
            return
        }
        if (activeTabIndex >= tabsModel.count) {
            activeTabIndex = tabsModel.count - 1
        }
        Qt.callLater(function() {
            syncActiveTitle()
            focusActiveTerminal()
        })
    }

    function cycleScheme() {
        if (colorScheme === "midnight") colorScheme = "aurora"
        else if (colorScheme === "aurora") colorScheme = "light"
        else colorScheme = "midnight"
    }

    function schemeLabel() {
        if (colorScheme === "aurora") return "Aurora"
        if (colorScheme === "light") return "Light"
        return "Midnight"
    }

    Component.onCompleted: {
        openNewTab(InitialWorkingDir)
        console.info("Qwarks Terminal ready:", width + "x" + height, "cwd=" + InitialWorkingDir)
    }

    onActiveChanged: {
        if (active) {
            Qt.callLater(focusActiveTerminal)
        }
    }

    onActiveTabIndexChanged: {
        syncActiveTitle()
        if (searchOpen) {
            const term = activeTerminal()
            if (term) term.searchQuery = searchInput.text
        }
        Qt.callLater(focusActiveTerminal)
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        // 1. Unified Deepin-Style Tab & Action Header Bar
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 44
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

                // Qwarks Terminal emblem
                Rectangle {
                    Layout.preferredWidth: 26
                    Layout.preferredHeight: 26
                    radius: 8
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: "#38ACFF" }
                        GradientStop { position: 1.0; color: "#0073F0" }
                    }

                    Text {
                        anchors.centerIn: parent
                        text: ">_"
                        font.family: "monospace"
                        font.pixelSize: 11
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

                                readonly property bool active: index === win.activeTabIndex

                                Layout.preferredHeight: 32
                                Layout.preferredWidth: Math.min(200, Math.max(118, tabTitleText.implicitWidth + 52))
                                Layout.alignment: Qt.AlignVCenter
                                radius: 10
                                color: active
                                    ? win.tabActiveBg
                                    : (tabMa.containsMouse ? win.hoverBg : "transparent")
                                border.width: active ? 1 : 0
                                border.color: win.borderCol

                                Behavior on color { ColorAnimation { duration: 110 } }

                                // Subtle cerulean top accent strip on active tab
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
                                            win.closeTab(index)
                                        } else {
                                            win.activeTabIndex = index
                                        }
                                    }
                                }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 12
                                    anchors.rightMargin: 8
                                    spacing: 6

                                    Text {
                                        id: tabTitleText
                                        Layout.fillWidth: true
                                        text: title
                                        font.family: win.fontFamily
                                        font.pixelSize: 12
                                        font.weight: active ? Font.DemiBold : Font.Normal
                                        color: active ? win.textPrimary : win.textSecondary
                                        elide: Text.ElideRight
                                    }

                                    Rectangle {
                                        Layout.preferredWidth: 18
                                        Layout.preferredHeight: 18
                                        radius: 9
                                        color: closeTabMa.containsMouse ? win.hoverBg : "transparent"

                                        Text {
                                            anchors.centerIn: parent
                                            text: "✕"
                                            font.pixelSize: 9
                                            color: closeTabMa.containsMouse ? win.textPrimary : win.textSecondary
                                        }

                                        MouseArea {
                                            id: closeTabMa
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: win.closeTab(index)
                                        }
                                    }
                                }
                            }
                        }

                        // New Tab "+" Button
                        Rectangle {
                            Layout.preferredWidth: 28
                            Layout.preferredHeight: 28
                            Layout.alignment: Qt.AlignVCenter
                            radius: 9
                            color: newTabMa.containsMouse ? win.hoverBg : "transparent"

                            Text {
                                anchors.centerIn: parent
                                text: "+"
                                font.pixelSize: 17
                                color: win.textSecondary
                            }

                            MouseArea {
                                id: newTabMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: win.openNewTab("")
                            }
                        }
                    }
                }

                // Right-side Quick Tools: Search, Zoom, Color Scheme
                Rectangle {
                    Layout.preferredWidth: 28
                    Layout.preferredHeight: 28
                    radius: 8
                    color: win.searchOpen
                        ? win.accentSoft
                        : (findBtnMa.containsMouse ? win.hoverBg : "transparent")

                    Text {
                        anchors.centerIn: parent
                        text: "⌕"
                        font.pixelSize: 15
                        color: win.searchOpen ? win.accent : win.textSecondary
                    }

                    MouseArea {
                        id: findBtnMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            win.searchOpen = !win.searchOpen
                            if (win.searchOpen) {
                                searchInput.forceActiveFocus()
                                searchInput.selectAll()
                            } else {
                                searchInput.text = ""
                                win.focusActiveTerminal()
                            }
                        }
                    }
                }

                // Compact Zoom Pill
                Rectangle {
                    Layout.preferredHeight: 28
                    Layout.preferredWidth: zoomRow.implicitWidth + 12
                    radius: 8
                    color: win.hoverBg

                    RowLayout {
                        id: zoomRow
                        anchors.centerIn: parent
                        spacing: 6

                        Text {
                            text: "−"
                            font.pixelSize: 13
                            color: win.textSecondary
                            MouseArea {
                                anchors.fill: parent
                                anchors.margins: -4
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    win.fontSize = Math.max(9, win.fontSize - 1)
                                    win.focusActiveTerminal()
                                }
                            }
                        }

                        Text {
                            text: win.fontSize + "px"
                            font.family: win.fontFamily
                            font.pixelSize: 11
                            font.weight: Font.Medium
                            color: win.textPrimary
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    win.fontSize = 13
                                    win.focusActiveTerminal()
                                }
                            }
                        }

                        Text {
                            text: "+"
                            font.pixelSize: 13
                            color: win.textSecondary
                            MouseArea {
                                anchors.fill: parent
                                anchors.margins: -4
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    win.fontSize = Math.min(28, win.fontSize + 1)
                                    win.focusActiveTerminal()
                                }
                            }
                        }
                    }
                }

                // Theme Scheme Cycle Pill
                Rectangle {
                    Layout.preferredHeight: 28
                    Layout.preferredWidth: schemeLbl.implicitWidth + 18
                    radius: 8
                    color: schemeMa.containsMouse ? win.accentSoft : win.hoverBg
                    border.width: 1
                    border.color: win.borderCol

                    Text {
                        id: schemeLbl
                        anchors.centerIn: parent
                        text: win.schemeLabel()
                        font.family: win.fontFamily
                        font.pixelSize: 11
                        font.weight: Font.Medium
                        color: win.textPrimary
                    }

                    MouseArea {
                        id: schemeMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            win.cycleScheme()
                            win.focusActiveTerminal()
                        }
                    }
                }
            }
        }

        // 2. Collapsible Inline Search Bar (Ctrl+Shift+F)
        Rectangle {
            visible: win.searchOpen
            Layout.fillWidth: true
            Layout.preferredHeight: 40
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
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                spacing: 10

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 28
                    radius: 8
                    color: win.termBg
                    border.width: 1
                    border.color: searchInput.activeFocus ? win.accent : win.borderCol

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        spacing: 6

                        Text {
                            text: "⌕"
                            font.pixelSize: 13
                            color: win.textSecondary
                        }

                        Item {
                            Layout.fillWidth: true
                            Layout.fillHeight: true

                            Text {
                                visible: searchInput.text.length === 0
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Search terminal output..."
                                font.family: win.fontFamily
                                font.pixelSize: 12
                                color: win.textSecondary
                                opacity: 0.7
                            }

                            TextInput {
                                id: searchInput
                                anchors.fill: parent
                                verticalAlignment: TextInput.AlignVCenter
                                font.family: win.fontFamily
                                font.pixelSize: 12
                                color: win.textPrimary
                                selectionColor: win.accent
                                selectedTextColor: "#FFFFFF"
                                clip: true

                                onTextChanged: {
                                    const term = win.activeTerminal()
                                    if (term) term.searchQuery = text
                                }
                                Keys.onEscapePressed: {
                                    text = ""
                                    win.searchOpen = false
                                    win.focusActiveTerminal()
                                }
                            }
                        }
                    }
                }

                Text {
                    readonly property var t: win.activeTerminal()
                    text: (t && searchInput.text.length > 0)
                        ? (t.searchMatchCount + (t.searchMatchCount === 1 ? " match" : " matches"))
                        : ""
                    font.family: win.fontFamily
                    font.pixelSize: 11
                    color: win.textSecondary
                }

                Text {
                    text: "✕"
                    font.pixelSize: 12
                    color: win.textSecondary
                    MouseArea {
                        anchors.fill: parent
                        anchors.margins: -4
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            searchInput.text = ""
                            win.searchOpen = false
                            win.focusActiveTerminal()
                        }
                    }
                }
            }
        }

        // 3. Terminal Canvas Container
        Item {
            id: terminalContainer
            Layout.fillWidth: true
            Layout.fillHeight: true

            Repeater {
                id: termRepeater
                model: tabsModel

                delegate: TerminalView {
                    id: termItem
                    required property int index
                    required property string startDir

                    anchors.fill: parent
                    visible: index === win.activeTabIndex
                    focus: index === win.activeTabIndex && !win.searchOpen
                    fontSize: win.fontSize
                    colorScheme: win.colorScheme

                    Component.onCompleted: {
                        startShell(startDir)
                        if (index === win.activeTabIndex) {
                            forceActiveFocus()
                        }
                    }

                    onTitleChanged: {
                        if (index >= 0 && index < tabsModel.count) {
                            tabsModel.setProperty(index, "title", title)
                        }
                        if (index === win.activeTabIndex) {
                            win.activeTabTitle = title
                        }
                    }

                    onProcessExited: win.closeTab(index)

                    onContextMenuRequested: function(mx, my) {
                        termContextMenu.popup(mx, my)
                    }
                }
            }

            // Subtle Scrollbar Thumb on Right Edge
            Rectangle {
                readonly property var t: win.activeTerminal()
                visible: t && t.maxScrollOffset > 0
                anchors.right: parent.right
                anchors.rightMargin: 3
                width: 5
                radius: 2.5
                color: win.isLight ? "#44141B29" : "#44FFFFFF"
                height: {
                    if (!t || t.maxScrollOffset <= 0) return 24
                    const ratio = 30.0 / (t.maxScrollOffset + 30.0)
                    return Math.max(28, parent.height * ratio)
                }
                y: {
                    if (!t || t.maxScrollOffset <= 0) return 0
                    const frac = 1.0 - (t.scrollOffset / t.maxScrollOffset)
                    return frac * (parent.height - height)
                }
            }

            // "Jump to Bottom" Floating Pill when Scrolled Up
            Rectangle {
                readonly property var t: win.activeTerminal()
                visible: t && t.scrollOffset > 0
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 16
                height: 30
                width: jumpLbl.implicitWidth + 24
                radius: 15
                color: win.accent
                z: 20

                Text {
                    id: jumpLbl
                    anchors.centerIn: parent
                    text: "↓ Jump to bottom"
                    font.family: win.fontFamily
                    font.pixelSize: 11
                    font.weight: Font.DemiBold
                    color: "#FFFFFF"
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        const term = win.activeTerminal()
                        if (term) {
                            term.scrollToBottom()
                            term.forceActiveFocus()
                        }
                    }
                }
            }
        }
    }

    // Right-Click Context Menu
    Menu {
        id: termContextMenu
        MenuItem {
            text: "Copy (Ctrl+Shift+C)"
            enabled: { const t = win.activeTerminal(); return t ? t.hasSelection : false }
            onTriggered: { const t = win.activeTerminal(); if (t) t.copySelection() }
        }
        MenuItem {
            text: "Paste (Ctrl+Shift+V)"
            onTriggered: { const t = win.activeTerminal(); if (t) t.pasteClipboard() }
        }
        MenuItem {
            text: "Select All"
            onTriggered: { const t = win.activeTerminal(); if (t) t.selectAll() }
        }
        MenuSeparator {}
        MenuItem {
            text: "Find... (Ctrl+Shift+F)"
            onTriggered: {
                win.searchOpen = true
                searchInput.forceActiveFocus()
                searchInput.selectAll()
            }
        }
        MenuItem {
            text: "Clear Scrollback"
            onTriggered: { const t = win.activeTerminal(); if (t) t.clearScrollback() }
        }
        MenuSeparator {}
        MenuItem {
            text: "New Tab (Ctrl+Shift+T)"
            onTriggered: win.openNewTab("")
        }
        MenuItem {
            text: "Close Tab (Ctrl+Shift+W)"
            onTriggered: win.closeTab(win.activeTabIndex)
        }
    }

    // Window & Tab Shortcuts (Ctrl+Shift+... so shell Ctrl+C/D/R/W stay untouched)
    Shortcut { sequence: "Ctrl+Shift+T"; onActivated: win.openNewTab("") }
    Shortcut { sequence: "Ctrl+Shift+W"; onActivated: win.closeTab(win.activeTabIndex) }
    Shortcut {
        sequence: "Ctrl+Tab"
        onActivated: if (tabsModel.count > 1) win.activeTabIndex = (win.activeTabIndex + 1) % tabsModel.count
    }
    Shortcut {
        sequence: "Ctrl+Shift+Tab"
        onActivated: if (tabsModel.count > 1) win.activeTabIndex = (win.activeTabIndex - 1 + tabsModel.count) % tabsModel.count
    }
    Shortcut {
        sequence: "Ctrl+Shift+F"
        onActivated: {
            win.searchOpen = !win.searchOpen
            if (win.searchOpen) {
                searchInput.forceActiveFocus()
                searchInput.selectAll()
            } else {
                searchInput.text = ""
                win.focusActiveTerminal()
            }
        }
    }
    Shortcut { sequences: ["Ctrl++", "Ctrl+="]; onActivated: win.fontSize = Math.min(28, win.fontSize + 1) }
    Shortcut { sequence: "Ctrl+-"; onActivated: win.fontSize = Math.max(9, win.fontSize - 1) }
    Shortcut { sequence: "Ctrl+0"; onActivated: win.fontSize = 13 }
    Shortcut { sequence: "Ctrl+Shift+Q"; onActivated: Qt.quit() }
}
