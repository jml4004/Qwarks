import QtQuick
import QtQuick.Layouts
import "components"

Column {
    id: root

    required property var theme
    property Item blurSource: null

    width: 344
    spacing: 10

    Repeater {
        model: NotificationManager.popups

        delegate: GlassPanel {
            id: toastCard
            required property var modelData

            theme: root.theme
            blurSource: root.blurSource
            width: root.width
            height: contentCol.implicitHeight + 24
            cornerRadius: 18

            // Smooth fade/slide-in entrance
            opacity: 0
            transform: Translate {
                id: slideTrans
                x: 28
            }

            Component.onCompleted: {
                enterAnim.start()
                Qt.callLater(toastCard.syncBackdrop)
            }

            ParallelAnimation {
                id: enterAnim
                NumberAnimation { target: toastCard; property: "opacity"; to: 1.0; duration: 200; easing.type: Easing.OutCubic }
                NumberAnimation { target: slideTrans; property: "x"; to: 0; duration: 220; easing.type: Easing.OutCubic }
            }

            RowLayout {
                id: contentCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.margins: 12
                spacing: 12

                Image {
                    Layout.preferredWidth: 34
                    Layout.preferredHeight: 34
                    Layout.alignment: Qt.AlignTop
                    source: "image://theme/" + toastCard.modelData.iconName
                    sourceSize: Qt.size(68, 68)
                    smooth: true
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 3

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        Text {
                            text: toastCard.modelData.appName
                            font.family: root.theme.fontFamily
                            font.pixelSize: 11
                            font.weight: Font.Medium
                            color: root.theme.textSecondary
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }

                        Text {
                            text: toastCard.modelData.time
                            font.family: root.theme.fontFamily
                            font.pixelSize: 10
                            color: root.theme.textSecondary
                        }

                        Rectangle {
                            Layout.preferredWidth: 20
                            Layout.preferredHeight: 20
                            radius: 10
                            color: closeMa.containsMouse ? root.theme.glassHover : "transparent"

                            Text {
                                anchors.centerIn: parent
                                text: "✕"
                                font.pixelSize: 10
                                color: root.theme.textSecondary
                            }

                            MouseArea {
                                id: closeMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: NotificationManager.dismissPopup(toastCard.modelData.id)
                            }
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        text: toastCard.modelData.summary
                        font.family: root.theme.fontFamily
                        font.pixelSize: 13
                        font.weight: Font.DemiBold
                        color: root.theme.textPrimary
                        wrapMode: Text.Wrap
                        maximumLineCount: 2
                        elide: Text.ElideRight
                    }

                    Text {
                        visible: toastCard.modelData.body.length > 0
                        Layout.fillWidth: true
                        text: toastCard.modelData.body
                        font.family: root.theme.fontFamily
                        font.pixelSize: 12
                        color: root.theme.textSecondary
                        wrapMode: Text.Wrap
                        maximumLineCount: 3
                        elide: Text.ElideRight
                    }
                }
            }
        }
    }
}
