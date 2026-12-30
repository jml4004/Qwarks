import QtQuick
import QtQuick.Layouts

Rectangle {
    id: root

    required property var theme
    property string title: ""
    property string subtitle: ""
    property string iconText: ""
    property bool active: false

    signal clicked()

    implicitHeight: 68
    radius: theme.radiusCard
    color: active
        ? theme.accent
        : (mouseArea.containsMouse ? theme.glassHover : theme.glassCard)
    border.width: 1
    border.color: active ? "#40FFFFFF" : theme.glassBorder

    scale: mouseArea.pressed ? 0.97 : 1.0

    Behavior on color { ColorAnimation { duration: 150 } }
    Behavior on scale { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }

    RowLayout {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 10

        Rectangle {
            Layout.preferredWidth: 36
            Layout.preferredHeight: 36
            radius: 11
            color: root.active ? "#2EFFFFFF" : root.theme.accentSoft

            Text {
                anchors.centerIn: parent
                text: root.iconText
                font.pixelSize: 17
                color: root.active ? root.theme.textOnAccent : root.theme.accent
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2

            Text {
                Layout.fillWidth: true
                text: root.title
                elide: Text.ElideRight
                font.family: root.theme.fontFamily
                font.pixelSize: 13
                font.weight: Font.DemiBold
                color: root.active ? root.theme.textOnAccent : root.theme.textPrimary
            }

            Text {
                Layout.fillWidth: true
                text: root.subtitle
                elide: Text.ElideRight
                font.family: root.theme.fontFamily
                font.pixelSize: 11
                color: root.active ? "#D9FFFFFF" : root.theme.textSecondary
            }
        }
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
