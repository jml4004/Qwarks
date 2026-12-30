import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ApplicationWindow {
    id: loginPreviewWin

    visible: true
    width: 1280
    height: 780
    title: "Qwarks SDDM Login Screen — Interactive Preview"
    color: "#0B193B"

    property bool signedIn: false
    property string signedInUser: ""
    property string signedInSession: ""
    property string toastText: ""

    onClosing: Qt.quit()

    Component.onCompleted: {
        console.info("Qwarks SDDM login preview ready:", width + "x" + height, "visible=" + visible)
    }

    Timer {
        id: toastTimer
        interval: 2600
        onTriggered: loginPreviewWin.toastText = ""
    }

    Connections {
        target: sddm
        function onPreviewLoggedIn(user, sessionName) {
            loginPreviewWin.signedInUser = user
            loginPreviewWin.signedInSession = sessionName
            loginPreviewWin.signedIn = true
        }
        function onActionNotice(message) {
            loginPreviewWin.toastText = message
            toastTimer.restart()
        }
    }

    // Loads the exact standalone SDDM Qt 6 theme (shell/sddm-theme/Main.qml)
    Loader {
        id: greeterLoader
        anchors.fill: parent
        source: "qrc:/qt/qml/Qwarks/Shell/sddm-theme/Main.qml"
        opacity: loginPreviewWin.signedIn ? 0.0 : 1.0
        visible: opacity > 0.01

        Behavior on opacity { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
    }

    // Post-login transition card (preview only)
    Item {
        anchors.fill: parent
        opacity: loginPreviewWin.signedIn ? 1.0 : 0.0
        visible: opacity > 0.01

        Behavior on opacity { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }

        Image {
            anchors.fill: parent
            source: "qrc:/qt/qml/Qwarks/Shell/resources/wallpaper.svg"
            fillMode: Image.PreserveAspectCrop
        }

        Rectangle {
            anchors.centerIn: parent
            width: 380
            height: 220
            radius: 26
            color: "#88101726"
            border.width: 1
            border.color: "#44FFFFFF"

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 28
                spacing: 12

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: "✓"
                    font.pixelSize: 36
                    color: "#2697FF"
                }

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: "Welcome, " + loginPreviewWin.signedInUser
                    font.family: "Inter"
                    font.pixelSize: 20
                    font.weight: Font.DemiBold
                    color: "#F4F7FC"
                }

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: "Launching " + loginPreviewWin.signedInSession + "..."
                    font.family: "Inter"
                    font.pixelSize: 13
                    color: "#B4C2D8"
                }

                Rectangle {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.topMargin: 6
                    width: backText.implicitWidth + 32
                    height: 36
                    radius: 18
                    color: backMa.containsMouse ? "#38A3FF" : "#2697FF"

                    Text {
                        id: backText
                        anchors.centerIn: parent
                        text: "Sign Out (Return to Login)"
                        font.family: "Inter"
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                        color: "#FFFFFF"
                    }

                    MouseArea {
                        id: backMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            loginPreviewWin.signedIn = false
                            greeterLoader.active = false
                            greeterLoader.active = true
                        }
                    }
                }
            }
        }
    }

    // Subtle top-left preview toolbar pill
    Rectangle {
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.margins: 16
        height: 34
        width: barRow.implicitWidth + 24
        radius: 17
        color: "#78101726"
        border.width: 1
        border.color: "#3CFFFFFF"
        z: 100

        RowLayout {
            id: barRow
            anchors.centerIn: parent
            spacing: 12

            Text {
                text: "SDDM Login Preview"
                font.family: "Inter"
                font.pixelSize: 12
                font.weight: Font.DemiBold
                color: "#F4F7FC"
            }

            Rectangle { Layout.preferredWidth: 1; Layout.preferredHeight: 14; color: "#33FFFFFF" }

            Text {
                text: "Password: qwarks"
                font.family: "Inter"
                font.pixelSize: 11
                color: "#B4C2D8"
            }

            Rectangle { Layout.preferredWidth: 1; Layout.preferredHeight: 14; color: "#33FFFFFF" }

            Text {
                text: keyboard.capsLock ? "Caps Lock: ON" : "Test Caps Lock"
                font.family: "Inter"
                font.pixelSize: 11
                font.weight: Font.Medium
                color: keyboard.capsLock ? "#FBBF24" : "#2697FF"

                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -4
                    cursorShape: Qt.PointingHandCursor
                    onClicked: keyboard.toggleCapsLock()
                }
            }

            Rectangle { Layout.preferredWidth: 1; Layout.preferredHeight: 14; color: "#33FFFFFF" }

            Text {
                text: "Quit"
                font.family: "Inter"
                font.pixelSize: 11
                font.weight: Font.DemiBold
                color: "#F04E4E"

                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -4
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Qt.quit()
                }
            }
        }
    }

    // Top-right action toast for simulated power buttons
    Rectangle {
        visible: loginPreviewWin.toastText.length > 0
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.margins: 16
        height: 36
        width: toastLabel.implicitWidth + 28
        radius: 18
        color: "#88101726"
        border.width: 1
        border.color: "#44FFFFFF"
        z: 100

        Text {
            id: toastLabel
            anchors.centerIn: parent
            text: loginPreviewWin.toastText
            font.family: "Inter"
            font.pixelSize: 12
            font.weight: Font.Medium
            color: "#F4F7FC"
        }
    }

    Shortcut {
        sequence: "Ctrl+Q"
        onActivated: Qt.quit()
    }
}
