import QtQuick
import QtQuick.Layouts
import "components"

GlassPanel {
    id: root

    implicitWidth: 272
    implicitHeight: 72
    width: implicitWidth
    height: implicitHeight
    cornerRadius: root.theme.radiusPanel

    opacity: OsdManager.visible ? 1.0 : 0.0
    scale: OsdManager.visible ? 1.0 : 0.92
    visible: opacity > 0.01 || OsdManager.visible

    onVisibleChanged: {
        if (visible) {
            Qt.callLater(root.syncBackdrop)
            osdIconCanvas.requestPaint()
        }
    }

    transform: Translate {
        y: OsdManager.visible ? 0 : 12
        Behavior on y {
            NumberAnimation { duration: 190; easing.type: Easing.OutCubic }
        }
    }

    Behavior on opacity {
        NumberAnimation { duration: 170; easing.type: Easing.OutCubic }
    }

    Behavior on scale {
        NumberAnimation { duration: 190; easing.type: Easing.OutCubic }
    }

    Connections {
        target: OsdManager
        function onStateChanged() {
            if (OsdManager.visible) {
                Qt.callLater(root.syncBackdrop)
            }
            osdIconCanvas.requestPaint()
        }
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 15
        anchors.rightMargin: 18
        spacing: 14

        // Tinted icon badge
        Rectangle {
            Layout.preferredWidth: 42
            Layout.preferredHeight: 42
            radius: 14
            color: OsdManager.muted
                ? Qt.rgba(0.94, 0.31, 0.31, root.theme.darkMode ? 0.24 : 0.15)
                : root.theme.accentSoft

            Behavior on color { ColorAnimation { duration: 140 } }

            Canvas {
                id: osdIconCanvas
                anchors.centerIn: parent
                width: 24
                height: 24
                antialiasing: true

                readonly property color strokeColor: OsdManager.muted
                    ? root.theme.danger
                    : root.theme.accent

                onStrokeColorChanged: requestPaint()
                Component.onCompleted: requestPaint()

                onPaint: {
                    const ctx = getContext("2d")
                    ctx.reset()
                    ctx.clearRect(0, 0, width, height)
                    ctx.strokeStyle = strokeColor
                    ctx.fillStyle = strokeColor
                    ctx.lineWidth = 1.9
                    ctx.lineCap = "round"
                    ctx.lineJoin = "round"

                    const kind = OsdManager.kind
                    const val = OsdManager.value
                    const muted = OsdManager.muted

                    if (kind === "brightness") {
                        const cx = 12
                        const cy = 12
                        const innerR = 4.2
                        const rayStart = 7.0
                        const rayLen = 2.0 + (val / 100.0) * 1.8

                        // Sun center
                        ctx.beginPath()
                        ctx.arc(cx, cy, innerR, 0, Math.PI * 2)
                        ctx.fill()

                        // 8 rays
                        for (let i = 0; i < 8; i++) {
                            const angle = (i * Math.PI) / 4
                            ctx.beginPath()
                            ctx.moveTo(cx + Math.cos(angle) * rayStart,
                                       cy + Math.sin(angle) * rayStart)
                            ctx.lineTo(cx + Math.cos(angle) * (rayStart + rayLen),
                                       cy + Math.sin(angle) * (rayStart + rayLen))
                            ctx.stroke()
                        }
                    } else if (kind === "mic") {
                        // Microphone capsule
                        ctx.beginPath()
                        ctx.roundedRect(9.2, 3.5, 5.6, 10.0, 2.8, 2.8)
                        ctx.fill()

                        // U-shaped cradle
                        ctx.beginPath()
                        ctx.arc(12, 11.2, 5.4, 0.12 * Math.PI, 0.88 * Math.PI)
                        ctx.stroke()

                        // Stand
                        ctx.beginPath()
                        ctx.moveTo(12, 16.6)
                        ctx.lineTo(12, 20.2)
                        ctx.moveTo(8.8, 20.2)
                        ctx.lineTo(15.2, 20.2)
                        ctx.stroke()

                        if (muted) {
                            ctx.lineWidth = 2.1
                            ctx.beginPath()
                            ctx.moveTo(4.5, 4.5)
                            ctx.lineTo(19.5, 19.5)
                            ctx.stroke()
                        }
                    } else if (kind === "volume") {
                        // Volume speaker body
                        ctx.beginPath()
                        ctx.moveTo(3.5, 9.2)
                        ctx.lineTo(7.2, 9.2)
                        ctx.lineTo(11.6, 5.4)
                        ctx.lineTo(11.6, 18.6)
                        ctx.lineTo(7.2, 14.8)
                        ctx.lineTo(3.5, 14.8)
                        ctx.closePath()
                        ctx.fill()

                        if (muted || val === 0) {
                            // Crisp X mark for muted/zero
                            ctx.beginPath()
                            ctx.moveTo(15.2, 9.2)
                            ctx.lineTo(20.4, 14.4)
                            ctx.moveTo(20.4, 9.2)
                            ctx.lineTo(15.2, 14.4)
                            ctx.stroke()
                        } else {
                            // Dynamic sound wave arcs
                            const levels = val > 66 ? 3 : (val > 33 ? 2 : 1)
                            for (let lvl = 1; lvl <= levels; lvl++) {
                                const r = 2.4 + lvl * 2.5
                                ctx.beginPath()
                                ctx.arc(12.2, 12, r, -0.34 * Math.PI, 0.34 * Math.PI)
                                ctx.stroke()
                            }
                        }
                    } else {
                        // Generic status ring + center dot for custom OSD states
                        ctx.beginPath()
                        ctx.arc(12, 12, 7.5, 0, Math.PI * 2)
                        ctx.stroke()
                        ctx.beginPath()
                        ctx.arc(12, 12, 2.8, 0, Math.PI * 2)
                        ctx.fill()
                    }
                }
            }
        }

        // Label, value readout, and progress bar / status indicator
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 7

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Text {
                    text: OsdManager.title
                    font.family: root.theme.fontFamily
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                    color: root.theme.textPrimary
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }

                Text {
                    text: OsdManager.subtitle
                    font.family: root.theme.fontFamily
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                    color: OsdManager.muted ? root.theme.danger : root.theme.textSecondary
                }
            }

            // Smooth frosted progress bar (for volume & brightness)
            Rectangle {
                visible: OsdManager.hasProgress
                Layout.fillWidth: true
                Layout.preferredHeight: 7
                radius: 3.5
                color: root.theme.glassDivider
                clip: true

                Rectangle {
                    height: parent.height
                    radius: parent.radius
                    width: Math.max(0, Math.min(parent.width, parent.width * (OsdManager.value / 100.0)))
                    color: OsdManager.muted ? root.theme.textSecondary : root.theme.accent

                    Behavior on width {
                        NumberAnimation { duration: 100; easing.type: Easing.OutCubic }
                    }
                    Behavior on color {
                        ColorAnimation { duration: 140 }
                    }
                }
            }

            // Toggle status row (for microphone mute or custom toggles)
            RowLayout {
                visible: !OsdManager.hasProgress
                Layout.fillWidth: true
                spacing: 6

                Rectangle {
                    Layout.preferredWidth: 7
                    Layout.preferredHeight: 7
                    radius: 3.5
                    color: OsdManager.muted ? root.theme.danger : root.theme.accent
                }

                Text {
                    text: OsdManager.kind === "mic"
                        ? (OsdManager.muted ? "Input audio is muted" : "Input audio is active")
                        : (OsdManager.muted ? "Disabled" : "Enabled")
                    font.family: root.theme.fontFamily
                    font.pixelSize: 11
                    color: root.theme.textSecondary
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
            }
        }
    }
}
