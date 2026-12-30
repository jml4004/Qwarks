import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Rectangle {
    id: root

    required property var theme
    property string selectedPath: ""
    property var details: ({})
    property string textPreview: ""

    signal openRequested(string path)
    signal renameRequested(string path, string currentName)
    signal trashRequested(string path)

    color: root.theme.sidebarBg

    onSelectedPathChanged: refreshDetails()

    function refreshDetails() {
        if (selectedPath.length === 0) {
            details = ({})
            textPreview = ""
            return
        }
        details = FileModel.fileDetails(selectedPath)
        textPreview = details.isText ? FileModel.readTextPreview(selectedPath) : ""
    }

    // Left hairline divider
    Rectangle {
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        width: 1
        color: root.theme.divider
    }

    // Empty selection placeholder
    ColumnLayout {
        visible: root.selectedPath.length === 0 || !root.details.name
        anchors.centerIn: parent
        width: parent.width - 36
        spacing: 8

        Text {
            Layout.alignment: Qt.AlignHCenter
            text: "ℹ"
            font.pixelSize: 28
            color: root.theme.textSecondary
            opacity: 0.6
        }

        Text {
            Layout.alignment: Qt.AlignHCenter
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            text: "Select a file or folder to preview and inspect details"
            font.family: root.theme.fontFamily
            font.pixelSize: 12
            color: root.theme.textSecondary
        }
    }

    // Inspector content
    Flickable {
        visible: root.selectedPath.length > 0 && !!root.details.name
        anchors.fill: parent
        anchors.margins: 16
        contentHeight: inspCol.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        ColumnLayout {
            id: inspCol
            width: parent.width
            spacing: 14

            // Visual preview area (image thumbnail, code/text snippet, or crisp large icon)
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: root.details.isText ? 176 : 156
                radius: root.theme.radiusCard
                color: root.theme.surfaceCard
                border.width: 1
                border.color: root.theme.border
                clip: true

                Image {
                    visible: !!root.details.isImage
                    anchors.fill: parent
                    anchors.margins: 8
                    source: root.details.isImage ? ("file://" + root.details.filePath) : ""
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                    smooth: true
                }

                ScrollView {
                    visible: !!root.details.isText && !root.details.isImage
                    anchors.fill: parent
                    anchors.margins: 10
                    clip: true

                    Text {
                        width: parent.width - 8
                        text: root.textPreview
                        font.family: "monospace"
                        font.pixelSize: 10
                        color: root.theme.textPrimary
                        wrapMode: Text.WrapAnywhere
                    }
                }

                Image {
                    visible: !root.details.isImage && !root.details.isText
                    anchors.centerIn: parent
                    width: 72
                    height: 72
                    source: root.details.iconName ? ("image://fileicon/" + root.details.iconName) : ""
                    sourceSize: Qt.size(144, 144)
                    smooth: true
                }
            }

            // Title & Type
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 3

                Text {
                    Layout.fillWidth: true
                    text: root.details.name || ""
                    font.family: root.theme.fontFamily
                    font.pixelSize: 15
                    font.weight: Font.DemiBold
                    color: root.theme.textPrimary
                    wrapMode: Text.WrapAnywhere
                }

                Text {
                    Layout.fillWidth: true
                    text: (root.details.typeLabel || "") + " · " + (root.details.sizeDisplay || "")
                    font.family: root.theme.fontFamily
                    font.pixelSize: 12
                    color: root.theme.textSecondary
                }
            }

            // Quick Action Buttons
            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 32
                    radius: 10
                    color: openMa.containsMouse ? Qt.lighter(root.theme.accent, 1.08) : root.theme.accent

                    Text {
                        anchors.centerIn: parent
                        text: "Open"
                        font.family: root.theme.fontFamily
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                        color: "#FFFFFF"
                    }

                    MouseArea {
                        id: openMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.openRequested(root.selectedPath)
                    }
                }

                Rectangle {
                    Layout.preferredWidth: 72
                    Layout.preferredHeight: 32
                    radius: 10
                    color: renMa.containsMouse ? root.theme.hoverBg : root.theme.surfaceCard
                    border.width: 1
                    border.color: root.theme.border

                    Text {
                        anchors.centerIn: parent
                        text: "Rename"
                        font.family: root.theme.fontFamily
                        font.pixelSize: 11
                        font.weight: Font.Medium
                        color: root.theme.textPrimary
                    }

                    MouseArea {
                        id: renMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.renameRequested(root.selectedPath, root.details.name || "")
                    }
                }

                Rectangle {
                    Layout.preferredWidth: 34
                    Layout.preferredHeight: 32
                    radius: 10
                    color: delMa.containsMouse ? root.theme.danger : root.theme.surfaceCard
                    border.width: 1
                    border.color: delMa.containsMouse ? root.theme.danger : root.theme.border

                    Text {
                        anchors.centerIn: parent
                        text: "🗑"
                        font.pixelSize: 13
                        color: delMa.containsMouse ? "#FFFFFF" : root.theme.textPrimary
                    }

                    MouseArea {
                        id: delMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.trashRequested(root.selectedPath)
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 1
                color: root.theme.divider
            }

            // Metadata key/value list
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 8

                Repeater {
                    model: [
                        { label: "Modified", value: root.details.modified || "—" },
                        { label: "MIME Type", value: root.details.mimeType || "—" },
                        { label: "Dimensions", value: root.details.dimensions || "" },
                        { label: "Permissions", value: root.details.permissions || "—" },
                        { label: "Owner", value: root.details.owner || "—" },
                        { label: "Symlink", value: root.details.symlinkTarget || "" }
                    ]

                    delegate: RowLayout {
                        required property var modelData
                        visible: modelData.value.length > 0
                        Layout.fillWidth: true
                        spacing: 8

                        Text {
                            text: modelData.label
                            font.family: root.theme.fontFamily
                            font.pixelSize: 11
                            color: root.theme.textSecondary
                            Layout.preferredWidth: 76
                        }

                        Text {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignRight
                            text: modelData.value
                            font.family: root.theme.fontFamily
                            font.pixelSize: 11
                            font.weight: Font.Medium
                            color: root.theme.textPrimary
                            elide: Text.ElideMiddle
                        }
                    }
                }
            }

            // Copy Full Path button
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 32
                radius: 10
                color: cpPathMa.containsMouse ? root.theme.hoverBg : root.theme.surfaceCard
                border.width: 1
                border.color: root.theme.border

                Text {
                    anchors.centerIn: parent
                    text: "Copy Path"
                    font.family: root.theme.fontFamily
                    font.pixelSize: 11
                    font.weight: Font.Medium
                    color: root.theme.accent
                }

                MouseArea {
                    id: cpPathMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: FileModel.copyPathToSystemClipboard(root.selectedPath)
                }
            }
        }
    }
}
