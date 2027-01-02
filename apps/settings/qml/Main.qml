import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ApplicationWindow {
    id: win

    visible: true
    width: 1020
    height: 680
    minimumWidth: 780
    minimumHeight: 520
    title: "Qwarks Settings"
    color: windowBg

    property string activePage: "appearance"
    property string toastText: ""
    property bool toastError: false

    readonly property bool dark: Settings.darkMode
    readonly property color accent: Settings.accentColor
    readonly property color accentSoft: Qt.rgba(accent.r, accent.g, accent.b, dark ? 0.22 : 0.14)
    readonly property color danger: "#F04E4E"
    readonly property color success: "#22C55E"
    readonly property color windowBg: dark ? "#0E1525" : "#F3F6FB"
    readonly property color sidebarBg: dark ? "#121B2E" : "#EBF0F8"
    readonly property color cardBg: dark ? "#18233A" : "#FFFFFF"
    readonly property color inputBg: dark ? "#0C1220" : "#F6F8FC"
    readonly property color hoverBg: dark ? "#22FFFFFF" : "#120F172A"
    readonly property color borderCol: dark ? "#24FFFFFF" : "#160F172A"
    readonly property color textPrimary: dark ? "#F2F6FC" : "#141B29"
    readonly property color textSecondary: dark ? "#92A3BE" : "#55627A"
    readonly property string uiFont: "Inter"

    onClosing: Qt.quit()

    Component.onCompleted: console.info("Qwarks Settings ready:", width + "x" + height)

    Connections {
        target: Settings
        function onStatusToast(msg, isErr) {
            win.toastText = msg
            win.toastError = isErr
            toastTimer.restart()
        }
    }

    Timer { id: toastTimer; interval: 2400; onTriggered: win.toastText = "" }

    // Reusable Settings Card container
    component SettingsCard: Rectangle {
        default property alias body: col.data
        Layout.fillWidth: true
        Layout.preferredHeight: col.implicitHeight + 28
        radius: 16
        color: win.cardBg
        border.width: 1
        border.color: win.borderCol

        ColumnLayout {
            id: col
            anchors.left: parent.left; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
            anchors.margins: 16
            spacing: 12
        }
    }

    // Reusable Toggle Pill Switch
    component PillSwitch: Rectangle {
        id: sw
        property bool checked: false
        signal toggled()

        Layout.preferredWidth: 44
        Layout.preferredHeight: 24
        radius: 12
        color: checked ? win.accent : win.borderCol
        Behavior on color { ColorAnimation { duration: 130 } }

        Rectangle {
            width: 18; height: 18; radius: 9; color: "#FFFFFF"
            anchors.verticalCenter: parent.verticalCenter
            x: sw.checked ? (parent.width - width - 3) : 3
            Behavior on x { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
        }

        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: sw.toggled() }
    }

    RowLayout {
        anchors.fill: parent
        spacing: 0

        // 1. Left Sidebar
        Rectangle {
            Layout.preferredWidth: 224
            Layout.fillHeight: true
            color: win.sidebarBg

            Rectangle { anchors.top: parent.top; anchors.bottom: parent.bottom; anchors.right: parent.right; width: 1; color: win.borderCol }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 12
                spacing: 6

                RowLayout {
                    Layout.fillWidth: true; Layout.leftMargin: 6; Layout.bottomMargin: 8; spacing: 10
                    Rectangle {
                        Layout.preferredWidth: 32; Layout.preferredHeight: 32; radius: 10
                        color: win.accent
                        Text { anchors.centerIn: parent; text: "⚙"; font.pixelSize: 16; color: "#FFFFFF" }
                    }
                    ColumnLayout {
                        spacing: 0
                        Text { text: "Qwarks Settings"; font.family: win.uiFont; font.pixelSize: 14; font.weight: Font.DemiBold; color: win.textPrimary }
                        Text { text: "Control Panel"; font.family: win.uiFont; font.pixelSize: 10; color: win.textSecondary }
                    }
                }

                Repeater {
                    model: [
                        { id: "appearance", label: "Appearance",       glyph: "◐" },
                        { id: "display",    label: "Display",          glyph: "▭" },
                        { id: "network",    label: "Network & Wi-Fi",  glyph: "◉" },
                        { id: "bluetooth",  label: "Bluetooth",        glyph: "ᛒ" },
                        { id: "sound",      label: "Sound",            glyph: "))" },
                        { id: "power",      label: "Power & Idle",     glyph: "⚡" },
                        { id: "datetime",   label: "Date & Time",      glyph: "◷" },
                        { id: "shortcuts",  label: "Shortcuts & Apps", glyph: "⌘" },
                        { id: "about",      label: "About Qwarks",     glyph: "ℹ" }
                    ]

                    delegate: Rectangle {
                        required property var modelData
                        readonly property bool active: win.activePage === modelData.id

                        Layout.fillWidth: true
                        Layout.preferredHeight: 36
                        radius: 10
                        color: active ? win.accentSoft : (nMa.containsMouse ? win.hoverBg : "transparent")

                        RowLayout {
                            anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10; spacing: 10
                            Text { text: modelData.glyph; font.family: win.uiFont; font.pixelSize: 13; font.weight: Font.Bold; color: active ? win.accent : win.textSecondary; Layout.preferredWidth: 18; horizontalAlignment: Text.AlignHCenter }
                            Text { Layout.fillWidth: true; text: modelData.label; font.family: win.uiFont; font.pixelSize: 13; font.weight: active ? Font.DemiBold : Font.Normal; color: active ? win.accent : win.textPrimary; elide: Text.ElideRight }
                        }

                        MouseArea { id: nMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.activePage = modelData.id }
                    }
                }

                Item { Layout.fillHeight: true }
            }
        }

        // 2. Right Settings Page Content
        Flickable {
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentHeight: pageCol.implicitHeight + 48
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            ColumnLayout {
                id: pageCol
                anchors.left: parent.left; anchors.right: parent.right
                anchors.margins: 24
                spacing: 16

                // === APPEARANCE ===
                ColumnLayout {
                    visible: win.activePage === "appearance"
                    Layout.fillWidth: true; spacing: 14

                    Text { text: "Appearance & Frosted Glass"; font.family: win.uiFont; font.pixelSize: 22; font.weight: Font.DemiBold; color: win.textPrimary }

                    SettingsCard {
                        RowLayout {
                            Layout.fillWidth: true
                            ColumnLayout {
                                spacing: 2
                                Text { text: "Dark Glass Theme"; font.family: win.uiFont; font.pixelSize: 13; font.weight: Font.DemiBold; color: win.textPrimary }
                                Text { text: "Use dark frosted surfaces across Qwarks Shell and native apps"; font.family: win.uiFont; font.pixelSize: 11; color: win.textSecondary }
                            }
                            Item { Layout.fillWidth: true }
                            PillSwitch { checked: Settings.darkMode; onToggled: Settings.darkMode = !Settings.darkMode }
                        }

                        Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: win.borderCol }

                        Text { text: "Accent Color"; font.family: win.uiFont; font.pixelSize: 13; font.weight: Font.DemiBold; color: win.textPrimary }

                        RowLayout {
                            spacing: 12
                            Repeater {
                                model: ["#2697FF", "#6366F1", "#14B8A6", "#22C55E", "#F59E0B", "#EC4899"]
                                delegate: Rectangle {
                                    required property string modelData
                                    readonly property bool sel: Settings.accentColor.toLowerCase() === modelData.toLowerCase()
                                    Layout.preferredWidth: 30; Layout.preferredHeight: 30; radius: 15
                                    color: modelData
                                    border.width: sel ? 3 : 1; border.color: sel ? win.textPrimary : win.borderCol
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Settings.accentColor = modelData }
                                }
                            }
                        }
                    }

                    SettingsCard {
                        Text { text: "Wayfire Compositor Glass Effects"; font.family: win.uiFont; font.pixelSize: 14; font.weight: Font.DemiBold; color: win.textPrimary }

                        RowLayout {
                            Layout.fillWidth: true
                            Text { text: "Window Opacity"; font.family: win.uiFont; font.pixelSize: 12; color: win.textPrimary; Layout.preferredWidth: 130 }
                            Slider { Layout.fillWidth: true; from: 60; to: 100; stepSize: 1; value: Settings.windowOpacity; onMoved: Settings.windowOpacity = Math.round(value) }
                            Text { text: Settings.windowOpacity + "%"; font.family: win.uiFont; font.pixelSize: 12; font.weight: Font.DemiBold; color: win.accent; Layout.preferredWidth: 42; horizontalAlignment: Text.AlignRight }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            Text { text: "Kawase Blur Radius"; font.family: win.uiFont; font.pixelSize: 12; color: win.textPrimary; Layout.preferredWidth: 130 }
                            Slider { Layout.fillWidth: true; from: 0; to: 12; stepSize: 1; value: Settings.blurRadius; onMoved: Settings.blurRadius = Math.round(value) }
                            Text { text: Settings.blurRadius + " px"; font.family: win.uiFont; font.pixelSize: 12; font.weight: Font.DemiBold; color: win.accent; Layout.preferredWidth: 42; horizontalAlignment: Text.AlignRight }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            Item { Layout.fillWidth: true }
                            Rectangle {
                                Layout.preferredHeight: 34; Layout.preferredWidth: 158; radius: 10; color: win.accent
                                Text { anchors.centerIn: parent; text: "Apply to Wayfire"; font.family: win.uiFont; font.pixelSize: 12; font.weight: Font.DemiBold; color: "#FFFFFF" }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Settings.applyWayfireSettings() }
                            }
                        }
                    }
                }

                // === DISPLAY ===
                ColumnLayout {
                    visible: win.activePage === "display"
                    Layout.fillWidth: true; spacing: 14

                    Text { text: "Display & Brightness"; font.family: win.uiFont; font.pixelSize: 22; font.weight: Font.DemiBold; color: win.textPrimary }

                    SettingsCard {
                        RowLayout {
                            Layout.fillWidth: true
                            Text { text: "Screen Brightness"; font.family: win.uiFont; font.pixelSize: 13; font.weight: Font.DemiBold; color: win.textPrimary; Layout.preferredWidth: 140 }
                            Slider { Layout.fillWidth: true; enabled: Settings.hasBacklight; from: 5; to: 100; stepSize: 1; value: Settings.brightness; onMoved: Settings.brightness = Math.round(value) }
                            Text { text: Settings.hasBacklight ? (Settings.brightness + "%") : "N/A"; font.family: win.uiFont; font.pixelSize: 12; font.weight: Font.DemiBold; color: Settings.hasBacklight ? win.accent : win.textSecondary; Layout.preferredWidth: 42; horizontalAlignment: Text.AlignRight }
                        }
                        Text {
                            visible: !Settings.hasBacklight
                            text: "No hardware backlight detected (normal on VMs and external monitors; works automatically on laptops)."
                            font.family: win.uiFont; font.pixelSize: 11; color: win.textSecondary; wrapMode: Text.WordWrap; Layout.fillWidth: true
                        }
                    }

                    SettingsCard {
                        Text { text: "Connected Outputs"; font.family: win.uiFont; font.pixelSize: 14; font.weight: Font.DemiBold; color: win.textPrimary }
                        Repeater {
                            model: Settings.displays
                            delegate: RowLayout {
                                required property var modelData
                                Layout.fillWidth: true
                                Text { text: modelData.name; font.family: win.uiFont; font.pixelSize: 13; font.weight: Font.DemiBold; color: win.textPrimary }
                                Item { Layout.fillWidth: true }
                                Text { text: modelData.resolution + " · " + modelData.refresh + " · Scale " + modelData.scale; font.family: win.uiFont; font.pixelSize: 12; color: win.textSecondary }
                            }
                        }
                    }
                }

                // === NETWORK & WI-FI ===
                ColumnLayout {
                    visible: win.activePage === "network"
                    Layout.fillWidth: true; spacing: 14

                    RowLayout {
                        Layout.fillWidth: true
                        Text { text: "Network & Wi-Fi"; font.family: win.uiFont; font.pixelSize: 22; font.weight: Font.DemiBold; color: win.textPrimary }
                        Item { Layout.fillWidth: true }
                        Rectangle {
                            Layout.preferredHeight: 30; Layout.preferredWidth: 94; radius: 8; color: win.cardBg; border.width: 1; border.color: win.borderCol
                            Text { anchors.centerIn: parent; text: "↻ Scan"; font.family: win.uiFont; font.pixelSize: 12; color: win.textPrimary }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Settings.scanWifi() }
                        }
                    }

                    SettingsCard {
                        RowLayout {
                            Layout.fillWidth: true
                            ColumnLayout {
                                spacing: 2
                                Text { text: "Wi-Fi Radio"; font.family: win.uiFont; font.pixelSize: 13; font.weight: Font.DemiBold; color: win.textPrimary }
                                Text { text: Settings.activeWifi; font.family: win.uiFont; font.pixelSize: 11; color: win.textSecondary }
                            }
                            Item { Layout.fillWidth: true }
                            PillSwitch { checked: Settings.wifiEnabled; onToggled: Settings.toggleWifi() }
                        }
                    }

                    SettingsCard {
                        Text { text: "Network Interfaces"; font.family: win.uiFont; font.pixelSize: 14; font.weight: Font.DemiBold; color: win.textPrimary }
                        Repeater {
                            model: Settings.networkInterfaces
                            delegate: RowLayout {
                                required property var modelData
                                Layout.fillWidth: true
                                Rectangle { Layout.preferredWidth: 8; Layout.preferredHeight: 8; radius: 4; color: modelData.up ? win.success : win.textSecondary }
                                Text { text: modelData.name; font.family: win.uiFont; font.pixelSize: 12; font.weight: Font.Medium; color: win.textPrimary }
                                Item { Layout.fillWidth: true }
                                Text { text: modelData.ip; font.family: "monospace"; font.pixelSize: 12; color: win.textSecondary }
                            }
                        }
                    }

                    SettingsCard {
                        visible: Settings.wifiNetworks.length > 0
                        Text { text: "Available Wi-Fi Networks"; font.family: win.uiFont; font.pixelSize: 14; font.weight: Font.DemiBold; color: win.textPrimary }
                        Repeater {
                            model: Settings.wifiNetworks
                            delegate: Rectangle {
                                required property var modelData
                                Layout.fillWidth: true
                                Layout.preferredHeight: 46
                                radius: 10
                                color: wifiRowMa.containsMouse ? win.inputBg : "transparent"
                                border.width: modelData.active ? 1 : 0
                                border.color: win.accent

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 10
                                    anchors.rightMargin: 10
                                    spacing: 10

                                    ColumnLayout {
                                        spacing: 1
                                        Layout.fillWidth: true
                                        Text {
                                            text: modelData.ssid
                                            font.family: win.uiFont
                                            font.pixelSize: 13
                                            font.weight: modelData.active ? Font.DemiBold : Font.Medium
                                            color: modelData.active ? win.accent : win.textPrimary
                                            elide: Text.ElideRight
                                            Layout.fillWidth: true
                                        }
                                        Text {
                                            text: (modelData.active ? "Connected · " : "") + (modelData.band ? (modelData.band + " · ") : "") + modelData.security + " · Signal " + modelData.signal + "%"
                                            font.family: win.uiFont
                                            font.pixelSize: 11
                                            color: win.textSecondary
                                        }
                                    }

                                    Rectangle {
                                        Layout.preferredHeight: 28
                                        Layout.preferredWidth: modelData.active ? 92 : 78
                                        radius: 8
                                        color: modelData.active ? "transparent" : win.accent
                                        border.width: modelData.active ? 1 : 0
                                        border.color: win.borderCol

                                        Text {
                                            anchors.centerIn: parent
                                            text: modelData.active ? "Disconnect" : "Connect"
                                            font.family: win.uiFont
                                            font.pixelSize: 11
                                            font.weight: Font.DemiBold
                                            color: modelData.active ? win.textPrimary : "#FFFFFF"
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                if (modelData.active) {
                                                    Settings.disconnectWifi(modelData.ssid)
                                                } else if (modelData.security === "Open" || modelData.security === "--") {
                                                    Settings.connectWifi(modelData.ssid, "")
                                                } else {
                                                    wifiDialog.targetSsid = modelData.ssid
                                                    wifiDialog.targetSecurity = modelData.security
                                                    wifiPwdInput.text = ""
                                                    wifiDialog.open = true
                                                    wifiPwdInput.forceActiveFocus()
                                                }
                                            }
                                        }
                                    }
                                }

                                MouseArea {
                                    id: wifiRowMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    acceptedButtons: Qt.NoButton
                                }
                            }
                        }
                    }
                }

                // === BLUETOOTH ===
                ColumnLayout {
                    visible: win.activePage === "bluetooth"
                    Layout.fillWidth: true; spacing: 14

                    Text { text: "Bluetooth"; font.family: win.uiFont; font.pixelSize: 22; font.weight: Font.DemiBold; color: win.textPrimary }

                    SettingsCard {
                        RowLayout {
                            Layout.fillWidth: true
                            ColumnLayout {
                                spacing: 2
                                Text { text: "Bluetooth Adapter"; font.family: win.uiFont; font.pixelSize: 13; font.weight: Font.DemiBold; color: win.textPrimary }
                                Text { text: Settings.bluetoothEnabled ? "Powered on" : "Powered off"; font.family: win.uiFont; font.pixelSize: 11; color: win.textSecondary }
                            }
                            Item { Layout.fillWidth: true }
                            PillSwitch { checked: Settings.bluetoothEnabled; onToggled: Settings.toggleBluetooth() }
                        }
                    }

                    SettingsCard {
                        Text { text: "Known Devices"; font.family: win.uiFont; font.pixelSize: 14; font.weight: Font.DemiBold; color: win.textPrimary }
                        Repeater {
                            model: Settings.bluetoothDevices
                            delegate: RowLayout {
                                required property var modelData
                                Layout.fillWidth: true
                                Text { text: modelData.name; font.family: win.uiFont; font.pixelSize: 13; color: win.textPrimary }
                                Item { Layout.fillWidth: true }
                                Text { text: modelData.mac; font.family: "monospace"; font.pixelSize: 11; color: win.textSecondary }
                                Rectangle {
                                    Layout.preferredHeight: 26; Layout.preferredWidth: 74; radius: 7; color: win.accent
                                    Text { anchors.centerIn: parent; text: "Connect"; font.family: win.uiFont; font.pixelSize: 11; font.weight: Font.Medium; color: "#FFFFFF" }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Settings.connectBluetooth(modelData.mac) }
                                }
                            }
                        }
                        Text { visible: Settings.bluetoothDevices.length === 0; text: "No paired Bluetooth devices found"; font.family: win.uiFont; font.pixelSize: 12; color: win.textSecondary }
                    }
                }

                // === SOUND ===
                ColumnLayout {
                    visible: win.activePage === "sound"
                    Layout.fillWidth: true; spacing: 14

                    Text { text: "Sound & PipeWire Audio"; font.family: win.uiFont; font.pixelSize: 22; font.weight: Font.DemiBold; color: win.textPrimary }

                    SettingsCard {
                        RowLayout {
                            Layout.fillWidth: true
                            Text { text: "Output Volume"; font.family: win.uiFont; font.pixelSize: 13; font.weight: Font.DemiBold; color: win.textPrimary; Layout.preferredWidth: 130 }
                            Slider { Layout.fillWidth: true; from: 0; to: 100; stepSize: 1; value: Settings.volume; onMoved: Settings.volume = Math.round(value) }
                            Text { text: Settings.muted ? "Muted" : (Settings.volume + "%"); font.family: win.uiFont; font.pixelSize: 12; font.weight: Font.DemiBold; color: Settings.muted ? win.danger : win.accent; Layout.preferredWidth: 46; horizontalAlignment: Text.AlignRight }
                        }
                        RowLayout {
                            Layout.fillWidth: true
                            Text { text: "Mute Output"; font.family: win.uiFont; font.pixelSize: 12; color: win.textPrimary }
                            Item { Layout.fillWidth: true }
                            PillSwitch { checked: Settings.muted; onToggled: Settings.muted = !Settings.muted }
                        }
                        Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: win.borderCol }
                        RowLayout {
                            Layout.fillWidth: true
                            Text { text: "Mute Microphone"; font.family: win.uiFont; font.pixelSize: 12; color: win.textPrimary }
                            Item { Layout.fillWidth: true }
                            PillSwitch { checked: Settings.micMuted; onToggled: Settings.micMuted = !Settings.micMuted }
                        }
                    }
                }

                // === POWER & IDLE ===
                ColumnLayout {
                    visible: win.activePage === "power"
                    Layout.fillWidth: true; spacing: 14

                    Text { text: "Power & Idle"; font.family: win.uiFont; font.pixelSize: 22; font.weight: Font.DemiBold; color: win.textPrimary }

                    SettingsCard {
                        RowLayout {
                            Layout.fillWidth: true
                            Text { text: "Power Status"; font.family: win.uiFont; font.pixelSize: 13; font.weight: Font.DemiBold; color: win.textPrimary }
                            Item { Layout.fillWidth: true }
                            Text { text: Settings.hasBattery ? (Settings.batteryPercent + "% · " + Settings.batteryStatus) : Settings.batteryStatus; font.family: win.uiFont; font.pixelSize: 12; color: win.accent }
                        }
                        Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: win.borderCol }
                        RowLayout {
                            Layout.fillWidth: true
                            Text { text: "Turn off screen after"; font.family: win.uiFont; font.pixelSize: 12; color: win.textPrimary; Layout.preferredWidth: 160 }
                            Slider { Layout.fillWidth: true; from: 1; to: 60; stepSize: 1; value: Settings.dpmsMinutes; onMoved: Settings.dpmsMinutes = Math.round(value) }
                            Text { text: Settings.dpmsMinutes + " min"; font.family: win.uiFont; font.pixelSize: 12; color: win.accent; Layout.preferredWidth: 52; horizontalAlignment: Text.AlignRight }
                        }
                        RowLayout {
                            Layout.fillWidth: true
                            Text { text: "Lock screen after"; font.family: win.uiFont; font.pixelSize: 12; color: win.textPrimary; Layout.preferredWidth: 160 }
                            Slider { Layout.fillWidth: true; from: 1; to: 60; stepSize: 1; value: Settings.lockMinutes; onMoved: Settings.lockMinutes = Math.round(value) }
                            Text { text: Settings.lockMinutes + " min"; font.family: win.uiFont; font.pixelSize: 12; color: win.accent; Layout.preferredWidth: 52; horizontalAlignment: Text.AlignRight }
                        }
                        RowLayout {
                            Layout.fillWidth: true
                            Item { Layout.fillWidth: true }
                            Rectangle {
                                Layout.preferredHeight: 34; Layout.preferredWidth: 146; radius: 10; color: win.accent
                                Text { anchors.centerIn: parent; text: "Save Idle Policy"; font.family: win.uiFont; font.pixelSize: 12; font.weight: Font.DemiBold; color: "#FFFFFF" }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Settings.applyWayfireSettings() }
                            }
                        }
                    }
                }

                // === DATE & TIME ===
                ColumnLayout {
                    visible: win.activePage === "datetime"
                    Layout.fillWidth: true; spacing: 14

                    property string tzFilter: ""

                    RowLayout {
                        Layout.fillWidth: true
                        Text { text: "Date & Time"; font.family: win.uiFont; font.pixelSize: 22; font.weight: Font.DemiBold; color: win.textPrimary }
                        Item { Layout.fillWidth: true }
                        Rectangle {
                            Layout.preferredHeight: 30; Layout.preferredWidth: 96; radius: 8; color: win.cardBg; border.width: 1; border.color: win.borderCol
                            Text { anchors.centerIn: parent; text: "↻ Refresh"; font.family: win.uiFont; font.pixelSize: 12; color: win.textPrimary }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Settings.refreshDateTime() }
                        }
                    }

                    // Live clock hero card
                    SettingsCard {
                        RowLayout {
                            Layout.fillWidth: true; spacing: 16
                            ColumnLayout {
                                spacing: 2; Layout.fillWidth: true
                                Text {
                                    text: Settings.currentTimeText
                                    font.family: "monospace"; font.pixelSize: 34; font.weight: Font.DemiBold; color: win.textPrimary
                                }
                                Text {
                                    text: Settings.currentDateText + "  ·  " + Settings.timeZone
                                    font.family: win.uiFont; font.pixelSize: 12; color: win.textSecondary
                                }
                            }
                            Rectangle {
                                Layout.preferredHeight: 28; Layout.preferredWidth: syncLbl.implicitWidth + 20; radius: 14
                                color: Settings.ntpEnabled ? (win.dark ? "#123524" : "#DCFCE7") : win.inputBg
                                Text {
                                    id: syncLbl
                                    anchors.centerIn: parent
                                    text: Settings.ntpEnabled ? (Settings.ntpSynced ? "✓ Network Synced" : "Network Time On") : "Manual Mode"
                                    font.family: win.uiFont; font.pixelSize: 11; font.weight: Font.DemiBold
                                    color: Settings.ntpEnabled ? win.success : win.textSecondary
                                }
                            }
                        }
                    }

                    // Automatic Network Time (NTP) toggle
                    SettingsCard {
                        RowLayout {
                            Layout.fillWidth: true
                            ColumnLayout {
                                spacing: 2; Layout.fillWidth: true
                                Text { text: "Automatic Network Time (NTP)"; font.family: win.uiFont; font.pixelSize: 13; font.weight: Font.DemiBold; color: win.textPrimary }
                                Text { text: "Automatically synchronize your system clock over the internet via systemd-timesyncd"; font.family: win.uiFont; font.pixelSize: 11; color: win.textSecondary; wrapMode: Text.WordWrap; Layout.fillWidth: true }
                            }
                            PillSwitch {
                                checked: Settings.ntpEnabled
                                onToggled: Settings.setNtpEnabled(!Settings.ntpEnabled)
                            }
                        }
                    }

                    // Manual Date & Time card
                    SettingsCard {
                        Text { text: "Set Date & Time Manually"; font.family: win.uiFont; font.pixelSize: 14; font.weight: Font.DemiBold; color: win.textPrimary }
                        Text {
                            visible: Settings.ntpEnabled
                            text: "Turn off Automatic Network Time above to set the clock manually (or clicking Apply will switch to manual automatically)."
                            font.family: win.uiFont; font.pixelSize: 11; color: win.textSecondary; wrapMode: Text.WordWrap; Layout.fillWidth: true
                        }
                        RowLayout {
                            Layout.fillWidth: true; spacing: 10
                            ColumnLayout {
                                Layout.fillWidth: true; spacing: 4
                                Text { text: "Date (YYYY-MM-DD)"; font.family: win.uiFont; font.pixelSize: 11; color: win.textSecondary }
                                Rectangle {
                                    Layout.fillWidth: true; Layout.preferredHeight: 36; radius: 9
                                    color: win.inputBg; border.width: 1; border.color: manualDateInput.activeFocus ? win.accent : win.borderCol
                                    TextInput {
                                        id: manualDateInput
                                        anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10
                                        verticalAlignment: TextInput.AlignVCenter
                                        text: Settings.currentDateIso
                                        color: win.textPrimary; font.family: "monospace"; font.pixelSize: 13; selectByMouse: true
                                    }
                                }
                            }
                            ColumnLayout {
                                Layout.fillWidth: true; spacing: 4
                                Text { text: "Time (HH:MM:SS, 24-hour)"; font.family: win.uiFont; font.pixelSize: 11; color: win.textSecondary }
                                Rectangle {
                                    Layout.fillWidth: true; Layout.preferredHeight: 36; radius: 9
                                    color: win.inputBg; border.width: 1; border.color: manualTimeInput.activeFocus ? win.accent : win.borderCol
                                    TextInput {
                                        id: manualTimeInput
                                        anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10
                                        verticalAlignment: TextInput.AlignVCenter
                                        text: Settings.currentTimeIso
                                        color: win.textPrimary; font.family: "monospace"; font.pixelSize: 13; selectByMouse: true
                                    }
                                }
                            }
                        }
                        RowLayout {
                            Layout.fillWidth: true; spacing: 8
                            Rectangle {
                                Layout.preferredHeight: 32; Layout.preferredWidth: 132; radius: 9
                                color: "transparent"; border.width: 1; border.color: win.borderCol
                                Text { anchors.centerIn: parent; text: "Fill Current Time"; font.family: win.uiFont; font.pixelSize: 11; color: win.textPrimary }
                                MouseArea {
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        manualDateInput.text = Settings.currentDateIso
                                        manualTimeInput.text = Settings.currentTimeIso
                                    }
                                }
                            }
                            Item { Layout.fillWidth: true }
                            Rectangle {
                                Layout.preferredHeight: 34; Layout.preferredWidth: 152; radius: 10; color: win.accent
                                Text { anchors.centerIn: parent; text: "Apply Date & Time"; font.family: win.uiFont; font.pixelSize: 12; font.weight: Font.DemiBold; color: "#FFFFFF" }
                                MouseArea {
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: Settings.setManualDateTime(manualDateInput.text, manualTimeInput.text)
                                }
                            }
                        }
                    }

                    // Time Zone picker
                    SettingsCard {
                        RowLayout {
                            Layout.fillWidth: true
                            Text { text: "Time Zone"; font.family: win.uiFont; font.pixelSize: 14; font.weight: Font.DemiBold; color: win.textPrimary }
                            Item { Layout.fillWidth: true }
                            Text { text: Settings.timeZone; font.family: "monospace"; font.pixelSize: 12; color: win.accent }
                        }

                        Rectangle {
                            Layout.fillWidth: true; Layout.preferredHeight: 34; radius: 9
                            color: win.inputBg; border.width: 1; border.color: tzSearchInput.activeFocus ? win.accent : win.borderCol
                            TextInput {
                                id: tzSearchInput
                                anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10
                                verticalAlignment: TextInput.AlignVCenter
                                color: win.textPrimary; font.family: win.uiFont; font.pixelSize: 12; selectByMouse: true
                                Text {
                                    anchors.fill: parent; verticalAlignment: Text.AlignVCenter
                                    text: "Filter time zones (e.g. America/New_York, Europe/London, Tokyo)..."
                                    color: win.textSecondary; visible: tzSearchInput.text.length === 0; font.family: win.uiFont; font.pixelSize: 12
                                }
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true; Layout.preferredHeight: 200; radius: 10
                            color: win.inputBg; border.width: 1; border.color: win.borderCol; clip: true

                            ListView {
                                anchors.fill: parent; anchors.margins: 6; spacing: 2; clip: true
                                model: {
                                    var q = tzSearchInput.text.trim().toLowerCase()
                                    var all = Settings.availableTimeZones
                                    if (q.length === 0) return all.slice(0, 80)
                                    var out = []
                                    for (var i = 0; i < all.length; ++i) {
                                        if (all[i].toLowerCase().indexOf(q) >= 0) {
                                            out.push(all[i])
                                            if (out.length >= 80) break
                                        }
                                    }
                                    return out
                                }
                                delegate: Rectangle {
                                    required property string modelData
                                    readonly property bool selected: modelData === Settings.timeZone
                                    width: ListView.view.width; height: 32; radius: 7
                                    color: selected ? win.accentSoft : (tzRowMa.containsMouse ? win.hoverBg : "transparent")
                                    RowLayout {
                                        anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10
                                        Text {
                                            text: modelData
                                            font.family: win.uiFont; font.pixelSize: 12
                                            font.weight: selected ? Font.DemiBold : Font.Normal
                                            color: selected ? win.accent : win.textPrimary
                                            Layout.fillWidth: true; elide: Text.ElideRight
                                        }
                                        Text { visible: selected; text: "✓"; color: win.accent; font.bold: true }
                                    }
                                    MouseArea {
                                        id: tzRowMa
                                        anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onClicked: Settings.setTimeZone(modelData)
                                    }
                                }
                            }
                        }
                    }
                }

                // === SHORTCUTS & DEFAULT APPS ===
                ColumnLayout {
                    visible: win.activePage === "shortcuts"
                    Layout.fillWidth: true; spacing: 14

                    Text { text: "Keyboard Shortcuts & Default Apps"; font.family: win.uiFont; font.pixelSize: 22; font.weight: Font.DemiBold; color: win.textPrimary }

                    SettingsCard {
                        Text { text: "Wayfire Global Shortcuts"; font.family: win.uiFont; font.pixelSize: 14; font.weight: Font.DemiBold; color: win.textPrimary }
                        Repeater {
                            model: Settings.shortcuts
                            delegate: RowLayout {
                                required property var modelData
                                Layout.fillWidth: true
                                Text { text: modelData.desc; font.family: win.uiFont; font.pixelSize: 12; color: win.textPrimary }
                                Item { Layout.fillWidth: true }
                                Rectangle {
                                    Layout.preferredHeight: 24; Layout.preferredWidth: kT.implicitWidth + 14; radius: 6
                                    color: win.inputBg; border.width: 1; border.color: win.borderCol
                                    Text { id: kT; anchors.centerIn: parent; text: modelData.keys; font.family: "monospace"; font.pixelSize: 11; color: win.accent }
                                }
                            }
                        }
                    }

                    SettingsCard {
                        Text { text: "Qwarks Native Default Apps"; font.family: win.uiFont; font.pixelSize: 14; font.weight: Font.DemiBold; color: win.textPrimary }
                        Repeater {
                            model: Settings.defaultApps
                            delegate: RowLayout {
                                required property var modelData
                                Layout.fillWidth: true
                                Text { text: modelData.role; font.family: win.uiFont; font.pixelSize: 12; color: win.textSecondary }
                                Item { Layout.fillWidth: true }
                                Text { text: modelData.app; font.family: "monospace"; font.pixelSize: 12; font.weight: Font.Medium; color: win.textPrimary }
                            }
                        }
                    }
                }

                // === ABOUT QWARKS ===
                ColumnLayout {
                    visible: win.activePage === "about"
                    Layout.fillWidth: true; spacing: 14

                    Text { text: "About Qwarks"; font.family: win.uiFont; font.pixelSize: 22; font.weight: Font.DemiBold; color: win.textPrimary }

                    SettingsCard {
                        RowLayout {
                            Layout.fillWidth: true; spacing: 16
                            Rectangle {
                                Layout.preferredWidth: 64; Layout.preferredHeight: 64; radius: 18
                                gradient: Gradient {
                                    GradientStop { position: 0.0; color: "#38ACFF" }
                                    GradientStop { position: 1.0; color: "#0073F0" }
                                }
                                Text { anchors.centerIn: parent; text: "Q"; font.family: win.uiFont; font.pixelSize: 32; font.weight: Font.Bold; color: "#FFFFFF" }
                            }
                            ColumnLayout {
                                spacing: 3
                                Text { text: Settings.systemInfo.distro; font.family: win.uiFont; font.pixelSize: 20; font.weight: Font.DemiBold; color: win.textPrimary }
                                Text { text: "A lightweight, frosted-glass Wayland Linux desktop"; font.family: win.uiFont; font.pixelSize: 12; color: win.textSecondary }
                            }
                        }

                        Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: win.borderCol }

                        Repeater {
                            model: [
                                { k: "Desktop Environment", v: Settings.systemInfo.desktop },
                                { k: "Upstream Base",       v: Settings.systemInfo.base },
                                { k: "Kernel",              v: Settings.systemInfo.kernel },
                                { k: "Architecture",        v: Settings.systemInfo.arch },
                                { k: "Hostname",            v: Settings.systemInfo.hostname },
                                { k: "Processor",           v: Settings.systemInfo.cpu },
                                { k: "Memory",              v: Settings.systemInfo.memory },
                                { k: "System Disk",         v: Settings.systemInfo.disk }
                            ]
                            delegate: RowLayout {
                                required property var modelData
                                Layout.fillWidth: true
                                Text { text: modelData.k; font.family: win.uiFont; font.pixelSize: 12; color: win.textSecondary; Layout.preferredWidth: 160 }
                                Text { Layout.fillWidth: true; horizontalAlignment: Text.AlignRight; text: modelData.v; font.family: win.uiFont; font.pixelSize: 12; font.weight: Font.Medium; color: win.textPrimary; elide: Text.ElideRight }
                            }
                        }
                    }
                }
            }
        }
    }

    // In-app Wi-Fi Password Dialog
    Rectangle {
        id: wifiDialog
        anchors.fill: parent
        visible: open
        enabled: open
        z: 90
        color: "#800B111C"

        property bool open: false
        property string targetSsid: ""
        property string targetSecurity: ""
        property bool showPwd: false

        MouseArea { anchors.fill: parent; onClicked: wifiDialog.open = false }

        Rectangle {
            anchors.centerIn: parent
            width: 380
            height: wifiDlgCol.implicitHeight + 40
            radius: 16
            color: win.cardBg
            border.width: 1
            border.color: win.borderCol

            MouseArea { anchors.fill: parent }

            ColumnLayout {
                id: wifiDlgCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.margins: 20
                spacing: 12

                Text {
                    text: "Connect to " + wifiDialog.targetSsid
                    font.family: win.uiFont
                    font.pixelSize: 16
                    font.weight: Font.DemiBold
                    color: win.textPrimary
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }

                Text {
                    text: "Enter the Wi-Fi password (" + wifiDialog.targetSecurity + "). Leave blank to use a saved password."
                    font.family: win.uiFont
                    font.pixelSize: 11
                    color: win.textSecondary
                    wrapMode: Text.WordWrap
                    Layout.fillWidth: true
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 38
                    radius: 10
                    color: win.inputBg
                    border.width: 1
                    border.color: wifiPwdInput.activeFocus ? win.accent : win.borderCol

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 8
                        spacing: 6

                        TextInput {
                            id: wifiPwdInput
                            Layout.fillWidth: true
                            color: win.textPrimary
                            font.family: win.uiFont
                            font.pixelSize: 13
                            echoMode: wifiDialog.showPwd ? TextInput.Normal : TextInput.Password
                            selectByMouse: true
                            clip: true
                            onAccepted: {
                                Settings.connectWifi(wifiDialog.targetSsid, wifiPwdInput.text)
                                wifiDialog.open = false
                            }
                        }

                        Text {
                            text: wifiDialog.showPwd ? "Hide" : "Show"
                            font.family: win.uiFont
                            font.pixelSize: 11
                            font.weight: Font.Medium
                            color: win.accent
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: wifiDialog.showPwd = !wifiDialog.showPwd
                            }
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    Item { Layout.fillWidth: true }

                    Rectangle {
                        Layout.preferredHeight: 34; Layout.preferredWidth: 82; radius: 9
                        color: "transparent"; border.width: 1; border.color: win.borderCol
                        Text { anchors.centerIn: parent; text: "Cancel"; font.family: win.uiFont; font.pixelSize: 12; color: win.textPrimary }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: wifiDialog.open = false }
                    }

                    Rectangle {
                        Layout.preferredHeight: 34; Layout.preferredWidth: 96; radius: 9
                        color: win.accent
                        Text { anchors.centerIn: parent; text: "Connect"; font.family: win.uiFont; font.pixelSize: 12; font.weight: Font.DemiBold; color: "#FFFFFF" }
                        MouseArea {
                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                Settings.connectWifi(wifiDialog.targetSsid, wifiPwdInput.text)
                                wifiDialog.open = false
                            }
                        }
                    }
                }
            }
        }
    }

    Rectangle {
        visible: win.toastText.length > 0
        z: 100
        anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom; anchors.bottomMargin: 20
        height: 34; width: tLbl.implicitWidth + 28; radius: 17
        color: win.toastError ? win.danger : (win.dark ? "#E61E2940" : "#E6141B29")
        Text { id: tLbl; anchors.centerIn: parent; text: win.toastText; font.family: win.uiFont; font.pixelSize: 12; color: "#FFFFFF" }
    }

    Shortcut { sequence: "Ctrl+Q"; onActivated: Qt.quit() }
}
