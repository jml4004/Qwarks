import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ApplicationWindow {
    id: win

    visible: true
    width: 1080
    height: 720
    minimumWidth: 800
    minimumHeight: 540
    title: "Qwarks Store — Software Center"
    color: windowBg

    property bool darkMode: true
    property string activeSection: "discover" // "discover" | "search" | "installed" | "updates"
    property string activeCategory: "All"
    property string toastText: ""
    property bool toastError: false

    readonly property color accent: darkMode ? "#2697FF" : "#0081FF"
    readonly property color accentSoft: darkMode ? "#362697FF" : "#220081FF"
    readonly property color danger: "#F04E4E"
    readonly property color success: "#22C55E"
    readonly property color windowBg: darkMode ? "#0E1525" : "#F3F6FB"
    readonly property color sidebarBg: darkMode ? "#121B2E" : "#EBF0F8"
    readonly property color cardBg: darkMode ? "#18233A" : "#FFFFFF"
    readonly property color inputBg: darkMode ? "#0C1220" : "#F6F8FC"
    readonly property color hoverBg: darkMode ? "#22FFFFFF" : "#120F172A"
    readonly property color borderCol: darkMode ? "#24FFFFFF" : "#160F172A"
    readonly property color textPrimary: darkMode ? "#F2F6FC" : "#141B29"
    readonly property color textSecondary: darkMode ? "#92A3BE" : "#55627A"
    readonly property string uiFont: "Inter"

    onClosing: Qt.quit()
    Component.onCompleted: console.info("Qwarks Store ready:", width + "x" + height)

    Connections {
        target: Store
        function onStatusToast(msg, isErr) {
            win.toastText = msg
            win.toastError = isErr
            toastTimer.restart()
        }
    }

    Timer { id: toastTimer; interval: 2600; onTriggered: win.toastText = "" }

    RowLayout {
        anchors.fill: parent
        spacing: 0

        // Sidebar
        Rectangle {
            Layout.preferredWidth: 224
            Layout.fillHeight: true
            color: win.sidebarBg
            Rectangle { anchors.top: parent.top; anchors.bottom: parent.bottom; anchors.right: parent.right; width: 1; color: win.borderCol }

            ColumnLayout {
                anchors.fill: parent; anchors.margins: 12; spacing: 8

                RowLayout {
                    Layout.fillWidth: true; Layout.leftMargin: 6; Layout.bottomMargin: 8; spacing: 10
                    Rectangle {
                        Layout.preferredWidth: 32; Layout.preferredHeight: 32; radius: 10; color: win.accent
                        Text { anchors.centerIn: parent; text: "⊞"; font.pixelSize: 16; color: "#FFFFFF" }
                    }
                    ColumnLayout {
                        spacing: 0
                        Text { text: "Qwarks Store"; font.family: win.uiFont; font.pixelSize: 14; font.weight: Font.DemiBold; color: win.textPrimary }
                        Text { text: Store.hasFlatpak ? "Debian APT · Flatpak" : "Debian Testing APT"; font.family: win.uiFont; font.pixelSize: 10; color: win.textSecondary }
                    }
                }

                Repeater {
                    model: [
                        { id: "discover",  label: "Discover",       glyph: "★", badge: "" },
                        { id: "search",    label: "Search APT",     glyph: "⌕", badge: "" },
                        { id: "installed", label: "Installed",      glyph: "✓", badge: "" },
                        { id: "updates",   label: "System Updates", glyph: "↑", badge: Store.pendingUpdates.length > 0 ? String(Store.pendingUpdates.length) : "" }
                    ]
                    delegate: Rectangle {
                        required property var modelData
                        readonly property bool active: win.activeSection === modelData.id
                        Layout.fillWidth: true; Layout.preferredHeight: 36; radius: 10
                        color: active ? win.accentSoft : (nMa.containsMouse ? win.hoverBg : "transparent")
                        RowLayout {
                            anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10; spacing: 10
                            Text { text: modelData.glyph; font.pixelSize: 14; color: active ? win.accent : win.textSecondary; Layout.preferredWidth: 16; horizontalAlignment: Text.AlignHCenter }
                            Text { Layout.fillWidth: true; text: modelData.label; font.family: win.uiFont; font.pixelSize: 13; font.weight: active ? Font.DemiBold : Font.Normal; color: active ? win.accent : win.textPrimary }
                            Rectangle {
                                visible: modelData.badge.length > 0
                                Layout.preferredHeight: 20; Layout.preferredWidth: Math.max(20, bT.implicitWidth + 10); radius: 10; color: win.accent
                                Text { id: bT; anchors.centerIn: parent; text: modelData.badge; font.family: win.uiFont; font.pixelSize: 10; font.weight: Font.Bold; color: "#FFFFFF" }
                            }
                        }
                        MouseArea { id: nMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.activeSection = modelData.id }
                    }
                }

                Item { Layout.fillHeight: true }

                RowLayout {
                    Layout.fillWidth: true
                    Item { Layout.fillWidth: true }
                    Rectangle {
                        Layout.preferredWidth: 34; Layout.preferredHeight: 32; radius: 9
                        color: thMa.containsMouse ? win.hoverBg : win.cardBg; border.width: 1; border.color: win.borderCol
                        Text { anchors.centerIn: parent; text: win.darkMode ? "☀" : "☾"; font.pixelSize: 13; color: win.textPrimary }
                        MouseArea { id: thMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.darkMode = !win.darkMode }
                    }
                }
            }
        }

        // Main Workspace + Optional Live Task Console Drawer
        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 0

            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true

                // === DISCOVER ===
                ColumnLayout {
                    visible: win.activeSection === "discover"
                    anchors.fill: parent; anchors.margins: 22; spacing: 14

                    RowLayout {
                        Layout.fillWidth: true
                        ColumnLayout {
                            spacing: 2
                            Text { text: "Discover Essential Linux Apps"; font.family: win.uiFont; font.pixelSize: 22; font.weight: Font.DemiBold; color: win.textPrimary }
                            Text { text: "Curated Debian Testing packages ready for one-click installation"; font.family: win.uiFont; font.pixelSize: 12; color: win.textSecondary }
                        }
                    }

                    // Category filter pills
                    RowLayout {
                        spacing: 6
                        Repeater {
                            model: ["All", "Internet", "Productivity", "Creative", "Media", "Development", "Utilities"]
                            delegate: Rectangle {
                                required property string modelData
                                readonly property bool sel: win.activeCategory === modelData
                                Layout.preferredHeight: 28; Layout.preferredWidth: cLbl.implicitWidth + 20; radius: 14
                                color: sel ? win.accent : (cMa.containsMouse ? win.hoverBg : win.cardBg)
                                border.width: sel ? 0 : 1; border.color: win.borderCol
                                Text { id: cLbl; anchors.centerIn: parent; text: modelData; font.family: win.uiFont; font.pixelSize: 11; font.weight: sel ? Font.DemiBold : Font.Medium; color: sel ? "#FFFFFF" : win.textPrimary }
                                MouseArea { id: cMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.activeCategory = modelData }
                            }
                        }
                    }

                    Flickable {
                        Layout.fillWidth: true; Layout.fillHeight: true
                        contentHeight: featGrid.implicitHeight + 16; clip: true
                        boundsBehavior: Flickable.StopAtBounds

                        GridLayout {
                            id: featGrid
                            width: parent.width
                            columns: 2
                            rowSpacing: 12
                            columnSpacing: 12

                            Repeater {
                                model: Store.featuredApps
                                delegate: Rectangle {
                                    required property var modelData
                                    readonly property bool shown: win.activeCategory === "All" || modelData.category === win.activeCategory
                                    visible: shown
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: shown ? 86 : 0
                                    radius: 15; color: win.cardBg; border.width: 1; border.color: win.borderCol

                                    RowLayout {
                                        anchors.fill: parent; anchors.margins: 14; spacing: 12
                                        Rectangle {
                                            Layout.preferredWidth: 46; Layout.preferredHeight: 46; radius: 13; color: modelData.color
                                            Text { anchors.centerIn: parent; text: modelData.badge; font.family: win.uiFont; font.pixelSize: 16; font.weight: Font.Bold; color: "#FFFFFF" }
                                        }
                                        ColumnLayout {
                                            Layout.fillWidth: true; spacing: 2
                                            Text { text: modelData.name; font.family: win.uiFont; font.pixelSize: 14; font.weight: Font.DemiBold; color: win.textPrimary }
                                            Text { Layout.fillWidth: true; text: modelData.description; font.family: win.uiFont; font.pixelSize: 11; color: win.textSecondary; elide: Text.ElideRight }
                                            Text { text: modelData.pkg + " · " + modelData.category; font.family: "monospace"; font.pixelSize: 10; color: win.textSecondary; opacity: 0.8 }
                                        }
                                        Rectangle {
                                            Layout.preferredHeight: 30; Layout.preferredWidth: 82; radius: 9
                                            color: modelData.installed ? win.hoverBg : win.accent
                                            border.width: modelData.installed ? 1 : 0; border.color: win.borderCol
                                            Text {
                                                anchors.centerIn: parent
                                                text: modelData.installed ? "Remove" : "Install"
                                                font.family: win.uiFont; font.pixelSize: 11; font.weight: Font.DemiBold
                                                color: modelData.installed ? win.textPrimary : "#FFFFFF"
                                            }
                                            MouseArea {
                                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                onClicked: modelData.installed ? Store.removePackage(modelData.pkg) : Store.installPackage(modelData.pkg)
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // === SEARCH APT ===
                ColumnLayout {
                    visible: win.activeSection === "search"
                    anchors.fill: parent; anchors.margins: 22; spacing: 14

                    Text { text: "Search Debian Testing Repositories"; font.family: win.uiFont; font.pixelSize: 22; font.weight: Font.DemiBold; color: win.textPrimary }

                    RowLayout {
                        Layout.fillWidth: true; spacing: 8
                        Rectangle {
                            Layout.fillWidth: true; Layout.preferredHeight: 38; radius: 10
                            color: win.cardBg; border.width: 1; border.color: aptSearchInput.activeFocus ? win.accent : win.borderCol
                            Item {
                                anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12
                                Text { visible: aptSearchInput.text.length === 0; anchors.verticalCenter: parent.verticalCenter; text: "Search packages (e.g. python3, ffmpeg, curl, blender, vim)..."; font.family: win.uiFont; font.pixelSize: 12; color: win.textSecondary; opacity: 0.7 }
                                TextInput { id: aptSearchInput; anchors.fill: parent; verticalAlignment: TextInput.AlignVCenter; font.family: win.uiFont; font.pixelSize: 12; color: win.textPrimary; clip: true; Keys.onReturnPressed: Store.searchApt(text) }
                            }
                        }
                        Rectangle {
                            Layout.preferredHeight: 38; Layout.preferredWidth: 96; radius: 10; color: win.accent
                            Text { anchors.centerIn: parent; text: Store.searching ? "..." : "Search"; font.family: win.uiFont; font.pixelSize: 12; font.weight: Font.DemiBold; color: "#FFFFFF" }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Store.searchApt(aptSearchInput.text) }
                        }
                    }

                    ListView {
                        id: searchList
                        Layout.fillWidth: true; Layout.fillHeight: true; clip: true; spacing: 6
                        model: Store.searchResults
                        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                        delegate: Rectangle {
                            required property var modelData
                            width: searchList.width; height: 54; radius: 12; color: win.cardBg; border.width: 1; border.color: win.borderCol
                            RowLayout {
                                anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 12; spacing: 12
                                ColumnLayout {
                                    Layout.fillWidth: true; spacing: 2
                                    Text { text: modelData.pkg; font.family: "monospace"; font.pixelSize: 13; font.weight: Font.DemiBold; color: win.textPrimary }
                                    Text { Layout.fillWidth: true; text: modelData.description; font.family: win.uiFont; font.pixelSize: 11; color: win.textSecondary; elide: Text.ElideRight }
                                }
                                Rectangle {
                                    Layout.preferredHeight: 28; Layout.preferredWidth: 78; radius: 8
                                    color: modelData.installed ? win.hoverBg : win.accent
                                    Text { anchors.centerIn: parent; text: modelData.installed ? "Remove" : "Install"; font.family: win.uiFont; font.pixelSize: 11; font.weight: Font.DemiBold; color: modelData.installed ? win.textPrimary : "#FFFFFF" }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: modelData.installed ? Store.removePackage(modelData.pkg) : Store.installPackage(modelData.pkg) }
                                }
                            }
                        }

                        Text { visible: searchList.count === 0; anchors.centerIn: parent; text: Store.searching ? "Searching apt-cache..." : "Enter a package keyword above to search"; font.family: win.uiFont; font.pixelSize: 13; color: win.textSecondary }
                    }
                }

                // === INSTALLED ===
                ColumnLayout {
                    visible: win.activeSection === "installed"
                    anchors.fill: parent; anchors.margins: 22; spacing: 14

                    RowLayout {
                        Layout.fillWidth: true
                        Text { text: "Installed Packages"; font.family: win.uiFont; font.pixelSize: 22; font.weight: Font.DemiBold; color: win.textPrimary }
                        Item { Layout.fillWidth: true }
                        Rectangle {
                            Layout.preferredHeight: 30; Layout.preferredWidth: 86; radius: 8; color: win.cardBg; border.width: 1; border.color: win.borderCol
                            Text { anchors.centerIn: parent; text: "↻ Refresh"; font.family: win.uiFont; font.pixelSize: 11; color: win.textPrimary }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Store.refreshInstalledStatus() }
                        }
                    }

                    ListView {
                        id: instList
                        Layout.fillWidth: true; Layout.fillHeight: true; clip: true; spacing: 4
                        model: Store.installedPackages
                        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                        delegate: Rectangle {
                            required property var modelData
                            width: instList.width; height: 48; radius: 10; color: win.cardBg; border.width: 1; border.color: win.borderCol
                            RowLayout {
                                anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 14; spacing: 12
                                ColumnLayout {
                                    Layout.fillWidth: true; spacing: 1
                                    Text { text: modelData.pkg; font.family: "monospace"; font.pixelSize: 12; font.weight: Font.DemiBold; color: win.textPrimary }
                                    Text { Layout.fillWidth: true; text: modelData.description; font.family: win.uiFont; font.pixelSize: 11; color: win.textSecondary; elide: Text.ElideRight }
                                }
                                Text { text: modelData.version; font.family: "monospace"; font.pixelSize: 10; color: win.textSecondary }
                            }
                        }
                    }
                }

                // === SYSTEM UPDATES ===
                ColumnLayout {
                    visible: win.activeSection === "updates"
                    anchors.fill: parent; anchors.margins: 22; spacing: 14

                    RowLayout {
                        Layout.fillWidth: true; spacing: 10
                        ColumnLayout {
                            spacing: 2
                            Text { text: "System Updates"; font.family: win.uiFont; font.pixelSize: 22; font.weight: Font.DemiBold; color: win.textPrimary }
                            Text { text: Store.pendingUpdates.length === 0 ? "Your Debian Testing system is up to date" : (Store.pendingUpdates.length + " packages ready to upgrade"); font.family: win.uiFont; font.pixelSize: 12; color: Store.pendingUpdates.length === 0 ? win.success : win.textSecondary }
                        }
                        Item { Layout.fillWidth: true }
                        Rectangle {
                            Layout.preferredHeight: 34; Layout.preferredWidth: 100; radius: 9; color: win.cardBg; border.width: 1; border.color: win.borderCol
                            Text { anchors.centerIn: parent; text: Store.checkingUpdates ? "Checking..." : "↻ Check"; font.family: win.uiFont; font.pixelSize: 12; color: win.textPrimary }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Store.checkUpdates() }
                        }
                        Rectangle {
                            visible: Store.pendingUpdates.length > 0
                            Layout.preferredHeight: 34; Layout.preferredWidth: 132; radius: 9; color: win.accent
                            Text { anchors.centerIn: parent; text: "Update System"; font.family: win.uiFont; font.pixelSize: 12; font.weight: Font.DemiBold; color: "#FFFFFF" }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Store.upgradeSystem() }
                        }
                    }

                    ListView {
                        id: updList
                        Layout.fillWidth: true; Layout.fillHeight: true; clip: true; spacing: 6
                        model: Store.pendingUpdates
                        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                        delegate: Rectangle {
                            required property var modelData
                            width: updList.width; height: 48; radius: 11; color: win.cardBg; border.width: 1; border.color: win.borderCol
                            RowLayout {
                                anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 14; spacing: 10
                                Text { text: modelData.pkg; font.family: "monospace"; font.pixelSize: 13; font.weight: Font.DemiBold; color: win.textPrimary }
                                Text { Layout.fillWidth: true; horizontalAlignment: Text.AlignRight; text: modelData.detail; font.family: "monospace"; font.pixelSize: 11; color: win.textSecondary; elide: Text.ElideRight }
                            }
                        }

                        Text { visible: updList.count === 0; anchors.centerIn: parent; text: "✓ All packages are up to date"; font.family: win.uiFont; font.pixelSize: 14; color: win.success }
                    }
                }
            }

            // Bottom Live APT Task Log Drawer (only visible when running or has log output)
            Rectangle {
                visible: Store.taskLog.length > 0
                Layout.fillWidth: true
                Layout.preferredHeight: 164
                color: win.inputBg
                Rectangle { anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; height: 1; color: win.borderCol }

                ColumnLayout {
                    anchors.fill: parent; anchors.margins: 12; spacing: 6
                    RowLayout {
                        Layout.fillWidth: true
                        Text { text: Store.taskRunning ? ("Running: " + Store.taskLabel + "...") : ("Output: " + Store.taskLabel); font.family: win.uiFont; font.pixelSize: 12; font.weight: Font.DemiBold; color: win.accent }
                        Item { Layout.fillWidth: true }
                        Text {
                            visible: !Store.taskRunning
                            text: "Close"; font.family: win.uiFont; font.pixelSize: 11; color: win.textSecondary
                            MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor; onClicked: Store.clearTaskLog() }
                        }
                    }
                    ScrollView {
                        Layout.fillWidth: true; Layout.fillHeight: true; clip: true
                        Text { text: Store.taskLog; font.family: "monospace"; font.pixelSize: 11; color: win.textPrimary; wrapMode: Text.WrapAnywhere }
                    }
                }
            }
        }
    }

    Rectangle {
        visible: win.toastText.length > 0
        anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom; anchors.bottomMargin: 20
        height: 34; width: tLbl.implicitWidth + 28; radius: 17
        color: win.toastError ? win.danger : "#E61E2940"
        Text { id: tLbl; anchors.centerIn: parent; text: win.toastText; font.family: win.uiFont; font.pixelSize: 12; color: "#FFFFFF" }
    }

    Shortcut { sequence: "Ctrl+Q"; onActivated: Qt.quit() }
}
