import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ApplicationWindow {
    id: win

    visible: true
    width: 1060
    height: 700
    minimumWidth: 780
    minimumHeight: 520
    title: "Qwarks System Monitor"
    color: windowBg

    property bool darkMode: true
    property string activeTab: "performance" // "performance" | "processes"
    property int selectedPid: -1
    property string selectedName: ""
    property string toastText: ""
    property bool toastError: false

    readonly property color accent: darkMode ? "#2697FF" : "#0081FF"
    readonly property color accentSoft: darkMode ? "#362697FF" : "#220081FF"
    readonly property color danger: "#F04E4E"
    readonly property color emerald: "#22C55E"
    readonly property color purple: "#A855F7"
    readonly property color amber: "#F59E0B"
    readonly property color windowBg: darkMode ? "#0E1525" : "#F3F6FB"
    readonly property color headerBg: darkMode ? "#121B2E" : "#EBF0F8"
    readonly property color cardBg: darkMode ? "#18233A" : "#FFFFFF"
    readonly property color inputBg: darkMode ? "#0C1220" : "#F6F8FC"
    readonly property color hoverBg: darkMode ? "#22FFFFFF" : "#120F172A"
    readonly property color borderCol: darkMode ? "#24FFFFFF" : "#160F172A"
    readonly property color textPrimary: darkMode ? "#F2F6FC" : "#141B29"
    readonly property color textSecondary: darkMode ? "#92A3BE" : "#55627A"
    readonly property string uiFont: "Inter"

    onClosing: Qt.quit()

    Component.onCompleted: console.info("Qwarks System Monitor ready:", width + "x" + height)

    Connections {
        target: Monitor
        function onStatusToast(msg, isErr) {
            win.toastText = msg
            win.toastError = isErr
            toastTimer.restart()
        }
    }

    Timer { id: toastTimer; interval: 2200; onTriggered: win.toastText = "" }

    // Reusable Smooth Real-Time Area Sparkline Chart
    component SparkChart: Canvas {
        id: chart
        property var series: []
        property color lineColor: win.accent

        onSeriesChanged: requestPaint()
        onLineColorChanged: requestPaint()

        onPaint: {
            const ctx = getContext("2d")
            ctx.reset()
            ctx.clearRect(0, 0, width, height)
            if (!series || series.length < 2 || width <= 4 || height <= 4) return

            // Subtle horizontal grid lines
            ctx.strokeStyle = win.darkMode ? "rgba(255,255,255,0.07)" : "rgba(15,23,42,0.07)"
            ctx.lineWidth = 1
            for (let g = 1; g <= 3; g++) {
                const gy = (height / 4) * g
                ctx.beginPath(); ctx.moveTo(0, gy); ctx.lineTo(width, gy); ctx.stroke()
            }

            const n = series.length
            const stepX = width / (n - 1)

            // Filled gradient area
            const grad = ctx.createLinearGradient(0, 0, 0, height)
            grad.addColorStop(0.0, Qt.rgba(lineColor.r, lineColor.g, lineColor.b, 0.36))
            grad.addColorStop(1.0, Qt.rgba(lineColor.r, lineColor.g, lineColor.b, 0.02))

            ctx.beginPath()
            ctx.moveTo(0, height)
            for (let i = 0; i < n; i++) {
                const v = Math.max(0, Math.min(100, Number(series[i])))
                const px = i * stepX
                const py = height - (v / 100.0) * (height - 6) - 3
                ctx.lineTo(px, py)
            }
            ctx.lineTo(width, height)
            ctx.closePath()
            ctx.fillStyle = grad
            ctx.fill()

            // Crisp line stroke
            ctx.beginPath()
            for (let i = 0; i < n; i++) {
                const v = Math.max(0, Math.min(100, Number(series[i])))
                const px = i * stepX
                const py = height - (v / 100.0) * (height - 6) - 3
                if (i === 0) ctx.moveTo(px, py)
                else ctx.lineTo(px, py)
            }
            ctx.strokeStyle = lineColor
            ctx.lineWidth = 2.0
            ctx.stroke()
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        // Header Bar
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 52
            color: win.headerBg
            Rectangle { anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom; height: 1; color: win.borderCol }

            RowLayout {
                anchors.fill: parent; anchors.leftMargin: 16; anchors.rightMargin: 16; spacing: 12

                Rectangle {
                    Layout.preferredWidth: 30; Layout.preferredHeight: 30; radius: 9; color: win.accent
                    Text { anchors.centerIn: parent; text: "∿"; font.pixelSize: 17; font.weight: Font.Bold; color: "#FFFFFF" }
                }

                Text { text: "Qwarks System Monitor"; font.family: win.uiFont; font.pixelSize: 15; font.weight: Font.DemiBold; color: win.textPrimary }

                Item { Layout.fillWidth: true }

                // Tab Switcher
                Rectangle {
                    Layout.preferredHeight: 32; Layout.preferredWidth: 230; radius: 10
                    color: win.cardBg; border.width: 1; border.color: win.borderCol

                    RowLayout {
                        anchors.fill: parent; anchors.margins: 3; spacing: 3
                        Repeater {
                            model: [
                                { id: "performance", label: "Performance" },
                                { id: "processes",   label: "Processes" }
                            ]
                            delegate: Rectangle {
                                required property var modelData
                                readonly property bool sel: win.activeTab === modelData.id
                                Layout.fillWidth: true; Layout.fillHeight: true; radius: 7
                                color: sel ? win.accent : (tMa.containsMouse ? win.hoverBg : "transparent")
                                Text { anchors.centerIn: parent; text: modelData.label; font.family: win.uiFont; font.pixelSize: 12; font.weight: sel ? Font.DemiBold : Font.Medium; color: sel ? "#FFFFFF" : win.textSecondary }
                                MouseArea { id: tMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.activeTab = modelData.id }
                            }
                        }
                    }
                }

                Item { Layout.fillWidth: true }

                Text { text: "Uptime " + Monitor.uptimeText + "  ·  Load " + Monitor.loadAvgText; font.family: win.uiFont; font.pixelSize: 11; color: win.textSecondary }

                Rectangle {
                    Layout.preferredWidth: 32; Layout.preferredHeight: 32; radius: 9
                    color: dmMa.containsMouse ? win.hoverBg : win.cardBg; border.width: 1; border.color: win.borderCol
                    Text { anchors.centerIn: parent; text: win.darkMode ? "☀" : "☾"; font.pixelSize: 13; color: win.textPrimary }
                    MouseArea { id: dmMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.darkMode = !win.darkMode }
                }
            }
        }

        // === PERFORMANCE TAB ===
        Flickable {
            visible: win.activeTab === "performance"
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentHeight: perfGrid.implicitHeight + 40
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            ColumnLayout {
                id: perfGrid
                anchors.left: parent.left; anchors.right: parent.right
                anchors.margins: 20
                spacing: 16

                // Top 2-Column Live Charts: CPU & Memory
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 16

                    // CPU Card
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 256
                        radius: 16; color: win.cardBg; border.width: 1; border.color: win.borderCol

                        ColumnLayout {
                            anchors.fill: parent; anchors.margins: 16; spacing: 10
                            RowLayout {
                                Layout.fillWidth: true
                                ColumnLayout {
                                    spacing: 1
                                    Text { text: "CPU Usage"; font.family: win.uiFont; font.pixelSize: 14; font.weight: Font.DemiBold; color: win.textPrimary }
                                    Text { text: Monitor.corePercents.length + " cores · Temp " + Monitor.tempText; font.family: win.uiFont; font.pixelSize: 11; color: win.textSecondary }
                                }
                                Item { Layout.fillWidth: true }
                                Text { text: Math.round(Monitor.cpuPercent) + "%"; font.family: win.uiFont; font.pixelSize: 28; font.weight: Font.Light; color: win.accent }
                            }

                            SparkChart {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                series: Monitor.cpuHistory
                                lineColor: win.accent
                            }

                            // Per-Core Mini Bars
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 4
                                Repeater {
                                    model: Monitor.corePercents
                                    delegate: ColumnLayout {
                                        required property int index
                                        required property real modelData
                                        Layout.fillWidth: true; spacing: 2
                                        Rectangle {
                                            Layout.fillWidth: true; Layout.preferredHeight: 5; radius: 2.5; color: win.borderCol
                                            Rectangle { width: parent.width * Math.min(1, modelData / 100.0); height: parent.height; radius: 2.5; color: win.accent }
                                        }
                                        Text { Layout.alignment: Qt.AlignHCenter; text: "C" + index; font.family: win.uiFont; font.pixelSize: 9; color: win.textSecondary }
                                    }
                                }
                            }
                        }
                    }

                    // Memory & Swap Card
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 256
                        radius: 16; color: win.cardBg; border.width: 1; border.color: win.borderCol

                        ColumnLayout {
                            anchors.fill: parent; anchors.margins: 16; spacing: 10
                            RowLayout {
                                Layout.fillWidth: true
                                ColumnLayout {
                                    spacing: 1
                                    Text { text: "Memory"; font.family: win.uiFont; font.pixelSize: 14; font.weight: Font.DemiBold; color: win.textPrimary }
                                    Text { text: Monitor.ramUsedText + " of " + Monitor.ramTotalText + " · Swap: " + Monitor.swapText; font.family: win.uiFont; font.pixelSize: 11; color: win.textSecondary }
                                }
                                Item { Layout.fillWidth: true }
                                Text { text: Math.round(Monitor.ramPercent) + "%"; font.family: win.uiFont; font.pixelSize: 28; font.weight: Font.Light; color: win.purple }
                            }

                            SparkChart {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                series: Monitor.ramHistory
                                lineColor: win.purple
                            }

                            Rectangle {
                                Layout.fillWidth: true; Layout.preferredHeight: 7; radius: 3.5; color: win.borderCol
                                Rectangle { width: parent.width * Math.min(1, Monitor.ramPercent / 100.0); height: parent.height; radius: 3.5; color: win.purple }
                            }
                        }
                    }
                }

                // Bottom 2-Column Row: Network Activity & Disk Storage
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 16

                    // Network Card
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 210
                        radius: 16; color: win.cardBg; border.width: 1; border.color: win.borderCol

                        ColumnLayout {
                            anchors.fill: parent; anchors.margins: 16; spacing: 10
                            RowLayout {
                                Layout.fillWidth: true
                                Text { text: "Network Throughput"; font.family: win.uiFont; font.pixelSize: 14; font.weight: Font.DemiBold; color: win.textPrimary }
                                Item { Layout.fillWidth: true }
                                Text { text: "↓ " + Monitor.netRxText + "   ↑ " + Monitor.netTxText; font.family: "monospace"; font.pixelSize: 12; font.weight: Font.DemiBold; color: win.emerald }
                            }

                            SparkChart {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                series: Monitor.netHistory
                                lineColor: win.emerald
                            }
                        }
                    }

                    // Disks Card
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 210
                        radius: 16; color: win.cardBg; border.width: 1; border.color: win.borderCol

                        ColumnLayout {
                            anchors.fill: parent; anchors.margins: 16; spacing: 10
                            Text { text: "Mounted Storage"; font.family: win.uiFont; font.pixelSize: 14; font.weight: Font.DemiBold; color: win.textPrimary }

                            Repeater {
                                model: Monitor.disks
                                delegate: ColumnLayout {
                                    required property var modelData
                                    Layout.fillWidth: true; spacing: 4
                                    RowLayout {
                                        Layout.fillWidth: true
                                        Text { text: modelData.mount + " (" + modelData.fs + ")"; font.family: win.uiFont; font.pixelSize: 12; font.weight: Font.Medium; color: win.textPrimary }
                                        Item { Layout.fillWidth: true }
                                        Text { text: modelData.detail + " · " + Math.round(modelData.percent) + "%"; font.family: win.uiFont; font.pixelSize: 11; color: win.textSecondary }
                                    }
                                    Rectangle {
                                        Layout.fillWidth: true; Layout.preferredHeight: 6; radius: 3; color: win.borderCol
                                        Rectangle { width: parent.width * Math.min(1, modelData.percent / 100.0); height: parent.height; radius: 3; color: modelData.percent > 85 ? win.danger : win.amber }
                                    }
                                }
                            }
                            Item { Layout.fillHeight: true }
                        }
                    }
                }
            }
        }

        // === PROCESSES TAB ===
        ColumnLayout {
            visible: win.activeTab === "processes"
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.margins: 18
            spacing: 12

            RowLayout {
                Layout.fillWidth: true; spacing: 10

                Rectangle {
                    Layout.preferredWidth: 260; Layout.preferredHeight: 34; radius: 10
                    color: win.cardBg; border.width: 1; border.color: procFilterInput.activeFocus ? win.accent : win.borderCol
                    Item {
                        anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10
                        Text { visible: procFilterInput.text.length === 0; anchors.verticalCenter: parent.verticalCenter; text: "Filter processes by name or PID..."; font.family: win.uiFont; font.pixelSize: 12; color: win.textSecondary; opacity: 0.7 }
                        TextInput { id: procFilterInput; anchors.fill: parent; verticalAlignment: TextInput.AlignVCenter; font.family: win.uiFont; font.pixelSize: 12; color: win.textPrimary; clip: true; onTextChanged: Monitor.processFilter = text }
                    }
                }

                Repeater {
                    model: [
                        { id: "mem", label: "Sort: Memory" },
                        { id: "name", label: "Sort: Name" },
                        { id: "pid", label: "Sort: PID" }
                    ]
                    delegate: Rectangle {
                        required property var modelData
                        readonly property bool sel: Monitor.sortBy === modelData.id
                        Layout.preferredHeight: 32; Layout.preferredWidth: sT.implicitWidth + 18; radius: 8
                        color: sel ? win.accentSoft : win.cardBg; border.width: 1; border.color: sel ? win.accent : win.borderCol
                        Text { id: sT; anchors.centerIn: parent; text: modelData.label; font.family: win.uiFont; font.pixelSize: 11; color: sel ? win.accent : win.textPrimary }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Monitor.sortBy = modelData.id }
                    }
                }

                Item { Layout.fillWidth: true }

                Rectangle {
                    visible: win.selectedPid > 0
                    Layout.preferredHeight: 32; Layout.preferredWidth: 108; radius: 9
                    color: endMa.containsMouse ? win.danger : win.cardBg; border.width: 1; border.color: win.danger
                    Text { anchors.centerIn: parent; text: "End Process"; font.family: win.uiFont; font.pixelSize: 11; font.weight: Font.DemiBold; color: endMa.containsMouse ? "#FFFFFF" : win.danger }
                    MouseArea { id: endMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Monitor.terminateProcess(win.selectedPid) }
                }
            }

            // Table Header
            Rectangle {
                Layout.fillWidth: true; Layout.preferredHeight: 32; radius: 8; color: win.headerBg
                RowLayout {
                    anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 14; spacing: 12
                    Text { text: "PID"; font.family: win.uiFont; font.pixelSize: 11; font.weight: Font.DemiBold; color: win.textSecondary; Layout.preferredWidth: 68 }
                    Text { text: "Process Name"; font.family: win.uiFont; font.pixelSize: 11; font.weight: Font.DemiBold; color: win.textSecondary; Layout.fillWidth: true }
                    Text { text: "State"; font.family: win.uiFont; font.pixelSize: 11; font.weight: Font.DemiBold; color: win.textSecondary; Layout.preferredWidth: 96 }
                    Text { text: "Threads"; font.family: win.uiFont; font.pixelSize: 11; font.weight: Font.DemiBold; color: win.textSecondary; Layout.preferredWidth: 62; horizontalAlignment: Text.AlignRight }
                    Text { text: "Memory"; font.family: win.uiFont; font.pixelSize: 11; font.weight: Font.DemiBold; color: win.textSecondary; Layout.preferredWidth: 88; horizontalAlignment: Text.AlignRight }
                }
            }

            ListView {
                id: procList
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 2
                model: Monitor.processes
                ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                delegate: Rectangle {
                    required property var modelData
                    readonly property bool sel: win.selectedPid === modelData.pid
                    width: procList.width; height: 34; radius: 8
                    color: sel ? win.accentSoft : (pMa.containsMouse ? win.hoverBg : "transparent")
                    border.width: sel ? 1 : 0; border.color: win.accent

                    RowLayout {
                        anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 14; spacing: 12
                        Text { text: String(modelData.pid); font.family: "monospace"; font.pixelSize: 12; color: win.textSecondary; Layout.preferredWidth: 68 }
                        Text { text: modelData.name; font.family: win.uiFont; font.pixelSize: 12; font.weight: sel ? Font.DemiBold : Font.Medium; color: sel ? win.accent : win.textPrimary; Layout.fillWidth: true; elide: Text.ElideRight }
                        Text { text: modelData.state; font.family: win.uiFont; font.pixelSize: 11; color: win.textSecondary; Layout.preferredWidth: 96; elide: Text.ElideRight }
                        Text { text: String(modelData.threads); font.family: "monospace"; font.pixelSize: 11; color: win.textSecondary; Layout.preferredWidth: 62; horizontalAlignment: Text.AlignRight }
                        Text { text: modelData.memText; font.family: "monospace"; font.pixelSize: 12; font.weight: Font.Medium; color: win.textPrimary; Layout.preferredWidth: 88; horizontalAlignment: Text.AlignRight }
                    }

                    MouseArea {
                        id: pMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: { win.selectedPid = modelData.pid; win.selectedName = modelData.name }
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
