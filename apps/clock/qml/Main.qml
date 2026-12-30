import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ApplicationWindow {
    id: win
    width: 860
    height: 620
    minimumWidth: 680
    minimumHeight: 520
    visible: true
    title: "Qwarks Clock"
    color: darkMode ? "#13161C" : "#F3F5F8"

    property bool darkMode: false
    property int activeTab: 0 // 0=World, 1=Alarms, 2=Stopwatch, 3=Timer
    property bool showCityPicker: false
    property int newAlarmHour: 8
    property int newAlarmMinute: 0
    property int customHrs: 0
    property int customMins: 5
    property int customSecs: 0

    readonly property color bgMain: darkMode ? "#13161C" : "#F3F5F8"
    readonly property color bgPanel: darkMode ? "#1B2029" : "#FFFFFF"
    readonly property color bgCard: darkMode ? "#232936" : "#F6F8FB"
    readonly property color borderCol: darkMode ? "#2C3444" : "#E2E8F0"
    readonly property color textPrimary: darkMode ? "#F1F5F9" : "#0F172A"
    readonly property color textSecondary: darkMode ? "#94A3B8" : "#64748B"
    readonly property color accent: darkMode ? "#2697FF" : "#0081FF"
    readonly property color danger: "#EF4444"

    onClosing: Qt.quit()

    Shortcut {
        sequence: "Ctrl+Q"
        onActivated: Qt.quit()
    }

    Component.onCompleted: {
        console.log("qwarks-clock ready: tz=" + clockBackend.localTimeZone + " worldClocks=" + clockBackend.worldClocks.length)
    }

    Connections {
        target: clockBackend
        function onTimerChanged() {
            timerRing.requestPaint()
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        // ── Top Navigation Bar ──────────────────────────────────────────────
        Rectangle {
            Layout.fillWidth: true
            height: 60
            color: win.bgPanel

            Rectangle {
                anchors.bottom: parent.bottom
                width: parent.width
                height: 1
                color: win.borderCol
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 20
                anchors.rightMargin: 20
                spacing: 12

                Text {
                    text: "Qwarks Clock"
                    color: win.textPrimary
                    font.pixelSize: 16
                    font.weight: Font.DemiBold
                }

                Item { Layout.fillWidth: true }

                // Segmented tabs
                Rectangle {
                    height: 36
                    radius: 10
                    color: win.bgCard
                    border.color: win.borderCol
                    border.width: 1
                    implicitWidth: tabRow.implicitWidth + 8

                    RowLayout {
                        id: tabRow
                        anchors.centerIn: parent
                        spacing: 4

                        Repeater {
                            model: ["World Clock", "Alarms", "Stopwatch", "Timer"]
                            delegate: Rectangle {
                                required property int index
                                required property string modelData
                                readonly property bool active: win.activeTab === index
                                height: 28
                                radius: 7
                                implicitWidth: tabLbl.implicitWidth + 24
                                color: active ? win.accent : "transparent"

                                Text {
                                    id: tabLbl
                                    anchors.centerIn: parent
                                    text: modelData
                                    color: active ? "#FFFFFF" : win.textSecondary
                                    font.pixelSize: 12
                                    font.weight: active ? Font.DemiBold : Font.Medium
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        win.activeTab = index
                                        if (index === 3) timerRing.requestPaint()
                                    }
                                }
                            }
                        }
                    }
                }

                Item { Layout.fillWidth: true }

                Rectangle {
                    width: 34
                    height: 34
                    radius: 9
                    color: themeMa.containsMouse ? win.bgCard : "transparent"
                    border.color: win.borderCol
                    border.width: 1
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
                        onClicked: {
                            win.darkMode = !win.darkMode
                            timerRing.requestPaint()
                        }
                    }
                }
            }
        }

        // ── Ringing Alert Banner ────────────────────────────────────────────
        Rectangle {
            Layout.fillWidth: true
            height: clockBackend.ringing ? 54 : 0
            visible: clockBackend.ringing
            color: win.accent

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 22
                anchors.rightMargin: 22
                spacing: 12

                Text {
                    text: "●  " + clockBackend.ringingTitle + "  —  " + clockBackend.ringingSubtitle
                    color: "#FFFFFF"
                    font.pixelSize: 14
                    font.weight: Font.DemiBold
                    Layout.fillWidth: true
                }

                Rectangle {
                    height: 32
                    radius: 8
                    implicitWidth: 92
                    color: "#FFFFFF"
                    Text {
                        anchors.centerIn: parent
                        text: "Dismiss"
                        color: win.accent
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: clockBackend.dismissRinging()
                    }
                }
            }
        }

        // ── Tab Views ───────────────────────────────────────────────────────
        StackLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            currentIndex: win.activeTab

            // TAB 0: WORLD CLOCK
            ScrollView {
                clip: true
                contentWidth: availableWidth

                ColumnLayout {
                    width: parent.width
                    spacing: 18

                    Item { height: 6 }

                    // Hero Local Clock
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.leftMargin: 24
                        Layout.rightMargin: 24
                        height: 152
                        radius: 16
                        color: win.bgPanel
                        border.color: win.borderCol
                        border.width: 1

                        ColumnLayout {
                            anchors.centerIn: parent
                            spacing: 4

                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: clockBackend.localTimeText
                                color: win.textPrimary
                                font.pixelSize: 54
                                font.weight: Font.Light
                                font.family: "monospace"
                            }
                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: clockBackend.localDateText + "  ·  " + clockBackend.localTimeZone
                                color: win.textSecondary
                                font.pixelSize: 13
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.leftMargin: 24
                        Layout.rightMargin: 24

                        Text {
                            text: "WORLD CLOCKS"
                            color: win.textSecondary
                            font.pixelSize: 11
                            font.weight: Font.DemiBold
                            font.letterSpacing: 0.8
                            Layout.fillWidth: true
                        }

                        Rectangle {
                            height: 32
                            radius: 8
                            implicitWidth: 110
                            color: win.accent
                            Text {
                                anchors.centerIn: parent
                                text: "+ Add City"
                                color: "#FFFFFF"
                                font.pixelSize: 12
                                font.weight: Font.Medium
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: win.showCityPicker = true
                            }
                        }
                    }

                    GridLayout {
                        Layout.fillWidth: true
                        Layout.leftMargin: 24
                        Layout.rightMargin: 24
                        columns: 2
                        columnSpacing: 14
                        rowSpacing: 14

                        Repeater {
                            model: clockBackend.worldClocks
                            delegate: Rectangle {
                                required property int index
                                required property var modelData
                                Layout.fillWidth: true
                                height: 96
                                radius: 14
                                color: win.bgPanel
                                border.color: win.borderCol
                                border.width: 1

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.margins: 16
                                    spacing: 12

                                    ColumnLayout {
                                        spacing: 3
                                        Layout.fillWidth: true
                                        RowLayout {
                                            spacing: 6
                                            Text {
                                                text: modelData.isDay ? "☀" : "☾"
                                                color: modelData.isDay ? "#F59E0B" : "#6366F1"
                                                font.pixelSize: 14
                                            }
                                            Text {
                                                text: modelData.city
                                                color: win.textPrimary
                                                font.pixelSize: 15
                                                font.weight: Font.DemiBold
                                            }
                                        }
                                        Text {
                                            text: modelData.dateText + "  ·  " + modelData.offsetText
                                            color: win.textSecondary
                                            font.pixelSize: 11
                                        }
                                    }

                                    Text {
                                        text: modelData.timeText
                                        color: win.textPrimary
                                        font.pixelSize: 28
                                        font.weight: Font.Medium
                                        font.family: "monospace"
                                    }

                                    Rectangle {
                                        width: 26
                                        height: 26
                                        radius: 7
                                        color: delCityMa.containsMouse ? win.bgCard : "transparent"
                                        Text {
                                            anchors.centerIn: parent
                                            text: "✕"
                                            color: win.textSecondary
                                            font.pixelSize: 12
                                        }
                                        MouseArea {
                                            id: delCityMa
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: clockBackend.removeWorldClock(index)
                                        }
                                    }
                                }
                            }
                        }
                    }

                    Item { height: 18 }
                }
            }

            // TAB 1: ALARMS
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 16

                // Add Alarm Card
                Rectangle {
                    Layout.fillWidth: true
                    Layout.margins: 24
                    Layout.bottomMargin: 0
                    height: 82
                    radius: 14
                    color: win.bgPanel
                    border.color: win.borderCol
                    border.width: 1

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 18
                        anchors.rightMargin: 18
                        spacing: 10

                        // Hour stepper
                        RowLayout {
                            spacing: 4
                            Rectangle {
                                width: 28; height: 28; radius: 7; color: win.bgCard; border.color: win.borderCol
                                Text { anchors.centerIn: parent; text: "-"; color: win.textPrimary; font.bold: true }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.newAlarmHour = (win.newAlarmHour + 23) % 24 }
                            }
                            Text {
                                text: (win.newAlarmHour < 10 ? "0" : "") + win.newAlarmHour
                                color: win.textPrimary
                                font.pixelSize: 22
                                font.weight: Font.DemiBold
                                font.family: "monospace"
                            }
                            Rectangle {
                                width: 28; height: 28; radius: 7; color: win.bgCard; border.color: win.borderCol
                                Text { anchors.centerIn: parent; text: "+"; color: win.textPrimary; font.bold: true }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.newAlarmHour = (win.newAlarmHour + 1) % 24 }
                            }
                        }

                        Text { text: ":"; color: win.textPrimary; font.pixelSize: 22; font.bold: true }

                        // Minute stepper
                        RowLayout {
                            spacing: 4
                            Rectangle {
                                width: 28; height: 28; radius: 7; color: win.bgCard; border.color: win.borderCol
                                Text { anchors.centerIn: parent; text: "-"; color: win.textPrimary; font.bold: true }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.newAlarmMinute = (win.newAlarmMinute + 59) % 60 }
                            }
                            Text {
                                text: (win.newAlarmMinute < 10 ? "0" : "") + win.newAlarmMinute
                                color: win.textPrimary
                                font.pixelSize: 22
                                font.weight: Font.DemiBold
                                font.family: "monospace"
                            }
                            Rectangle {
                                width: 28; height: 28; radius: 7; color: win.bgCard; border.color: win.borderCol
                                Text { anchors.centerIn: parent; text: "+"; color: win.textPrimary; font.bold: true }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.newAlarmMinute = (win.newAlarmMinute + 1) % 60 }
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            height: 36
                            radius: 9
                            color: win.bgCard
                            border.color: win.borderCol
                            border.width: 1

                            TextInput {
                                id: alarmLabelInput
                                anchors.fill: parent
                                anchors.leftMargin: 12
                                anchors.rightMargin: 12
                                verticalAlignment: TextInput.AlignVCenter
                                color: win.textPrimary
                                font.pixelSize: 13
                                clip: true
                                Text {
                                    anchors.fill: parent
                                    verticalAlignment: Text.AlignVCenter
                                    text: "Alarm label (e.g. Workout)"
                                    color: win.textSecondary
                                    visible: alarmLabelInput.text.length === 0
                                    font.pixelSize: 13
                                }
                            }
                        }

                        Rectangle {
                            height: 36
                            radius: 9
                            implicitWidth: 104
                            color: win.accent
                            Text {
                                anchors.centerIn: parent
                                text: "+ Add Alarm"
                                color: "#FFFFFF"
                                font.pixelSize: 12
                                font.weight: Font.DemiBold
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    clockBackend.addAlarm(win.newAlarmHour, win.newAlarmMinute, alarmLabelInput.text)
                                    alarmLabelInput.text = ""
                                }
                            }
                        }
                    }
                }

                ListView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.leftMargin: 24
                    Layout.rightMargin: 24
                    Layout.bottomMargin: 20
                    spacing: 10
                    clip: true
                    model: clockBackend.alarms

                    delegate: Rectangle {
                        required property var modelData
                        width: ListView.view.width
                        height: 76
                        radius: 14
                        color: win.bgPanel
                        border.color: win.borderCol
                        border.width: 1

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 20
                            anchors.rightMargin: 20
                            spacing: 14

                            Text {
                                text: modelData.timeText
                                color: modelData.enabled ? win.textPrimary : win.textSecondary
                                font.pixelSize: 30
                                font.weight: Font.Medium
                                font.family: "monospace"
                            }

                            Text {
                                text: modelData.label
                                color: modelData.enabled ? win.textPrimary : win.textSecondary
                                font.pixelSize: 14
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                            }

                            // Switch
                            Rectangle {
                                width: 44
                                height: 24
                                radius: 12
                                color: modelData.enabled ? win.accent : win.borderCol
                                Rectangle {
                                    width: 18
                                    height: 18
                                    radius: 9
                                    y: 3
                                    x: modelData.enabled ? 23 : 3
                                    color: "#FFFFFF"
                                    Behavior on x { NumberAnimation { duration: 140 } }
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: clockBackend.toggleAlarm(modelData.id)
                                }
                            }

                            Rectangle {
                                width: 30
                                height: 30
                                radius: 8
                                color: delAlarmMa.containsMouse ? win.bgCard : "transparent"
                                Text {
                                    anchors.centerIn: parent
                                    text: "✕"
                                    color: win.danger
                                    font.pixelSize: 12
                                }
                                MouseArea {
                                    id: delAlarmMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: clockBackend.deleteAlarm(modelData.id)
                                }
                            }
                        }
                    }
                }
            }

            // TAB 2: STOPWATCH
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 18

                Item { height: 14 }

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: clockBackend.stopwatchText
                    color: win.textPrimary
                    font.pixelSize: 64
                    font.weight: Font.Light
                    font.family: "monospace"
                }

                RowLayout {
                    Layout.alignment: Qt.AlignHCenter
                    spacing: 14

                    Rectangle {
                        width: 124
                        height: 44
                        radius: 22
                        color: clockBackend.stopwatchRunning ? "#F59E0B" : win.accent
                        Text {
                            anchors.centerIn: parent
                            text: clockBackend.stopwatchRunning ? "Pause" : "Start"
                            color: "#FFFFFF"
                            font.pixelSize: 14
                            font.weight: Font.DemiBold
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: clockBackend.toggleStopwatch()
                        }
                    }

                    Rectangle {
                        width: 100
                        height: 44
                        radius: 22
                        color: win.bgPanel
                        border.color: win.borderCol
                        border.width: 1
                        Text {
                            anchors.centerIn: parent
                            text: "Lap"
                            color: win.textPrimary
                            font.pixelSize: 14
                            font.weight: Font.Medium
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: clockBackend.recordLap()
                        }
                    }

                    Rectangle {
                        width: 100
                        height: 44
                        radius: 22
                        color: win.bgPanel
                        border.color: win.borderCol
                        border.width: 1
                        Text {
                            anchors.centerIn: parent
                            text: "Reset"
                            color: win.danger
                            font.pixelSize: 14
                            font.weight: Font.Medium
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: clockBackend.resetStopwatch()
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.margins: 24
                    Layout.topMargin: 6
                    radius: 14
                    color: win.bgPanel
                    border.color: win.borderCol
                    border.width: 1
                    clip: true

                    ListView {
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 6
                        model: clockBackend.laps

                        delegate: Rectangle {
                            required property var modelData
                            width: ListView.view.width
                            height: 40
                            radius: 8
                            color: win.bgCard

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 16
                                anchors.rightMargin: 16
                                Text {
                                    text: "Lap " + modelData.number
                                    color: win.textSecondary
                                    font.pixelSize: 13
                                    font.weight: Font.Medium
                                    Layout.fillWidth: true
                                }
                                Text {
                                    text: "+" + modelData.delta
                                    color: win.accent
                                    font.pixelSize: 13
                                    font.family: "monospace"
                                    Layout.preferredWidth: 110
                                    horizontalAlignment: Text.AlignRight
                                }
                                Text {
                                    text: modelData.total
                                    color: win.textPrimary
                                    font.pixelSize: 14
                                    font.weight: Font.DemiBold
                                    font.family: "monospace"
                                    Layout.preferredWidth: 110
                                    horizontalAlignment: Text.AlignRight
                                }
                            }
                        }

                        Text {
                            anchors.centerIn: parent
                            visible: clockBackend.laps.length === 0
                            text: "Press Lap while running to record split times"
                            color: win.textSecondary
                            font.pixelSize: 13
                        }
                    }
                }
            }

            // TAB 3: TIMER
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 16

                Item { Layout.fillHeight: true }

                // Circular Progress Ring
                Item {
                    Layout.alignment: Qt.AlignHCenter
                    width: 230
                    height: 230

                    Canvas {
                        id: timerRing
                        anchors.fill: parent
                        onPaint: {
                            var ctx = getContext("2d")
                            ctx.clearRect(0, 0, width, height)
                            var cx = width / 2
                            var cy = height / 2
                            var r = 98

                            // Track
                            ctx.beginPath()
                            ctx.arc(cx, cy, r, 0, Math.PI * 2)
                            ctx.strokeStyle = win.darkMode ? "#2C3444" : "#E2E8F0"
                            ctx.lineWidth = 10
                            ctx.stroke()

                            // Active arc
                            var p = clockBackend.timerProgress
                            if (p > 0) {
                                ctx.beginPath()
                                ctx.arc(cx, cy, r, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * p)
                                ctx.strokeStyle = win.darkMode ? "#2697FF" : "#0081FF"
                                ctx.lineWidth = 10
                                ctx.lineCap = "round"
                                ctx.stroke()
                            }
                        }
                        Component.onCompleted: requestPaint()
                    }

                    ColumnLayout {
                        anchors.centerIn: parent
                        spacing: 4
                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: clockBackend.timerText
                            color: win.textPrimary
                            font.pixelSize: 40
                            font.weight: Font.Medium
                            font.family: "monospace"
                        }
                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: clockBackend.timerRunning ? "Running" : "Ready"
                            color: win.textSecondary
                            font.pixelSize: 12
                        }
                    }
                }

                // Quick Presets
                RowLayout {
                    Layout.alignment: Qt.AlignHCenter
                    spacing: 8
                    Repeater {
                        model: [
                            { label: "1m", sec: 60 },
                            { label: "5m", sec: 300 },
                            { label: "10m", sec: 600 },
                            { label: "15m", sec: 900 },
                            { label: "25m", sec: 1500 },
                            { label: "45m", sec: 2700 }
                        ]
                        delegate: Rectangle {
                            required property var modelData
                            readonly property bool active: clockBackend.timerTotalSeconds === modelData.sec
                            height: 32
                            radius: 8
                            implicitWidth: 54
                            color: active ? win.accent : win.bgPanel
                            border.color: active ? win.accent : win.borderCol
                            border.width: 1

                            Text {
                                anchors.centerIn: parent
                                text: modelData.label
                                color: active ? "#FFFFFF" : win.textPrimary
                                font.pixelSize: 12
                                font.weight: Font.Medium
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: clockBackend.setTimerPreset(modelData.sec)
                            }
                        }
                    }
                }

                // Controls
                RowLayout {
                    Layout.alignment: Qt.AlignHCenter
                    spacing: 14

                    Rectangle {
                        width: 132
                        height: 44
                        radius: 22
                        color: clockBackend.timerRunning ? "#F59E0B" : win.accent
                        Text {
                            anchors.centerIn: parent
                            text: clockBackend.timerRunning ? "Pause" : "Start Timer"
                            color: "#FFFFFF"
                            font.pixelSize: 14
                            font.weight: Font.DemiBold
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: clockBackend.toggleTimer()
                        }
                    }

                    Rectangle {
                        width: 100
                        height: 44
                        radius: 22
                        color: win.bgPanel
                        border.color: win.borderCol
                        border.width: 1
                        Text {
                            anchors.centerIn: parent
                            text: "Reset"
                            color: win.textPrimary
                            font.pixelSize: 14
                            font.weight: Font.Medium
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: clockBackend.resetTimer()
                        }
                    }
                }

                Item { Layout.fillHeight: true }
            }
        }
    }

    // ── Add World City Modal ────────────────────────────────────────────────
    Rectangle {
        anchors.fill: parent
        visible: win.showCityPicker
        enabled: win.showCityPicker
        color: "#800F172A"
        z: 50

        MouseArea {
            anchors.fill: parent
            onClicked: win.showCityPicker = false
        }

        Rectangle {
            anchors.centerIn: parent
            width: 400
            height: 440
            radius: 16
            color: win.bgPanel
            border.color: win.borderCol
            border.width: 1

            MouseArea { anchors.fill: parent } // block backdrop click

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 18
                spacing: 12

                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        text: "Add World Clock"
                        color: win.textPrimary
                        font.pixelSize: 16
                        font.weight: Font.DemiBold
                        Layout.fillWidth: true
                    }
                    Rectangle {
                        width: 28; height: 28; radius: 8; color: win.bgCard
                        Text { anchors.centerIn: parent; text: "✕"; color: win.textPrimary }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.showCityPicker = false }
                    }
                }

                ListView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 6
                    clip: true
                    model: clockBackend.availableCities

                    delegate: Rectangle {
                        required property var modelData
                        width: ListView.view.width
                        height: 44
                        radius: 10
                        color: cityPickMa.containsMouse ? win.bgCard : "transparent"

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            Text {
                                text: modelData.city
                                color: win.textPrimary
                                font.pixelSize: 13
                                font.weight: Font.Medium
                                Layout.fillWidth: true
                            }
                            Text {
                                text: modelData.tzId
                                color: win.textSecondary
                                font.pixelSize: 11
                            }
                        }

                        MouseArea {
                            id: cityPickMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                clockBackend.addWorldClock(modelData.tzId, modelData.city)
                                win.showCityPicker = false
                            }
                        }
                    }
                }
            }
        }
    }
}
