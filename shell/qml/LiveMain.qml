import QtQuick
import QtQuick.Window

QtObject {
    id: shellRoot

    property bool launcherOpen: false
    property bool controlCenterOpen: false

    property Theme appTheme: Theme {}

    // 1. Floating Bottom Dock surface
    property Window dockWindow: Window {
        id: dockWin
        visible: false
        color: "transparent"
        flags: Qt.FramelessWindowHint
        width: Math.max(460, liveDock.implicitWidth + 16)
        height: 70

        Component.onCompleted: {
            LayerHelper.configureLayerWindow(dockWin, "dock", 76)
            dockWin.visible = true
        }

        Dock {
            id: liveDock
            anchors.centerIn: parent
            theme: shellRoot.appTheme
            launcherOpen: shellRoot.launcherOpen
            controlCenterOpen: shellRoot.controlCenterOpen
            unreadNotifications: NotificationManager.historyCount
            onToggleLauncher: {
                shellRoot.controlCenterOpen = false
                shellRoot.launcherOpen = !shellRoot.launcherOpen
            }
            onToggleControlCenter: {
                shellRoot.launcherOpen = false
                shellRoot.controlCenterOpen = !shellRoot.controlCenterOpen
            }
            onLaunchApp: function(execCmd) { AppModel.launch(execCmd) }
        }
    }

    // 2. Fullscreen Launcher Overlay surface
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

    // 3. Right-Edge Control Center surface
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

    // 4. Top-Right Notification Popups surface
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

    // 5. Floating Bottom-Center Volume / Brightness / Mic OSD surface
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
