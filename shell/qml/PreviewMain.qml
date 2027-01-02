import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Window
import "components"

ApplicationWindow {
    id: previewWin

    visible: true
    width: 1280
    height: 780
    title: "Qwarks Shell — Interactive Desktop Preview"
    color: "#0D1E45"

    property bool launcherOpen: false
    property bool controlCenterOpen: false
    property bool demoWindowOpen: true
    property int demoNotifCounter: 0

    Component.onCompleted: {
        console.info("Qwarks Shell preview window ready:", width + "x" + height, "visible=" + visible)
        welcomeTimer.start()
    }

    onClosing: Qt.quit()

    Theme {
        id: appTheme
    }

    Timer {
        id: welcomeTimer
        interval: 900
        onTriggered: {
            NotificationManager.sendSampleNotification(
                "Qwarks Desktop",
                "Frosted Glass & Notifications Ready",
                "Drag the translucent window or open the Control Center to see live backdrop blur.",
                "preferences-desktop-theme"
            )
        }
    }

    Connections {
        target: SystemBackend
        function onStatusToast(message) {
            NotificationManager.sendSampleNotification(
                "Qwarks System",
                "Preview Action",
                message,
                "system-shutdown"
            )
        }
    }

    // Desktop wallpaper layer captured by GlassPanel for live GPU backdrop blur
    Item {
        id: desktopBackdrop
        anchors.fill: parent

        Image {
            anchors.fill: parent
            source: "qrc:/qt/qml/Qwarks/Shell/resources/wallpaper.svg"
            fillMode: Image.PreserveAspectCrop
            smooth: true
        }

        MouseArea {
            anchors.fill: parent
            onClicked: {
                previewWin.launcherOpen = false
                previewWin.controlCenterOpen = false
            }
        }
    }

    // Draggable translucent + blurred sample Window (demonstrates Wayfire window blur)
    GlassPanel {
        id: demoWindow
        visible: previewWin.demoWindowOpen
        theme: appTheme
        blurSource: desktopBackdrop
        surfaceColor: appTheme.glassWindow
        cornerRadius: 18
        x: 72
        y: 96
        width: 540
        height: 360

        ColumnLayout {
            anchors.fill: parent
            spacing: 0

            // Deepin-style translucent window titlebar (drag label area to move; close button kept separate)
            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: 42
                Layout.leftMargin: 16
                Layout.rightMargin: 12
                spacing: 10

                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    DragHandler {
                        target: demoWindow
                        xAxis.minimum: 12
                        xAxis.maximum: previewWin.width - demoWindow.width - 12
                        yAxis.minimum: 56
                        yAxis.maximum: previewWin.height - demoWindow.height - 92
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left
                        anchors.right: parent.right
                        text: "Qwarks Window — Frosted Glass Preview"
                        font.family: appTheme.fontFamily
                        font.pixelSize: 13
                        font.weight: Font.DemiBold
                        color: appTheme.textPrimary
                        elide: Text.ElideRight
                    }
                }

                Rectangle {
                    Layout.preferredWidth: 28
                    Layout.preferredHeight: 28
                    radius: 14
                    color: winCloseMa.containsMouse ? appTheme.danger : appTheme.glassCard

                    Text {
                        anchors.centerIn: parent
                        text: "✕"
                        font.pixelSize: 12
                        color: winCloseMa.containsMouse ? "#FFFFFF" : appTheme.textPrimary
                    }

                    MouseArea {
                        id: winCloseMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: previewWin.demoWindowOpen = false
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 1
                color: appTheme.glassDivider
            }

            // Sample content area
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.margins: 20
                spacing: 12

                Text {
                    text: "Translucent Blurred Glass"
                    font.family: appTheme.fontFamily
                    font.pixelSize: 20
                    font.weight: Font.DemiBold
                    color: appTheme.textPrimary
                }

                Text {
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    text: "Drag this window by its titlebar across the wallpaper to preview real-time frosted backdrop blur. In the full Qwarks OS, Wayfire's Kawase blur plugin applies this exact effect behind every translucent app window, the Dock, Notifications, and the Control Center."
                    font.family: appTheme.fontFamily
                    font.pixelSize: 13
                    lineHeight: 1.4
                    color: appTheme.textSecondary
                }

                Item { Layout.fillHeight: true }

                RowLayout {
                    spacing: 10

                    Rectangle {
                        Layout.preferredHeight: 34
                        Layout.preferredWidth: notifBtnText.implicitWidth + 24
                        radius: 17
                        color: appTheme.accent

                        Text {
                            id: notifBtnText
                            anchors.centerIn: parent
                            text: "Send Test Notification"
                            font.family: appTheme.fontFamily
                            font.pixelSize: 12
                            font.weight: Font.Medium
                            color: "#FFFFFF"
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                previewWin.demoNotifCounter++
                                NotificationManager.sendSampleNotification(
                                    "Qwarks Updates",
                                    "Notification #" + previewWin.demoNotifCounter,
                                    "Your Qwarks system packages are up to date.",
                                    "system-software-update"
                                )
                            }
                        }
                    }

                    Rectangle {
                        Layout.preferredHeight: 34
                        Layout.preferredWidth: themeBtnText.implicitWidth + 24
                        radius: 17
                        color: appTheme.glassCard
                        border.width: 1
                        border.color: appTheme.glassBorder

                        Text {
                            id: themeBtnText
                            anchors.centerIn: parent
                            text: appTheme.darkMode ? "Switch to Light Glass" : "Switch to Dark Glass"
                            font.family: appTheme.fontFamily
                            font.pixelSize: 12
                            font.weight: Font.Medium
                            color: appTheme.textPrimary
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: appTheme.darkMode = !appTheme.darkMode
                        }
                    }
                }
            }
        }
    }

    // Top-left preview toolbar pill
    GlassPanel {
        theme: appTheme
        blurSource: desktopBackdrop
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.margins: 16
        height: 36
        width: hudRow.implicitWidth + 24
        cornerRadius: 18
        z: 15

        RowLayout {
            id: hudRow
            anchors.centerIn: parent
            spacing: 12

            Text {
                text: "Qwarks Preview"
                font.family: appTheme.fontFamily
                font.pixelSize: 12
                font.weight: Font.DemiBold
                color: appTheme.textPrimary
            }

            Rectangle { Layout.preferredWidth: 1; Layout.preferredHeight: 14; color: appTheme.glassDivider }

            Text {
                text: previewWin.demoWindowOpen ? "Hide Window" : "Show Blurred Window"
                font.family: appTheme.fontFamily
                font.pixelSize: 11
                font.weight: Font.Medium
                color: appTheme.accent

                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -4
                    cursorShape: Qt.PointingHandCursor
                    onClicked: previewWin.demoWindowOpen = !previewWin.demoWindowOpen
                }
            }

            Rectangle { Layout.preferredWidth: 1; Layout.preferredHeight: 14; color: appTheme.glassDivider }

            Text {
                text: "+ Test Notification"
                font.family: appTheme.fontFamily
                font.pixelSize: 11
                font.weight: Font.Medium
                color: appTheme.accent

                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -4
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        previewWin.demoNotifCounter++
                        NotificationManager.sendSampleNotification(
                            "Qwarks",
                            "Sample Notification #" + previewWin.demoNotifCounter,
                            "Desktop notifications also appear in the Control Center history.",
                            "dialog-information"
                        )
                    }
                }
            }

            Rectangle { Layout.preferredWidth: 1; Layout.preferredHeight: 14; color: appTheme.glassDivider }

            Text {
                text: "Vol −"
                font.family: appTheme.fontFamily
                font.pixelSize: 11
                font.weight: Font.Medium
                color: appTheme.accent

                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -4
                    cursorShape: Qt.PointingHandCursor
                    onClicked: OsdManager.VolumeDown(5)
                }
            }

            Text {
                text: "Vol +"
                font.family: appTheme.fontFamily
                font.pixelSize: 11
                font.weight: Font.Medium
                color: appTheme.accent

                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -4
                    cursorShape: Qt.PointingHandCursor
                    onClicked: OsdManager.VolumeUp(5)
                }
            }

            Text {
                text: "Mute"
                font.family: appTheme.fontFamily
                font.pixelSize: 11
                font.weight: Font.Medium
                color: appTheme.accent

                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -4
                    cursorShape: Qt.PointingHandCursor
                    onClicked: OsdManager.ToggleMute()
                }
            }

            Text {
                text: "Mic"
                font.family: appTheme.fontFamily
                font.pixelSize: 11
                font.weight: Font.Medium
                color: appTheme.accent

                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -4
                    cursorShape: Qt.PointingHandCursor
                    onClicked: OsdManager.ToggleMicMute()
                }
            }

            Rectangle { Layout.preferredWidth: 1; Layout.preferredHeight: 14; color: appTheme.glassDivider }

            Text {
                text: "☀ −"
                font.family: appTheme.fontFamily
                font.pixelSize: 11
                font.weight: Font.Medium
                color: appTheme.accent

                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -4
                    cursorShape: Qt.PointingHandCursor
                    onClicked: OsdManager.BrightnessDown(10)
                }
            }

            Text {
                text: "☀ +"
                font.family: appTheme.fontFamily
                font.pixelSize: 11
                font.weight: Font.Medium
                color: appTheme.accent

                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -4
                    cursorShape: Qt.PointingHandCursor
                    onClicked: OsdManager.BrightnessUp(10)
                }
            }

            Rectangle { Layout.preferredWidth: 1; Layout.preferredHeight: 14; color: appTheme.glassDivider }

            Text {
                text: "Quit"
                font.family: appTheme.fontFamily
                font.pixelSize: 11
                font.weight: Font.DemiBold
                color: appTheme.danger

                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -4
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Qt.quit()
                }
            }
        }
    }

    // Floating Top-Right Blurred Notification Toasts
    NotificationStack {
        theme: appTheme
        blurSource: desktopBackdrop
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.topMargin: 16
        anchors.rightMargin: previewWin.controlCenterOpen ? 378 : 16
        z: 30

        Behavior on anchors.rightMargin {
            NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
        }
    }

    // Launcher Overlay (blurred glass modal)
    Launcher {
        anchors.fill: parent
        theme: appTheme
        blurSource: desktopBackdrop
        open: previewWin.launcherOpen
        z: 20
        onCloseRequested: previewWin.launcherOpen = false
        onAppLaunched: function(execCmd) { AppModel.launch(execCmd) }
    }

    // Slide-out Right-Edge Control Center (blurred glass)
    ControlCenter {
        id: previewControlCenter
        theme: appTheme
        blurSource: desktopBackdrop
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.topMargin: 16
        anchors.bottomMargin: 88
        width: 348
        z: 25
        x: previewWin.controlCenterOpen ? (parent.width - width - 16) : (parent.width + 24)
        opacity: previewWin.controlCenterOpen ? 1.0 : 0.0
        visible: opacity > 0.01 || previewWin.controlCenterOpen

        Behavior on x { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
        Behavior on opacity { NumberAnimation { duration: 180 } }

        onCloseRequested: previewWin.controlCenterOpen = false
    }

    // Bottom-Center Frosted Glass OSD Popup (Volume / Brightness / Mic)
    OsdPopup {
        theme: appTheme
        blurSource: desktopBackdrop
        anchors.bottom: parent.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottomMargin: 96
        z: 35
    }

    // Bottom Floating Fashion Dock (blurred glass)
    Dock {
        id: previewDock
        theme: appTheme
        blurSource: desktopBackdrop
        anchors.bottom: parent.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottomMargin: 10
        z: 25
        launcherOpen: previewWin.launcherOpen
        controlCenterOpen: previewWin.controlCenterOpen
        unreadNotifications: NotificationManager.historyCount
        onToggleLauncher: {
            previewWin.controlCenterOpen = false
            previewWin.launcherOpen = !previewWin.launcherOpen
        }
        onToggleControlCenter: {
            previewWin.launcherOpen = false
            previewWin.controlCenterOpen = !previewWin.controlCenterOpen
        }
        onLaunchApp: function(execCmd) { AppModel.launch(execCmd) }
        onContextMenuRequested: function(itemData, anchorX) {
            previewDockMenu.itemData = itemData
            previewDockMenu.menuX = Math.max(16, Math.min(previewDock.x + anchorX - 98, previewWin.width - 214))
            previewDockMenu.open = true
        }
    }

    // Preview Dock Right-Click Menu
    Item {
        id: previewDockMenu
        anchors.fill: parent
        z: 40
        property bool open: false
        property var itemData: ({})
        property real menuX: 0
        visible: open
        enabled: open

        MouseArea { anchors.fill: parent; onClicked: previewDockMenu.open = false }

        Rectangle {
            x: previewDockMenu.menuX
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 86
            width: 196
            height: pMenuCol.implicitHeight + 16
            radius: 14
            color: appTheme.darkMode ? "#F2151D2C" : "#FAFFFFFF"
            border.width: 1
            border.color: appTheme.glassBorder

            ColumnLayout {
                id: pMenuCol
                anchors.fill: parent
                anchors.margins: 8
                spacing: 4
                Text {
                    text: previewDockMenu.itemData.name || "App"
                    font.family: appTheme.fontFamily; font.pixelSize: 11; font.weight: Font.DemiBold
                    color: appTheme.textSecondary; leftPadding: 8
                }
                Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: appTheme.glassDivider }
                Rectangle {
                    Layout.fillWidth: true; Layout.preferredHeight: 30; radius: 8
                    color: pOpenMa.containsMouse ? appTheme.accentSoft : "transparent"
                    Text { anchors.verticalCenter: parent.verticalCenter; anchors.left: parent.left; anchors.leftMargin: 10; text: "New Window"; font.family: appTheme.fontFamily; font.pixelSize: 12; color: appTheme.textPrimary }
                    MouseArea { id: pOpenMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { AppModel.launch(previewDockMenu.itemData.execCmd || ""); previewDockMenu.open = false } }
                }
                Rectangle {
                    Layout.fillWidth: true; Layout.preferredHeight: 30; radius: 8
                    color: pPinMa.containsMouse ? appTheme.accentSoft : "transparent"
                    Text { anchors.verticalCenter: parent.verticalCenter; anchors.left: parent.left; anchors.leftMargin: 10; text: previewDockMenu.itemData.pinned ? "Unpin from Dock" : "Pin to Dock"; font.family: appTheme.fontFamily; font.pixelSize: 12; color: appTheme.textPrimary }
                    MouseArea { id: pPinMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { AppModel.togglePin(previewDockMenu.itemData.appId || ""); previewDockMenu.open = false } }
                }
            }
        }
    }

    Shortcut {
        sequence: "Escape"
        onActivated: {
            previewWin.launcherOpen = false
            previewWin.controlCenterOpen = false
            OsdManager.Hide()
        }
    }

    Shortcut {
        sequence: "Ctrl+Q"
        onActivated: Qt.quit()
    }

    Shortcut {
        sequences: ["Volume Up", "Ctrl+Up"]
        onActivated: OsdManager.VolumeUp(5)
    }

    Shortcut {
        sequences: ["Volume Down", "Ctrl+Down"]
        onActivated: OsdManager.VolumeDown(5)
    }

    Shortcut {
        sequences: ["Volume Mute", "Ctrl+M"]
        onActivated: OsdManager.ToggleMute()
    }

    Shortcut {
        sequences: ["Mon Brightness Up", "Ctrl+Shift+Up"]
        onActivated: OsdManager.BrightnessUp(10)
    }

    Shortcut {
        sequences: ["Mon Brightness Down", "Ctrl+Shift+Down"]
        onActivated: OsdManager.BrightnessDown(10)
    }
}
