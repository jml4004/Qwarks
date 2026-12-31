import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Layouts

Item {
    id: root

    width: 1280
    height: 780

    // Theme configuration (from SDDM theme.conf or preview context)
    property bool darkMode: {
        if (typeof config !== "undefined" && config && config.darkMode !== undefined) {
            return config.darkMode === true || String(config.darkMode).toLowerCase() === "true"
        }
        return true
    }
    readonly property string fontFamily: (typeof config !== "undefined" && config && config.fontFamily)
        ? String(config.fontFamily)
        : "Inter"
    readonly property string wallpaperPath: (typeof config !== "undefined" && config && config.background)
        ? String(config.background)
        : "/usr/share/backgrounds/qwarks/wallpaper.svg"
    readonly property string clockFormat: (typeof config !== "undefined" && config && config.clockFormat)
        ? String(config.clockFormat)
        : "HH:mm"
    readonly property string dateFormat: (typeof config !== "undefined" && config && config.dateFormat)
        ? String(config.dateFormat)
        : "dddd, MMMM d"
    readonly property string distroLabel: (typeof config !== "undefined" && config && config.distroLabel)
        ? String(config.distroLabel)
        : "Qwarks 0.1.0"

    // Qwarks frosted glass palette (matches shell/qml/Theme.qml)
    readonly property color accent: darkMode ? "#2697FF" : "#0081FF"
    readonly property color accentSoft: darkMode ? "#402697FF" : "#260081FF"
    readonly property color danger: "#F04E4E"
    readonly property color glassSurface: darkMode ? "#7E101726" : "#88F4F8FF"
    readonly property color glassCard: darkMode ? "#5E1F2A40" : "#78FFFFFF"
    readonly property color glassHover: darkMode ? "#36FFFFFF" : "#22000000"
    readonly property color glassBorder: darkMode ? "#42FFFFFF" : "#C4FFFFFF"
    readonly property color glassDivider: darkMode ? "#2AFFFFFF" : "#1F000000"
    readonly property color textPrimary: darkMode ? "#F4F7FC" : "#141B29"
    readonly property color textSecondary: darkMode ? "#B4C2D8" : "#445066"

    // Auth & selection state
    property int userIndex: (typeof userModel !== "undefined" && userModel && userModel.lastIndex >= 0)
        ? userModel.lastIndex : 0
    property int sessionIndex: (typeof sessionModel !== "undefined" && sessionModel && sessionModel.lastIndex >= 0)
        ? sessionModel.lastIndex : 0
    property string currentUserName: ""
    property string currentUserRealName: ""
    property string currentUserIcon: ""
    property string currentSessionName: "Qwarks Desktop"
    property int userCount: 0

    property bool showPassword: false
    property bool loggingIn: false
    property bool sessionMenuOpen: false
    property string errorMessage: ""
    property string clockText: ""
    property string dateText: ""

    readonly property bool capsLockOn: (typeof keyboard !== "undefined" && keyboard && keyboard.capsLock === true)
    readonly property string hostName: (typeof sddm !== "undefined" && sddm && sddm.hostName)
        ? String(sddm.hostName) : "qwarks"

    function updateClock() {
        const now = new Date()
        clockText = Qt.formatDateTime(now, clockFormat)
        dateText = Qt.formatDateTime(now, dateFormat)
    }

    function syncModels() {
        if (typeof userModel !== "undefined" && userModel) {
            userCount = userModel.count !== undefined ? userModel.count : userModel.rowCount()
            if (userCount > 0) {
                if (userIndex < 0 || userIndex >= userCount) {
                    userIndex = Math.max(0, Math.min(userModel.lastIndex, userCount - 1))
                }
                const item = userRepeater.itemAt(userIndex)
                if (item) {
                    currentUserName = item.userName
                    currentUserRealName = item.realName.length > 0 ? item.realName : item.userName
                    currentUserIcon = item.userIcon
                }
            }
        }
        if (typeof sessionModel !== "undefined" && sessionModel) {
            const sCount = sessionModel.count !== undefined ? sessionModel.count : sessionModel.rowCount()
            if (sCount > 0) {
                if (sessionIndex < 0 || sessionIndex >= sCount) {
                    sessionIndex = Math.max(0, Math.min(sessionModel.lastIndex, sCount - 1))
                }
                const sItem = sessionRepeater.itemAt(sessionIndex)
                if (sItem) {
                    currentSessionName = sItem.sessionName
                }
            }
        }
    }

    function cycleUser(delta) {
        if (userCount <= 1) return
        userIndex = (userIndex + delta + userCount) % userCount
        errorMessage = ""
        passwordInput.text = ""
        syncModels()
        passwordInput.forceActiveFocus()
    }

    function attemptLogin() {
        if (loggingIn) return
        const user = currentUserName.length > 0 ? currentUserName : "qwarks"
        errorMessage = ""
        loggingIn = true
        if (typeof sddm !== "undefined" && sddm) {
            sddm.login(user, passwordInput.text, sessionIndex)
        }
    }

    Component.onCompleted: {
        updateClock()
        Qt.callLater(syncModels)
        passwordInput.forceActiveFocus()
    }

    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: root.updateClock()
    }

    // Hidden model indexers (works identically with SDDM's QAbstractListModel and preview models)
    Repeater {
        id: userRepeater
        model: (typeof userModel !== "undefined") ? userModel : null
        delegate: Item {
            property string userName: model.name !== undefined ? String(model.name) : ""
            property string realName: model.realName !== undefined ? String(model.realName) : ""
            property string userIcon: model.icon !== undefined ? String(model.icon) : ""
            Component.onCompleted: Qt.callLater(root.syncModels)
        }
        onCountChanged: Qt.callLater(root.syncModels)
    }

    Repeater {
        id: sessionRepeater
        model: (typeof sessionModel !== "undefined") ? sessionModel : null
        delegate: Item {
            property string sessionName: model.name !== undefined ? String(model.name) : "Session"
            Component.onCompleted: Qt.callLater(root.syncModels)
        }
        onCountChanged: Qt.callLater(root.syncModels)
    }

    Connections {
        target: (typeof sddm !== "undefined") ? sddm : null
        ignoreUnknownSignals: true

        function onLoginFailed() {
            root.loggingIn = false
            root.errorMessage = "Incorrect password. Please try again."
            passwordInput.text = ""
            passwordInput.forceActiveFocus()
            shakeAnim.restart()
        }

        function onLoginSucceeded() {
            root.loggingIn = false
            root.errorMessage = ""
        }
    }

    // 1. Wallpaper & Soft Atmospheric Backdrop
    Item {
        id: bgLayer
        anchors.fill: parent

        // Deep Qwarks aurora gradient fallback
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0.0; color: "#0B193B" }
                GradientStop { position: 0.45; color: "#19438A" }
                GradientStop { position: 1.0; color: "#2A7EB8" }
            }
        }

        Image {
            id: wallpaperImg
            anchors.fill: parent
            source: root.wallpaperPath
            fillMode: Image.PreserveAspectCrop
            smooth: true
            asynchronous: false
        }

        // Gentle atmospheric blur over wallpaper for crisp typography
        MultiEffect {
            anchors.fill: wallpaperImg
            source: wallpaperImg
            visible: wallpaperImg.status === Image.Ready
            blurEnabled: true
            blurMax: 32
            blur: 0.34
            saturation: 0.12
            brightness: root.darkMode ? -0.10 : 0.02
        }

        // Subtle vignette so top clock and bottom controls stay legible on any wallpaper
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0.0; color: root.darkMode ? "#52070D1C" : "#220A1933" }
                GradientStop { position: 0.5; color: root.darkMode ? "#26070D1C" : "#0A0A1933" }
                GradientStop { position: 1.0; color: root.darkMode ? "#66060B18" : "#2E0A1933" }
            }
        }

        MouseArea {
            anchors.fill: parent
            onClicked: {
                root.sessionMenuOpen = false
                passwordInput.forceActiveFocus()
            }
        }
    }

    // Reusable Frosted Glass surface helper (self-contained for standalone SDDM theme)
    component SddmGlassCard: Item {
        id: glassRoot
        property int cornerRadius: 24
        property color surfaceColor: root.glassSurface
        property point backdropPos: Qt.point(0, 0)

        function syncBackdrop() {
            if (width > 0 && height > 0) {
                backdropPos = glassRoot.mapToItem(bgLayer, 0, 0)
            }
        }

        onXChanged: syncBackdrop()
        onYChanged: syncBackdrop()
        onWidthChanged: syncBackdrop()
        onHeightChanged: syncBackdrop()
        onVisibleChanged: if (visible) Qt.callLater(syncBackdrop)
        Component.onCompleted: Qt.callLater(syncBackdrop)

        Connections {
            target: root
            function onWidthChanged() { Qt.callLater(glassRoot.syncBackdrop) }
            function onHeightChanged() { Qt.callLater(glassRoot.syncBackdrop) }
        }

        // Soft drop shadow halo
        Rectangle {
            z: -12
            anchors.fill: parent
            anchors.margins: -3
            anchors.topMargin: 3
            anchors.bottomMargin: -7
            radius: glassRoot.cornerRadius + 3
            color: root.darkMode ? "#50000000" : "#2809172E"
        }

        // Live GPU frosted backdrop blur
        Item {
            z: -10
            anchors.fill: parent
            visible: glassRoot.width > 0 && glassRoot.height > 0

            ShaderEffectSource {
                id: cap
                anchors.fill: parent
                sourceItem: bgLayer
                sourceRect: Qt.rect(glassRoot.backdropPos.x, glassRoot.backdropPos.y, glassRoot.width, glassRoot.height)
                live: true
                visible: false
            }

            Rectangle {
                id: maskRect
                anchors.fill: parent
                radius: glassRoot.cornerRadius
                visible: false
                layer.enabled: true
            }

            MultiEffect {
                anchors.fill: parent
                source: cap
                blurEnabled: true
                blurMax: 64
                blur: 0.92
                saturation: 0.25
                brightness: root.darkMode ? -0.06 : 0.08
                maskEnabled: true
                maskSource: maskRect
                maskThresholdMin: 0.5
                maskSpreadAtMin: 1.0
            }
        }

        // Frosted glass tint & hairline border
        Rectangle {
            z: -9
            anchors.fill: parent
            radius: glassRoot.cornerRadius
            color: glassRoot.surfaceColor
            border.width: 1
            border.color: root.glassBorder

            Behavior on color { ColorAnimation { duration: 180 } }
            Behavior on border.color { ColorAnimation { duration: 180 } }
        }

        // Subtle top specular highlight
        Rectangle {
            z: -8
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.leftMargin: glassRoot.cornerRadius * 0.45
            anchors.rightMargin: glassRoot.cornerRadius * 0.45
            anchors.topMargin: 1
            height: 1
            color: root.darkMode ? "#45FFFFFF" : "#DCFFFFFF"
        }
    }

    // 2. Top-Center Deepin-Inspired Clock & Date Header
    ColumnLayout {
        id: clockHeader
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.topMargin: Math.max(44, root.height * 0.09)
        spacing: 4

        Text {
            Layout.alignment: Qt.AlignHCenter
            text: root.clockText
            font.family: root.fontFamily
            font.pixelSize: 70
            font.weight: Font.Light
            color: "#FFFFFF"
            style: Text.Normal
            layer.enabled: true
            layer.effect: MultiEffect {
                shadowEnabled: true
                shadowColor: "#66040A18"
                shadowBlur: 0.6
                shadowVerticalOffset: 3
            }
        }

        Text {
            Layout.alignment: Qt.AlignHCenter
            text: root.dateText
            font.family: root.fontFamily
            font.pixelSize: 16
            font.weight: Font.Medium
            color: "#E8F1FF"
            layer.enabled: true
            layer.effect: MultiEffect {
                shadowEnabled: true
                shadowColor: "#55040A18"
                shadowBlur: 0.4
                shadowVerticalOffset: 2
            }
        }
    }

    // 3. Center Frosted Glass Login Card
    SddmGlassCard {
        id: loginCard
        width: 356
        height: loginCardCol.implicitHeight + 52
        cornerRadius: 26
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: 44

        ColumnLayout {
            id: loginCardCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.margins: 26
            spacing: 16

            // Circular Avatar with soft cerulean halo
            Item {
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: 92
                Layout.preferredHeight: 92

                Rectangle {
                    anchors.fill: parent
                    radius: 46
                    color: "transparent"
                    border.width: 2
                    border.color: root.accent
                    opacity: 0.72
                }

                Rectangle {
                    id: avatarCircle
                    anchors.centerIn: parent
                    width: 82
                    height: 82
                    radius: 41
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: "#36A8FF" }
                        GradientStop { position: 1.0; color: "#0066E0" }
                    }

                    Image {
                        id: avatarImg
                        anchors.fill: parent
                        source: root.currentUserIcon.length > 0 ? ("file://" + root.currentUserIcon) : ""
                        fillMode: Image.PreserveAspectCrop
                        visible: status === Image.Ready
                        layer.enabled: true
                        layer.effect: MultiEffect {
                            maskEnabled: true
                            maskSource: Rectangle {
                                width: avatarCircle.width
                                height: avatarCircle.height
                                radius: width / 2
                            }
                        }
                    }

                    Text {
                        visible: avatarImg.status !== Image.Ready
                        anchors.centerIn: parent
                        text: (root.currentUserRealName.length > 0 ? root.currentUserRealName : "Q").slice(0, 1).toUpperCase()
                        font.family: root.fontFamily
                        font.pixelSize: 34
                        font.weight: Font.DemiBold
                        color: "#FFFFFF"
                    }
                }
            }

            // User Name + User Switcher Arrows
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Rectangle {
                    visible: root.userCount > 1
                    Layout.preferredWidth: 30
                    Layout.preferredHeight: 30
                    radius: 15
                    color: prevUserMa.containsMouse ? root.glassHover : root.glassCard
                    border.width: 1
                    border.color: root.glassBorder

                    Text {
                        anchors.centerIn: parent
                        text: "‹"
                        font.pixelSize: 18
                        color: root.textPrimary
                    }

                    MouseArea {
                        id: prevUserMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.cycleUser(-1)
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        text: root.currentUserRealName.length > 0 ? root.currentUserRealName : "Qwarks User"
                        font.family: root.fontFamily
                        font.pixelSize: 18
                        font.weight: Font.DemiBold
                        color: root.textPrimary
                        elide: Text.ElideRight
                    }

                    Text {
                        visible: root.currentUserName.length > 0 && root.currentUserName !== root.currentUserRealName
                        Layout.alignment: Qt.AlignHCenter
                        text: "@" + root.currentUserName
                        font.family: root.fontFamily
                        font.pixelSize: 12
                        color: root.textSecondary
                    }
                }

                Rectangle {
                    visible: root.userCount > 1
                    Layout.preferredWidth: 30
                    Layout.preferredHeight: 30
                    radius: 15
                    color: nextUserMa.containsMouse ? root.glassHover : root.glassCard
                    border.width: 1
                    border.color: root.glassBorder

                    Text {
                        anchors.centerIn: parent
                        text: "›"
                        font.pixelSize: 18
                        color: root.textPrimary
                    }

                    MouseArea {
                        id: nextUserMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.cycleUser(1)
                    }
                }
            }

            // User pager dots when multiple accounts exist
            Row {
                visible: root.userCount > 1
                Layout.alignment: Qt.AlignHCenter
                spacing: 6

                Repeater {
                    model: root.userCount
                    delegate: Rectangle {
                        required property int index
                        width: index === root.userIndex ? 16 : 6
                        height: 6
                        radius: 3
                        color: index === root.userIndex ? root.accent : root.glassDivider
                        Behavior on width { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                    }
                }
            }

            // Frosted Password Field Pill + Submit Button
            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: 46

                Rectangle {
                    id: passwordPill
                    anchors.fill: parent
                    radius: 23
                    color: root.glassCard
                    border.width: passwordInput.activeFocus || root.errorMessage.length > 0 ? 1.5 : 1
                    border.color: root.errorMessage.length > 0
                        ? root.danger
                        : (passwordInput.activeFocus ? root.accent : root.glassBorder)

                    transform: Translate { id: shakeTranslate; x: 0 }

                    SequentialAnimation {
                        id: shakeAnim
                        NumberAnimation { target: shakeTranslate; property: "x"; to: -10; duration: 48 }
                        NumberAnimation { target: shakeTranslate; property: "x"; to: 10; duration: 58 }
                        NumberAnimation { target: shakeTranslate; property: "x"; to: -7; duration: 52 }
                        NumberAnimation { target: shakeTranslate; property: "x"; to: 7; duration: 48 }
                        NumberAnimation { target: shakeTranslate; property: "x"; to: -3; duration: 40 }
                        NumberAnimation { target: shakeTranslate; property: "x"; to: 0; duration: 40 }
                    }

                    Behavior on border.color { ColorAnimation { duration: 140 } }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 16
                        anchors.rightMargin: 6
                        spacing: 8

                        Item {
                            Layout.fillWidth: true
                            Layout.fillHeight: true

                            Text {
                                visible: passwordInput.text.length === 0
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.left: parent.left
                                text: "Enter password"
                                font.family: root.fontFamily
                                font.pixelSize: 13
                                color: root.textSecondary
                                opacity: 0.85
                            }

                            TextInput {
                                id: passwordInput
                                anchors.fill: parent
                                verticalAlignment: TextInput.AlignVCenter
                                font.family: root.fontFamily
                                font.pixelSize: 14
                                color: root.textPrimary
                                selectionColor: root.accent
                                selectedTextColor: "#FFFFFF"
                                echoMode: root.showPassword ? TextInput.Normal : TextInput.Password
                                passwordCharacter: "•"
                                clip: true
                                focus: true
                                enabled: !root.loggingIn

                                onTextChanged: {
                                    if (text.length > 0 && root.errorMessage.length > 0) {
                                        root.errorMessage = ""
                                    }
                                }

                                Keys.onReturnPressed: root.attemptLogin()
                                Keys.onEnterPressed: root.attemptLogin()
                                Keys.onEscapePressed: {
                                    text = ""
                                    root.errorMessage = ""
                                    root.sessionMenuOpen = false
                                }
                            }
                        }

                        // Show/hide password toggle
                        Rectangle {
                            visible: passwordInput.text.length > 0
                            Layout.preferredWidth: 28
                            Layout.preferredHeight: 28
                            radius: 14
                            color: eyeMa.containsMouse ? root.glassHover : "transparent"

                            Text {
                                anchors.centerIn: parent
                                text: root.showPassword ? "🙈" : "👁"
                                font.pixelSize: 13
                                color: root.textSecondary
                            }

                            MouseArea {
                                id: eyeMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.showPassword = !root.showPassword
                            }
                        }

                        // Cerulean circular sign-in button
                        Rectangle {
                            id: submitBtn
                            Layout.preferredWidth: 34
                            Layout.preferredHeight: 34
                            radius: 17
                            color: root.loggingIn
                                ? root.accentSoft
                                : (submitMa.pressed ? Qt.darker(root.accent, 1.12) : root.accent)
                            scale: submitMa.pressed ? 0.93 : (submitMa.containsMouse ? 1.05 : 1.0)

                            Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                            Behavior on color { ColorAnimation { duration: 120 } }

                            Text {
                                anchors.centerIn: parent
                                text: root.loggingIn ? "···" : "→"
                                font.family: root.fontFamily
                                font.pixelSize: 16
                                font.weight: Font.Bold
                                color: "#FFFFFF"
                            }

                            MouseArea {
                                id: submitMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                enabled: !root.loggingIn
                                onClicked: root.attemptLogin()
                            }
                        }
                    }
                }
            }

            // Caps Lock warning or Login Error feedback
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 4
                visible: root.capsLockOn || root.errorMessage.length > 0 || root.loggingIn

                Text {
                    visible: root.capsLockOn
                    Layout.alignment: Qt.AlignHCenter
                    text: "⇪ Caps Lock is on"
                    font.family: root.fontFamily
                    font.pixelSize: 11
                    font.weight: Font.Medium
                    color: "#FBBF24"
                }

                Text {
                    visible: root.errorMessage.length > 0
                    Layout.alignment: Qt.AlignHCenter
                    text: root.errorMessage
                    font.family: root.fontFamily
                    font.pixelSize: 12
                    font.weight: Font.Medium
                    color: root.danger
                }

                Text {
                    visible: root.loggingIn
                    Layout.alignment: Qt.AlignHCenter
                    text: "Signing in..."
                    font.family: root.fontFamily
                    font.pixelSize: 12
                    color: root.textSecondary
                }
            }

            Text {
                visible: root.currentUserName === "qwarks" && root.errorMessage.length === 0 && !root.loggingIn
                Layout.alignment: Qt.AlignHCenter
                text: "Live session password: live"
                font.family: root.fontFamily
                font.pixelSize: 11
                color: root.textSecondary
                opacity: 0.78
            }
        }
    }

    // 4. Floating Session Picker Menu (opens above bottom-left Session pill)
    SddmGlassCard {
        id: sessionPopup
        visible: root.sessionMenuOpen
        cornerRadius: 18
        width: 228
        height: sessionMenuCol.implicitHeight + 16
        anchors.left: bottomLeftPill.left
        anchors.bottom: bottomLeftPill.top
        anchors.bottomMargin: 10
        z: 30

        ColumnLayout {
            id: sessionMenuCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.margins: 8
            spacing: 4

            Repeater {
                model: (typeof sessionModel !== "undefined") ? sessionModel : null

                delegate: Rectangle {
                    readonly property int itemIndex: index
                    readonly property string itemName: model.name !== undefined ? String(model.name) : "Session"
                    readonly property bool selected: itemIndex === root.sessionIndex

                    Layout.fillWidth: true
                    Layout.preferredHeight: 34
                    radius: 11
                    color: selected
                        ? root.accentSoft
                        : (sessItemMa.containsMouse ? root.glassHover : "transparent")

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 8

                        Text {
                            text: itemName
                            font.family: root.fontFamily
                            font.pixelSize: 12
                            font.weight: selected ? Font.DemiBold : Font.Normal
                            color: selected ? root.accent : root.textPrimary
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }

                        Text {
                            visible: selected
                            text: "✓"
                            font.pixelSize: 12
                            font.weight: Font.Bold
                            color: root.accent
                        }
                    }

                    MouseArea {
                        id: sessItemMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.sessionIndex = itemIndex
                            root.currentSessionName = itemName
                            root.sessionMenuOpen = false
                            passwordInput.forceActiveFocus()
                        }
                    }
                }
            }
        }
    }

    // 5. Bottom-Left Floating Session Pill
    SddmGlassCard {
        id: bottomLeftPill
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        anchors.leftMargin: 24
        anchors.bottomMargin: 22
        height: 40
        width: sessionPillRow.implicitWidth + 26
        cornerRadius: 20
        z: 20

        RowLayout {
            id: sessionPillRow
            anchors.centerIn: parent
            spacing: 8

            Rectangle {
                Layout.preferredWidth: 8
                Layout.preferredHeight: 8
                radius: 4
                color: root.accent
            }

            Text {
                text: root.currentSessionName
                font.family: root.fontFamily
                font.pixelSize: 12
                font.weight: Font.Medium
                color: root.textPrimary
            }

            Text {
                text: root.sessionMenuOpen ? "▴" : "▾"
                font.pixelSize: 11
                color: root.textSecondary
            }
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: root.sessionMenuOpen = !root.sessionMenuOpen
        }
    }

    // Bottom-Center Distro Identity
    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 32
        text: root.distroLabel + " · " + root.hostName
        font.family: root.fontFamily
        font.pixelSize: 12
        font.weight: Font.Medium
        color: "#C8DCF8"
        opacity: 0.82
    }

    // 6. Bottom-Right Floating Power & Appearance Pill
    SddmGlassCard {
        id: bottomRightPill
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.rightMargin: 24
        anchors.bottomMargin: 22
        height: 40
        width: powerRow.implicitWidth + 16
        cornerRadius: 20
        z: 20

        RowLayout {
            id: powerRow
            anchors.centerIn: parent
            spacing: 4

            // Light / Dark glass appearance switch
            Rectangle {
                Layout.preferredWidth: 32
                Layout.preferredHeight: 30
                radius: 15
                color: themeMa.containsMouse ? root.glassHover : "transparent"

                Text {
                    anchors.centerIn: parent
                    text: root.darkMode ? "☀" : "☾"
                    font.pixelSize: 14
                    color: root.textPrimary
                }

                MouseArea {
                    id: themeMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.darkMode = !root.darkMode
                }
            }

            Rectangle {
                Layout.preferredWidth: 1
                Layout.preferredHeight: 16
                color: root.glassDivider
            }

            // Sleep
            Rectangle {
                visible: (typeof sddm === "undefined") || !sddm || sddm.canSuspend !== false
                Layout.preferredWidth: 32
                Layout.preferredHeight: 30
                radius: 15
                color: sleepMa.containsMouse ? root.glassHover : "transparent"

                Text {
                    anchors.centerIn: parent
                    text: "🌙"
                    font.pixelSize: 13
                    color: root.textPrimary
                }

                MouseArea {
                    id: sleepMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: if (typeof sddm !== "undefined" && sddm) sddm.suspend()
                }
            }

            // Restart
            Rectangle {
                visible: (typeof sddm === "undefined") || !sddm || sddm.canReboot !== false
                Layout.preferredWidth: 32
                Layout.preferredHeight: 30
                radius: 15
                color: rebootMa.containsMouse ? root.glassHover : "transparent"

                Text {
                    anchors.centerIn: parent
                    text: "↻"
                    font.pixelSize: 15
                    color: root.textPrimary
                }

                MouseArea {
                    id: rebootMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: if (typeof sddm !== "undefined" && sddm) sddm.reboot()
                }
            }

            // Power Off
            Rectangle {
                visible: (typeof sddm === "undefined") || !sddm || sddm.canPowerOff !== false
                Layout.preferredWidth: 32
                Layout.preferredHeight: 30
                radius: 15
                color: powerMa.containsMouse ? root.danger : "transparent"

                Text {
                    anchors.centerIn: parent
                    text: "⏻"
                    font.pixelSize: 14
                    color: powerMa.containsMouse ? "#FFFFFF" : root.textPrimary
                }

                MouseArea {
                    id: powerMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: if (typeof sddm !== "undefined" && sddm) sddm.powerOff()
                }
            }
        }
    }
}
