import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ColumnLayout {
    id: root

    required property var theme
    property string label: ""
    property string iconText: ""
    property int value: 50
    property int minValue: 0
    property int maxValue: 100
    property bool muted: false

    signal valueMoved(int newValue)
    signal iconClicked()

    spacing: 6

    RowLayout {
        Layout.fillWidth: true

        Text {
            text: root.label
            font.family: root.theme.fontFamily
            font.pixelSize: 12
            font.weight: Font.Medium
            color: root.theme.textSecondary
        }

        Item { Layout.fillWidth: true }

        Text {
            text: root.muted ? "Muted" : (root.value + "%")
            font.family: root.theme.fontFamily
            font.pixelSize: 12
            font.weight: Font.DemiBold
            color: root.theme.textPrimary
        }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 10

        Rectangle {
            Layout.preferredWidth: 32
            Layout.preferredHeight: 32
            radius: 10
            color: iconMa.containsMouse ? root.theme.glassHover : "transparent"

            Text {
                anchors.centerIn: parent
                text: root.iconText
                font.pixelSize: 16
                color: root.muted ? root.theme.textSecondary : root.theme.textPrimary
            }

            MouseArea {
                id: iconMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.iconClicked()
            }
        }

        Slider {
            id: slider
            Layout.fillWidth: true
            from: root.minValue
            to: root.maxValue
            value: root.value
            stepSize: 1

            onMoved: root.valueMoved(Math.round(value))

            background: Rectangle {
                x: slider.leftPadding
                y: slider.topPadding + slider.availableHeight / 2 - height / 2
                width: slider.availableWidth
                height: 8
                radius: 4
                color: root.theme.glassDivider

                Rectangle {
                    width: slider.visualPosition * parent.width
                    height: parent.height
                    radius: 4
                    color: root.muted ? root.theme.textSecondary : root.theme.accent
                }
            }

            handle: Rectangle {
                x: slider.leftPadding + slider.visualPosition * (slider.availableWidth - width)
                y: slider.topPadding + slider.availableHeight / 2 - height / 2
                width: 18
                height: 18
                radius: 9
                color: "#FFFFFF"
                border.width: 2
                border.color: root.muted ? root.theme.textSecondary : root.theme.accent
            }
        }
    }
}
