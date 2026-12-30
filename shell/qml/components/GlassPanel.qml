import QtQuick
import QtQuick.Effects

Item {
    id: root

    required property var theme
    property Item blurSource: null
    property int cornerRadius: theme.radiusPanel
    property color surfaceColor: theme.glassSurface
    property bool elevated: true

    property point backdropPos: Qt.point(0, 0)

    function syncBackdrop() {
        if (blurSource && width > 0 && height > 0) {
            backdropPos = root.mapToItem(blurSource, 0, 0)
        }
    }

    onXChanged: syncBackdrop()
    onYChanged: syncBackdrop()
    onWidthChanged: syncBackdrop()
    onHeightChanged: syncBackdrop()
    onBlurSourceChanged: syncBackdrop()
    onVisibleChanged: if (visible) Qt.callLater(syncBackdrop)
    Component.onCompleted: Qt.callLater(syncBackdrop)

    Connections {
        target: root.parent
        ignoreUnknownSignals: true
        function onXChanged() { root.syncBackdrop() }
        function onYChanged() { root.syncBackdrop() }
        function onWidthChanged() { root.syncBackdrop() }
        function onHeightChanged() { root.syncBackdrop() }
    }

    Connections {
        target: root.blurSource
        ignoreUnknownSignals: true
        function onWidthChanged() { Qt.callLater(root.syncBackdrop) }
        function onHeightChanged() { Qt.callLater(root.syncBackdrop) }
    }

    // Soft drop shadow halo underneath glass panel
    Rectangle {
        visible: root.elevated
        z: -12
        anchors.fill: parent
        anchors.margins: -3
        anchors.topMargin: 2
        anchors.bottomMargin: -6
        radius: root.cornerRadius + 3
        color: root.theme.darkMode ? "#45000000" : "#240B1A33"
    }

    // Real-time GPU frosted backdrop blur (preview mode; Wayfire handles blur natively in live mode)
    Item {
        id: blurBackdrop
        z: -10
        anchors.fill: parent
        visible: root.blurSource !== null && root.width > 0 && root.height > 0

        ShaderEffectSource {
            id: backdropCapture
            anchors.fill: parent
            sourceItem: root.blurSource
            sourceRect: Qt.rect(root.backdropPos.x, root.backdropPos.y, root.width, root.height)
            live: true
            hideSource: false
            visible: false
        }

        Rectangle {
            id: roundedMask
            anchors.fill: parent
            radius: root.cornerRadius
            visible: false
            layer.enabled: true
        }

        MultiEffect {
            anchors.fill: parent
            source: backdropCapture
            blurEnabled: true
            blurMax: 64
            blur: 0.92
            blurMultiplier: 1.0
            saturation: 0.25
            brightness: root.theme.darkMode ? -0.06 : 0.06
            maskEnabled: true
            maskSource: roundedMask
            maskThresholdMin: 0.5
            maskSpreadAtMin: 1.0
        }
    }

    // Translucent glass tint + hairline border
    Rectangle {
        z: -9
        anchors.fill: parent
        radius: root.cornerRadius
        color: root.surfaceColor
        border.width: 1
        border.color: root.theme.glassBorder

        Behavior on color {
            ColorAnimation { duration: 180 }
        }
        Behavior on border.color {
            ColorAnimation { duration: 180 }
        }
    }

    // Subtle top specular highlight for tactile glass depth
    Rectangle {
        z: -8
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.leftMargin: root.cornerRadius * 0.45
        anchors.rightMargin: root.cornerRadius * 0.45
        anchors.topMargin: 1
        height: 1
        color: root.theme.darkMode ? "#40FFFFFF" : "#D6FFFFFF"
    }
}
