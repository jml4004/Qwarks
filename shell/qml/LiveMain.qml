import QtQuick
import QtQuick.Layouts
import QtQuick.Window

QtObject {
    id: shellRoot

    property bool launcherOpen: false
    property bool controlCenterOpen: false

    property bool dockMenuOpen: false
    property var dockMenuItem: ({})
    property real dockMenuCenterX: 0

    property Theme appTheme: Theme {}

    // 1. Floating Bottom Dock surface (extra top headroom for crisp hover tooltips)
    property Window dockWindow: Window {
        id: dockWin
        visible: false
        color: "transparent"
        flags: Qt.FramelessWindowHint
        width: Math.max(460, liveDock.implicitWidth + 16)
        height: 112

        Component.onCompleted: {
            LayerHelper.configureLayerWindow(dockWin, "dock", 72)
            dockWin.visible = true
        }

        Dock {
            id: liveDock
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            theme: shellRoot.appTheme
            launcherOpen: shellRoot.launcherOpen
            controlCenterOpen: shellRoot.controlCenterOpen
            unreadNotifications: NotificationManager.historyCount
            onToggleLauncher: {
                shellRoot.dockMenuOpen = false
                shellRoot.controlCenterOpen = false
                shellRoot.launcherOpen = !shellRoot.launcherOpen
            }
            onToggleControlCenter: {
                shellRoot.dockMenuOpen = false
                shellRoot.launcherOpen = false
                shellRoot.controlCenterOpen = !shellRoot.controlCenterOpen
            }
            onLaunchApp: function(execCmd) { AppModel.launch(execCmd) }
            onContextMenuRequested: function(itemData, anchorX) {
                shellRoot.launcherOpen = false
                shellRoot.controlCenterOpen = false
                shellRoot.dockMenuItem = itemData
                var dockLeft = (Screen.width - dockWin.width) / 2
                shellRoot.dockMenuCenterX = dockLeft + anchorX
                shellRoot.dockMenuOpen = true
            }
        }
    }

    // 2. Dock Right-Click Context Menu overlay surface
    property Window dockMenuWindow: Window {
        id: dockMenuWin
        visible: shellRoot.dockMenuOpen
        color: "transparent"
        flags: Qt.FramelessWindowHint
        width: Screen.width
        height: Screen.height

        Component.onCompleted: LayerHelper.configureLayerWindow(dockMenuWin, "dock-menu", -1)

        MouseArea {
            anchors.fill: parent
            onClicked: shellRoot.dockMenuOpen = false
        }

        Rectangle {
            id: menuCard
            width: 214
            height: menuCol.implicitHeight + 18
            radius: 16
            x: Math.max(16, Math.min(shellRoot.dockMenuCenterX - width / 2, parent.width - width - 16))
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 86
            color: shellRoot.appTheme.darkMode ? "#F2151D2C" : "#FAFFFFFF"
            border.width: 1
            border.color: shellRoot.appTheme.glassBorder

            MouseArea { anchors.fill: parent }

            ColumnLayout {
                id: menuCol
                anchors.fill: parent
                anchors.margins: 9
                spacing: 4

                Text {
                    text: shellRoot.dockMenuItem.name || shellRoot.dockMenuItem.appId || "Application"
                    font.family: shellRoot.appTheme.fontFamily
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                    color: shellRoot.appTheme.textSecondary
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                    leftPadding: 10
                    bottomPadding: 2
                }

                Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: shellRoot.appTheme.glassDivider }

                // Focus / Restore or Minimize when running
                Rectangle {
                    visible: shellRoot.dockMenuItem.running === true
                    Layout.fillWidth: true
                    Layout.preferredHeight: 32
                    radius: 9
                    color: toggleMa.containsMouse ? shellRoot.appTheme.accentSoft : "transparent"

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left
                        anchors.leftMargin: 10
                        text: (shellRoot.dockMenuItem.active && !shellRoot.dockMenuItem.minimized) ? "Minimize" : "Restore / Focus"
                        font.family: shellRoot.appTheme.fontFamily
                        font.pixelSize: 12
                        font.weight: Font.Medium
                        color: toggleMa.containsMouse ? shellRoot.appTheme.accent : shellRoot.appTheme.textPrimary
                    }

                    MouseArea {
                        id: toggleMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            var wid = shellRoot.dockMenuItem.windowId || 0
                            if (shellRoot.dockMenuItem.active && !shellRoot.dockMenuItem.minimized) {
                                AppModel.minimizeWindow(wid)
                            } else {
                                AppModel.focusWindow(wid)
                            }
                            shellRoot.dockMenuOpen = false
                        }
                    }
                }

                // Open / New Window
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 32
                    radius: 9
                    color: newWinMa.containsMouse ? shellRoot.appTheme.accentSoft : "transparent"

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left
                        anchors.leftMargin: 10
                        text: shellRoot.dockMenuItem.running === true ? "New Window" : "Open"
                        font.family: shellRoot.appTheme.fontFamily
                        font.pixelSize: 12
                        font.weight: Font.Medium
                        color: newWinMa.containsMouse ? shellRoot.appTheme.accent : shellRoot.appTheme.textPrimary
                    }

                    MouseArea {
                        id: newWinMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            AppModel.launch(shellRoot.dockMenuItem.execCmd || "")
                            shellRoot.dockMenuOpen = false
                        }
                    }
                }

                // Pin / Unpin from Dock
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 32
                    radius: 9
                    color: pinMa.containsMouse ? shellRoot.appTheme.accentSoft : "transparent"

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left
                        anchors.leftMargin: 10
                        text: shellRoot.dockMenuItem.pinned === true ? "Unpin from Dock" : "Pin to Dock"
                        font.family: shellRoot.appTheme.fontFamily
                        font.pixelSize: 12
                        font.weight: Font.Medium
                        color: pinMa.containsMouse ? shellRoot.appTheme.accent : shellRoot.appTheme.textPrimary
                    }

                    MouseArea {
                        id: pinMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            AppModel.togglePin(shellRoot.dockMenuItem.appId || "")
                            shellRoot.dockMenuOpen = false
                        }
                    }
                }

                Rectangle {
                    visible: shellRoot.dockMenuItem.running === true
                    Layout.fillWidth: true
                    Layout.preferredHeight: 1
                    color: shellRoot.appTheme.glassDivider
                }

                // Close Window
                Rectangle {
                    visible: shellRoot.dockMenuItem.running === true
                    Layout.fillWidth: true
                    Layout.preferredHeight: 32
                    radius: 9
                    color: closeMa.containsMouse ? "#33EF4444" : "transparent"

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left
                        anchors.leftMargin: 10
                        text: "Close Window"
                        font.family: shellRoot.appTheme.fontFamily
                        font.pixelSize: 12
                        font.weight: Font.Medium
                        color: shellRoot.appTheme.danger
                    }

                    MouseArea {
                        id: closeMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            AppModel.closeWindow(shellRoot.dockMenuItem.windowId || 0)
                            shellRoot.dockMenuOpen = false
                        }
                    }
                }
            }
        }
    }

    // 3. Fullscreen Launcher Overlay surface
    property Window launcherWindow: Window {
        id: launcherWin
        visible: shellRoot.launcherOpen || liveLauncher.opacity > 0.01
        color: "transparent"
        flags: Qt.FramelessWindowHint
        width: Screen.width
        height: Screen.height

        Component.onCompleted: LayerHelper.configureLayerWindow(launcherWin, "launcher", -1)

        Launcher {
            id: liveLauncher
            anchors.fill: parent
            theme: shellRoot.appTheme
            open: shellRoot.launcherOpen
            onCloseRequested: shellRoot.launcherOpen = false
            onAppLaunched: function(execCmd) { AppModel.launch(execCmd) }
        }
    }

    // 4. Right-Edge Control Center surface
    property Window ccWindow: Window {
        id: ccWin
        visible: shellRoot.controlCenterOpen
        color: "transparent"
        flags: Qt.FramelessWindowHint
        width: 356
        height: Math.max(520, Screen.height - 110)

        Component.onCompleted: LayerHelper.configureLayerWindow(ccWin, "control-center", 0)

        ControlCenter {
            anchors.fill: parent
            theme: shellRoot.appTheme
            onCloseRequested: shellRoot.controlCenterOpen = false
        }
    }

    // 5. Top-Right Notification Popups surface
    property Window notificationWindow: Window {
        id: notifWin
        visible: NotificationManager.popups.length > 0
        color: "transparent"
        flags: Qt.FramelessWindowHint
        width: 352
        height: Math.max(96, liveNotifStack.implicitHeight + 16)

        Component.onCompleted: LayerHelper.configureLayerWindow(notifWin, "notifications", 0)

        NotificationStack {
            id: liveNotifStack
            anchors.top: parent.top
            anchors.right: parent.right
            theme: shellRoot.appTheme
        }
    }

    // 6. Floating Bottom-Center Volume / Brightness / Mic OSD surface
    property Window osdWindow: Window {
        id: osdWin
        visible: OsdManager.visible || liveOsd.opacity > 0.01
        color: "transparent"
        flags: Qt.FramelessWindowHint | Qt.WindowTransparentForInput
        width: 288
        height: 92

        Component.onCompleted: LayerHelper.configureLayerWindow(osdWin, "osd", 0)

        OsdPopup {
            id: liveOsd
            anchors.centerIn: parent
            theme: shellRoot.appTheme
        }
    }
}
