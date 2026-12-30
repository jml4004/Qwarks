import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtMultimedia

ApplicationWindow {
    id: win

    visible: true
    width: 1120
    height: 680
    minimumWidth: 680
    minimumHeight: 420
    title: currentTitle.length > 0 ? (currentTitle + " — Qwarks Videos") : "Qwarks Videos"
    color: "#060911"

    property bool hasMedia: false
    property string currentTitle: ""
    property string currentUrl: ""
    property int currentIndex: -1

    property bool playlistOpen: false
    property bool urlModalOpen: false
    property bool isFullscreen: visibility === Window.FullScreen
    property bool hudVisible: true
    property bool loopVideo: false
    property int aspectIndex: 0 // 0=Fit, 1=Fill, 2=Stretch

    property string centerOsdText: ""
    property string toastText: ""
    property bool toastError: false

    readonly property var speedSteps: [0.5, 0.75, 1.0, 1.25, 1.5, 2.0]
    property int speedIndex: 2

    readonly property color accent: "#2697FF"
    readonly property color accentSoft: "#382697FF"
    readonly property color danger: "#F04E4E"
    readonly property color glassBg: "#CC0F1626"
    readonly property color panelBg: "#121A2C"
    readonly property color cardBg: "#19243C"
    readonly property color hoverBg: "#26FFFFFF"
    readonly property color borderCol: "#2CFFFFFF"
    readonly property color textPrimary: "#F4F7FC"
    readonly property color textSecondary: "#9BB0CE"
    readonly property string uiFont: "Inter"

    ListModel {
        id: playlistModel
    }

    onClosing: Qt.quit()

    function formatTime(ms) {
        if (!ms || ms < 0) return "0:00"
        const totalSec = Math.floor(ms / 1000)
        const h = Math.floor(totalSec / 3600)
        const m = Math.floor((totalSec % 3600) / 60)
        const s = totalSec % 60
        const pad = function(n) { return n < 10 ? ("0" + n) : String(n) }
        return h > 0 ? (h + ":" + pad(m) + ":" + pad(s)) : (m + ":" + pad(s))
    }

    function showCenterOsd(text) {
        centerOsdText = text
        centerOsdTimer.restart()
    }

    function showToast(msg, isErr) {
        toastText = msg
        toastError = !!isErr
        toastTimer.restart()
    }

    function bumpHud() {
        hudVisible = true
        if (player.playbackState === MediaPlayer.PlayingState && hasMedia) {
            hudHideTimer.restart()
        } else {
            hudHideTimer.stop()
        }
    }

    function playMediaUrl(urlStr, titleStr, indexInPlaylist) {
        const mediaUrl = VideoBackend.toMediaUrl(urlStr)
        currentUrl = mediaUrl
        currentTitle = titleStr && titleStr.length > 0 ? titleStr : VideoBackend.fileName(urlStr)
        if (indexInPlaylist !== undefined && indexInPlaylist >= 0) {
            currentIndex = indexInPlaylist
        }
        hasMedia = true
        player.stop()
        player.source = mediaUrl
        player.playbackRate = speedSteps[speedIndex]
        player.play()
        bumpHud()
        keyCatcher.forceActiveFocus()
    }

    function openLocalFile(filePath) {
        const siblings = VideoBackend.siblingVideos(filePath)
        playlistModel.clear()
        const targetUrl = VideoBackend.toMediaUrl(filePath)
        let startIdx = 0

        if (siblings.length > 0) {
            for (let i = 0; i < siblings.length; i++) {
                playlistModel.append({
                    title: siblings[i].title,
                    url: siblings[i].url,
                    subtitle: siblings[i].subtitle
                })
                if (siblings[i].url === targetUrl) {
                    startIdx = i
                }
            }
        } else {
            playlistModel.append({
                title: VideoBackend.fileName(filePath),
                url: targetUrl,
                subtitle: "Local Video"
            })
        }

        const item = playlistModel.get(startIdx)
        playMediaUrl(item.url, item.title, startIdx)
    }

    function playStreamEntry(url, title, subtitle) {
        let found = -1
        for (let i = 0; i < playlistModel.count; i++) {
            if (playlistModel.get(i).url === url) { found = i; break }
        }
        if (found < 0) {
            playlistModel.append({
                title: title || VideoBackend.fileName(url),
                url: url,
                subtitle: subtitle || "Network Stream"
            })
            found = playlistModel.count - 1
        }
        const entry = playlistModel.get(found)
        playMediaUrl(entry.url, entry.title, found)
    }

    function playNext() {
        if (playlistModel.count === 0) return
        const nextIdx = (currentIndex + 1) % playlistModel.count
        const entry = playlistModel.get(nextIdx)
        playMediaUrl(entry.url, entry.title, nextIdx)
    }

    function playPrev() {
        if (playlistModel.count === 0) return
        const prevIdx = (currentIndex - 1 + playlistModel.count) % playlistModel.count
        const entry = playlistModel.get(prevIdx)
        playMediaUrl(entry.url, entry.title, prevIdx)
    }

    function togglePlayPause() {
        if (!hasMedia) return
        if (player.playbackState === MediaPlayer.PlayingState) {
            player.pause()
            showCenterOsd("Paused")
            hudVisible = true
            hudHideTimer.stop()
        } else {
            player.play()
            showCenterOsd("Playing")
            bumpHud()
        }
    }

    function seekRelative(deltaMs) {
        if (!hasMedia || !player.seekable) return
        const target = Math.max(0, Math.min(player.duration, player.position + deltaMs))
        player.position = target
        showCenterOsd((deltaMs > 0 ? "+" : "") + Math.round(deltaMs / 1000) + "s  ·  " + formatTime(target))
        bumpHud()
    }

    function adjustVolume(delta) {
        const next = Math.max(0.0, Math.min(1.0, audioOut.volume + delta))
        audioOut.muted = false
        audioOut.volume = next
        showCenterOsd("Volume " + Math.round(next * 100) + "%")
        bumpHud()
    }

    function cycleSpeed() {
        speedIndex = (speedIndex + 1) % speedSteps.length
        player.playbackRate = speedSteps[speedIndex]
        showCenterOsd("Speed " + speedSteps[speedIndex] + "×")
    }

    function cycleAspect() {
        aspectIndex = (aspectIndex + 1) % 3
        const labels = ["Fit", "Fill (Crop)", "Stretch"]
        showCenterOsd("Aspect: " + labels[aspectIndex])
    }

    function toggleFullscreen() {
        if (visibility === Window.FullScreen) {
            showNormal()
        } else {
            showFullScreen()
        }
        bumpHud()
    }

    function takeScreenshot() {
        if (!hasMedia) return
        const savePath = VideoBackend.nextScreenshotPath()
        videoOut.grabToImage(function(res) {
            if (res && res.saveToFile(savePath)) {
                showToast("Saved frame to " + VideoBackend.fileName(savePath), false)
            } else {
                showToast("Could not capture frame", true)
            }
        })
    }

    Component.onCompleted: {
        // Preload sample HD streams into playlist when launched with no arguments
        if (VideoBackend.initialFiles.length > 0) {
            openLocalFile(VideoBackend.initialFiles[0])
        } else {
            const samples = VideoBackend.sampleStreams
            for (let i = 0; i < samples.length; i++) {
                playlistModel.append({
                    title: samples[i].title,
                    url: samples[i].url,
                    subtitle: samples[i].subtitle
                })
            }
        }
        console.info("Qwarks Videos ready:", width + "x" + height)
        keyCatcher.forceActiveFocus()
    }

    Timer {
        id: hudHideTimer
        interval: 2600
        onTriggered: {
            if (player.playbackState === MediaPlayer.PlayingState && win.hasMedia && !win.urlModalOpen && !filePicker.visible) {
                win.hudVisible = false
            }
        }
    }

    Timer {
        id: centerOsdTimer
        interval: 1100
        onTriggered: win.centerOsdText = ""
    }

    Timer {
        id: toastTimer
        interval: 2500
        onTriggered: win.toastText = ""
    }

    // Native Qt 6 Multimedia Engine (FFmpeg 7.1 backend)
    AudioOutput {
        id: audioOut
        volume: 0.82
    }

    MediaPlayer {
        id: player
        audioOutput: audioOut
        videoOutput: videoOut

        onMediaStatusChanged: {
            if (mediaStatus === MediaPlayer.EndOfMedia) {
                if (win.loopVideo) {
                    position = 0
                    play()
                } else if (playlistModel.count > 1) {
                    win.playNext()
                } else {
                    win.hudVisible = true
                }
            }
        }

        onErrorOccurred: function(err, errStr) {
            if (errStr && errStr.length > 0) {
                win.showToast("Playback error: " + errStr, true)
                win.hudVisible = true
            }
        }
    }

    // Global keyboard handler (disabled while URL modal or file picker is open)
    Item {
        id: keyCatcher
        anchors.fill: parent
        focus: !win.urlModalOpen && !filePicker.visible

        Keys.onPressed: function(event) {
            if (win.urlModalOpen || filePicker.visible) return
            const key = event.key
            const mods = event.modifiers

            if (mods & Qt.ControlModifier) {
                if (key === Qt.Key_O) { filePicker.openPicker(""); event.accepted = true; return }
                if (key === Qt.Key_U) { win.urlModalOpen = true; urlInput.forceActiveFocus(); event.accepted = true; return }
                if (key === Qt.Key_Q) { Qt.quit(); event.accepted = true; return }
                return
            }

            if (key === Qt.Key_Space || key === Qt.Key_K) { win.togglePlayPause(); event.accepted = true }
            else if (key === Qt.Key_Left || key === Qt.Key_J) { win.seekRelative(-10000); event.accepted = true }
            else if (key === Qt.Key_Right || key === Qt.Key_L) { win.seekRelative(10000); event.accepted = true }
            else if (key === Qt.Key_Up) { win.adjustVolume(0.05); event.accepted = true }
            else if (key === Qt.Key_Down) { win.adjustVolume(-0.05); event.accepted = true }
            else if (key === Qt.Key_M) { audioOut.muted = !audioOut.muted; win.showCenterOsd(audioOut.muted ? "Muted" : "Unmuted"); event.accepted = true }
            else if (key === Qt.Key_F) { win.toggleFullscreen(); event.accepted = true }
            else if (key === Qt.Key_P) { win.playlistOpen = !win.playlistOpen; event.accepted = true }
            else if (key === Qt.Key_S) { win.takeScreenshot(); event.accepted = true }
            else if (key === Qt.Key_BracketRight) { win.cycleSpeed(); event.accepted = true }
            else if (key === Qt.Key_Escape && win.isFullscreen) { win.showNormal(); event.accepted = true }
        }
    }

    RowLayout {
        anchors.fill: parent
        spacing: 0

        // 1. Main Cinema Stage
        Item {
            id: stage
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true

            VideoOutput {
                id: videoOut
                anchors.fill: parent
                visible: win.hasMedia
                fillMode: win.aspectIndex === 0 ? VideoOutput.PreserveAspectFit
                        : (win.aspectIndex === 1 ? VideoOutput.PreserveAspectCrop : VideoOutput.Stretch)
            }

            // Mouse hover, click-to-pause, double-click fullscreen, wheel-to-volume
            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton
                onPositionChanged: win.bumpHud()
                onClicked: {
                    keyCatcher.forceActiveFocus()
                    if (win.hasMedia) win.togglePlayPause()
                }
                onDoubleClicked: if (win.hasMedia) win.toggleFullscreen()
            }

            WheelHandler {
                onWheel: function(event) {
                    if (win.hasMedia) {
                        win.adjustVolume(event.angleDelta.y > 0 ? 0.05 : -0.05)
                    }
                }
            }

            // Empty Welcome / Quick-Start Stage (when no video loaded yet)
            Rectangle {
                visible: !win.hasMedia
                anchors.fill: parent
                gradient: Gradient {
                    GradientStop { position: 0.0; color: "#0A1224" }
                    GradientStop { position: 1.0; color: "#060911" }
                }

                ColumnLayout {
                    anchors.centerIn: parent
                    width: Math.min(parent.width - 80, 560)
                    spacing: 18

                    Rectangle {
                        Layout.alignment: Qt.AlignHCenter
                        Layout.preferredWidth: 68; Layout.preferredHeight: 68; radius: 22
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: "#38ACFF" }
                            GradientStop { position: 1.0; color: "#0073F0" }
                        }
                        Text { anchors.centerIn: parent; text: "▶"; font.pixelSize: 28; color: "#FFFFFF" }
                    }

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: "Qwarks Videos"
                        font.family: win.uiFont; font.pixelSize: 26; font.weight: Font.DemiBold
                        color: win.textPrimary
                    }

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: "Play local HD videos (MP4, MKV, WebM, MOV), network streams, or try a sample film below"
                        font.family: win.uiFont; font.pixelSize: 13; color: win.textSecondary
                        horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap
                        Layout.fillWidth: true
                    }

                    RowLayout {
                        Layout.alignment: Qt.AlignHCenter
                        spacing: 12

                        Rectangle {
                            Layout.preferredHeight: 40; Layout.preferredWidth: 158; radius: 12
                            color: wOpenMa.containsMouse ? Qt.lighter(win.accent, 1.08) : win.accent
                            Text { anchors.centerIn: parent; text: "Open Video File"; font.family: win.uiFont; font.pixelSize: 13; font.weight: Font.DemiBold; color: "#FFFFFF" }
                            MouseArea { id: wOpenMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: filePicker.openPicker("") }
                        }

                        Rectangle {
                            Layout.preferredHeight: 40; Layout.preferredWidth: 162; radius: 12
                            color: wUrlMa.containsMouse ? win.hoverBg : win.cardBg
                            border.width: 1; border.color: win.borderCol
                            Text { anchors.centerIn: parent; text: "Open Stream URL"; font.family: win.uiFont; font.pixelSize: 13; font.weight: Font.Medium; color: win.textPrimary }
                            MouseArea { id: wUrlMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { win.urlModalOpen = true; urlInput.forceActiveFocus() } }
                        }
                    }

                    // Instant HD Sample Movies
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.topMargin: 8
                        spacing: 8

                        Text {
                            text: "OPEN-LICENSE HD SAMPLE STREAMS"
                            font.family: win.uiFont; font.pixelSize: 10; font.weight: Font.DemiBold; font.letterSpacing: 0.8
                            color: win.textSecondary
                        }

                        Repeater {
                            model: VideoBackend.sampleStreams
                            delegate: Rectangle {
                                required property int index
                                required property var modelData
                                Layout.fillWidth: true; Layout.preferredHeight: 50; radius: 12
                                color: smpMa.containsMouse ? win.hoverBg : win.cardBg
                                border.width: 1; border.color: win.borderCol

                                RowLayout {
                                    anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 14; spacing: 12
                                    Rectangle {
                                        Layout.preferredWidth: 28; Layout.preferredHeight: 28; radius: 14; color: win.accentSoft
                                        Text { anchors.centerIn: parent; text: "▶"; font.pixelSize: 11; color: win.accent }
                                    }
                                    ColumnLayout {
                                        Layout.fillWidth: true; spacing: 1
                                        Text { text: modelData.title; font.family: win.uiFont; font.pixelSize: 13; font.weight: Font.Medium; color: win.textPrimary }
                                        Text { text: modelData.subtitle; font.family: win.uiFont; font.pixelSize: 11; color: win.textSecondary }
                                    }
                                }

                                MouseArea {
                                    id: smpMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: win.playStreamEntry(modelData.url, modelData.title, modelData.subtitle)
                                }
                            }
                        }
                    }
                }
            }

            // Buffering Spinner Pill
            Rectangle {
                visible: win.hasMedia && (player.mediaStatus === MediaPlayer.LoadingMedia || player.mediaStatus === MediaPlayer.BufferingMedia || player.mediaStatus === MediaPlayer.StalledMedia)
                anchors.centerIn: parent
                height: 40; width: bufLbl.implicitWidth + 32; radius: 20
                color: win.glassBg; border.width: 1; border.color: win.borderCol
                Text { id: bufLbl; anchors.centerIn: parent; text: "Buffering video..."; font.family: win.uiFont; font.pixelSize: 13; font.weight: Font.Medium; color: win.textPrimary }
            }

            // Center Transient OSD Feedback Pill
            Rectangle {
                visible: win.centerOsdText.length > 0
                anchors.centerIn: parent
                height: 42; width: osdLbl.implicitWidth + 34; radius: 21
                color: win.glassBg; border.width: 1; border.color: win.borderCol
                Text { id: osdLbl; anchors.centerIn: parent; text: win.centerOsdText; font.family: win.uiFont; font.pixelSize: 14; font.weight: Font.DemiBold; color: win.textPrimary }
            }

            // Floating Top HUD Header (auto-hides during playback)
            Rectangle {
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                height: 54
                opacity: (!win.hasMedia || win.hudVisible) ? 1.0 : 0.0
                visible: opacity > 0.01
                gradient: Gradient {
                    GradientStop { position: 0.0; color: "#D9080D18" }
                    GradientStop { position: 1.0; color: "#00080D18" }
                }

                Behavior on opacity { NumberAnimation { duration: 200 } }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 16
                    anchors.rightMargin: 16
                    spacing: 10

                    Text {
                        Layout.fillWidth: true
                        text: win.hasMedia ? win.currentTitle : "Qwarks Videos"
                        font.family: win.uiFont; font.pixelSize: 14; font.weight: Font.DemiBold
                        color: win.textPrimary; elide: Text.ElideRight
                    }

                    // Open File
                    Rectangle {
                        Layout.preferredHeight: 30; Layout.preferredWidth: hOpenT.implicitWidth + 18; radius: 9
                        color: hOpenMa.containsMouse ? win.hoverBg : win.glassBg
                        border.width: 1; border.color: win.borderCol
                        Text { id: hOpenT; anchors.centerIn: parent; text: "Open"; font.family: win.uiFont; font.pixelSize: 11; font.weight: Font.Medium; color: win.textPrimary }
                        MouseArea { id: hOpenMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: filePicker.openPicker("") }
                    }

                    // Stream URL
                    Rectangle {
                        Layout.preferredHeight: 30; Layout.preferredWidth: hUrlT.implicitWidth + 18; radius: 9
                        color: hUrlMa.containsMouse ? win.hoverBg : win.glassBg
                        border.width: 1; border.color: win.borderCol
                        Text { id: hUrlT; anchors.centerIn: parent; text: "URL"; font.family: win.uiFont; font.pixelSize: 11; font.weight: Font.Medium; color: win.textPrimary }
                        MouseArea { id: hUrlMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { win.urlModalOpen = true; urlInput.forceActiveFocus() } }
                    }

                    // Screenshot frame capture
                    Rectangle {
                        visible: win.hasMedia
                        Layout.preferredHeight: 30; Layout.preferredWidth: hShotT.implicitWidth + 18; radius: 9
                        color: hShotMa.containsMouse ? win.hoverBg : win.glassBg
                        border.width: 1; border.color: win.borderCol
                        Text { id: hShotT; anchors.centerIn: parent; text: "Snapshot"; font.family: win.uiFont; font.pixelSize: 11; font.weight: Font.Medium; color: win.textPrimary }
                        MouseArea { id: hShotMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.takeScreenshot() }
                    }

                    // Playlist Toggle
                    Rectangle {
                        Layout.preferredHeight: 30; Layout.preferredWidth: hPlT.implicitWidth + 18; radius: 9
                        color: win.playlistOpen ? win.accentSoft : (hPlMa.containsMouse ? win.hoverBg : win.glassBg)
                        border.width: 1; border.color: win.playlistOpen ? win.accent : win.borderCol
                        Text { id: hPlT; anchors.centerIn: parent; text: "Playlist (" + playlistModel.count + ")"; font.family: win.uiFont; font.pixelSize: 11; font.weight: Font.Medium; color: win.playlistOpen ? win.accent : win.textPrimary }
                        MouseArea { id: hPlMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.playlistOpen = !win.playlistOpen }
                    }
                }
            }

            // Floating Bottom Frosted Transport Capsule (Deepin Movie style)
            Rectangle {
                id: bottomHud
                visible: win.hasMedia && opacity > 0.01
                opacity: win.hudVisible ? 1.0 : 0.0
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.leftMargin: 20
                anchors.rightMargin: 20
                anchors.bottomMargin: 18
                height: 88
                radius: 20
                color: win.glassBg
                border.width: 1
                border.color: win.borderCol

                Behavior on opacity { NumberAnimation { duration: 200 } }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    onEntered: hudHideTimer.stop()
                    onExited: win.bumpHud()
                }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 18
                    anchors.rightMargin: 18
                    anchors.topMargin: 10
                    anchors.bottomMargin: 10
                    spacing: 6

                    // Seek Slider + Time Readouts
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10

                        Text { text: win.formatTime(player.position); font.family: win.uiFont; font.pixelSize: 11; color: win.textSecondary; Layout.preferredWidth: 46; horizontalAlignment: Text.AlignRight }

                        Slider {
                            id: seekBar
                            Layout.fillWidth: true
                            from: 0
                            to: Math.max(1, player.duration)
                            value: pressed ? value : player.position
                            enabled: player.seekable && player.duration > 0
                            onMoved: {
                                player.position = Math.round(value)
                                win.bumpHud()
                            }

                            background: Rectangle {
                                x: seekBar.leftPadding; y: seekBar.topPadding + seekBar.availableHeight / 2 - height / 2
                                width: seekBar.availableWidth; height: 6; radius: 3; color: "#38FFFFFF"
                                Rectangle {
                                    width: seekBar.visualPosition * parent.width
                                    height: parent.height; radius: 3; color: win.accent
                                }
                            }

                            handle: Rectangle {
                                x: seekBar.leftPadding + seekBar.visualPosition * (seekBar.availableWidth - width)
                                y: seekBar.topPadding + seekBar.availableHeight / 2 - height / 2
                                width: 14; height: 14; radius: 7; color: "#FFFFFF"; border.width: 2; border.color: win.accent
                            }
                        }

                        Text { text: win.formatTime(player.duration); font.family: win.uiFont; font.pixelSize: 11; color: win.textSecondary; Layout.preferredWidth: 46 }
                    }

                    // Transport Controls Row
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        // Left: Volume
                        RowLayout {
                            Layout.preferredWidth: 150
                            spacing: 6

                            Rectangle {
                                Layout.preferredWidth: 28; Layout.preferredHeight: 28; radius: 8
                                color: mMa.containsMouse ? win.hoverBg : "transparent"
                                Text {
                                    anchors.centerIn: parent
                                    text: (audioOut.muted || audioOut.volume === 0) ? "✕" : (audioOut.volume > 0.5 ? ")))" : "))")
                                    font.family: win.uiFont; font.pixelSize: 11; font.weight: Font.Bold
                                    color: (audioOut.muted || audioOut.volume === 0) ? win.danger : win.textPrimary
                                }
                                MouseArea { id: mMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: audioOut.muted = !audioOut.muted }
                            }

                            Slider {
                                id: vSlider
                                Layout.fillWidth: true
                                from: 0.0; to: 1.0
                                value: audioOut.volume
                                onMoved: { audioOut.muted = false; audioOut.volume = value }
                                background: Rectangle {
                                    x: vSlider.leftPadding; y: vSlider.topPadding + vSlider.availableHeight / 2 - height / 2
                                    width: vSlider.availableWidth; height: 4; radius: 2; color: "#38FFFFFF"
                                    Rectangle { width: vSlider.visualPosition * parent.width; height: parent.height; radius: 2; color: audioOut.muted ? win.textSecondary : win.accent }
                                }
                                handle: Rectangle {
                                    x: vSlider.leftPadding + vSlider.visualPosition * (vSlider.availableWidth - width)
                                    y: vSlider.topPadding + vSlider.availableHeight / 2 - height / 2
                                    width: 12; height: 12; radius: 6; color: "#FFFFFF"; border.width: 2; border.color: win.accent
                                }
                            }
                        }

                        Item { Layout.fillWidth: true }

                        // Center: Prev, -10s, Play/Pause, +10s, Next
                        RowLayout {
                            spacing: 10

                            Rectangle {
                                Layout.preferredWidth: 32; Layout.preferredHeight: 32; radius: 16
                                color: pMa.containsMouse ? win.hoverBg : "transparent"
                                Text { anchors.centerIn: parent; text: "⏮"; font.pixelSize: 14; color: win.textPrimary }
                                MouseArea { id: pMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.playPrev() }
                            }

                            Rectangle {
                                Layout.preferredWidth: 36; Layout.preferredHeight: 30; radius: 9
                                color: b10Ma.containsMouse ? win.hoverBg : "transparent"
                                Text { anchors.centerIn: parent; text: "-10s"; font.family: win.uiFont; font.pixelSize: 11; font.weight: Font.Medium; color: win.textSecondary }
                                MouseArea { id: b10Ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.seekRelative(-10000) }
                            }

                            Rectangle {
                                Layout.preferredWidth: 40; Layout.preferredHeight: 40; radius: 20
                                color: playMa.containsMouse ? Qt.lighter(win.accent, 1.08) : win.accent
                                Text { anchors.centerIn: parent; text: player.playbackState === MediaPlayer.PlayingState ? "⏸" : "▶"; font.pixelSize: 16; color: "#FFFFFF" }
                                MouseArea { id: playMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.togglePlayPause() }
                            }

                            Rectangle {
                                Layout.preferredWidth: 36; Layout.preferredHeight: 30; radius: 9
                                color: f10Ma.containsMouse ? win.hoverBg : "transparent"
                                Text { anchors.centerIn: parent; text: "+10s"; font.family: win.uiFont; font.pixelSize: 11; font.weight: Font.Medium; color: win.textSecondary }
                                MouseArea { id: f10Ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.seekRelative(10000) }
                            }

                            Rectangle {
                                Layout.preferredWidth: 32; Layout.preferredHeight: 32; radius: 16
                                color: nMa.containsMouse ? win.hoverBg : "transparent"
                                Text { anchors.centerIn: parent; text: "⏭"; font.pixelSize: 14; color: win.textPrimary }
                                MouseArea { id: nMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.playNext() }
                            }
                        }

                        Item { Layout.fillWidth: true }

                        // Right: Loop, Speed, Aspect, Subtitles, Fullscreen
                        RowLayout {
                            spacing: 6

                            Rectangle {
                                Layout.preferredHeight: 28; Layout.preferredWidth: 32; radius: 8
                                color: win.loopVideo ? win.accentSoft : (lpMa.containsMouse ? win.hoverBg : "transparent")
                                Text { anchors.centerIn: parent; text: "↻"; font.pixelSize: 13; color: win.loopVideo ? win.accent : win.textSecondary }
                                MouseArea { id: lpMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { win.loopVideo = !win.loopVideo; win.showCenterOsd(win.loopVideo ? "Loop On" : "Loop Off") } }
                            }

                            Rectangle {
                                Layout.preferredHeight: 28; Layout.preferredWidth: spdT.implicitWidth + 14; radius: 8
                                color: spdMa.containsMouse ? win.hoverBg : "#22FFFFFF"
                                Text { id: spdT; anchors.centerIn: parent; text: win.speedSteps[win.speedIndex] + "×"; font.family: win.uiFont; font.pixelSize: 11; font.weight: Font.DemiBold; color: win.textPrimary }
                                MouseArea { id: spdMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.cycleSpeed() }
                            }

                            Rectangle {
                                Layout.preferredHeight: 28; Layout.preferredWidth: aspT.implicitWidth + 14; radius: 8
                                color: aspMa.containsMouse ? win.hoverBg : "#22FFFFFF"
                                Text { id: aspT; anchors.centerIn: parent; text: win.aspectIndex === 0 ? "Fit" : (win.aspectIndex === 1 ? "Fill" : "Stretch"); font.family: win.uiFont; font.pixelSize: 11; color: win.textPrimary }
                                MouseArea { id: aspMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.cycleAspect() }
                            }

                            // Subtitle track cycle (when embedded subtitle tracks exist)
                            Rectangle {
                                visible: player.subtitleTracks.length > 0
                                Layout.preferredHeight: 28; Layout.preferredWidth: 34; radius: 8
                                color: player.activeSubtitleTrack >= 0 ? win.accentSoft : "#22FFFFFF"
                                Text { anchors.centerIn: parent; text: "CC"; font.family: win.uiFont; font.pixelSize: 10; font.weight: Font.Bold; color: player.activeSubtitleTrack >= 0 ? win.accent : win.textPrimary }
                                MouseArea {
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        const nextSub = player.activeSubtitleTrack + 1
                                        player.activeSubtitleTrack = (nextSub >= player.subtitleTracks.length) ? -1 : nextSub
                                        win.showCenterOsd(player.activeSubtitleTrack < 0 ? "Subtitles Off" : ("Subtitle Track #" + (player.activeSubtitleTrack + 1)))
                                    }
                                }
                            }

                            Rectangle {
                                Layout.preferredHeight: 28; Layout.preferredWidth: 32; radius: 8
                                color: fsMa.containsMouse ? win.hoverBg : "#22FFFFFF"
                                Text { anchors.centerIn: parent; text: win.isFullscreen ? "⤡" : "⤢"; font.pixelSize: 14; color: win.textPrimary }
                                MouseArea { id: fsMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.toggleFullscreen() }
                            }
                        }
                    }
                }
            }
        }

        // 2. Collapsible Right Playlist Sidebar
        Rectangle {
            visible: win.playlistOpen
            Layout.preferredWidth: win.playlistOpen ? 286 : 0
            Layout.fillHeight: true
            color: win.panelBg

            Rectangle { anchors.top: parent.top; anchors.bottom: parent.bottom; anchors.left: parent.left; width: 1; color: win.borderCol }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 14
                spacing: 10

                RowLayout {
                    Layout.fillWidth: true
                    Text { text: "Playlist"; font.family: win.uiFont; font.pixelSize: 15; font.weight: Font.DemiBold; color: win.textPrimary }
                    Item { Layout.fillWidth: true }
                    Text {
                        text: "+ Open"; font.family: win.uiFont; font.pixelSize: 11; font.weight: Font.Medium; color: win.accent
                        MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor; onClicked: filePicker.openPicker("") }
                    }
                }

                ListView {
                    id: plView
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    spacing: 6
                    model: playlistModel
                    ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                    delegate: Rectangle {
                        required property int index
                        required property string title
                        required property string url
                        required property string subtitle
                        readonly property bool active: index === win.currentIndex && win.hasMedia

                        width: plView.width
                        height: 52
                        radius: 11
                        color: active ? win.accentSoft : (plRowMa.containsMouse ? win.hoverBg : win.cardBg)
                        border.width: 1; border.color: active ? win.accent : win.borderCol

                        RowLayout {
                            anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10; spacing: 10
                            Text { text: active ? "▶" : String(index + 1); font.family: win.uiFont; font.pixelSize: 11; color: active ? win.accent : win.textSecondary; Layout.preferredWidth: 16 }
                            ColumnLayout {
                                Layout.fillWidth: true; spacing: 1
                                Text { Layout.fillWidth: true; text: title; font.family: win.uiFont; font.pixelSize: 12; font.weight: active ? Font.DemiBold : Font.Medium; color: active ? win.accent : win.textPrimary; elide: Text.ElideRight }
                                Text { Layout.fillWidth: true; text: subtitle; font.family: win.uiFont; font.pixelSize: 10; color: win.textSecondary; elide: Text.ElideRight }
                            }
                        }

                        MouseArea {
                            id: plRowMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: win.playMediaUrl(url, title, index)
                        }
                    }
                }
            }
        }
    }

    // Open Network Stream URL Modal (Ctrl+U)
    Item {
        anchors.fill: parent
        visible: win.urlModalOpen
        z: 92

        Rectangle {
            anchors.fill: parent; color: "#88040812"
            MouseArea { anchors.fill: parent; onClicked: win.urlModalOpen = false }
        }

        Rectangle {
            anchors.centerIn: parent
            width: 440; height: 176; radius: 20
            color: win.panelBg; border.width: 1; border.color: win.borderCol
            MouseArea { anchors.fill: parent }

            ColumnLayout {
                anchors.fill: parent; anchors.margins: 20; spacing: 12

                Text { text: "Open Network Video Stream"; font.family: win.uiFont; font.pixelSize: 15; font.weight: Font.DemiBold; color: win.textPrimary }

                Rectangle {
                    Layout.fillWidth: true; Layout.preferredHeight: 38; radius: 10
                    color: "#090E1A"; border.width: 1.5; border.color: win.accent

                    Item {
                        anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12
                        Text { visible: urlInput.text.length === 0; anchors.verticalCenter: parent.verticalCenter; text: "https://... (.mp4, .mkv, .webm, .m3u8)"; font.family: win.uiFont; font.pixelSize: 12; color: win.textSecondary; opacity: 0.7 }
                        TextInput {
                            id: urlInput
                            anchors.fill: parent; verticalAlignment: TextInput.AlignVCenter
                            font.family: win.uiFont; font.pixelSize: 12; color: win.textPrimary
                            selectionColor: win.accent; selectedTextColor: "#FFFFFF"; clip: true
                            Keys.onReturnPressed: {
                                const u = text.trim()
                                if (u.length > 0) {
                                    win.urlModalOpen = false
                                    win.playStreamEntry(u, VideoBackend.fileName(u), "Network Stream")
                                    text = ""
                                }
                            }
                            Keys.onEscapePressed: win.urlModalOpen = false
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    Item { Layout.fillWidth: true }
                    Rectangle {
                        Layout.preferredWidth: 74; Layout.preferredHeight: 32; radius: 9
                        color: ucMa.containsMouse ? win.hoverBg : "transparent"; border.width: 1; border.color: win.borderCol
                        Text { anchors.centerIn: parent; text: "Cancel"; font.family: win.uiFont; font.pixelSize: 12; color: win.textSecondary }
                        MouseArea { id: ucMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.urlModalOpen = false }
                    }
                    Rectangle {
                        Layout.preferredWidth: 86; Layout.preferredHeight: 32; radius: 9; color: win.accent
                        Text { anchors.centerIn: parent; text: "Play URL"; font.family: win.uiFont; font.pixelSize: 12; font.weight: Font.DemiBold; color: "#FFFFFF" }
                        MouseArea {
                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                const u = urlInput.text.trim()
                                if (u.length > 0) {
                                    win.urlModalOpen = false
                                    win.playStreamEntry(u, VideoBackend.fileName(u), "Network Stream")
                                    urlInput.text = ""
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // Safe Built-In Video File Picker
    VideoFilePicker {
        id: filePicker
        onFileChosen: function(path) { win.openLocalFile(path) }
        onCancelled: keyCatcher.forceActiveFocus()
    }

    // Bottom Toast
    Rectangle {
        visible: win.toastText.length > 0
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.topMargin: 64
        height: 34; width: toastLbl.implicitWidth + 28; radius: 17
        color: win.toastError ? win.danger : win.glassBg
        border.width: 1; border.color: win.borderCol
        z: 98

        Text { id: toastLbl; anchors.centerIn: parent; text: win.toastText; font.family: win.uiFont; font.pixelSize: 12; font.weight: Font.Medium; color: "#FFFFFF" }
    }
}
