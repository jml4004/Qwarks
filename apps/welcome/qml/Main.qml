import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ApplicationWindow {
    id: win
    width: 980
    height: 670
    minimumWidth: 820
    minimumHeight: 580
    visible: true
    title: "Welcome to Qwarks"
    color: darkMode ? "#12161E" : "#F2F5FA"

    property int step: 0 // 0=Welcome, 1=Network, 2=Choose Apps, 3=Review & Install, 4=All Set
    property string pendingWifiSsid: ""
    property bool showWifiPassword: false
    readonly property bool darkMode: welcomeBackend.darkMode

    readonly property color bgMain: darkMode ? "#12161E" : "#F2F5FA"
    readonly property color bgPanel: darkMode ? "#1A202B" : "#FFFFFF"
    readonly property color bgCard: darkMode ? "#222938" : "#F7F9FC"
    readonly property color borderCol: darkMode ? "#2C3547" : "#E2E8F0"
    readonly property color textPrimary: darkMode ? "#F1F5F9" : "#0F172A"
    readonly property color textSecondary: darkMode ? "#94A3B8" : "#64748B"
    readonly property color accent: darkMode ? "#2697FF" : "#0081FF"
    readonly property color successCol: "#10B981"
    readonly property color dangerCol: "#EF4444"

    onClosing: Qt.quit()

    Shortcut {
        sequence: "Ctrl+Q"
        onActivated: Qt.quit()
    }

    Component.onCompleted: {
        console.log("qwarks-welcome ready: step=" + win.step + " selected=" + welcomeBackend.selectedCount)
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        // ── Top Stepper Header ──────────────────────────────────────────────
        Rectangle {
            Layout.fillWidth: true
            height: 64
            color: win.bgPanel

            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: win.borderCol }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 24
                anchors.rightMargin: 24
                spacing: 14

                // Brand badge
                RowLayout {
                    spacing: 10
                    Rectangle {
                        width: 34; height: 34; radius: 10; color: win.accent
                        Text {
                            anchors.centerIn: parent
                            text: "Q"
                            color: "#FFFFFF"
                            font.pixelSize: 18
                            font.weight: Font.Bold
                        }
                    }
                    ColumnLayout {
                        spacing: 0
                        Text {
                            text: "Qwarks Welcome"
                            color: win.textPrimary
                            font.pixelSize: 15
                            font.weight: Font.DemiBold
                        }
                        Text {
                            text: welcomeBackend.distroVersion
                            color: win.textSecondary
                            font.pixelSize: 11
                        }
                    }
                }

                Item { Layout.fillWidth: true }

                // Step pills
                RowLayout {
                    spacing: 6
                    Repeater {
                        model: ["1. Welcome", "2. Network", "3. Choose Apps", "4. Install", "5. Finish"]
                        delegate: Rectangle {
                            required property int index
                            required property string modelData
                            readonly property bool active: win.step === index
                            readonly property bool done: win.step > index
                            height: 30
                            radius: 15
                            implicitWidth: stepLbl.implicitWidth + 24
                            color: active
                                   ? win.accent
                                   : (done ? (win.darkMode ? "#123524" : "#DCFCE7") : win.bgCard)
                            border.color: active ? win.accent : win.borderCol
                            border.width: active ? 0 : 1

                            Text {
                                id: stepLbl
                                anchors.centerIn: parent
                                text: modelData
                                color: active
                                       ? "#FFFFFF"
                                       : (done ? (win.darkMode ? "#4ADE80" : "#15803D") : win.textSecondary)
                                font.pixelSize: 12
                                font.weight: active ? Font.DemiBold : Font.Medium
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (!welcomeBackend.installing) win.step = index
                                }
                            }
                        }
                    }
                }

                Item { Layout.fillWidth: true }

                // Light/Dark toggle
                Rectangle {
                    width: 34; height: 34; radius: 9
                    color: themeMa.containsMouse ? win.bgCard : "transparent"
                    border.color: win.borderCol; border.width: 1
                    Text {
                        anchors.centerIn: parent
                        text: win.darkMode ? "☀" : "☾"
                        color: win.textPrimary
                        font.pixelSize: 14
                    }
                    MouseArea {
                        id: themeMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: welcomeBackend.darkMode = !welcomeBackend.darkMode
                    }
                }
            }
        }

        // ── Main Step Body ──────────────────────────────────────────────────
        StackLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            currentIndex: win.step

            // ════════════════════════════════════════════════════════════════
            // STEP 0: WELCOME HERO & THEME PICKER
            // ════════════════════════════════════════════════════════════════
            Item {
                ColumnLayout {
                    anchors.centerIn: parent
                    width: Math.min(parent.width - 72, 780)
                    spacing: 22

                    // Hero banner card
                    Rectangle {
                        Layout.fillWidth: true
                        height: 176
                        radius: 20
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0.0; color: "#0066E0" }
                            GradientStop { position: 1.0; color: "#2697FF" }
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: 28
                            spacing: 24

                            Rectangle {
                                width: 84; height: 84; radius: 24
                                color: "#33FFFFFF"
                                border.color: "#66FFFFFF"
                                border.width: 1.5
                                Text {
                                    anchors.centerIn: parent
                                    text: "Q"
                                    color: "#FFFFFF"
                                    font.pixelSize: 44
                                    font.weight: Font.Bold
                                }
                            }

                            ColumnLayout {
                                spacing: 6
                                Layout.fillWidth: true
                                Text {
                                    text: "Welcome to Qwarks"
                                    color: "#FFFFFF"
                                    font.pixelSize: 30
                                    font.weight: Font.Bold
                                }
                                Text {
                                    text: "A clean, fast Wayland desktop built with 15 native Qt 6 apps. Let's pick your favorite browser, office suite, and everyday apps in seconds."
                                    color: "#E0F2FE"
                                    font.pixelSize: 13
                                    wrapMode: Text.WordWrap
                                    Layout.fillWidth: true
                                }
                            }
                        }
                    }

                    // Theme selection cards
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 10

                        Text {
                            text: "CHOOSE YOUR LOOK"
                            color: win.textSecondary
                            font.pixelSize: 11
                            font.weight: Font.DemiBold
                            font.letterSpacing: 0.8
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 14

                            Repeater {
                                model: [
                                    { dark: false, title: "Frosted Light", desc: "Bright, airy glass surfaces inspired by Deepin", swatchBg: "#F3F5F8", swatchCard: "#FFFFFF", swatchText: "#0F172A" },
                                    { dark: true,  title: "Midnight Dark", desc: "Calm low-glare slate with crisp cerulean accents", swatchBg: "#12161E", swatchCard: "#1E2533", swatchText: "#F1F5F9" }
                                ]
                                delegate: Rectangle {
                                    required property var modelData
                                    readonly property bool active: win.darkMode === modelData.dark
                                    Layout.fillWidth: true
                                    height: 110
                                    radius: 14
                                    color: win.bgPanel
                                    border.width: active ? 2 : 1
                                    border.color: active ? win.accent : win.borderCol

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.margins: 16
                                        spacing: 14

                                        // Mini desktop preview swatch
                                        Rectangle {
                                            width: 82; height: 64; radius: 10
                                            color: modelData.swatchBg
                                            border.color: win.borderCol; border.width: 1
                                            Rectangle {
                                                anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
                                                anchors.margins: 8; height: 28; radius: 6
                                                color: modelData.swatchCard
                                            }
                                            Rectangle {
                                                anchors.bottom: parent.bottom; anchors.horizontalCenter: parent.horizontalCenter
                                                anchors.bottomMargin: 7; width: 44; height: 10; radius: 5
                                                color: win.accent
                                            }
                                        }

                                        ColumnLayout {
                                            spacing: 4
                                            Layout.fillWidth: true
                                            Text {
                                                text: modelData.title
                                                color: win.textPrimary
                                                font.pixelSize: 15
                                                font.weight: Font.DemiBold
                                            }
                                            Text {
                                                text: modelData.desc
                                                color: win.textSecondary
                                                font.pixelSize: 12
                                                wrapMode: Text.WordWrap
                                                Layout.fillWidth: true
                                            }
                                        }

                                        Rectangle {
                                            width: 24; height: 24; radius: 12
                                            color: active ? win.accent : "transparent"
                                            border.color: active ? win.accent : win.borderCol
                                            border.width: 1.5
                                            Text {
                                                anchors.centerIn: parent
                                                visible: active
                                                text: "✓"
                                                color: "#FFFFFF"
                                                font.pixelSize: 12
                                                font.bold: true
                                            }
                                        }
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: welcomeBackend.darkMode = modelData.dark
                                    }
                                }
                            }
                        }
                    }

                    // Included native suite strip
                    Rectangle {
                        Layout.fillWidth: true
                        height: 68
                        radius: 14
                        color: win.bgPanel
                        border.color: win.borderCol
                        border.width: 1

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 18
                            anchors.rightMargin: 18
                            spacing: 12

                            Text {
                                text: "Already included:"
                                color: win.textPrimary
                                font.pixelSize: 12
                                font.weight: Font.DemiBold
                            }
                            Text {
                                text: "Files · Terminal · Horizon Mail · Editor · Calculator · Photos · Music · Videos · Settings · Monitor · Store · Capture · Clock · Notes · Archive"
                                color: win.textSecondary
                                font.pixelSize: 12
                                wrapMode: Text.WordWrap
                                Layout.fillWidth: true
                            }
                        }
                    }
                }
            }

            // ════════════════════════════════════════════════════════════════
            // STEP 1: CONNECT TO NETWORK (WI-FI / ETHERNET)
            // ════════════════════════════════════════════════════════════════
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.margins: 24
                spacing: 14

                // Live connection status banner
                Rectangle {
                    Layout.fillWidth: true
                    height: 72
                    radius: 14
                    color: welcomeBackend.networkConnected
                           ? (win.darkMode ? "#123524" : "#ECFDF5")
                           : (win.darkMode ? "#2E2414" : "#FFFBEB")
                    border.width: 1
                    border.color: welcomeBackend.networkConnected
                                  ? (win.darkMode ? "#166534" : "#A7F3D0")
                                  : (win.darkMode ? "#78350F" : "#FDE68A")

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 18
                        anchors.rightMargin: 18
                        spacing: 14

                        Rectangle {
                            width: 40; height: 40; radius: 20
                            color: welcomeBackend.networkConnected ? win.successCol : "#F59E0B"
                            Text {
                                anchors.centerIn: parent
                                text: welcomeBackend.networkConnected ? "✓" : "!"
                                color: "#FFFFFF"
                                font.pixelSize: 18
                                font.bold: true
                            }
                        }

                        ColumnLayout {
                            spacing: 2
                            Layout.fillWidth: true
                            Text {
                                text: welcomeBackend.networkConnected ? "Internet Connected" : "Connect to the Internet"
                                color: win.textPrimary
                                font.pixelSize: 15
                                font.weight: Font.DemiBold
                            }
                            Text {
                                text: welcomeBackend.connectionSummary
                                color: win.textSecondary
                                font.pixelSize: 12
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                        }

                        // Wi-Fi toggle
                        Rectangle {
                            height: 34; radius: 9; implicitWidth: wifiToggleLbl.implicitWidth + 24
                            color: welcomeBackend.wifiEnabled ? win.accent : win.bgPanel
                            border.color: welcomeBackend.wifiEnabled ? win.accent : win.borderCol
                            border.width: 1
                            Text {
                                id: wifiToggleLbl
                                anchors.centerIn: parent
                                text: welcomeBackend.wifiEnabled ? "Wi-Fi: On" : "Wi-Fi: Off"
                                color: welcomeBackend.wifiEnabled ? "#FFFFFF" : win.textPrimary
                                font.pixelSize: 12
                                font.weight: Font.Medium
                            }
                            MouseArea {
                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                onClicked: welcomeBackend.toggleWifi()
                            }
                        }

                        // Refresh scan button
                        Rectangle {
                            height: 34; radius: 9; implicitWidth: 96
                            color: refreshNetMa.containsMouse ? win.bgCard : win.bgPanel
                            border.color: win.borderCol; border.width: 1
                            Text {
                                anchors.centerIn: parent
                                text: welcomeBackend.wifiScanning ? "Scanning..." : "↻ Refresh"
                                color: win.textPrimary
                                font.pixelSize: 12
                                font.weight: Font.Medium
                            }
                            MouseArea {
                                id: refreshNetMa
                                anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: welcomeBackend.refreshNetwork()
                            }
                        }
                    }
                }

                // Inline Wi-Fi password entry card (when connecting to a secured SSID)
                Rectangle {
                    visible: win.pendingWifiSsid.length > 0
                    Layout.fillWidth: true
                    implicitHeight: pwdCol.implicitHeight + 24
                    radius: 14
                    color: win.bgPanel
                    border.color: win.accent
                    border.width: 1.5

                    ColumnLayout {
                        id: pwdCol
                        anchors.fill: parent
                        anchors.margins: 14
                        spacing: 10

                        RowLayout {
                            Layout.fillWidth: true
                            Text {
                                text: "Enter password for \"" + win.pendingWifiSsid + "\""
                                color: win.textPrimary
                                font.pixelSize: 13
                                font.weight: Font.DemiBold
                                Layout.fillWidth: true
                            }
                            Text {
                                text: "Cancel"
                                color: win.textSecondary
                                font.pixelSize: 12
                                MouseArea {
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        win.pendingWifiSsid = ""
                                        wifiPwdField.text = ""
                                    }
                                }
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10

                            TextField {
                                id: wifiPwdField
                                Layout.fillWidth: true
                                height: 38
                                placeholderText: "Wi-Fi security key / passphrase"
                                echoMode: win.showWifiPassword ? TextInput.Normal : TextInput.Password
                                color: win.textPrimary
                                placeholderTextColor: win.textSecondary
                                font.pixelSize: 13
                                background: Rectangle {
                                    radius: 9
                                    color: win.bgCard
                                    border.color: wifiPwdField.activeFocus ? win.accent : win.borderCol
                                    border.width: 1
                                }
                                onAccepted: {
                                    if (text.length > 0) {
                                        welcomeBackend.connectWifi(win.pendingWifiSsid, text)
                                        win.pendingWifiSsid = ""
                                        text = ""
                                    }
                                }
                            }

                            Rectangle {
                                height: 38; radius: 9; implicitWidth: 64
                                color: win.bgCard
                                border.color: win.borderCol; border.width: 1
                                Text {
                                    anchors.centerIn: parent
                                    text: win.showWifiPassword ? "Hide" : "Show"
                                    color: win.textSecondary
                                    font.pixelSize: 12
                                }
                                MouseArea {
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: win.showWifiPassword = !win.showWifiPassword
                                }
                            }

                            Rectangle {
                                height: 38; radius: 9; implicitWidth: 112
                                color: wifiPwdField.text.length > 0 ? win.accent : win.borderCol
                                Text {
                                    anchors.centerIn: parent
                                    text: "Connect"
                                    color: "#FFFFFF"
                                    font.pixelSize: 12
                                    font.weight: Font.DemiBold
                                }
                                MouseArea {
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    enabled: wifiPwdField.text.length > 0 && !welcomeBackend.wifiConnecting
                                    onClicked: {
                                        welcomeBackend.connectWifi(win.pendingWifiSsid, wifiPwdField.text)
                                        win.pendingWifiSsid = ""
                                        wifiPwdField.text = ""
                                    }
                                }
                            }
                        }
                    }
                }

                // Connection action feedback banner
                Text {
                    visible: welcomeBackend.wifiStatusMessage.length > 0
                    text: welcomeBackend.wifiStatusMessage
                    color: welcomeBackend.wifiStatusError ? win.dangerCol : win.accent
                    font.pixelSize: 12
                    font.weight: Font.Medium
                    wrapMode: Text.WordWrap
                    Layout.fillWidth: true
                }

                // Available Wi-Fi Networks List
                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: 14
                    color: win.bgPanel
                    border.color: win.borderCol
                    border.width: 1
                    clip: true

                    ColumnLayout {
                        anchors.fill: parent
                        spacing: 0

                        Rectangle {
                            Layout.fillWidth: true
                            height: 38
                            color: win.bgCard
                            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: win.borderCol }
                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 16
                                anchors.rightMargin: 16
                                Text {
                                    text: "AVAILABLE WI-FI NETWORKS"
                                    color: win.textSecondary
                                    font.pixelSize: 11
                                    font.weight: Font.DemiBold
                                    font.letterSpacing: 0.7
                                }
                                Item { Layout.fillWidth: true }
                                Text {
                                    text: welcomeBackend.wifiNetworks.length + " found"
                                    color: win.textSecondary
                                    font.pixelSize: 11
                                }
                            }
                        }

                        ListView {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            clip: true
                            model: welcomeBackend.wifiNetworks
                            spacing: 0

                            delegate: Rectangle {
                                required property var modelData
                                required property int index
                                width: ListView.view.width
                                height: 58
                                color: netRowMa.containsMouse ? win.bgCard : "transparent"

                                Rectangle { anchors.bottom: parent.bottom; anchors.left: parent.left; anchors.right: parent.right; anchors.leftMargin: 16; anchors.rightMargin: 16; height: 1; color: win.borderCol; opacity: 0.6 }

                                MouseArea {
                                    id: netRowMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 16
                                    anchors.rightMargin: 16
                                    spacing: 12

                                    // Signal strength badge
                                    Rectangle {
                                        width: 36; height: 36; radius: 10
                                        color: modelData.active
                                               ? (win.darkMode ? "#123524" : "#DCFCE7")
                                               : win.bgCard
                                        border.color: modelData.active ? win.successCol : win.borderCol
                                        border.width: 1
                                        Text {
                                            anchors.centerIn: parent
                                            text: modelData.signal + "%"
                                            color: modelData.active ? win.successCol : win.textPrimary
                                            font.pixelSize: 10
                                            font.weight: Font.DemiBold
                                        }
                                    }

                                    ColumnLayout {
                                        spacing: 2
                                        Layout.fillWidth: true
                                        RowLayout {
                                            spacing: 8
                                            Text {
                                                text: modelData.ssid
                                                color: win.textPrimary
                                                font.pixelSize: 13
                                                font.weight: modelData.active ? Font.Bold : Font.Medium
                                                elide: Text.ElideRight
                                            }
                                            Rectangle {
                                                visible: modelData.band && modelData.band.length > 0
                                                height: 18; radius: 9
                                                implicitWidth: bandTxt.implicitWidth + 12
                                                color: win.darkMode ? "#1E293B" : "#E0F2FE"
                                                Text {
                                                    id: bandTxt
                                                    anchors.centerIn: parent
                                                    text: modelData.band || ""
                                                    color: win.accent
                                                    font.pixelSize: 10
                                                    font.weight: Font.DemiBold
                                                }
                                            }
                                            Rectangle {
                                                visible: modelData.active
                                                height: 18; radius: 9
                                                implicitWidth: connBadgeTxt.implicitWidth + 12
                                                color: win.darkMode ? "#123524" : "#DCFCE7"
                                                Text {
                                                    id: connBadgeTxt
                                                    anchors.centerIn: parent
                                                    text: "Connected"
                                                    color: win.successCol
                                                    font.pixelSize: 10
                                                    font.weight: Font.DemiBold
                                                }
                                            }
                                        }
                                        Text {
                                            text: modelData.security === "Open" ? "Open network" : ("Secured (" + modelData.security + ")")
                                            color: win.textSecondary
                                            font.pixelSize: 11
                                        }
                                    }

                                    Rectangle {
                                        height: 32; radius: 8
                                        implicitWidth: 96
                                        color: modelData.active ? "transparent" : win.accent
                                        border.color: modelData.active ? win.borderCol : win.accent
                                        border.width: 1
                                        Text {
                                            anchors.centerIn: parent
                                            text: modelData.active ? "Disconnect" : (welcomeBackend.wifiConnecting ? "..." : "Connect")
                                            color: modelData.active ? win.textPrimary : "#FFFFFF"
                                            font.pixelSize: 12
                                            font.weight: Font.Medium
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            enabled: !welcomeBackend.wifiConnecting
                                            onClicked: {
                                                if (modelData.active) {
                                                    welcomeBackend.disconnectWifi(modelData.ssid)
                                                } else if (modelData.security === "Open") {
                                                    welcomeBackend.connectWifi(modelData.ssid, "")
                                                } else {
                                                    win.pendingWifiSsid = modelData.ssid
                                                    wifiPwdField.text = ""
                                                    wifiPwdField.forceActiveFocus()
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            Label {
                                anchors.centerIn: parent
                                visible: welcomeBackend.wifiNetworks.length === 0
                                text: welcomeBackend.wifiScanning
                                      ? "Scanning for Wi-Fi networks..."
                                      : (welcomeBackend.networkConnected
                                         ? "Connected via Ethernet — you're ready to choose apps!"
                                         : "No Wi-Fi networks found. Plug in Ethernet or click Refresh.")
                                color: win.textSecondary
                                font.pixelSize: 13
                            }
                        }
                    }
                }
            }

            // ════════════════════════════════════════════════════════════════
            // STEP 2: CHOOSE YOUR APPS (BROWSERS, OFFICE, CREATIVE, DEV...)
            // ════════════════════════════════════════════════════════════════
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 0

                // Starter presets & category bar
                Rectangle {
                    Layout.fillWidth: true
                    height: 98
                    color: win.bgMain

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 24
                        anchors.rightMargin: 24
                        anchors.topMargin: 14
                        anchors.bottomMargin: 8
                        spacing: 10

                        // Presets row
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            Text {
                                text: "Quick Bundles:"
                                color: win.textSecondary
                                font.pixelSize: 12
                                font.weight: Font.Medium
                            }

                            Repeater {
                                model: ["Home Essentials", "Office & Work", "Creator Studio", "Developer"]
                                delegate: Rectangle {
                                    required property string modelData
                                    height: 28; radius: 14
                                    implicitWidth: preLbl.implicitWidth + 20
                                    color: preMa.containsMouse ? (win.darkMode ? "#1E3A5F" : "#EBF5FF") : win.bgPanel
                                    border.color: preMa.containsMouse ? win.accent : win.borderCol
                                    border.width: 1
                                    Text {
                                        id: preLbl
                                        anchors.centerIn: parent
                                        text: modelData
                                        color: preMa.containsMouse ? win.accent : win.textPrimary
                                        font.pixelSize: 11
                                        font.weight: Font.Medium
                                    }
                                    MouseArea {
                                        id: preMa
                                        anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onClicked: welcomeBackend.applyPreset(modelData)
                                    }
                                }
                            }

                            Item { Layout.fillWidth: true }

                            Rectangle {
                                visible: welcomeBackend.selectedCount > 0
                                height: 28; radius: 14; implicitWidth: 74
                                color: "transparent"
                                border.color: win.borderCol; border.width: 1
                                Text {
                                    anchors.centerIn: parent
                                    text: "Clear (" + welcomeBackend.selectedCount + ")"
                                    color: win.textSecondary
                                    font.pixelSize: 11
                                }
                                MouseArea {
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: welcomeBackend.clearSelection()
                                }
                            }
                        }

                        // Category tabs
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            Repeater {
                                model: welcomeBackend.categories
                                delegate: Rectangle {
                                    required property string modelData
                                    readonly property bool active: welcomeBackend.activeCategory === modelData
                                    height: 34; radius: 9
                                    implicitWidth: catLbl.implicitWidth + 24
                                    color: active ? win.accent : win.bgPanel
                                    border.color: active ? win.accent : win.borderCol
                                    border.width: active ? 0 : 1

                                    Text {
                                        id: catLbl
                                        anchors.centerIn: parent
                                        text: modelData
                                        color: active ? "#FFFFFF" : win.textPrimary
                                        font.pixelSize: 12
                                        font.weight: active ? Font.DemiBold : Font.Medium
                                    }

                                    MouseArea {
                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        onClicked: welcomeBackend.activeCategory = modelData
                                    }
                                }
                            }

                            Item { Layout.fillWidth: true }
                        }
                    }
                }

                // App selection grid
                ScrollView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    contentWidth: availableWidth

                    GridLayout {
                        width: parent.width - 48
                        x: 24
                        columns: 2
                        columnSpacing: 14
                        rowSpacing: 14

                        Repeater {
                            model: welcomeBackend.visibleApps
                            delegate: Rectangle {
                                required property var modelData
                                Layout.fillWidth: true
                                height: 108
                                radius: 14
                                color: modelData.selected
                                       ? (win.darkMode ? "#1A2E47" : "#F0F8FF")
                                       : win.bgPanel
                                border.width: modelData.selected ? 2 : 1
                                border.color: modelData.selected ? win.accent : win.borderCol

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.margins: 14
                                    spacing: 14

                                    // Colored monogram icon
                                    Rectangle {
                                        width: 48; height: 48; radius: 13
                                        color: modelData.color
                                        Text {
                                            anchors.centerIn: parent
                                            text: modelData.badge
                                            color: "#FFFFFF"
                                            font.pixelSize: 16
                                            font.weight: Font.Bold
                                        }
                                    }

                                    ColumnLayout {
                                        spacing: 4
                                        Layout.fillWidth: true

                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: 6
                                            Text {
                                                text: modelData.name
                                                color: win.textPrimary
                                                font.pixelSize: 14
                                                font.weight: Font.DemiBold
                                            }
                                            Rectangle {
                                                height: 18; radius: 5
                                                implicitWidth: srcLbl.implicitWidth + 10
                                                color: modelData.source === "APT"
                                                       ? (win.darkMode ? "#1E293B" : "#E2E8F0")
                                                       : (win.darkMode ? "#2E1E4A" : "#EDE9FE")
                                                Text {
                                                    id: srcLbl
                                                    anchors.centerIn: parent
                                                    text: modelData.source
                                                    color: modelData.source === "APT"
                                                           ? win.textSecondary
                                                           : (win.darkMode ? "#C4B5FD" : "#6D28D9")
                                                    font.pixelSize: 9
                                                    font.weight: Font.DemiBold
                                                }
                                            }
                                            Rectangle {
                                                visible: modelData.installed
                                                height: 18; radius: 5
                                                implicitWidth: instLbl.implicitWidth + 10
                                                color: win.darkMode ? "#123524" : "#DCFCE7"
                                                Text {
                                                    id: instLbl
                                                    anchors.centerIn: parent
                                                    text: "✓ Installed"
                                                    color: win.darkMode ? "#4ADE80" : "#15803D"
                                                    font.pixelSize: 9
                                                    font.weight: Font.DemiBold
                                                }
                                            }
                                            Item { Layout.fillWidth: true }
                                        }

                                        Text {
                                            text: modelData.description
                                            color: win.textSecondary
                                            font.pixelSize: 12
                                            wrapMode: Text.WordWrap
                                            maximumLineCount: 2
                                            elide: Text.ElideRight
                                            Layout.fillWidth: true
                                        }
                                    }

                                    // Selection checkbox
                                    Rectangle {
                                        width: 24; height: 24; radius: 7
                                        color: modelData.selected ? win.accent : "transparent"
                                        border.color: modelData.selected ? win.accent : win.borderCol
                                        border.width: 1.5
                                        Text {
                                            anchors.centerIn: parent
                                            visible: modelData.selected
                                            text: "✓"
                                            color: "#FFFFFF"
                                            font.pixelSize: 13
                                            font.bold: true
                                        }
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: welcomeBackend.toggleApp(modelData.id)
                                }
                            }
                        }
                    }
                }
            }

            // ════════════════════════════════════════════════════════════════
            // STEP 3: REVIEW & INSTALL
            // ════════════════════════════════════════════════════════════════
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.margins: 24
                spacing: 14

                // Offline reminder banner
                Rectangle {
                    visible: !welcomeBackend.networkConnected && welcomeBackend.selectedCount > 0
                    Layout.fillWidth: true
                    height: 44
                    radius: 10
                    color: win.darkMode ? "#2E2414" : "#FFFBEB"
                    border.color: win.darkMode ? "#78350F" : "#FDE68A"
                    border.width: 1
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 14
                        anchors.rightMargin: 14
                        Text {
                            text: "You appear to be offline — connect to Wi-Fi or Ethernet before installing apps."
                            color: win.textPrimary
                            font.pixelSize: 12
                            Layout.fillWidth: true
                        }
                        Rectangle {
                            height: 28; radius: 7; implicitWidth: 134
                            color: win.accent
                            Text { anchors.centerIn: parent; text: "Connect Network"; color: "#FFFFFF"; font.pixelSize: 11; font.weight: Font.DemiBold }
                            MouseArea {
                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    win.step = 1
                                    welcomeBackend.refreshNetwork()
                                }
                            }
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12
                    ColumnLayout {
                        spacing: 2
                        Layout.fillWidth: true
                        Text {
                            text: welcomeBackend.selectedCount > 0
                                  ? ("Ready to Install " + welcomeBackend.selectedCount + " App" + (welcomeBackend.selectedCount === 1 ? "" : "s"))
                                  : "No Extra Apps Selected"
                            color: win.textPrimary
                            font.pixelSize: 20
                            font.weight: Font.DemiBold
                        }
                        Text {
                            text: welcomeBackend.installStatus
                            color: welcomeBackend.installFinished
                                   ? (welcomeBackend.installSuccess ? win.successCol : win.dangerCol)
                                   : win.textSecondary
                            font.pixelSize: 12
                        }
                    }

                    Rectangle {
                        visible: welcomeBackend.selectedCount > 0 && !welcomeBackend.installing
                        height: 36; radius: 9; implicitWidth: 124
                        color: win.bgPanel; border.color: win.borderCol; border.width: 1
                        Text { anchors.centerIn: parent; text: "Copy Command"; color: win.textPrimary; font.pixelSize: 12; font.weight: Font.Medium }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: welcomeBackend.copyInstallCommand() }
                    }

                    Rectangle {
                        visible: welcomeBackend.selectedCount > 0
                        height: 36; radius: 9; implicitWidth: 164
                        color: welcomeBackend.installing ? win.dangerCol : win.accent
                        Text {
                            anchors.centerIn: parent
                            text: welcomeBackend.installing ? "Cancel Install" : "Install Selected Apps"
                            color: "#FFFFFF"
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                        }
                        MouseArea {
                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (welcomeBackend.installing) welcomeBackend.cancelInstall()
                                else welcomeBackend.startInstall()
                            }
                        }
                    }
                }

                // Selected apps chips wrap
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: Math.max(66, Math.min(130, selectedFlow.implicitHeight + 24))
                    radius: 12
                    color: win.bgPanel
                    border.color: win.borderCol
                    border.width: 1
                    clip: true

                    Flow {
                        id: selectedFlow
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 8

                        Repeater {
                            model: welcomeBackend.selectedApps
                            delegate: Rectangle {
                                required property var modelData
                                height: 32; radius: 16
                                implicitWidth: chipRow.implicitWidth + 20
                                color: win.bgCard
                                border.color: win.borderCol; border.width: 1

                                RowLayout {
                                    id: chipRow
                                    anchors.centerIn: parent
                                    spacing: 6
                                    Rectangle {
                                        width: 18; height: 18; radius: 9; color: modelData.color
                                        Text { anchors.centerIn: parent; text: modelData.badge; color: "#FFFFFF"; font.pixelSize: 8; font.bold: true }
                                    }
                                    Text { text: modelData.name; color: win.textPrimary; font.pixelSize: 12; font.weight: Font.Medium }
                                    Text {
                                        visible: !welcomeBackend.installing
                                        text: "✕"
                                        color: win.textSecondary
                                        font.pixelSize: 11
                                        MouseArea {
                                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                            onClicked: welcomeBackend.toggleApp(modelData.id)
                                        }
                                    }
                                }
                            }
                        }

                        Text {
                            visible: welcomeBackend.selectedCount === 0
                            text: "Go back to Step 3 to pick browsers, office suites, or tools — or click Continue to finish setup."
                            color: win.textSecondary
                            font.pixelSize: 12
                        }
                    }
                }

                // Command preview & live installation console
                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: 12
                    color: "#0F141D"
                    border.color: win.borderCol
                    border.width: 1
                    clip: true

                    ColumnLayout {
                        anchors.fill: parent
                        spacing: 0

                        Rectangle {
                            Layout.fillWidth: true
                            height: 32
                            color: "#18202E"
                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 14
                                anchors.rightMargin: 14
                                Text {
                                    text: welcomeBackend.installing ? "● Installing packages..." : "Installation Console"
                                    color: welcomeBackend.installing ? "#38BDF8" : "#94A3B8"
                                    font.pixelSize: 11
                                    font.weight: Font.DemiBold
                                }
                                Item { Layout.fillWidth: true }
                                Text {
                                    text: "APT + Flathub"
                                    color: "#64748B"
                                    font.pixelSize: 10
                                }
                            }
                        }

                        ScrollView {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            clip: true
                            TextArea {
                                readOnly: true
                                selectByMouse: true
                                wrapMode: TextArea.WrapAnywhere
                                color: "#E2E8F0"
                                font.family: "monospace"
                                font.pixelSize: 12
                                padding: 14
                                background: Item {}
                                text: welcomeBackend.installLog.length > 0
                                      ? welcomeBackend.installLog
                                      : (welcomeBackend.installCommandPreview + "\n\nClick 'Install Selected Apps' above to install with administrator permission, or copy this command into Qwarks Terminal.")
                            }
                        }
                    }
                }
            }

            // ════════════════════════════════════════════════════════════════
            // STEP 3: ALL SET & QUICK LAUNCH
            // ════════════════════════════════════════════════════════════════
            Item {
                ColumnLayout {
                    anchors.centerIn: parent
                    width: Math.min(parent.width - 72, 740)
                    spacing: 22

                    ColumnLayout {
                        Layout.alignment: Qt.AlignHCenter
                        spacing: 8

                        Rectangle {
                            Layout.alignment: Qt.AlignHCenter
                            width: 68; height: 68; radius: 34
                            color: win.darkMode ? "#123524" : "#DCFCE7"
                            Text {
                                anchors.centerIn: parent
                                text: "✓"
                                color: win.successCol
                                font.pixelSize: 32
                                font.bold: true
                            }
                        }
                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: "You're All Set!"
                            color: win.textPrimary
                            font.pixelSize: 26
                            font.weight: Font.Bold
                        }
                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: "You can install more software anytime from Qwarks Software Center or customize your desktop in Settings."
                            color: win.textSecondary
                            font.pixelSize: 13
                        }
                    }

                    // Quick launch tiles
                    GridLayout {
                        Layout.fillWidth: true
                        columns: 3
                        columnSpacing: 12
                        rowSpacing: 12

                        Repeater {
                            model: [
                                { bin: "qwarks-settings", badge: "ST", color: "#0081FF", title: "System Settings", desc: "Display, Wi-Fi, sound & blur" },
                                { bin: "qwarks-store",    badge: "SW", color: "#10B981", title: "Software Center", desc: "Browse & update Qwarks apps" },
                                { bin: "qwarks-files",    badge: "FL", color: "#F59E0B", title: "File Explorer",   desc: "Browse files & drives" },
                                { bin: "qwarks-terminal", badge: ">_", color: "#334155", title: "Terminal",        desc: "Fast native Wayland shell" },
                                { bin: "qwarks-notes",    badge: "NT", color: "#8B5CF6", title: "Notes",           desc: "Markdown notebook" },
                                { bin: "qwarks-monitor",  badge: "MN", color: "#EC4899", title: "System Monitor",  desc: "Live CPU, RAM & processes" }
                            ]
                            delegate: Rectangle {
                                required property var modelData
                                Layout.fillWidth: true
                                height: 84
                                radius: 14
                                color: tileMa.containsMouse ? win.bgCard : win.bgPanel
                                border.color: tileMa.containsMouse ? win.accent : win.borderCol
                                border.width: 1

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.margins: 14
                                    spacing: 12
                                    Rectangle {
                                        width: 40; height: 40; radius: 11; color: modelData.color
                                        Text { anchors.centerIn: parent; text: modelData.badge; color: "#FFFFFF"; font.pixelSize: 13; font.bold: true }
                                    }
                                    ColumnLayout {
                                        spacing: 2
                                        Layout.fillWidth: true
                                        Text { text: modelData.title; color: win.textPrimary; font.pixelSize: 13; font.weight: Font.DemiBold }
                                        Text { text: modelData.desc; color: win.textSecondary; font.pixelSize: 11; elide: Text.ElideRight; Layout.fillWidth: true }
                                    }
                                }

                                MouseArea {
                                    id: tileMa
                                    anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: welcomeBackend.launchQwarksApp(modelData.bin)
                                }
                            }
                        }
                    }
                }
            }
        }

        // ── Bottom Navigation Footer ────────────────────────────────────────
        Rectangle {
            Layout.fillWidth: true
            height: 62
            color: win.bgPanel

            Rectangle { anchors.top: parent.top; width: parent.width; height: 1; color: win.borderCol }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 24
                anchors.rightMargin: 24
                spacing: 12

                // Show on startup checkbox
                RowLayout {
                    spacing: 8
                    Rectangle {
                        width: 20; height: 20; radius: 6
                        color: welcomeBackend.showOnStartup ? win.accent : "transparent"
                        border.color: welcomeBackend.showOnStartup ? win.accent : win.borderCol
                        border.width: 1.5
                        Text {
                            anchors.centerIn: parent
                            visible: welcomeBackend.showOnStartup
                            text: "✓"
                            color: "#FFFFFF"
                            font.pixelSize: 11
                            font.bold: true
                        }
                        MouseArea {
                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            onClicked: welcomeBackend.showOnStartup = !welcomeBackend.showOnStartup
                        }
                    }
                    Text {
                        text: "Show Welcome on startup"
                        color: win.textSecondary
                        font.pixelSize: 12
                        MouseArea {
                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            onClicked: welcomeBackend.showOnStartup = !welcomeBackend.showOnStartup
                        }
                    }
                }

                Item { Layout.fillWidth: true }

                // Back button
                Rectangle {
                    visible: win.step > 0 && !welcomeBackend.installing
                    height: 36; radius: 9; implicitWidth: 88
                    color: backMa.containsMouse ? win.bgCard : "transparent"
                    border.color: win.borderCol; border.width: 1
                    Text { anchors.centerIn: parent; text: "← Back"; color: win.textPrimary; font.pixelSize: 12; font.weight: Font.Medium }
                    MouseArea {
                        id: backMa
                        anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: win.step = Math.max(0, win.step - 1)
                    }
                }

                // Primary Next / Finish button
                Rectangle {
                    visible: !welcomeBackend.installing
                    height: 36; radius: 9
                    implicitWidth: nextLbl.implicitWidth + 32
                    color: win.accent
                    Text {
                        id: nextLbl
                        anchors.centerIn: parent
                        text: win.step === 0
                              ? "Connect Network →"
                              : (win.step === 1
                                 ? (welcomeBackend.networkConnected ? "Choose Apps →" : "Skip for Now →")
                                 : (win.step === 2
                                    ? (welcomeBackend.selectedCount > 0 ? ("Review " + welcomeBackend.selectedCount + " Selected →") : "Skip Apps →")
                                    : (win.step === 3 ? "Continue →" : "Start Using Qwarks")))
                        color: "#FFFFFF"
                        font.pixelSize: 13
                        font.weight: Font.DemiBold
                    }
                    MouseArea {
                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (win.step < 4) {
                                win.step += 1
                                if (win.step === 1) welcomeBackend.refreshNetwork()
                            } else {
                                Qt.quit()
                            }
                        }
                    }
                }
            }
        }
    }
}
