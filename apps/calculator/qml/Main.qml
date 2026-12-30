import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ApplicationWindow {
    id: win

    visible: true
    width: historyOpen ? (baseWidth + 240) : baseWidth
    height: Calc.mode === "programmer" ? 660 : 620
    minimumWidth: Calc.mode === "scientific" ? 620 : 400
    minimumHeight: 540
    title: "Qwarks Calculator"
    color: windowBg

    property bool darkMode: true
    property bool historyOpen: false
    property string toastMessage: ""

    readonly property int baseWidth: Calc.mode === "scientific" ? 680 : (Calc.mode === "programmer" ? 540 : 420)

    // Qwarks Light / Dark Palette
    readonly property color accent: darkMode ? "#2697FF" : "#0081FF"
    readonly property color accentSoft: darkMode ? "#362697FF" : "#220081FF"
    readonly property color danger: "#F04E4E"
    readonly property color dangerSoft: darkMode ? "#33F04E4E" : "#1FF04E4E"
    readonly property color windowBg: darkMode ? "#101726" : "#F3F6FB"
    readonly property color displayBg: darkMode ? "#162036" : "#FFFFFF"
    readonly property color keyDigitBg: darkMode ? "#1C2740" : "#FFFFFF"
    readonly property color keyFnBg: darkMode ? "#182238" : "#E8EEF7"
    readonly property color hoverOverlay: darkMode ? "#20FFFFFF" : "#100F172A"
    readonly property color borderCol: darkMode ? "#22FFFFFF" : "#160F172A"
    readonly property color textPrimary: darkMode ? "#F4F7FC" : "#141B29"
    readonly property color textSecondary: darkMode ? "#92A3BE" : "#56637A"
    readonly property string uiFont: "Inter"

    onClosing: Qt.quit()

    Component.onCompleted: {
        console.info("Qwarks Calculator ready:", width + "x" + height)
        keyCatcher.forceActiveFocus()
    }

    onActiveChanged: if (active) keyCatcher.forceActiveFocus()

    Connections {
        target: Calc
        function onStatusToast(msg) {
            win.toastMessage = msg
            toastTimer.restart()
        }
    }

    Timer {
        id: toastTimer
        interval: 2000
        onTriggered: win.toastMessage = ""
    }

    // Reusable Tactile Deepin-Style Key Component
    component CalcKey: Rectangle {
        id: keyRoot
        property string label: ""
        property string variant: "digit" // "digit" | "op" | "fn" | "equal" | "danger"
        property int fontPx: 18
        property bool keyEnabled: true

        signal pressedKey()

        Layout.fillWidth: true
        Layout.fillHeight: true
        radius: 14
        opacity: keyEnabled ? 1.0 : 0.32
        scale: (keyEnabled && keyMa.pressed) ? 0.94 : 1.0

        color: {
            if (variant === "equal") return keyMa.containsMouse && keyEnabled ? Qt.lighter(win.accent, 1.1) : win.accent
            if (variant === "op") return keyMa.containsMouse && keyEnabled ? Qt.rgba(0.15, 0.59, 1.0, win.darkMode ? 0.34 : 0.24) : win.accentSoft
            if (variant === "danger") return keyMa.containsMouse && keyEnabled ? win.danger : win.dangerSoft
            if (variant === "fn") return keyMa.containsMouse && keyEnabled ? (win.darkMode ? "#24314F" : "#DCE5F3") : win.keyFnBg
            return keyMa.containsMouse && keyEnabled ? (win.darkMode ? "#263454" : "#F4F7FC") : win.keyDigitBg
        }

        border.width: (variant === "equal") ? 0 : 1
        border.color: variant === "op" ? Qt.rgba(0.15, 0.59, 1.0, 0.35) : win.borderCol

        Behavior on scale { NumberAnimation { duration: 85; easing.type: Easing.OutCubic } }
        Behavior on color { ColorAnimation { duration: 100 } }

        Text {
            anchors.centerIn: parent
            text: keyRoot.label
            font.family: win.uiFont
            font.pixelSize: keyRoot.fontPx
            font.weight: (keyRoot.variant === "equal" || keyRoot.variant === "op") ? Font.DemiBold : Font.Medium
            color: {
                if (keyRoot.variant === "equal") return "#FFFFFF"
                if (keyRoot.variant === "op") return win.accent
                if (keyRoot.variant === "danger") return (keyMa.containsMouse && keyRoot.keyEnabled) ? "#FFFFFF" : win.danger
                return win.textPrimary
            }
        }

        MouseArea {
            id: keyMa
            anchors.fill: parent
            enabled: keyRoot.keyEnabled
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                keyCatcher.forceActiveFocus()
                keyRoot.pressedKey()
            }
        }
    }

    // Global keyboard handler
    Item {
        id: keyCatcher
        anchors.fill: parent
        focus: true

        Keys.onPressed: function(event) {
            const mods = event.modifiers
            const key = event.key
            const txt = event.text

            if (mods & Qt.ControlModifier) {
                if (key === Qt.Key_C) { Calc.copyResult(); event.accepted = true; return }
                if (key === Qt.Key_H) { win.historyOpen = !win.historyOpen; event.accepted = true; return }
                if (key === Qt.Key_1) { Calc.mode = "standard"; event.accepted = true; return }
                if (key === Qt.Key_2) { Calc.mode = "scientific"; event.accepted = true; return }
                if (key === Qt.Key_3) { Calc.mode = "programmer"; event.accepted = true; return }
                if (key === Qt.Key_Q) { Qt.quit(); event.accepted = true; return }
                return
            }

            if (Calc.mode === "programmer") {
                if (key === Qt.Key_Return || key === Qt.Key_Enter || txt === "=") {
                    Calc.progEvaluate(); event.accepted = true; return
                }
                if (key === Qt.Key_Backspace) { Calc.progBackspace(); event.accepted = true; return }
                if (key === Qt.Key_Escape || key === Qt.Key_Delete) { Calc.progClear(); event.accepted = true; return }
                if (txt === "+") { Calc.progOperator("+"); event.accepted = true; return }
                if (txt === "-") { Calc.progOperator("−"); event.accepted = true; return }
                if (txt === "*") { Calc.progOperator("×"); event.accepted = true; return }
                if (txt === "/") { Calc.progOperator("÷"); event.accepted = true; return }
                if (txt === "%") { Calc.progOperator("MOD"); event.accepted = true; return }
                if (txt === "&") { Calc.progOperator("AND"); event.accepted = true; return }
                if (txt === "|") { Calc.progOperator("OR"); event.accepted = true; return }
                if (txt === "^") { Calc.progOperator("XOR"); event.accepted = true; return }
                if (txt === "~") { Calc.progBitwiseNot(); event.accepted = true; return }
                const upper = txt.toUpperCase()
                if (upper.length === 1 && "0123456789ABCDEF".indexOf(upper) >= 0) {
                    Calc.progInputDigit(upper)
                    event.accepted = true
                    return
                }
                return
            }

            // Standard & Scientific keyboard bindings
            if (key === Qt.Key_Return || key === Qt.Key_Enter || txt === "=") {
                Calc.evaluate(); event.accepted = true; return
            }
            if (key === Qt.Key_Backspace) { Calc.backspace(); event.accepted = true; return }
            if (key === Qt.Key_Escape || key === Qt.Key_Delete) { Calc.clearAll(); event.accepted = true; return }

            if (txt.length === 1 && "0123456789.+-*/()%^!".indexOf(txt) >= 0) {
                Calc.inputToken(txt)
                event.accepted = true
            }
        }
    }

    RowLayout {
        anchors.fill: parent
        spacing: 0

        // Main Calculator Column
        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.margins: 16
            spacing: 12

            // 1. Header Bar: Mode Switcher + History & Theme Toggles
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                // Mode Segmented Pill
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 34
                    radius: 11
                    color: win.displayBg
                    border.width: 1
                    border.color: win.borderCol

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 3
                        spacing: 3

                        Repeater {
                            model: [
                                { id: "standard", label: "Standard" },
                                { id: "scientific", label: "Scientific" },
                                { id: "programmer", label: "Programmer" }
                            ]

                            delegate: Rectangle {
                                required property var modelData
                                readonly property bool active: Calc.mode === modelData.id

                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: 8
                                color: active
                                    ? win.accent
                                    : (modeMa.containsMouse ? win.hoverOverlay : "transparent")

                                Behavior on color { ColorAnimation { duration: 120 } }

                                Text {
                                    anchors.centerIn: parent
                                    text: modelData.label
                                    font.family: win.uiFont
                                    font.pixelSize: 11
                                    font.weight: active ? Font.DemiBold : Font.Medium
                                    color: active ? "#FFFFFF" : win.textSecondary
                                }

                                MouseArea {
                                    id: modeMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        Calc.mode = modelData.id
                                        keyCatcher.forceActiveFocus()
                                    }
                                }
                            }
                        }
                    }
                }

                // History Toggle (crisp theme-aware vector clock icon)
                Rectangle {
                    Layout.preferredWidth: 34
                    Layout.preferredHeight: 34
                    radius: 11
                    color: win.historyOpen
                        ? win.accentSoft
                        : (histBtnMa.containsMouse ? win.hoverOverlay : win.displayBg)
                    border.width: 1
                    border.color: win.historyOpen ? win.accent : win.borderCol

                    Canvas {
                        id: historyIcon
                        anchors.centerIn: parent
                        width: 18
                        height: 18
                        antialiasing: true

                        readonly property color strokeCol: win.historyOpen ? win.accent : win.textPrimary
                        onStrokeColChanged: requestPaint()
                        Component.onCompleted: requestPaint()

                        onPaint: {
                            const ctx = getContext("2d")
                            ctx.reset()
                            ctx.clearRect(0, 0, width, height)
                            ctx.strokeStyle = strokeCol
                            ctx.lineWidth = 1.7
                            ctx.lineCap = "round"
                            ctx.lineJoin = "round"

                            // Clock circle
                            ctx.beginPath()
                            ctx.arc(9, 9, 6.6, 0, Math.PI * 2)
                            ctx.stroke()

                            // Clock hands
                            ctx.beginPath()
                            ctx.moveTo(9, 5.2)
                            ctx.lineTo(9, 9.2)
                            ctx.lineTo(11.8, 10.8)
                            ctx.stroke()
                        }
                    }

                    MouseArea {
                        id: histBtnMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            win.historyOpen = !win.historyOpen
                            keyCatcher.forceActiveFocus()
                        }
                    }
                }

                // Light / Dark Toggle
                Rectangle {
                    Layout.preferredWidth: 34
                    Layout.preferredHeight: 34
                    radius: 11
                    color: themeMa.containsMouse ? win.hoverOverlay : win.displayBg
                    border.width: 1
                    border.color: win.borderCol

                    Text {
                        anchors.centerIn: parent
                        text: win.darkMode ? "☀" : "☾"
                        font.pixelSize: 14
                        color: win.textPrimary
                    }

                    MouseArea {
                        id: themeMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            win.darkMode = !win.darkMode
                            keyCatcher.forceActiveFocus()
                        }
                    }
                }
            }

            // 2. Display Card (Standard/Scientific vs Programmer)
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: Calc.mode === "programmer" ? 168 : 132
                radius: 18
                color: win.displayBg
                border.width: 1
                border.color: win.borderCol

                // Standard & Scientific Display
                ColumnLayout {
                    visible: Calc.mode !== "programmer"
                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 4

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        // Active Memory Badge
                        Rectangle {
                            visible: Calc.hasMemory
                            Layout.preferredHeight: 20
                            Layout.preferredWidth: memLbl.implicitWidth + 12
                            radius: 6
                            color: win.accentSoft

                            Text {
                                id: memLbl
                                anchors.centerIn: parent
                                text: "M " + Calc.memoryText
                                font.family: win.uiFont
                                font.pixelSize: 10
                                font.weight: Font.DemiBold
                                color: win.accent
                            }
                        }

                        // DEG/RAD Indicator in Scientific mode
                        Rectangle {
                            visible: Calc.mode === "scientific"
                            Layout.preferredHeight: 20
                            Layout.preferredWidth: 38
                            radius: 6
                            color: win.accentSoft

                            Text {
                                anchors.centerIn: parent
                                text: Calc.angleDegrees ? "DEG" : "RAD"
                                font.family: win.uiFont
                                font.pixelSize: 10
                                font.weight: Font.Bold
                                color: win.accent
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: Calc.angleDegrees = !Calc.angleDegrees
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignRight
                            text: Calc.expression
                            font.family: win.uiFont
                            font.pixelSize: 13
                            color: win.textSecondary
                            elide: Text.ElideLeft
                        }

                        // Copy Result Icon
                        Rectangle {
                            Layout.preferredWidth: 24
                            Layout.preferredHeight: 24
                            radius: 7
                            color: copyMa.containsMouse ? win.hoverOverlay : "transparent"

                            Text {
                                anchors.centerIn: parent
                                text: "⧉"
                                font.pixelSize: 12
                                color: win.textSecondary
                            }

                            MouseArea {
                                id: copyMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: Calc.copyResult()
                            }
                        }
                    }

                    Item { Layout.fillHeight: true }

                    Text {
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignRight
                        text: Calc.displayText
                        font.family: win.uiFont
                        font.pixelSize: Calc.displayText.length > 15 ? 24 : (Calc.displayText.length > 10 ? 32 : 40)
                        font.weight: Font.Light
                        color: Calc.hasError ? win.danger : win.textPrimary
                        elide: Text.ElideLeft
                    }

                    Text {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 18
                        horizontalAlignment: Text.AlignRight
                        text: Calc.livePreview
                        font.family: win.uiFont
                        font.pixelSize: 14
                        font.weight: Font.Medium
                        color: win.accent
                        elide: Text.ElideLeft
                    }
                }

                // Programmer 4-Base Live Display
                ColumnLayout {
                    visible: Calc.mode === "programmer"
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 4

                    RowLayout {
                        Layout.fillWidth: true

                        Text {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignRight
                            text: Calc.progExpr
                            font.family: "monospace"
                            font.pixelSize: 12
                            color: win.textSecondary
                            elide: Text.ElideLeft
                        }

                        Rectangle {
                            Layout.preferredWidth: 24
                            Layout.preferredHeight: 22
                            radius: 6
                            color: pCopyMa.containsMouse ? win.hoverOverlay : "transparent"

                            Text {
                                anchors.centerIn: parent
                                text: "⧉"
                                font.pixelSize: 11
                                color: win.textSecondary
                            }

                            MouseArea {
                                id: pCopyMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: Calc.copyResult()
                            }
                        }
                    }

                    Repeater {
                        model: [
                            { base: 16, tag: "HEX", val: Calc.hexValue },
                            { base: 10, tag: "DEC", val: Calc.decValue },
                            { base: 8,  tag: "OCT", val: Calc.octValue },
                            { base: 2,  tag: "BIN", val: Calc.binValue }
                        ]

                        delegate: Rectangle {
                            required property var modelData
                            readonly property bool active: Calc.progBase === modelData.base

                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: 8
                            color: active ? win.accentSoft : (baseMa.containsMouse ? win.hoverOverlay : "transparent")

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                spacing: 10

                                Rectangle {
                                    Layout.preferredWidth: 3
                                    Layout.preferredHeight: 14
                                    radius: 1.5
                                    color: active ? win.accent : "transparent"
                                }

                                Text {
                                    text: modelData.tag
                                    font.family: win.uiFont
                                    font.pixelSize: 11
                                    font.weight: Font.Bold
                                    color: active ? win.accent : win.textSecondary
                                    Layout.preferredWidth: 30
                                }

                                Text {
                                    Layout.fillWidth: true
                                    horizontalAlignment: Text.AlignRight
                                    text: modelData.val
                                    font.family: "monospace"
                                    font.pixelSize: active ? 15 : 12
                                    font.weight: active ? Font.DemiBold : Font.Normal
                                    color: active ? win.textPrimary : win.textSecondary
                                    elide: Text.ElideLeft
                                }
                            }

                            MouseArea {
                                id: baseMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    Calc.progBase = modelData.base
                                    keyCatcher.forceActiveFocus()
                                }
                            }
                        }
                    }
                }
            }

            // 3A. Memory Strip (Standard & Scientific)
            RowLayout {
                visible: Calc.mode !== "programmer"
                Layout.fillWidth: true
                Layout.preferredHeight: 30
                spacing: 8

                Repeater {
                    model: [
                        { label: "MC", enabled: Calc.hasMemory, action: "mc" },
                        { label: "MR", enabled: Calc.hasMemory, action: "mr" },
                        { label: "M+", enabled: true, action: "m+" },
                        { label: "M−", enabled: true, action: "m-" }
                    ]

                    delegate: Rectangle {
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: 9
                        opacity: modelData.enabled ? 1.0 : 0.35
                        color: (modelData.enabled && memKeyMa.containsMouse) ? win.hoverOverlay : "transparent"

                        Text {
                            anchors.centerIn: parent
                            text: modelData.label
                            font.family: win.uiFont
                            font.pixelSize: 11
                            font.weight: Font.DemiBold
                            color: win.textSecondary
                        }

                        MouseArea {
                            id: memKeyMa
                            anchors.fill: parent
                            enabled: modelData.enabled
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (modelData.action === "mc") Calc.memoryClear()
                                else if (modelData.action === "mr") Calc.memoryRecall()
                                else if (modelData.action === "m+") Calc.memoryAdd()
                                else Calc.memorySubtract()
                                keyCatcher.forceActiveFocus()
                            }
                        }
                    }
                }
            }

            // 3B + 3C. Standard & Scientific Keypad Area (Side-by-side in Scientific so number keys stay full-size!)
            RowLayout {
                visible: Calc.mode !== "programmer"
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 12

                // Left Scientific 4x5 Pad (only visible in Scientific mode; matches number pad height!)
                GridLayout {
                    visible: Calc.mode === "scientific"
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredWidth: 4
                    columns: 4
                    rowSpacing: 9
                    columnSpacing: 8

                    CalcKey {
                        label: Calc.angleDegrees ? "DEG" : "RAD"
                        variant: "op"
                        fontPx: 12
                        onPressedKey: Calc.angleDegrees = !Calc.angleDegrees
                    }
                    CalcKey { label: "sin";  variant: "fn"; fontPx: 14; onPressedKey: Calc.inputFunction("sin") }
                    CalcKey { label: "cos";  variant: "fn"; fontPx: 14; onPressedKey: Calc.inputFunction("cos") }
                    CalcKey { label: "tan";  variant: "fn"; fontPx: 14; onPressedKey: Calc.inputFunction("tan") }

                    CalcKey { label: "π";    variant: "fn"; fontPx: 16; onPressedKey: Calc.inputToken("π") }
                    CalcKey { label: "asin"; variant: "fn"; fontPx: 13; onPressedKey: Calc.inputFunction("asin") }
                    CalcKey { label: "acos"; variant: "fn"; fontPx: 13; onPressedKey: Calc.inputFunction("acos") }
                    CalcKey { label: "atan"; variant: "fn"; fontPx: 13; onPressedKey: Calc.inputFunction("atan") }

                    CalcKey { label: "e";    variant: "fn"; fontPx: 16; onPressedKey: Calc.inputToken("e") }
                    CalcKey { label: "ln";   variant: "fn"; fontPx: 14; onPressedKey: Calc.inputFunction("ln") }
                    CalcKey { label: "log";  variant: "fn"; fontPx: 14; onPressedKey: Calc.inputFunction("log") }
                    CalcKey { label: "10ˣ";  variant: "fn"; fontPx: 14; onPressedKey: Calc.inputFunction("pow10") }

                    CalcKey { label: "√";    variant: "fn"; fontPx: 17; onPressedKey: Calc.inputToken("√") }
                    CalcKey { label: "x²";   variant: "fn"; fontPx: 15; onPressedKey: Calc.inputFunction("sq") }
                    CalcKey { label: "xʸ";   variant: "fn"; fontPx: 15; onPressedKey: Calc.inputToken("^") }
                    CalcKey { label: "1/x";  variant: "fn"; fontPx: 14; onPressedKey: Calc.inputFunction("inv") }

                    CalcKey { label: "(";    variant: "fn"; fontPx: 16; onPressedKey: Calc.inputToken("(") }
                    CalcKey { label: ")";    variant: "fn"; fontPx: 16; onPressedKey: Calc.inputToken(")") }
                    CalcKey { label: "n!";   variant: "fn"; fontPx: 15; onPressedKey: Calc.inputFunction("fact") }
                    CalcKey { label: "|x|";  variant: "fn"; fontPx: 14; onPressedKey: Calc.inputFunction("abs") }
                }

                // Subtle vertical separator between Scientific and Number pads
                Rectangle {
                    visible: Calc.mode === "scientific"
                    Layout.preferredWidth: 1
                    Layout.fillHeight: true
                    Layout.topMargin: 6
                    Layout.bottomMargin: 6
                    color: win.borderCol
                }

                // Right Full-Size Standard 4x5 Number Keypad (always tall & roomy!)
                GridLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredWidth: 4.4
                    columns: 4
                    rowSpacing: 9
                    columnSpacing: 9

                    CalcKey { label: "AC"; variant: "danger"; fontPx: 15; onPressedKey: Calc.clearAll() }
                    CalcKey { label: "⌫";  variant: "fn";     fontPx: 17; onPressedKey: Calc.backspace() }
                    CalcKey { label: "%";  variant: "fn";     fontPx: 17; onPressedKey: Calc.inputToken("%") }
                    CalcKey { label: "÷";  variant: "op";     fontPx: 22; onPressedKey: Calc.inputToken("÷") }

                    CalcKey { label: "7"; fontPx: 20; onPressedKey: Calc.inputToken("7") }
                    CalcKey { label: "8"; fontPx: 20; onPressedKey: Calc.inputToken("8") }
                    CalcKey { label: "9"; fontPx: 20; onPressedKey: Calc.inputToken("9") }
                    CalcKey { label: "×"; variant: "op"; fontPx: 22; onPressedKey: Calc.inputToken("×") }

                    CalcKey { label: "4"; fontPx: 20; onPressedKey: Calc.inputToken("4") }
                    CalcKey { label: "5"; fontPx: 20; onPressedKey: Calc.inputToken("5") }
                    CalcKey { label: "6"; fontPx: 20; onPressedKey: Calc.inputToken("6") }
                    CalcKey { label: "−"; variant: "op"; fontPx: 22; onPressedKey: Calc.inputToken("−") }

                    CalcKey { label: "1"; fontPx: 20; onPressedKey: Calc.inputToken("1") }
                    CalcKey { label: "2"; fontPx: 20; onPressedKey: Calc.inputToken("2") }
                    CalcKey { label: "3"; fontPx: 20; onPressedKey: Calc.inputToken("3") }
                    CalcKey { label: "+"; variant: "op"; fontPx: 22; onPressedKey: Calc.inputToken("+") }

                    CalcKey { label: "±"; variant: "fn"; fontPx: 18; onPressedKey: Calc.toggleSign() }
                    CalcKey { label: "0"; fontPx: 20; onPressedKey: Calc.inputToken("0") }
                    CalcKey { label: "."; fontPx: 20; onPressedKey: Calc.inputToken(".") }
                    CalcKey { label: "="; variant: "equal"; fontPx: 24; onPressedKey: Calc.evaluate() }
                }
            }

            // 3D. Programmer 5x6 Keypad (Bitwise + Hex A-F + Base-aware digits)
            GridLayout {
                visible: Calc.mode === "programmer"
                Layout.fillWidth: true
                Layout.fillHeight: true
                columns: 5
                rowSpacing: 8
                columnSpacing: 8

                CalcKey { label: "AND"; variant: "fn"; fontPx: 12; onPressedKey: Calc.progOperator("AND") }
                CalcKey { label: "OR";  variant: "fn"; fontPx: 12; onPressedKey: Calc.progOperator("OR") }
                CalcKey { label: "XOR"; variant: "fn"; fontPx: 12; onPressedKey: Calc.progOperator("XOR") }
                CalcKey { label: "NOT"; variant: "fn"; fontPx: 12; onPressedKey: Calc.progBitwiseNot() }
                CalcKey { label: "MOD"; variant: "op"; fontPx: 12; onPressedKey: Calc.progOperator("MOD") }

                CalcKey { label: "A"; variant: "fn"; fontPx: 15; keyEnabled: Calc.progBase === 16; onPressedKey: Calc.progInputDigit("A") }
                CalcKey { label: "<<"; variant: "fn"; fontPx: 13; onPressedKey: Calc.progOperator("<<") }
                CalcKey { label: ">>"; variant: "fn"; fontPx: 13; onPressedKey: Calc.progOperator(">>") }
                CalcKey { label: "AC"; variant: "danger"; fontPx: 14; onPressedKey: Calc.progClear() }
                CalcKey { label: "⌫";  variant: "fn"; fontPx: 16; onPressedKey: Calc.progBackspace() }

                CalcKey { label: "B"; variant: "fn"; fontPx: 15; keyEnabled: Calc.progBase === 16; onPressedKey: Calc.progInputDigit("B") }
                CalcKey { label: "7"; keyEnabled: Calc.progBase >= 8;  onPressedKey: Calc.progInputDigit("7") }
                CalcKey { label: "8"; keyEnabled: Calc.progBase >= 10; onPressedKey: Calc.progInputDigit("8") }
                CalcKey { label: "9"; keyEnabled: Calc.progBase >= 10; onPressedKey: Calc.progInputDigit("9") }
                CalcKey { label: "÷"; variant: "op"; fontPx: 20; onPressedKey: Calc.progOperator("÷") }

                CalcKey { label: "C"; variant: "fn"; fontPx: 15; keyEnabled: Calc.progBase === 16; onPressedKey: Calc.progInputDigit("C") }
                CalcKey { label: "4"; keyEnabled: Calc.progBase >= 8; onPressedKey: Calc.progInputDigit("4") }
                CalcKey { label: "5"; keyEnabled: Calc.progBase >= 8; onPressedKey: Calc.progInputDigit("5") }
                CalcKey { label: "6"; keyEnabled: Calc.progBase >= 8; onPressedKey: Calc.progInputDigit("6") }
                CalcKey { label: "×"; variant: "op"; fontPx: 20; onPressedKey: Calc.progOperator("×") }

                CalcKey { label: "D"; variant: "fn"; fontPx: 15; keyEnabled: Calc.progBase === 16; onPressedKey: Calc.progInputDigit("D") }
                CalcKey { label: "1"; onPressedKey: Calc.progInputDigit("1") }
                CalcKey { label: "2"; keyEnabled: Calc.progBase >= 8; onPressedKey: Calc.progInputDigit("2") }
                CalcKey { label: "3"; keyEnabled: Calc.progBase >= 8; onPressedKey: Calc.progInputDigit("3") }
                CalcKey { label: "−"; variant: "op"; fontPx: 20; onPressedKey: Calc.progOperator("−") }

                CalcKey { label: "E"; variant: "fn"; fontPx: 15; keyEnabled: Calc.progBase === 16; onPressedKey: Calc.progInputDigit("E") }
                CalcKey { label: "F"; variant: "fn"; fontPx: 15; keyEnabled: Calc.progBase === 16; onPressedKey: Calc.progInputDigit("F") }
                CalcKey { label: "0"; onPressedKey: Calc.progInputDigit("0") }
                CalcKey { label: "+"; variant: "op"; fontPx: 20; onPressedKey: Calc.progOperator("+") }
                CalcKey { label: "="; variant: "equal"; fontPx: 22; onPressedKey: Calc.progEvaluate() }
            }
        }

        // 4. Collapsible Right Calculation History Drawer
        Rectangle {
            visible: win.historyOpen
            Layout.preferredWidth: win.historyOpen ? 240 : 0
            Layout.fillHeight: true
            color: win.displayBg

            Rectangle {
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                width: 1
                color: win.borderCol
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 14
                spacing: 10

                RowLayout {
                    Layout.fillWidth: true

                    Text {
                        text: "History"
                        font.family: win.uiFont
                        font.pixelSize: 14
                        font.weight: Font.DemiBold
                        color: win.textPrimary
                    }

                    Item { Layout.fillWidth: true }

                    Text {
                        visible: Calc.history.length > 0
                        text: "Clear"
                        font.family: win.uiFont
                        font.pixelSize: 11
                        font.weight: Font.Medium
                        color: win.accent

                        MouseArea {
                            anchors.fill: parent
                            anchors.margins: -4
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Calc.clearHistory()
                        }
                    }
                }

                ListView {
                    id: histList
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    spacing: 6
                    model: Calc.history
                    ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                    delegate: Rectangle {
                        required property int index
                        required property var modelData

                        width: histList.width
                        height: histCol.implicitHeight + 16
                        radius: 12
                        color: hMa.containsMouse ? win.hoverOverlay : win.keyFnBg
                        border.width: 1
                        border.color: win.borderCol

                        ColumnLayout {
                            id: histCol
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.margins: 10
                            spacing: 2

                            Text {
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignRight
                                text: modelData.expression
                                font.family: win.uiFont
                                font.pixelSize: 11
                                color: win.textSecondary
                                elide: Text.ElideLeft
                            }

                            Text {
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignRight
                                text: "= " + modelData.result
                                font.family: win.uiFont
                                font.pixelSize: 15
                                font.weight: Font.DemiBold
                                color: win.textPrimary
                                elide: Text.ElideLeft
                            }
                        }

                        MouseArea {
                            id: hMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                Calc.recallHistory(index)
                                keyCatcher.forceActiveFocus()
                            }
                        }
                    }

                    Text {
                        visible: histList.count === 0
                        anchors.centerIn: parent
                        text: "No calculations yet"
                        font.family: win.uiFont
                        font.pixelSize: 12
                        color: win.textSecondary
                    }
                }
            }
        }
    }

    // Bottom Toast Pill
    Rectangle {
        visible: win.toastMessage.length > 0
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 20
        height: 32
        width: toastLbl.implicitWidth + 24
        radius: 16
        color: win.darkMode ? "#E61E2940" : "#E6141B29"
        z: 50

        Text {
            id: toastLbl
            anchors.centerIn: parent
            text: win.toastMessage
            font.family: win.uiFont
            font.pixelSize: 11
            font.weight: Font.Medium
            color: "#FFFFFF"
        }
    }
}
