import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ApplicationWindow {
    id: win

    visible: true
    width: 1180
    height: 750
    minimumWidth: 840
    minimumHeight: 560
    title: (Photo.modified ? "● " : "") + Photo.fileName + " — Qwarks Photos"
    color: canvasBg

    property bool darkMode: true
    property string activeTool: "adjust" // "adjust" | "filters" | "transform" | "draw"
    property real zoomScale: 1.0

    // Interactive Crop rectangle (normalized 0..1 on the displayed photo)
    property bool cropActive: false
    property real cropX: 0.1
    property real cropY: 0.1
    property real cropW: 0.8
    property real cropH: 0.8
    property real cropAspect: 0 // 0 = Free, otherwise w/h ratio

    // Draw tool state
    property color brushColor: "#2697FF"
    property int brushSize: 8

    // Resize inputs
    property bool lockAspect: true
    property int resizeW: Photo.imageWidth
    property int resizeH: Photo.imageHeight

    // Toast feedback
    property string toastMessage: ""
    property bool toastError: false

    // Qwarks Light / Dark Palette
    readonly property color accent: darkMode ? "#2697FF" : "#0081FF"
    readonly property color accentSoft: darkMode ? "#362697FF" : "#220081FF"
    readonly property color danger: "#F04E4E"
    readonly property color chromeBg: darkMode ? "#121B2E" : "#EBF0F8"
    readonly property color sidebarBg: darkMode ? "#151F34" : "#F5F8FD"
    readonly property color canvasBg: darkMode ? "#0B101D" : "#DCE4F0"
    readonly property color cardBg: darkMode ? "#1C2842" : "#FFFFFF"
    readonly property color hoverBg: darkMode ? "#22FFFFFF" : "#120F172A"
    readonly property color borderCol: darkMode ? "#24FFFFFF" : "#180F172A"
    readonly property color textPrimary: darkMode ? "#F2F6FC" : "#141B29"
    readonly property color textSecondary: darkMode ? "#92A3BE" : "#55627A"
    readonly property string uiFont: "Inter"

    onClosing: Qt.quit()

    Component.onCompleted: {
        resizeW = Photo.imageWidth
        resizeH = Photo.imageHeight
        console.info("Qwarks Photos ready:", width + "x" + height, "img=" + Photo.imageWidth + "x" + Photo.imageHeight)
    }

    Connections {
        target: Photo
        function onImageChanged() {
            win.resizeW = Photo.imageWidth
            win.resizeH = Photo.imageHeight
        }
        function onStatusToast(msg, isErr) {
            win.toastMessage = msg
            win.toastError = isErr
            toastTimer.restart()
        }
    }

    Timer {
        id: toastTimer
        interval: 2400
        onTriggered: win.toastMessage = ""
    }

    function applyAspectRatio(ratio) {
        cropAspect = ratio
        if (ratio <= 0 || Photo.imageHeight <= 0) return
        const imgAspect = Photo.imageWidth / Photo.imageHeight
        let targetW = 0.8
        let targetH = targetW * (imgAspect / ratio)
        if (targetH > 0.85) {
            targetH = 0.85
            targetW = targetH * (ratio / imgAspect)
        }
        cropW = Math.max(0.1, Math.min(0.95, targetW))
        cropH = Math.max(0.1, Math.min(0.95, targetH))
        cropX = (1.0 - cropW) * 0.5
        cropY = (1.0 - cropH) * 0.5
    }

    function enterCropMode() {
        cropX = 0.1
        cropY = 0.1
        cropW = 0.8
        cropH = 0.8
        cropAspect = 0
        cropActive = true
    }

    // Reusable Adjustment Slider Component
    component AdjSlider: ColumnLayout {
        id: sRoot
        property string label: ""
        property int fromVal: -100
        property int toVal: 100
        property int currentVal: 0
        signal valueChangedByUser(int val)
        signal released()

        Layout.fillWidth: true
        spacing: 4

        RowLayout {
            Layout.fillWidth: true
            Text {
                text: sRoot.label
                font.family: win.uiFont
                font.pixelSize: 12
                font.weight: Font.Medium
                color: win.textPrimary
            }
            Item { Layout.fillWidth: true }
            Text {
                text: (sRoot.currentVal > 0 && sRoot.fromVal < 0 ? "+" : "") + sRoot.currentVal
                font.family: win.uiFont
                font.pixelSize: 11
                font.weight: Font.DemiBold
                color: sRoot.currentVal !== 0 ? win.accent : win.textSecondary

                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -4
                    cursorShape: Qt.PointingHandCursor
                    onDoubleClicked: {
                        sRoot.valueChangedByUser(0)
                        sRoot.released()
                    }
                }
            }
        }

        Slider {
            id: sl
            Layout.fillWidth: true
            from: sRoot.fromVal
            to: sRoot.toVal
            value: sRoot.currentVal
            stepSize: 1

            onMoved: sRoot.valueChangedByUser(Math.round(value))
            onPressedChanged: if (!pressed) sRoot.released()

            background: Rectangle {
                x: sl.leftPadding
                y: sl.topPadding + sl.availableHeight / 2 - height / 2
                width: sl.availableWidth
                height: 6
                radius: 3
                color: win.borderCol

                Rectangle {
                    readonly property real zeroPos: sRoot.fromVal < 0 ? 0.5 : 0.0
                    x: Math.min(zeroPos, sl.visualPosition) * parent.width
                    width: Math.abs(sl.visualPosition - zeroPos) * parent.width
                    height: parent.height
                    radius: 3
                    color: win.accent
                }
            }

            handle: Rectangle {
                x: sl.leftPadding + sl.visualPosition * (sl.availableWidth - width)
                y: sl.topPadding + sl.availableHeight / 2 - height / 2
                width: 16
                height: 16
                radius: 8
                color: "#FFFFFF"
                border.width: 2
                border.color: win.accent
            }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        // 1. Top Unified Header Toolbar
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 50
            color: win.chromeBg

            Rectangle {
                anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                height: 1; color: win.borderCol
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                spacing: 8

                // Emblem + Filename + Dimensions
                Rectangle {
                    Layout.preferredWidth: 28; Layout.preferredHeight: 28; radius: 8
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: "#38ACFF" }
                        GradientStop { position: 1.0; color: "#0073F0" }
                    }
                    Text { anchors.centerIn: parent; text: "◩"; font.pixelSize: 14; color: "#FFFFFF" }
                }

                ColumnLayout {
                    spacing: 0
                    Text {
                        text: Photo.fileName
                        font.family: win.uiFont; font.pixelSize: 13; font.weight: Font.DemiBold
                        color: win.textPrimary
                    }
                    Text {
                        text: Photo.imageWidth + " × " + Photo.imageHeight + " px"
                        font.family: win.uiFont; font.pixelSize: 10
                        color: win.textSecondary
                    }
                }

                Rectangle { Layout.preferredWidth: 1; Layout.preferredHeight: 20; color: win.borderCol; Layout.leftMargin: 4 }

                // Open
                Rectangle {
                    Layout.preferredHeight: 30; Layout.preferredWidth: openT.implicitWidth + 18; radius: 8
                    color: openMa.containsMouse ? win.hoverBg : "transparent"
                    border.width: 1; border.color: win.borderCol
                    Text { id: openT; anchors.centerIn: parent; text: "Open"; font.family: win.uiFont; font.pixelSize: 11; font.weight: Font.Medium; color: win.textPrimary }
                    MouseArea {
                        id: openMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: filePicker.openForLoad(Photo.filePath.length > 0 ? Photo.parentDir(Photo.filePath) : Photo.picturesDir())
                    }
                }

                // Undo / Redo
                Rectangle {
                    Layout.preferredHeight: 30; Layout.preferredWidth: 32; radius: 8
                    color: (Photo.canUndo && undoMa.containsMouse) ? win.hoverBg : "transparent"
                    border.width: 1; border.color: win.borderCol
                    opacity: Photo.canUndo ? 1.0 : 0.35
                    Text { anchors.centerIn: parent; text: "↶"; font.pixelSize: 15; color: win.textPrimary }
                    MouseArea { id: undoMa; anchors.fill: parent; enabled: Photo.canUndo; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Photo.undo() }
                }

                Rectangle {
                    Layout.preferredHeight: 30; Layout.preferredWidth: 32; radius: 8
                    color: (Photo.canRedo && redoMa.containsMouse) ? win.hoverBg : "transparent"
                    border.width: 1; border.color: win.borderCol
                    opacity: Photo.canRedo ? 1.0 : 0.35
                    Text { anchors.centerIn: parent; text: "↷"; font.pixelSize: 15; color: win.textPrimary }
                    MouseArea { id: redoMa; anchors.fill: parent; enabled: Photo.canRedo; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Photo.redo() }
                }

                // Hold to Compare Original
                Rectangle {
                    Layout.preferredHeight: 30; Layout.preferredWidth: cmpT.implicitWidth + 18; radius: 8
                    color: Photo.showingOriginal ? win.accentSoft : (cmpMa.containsMouse ? win.hoverBg : "transparent")
                    border.width: 1; border.color: Photo.showingOriginal ? win.accent : win.borderCol
                    Text {
                        id: cmpT; anchors.centerIn: parent
                        text: Photo.showingOriginal ? "Original" : "Compare"
                        font.family: win.uiFont; font.pixelSize: 11; font.weight: Font.Medium
                        color: Photo.showingOriginal ? win.accent : win.textPrimary
                    }
                    MouseArea {
                        id: cmpMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onPressed: Photo.showingOriginal = true
                        onReleased: Photo.showingOriginal = false
                        onCanceled: Photo.showingOriginal = false
                    }
                }

                Item { Layout.fillWidth: true }

                // Zoom Controls
                Rectangle {
                    Layout.preferredHeight: 30; Layout.preferredWidth: zRow.implicitWidth + 14; radius: 8
                    color: win.cardBg; border.width: 1; border.color: win.borderCol

                    RowLayout {
                        id: zRow; anchors.centerIn: parent; spacing: 8
                        Text {
                            text: "−"; font.pixelSize: 14; color: win.textSecondary
                            MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor; onClicked: win.zoomScale = Math.max(0.25, win.zoomScale - 0.15) }
                        }
                        Text {
                            text: Math.round(win.zoomScale * 100) + "%"
                            font.family: win.uiFont; font.pixelSize: 11; font.weight: Font.Medium; color: win.textPrimary
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.zoomScale = 1.0 }
                        }
                        Text {
                            text: "+"; font.pixelSize: 14; color: win.textSecondary
                            MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor; onClicked: win.zoomScale = Math.min(3.0, win.zoomScale + 0.15) }
                        }
                    }
                }

                // Light / Dark Toggle
                Rectangle {
                    Layout.preferredWidth: 30; Layout.preferredHeight: 30; radius: 8
                    color: thMa.containsMouse ? win.hoverBg : "transparent"
                    border.width: 1; border.color: win.borderCol
                    Text { anchors.centerIn: parent; text: win.darkMode ? "☀" : "☾"; font.pixelSize: 13; color: win.textPrimary }
                    MouseArea { id: thMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.darkMode = !win.darkMode }
                }

                // Export / Save
                Rectangle {
                    Layout.preferredHeight: 30; Layout.preferredWidth: expT.implicitWidth + 22; radius: 8
                    color: expMa.containsMouse ? Qt.lighter(win.accent, 1.08) : win.accent
                    Text { id: expT; anchors.centerIn: parent; text: "Export"; font.family: win.uiFont; font.pixelSize: 11; font.weight: Font.DemiBold; color: "#FFFFFF" }
                    MouseArea {
                        id: expMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: filePicker.openForSave(Photo.filePath.length > 0 ? Photo.parentDir(Photo.filePath) : Photo.picturesDir(), Photo.fileName)
                    }
                }
            }
        }

        // 2. Main Split: Photo Canvas | Right Inspector Sidebar
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 0

            // Photo Viewport Canvas
            Item {
                id: viewport
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true

                WheelHandler {
                    onWheel: function(event) {
                        const factor = event.angleDelta.y > 0 ? 0.12 : -0.12
                        win.zoomScale = Math.max(0.25, Math.min(3.0, win.zoomScale + factor))
                    }
                }

                // Compute fitted display geometry inside viewport
                readonly property real pad: 36
                readonly property real availW: Math.max(100, width - pad * 2)
                readonly property real availH: Math.max(100, height - pad * 2)
                readonly property real imgRatio: Photo.imageHeight > 0 ? (Photo.imageWidth / Photo.imageHeight) : 1.0
                readonly property real fitW: (availW / availH > imgRatio) ? (availH * imgRatio) : availW
                readonly property real fitH: (availW / availH > imgRatio) ? availH : (availW / imgRatio)

                Item {
                    id: photoFrame
                    anchors.centerIn: parent
                    width: viewport.fitW * win.zoomScale
                    height: viewport.fitH * win.zoomScale

                    // Subtle studio shadow under image
                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: -2
                        radius: 4
                        color: "#55000000"
                    }

                    Image {
                        id: photoImg
                        anchors.fill: parent
                        source: "image://photo/current?" + Photo.revision
                        cache: false
                        smooth: true
                        fillMode: Image.Stretch
                    }

                    // Freehand Drawing Interaction Overlay (active on "draw" tab)
                    MouseArea {
                        anchors.fill: parent
                        enabled: win.activeTool === "draw" && !win.cropActive
                        cursorShape: Qt.CrossCursor
                        onPressed: function(mouse) {
                            const nx = Math.max(0, Math.min(1, mouse.x / width))
                            const ny = Math.max(0, Math.min(1, mouse.y / height))
                            const scaledBrush = win.brushSize * (Photo.imageWidth / Math.max(1, width))
                            Photo.beginStroke(nx, ny, win.brushColor, scaledBrush)
                        }
                        onPositionChanged: function(mouse) {
                            if (!pressed) return
                            const nx = Math.max(0, Math.min(1, mouse.x / width))
                            const ny = Math.max(0, Math.min(1, mouse.y / height))
                            Photo.extendStroke(nx, ny)
                        }
                        onReleased: Photo.endStroke()
                    }

                    // Interactive Crop Overlay
                    Item {
                        id: cropOverlay
                        anchors.fill: parent
                        visible: win.cropActive

                        readonly property real rx: win.cropX * width
                        readonly property real ry: win.cropY * height
                        readonly property real rw: win.cropW * width
                        readonly property real rh: win.cropH * height

                        // Dimmed exterior scrims (4 strips around crop box)
                        Rectangle { x: 0; y: 0; width: parent.width; height: cropOverlay.ry; color: "#88000000" }
                        Rectangle { x: 0; y: cropOverlay.ry + cropOverlay.rh; width: parent.width; height: parent.height - (cropOverlay.ry + cropOverlay.rh); color: "#88000000" }
                        Rectangle { x: 0; y: cropOverlay.ry; width: cropOverlay.rx; height: cropOverlay.rh; color: "#88000000" }
                        Rectangle { x: cropOverlay.rx + cropOverlay.rw; y: cropOverlay.ry; width: parent.width - (cropOverlay.rx + cropOverlay.rw); height: cropOverlay.rh; color: "#88000000" }

                        // Draggable Crop Box
                        Rectangle {
                            id: cropRect
                            x: cropOverlay.rx
                            y: cropOverlay.ry
                            width: cropOverlay.rw
                            height: cropOverlay.rh
                            color: "transparent"
                            border.width: 2
                            border.color: "#FFFFFF"

                            // Rule-of-thirds gridlines
                            Rectangle { x: parent.width / 3; y: 0; width: 1; height: parent.height; color: "#66FFFFFF" }
                            Rectangle { x: parent.width * 2 / 3; y: 0; width: 1; height: parent.height; color: "#66FFFFFF" }
                            Rectangle { x: 0; y: parent.height / 3; width: parent.width; height: 1; color: "#66FFFFFF" }
                            Rectangle { x: 0; y: parent.height * 2 / 3; width: parent.width; height: 1; color: "#66FFFFFF" }

                            // Drag interior to move crop box
                            MouseArea {
                                anchors.fill: parent
                                anchors.margins: 12
                                cursorShape: Qt.SizeAllCursor
                                property real startX: 0
                                property real startY: 0
                                property real origCX: 0
                                property real origCY: 0
                                onPressed: function(m) {
                                    startX = m.x; startY = m.y
                                    origCX = win.cropX; origCY = win.cropY
                                }
                                onPositionChanged: function(m) {
                                    if (!pressed) return
                                    const dx = (m.x - startX) / cropOverlay.width
                                    const dy = (m.y - startY) / cropOverlay.height
                                    win.cropX = Math.max(0, Math.min(1.0 - win.cropW, origCX + dx))
                                    win.cropY = Math.max(0, Math.min(1.0 - win.cropH, origCY + dy))
                                }
                            }

                            // Top-Left Resize Handle
                            Rectangle {
                                width: 16; height: 16; radius: 8
                                x: -8; y: -8
                                color: win.accent; border.width: 2; border.color: "#FFFFFF"
                                MouseArea {
                                    anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.SizeFDiagCursor
                                    onPositionChanged: function(m) {
                                        if (!pressed) return
                                        const pt = mapToItem(cropOverlay, m.x, m.y)
                                        const nx = Math.max(0, Math.min(win.cropX + win.cropW - 0.08, pt.x / cropOverlay.width))
                                        const ny = Math.max(0, Math.min(win.cropY + win.cropH - 0.08, pt.y / cropOverlay.height))
                                        win.cropW = (win.cropX + win.cropW) - nx
                                        win.cropH = (win.cropY + win.cropH) - ny
                                        win.cropX = nx
                                        win.cropY = ny
                                    }
                                }
                            }

                            // Bottom-Right Resize Handle
                            Rectangle {
                                width: 16; height: 16; radius: 8
                                x: parent.width - 8; y: parent.height - 8
                                color: win.accent; border.width: 2; border.color: "#FFFFFF"
                                MouseArea {
                                    anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.SizeFDiagCursor
                                    onPositionChanged: function(m) {
                                        if (!pressed) return
                                        const pt = mapToItem(cropOverlay, m.x, m.y)
                                        win.cropW = Math.max(0.08, Math.min(1.0 - win.cropX, pt.x / cropOverlay.width - win.cropX))
                                        win.cropH = Math.max(0.08, Math.min(1.0 - win.cropY, pt.y / cropOverlay.height - win.cropY))
                                    }
                                }
                            }
                        }
                    }
                }

                // Floating Crop Confirm Bar at bottom of canvas
                Rectangle {
                    visible: win.cropActive
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 18
                    height: 40
                    width: cropBarRow.implicitWidth + 20
                    radius: 20
                    color: win.chromeBg
                    border.width: 1
                    border.color: win.borderCol

                    RowLayout {
                        id: cropBarRow
                        anchors.centerIn: parent
                        spacing: 8

                        Text {
                            text: Math.round(win.cropW * Photo.imageWidth) + " × " + Math.round(win.cropH * Photo.imageHeight)
                            font.family: win.uiFont; font.pixelSize: 11; color: win.textSecondary
                        }

                        Rectangle {
                            Layout.preferredHeight: 28; Layout.preferredWidth: 68; radius: 14
                            color: cCropMa.containsMouse ? win.hoverBg : "transparent"
                            border.width: 1; border.color: win.borderCol
                            Text { anchors.centerIn: parent; text: "Cancel"; font.family: win.uiFont; font.pixelSize: 11; color: win.textPrimary }
                            MouseArea { id: cCropMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.cropActive = false }
                        }

                        Rectangle {
                            Layout.preferredHeight: 28; Layout.preferredWidth: 88; radius: 14
                            color: aCropMa.containsMouse ? Qt.lighter(win.accent, 1.08) : win.accent
                            Text { anchors.centerIn: parent; text: "Apply Crop"; font.family: win.uiFont; font.pixelSize: 11; font.weight: Font.DemiBold; color: "#FFFFFF" }
                            MouseArea {
                                id: aCropMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    Photo.cropNormalized(win.cropX, win.cropY, win.cropW, win.cropH)
                                    win.cropActive = false
                                }
                            }
                        }
                    }
                }
            }

            // Right Editing Sidebar
            Rectangle {
                Layout.preferredWidth: 296
                Layout.fillHeight: true
                color: win.sidebarBg

                Rectangle {
                    anchors.top: parent.top; anchors.bottom: parent.bottom; anchors.left: parent.left
                    width: 1; color: win.borderCol
                }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 14
                    spacing: 14

                    // 4-Tab Tool Switcher: Adjust | Filters | Transform | Draw
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 34
                        radius: 10
                        color: win.cardBg
                        border.width: 1
                        border.color: win.borderCol

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: 3
                            spacing: 2

                            Repeater {
                                model: [
                                    { id: "adjust", label: "Adjust" },
                                    { id: "filters", label: "Filters" },
                                    { id: "transform", label: "Transform" },
                                    { id: "draw", label: "Draw" }
                                ]

                                delegate: Rectangle {
                                    required property var modelData
                                    readonly property bool active: win.activeTool === modelData.id

                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    radius: 7
                                    color: active ? win.accent : (tMa.containsMouse ? win.hoverBg : "transparent")

                                    Text {
                                        anchors.centerIn: parent
                                        text: modelData.label
                                        font.family: win.uiFont
                                        font.pixelSize: 11
                                        font.weight: active ? Font.DemiBold : Font.Medium
                                        color: active ? "#FFFFFF" : win.textSecondary
                                    }

                                    MouseArea {
                                        id: tMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            win.activeTool = modelData.id
                                            if (modelData.id !== "transform") win.cropActive = false
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Scrollable Tool Body
                    Flickable {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        contentHeight: toolCol.implicitHeight
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds

                        ColumnLayout {
                            id: toolCol
                            width: parent.width
                            spacing: 14

                            // --- TAB 1: ADJUSTMENTS ---
                            ColumnLayout {
                                visible: win.activeTool === "adjust"
                                Layout.fillWidth: true
                                spacing: 12

                                AdjSlider { label: "Brightness"; currentVal: Photo.brightness; onValueChangedByUser: function(v) { Photo.brightness = v }; onReleased: Photo.commitAdjustmentsSnapshot() }
                                AdjSlider { label: "Exposure";   currentVal: Photo.exposure;   onValueChangedByUser: function(v) { Photo.exposure = v };   onReleased: Photo.commitAdjustmentsSnapshot() }
                                AdjSlider { label: "Contrast";   currentVal: Photo.contrast;   onValueChangedByUser: function(v) { Photo.contrast = v };   onReleased: Photo.commitAdjustmentsSnapshot() }
                                AdjSlider { label: "Saturation"; currentVal: Photo.saturation; onValueChangedByUser: function(v) { Photo.saturation = v }; onReleased: Photo.commitAdjustmentsSnapshot() }
                                AdjSlider { label: "Warmth";     currentVal: Photo.warmth;     onValueChangedByUser: function(v) { Photo.warmth = v };     onReleased: Photo.commitAdjustmentsSnapshot() }
                                AdjSlider { label: "Vignette";   fromVal: 0; toVal: 100; currentVal: Photo.vignette; onValueChangedByUser: function(v) { Photo.vignette = v }; onReleased: Photo.commitAdjustmentsSnapshot() }
                                AdjSlider { label: "Soften / Blur"; fromVal: 0; toVal: 100; currentVal: Photo.blur; onValueChangedByUser: function(v) { Photo.blur = v }; onReleased: Photo.commitAdjustmentsSnapshot() }

                                Rectangle {
                                    Layout.fillWidth: true; Layout.preferredHeight: 34; Layout.topMargin: 4; radius: 10
                                    color: rstAdjMa.containsMouse ? win.hoverBg : win.cardBg
                                    border.width: 1; border.color: win.borderCol
                                    Text { anchors.centerIn: parent; text: "Reset Adjustments"; font.family: win.uiFont; font.pixelSize: 12; color: win.textPrimary }
                                    MouseArea { id: rstAdjMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Photo.resetAdjustments() }
                                }
                            }

                            // --- TAB 2: FILTERS ---
                            GridLayout {
                                visible: win.activeTool === "filters"
                                Layout.fillWidth: true
                                columns: 2
                                rowSpacing: 10
                                columnSpacing: 10

                                Repeater {
                                    model: [
                                        { name: "Original", swatchA: "#2697FF", swatchB: "#60A5FA" },
                                        { name: "Vivid",    swatchA: "#EC4899", swatchB: "#F59E0B" },
                                        { name: "Warm",     swatchA: "#F97316", swatchB: "#FBBF24" },
                                        { name: "Cool",     swatchA: "#0EA5E9", swatchB: "#6366F1" },
                                        { name: "Noir",     swatchA: "#1F2937", swatchB: "#9CA3AF" },
                                        { name: "Sepia",    swatchA: "#92400E", swatchB: "#D6B28D" },
                                        { name: "Fade",     swatchA: "#64748B", swatchB: "#CBD5E1" }
                                    ]

                                    delegate: Rectangle {
                                        required property var modelData
                                        readonly property bool active: Photo.filterName === modelData.name

                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 74
                                        radius: 13
                                        color: active ? win.accentSoft : (fMa.containsMouse ? win.hoverBg : win.cardBg)
                                        border.width: active ? 1.5 : 1
                                        border.color: active ? win.accent : win.borderCol

                                        ColumnLayout {
                                            anchors.fill: parent
                                            anchors.margins: 10
                                            spacing: 6

                                            Rectangle {
                                                Layout.fillWidth: true
                                                Layout.preferredHeight: 28
                                                radius: 8
                                                gradient: Gradient {
                                                    orientation: Gradient.Horizontal
                                                    GradientStop { position: 0.0; color: modelData.swatchA }
                                                    GradientStop { position: 1.0; color: modelData.swatchB }
                                                }
                                            }

                                            Text {
                                                Layout.alignment: Qt.AlignHCenter
                                                text: modelData.name
                                                font.family: win.uiFont; font.pixelSize: 12
                                                font.weight: active ? Font.DemiBold : Font.Medium
                                                color: active ? win.accent : win.textPrimary
                                            }
                                        }

                                        MouseArea {
                                            id: fMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                            onClicked: Photo.filterName = modelData.name
                                        }
                                    }
                                }
                            }

                            // --- TAB 3: TRANSFORM (Rotate, Flip, Crop, Resize) ---
                            ColumnLayout {
                                visible: win.activeTool === "transform"
                                Layout.fillWidth: true
                                spacing: 14

                                Text { text: "ROTATE & FLIP"; font.family: win.uiFont; font.pixelSize: 10; font.weight: Font.DemiBold; font.letterSpacing: 0.7; color: win.textSecondary }

                                GridLayout {
                                    Layout.fillWidth: true
                                    columns: 2
                                    rowSpacing: 8
                                    columnSpacing: 8

                                    Repeater {
                                        model: [
                                            { label: "↺ Rotate Left",  action: "rotL" },
                                            { label: "↻ Rotate Right", action: "rotR" },
                                            { label: "⇄ Flip Horiz",   action: "flipH" },
                                            { label: "⇅ Flip Vert",    action: "flipV" }
                                        ]
                                        delegate: Rectangle {
                                            required property var modelData
                                            Layout.fillWidth: true; Layout.preferredHeight: 38; radius: 10
                                            color: tfMa.containsMouse ? win.hoverBg : win.cardBg
                                            border.width: 1; border.color: win.borderCol
                                            Text { anchors.centerIn: parent; text: modelData.label; font.family: win.uiFont; font.pixelSize: 12; color: win.textPrimary }
                                            MouseArea {
                                                id: tfMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    if (modelData.action === "rotL") Photo.rotateLeft()
                                                    else if (modelData.action === "rotR") Photo.rotateRight()
                                                    else if (modelData.action === "flipH") Photo.flipHorizontal()
                                                    else Photo.flipVertical()
                                                }
                                            }
                                        }
                                    }
                                }

                                Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: win.borderCol }

                                Text { text: "CROP"; font.family: win.uiFont; font.pixelSize: 10; font.weight: Font.DemiBold; font.letterSpacing: 0.7; color: win.textSecondary }

                                Rectangle {
                                    Layout.fillWidth: true; Layout.preferredHeight: 36; radius: 10
                                    color: win.cropActive ? win.accent : (cropBtnMa.containsMouse ? win.hoverBg : win.cardBg)
                                    border.width: win.cropActive ? 0 : 1; border.color: win.borderCol
                                    Text {
                                        anchors.centerIn: parent
                                        text: win.cropActive ? "Crop Box Active (Drag on Photo)" : "Start Interactive Crop"
                                        font.family: win.uiFont; font.pixelSize: 12; font.weight: Font.Medium
                                        color: win.cropActive ? "#FFFFFF" : win.textPrimary
                                    }
                                    MouseArea {
                                        id: cropBtnMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onClicked: win.cropActive ? (win.cropActive = false) : win.enterCropMode()
                                    }
                                }

                                RowLayout {
                                    visible: win.cropActive
                                    Layout.fillWidth: true
                                    spacing: 6

                                    Repeater {
                                        model: [
                                            { label: "Free", r: 0 },
                                            { label: "1:1",  r: 1.0 },
                                            { label: "16:9", r: 16.0 / 9.0 },
                                            { label: "4:3",  r: 4.0 / 3.0 },
                                            { label: "3:2",  r: 1.5 }
                                        ]
                                        delegate: Rectangle {
                                            required property var modelData
                                            readonly property bool sel: Math.abs(win.cropAspect - modelData.r) < 0.01
                                            Layout.fillWidth: true; Layout.preferredHeight: 28; radius: 8
                                            color: sel ? win.accentSoft : win.cardBg
                                            border.width: 1; border.color: sel ? win.accent : win.borderCol
                                            Text { anchors.centerIn: parent; text: modelData.label; font.family: win.uiFont; font.pixelSize: 11; color: sel ? win.accent : win.textPrimary }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.applyAspectRatio(modelData.r) }
                                        }
                                    }
                                }

                                Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: win.borderCol }

                                Text { text: "RESIZE (PX)"; font.family: win.uiFont; font.pixelSize: 10; font.weight: Font.DemiBold; font.letterSpacing: 0.7; color: win.textSecondary }

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 8

                                    Rectangle {
                                        Layout.fillWidth: true; Layout.preferredHeight: 34; radius: 9
                                        color: win.cardBg; border.width: 1; border.color: win.borderCol
                                        TextInput {
                                            id: wInput
                                            anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10
                                            verticalAlignment: TextInput.AlignVCenter
                                            font.family: win.uiFont; font.pixelSize: 12; color: win.textPrimary
                                            text: String(win.resizeW)
                                            validator: IntValidator { bottom: 16; top: 8192 }
                                            onTextEdited: {
                                                const v = parseInt(text)
                                                if (!isNaN(v) && v >= 16) {
                                                    win.resizeW = v
                                                    if (win.lockAspect && Photo.imageWidth > 0) {
                                                        win.resizeH = Math.max(16, Math.round(v * Photo.imageHeight / Photo.imageWidth))
                                                    }
                                                }
                                            }
                                        }
                                    }

                                    Text { text: "×"; color: win.textSecondary; font.pixelSize: 14 }

                                    Rectangle {
                                        Layout.fillWidth: true; Layout.preferredHeight: 34; radius: 9
                                        color: win.cardBg; border.width: 1; border.color: win.borderCol
                                        TextInput {
                                            id: hInput
                                            anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10
                                            verticalAlignment: TextInput.AlignVCenter
                                            font.family: win.uiFont; font.pixelSize: 12; color: win.textPrimary
                                            text: String(win.resizeH)
                                            validator: IntValidator { bottom: 16; top: 8192 }
                                            onTextEdited: {
                                                const v = parseInt(text)
                                                if (!isNaN(v) && v >= 16) {
                                                    win.resizeH = v
                                                    if (win.lockAspect && Photo.imageHeight > 0) {
                                                        win.resizeW = Math.max(16, Math.round(v * Photo.imageWidth / Photo.imageHeight))
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 8

                                    Rectangle {
                                        Layout.fillWidth: true; Layout.preferredHeight: 32; radius: 9
                                        color: win.lockAspect ? win.accentSoft : win.cardBg
                                        border.width: 1; border.color: win.lockAspect ? win.accent : win.borderCol
                                        Text {
                                            anchors.centerIn: parent
                                            text: win.lockAspect ? "Ratio Locked" : "Free Ratio"
                                            font.family: win.uiFont; font.pixelSize: 11; color: win.lockAspect ? win.accent : win.textSecondary
                                        }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.lockAspect = !win.lockAspect }
                                    }

                                    Rectangle {
                                        Layout.preferredWidth: 96; Layout.preferredHeight: 32; radius: 9
                                        color: rszMa.containsMouse ? Qt.lighter(win.accent, 1.08) : win.accent
                                        Text { anchors.centerIn: parent; text: "Apply Resize"; font.family: win.uiFont; font.pixelSize: 11; font.weight: Font.DemiBold; color: "#FFFFFF" }
                                        MouseArea { id: rszMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Photo.resizeImage(win.resizeW, win.resizeH) }
                                    }
                                }
                            }

                            // --- TAB 4: DRAW / ANNOTATE ---
                            ColumnLayout {
                                visible: win.activeTool === "draw"
                                Layout.fillWidth: true
                                spacing: 14

                                Text {
                                    Layout.fillWidth: true
                                    wrapMode: Text.Wrap
                                    text: "Drag directly on the photo canvas to draw freehand annotations. Press Ctrl+Z to undo any stroke."
                                    font.family: win.uiFont
                                    font.pixelSize: 12
                                    color: win.textSecondary
                                }

                                Text { text: "BRUSH COLOR"; font.family: win.uiFont; font.pixelSize: 10; font.weight: Font.DemiBold; font.letterSpacing: 0.7; color: win.textSecondary }

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 10

                                    Repeater {
                                        model: ["#2697FF", "#F04E4E", "#FBBF24", "#22C55E", "#A855F7", "#FFFFFF", "#111827"]
                                        delegate: Rectangle {
                                            required property string modelData
                                            readonly property bool selected: win.brushColor === Qt.color(modelData)
                                            Layout.preferredWidth: 28
                                            Layout.preferredHeight: 28
                                            radius: 14
                                            color: modelData
                                            border.width: selected ? 3 : 1
                                            border.color: selected ? win.accent : win.borderCol
                                            scale: selected ? 1.12 : 1.0
                                            Behavior on scale { NumberAnimation { duration: 100 } }

                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: win.brushColor = modelData
                                            }
                                        }
                                    }
                                }

                                AdjSlider {
                                    label: "Brush Size"
                                    fromVal: 2
                                    toVal: 42
                                    currentVal: win.brushSize
                                    onValueChangedByUser: function(v) { win.brushSize = v }
                                }
                            }
                        }
                    }

                    // Bottom Reset All button
                    Rectangle {
                        Layout.fillWidth: true; Layout.preferredHeight: 1; color: win.borderCol
                    }

                    Rectangle {
                        Layout.fillWidth: true; Layout.preferredHeight: 34; radius: 10
                        color: rstAllMa.containsMouse ? win.danger : "transparent"
                        border.width: 1; border.color: rstAllMa.containsMouse ? win.danger : win.borderCol
                        Text {
                            anchors.centerIn: parent
                            text: "Restore Original"
                            font.family: win.uiFont; font.pixelSize: 12; font.weight: Font.Medium
                            color: rstAllMa.containsMouse ? "#FFFFFF" : win.textSecondary
                        }
                        MouseArea { id: rstAllMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Photo.resetAll() }
                    }
                }
            }
        }
    }

    // Built-In Safe File Picker Modal (Open & Export)
    PhotoFilePicker {
        id: filePicker
        darkMode: win.darkMode
        onFileChosen: function(path) {
            if (filePicker.mode === "open") {
                if (Photo.openImage(path)) {
                    win.zoomScale = 1.0
                    win.cropActive = false
                }
            } else {
                Photo.saveImage(path, 92)
            }
        }
    }

    // Bottom Toast Pill
    Rectangle {
        visible: win.toastMessage.length > 0
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 22
        height: 34
        width: tLbl.implicitWidth + 28
        radius: 17
        color: win.toastError ? win.danger : (win.darkMode ? "#E61E2940" : "#E6141B29")
        z: 98

        Text {
            id: tLbl; anchors.centerIn: parent; text: win.toastMessage
            font.family: win.uiFont; font.pixelSize: 12; font.weight: Font.Medium; color: "#FFFFFF"
        }
    }

    // Shortcuts
    Shortcut { sequence: "Ctrl+O"; onActivated: filePicker.openForLoad(Photo.filePath.length > 0 ? Photo.parentDir(Photo.filePath) : Photo.picturesDir()) }
    Shortcut { sequence: "Ctrl+S"; onActivated: filePicker.openForSave(Photo.filePath.length > 0 ? Photo.parentDir(Photo.filePath) : Photo.picturesDir(), Photo.fileName) }
    Shortcut { sequence: "Ctrl+Z"; onActivated: Photo.undo() }
    Shortcut { sequences: ["Ctrl+Shift+Z", "Ctrl+Y"]; onActivated: Photo.redo() }
    Shortcut { sequences: ["Ctrl++", "Ctrl+="]; onActivated: win.zoomScale = Math.min(3.0, win.zoomScale + 0.15) }
    Shortcut { sequence: "Ctrl+-"; onActivated: win.zoomScale = Math.max(0.25, win.zoomScale - 0.15) }
    Shortcut { sequence: "Ctrl+0"; onActivated: win.zoomScale = 1.0 }
    Shortcut { sequence: "Escape"; onActivated: win.cropActive = false }
    Shortcut { sequence: "Ctrl+Q"; onActivated: Qt.quit() }
}
