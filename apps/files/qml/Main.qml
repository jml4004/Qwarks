import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ApplicationWindow {
    id: win

    visible: true
    width: 1160
    height: 740
    minimumWidth: 780
    minimumHeight: 500
    title: "Qwarks Files — " + FileModel.currentPath
    color: appTheme.windowBg

    property bool gridViewMode: true
    property bool inspectorOpen: true
    property bool pathEditMode: false

    property string selectedPath: ""
    property string selectedName: ""
    property string selectedSize: ""

    // Inline dialog state: "", "new-folder", "new-file", "rename"
    property string activeDialog: ""
    property string dialogTitle: ""
    property string dialogTargetPath: ""

    property string toastMessage: ""
    property bool toastIsError: false

    onClosing: Qt.quit()

    Component.onCompleted: {
        console.info("Qwarks Files ready:", width + "x" + height, "path=" + FileModel.currentPath)
    }

    Theme {
        id: appTheme
    }

    function clearSelection() {
        selectedPath = ""
        selectedName = ""
        selectedSize = ""
    }

    function selectItem(path, name, sizeDisp) {
        selectedPath = path
        selectedName = name
        selectedSize = sizeDisp
    }

    function openNewFolderDialog() {
        activeDialog = "new-folder"
        dialogTitle = "New Folder"
        dialogTargetPath = ""
        dialogInput.text = "New Folder"
        dialogInput.forceActiveFocus()
        dialogInput.selectAll()
    }

    function openNewFileDialog() {
        activeDialog = "new-file"
        dialogTitle = "New File"
        dialogTargetPath = ""
        dialogInput.text = "untitled.txt"
        dialogInput.forceActiveFocus()
        dialogInput.selectAll()
    }

    function openRenameDialog(path, currentName) {
        if (!path || path.length === 0) return
        activeDialog = "rename"
        dialogTitle = "Rename"
        dialogTargetPath = path
        dialogInput.text = currentName
        dialogInput.forceActiveFocus()
        const dot = currentName.lastIndexOf(".")
        if (dot > 0) {
            dialogInput.select(0, dot)
        } else {
            dialogInput.selectAll()
        }
    }

    function submitDialog() {
        const val = dialogInput.text.trim()
        if (val.length === 0) return

        let ok = false
        if (activeDialog === "new-folder") {
            ok = FileModel.createFolder(val)
        } else if (activeDialog === "new-file") {
            ok = FileModel.createFile(val)
        } else if (activeDialog === "rename") {
            ok = FileModel.renameItem(dialogTargetPath, val)
            if (ok) {
                clearSelection()
            }
        }
        if (ok) {
            activeDialog = ""
        }
    }

    Connections {
        target: FileModel
        function onCurrentPathChanged() {
            win.clearSelection()
            win.pathEditMode = false
        }
        function onStatusToast(message, isError) {
            win.toastMessage = message
            win.toastIsError = isError
            toastTimer.restart()
        }
    }

    Timer {
        id: toastTimer
        interval: 2600
        onTriggered: win.toastMessage = ""
    }

    // Main Split Layout: Sidebar | Workspace (Header + Files + Statusbar) | Inspector
    RowLayout {
        anchors.fill: parent
        spacing: 0

        Sidebar {
            Layout.preferredWidth: 224
            Layout.fillHeight: true
            theme: appTheme
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 0

            // Top Unified Header Bar
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 56
                color: appTheme.windowBg

                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    height: 1
                    color: appTheme.divider
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 14
                    anchors.rightMargin: 14
                    spacing: 8

                    // Back / Forward / Up Navigation Buttons
                    RowLayout {
                        spacing: 4

                        Repeater {
                            model: [
                                { icon: "‹", enabled: FileModel.canGoBack, action: "back" },
                                { icon: "›", enabled: FileModel.canGoForward, action: "forward" },
                                { icon: "↑", enabled: FileModel.canGoUp, action: "up" }
                            ]

                            delegate: Rectangle {
                                required property var modelData
                                Layout.preferredWidth: 32
                                Layout.preferredHeight: 32
                                radius: 10
                                color: modelData.enabled && navMa.containsMouse
                                    ? appTheme.hoverBg
                                    : appTheme.surfaceCard
                                border.width: 1
                                border.color: appTheme.border
                                opacity: modelData.enabled ? 1.0 : 0.42

                                Text {
                                    anchors.centerIn: parent
                                    text: modelData.icon
                                    font.pixelSize: modelData.action === "up" ? 13 : 18
                                    color: appTheme.textPrimary
                                }

                                MouseArea {
                                    id: navMa
                                    anchors.fill: parent
                                    enabled: modelData.enabled
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (modelData.action === "back") FileModel.goBack()
                                        else if (modelData.action === "forward") FileModel.goForward()
                                        else FileModel.goUp()
                                    }
                                }
                            }
                        }
                    }

                    // Breadcrumb Path Bar / Editable Path Input
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 34
                        radius: 11
                        color: appTheme.surfaceCard
                        border.width: win.pathEditMode ? 1.5 : 1
                        border.color: win.pathEditMode ? appTheme.accent : appTheme.border
                        clip: true

                        // Breadcrumb mode
                        RowLayout {
                            visible: !win.pathEditMode
                            anchors.fill: parent
                            anchors.leftMargin: 6
                            anchors.rightMargin: 6
                            spacing: 2

                            Flickable {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                contentWidth: crumbRow.implicitWidth
                                clip: true
                                boundsBehavior: Flickable.StopAtBounds

                                RowLayout {
                                    id: crumbRow
                                    height: parent.height
                                    spacing: 2

                                    Repeater {
                                        model: FileModel.breadcrumbs

                                        delegate: RowLayout {
                                            required property int index
                                            required property var modelData
                                            spacing: 2

                                            Text {
                                                visible: index > 0
                                                text: "›"
                                                font.pixelSize: 13
                                                color: appTheme.textSecondary
                                                opacity: 0.7
                                            }

                                            Rectangle {
                                                Layout.preferredHeight: 24
                                                Layout.preferredWidth: segText.implicitWidth + 14
                                                radius: 7
                                                color: crumbMa.containsMouse ? appTheme.hoverBg : "transparent"

                                                Text {
                                                    id: segText
                                                    anchors.centerIn: parent
                                                    text: modelData.name
                                                    font.family: appTheme.fontFamily
                                                    font.pixelSize: 12
                                                    font.weight: index === FileModel.breadcrumbs.length - 1 ? Font.DemiBold : Font.Normal
                                                    color: index === FileModel.breadcrumbs.length - 1 ? appTheme.textPrimary : appTheme.textSecondary
                                                }

                                                MouseArea {
                                                    id: crumbMa
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: FileModel.navigateTo(modelData.path)
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            // Click to edit raw path
                            Rectangle {
                                Layout.preferredWidth: 24
                                Layout.preferredHeight: 24
                                radius: 7
                                color: editPathMa.containsMouse ? appTheme.hoverBg : "transparent"

                                Text {
                                    anchors.centerIn: parent
                                    text: "✎"
                                    font.pixelSize: 11
                                    color: appTheme.textSecondary
                                }

                                MouseArea {
                                    id: editPathMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        win.pathEditMode = true
                                        pathInput.text = FileModel.currentPath
                                        pathInput.forceActiveFocus()
                                        pathInput.selectAll()
                                    }
                                }
                            }
                        }

                        // Editable path input mode (Ctrl+L)
                        TextInput {
                            id: pathInput
                            visible: win.pathEditMode
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            verticalAlignment: TextInput.AlignVCenter
                            font.family: appTheme.fontFamily
                            font.pixelSize: 12
                            color: appTheme.textPrimary
                            selectionColor: appTheme.accent
                            selectedTextColor: "#FFFFFF"
                            clip: true

                            Keys.onReturnPressed: {
                                FileModel.navigateTo(text)
                                win.pathEditMode = false
                            }
                            Keys.onEnterPressed: {
                                FileModel.navigateTo(text)
                                win.pathEditMode = false
                            }
                            Keys.onEscapePressed: win.pathEditMode = false
                            onActiveFocusChanged: if (!activeFocus) win.pathEditMode = false
                        }
                    }

                    // Search Pill (Ctrl+F)
                    Rectangle {
                        Layout.preferredWidth: 186
                        Layout.preferredHeight: 34
                        radius: 11
                        color: appTheme.surfaceCard
                        border.width: searchInput.activeFocus ? 1.5 : 1
                        border.color: searchInput.activeFocus ? appTheme.accent : appTheme.border

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 8
                            spacing: 6

                            Text {
                                text: "⌕"
                                font.pixelSize: 14
                                color: appTheme.textSecondary
                            }

                            Item {
                                Layout.fillWidth: true
                                Layout.fillHeight: true

                                Text {
                                    visible: searchInput.text.length === 0
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "Filter folder..."
                                    font.family: appTheme.fontFamily
                                    font.pixelSize: 12
                                    color: appTheme.textSecondary
                                    opacity: 0.75
                                }

                                TextInput {
                                    id: searchInput
                                    anchors.fill: parent
                                    verticalAlignment: TextInput.AlignVCenter
                                    font.family: appTheme.fontFamily
                                    font.pixelSize: 12
                                    color: appTheme.textPrimary
                                    selectionColor: appTheme.accent
                                    selectedTextColor: "#FFFFFF"
                                    text: FileModel.searchQuery
                                    clip: true
                                    onTextChanged: FileModel.searchQuery = text
                                    Keys.onEscapePressed: {
                                        text = ""
                                        focus = false
                                    }
                                }
                            }

                            Text {
                                visible: searchInput.text.length > 0
                                text: "✕"
                                font.pixelSize: 10
                                color: appTheme.textSecondary

                                MouseArea {
                                    anchors.fill: parent
                                    anchors.margins: -4
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: searchInput.text = ""
                                }
                            }
                        }
                    }

                    // Grid / List View Switcher
                    Rectangle {
                        Layout.preferredWidth: 66
                        Layout.preferredHeight: 34
                        radius: 11
                        color: appTheme.surfaceCard
                        border.width: 1
                        border.color: appTheme.border

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: 3
                            spacing: 2

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: 8
                                color: win.gridViewMode ? appTheme.accentSoft : "transparent"

                                Text {
                                    anchors.centerIn: parent
                                    text: "⊞"
                                    font.pixelSize: 14
                                    color: win.gridViewMode ? appTheme.accent : appTheme.textSecondary
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: win.gridViewMode = true
                                }
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: 8
                                color: !win.gridViewMode ? appTheme.accentSoft : "transparent"

                                Text {
                                    anchors.centerIn: parent
                                    text: "☰"
                                    font.pixelSize: 12
                                    color: !win.gridViewMode ? appTheme.accent : appTheme.textSecondary
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: win.gridViewMode = false
                                }
                            }
                        }
                    }

                    // New Folder Button
                    Rectangle {
                        Layout.preferredWidth: 34
                        Layout.preferredHeight: 34
                        radius: 11
                        color: newFolderMa.containsMouse ? appTheme.hoverBg : appTheme.surfaceCard
                        border.width: 1
                        border.color: appTheme.border

                        Text {
                            anchors.centerIn: parent
                            text: "+"
                            font.pixelSize: 18
                            font.weight: Font.Medium
                            color: appTheme.accent
                        }

                        MouseArea {
                            id: newFolderMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: win.openNewFolderDialog()
                        }
                    }

                    // Sort Cycle Pill
                    Rectangle {
                        Layout.preferredHeight: 34
                        Layout.preferredWidth: sortBtnText.implicitWidth + 20
                        radius: 11
                        color: sortMa.containsMouse ? appTheme.hoverBg : appTheme.surfaceCard
                        border.width: 1
                        border.color: appTheme.border

                        Text {
                            id: sortBtnText
                            anchors.centerIn: parent
                            text: {
                                const label = FileModel.sortBy === "name" ? "Name"
                                    : (FileModel.sortBy === "modified" ? "Date"
                                    : (FileModel.sortBy === "size" ? "Size" : "Type"))
                                return label + (FileModel.sortAscending ? " ↑" : " ↓")
                            }
                            font.family: appTheme.fontFamily
                            font.pixelSize: 11
                            font.weight: Font.Medium
                            color: appTheme.textPrimary
                        }

                        MouseArea {
                            id: sortMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            onClicked: function(mouse) {
                                if (mouse.button === Qt.RightButton) {
                                    FileModel.sortAscending = !FileModel.sortAscending
                                } else {
                                    const order = ["name", "modified", "size", "type"]
                                    const idx = order.indexOf(FileModel.sortBy)
                                    if (idx >= 0) {
                                        FileModel.sortBy = order[(idx + 1) % order.length]
                                    }
                                }
                            }
                        }
                    }

                    // Inspector Toggle Button
                    Rectangle {
                        Layout.preferredWidth: 34
                        Layout.preferredHeight: 34
                        radius: 11
                        color: win.inspectorOpen ? appTheme.accentSoft : appTheme.surfaceCard
                        border.width: 1
                        border.color: win.inspectorOpen ? appTheme.accent : appTheme.border

                        Text {
                            anchors.centerIn: parent
                            text: "◧"
                            font.pixelSize: 14
                            color: win.inspectorOpen ? appTheme.accent : appTheme.textSecondary
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: win.inspectorOpen = !win.inspectorOpen
                        }
                    }
                }
            }

            // Main File Area (Grid View & List View)
            Item {
                id: fileArea
                Layout.fillWidth: true
                Layout.fillHeight: true

                // Background click to clear selection or open empty-space context menu
                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onClicked: function(mouse) {
                        win.clearSelection()
                        if (mouse.button === Qt.RightButton) {
                            bgContextMenu.popup()
                        }
                    }
                }

                // Empty folder / no match placeholder
                ColumnLayout {
                    visible: FileModel.itemCount === 0
                    anchors.centerIn: parent
                    spacing: 8

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: FileModel.searchQuery.length > 0 ? "⌕" : "📂"
                        font.pixelSize: 38
                        color: appTheme.textSecondary
                        opacity: 0.65
                    }

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: FileModel.searchQuery.length > 0
                            ? ("No matches for \"" + FileModel.searchQuery + "\"")
                            : (FileModel.isTrash ? "Trash is empty" : "This folder is empty")
                        font.family: appTheme.fontFamily
                        font.pixelSize: 14
                        font.weight: Font.Medium
                        color: appTheme.textSecondary
                    }
                }

                // 1. Icon Grid View
                GridView {
                    id: gridView
                    visible: win.gridViewMode && FileModel.itemCount > 0
                    anchors.fill: parent
                    anchors.margins: 14
                    clip: true
                    cellWidth: 118
                    cellHeight: 116
                    model: FileModel
                    ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                    delegate: Item {
                        id: gridCell
                        required property string name
                        required property string filePath
                        required property bool isDir
                        required property bool isHidden
                        required property string sizeDisplay
                        required property string iconName
                        required property bool isImage

                        readonly property bool selected: win.selectedPath === filePath

                        width: gridView.cellWidth
                        height: gridView.cellHeight

                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: 4
                            radius: appTheme.radiusCard
                            color: selected
                                ? appTheme.accentSelected
                                : (cellMa.containsMouse ? appTheme.hoverBg : "transparent")
                            border.width: selected ? 1.5 : 0
                            border.color: appTheme.accent

                            Behavior on color { ColorAnimation { duration: 100 } }

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 8
                                spacing: 6

                                Item {
                                    Layout.alignment: Qt.AlignHCenter
                                    Layout.preferredWidth: 54
                                    Layout.preferredHeight: 54

                                    Image {
                                        anchors.fill: parent
                                        source: gridCell.isImage
                                            ? ("file://" + gridCell.filePath)
                                            : ("image://fileicon/" + gridCell.iconName)
                                        sourceSize: Qt.size(108, 108)
                                        fillMode: Image.PreserveAspectFit
                                        asynchronous: gridCell.isImage
                                        smooth: true
                                        opacity: gridCell.isHidden ? 0.62 : 1.0
                                        scale: cellMa.containsMouse ? 1.05 : 1.0
                                        Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                                    }
                                }

                                Text {
                                    Layout.fillWidth: true
                                    horizontalAlignment: Text.AlignHCenter
                                    text: gridCell.name
                                    font.family: appTheme.fontFamily
                                    font.pixelSize: 12
                                    font.weight: selected ? Font.DemiBold : Font.Normal
                                    color: selected ? appTheme.accent : appTheme.textPrimary
                                    opacity: gridCell.isHidden ? 0.72 : 1.0
                                    elide: Text.ElideMiddle
                                    maximumLineCount: 2
                                    wrapMode: Text.WrapAnywhere
                                }
                            }

                            MouseArea {
                                id: cellMa
                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                cursorShape: Qt.PointingHandCursor
                                onClicked: function(mouse) {
                                    win.selectItem(gridCell.filePath, gridCell.name, gridCell.sizeDisplay)
                                    if (mouse.button === Qt.RightButton) {
                                        itemContextMenu.popup()
                                    }
                                }
                                onDoubleClicked: FileModel.openItem(gridCell.filePath)
                            }
                        }
                    }
                }

                // 2. Detailed List View
                ColumnLayout {
                    visible: !win.gridViewMode && FileModel.itemCount > 0
                    anchors.fill: parent
                    spacing: 0

                    // List Column Headers
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 32
                        color: appTheme.surfaceElevated

                        Rectangle {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            height: 1
                            color: appTheme.divider
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 18
                            anchors.rightMargin: 18
                            spacing: 12

                            Text {
                                Layout.fillWidth: true
                                text: "Name"
                                font.family: appTheme.fontFamily
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                                color: appTheme.textSecondary
                            }
                            Text {
                                Layout.preferredWidth: 130
                                text: "Modified"
                                font.family: appTheme.fontFamily
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                                color: appTheme.textSecondary
                            }
                            Text {
                                Layout.preferredWidth: 100
                                text: "Type"
                                font.family: appTheme.fontFamily
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                                color: appTheme.textSecondary
                            }
                            Text {
                                Layout.preferredWidth: 74
                                horizontalAlignment: Text.AlignRight
                                text: "Size"
                                font.family: appTheme.fontFamily
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                                color: appTheme.textSecondary
                            }
                        }
                    }

                    ListView {
                        id: listView
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        anchors.margins: 6
                        clip: true
                        spacing: 2
                        model: FileModel
                        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                        delegate: Rectangle {
                            id: listRow
                            required property string name
                            required property string filePath
                            required property bool isHidden
                            required property string sizeDisplay
                            required property string modifiedDisplay
                            required property string typeLabel
                            required property string iconName

                            readonly property bool selected: win.selectedPath === filePath

                            width: listView.width - 16
                            x: 8
                            height: 38
                            radius: 9
                            color: selected
                                ? appTheme.accentSelected
                                : (rowMa.containsMouse ? appTheme.hoverBg : "transparent")
                            border.width: selected ? 1 : 0
                            border.color: appTheme.accent

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                spacing: 12

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 10

                                    Image {
                                        Layout.preferredWidth: 22
                                        Layout.preferredHeight: 22
                                        source: "image://fileicon/" + listRow.iconName
                                        sourceSize: Qt.size(44, 44)
                                        smooth: true
                                        opacity: listRow.isHidden ? 0.62 : 1.0
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: listRow.name
                                        font.family: appTheme.fontFamily
                                        font.pixelSize: 13
                                        font.weight: selected ? Font.DemiBold : Font.Normal
                                        color: selected ? appTheme.accent : appTheme.textPrimary
                                        opacity: listRow.isHidden ? 0.72 : 1.0
                                        elide: Text.ElideRight
                                    }
                                }

                                Text {
                                    Layout.preferredWidth: 130
                                    text: listRow.modifiedDisplay
                                    font.family: appTheme.fontFamily
                                    font.pixelSize: 11
                                    color: appTheme.textSecondary
                                    elide: Text.ElideRight
                                }

                                Text {
                                    Layout.preferredWidth: 100
                                    text: listRow.typeLabel
                                    font.family: appTheme.fontFamily
                                    font.pixelSize: 11
                                    color: appTheme.textSecondary
                                    elide: Text.ElideRight
                                }

                                Text {
                                    Layout.preferredWidth: 74
                                    horizontalAlignment: Text.AlignRight
                                    text: listRow.sizeDisplay
                                    font.family: appTheme.fontFamily
                                    font.pixelSize: 11
                                    color: appTheme.textSecondary
                                }
                            }

                            MouseArea {
                                id: rowMa
                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                cursorShape: Qt.PointingHandCursor
                                onClicked: function(mouse) {
                                    win.selectItem(listRow.filePath, listRow.name, listRow.sizeDisplay)
                                    if (mouse.button === Qt.RightButton) {
                                        itemContextMenu.popup()
                                    }
                                }
                                onDoubleClicked: FileModel.openItem(listRow.filePath)
                            }
                        }
                    }
                }
            }

            // Bottom Status Bar
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 30
                color: appTheme.surfaceElevated

                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    height: 1
                    color: appTheme.divider
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 14
                    anchors.rightMargin: 14
                    spacing: 12

                    Text {
                        text: FileModel.itemCount + (FileModel.itemCount === 1 ? " item" : " items")
                            + (win.selectedName.length > 0 ? ("  ·  Selected: " + win.selectedName + " (" + win.selectedSize + ")") : "")
                        font.family: appTheme.fontFamily
                        font.pixelSize: 11
                        color: appTheme.textSecondary
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }

                    Text {
                        visible: FileModel.hasClipboard
                        text: FileModel.clipboardSummary + " (Ctrl+V)"
                        font.family: appTheme.fontFamily
                        font.pixelSize: 11
                        font.weight: Font.Medium
                        color: appTheme.accent
                    }
                }
            }
        }

        // Collapsible Right Quick-Preview / Inspector Pane
        InspectorPane {
            visible: win.inspectorOpen
            Layout.preferredWidth: win.inspectorOpen ? 268 : 0
            Layout.fillHeight: true
            theme: appTheme
            selectedPath: win.selectedPath
            onOpenRequested: function(p) { FileModel.openItem(p) }
            onRenameRequested: function(p, n) { win.openRenameDialog(p, n) }
            onTrashRequested: function(p) {
                if (FileModel.moveToTrash(p)) {
                    win.clearSelection()
                }
            }
        }
    }

    // Item Right-Click Context Menu
    Menu {
        id: itemContextMenu
        MenuItem { text: "Open"; onTriggered: FileModel.openItem(win.selectedPath) }
        MenuSeparator {}
        MenuItem { text: "Copy"; onTriggered: FileModel.copyToClipboard(win.selectedPath) }
        MenuItem { text: "Cut"; onTriggered: FileModel.cutToClipboard(win.selectedPath) }
        MenuItem { text: "Paste"; enabled: FileModel.hasClipboard; onTriggered: FileModel.paste() }
        MenuSeparator {}
        MenuItem { text: "Rename"; onTriggered: win.openRenameDialog(win.selectedPath, win.selectedName) }
        MenuItem { text: "Copy Path"; onTriggered: FileModel.copyPathToSystemClipboard(win.selectedPath) }
        MenuSeparator {}
        MenuItem {
            text: FileModel.isTrash ? "Delete Permanently" : "Move to Trash"
            onTriggered: {
                if (FileModel.moveToTrash(win.selectedPath)) {
                    win.clearSelection()
                }
            }
        }
    }

    // Empty-Space Right-Click Context Menu
    Menu {
        id: bgContextMenu
        MenuItem { text: "New Folder..."; onTriggered: win.openNewFolderDialog() }
        MenuItem { text: "New File..."; onTriggered: win.openNewFileDialog() }
        MenuSeparator {}
        MenuItem { text: "Paste"; enabled: FileModel.hasClipboard; onTriggered: FileModel.paste() }
        MenuItem { text: "Open in Terminal"; onTriggered: FileModel.openInTerminal() }
        MenuSeparator {}
        MenuItem {
            text: FileModel.showHidden ? "Hide Hidden Files" : "Show Hidden Files"
            onTriggered: FileModel.showHidden = !FileModel.showHidden
        }
        MenuItem { text: "Refresh"; onTriggered: FileModel.refresh() }
    }

    // Inline Modal Dialog Overlay (New Folder / New File / Rename)
    Item {
        anchors.fill: parent
        visible: win.activeDialog.length > 0
        z: 80

        Rectangle {
            anchors.fill: parent
            color: appTheme.darkMode ? "#66000000" : "#380A1526"

            MouseArea {
                anchors.fill: parent
                onClicked: win.activeDialog = ""
            }
        }

        Rectangle {
            anchors.centerIn: parent
            width: 360
            height: 162
            radius: 20
            color: appTheme.surfaceCard
            border.width: 1
            border.color: appTheme.border

            MouseArea { anchors.fill: parent }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 20
                spacing: 14

                Text {
                    text: win.dialogTitle
                    font.family: appTheme.fontFamily
                    font.pixelSize: 15
                    font.weight: Font.DemiBold
                    color: appTheme.textPrimary
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 38
                    radius: 11
                    color: appTheme.windowBg
                    border.width: 1.5
                    border.color: appTheme.accent

                    TextInput {
                        id: dialogInput
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        verticalAlignment: TextInput.AlignVCenter
                        font.family: appTheme.fontFamily
                        font.pixelSize: 13
                        color: appTheme.textPrimary
                        selectionColor: appTheme.accent
                        selectedTextColor: "#FFFFFF"
                        clip: true
                        Keys.onReturnPressed: win.submitDialog()
                        Keys.onEnterPressed: win.submitDialog()
                        Keys.onEscapePressed: win.activeDialog = ""
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    Item { Layout.fillWidth: true }

                    Rectangle {
                        Layout.preferredWidth: 80
                        Layout.preferredHeight: 32
                        radius: 10
                        color: cancelMa.containsMouse ? appTheme.hoverBg : "transparent"
                        border.width: 1
                        border.color: appTheme.border

                        Text {
                            anchors.centerIn: parent
                            text: "Cancel"
                            font.family: appTheme.fontFamily
                            font.pixelSize: 12
                            color: appTheme.textSecondary
                        }

                        MouseArea {
                            id: cancelMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: win.activeDialog = ""
                        }
                    }

                    Rectangle {
                        Layout.preferredWidth: 86
                        Layout.preferredHeight: 32
                        radius: 10
                        color: okMa.containsMouse ? Qt.lighter(appTheme.accent, 1.08) : appTheme.accent

                        Text {
                            anchors.centerIn: parent
                            text: "Confirm"
                            font.family: appTheme.fontFamily
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                            color: "#FFFFFF"
                        }

                        MouseArea {
                            id: okMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: win.submitDialog()
                        }
                    }
                }
            }
        }
    }

    // Bottom-Center Action Toast Pill
    Rectangle {
        visible: win.toastMessage.length > 0
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 44
        height: 36
        width: toastLbl.implicitWidth + 28
        radius: 18
        color: win.toastIsError ? appTheme.danger : (appTheme.darkMode ? "#E61E2940" : "#E6141B29")
        z: 90

        Text {
            id: toastLbl
            anchors.centerIn: parent
            text: win.toastMessage
            font.family: appTheme.fontFamily
            font.pixelSize: 12
            font.weight: Font.Medium
            color: "#FFFFFF"
        }
    }

    // Keyboard Shortcuts
    Shortcut { sequence: "Alt+Left"; onActivated: FileModel.goBack() }
    Shortcut { sequence: "Alt+Right"; onActivated: FileModel.goForward() }
    Shortcut { sequence: "Alt+Up"; onActivated: FileModel.goUp() }
    Shortcut { sequence: "Ctrl+H"; onActivated: FileModel.showHidden = !FileModel.showHidden }
    Shortcut { sequence: "Ctrl+F"; onActivated: { searchInput.forceActiveFocus(); searchInput.selectAll() } }
    Shortcut {
        sequence: "Ctrl+L"
        onActivated: {
            win.pathEditMode = true
            pathInput.text = FileModel.currentPath
            pathInput.forceActiveFocus()
            pathInput.selectAll()
        }
    }
    Shortcut { sequence: "Ctrl+Shift+N"; onActivated: win.openNewFolderDialog() }
    Shortcut { sequence: "F2"; onActivated: win.openRenameDialog(win.selectedPath, win.selectedName) }
    Shortcut {
        sequence: "Delete"
        onActivated: {
            if (win.selectedPath.length > 0 && win.activeDialog.length === 0) {
                if (FileModel.moveToTrash(win.selectedPath)) {
                    win.clearSelection()
                }
            }
        }
    }
    Shortcut { sequence: "Ctrl+C"; onActivated: if (win.selectedPath.length > 0) FileModel.copyToClipboard(win.selectedPath) }
    Shortcut { sequence: "Ctrl+X"; onActivated: if (win.selectedPath.length > 0) FileModel.cutToClipboard(win.selectedPath) }
    Shortcut { sequence: "Ctrl+V"; onActivated: FileModel.paste() }
    Shortcut { sequence: "F5"; onActivated: FileModel.refresh() }
    Shortcut { sequence: "Ctrl+R"; onActivated: FileModel.refresh() }
    Shortcut { sequence: "Ctrl+1"; onActivated: win.gridViewMode = true }
    Shortcut { sequence: "Ctrl+2"; onActivated: win.gridViewMode = false }
    Shortcut { sequence: "Ctrl+I"; onActivated: win.inspectorOpen = !win.inspectorOpen }
    Shortcut { sequence: "Ctrl+Q"; onActivated: Qt.quit() }
}
