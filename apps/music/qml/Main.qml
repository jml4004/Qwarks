import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ApplicationWindow {
    id: win

    visible: true
    width: 1140
    height: 740
    minimumWidth: 820
    minimumHeight: 540
    title: {
        const cur = Music.currentTrack
        if (cur && cur.title) return cur.title + " — Qwarks Music"
        return "Qwarks Music"
    }
    color: windowBg

    property bool darkMode: true
    property string activeSection: "radio" // "local" | "radio" | "jellyfin" | "subsonic" | "services" | "queue"
    property string radioTab: "featured"   // "featured" | "favorites" | "discover" | "custom"
    property string localFilter: ""
    property string toastMessage: ""
    property bool toastError: false

    // Qwarks Light / Dark Palette
    readonly property color accent: darkMode ? "#2697FF" : "#0081FF"
    readonly property color accentSoft: darkMode ? "#362697FF" : "#220081FF"
    readonly property color danger: "#F04E4E"
    readonly property color success: "#22C55E"
    readonly property color windowBg: darkMode ? "#0E1525" : "#F4F7FC"
    readonly property color sidebarBg: darkMode ? "#121B2E" : "#EBF0F8"
    readonly property color playerBarBg: darkMode ? "#141E33" : "#FFFFFF"
    readonly property color cardBg: darkMode ? "#19243C" : "#FFFFFF"
    readonly property color inputBg: darkMode ? "#0B111F" : "#F6F8FC"
    readonly property color hoverBg: darkMode ? "#22FFFFFF" : "#120F172A"
    readonly property color borderCol: darkMode ? "#24FFFFFF" : "#180F172A"
    readonly property color textPrimary: darkMode ? "#F2F6FC" : "#141B29"
    readonly property color textSecondary: darkMode ? "#92A3BE" : "#55627A"
    readonly property string uiFont: "Inter"

    onClosing: Qt.quit()

    Component.onCompleted: {
        if (Music.localTracks.length > 0) {
            activeSection = "local"
        }
        console.info("Qwarks Music ready:", width + "x" + height, "localTracks=" + Music.localTracks.length)
    }

    function showToast(msg, isErr) {
        toastMessage = msg
        toastError = !!isErr
        toastTimer.restart()
    }

    Connections {
        target: Music
        function onStatusToast(msg, isErr) { win.showToast(msg, isErr) }
    }
    Connections {
        target: Jellyfin
        function onStatusToast(msg, isErr) { win.showToast(msg, isErr) }
    }
    Connections {
        target: Subsonic
        function onStatusToast(msg, isErr) { win.showToast(msg, isErr) }
    }
    Connections {
        target: Services
        function onStatusToast(msg, isErr) { win.showToast(msg, isErr) }
    }

    Timer {
        id: toastTimer
        interval: 2600
        onTriggered: win.toastMessage = ""
    }

    // Reusable Styled Input Pill
    component StyledInput: Rectangle {
        id: inpRoot
        property alias text: inp.text
        property string placeholder: ""
        property bool password: false
        signal submitted()

        Layout.fillWidth: true
        Layout.preferredHeight: 36
        radius: 10
        color: win.inputBg
        border.width: inp.activeFocus ? 1.5 : 1
        border.color: inp.activeFocus ? win.accent : win.borderCol

        Item {
            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: 12

            Text {
                visible: inp.text.length === 0
                anchors.verticalCenter: parent.verticalCenter
                text: inpRoot.placeholder
                font.family: win.uiFont; font.pixelSize: 12
                color: win.textSecondary; opacity: 0.72
            }

            TextInput {
                id: inp
                anchors.fill: parent
                verticalAlignment: TextInput.AlignVCenter
                font.family: win.uiFont; font.pixelSize: 12
                color: win.textPrimary
                selectionColor: win.accent; selectedTextColor: "#FFFFFF"
                echoMode: inpRoot.password ? TextInput.Password : TextInput.Normal
                clip: true
                Keys.onReturnPressed: inpRoot.submitted()
                Keys.onEnterPressed: inpRoot.submitted()
            }
        }
    }

    // Reusable Track Row Delegate
    component TrackRow: Rectangle {
        id: trRoot
        property var trackData: ({})
        property bool showFavStar: false
        signal playClicked()
        signal enqueueClicked()

        readonly property bool isCurrent: Music.currentTrack && Music.currentTrack.streamUrl === trackData.streamUrl

        width: parent ? parent.width : 400
        height: 52
        radius: 12
        color: isCurrent ? win.accentSoft : (trMa.containsMouse ? win.hoverBg : "transparent")
        border.width: isCurrent ? 1 : 0
        border.color: win.accent

        MouseArea {
            id: trMa
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: trRoot.playClicked()
        }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            spacing: 12

            // Album Art / Icon Thumbnail
            Rectangle {
                Layout.preferredWidth: 36; Layout.preferredHeight: 36; radius: 9
                gradient: Gradient {
                    GradientStop { position: 0.0; color: isCurrent ? "#38ACFF" : "#253559" }
                    GradientStop { position: 1.0; color: isCurrent ? "#0073F0" : "#18233C" }
                }
                clip: true

                Image {
                    id: thumbImg
                    anchors.fill: parent
                    source: trRoot.trackData.artUrl || ""
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    visible: status === Image.Ready
                }

                Text {
                    visible: thumbImg.status !== Image.Ready
                    anchors.centerIn: parent
                    text: trRoot.trackData.isLive ? "◉" : "♪"
                    font.pixelSize: 15
                    color: "#FFFFFF"
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                Text {
                    Layout.fillWidth: true
                    text: trRoot.trackData.title || "Untitled"
                    font.family: win.uiFont; font.pixelSize: 13
                    font.weight: trRoot.isCurrent ? Font.DemiBold : Font.Medium
                    color: trRoot.isCurrent ? win.accent : win.textPrimary
                    elide: Text.ElideRight
                }

                Text {
                    Layout.fillWidth: true
                    text: trRoot.trackData.artist || ""
                    font.family: win.uiFont; font.pixelSize: 11
                    color: win.textSecondary
                    elide: Text.ElideRight
                }
            }

            // Format / Live pill
            Rectangle {
                visible: !!trRoot.trackData.format || !!trRoot.trackData.isLive
                Layout.preferredHeight: 20
                Layout.preferredWidth: tagT.implicitWidth + 12
                radius: 6
                color: trRoot.trackData.isLive ? "#33F04E4E" : win.cardBg
                border.width: 1; border.color: trRoot.trackData.isLive ? "#66F04E4E" : win.borderCol

                Text {
                    id: tagT; anchors.centerIn: parent
                    text: trRoot.trackData.isLive ? "LIVE" : (trRoot.trackData.format || "")
                    font.family: win.uiFont; font.pixelSize: 9; font.weight: Font.Bold
                    color: trRoot.trackData.isLive ? win.danger : win.textSecondary
                }
            }

            // Favorite Star (for Radio)
            Rectangle {
                visible: trRoot.showFavStar
                readonly property bool fav: Music.isFavoriteStation(trRoot.trackData.streamUrl || "")
                Layout.preferredWidth: 28; Layout.preferredHeight: 28; radius: 8
                color: starMa.containsMouse ? win.hoverBg : "transparent"

                Text {
                    anchors.centerIn: parent
                    text: parent.fav ? "★" : "☆"
                    font.pixelSize: 15
                    color: parent.fav ? "#FBBF24" : win.textSecondary
                }

                MouseArea {
                    id: starMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: Music.toggleFavoriteStation(trRoot.trackData)
                }
            }

            // Add to Queue button
            Rectangle {
                visible: !trRoot.trackData.isLive
                Layout.preferredWidth: 28; Layout.preferredHeight: 28; radius: 8
                color: qBtnMa.containsMouse ? win.hoverBg : "transparent"

                Text { anchors.centerIn: parent; text: "+"; font.pixelSize: 16; color: win.textSecondary }
                MouseArea {
                    id: qBtnMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: trRoot.enqueueClicked()
                }
            }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        // Main Workspace: Sidebar | Active View
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 0

            // 1. Left Navigation Sidebar
            Rectangle {
                Layout.preferredWidth: 230
                Layout.fillHeight: true
                color: win.sidebarBg

                Rectangle { anchors.top: parent.top; anchors.bottom: parent.bottom; anchors.right: parent.right; width: 1; color: win.borderCol }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 10

                    // Brand Header
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.leftMargin: 6
                        Layout.topMargin: 2
                        spacing: 10

                        Rectangle {
                            Layout.preferredWidth: 32; Layout.preferredHeight: 32; radius: 10
                            gradient: Gradient {
                                GradientStop { position: 0.0; color: "#38ACFF" }
                                GradientStop { position: 1.0; color: "#0073F0" }
                            }
                            Text { anchors.centerIn: parent; text: "♪"; font.pixelSize: 17; font.weight: Font.Bold; color: "#FFFFFF" }
                        }

                        ColumnLayout {
                            spacing: 0
                            Text { text: "Qwarks Music"; font.family: win.uiFont; font.pixelSize: 14; font.weight: Font.DemiBold; color: win.textPrimary }
                            Text { text: "Local · Radio · Servers"; font.family: win.uiFont; font.pixelSize: 10; color: win.textSecondary }
                        }
                    }

                    Text {
                        Layout.leftMargin: 10; Layout.topMargin: 6
                        text: "SOURCES"
                        font.family: win.uiFont; font.pixelSize: 10; font.weight: Font.DemiBold; font.letterSpacing: 0.8
                        color: win.textSecondary
                    }

                    Repeater {
                        model: [
                            { id: "local",    label: "Local Library",     glyph: "♪", badge: Music.localTracks.length > 0 ? String(Music.localTracks.length) : "", dot: false },
                            { id: "radio",    label: "Internet Radio",    glyph: "◉", badge: "", dot: false },
                            { id: "jellyfin", label: "Jellyfin",          glyph: "◈", badge: "", dot: Jellyfin.connected },
                            { id: "subsonic", label: "Navidrome / Subsonic", glyph: "❖", badge: "", dot: Subsonic.connected },
                            { id: "services", label: "Streaming & Connect", glyph: "⚡", badge: Services.mprisPlayers.length > 0 ? String(Services.mprisPlayers.length) : "", dot: Services.librespotRunning },
                            { id: "queue",    label: "Up Next Queue",     glyph: "☰", badge: Music.queue.length > 0 ? String(Music.queue.length) : "", dot: false }
                        ]

                        delegate: Rectangle {
                            required property var modelData
                            readonly property bool active: win.activeSection === modelData.id

                            Layout.fillWidth: true
                            Layout.preferredHeight: 36
                            radius: 10
                            color: active ? win.accentSoft : (navMa.containsMouse ? win.hoverBg : "transparent")

                            RowLayout {
                                anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10; spacing: 10

                                Text {
                                    text: modelData.glyph
                                    font.pixelSize: 14
                                    color: active ? win.accent : win.textSecondary
                                    Layout.preferredWidth: 16
                                    horizontalAlignment: Text.AlignHCenter
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: modelData.label
                                    font.family: win.uiFont; font.pixelSize: 13
                                    font.weight: active ? Font.DemiBold : Font.Normal
                                    color: active ? win.accent : win.textPrimary
                                    elide: Text.ElideRight
                                }

                                Rectangle {
                                    visible: modelData.dot
                                    Layout.preferredWidth: 7; Layout.preferredHeight: 7; radius: 3.5
                                    color: win.success
                                }

                                Text {
                                    visible: modelData.badge.length > 0
                                    text: modelData.badge
                                    font.family: win.uiFont; font.pixelSize: 11; font.weight: Font.Medium
                                    color: active ? win.accent : win.textSecondary
                                }
                            }

                            MouseArea {
                                id: navMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: win.activeSection = modelData.id
                            }
                        }
                    }

                    Item { Layout.fillHeight: true }

                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: win.borderCol }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        Rectangle {
                            Layout.fillWidth: true; Layout.preferredHeight: 32; radius: 9
                            color: rescanMa.containsMouse ? win.hoverBg : "transparent"
                            Text { anchors.centerIn: parent; text: "↻ Rescan Library"; font.family: win.uiFont; font.pixelSize: 11; color: win.textSecondary }
                            MouseArea {
                                id: rescanMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: { Music.rescanLocalLibrary(); win.showToast("Library rescanned", false) }
                            }
                        }

                        Rectangle {
                            Layout.preferredWidth: 34; Layout.preferredHeight: 32; radius: 9
                            color: themeMa.containsMouse ? win.hoverBg : win.cardBg
                            border.width: 1; border.color: win.borderCol
                            Text { anchors.centerIn: parent; text: win.darkMode ? "☀" : "☾"; font.pixelSize: 13; color: win.textPrimary }
                            MouseArea { id: themeMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.darkMode = !win.darkMode }
                        }
                    }
                }
            }

            // 2. Main Content Stack
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true

                // ================= VIEW A: LOCAL LIBRARY =================
                ColumnLayout {
                    visible: win.activeSection === "local"
                    anchors.fill: parent
                    anchors.margins: 20
                    spacing: 14

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10

                        ColumnLayout {
                            spacing: 2
                            Text { text: "Local Music Library"; font.family: win.uiFont; font.pixelSize: 22; font.weight: Font.DemiBold; color: win.textPrimary }
                            Text { text: Music.localTracks.length + " audio tracks across " + Music.libraryFolders.length + (Music.libraryFolders.length === 1 ? " folder" : " folders"); font.family: win.uiFont; font.pixelSize: 12; color: win.textSecondary }
                        }

                        Item { Layout.fillWidth: true }

                        Rectangle {
                            Layout.preferredHeight: 34; Layout.preferredWidth: addFText.implicitWidth + 20; radius: 10
                            color: addFMa.containsMouse ? win.hoverBg : win.cardBg
                            border.width: 1; border.color: win.borderCol
                            Text { id: addFText; anchors.centerIn: parent; text: "+ Add Folder"; font.family: win.uiFont; font.pixelSize: 12; font.weight: Font.Medium; color: win.textPrimary }
                            MouseArea { id: addFMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: folderPicker.openPicker() }
                        }

                        Rectangle {
                            visible: Music.localTracks.length > 0
                            Layout.preferredHeight: 34; Layout.preferredWidth: playAllT.implicitWidth + 24; radius: 10
                            color: playAllMa.containsMouse ? Qt.lighter(win.accent, 1.08) : win.accent
                            Text { id: playAllT; anchors.centerIn: parent; text: "▶ Play All"; font.family: win.uiFont; font.pixelSize: 12; font.weight: Font.DemiBold; color: "#FFFFFF" }
                            MouseArea { id: playAllMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Music.playTrackList(Music.localTracks, 0) }
                        }
                    }

                    // Active library folder chips + quick filter
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Repeater {
                            model: Music.libraryFolders
                            delegate: Rectangle {
                                required property string modelData
                                Layout.preferredHeight: 26
                                Layout.preferredWidth: chipRow.implicitWidth + 16
                                radius: 13
                                color: win.cardBg; border.width: 1; border.color: win.borderCol

                                RowLayout {
                                    id: chipRow; anchors.centerIn: parent; spacing: 6
                                    Text { text: modelData; font.family: win.uiFont; font.pixelSize: 11; color: win.textSecondary }
                                    Text {
                                        text: "✕"; font.pixelSize: 9; color: win.textSecondary
                                        MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor; onClicked: Music.removeLibraryFolder(modelData) }
                                    }
                                }
                            }
                        }

                        Item { Layout.fillWidth: true }

                        StyledInput {
                            Layout.fillWidth: false
                            Layout.preferredWidth: 210
                            Layout.preferredHeight: 30
                            placeholder: "Filter local tracks..."
                            onTextChanged: win.localFilter = text.trim().toLowerCase()
                        }
                    }

                    ListView {
                        id: localList
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        spacing: 4
                        model: Music.localTracks
                        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                        delegate: TrackRow {
                            required property int index
                            required property var modelData
                            readonly property bool matches: win.localFilter.length === 0
                                || (modelData.title || "").toLowerCase().indexOf(win.localFilter) >= 0
                                || (modelData.artist || "").toLowerCase().indexOf(win.localFilter) >= 0

                            visible: matches
                            height: matches ? 52 : 0
                            width: localList.width
                            trackData: modelData
                            onPlayClicked: Music.playTrackList(Music.localTracks, index)
                            onEnqueueClicked: Music.enqueueTrack(modelData)
                        }

                        ColumnLayout {
                            visible: Music.localTracks.length === 0
                            anchors.centerIn: parent
                            spacing: 10

                            Text { Layout.alignment: Qt.AlignHCenter; text: "♪"; font.pixelSize: 42; color: win.accent; opacity: 0.7 }
                            Text { Layout.alignment: Qt.AlignHCenter; text: "No local audio files found yet"; font.family: win.uiFont; font.pixelSize: 15; font.weight: Font.DemiBold; color: win.textPrimary }
                            Text { Layout.alignment: Qt.AlignHCenter; text: "Add a folder containing MP3, FLAC, OGG, Opus, M4A, or WAV files — or listen to Internet Radio right away."; font.family: win.uiFont; font.pixelSize: 12; color: win.textSecondary }
                        }
                    }
                }

                // ================= VIEW B: INTERNET RADIO =================
                ColumnLayout {
                    visible: win.activeSection === "radio"
                    anchors.fill: parent
                    anchors.margins: 20
                    spacing: 14

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 12

                        ColumnLayout {
                            spacing: 2
                            Text { text: "Internet Radio"; font.family: win.uiFont; font.pixelSize: 22; font.weight: Font.DemiBold; color: win.textPrimary }
                            Text { text: "Curated streams, 30,000+ worldwide Radio Browser stations, and custom URLs"; font.family: win.uiFont; font.pixelSize: 12; color: win.textSecondary }
                        }

                        Item { Layout.fillWidth: true }

                        // Sub-tabs
                        Rectangle {
                            Layout.preferredHeight: 34
                            Layout.preferredWidth: rSubRow.implicitWidth + 8
                            radius: 10; color: win.cardBg; border.width: 1; border.color: win.borderCol

                            RowLayout {
                                id: rSubRow; anchors.centerIn: parent; spacing: 3
                                Repeater {
                                    model: [
                                        { id: "featured", label: "Featured" },
                                        { id: "favorites", label: "Favorites (" + Music.favoriteStations.length + ")" },
                                        { id: "discover", label: "Discover" },
                                        { id: "custom", label: "+ Custom" }
                                    ]
                                    delegate: Rectangle {
                                        required property var modelData
                                        readonly property bool sel: win.radioTab === modelData.id
                                        Layout.preferredHeight: 28; Layout.preferredWidth: rsLbl.implicitWidth + 18; radius: 7
                                        color: sel ? win.accent : (rsMa.containsMouse ? win.hoverBg : "transparent")
                                        Text { id: rsLbl; anchors.centerIn: parent; text: modelData.label; font.family: win.uiFont; font.pixelSize: 11; font.weight: sel ? Font.DemiBold : Font.Medium; color: sel ? "#FFFFFF" : win.textSecondary }
                                        MouseArea {
                                            id: rsMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                win.radioTab = modelData.id
                                                if (modelData.id === "discover" && Music.radioSearchResults.length === 0) {
                                                    Music.searchRadioBrowser("chill")
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Discover Search Bar
                    RowLayout {
                        visible: win.radioTab === "discover"
                        Layout.fillWidth: true
                        spacing: 8

                        StyledInput {
                            id: radioSearchInput
                            placeholder: "Search Radio Browser (e.g. jazz, lofi, synthwave, bbc, classical)..."
                            onSubmitted: Music.searchRadioBrowser(text)
                        }

                        Rectangle {
                            Layout.preferredHeight: 36; Layout.preferredWidth: 96; radius: 10
                            color: rGoMa.containsMouse ? Qt.lighter(win.accent, 1.08) : win.accent
                            Text { anchors.centerIn: parent; text: Music.radioSearching ? "..." : "Search"; font.family: win.uiFont; font.pixelSize: 12; font.weight: Font.DemiBold; color: "#FFFFFF" }
                            MouseArea { id: rGoMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Music.searchRadioBrowser(radioSearchInput.text) }
                        }
                    }

                    // Add Custom Station Form
                    Rectangle {
                        visible: win.radioTab === "custom"
                        Layout.fillWidth: true
                        Layout.preferredHeight: customCol.implicitHeight + 32
                        radius: 16; color: win.cardBg; border.width: 1; border.color: win.borderCol

                        ColumnLayout {
                            id: customCol
                            anchors.left: parent.left; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                            anchors.margins: 18
                            spacing: 10

                            Text { text: "Add Custom Internet Radio Stream"; font.family: win.uiFont; font.pixelSize: 14; font.weight: Font.DemiBold; color: win.textPrimary }
                            StyledInput { id: customStName; placeholder: "Station Name (e.g. My Jazz FM)" }
                            StyledInput { id: customStUrl; placeholder: "Direct Stream URL (https://... .mp3 / .aac / .ogg / .m3u8)" }
                            StyledInput { id: customStGenre; placeholder: "Genre / Description (optional)" }

                            RowLayout {
                                Layout.fillWidth: true
                                Item { Layout.fillWidth: true }
                                Rectangle {
                                    Layout.preferredHeight: 34; Layout.preferredWidth: 132; radius: 10
                                    color: addStMa.containsMouse ? Qt.lighter(win.accent, 1.08) : win.accent
                                    Text { anchors.centerIn: parent; text: "Save to Favorites"; font.family: win.uiFont; font.pixelSize: 12; font.weight: Font.DemiBold; color: "#FFFFFF" }
                                    MouseArea {
                                        id: addStMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            Music.addCustomStation(customStName.text, customStUrl.text, customStGenre.text)
                                            customStName.text = ""; customStUrl.text = ""; customStGenre.text = ""
                                            win.radioTab = "favorites"
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Radio Station List
                    ListView {
                        id: radioList
                        visible: win.radioTab !== "custom"
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        spacing: 4
                        model: win.radioTab === "featured" ? Music.curatedStations
                             : (win.radioTab === "favorites" ? Music.favoriteStations : Music.radioSearchResults)
                        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                        delegate: TrackRow {
                            required property var modelData
                            width: radioList.width
                            trackData: modelData
                            showFavStar: true
                            onPlayClicked: Music.playSingle(modelData)
                        }

                        Text {
                            visible: radioList.count === 0
                            anchors.centerIn: parent
                            text: Music.radioSearching ? "Searching worldwide stations..."
                                : (win.radioTab === "favorites" ? "Star any radio station to save it here" : "Type a genre or station name above to discover streams")
                            font.family: win.uiFont; font.pixelSize: 13; color: win.textSecondary
                        }
                    }
                }

                // ================= VIEW C: JELLYFIN =================
                ColumnLayout {
                    visible: win.activeSection === "jellyfin"
                    anchors.fill: parent
                    anchors.margins: 20
                    spacing: 14

                    RowLayout {
                        Layout.fillWidth: true
                        ColumnLayout {
                            spacing: 2
                            Text { text: "Jellyfin Music Server"; font.family: win.uiFont; font.pixelSize: 22; font.weight: Font.DemiBold; color: win.textPrimary }
                            Text { text: Jellyfin.connected ? Jellyfin.statusMessage : "Stream your personal music library directly from Jellyfin"; font.family: win.uiFont; font.pixelSize: 12; color: Jellyfin.connected ? win.success : win.textSecondary }
                        }
                        Item { Layout.fillWidth: true }

                        Rectangle {
                            visible: Jellyfin.connected
                            Layout.preferredHeight: 32; Layout.preferredWidth: 96; radius: 9
                            color: jfDiscMa.containsMouse ? win.danger : win.cardBg
                            border.width: 1; border.color: jfDiscMa.containsMouse ? win.danger : win.borderCol
                            Text { anchors.centerIn: parent; text: "Disconnect"; font.family: win.uiFont; font.pixelSize: 11; color: jfDiscMa.containsMouse ? "#FFFFFF" : win.textPrimary }
                            MouseArea { id: jfDiscMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Jellyfin.disconnectServer() }
                        }
                    }

                    // Jellyfin Login Card (when disconnected)
                    Rectangle {
                        visible: !Jellyfin.connected
                        Layout.fillWidth: true
                        Layout.maximumWidth: 480
                        Layout.preferredHeight: jfFormCol.implicitHeight + 36
                        radius: 18; color: win.cardBg; border.width: 1; border.color: win.borderCol

                        ColumnLayout {
                            id: jfFormCol
                            anchors.left: parent.left; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                            anchors.margins: 20
                            spacing: 10

                            Text { text: "Sign in to Jellyfin"; font.family: win.uiFont; font.pixelSize: 15; font.weight: Font.DemiBold; color: win.textPrimary }
                            StyledInput { id: jfUrl; placeholder: "Server URL (e.g. http://192.168.1.50:8096)"; text: Jellyfin.serverUrl }
                            StyledInput { id: jfUser; placeholder: "Username"; text: Jellyfin.username }
                            StyledInput { id: jfPass; placeholder: "Password"; password: true; onSubmitted: Jellyfin.connectWithPassword(jfUrl.text, jfUser.text, jfPass.text) }

                            Text { visible: Jellyfin.statusMessage.length > 0; text: Jellyfin.statusMessage; font.family: win.uiFont; font.pixelSize: 11; color: win.danger }

                            Rectangle {
                                Layout.fillWidth: true; Layout.preferredHeight: 38; radius: 10
                                color: jfConnMa.containsMouse ? Qt.lighter(win.accent, 1.08) : win.accent
                                Text { anchors.centerIn: parent; text: Jellyfin.busy ? "Connecting..." : "Connect to Jellyfin"; font.family: win.uiFont; font.pixelSize: 13; font.weight: Font.DemiBold; color: "#FFFFFF" }
                                MouseArea { id: jfConnMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Jellyfin.connectWithPassword(jfUrl.text, jfUser.text, jfPass.text) }
                            }
                        }
                    }

                    // Connected Jellyfin Browser (Search + Albums + Tracks)
                    ColumnLayout {
                        visible: Jellyfin.connected
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: 12

                        RowLayout {
                            Layout.fillWidth: true; spacing: 8
                            StyledInput { id: jfSearch; placeholder: "Search Jellyfin tracks..."; onSubmitted: Jellyfin.searchTracks(text) }
                            Rectangle {
                                Layout.preferredHeight: 36; Layout.preferredWidth: 84; radius: 10
                                color: win.accent
                                Text { anchors.centerIn: parent; text: "Search"; font.family: win.uiFont; font.pixelSize: 12; font.weight: Font.DemiBold; color: "#FFFFFF" }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Jellyfin.searchTracks(jfSearch.text) }
                            }
                            Rectangle {
                                Layout.preferredHeight: 36; Layout.preferredWidth: 84; radius: 10
                                color: win.cardBg; border.width: 1; border.color: win.borderCol
                                Text { anchors.centerIn: parent; text: "Albums"; font.family: win.uiFont; font.pixelSize: 12; color: win.textPrimary }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Jellyfin.loadAlbums() }
                            }
                        }

                        // Horizontal Album Strip
                        ListView {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 162
                            orientation: ListView.Horizontal
                            clip: true
                            spacing: 10
                            model: Jellyfin.albums

                            delegate: Rectangle {
                                required property var modelData
                                width: 128; height: 158; radius: 12
                                color: jfAlbMa.containsMouse ? win.hoverBg : win.cardBg
                                border.width: 1; border.color: win.borderCol

                                ColumnLayout {
                                    anchors.fill: parent; anchors.margins: 8; spacing: 6
                                    Rectangle {
                                        Layout.fillWidth: true; Layout.preferredHeight: 102; radius: 8; color: win.inputBg; clip: true
                                        Image { anchors.fill: parent; source: modelData.artUrl || ""; fillMode: Image.PreserveAspectCrop; asynchronous: true }
                                    }
                                    Text { Layout.fillWidth: true; text: modelData.title; font.family: win.uiFont; font.pixelSize: 11; font.weight: Font.DemiBold; color: win.textPrimary; elide: Text.ElideRight }
                                    Text { Layout.fillWidth: true; text: modelData.artist || ""; font.family: win.uiFont; font.pixelSize: 10; color: win.textSecondary; elide: Text.ElideRight }
                                }

                                MouseArea {
                                    id: jfAlbMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: Jellyfin.loadAlbumTracks(modelData.id, modelData.title)
                                }
                            }
                        }

                        // Selected Album / Search Tracklist
                        RowLayout {
                            visible: Jellyfin.tracks.length > 0
                            Layout.fillWidth: true
                            Text { text: Jellyfin.activeAlbumTitle; font.family: win.uiFont; font.pixelSize: 14; font.weight: Font.DemiBold; color: win.textPrimary }
                            Item { Layout.fillWidth: true }
                            Rectangle {
                                Layout.preferredHeight: 28; Layout.preferredWidth: 92; radius: 8; color: win.accent
                                Text { anchors.centerIn: parent; text: "▶ Play All"; font.family: win.uiFont; font.pixelSize: 11; font.weight: Font.DemiBold; color: "#FFFFFF" }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Music.playTrackList(Jellyfin.tracks, 0) }
                            }
                        }

                        ListView {
                            id: jfTrackList
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            clip: true
                            spacing: 4
                            model: Jellyfin.tracks
                            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                            delegate: TrackRow {
                                required property int index
                                required property var modelData
                                width: jfTrackList.width
                                trackData: modelData
                                onPlayClicked: Music.playTrackList(Jellyfin.tracks, index)
                                onEnqueueClicked: Music.enqueueTrack(modelData)
                            }

                            Text {
                                visible: jfTrackList.count === 0
                                anchors.centerIn: parent
                                text: "Select an album above or search tracks"
                                font.family: win.uiFont; font.pixelSize: 12; color: win.textSecondary
                            }
                        }
                    }
                }

                // ================= VIEW D: NAVIDROME / SUBSONIC =================
                ColumnLayout {
                    visible: win.activeSection === "subsonic"
                    anchors.fill: parent
                    anchors.margins: 20
                    spacing: 14

                    RowLayout {
                        Layout.fillWidth: true
                        ColumnLayout {
                            spacing: 2
                            Text { text: "Navidrome / OpenSubsonic"; font.family: win.uiFont; font.pixelSize: 22; font.weight: Font.DemiBold; color: win.textPrimary }
                            Text { text: Subsonic.connected ? Subsonic.statusMessage : "Connect to Navidrome, Gonic, Airsonic, or any Subsonic-compatible server"; font.family: win.uiFont; font.pixelSize: 12; color: Subsonic.connected ? win.success : win.textSecondary }
                        }
                        Item { Layout.fillWidth: true }

                        Rectangle {
                            visible: Subsonic.connected
                            Layout.preferredHeight: 32; Layout.preferredWidth: 96; radius: 9
                            color: subDiscMa.containsMouse ? win.danger : win.cardBg
                            border.width: 1; border.color: subDiscMa.containsMouse ? win.danger : win.borderCol
                            Text { anchors.centerIn: parent; text: "Disconnect"; font.family: win.uiFont; font.pixelSize: 11; color: subDiscMa.containsMouse ? "#FFFFFF" : win.textPrimary }
                            MouseArea { id: subDiscMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Subsonic.disconnectServer() }
                        }
                    }

                    Rectangle {
                        visible: !Subsonic.connected
                        Layout.fillWidth: true
                        Layout.maximumWidth: 480
                        Layout.preferredHeight: subFormCol.implicitHeight + 36
                        radius: 18; color: win.cardBg; border.width: 1; border.color: win.borderCol

                        ColumnLayout {
                            id: subFormCol
                            anchors.left: parent.left; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                            anchors.margins: 20
                            spacing: 10

                            Text { text: "Sign in to Navidrome / Subsonic"; font.family: win.uiFont; font.pixelSize: 15; font.weight: Font.DemiBold; color: win.textPrimary }
                            StyledInput { id: subUrl; placeholder: "Server URL (e.g. http://192.168.1.50:4533)"; text: Subsonic.serverUrl }
                            StyledInput { id: subUser; placeholder: "Username"; text: Subsonic.username }
                            StyledInput { id: subPass; placeholder: "Password"; password: true; onSubmitted: Subsonic.connectServer(subUrl.text, subUser.text, subPass.text) }

                            Text { visible: Subsonic.statusMessage.length > 0; text: Subsonic.statusMessage; font.family: win.uiFont; font.pixelSize: 11; color: win.danger }

                            Rectangle {
                                Layout.fillWidth: true; Layout.preferredHeight: 38; radius: 10
                                color: subConnMa.containsMouse ? Qt.lighter(win.accent, 1.08) : win.accent
                                Text { anchors.centerIn: parent; text: Subsonic.busy ? "Connecting..." : "Connect Server"; font.family: win.uiFont; font.pixelSize: 13; font.weight: Font.DemiBold; color: "#FFFFFF" }
                                MouseArea { id: subConnMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Subsonic.connectServer(subUrl.text, subUser.text, subPass.text) }
                            }
                        }
                    }

                    ColumnLayout {
                        visible: Subsonic.connected
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: 12

                        RowLayout {
                            Layout.fillWidth: true; spacing: 8
                            StyledInput { id: subSearch; placeholder: "Search songs on Navidrome/Subsonic..."; onSubmitted: Subsonic.searchTracks(text) }
                            Rectangle {
                                Layout.preferredHeight: 36; Layout.preferredWidth: 84; radius: 10; color: win.accent
                                Text { anchors.centerIn: parent; text: "Search"; font.family: win.uiFont; font.pixelSize: 12; font.weight: Font.DemiBold; color: "#FFFFFF" }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Subsonic.searchTracks(subSearch.text) }
                            }
                        }

                        ListView {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 162
                            orientation: ListView.Horizontal
                            clip: true
                            spacing: 10
                            model: Subsonic.albums

                            delegate: Rectangle {
                                required property var modelData
                                width: 128; height: 158; radius: 12
                                color: sAlbMa.containsMouse ? win.hoverBg : win.cardBg
                                border.width: 1; border.color: win.borderCol

                                ColumnLayout {
                                    anchors.fill: parent; anchors.margins: 8; spacing: 6
                                    Rectangle {
                                        Layout.fillWidth: true; Layout.preferredHeight: 102; radius: 8; color: win.inputBg; clip: true
                                        Image { anchors.fill: parent; source: modelData.artUrl || ""; fillMode: Image.PreserveAspectCrop; asynchronous: true }
                                    }
                                    Text { Layout.fillWidth: true; text: modelData.title; font.family: win.uiFont; font.pixelSize: 11; font.weight: Font.DemiBold; color: win.textPrimary; elide: Text.ElideRight }
                                    Text { Layout.fillWidth: true; text: modelData.artist || ""; font.family: win.uiFont; font.pixelSize: 10; color: win.textSecondary; elide: Text.ElideRight }
                                }

                                MouseArea {
                                    id: sAlbMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: Subsonic.loadAlbumTracks(modelData.id, modelData.title)
                                }
                            }
                        }

                        ListView {
                            id: subTrackList
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            clip: true
                            spacing: 4
                            model: Subsonic.tracks
                            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                            delegate: TrackRow {
                                required property int index
                                required property var modelData
                                width: subTrackList.width
                                trackData: modelData
                                onPlayClicked: Music.playTrackList(Subsonic.tracks, index)
                                onEnqueueClicked: Music.enqueueTrack(modelData)
                            }
                        }
                    }
                }

                // ================= VIEW E: STREAMING SERVICES, SPOTIFY CONNECT & MPRIS2 =================
                Flickable {
                    visible: win.activeSection === "services"
                    anchors.fill: parent
                    anchors.margins: 20
                    contentHeight: svcCol.implicitHeight + 20
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    ColumnLayout {
                        id: svcCol
                        width: parent.width
                        spacing: 18

                        ColumnLayout {
                            spacing: 2
                            Text { text: "Streaming Services & Connect"; font.family: win.uiFont; font.pixelSize: 22; font.weight: Font.DemiBold; color: win.textPrimary }
                            Text { text: "Control Spotify Connect (librespot), live MPRIS2 media sessions, and DRM web players"; font.family: win.uiFont; font.pixelSize: 12; color: win.textSecondary }
                        }

                        // 1. Spotify Connect (librespot) Receiver Card
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: spotCol.implicitHeight + 32
                            radius: 16; color: win.cardBg; border.width: 1; border.color: Services.librespotRunning ? win.success : win.borderCol

                            ColumnLayout {
                                id: spotCol
                                anchors.left: parent.left; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                                anchors.margins: 18
                                spacing: 10

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 10

                                    Rectangle {
                                        Layout.preferredWidth: 34; Layout.preferredHeight: 34; radius: 17; color: "#1DB954"
                                        Text { anchors.centerIn: parent; text: "♫"; font.pixelSize: 16; color: "#FFFFFF" }
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true; spacing: 1
                                        Text { text: "Spotify Connect Receiver (librespot)"; font.family: win.uiFont; font.pixelSize: 14; font.weight: Font.DemiBold; color: win.textPrimary }
                                        Text {
                                            text: Services.hasLibrespot ? Services.librespotStatus : "Optional: install 'librespot' or 'spotifyd' (requires Spotify Premium) to cast directly to Qwarks"
                                            font.family: win.uiFont; font.pixelSize: 11
                                            color: Services.librespotRunning ? win.success : win.textSecondary
                                            wrapMode: Text.Wrap; Layout.fillWidth: true
                                        }
                                    }
                                }

                                RowLayout {
                                    Layout.fillWidth: true; spacing: 10
                                    StyledInput { id: spotNameInput; text: "Qwarks Music"; placeholder: "Spotify Connect Device Name" }

                                    Rectangle {
                                        Layout.preferredHeight: 36; Layout.preferredWidth: 136; radius: 10
                                        color: Services.librespotRunning ? win.danger : (Services.hasLibrespot ? "#1DB954" : win.hoverBg)
                                        Text {
                                            anchors.centerIn: parent
                                            text: Services.librespotRunning ? "Stop Receiver" : (Services.hasLibrespot ? "Start Connect" : "Not Installed")
                                            font.family: win.uiFont; font.pixelSize: 12; font.weight: Font.DemiBold
                                            color: (Services.hasLibrespot || Services.librespotRunning) ? "#FFFFFF" : win.textSecondary
                                        }
                                        MouseArea {
                                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                            onClicked: Services.librespotRunning ? Services.stopLibrespot() : Services.startLibrespot(spotNameInput.text, 320)
                                        }
                                    }
                                }
                            }
                        }

                        // 2. Active MPRIS2 Media Players (Spotify, Amazon Music / YouTube Music browser tabs, VLC, etc.)
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            RowLayout {
                                Layout.fillWidth: true
                                Text { text: "ACTIVE EXTERNAL PLAYERS (MPRIS2)"; font.family: win.uiFont; font.pixelSize: 10; font.weight: Font.DemiBold; font.letterSpacing: 0.8; color: win.textSecondary }
                                Item { Layout.fillWidth: true }
                                Text {
                                    text: "↻ Refresh"; font.family: win.uiFont; font.pixelSize: 11; color: win.accent
                                    MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor; onClicked: Services.refreshMpris() }
                                }
                            }

                            Repeater {
                                model: Services.mprisPlayers

                                delegate: Rectangle {
                                    required property var modelData
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 68
                                    radius: 14; color: win.cardBg; border.width: 1; border.color: win.borderCol

                                    RowLayout {
                                        anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 14; spacing: 12

                                        Rectangle {
                                            Layout.preferredWidth: 42; Layout.preferredHeight: 42; radius: 10; color: win.accentSoft; clip: true
                                            Image { id: mArt; anchors.fill: parent; source: modelData.artUrl || ""; fillMode: Image.PreserveAspectCrop; visible: status === Image.Ready }
                                            Text { visible: mArt.status !== Image.Ready; anchors.centerIn: parent; text: "♪"; font.pixelSize: 16; color: win.accent }
                                        }

                                        ColumnLayout {
                                            Layout.fillWidth: true; spacing: 2
                                            Text { Layout.fillWidth: true; text: modelData.title; font.family: win.uiFont; font.pixelSize: 13; font.weight: Font.DemiBold; color: win.textPrimary; elide: Text.ElideRight }
                                            Text { Layout.fillWidth: true; text: (modelData.artist ? (modelData.artist + " · ") : "") + modelData.identity + " (" + modelData.status + ")"; font.family: win.uiFont; font.pixelSize: 11; color: win.textSecondary; elide: Text.ElideRight }
                                        }

                                        RowLayout {
                                            spacing: 6
                                            Repeater {
                                                model: [
                                                    { glyph: "⏮", method: "Previous" },
                                                    { glyph: modelData.status === "Playing" ? "⏸" : "▶", method: "PlayPause" },
                                                    { glyph: "⏭", method: "Next" }
                                                ]
                                                delegate: Rectangle {
                                                    required property var modelData
                                                    readonly property string svc: parent.parent.parent.modelData.service
                                                    Layout.preferredWidth: 32; Layout.preferredHeight: 32; radius: 16
                                                    color: mBtnMa.containsMouse ? win.accentSoft : win.inputBg
                                                    border.width: 1; border.color: win.borderCol
                                                    Text { anchors.centerIn: parent; text: modelData.glyph; font.pixelSize: 13; color: win.textPrimary }
                                                    MouseArea { id: mBtnMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Services.mprisAction(svc, modelData.method) }
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            Rectangle {
                                visible: Services.mprisPlayers.length === 0
                                Layout.fillWidth: true; Layout.preferredHeight: 54; radius: 12
                                color: win.cardBg; border.width: 1; border.color: win.borderCol
                                Text { anchors.centerIn: parent; text: "No external media players active — play audio in Spotify or a browser tab to control it here"; font.family: win.uiFont; font.pixelSize: 12; color: win.textSecondary }
                            }
                        }

                        // 3. Commercial Web Players Quick Launch
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            Text { text: "WEB STREAMING PLAYERS (DRM SERVICES)"; font.family: win.uiFont; font.pixelSize: 10; font.weight: Font.DemiBold; font.letterSpacing: 0.8; color: win.textSecondary }

                            GridLayout {
                                Layout.fillWidth: true
                                columns: 3
                                rowSpacing: 10
                                columnSpacing: 10

                                Repeater {
                                    model: [
                                        { name: "Spotify Web",   color: "#1DB954", url: "https://open.spotify.com" },
                                        { name: "Amazon Music",  color: "#00A8E1", url: "https://music.amazon.com" },
                                        { name: "YouTube Music", color: "#FF0033", url: "https://music.youtube.com" },
                                        { name: "Apple Music",   color: "#FA243C", url: "https://music.apple.com" },
                                        { name: "SoundCloud",    color: "#FF5500", url: "https://soundcloud.com" },
                                        { name: "Bandcamp",      color: "#1DA0C3", url: "https://bandcamp.com" }
                                    ]

                                    delegate: Rectangle {
                                        required property var modelData
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 52
                                        radius: 13
                                        color: webMa.containsMouse ? win.hoverBg : win.cardBg
                                        border.width: 1; border.color: win.borderCol

                                        RowLayout {
                                            anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 14; spacing: 10
                                            Rectangle { Layout.preferredWidth: 10; Layout.preferredHeight: 10; radius: 5; color: modelData.color }
                                            Text { Layout.fillWidth: true; text: modelData.name; font.family: win.uiFont; font.pixelSize: 13; font.weight: Font.Medium; color: win.textPrimary }
                                            Text { text: "↗"; font.pixelSize: 13; color: win.textSecondary }
                                        }

                                        MouseArea { id: webMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Services.openWebService(modelData.url) }
                                    }
                                }
                            }
                        }
                    }
                }

                // ================= VIEW F: UP NEXT QUEUE =================
                ColumnLayout {
                    visible: win.activeSection === "queue"
                    anchors.fill: parent
                    anchors.margins: 20
                    spacing: 14

                    RowLayout {
                        Layout.fillWidth: true
                        Text { text: "Up Next Queue (" + Music.queue.length + ")"; font.family: win.uiFont; font.pixelSize: 22; font.weight: Font.DemiBold; color: win.textPrimary }
                        Item { Layout.fillWidth: true }
                        Rectangle {
                            visible: Music.queue.length > 0
                            Layout.preferredHeight: 32; Layout.preferredWidth: 96; radius: 9
                            color: clrQMa.containsMouse ? win.danger : win.cardBg
                            border.width: 1; border.color: clrQMa.containsMouse ? win.danger : win.borderCol
                            Text { anchors.centerIn: parent; text: "Clear Queue"; font.family: win.uiFont; font.pixelSize: 11; color: clrQMa.containsMouse ? "#FFFFFF" : win.textPrimary }
                            MouseArea { id: clrQMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Music.clearQueue() }
                        }
                    }

                    ListView {
                        id: queueList
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        spacing: 4
                        model: Music.queue
                        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                        delegate: Rectangle {
                            required property int index
                            required property var modelData
                            readonly property bool current: index === Music.queueIndex

                            width: queueList.width
                            height: 48
                            radius: 10
                            color: current ? win.accentSoft : (qRowMa.containsMouse ? win.hoverBg : "transparent")
                            border.width: current ? 1 : 0; border.color: win.accent

                            MouseArea { id: qRowMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Music.playQueueIndex(index) }

                            RowLayout {
                                anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 10; spacing: 10
                                Text { text: current ? "▶" : String(index + 1); font.family: win.uiFont; font.pixelSize: 11; color: current ? win.accent : win.textSecondary; Layout.preferredWidth: 20 }
                                ColumnLayout {
                                    Layout.fillWidth: true; spacing: 1
                                    Text { Layout.fillWidth: true; text: modelData.title || "Untitled"; font.family: win.uiFont; font.pixelSize: 13; font.weight: current ? Font.DemiBold : Font.Normal; color: current ? win.accent : win.textPrimary; elide: Text.ElideRight }
                                    Text { Layout.fillWidth: true; text: modelData.artist || ""; font.family: win.uiFont; font.pixelSize: 11; color: win.textSecondary; elide: Text.ElideRight }
                                }
                                Text {
                                    text: "✕"; font.pixelSize: 11; color: win.textSecondary
                                    MouseArea { anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor; onClicked: Music.removeFromQueue(index) }
                                }
                            }
                        }

                        Text { visible: queueList.count === 0; anchors.centerIn: parent; text: "Queue is empty — click any song or radio station to play"; font.family: win.uiFont; font.pixelSize: 13; color: win.textSecondary }
                    }
                }
            }
        }

        // 3. Persistent Bottom Now-Playing Transport Bar
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 82
            color: win.playerBarBg

            Rectangle { anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; height: 1; color: win.borderCol }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 16
                anchors.rightMargin: 16
                spacing: 18

                // Left: Current Track Info
                RowLayout {
                    Layout.preferredWidth: 260
                    spacing: 12

                    Rectangle {
                        Layout.preferredWidth: 50; Layout.preferredHeight: 50; radius: 12
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: "#38ACFF" }
                            GradientStop { position: 1.0; color: "#0073F0" }
                        }
                        clip: true

                        Image {
                            id: npArt
                            anchors.fill: parent
                            source: Music.currentTrack.artUrl || ""
                            fillMode: Image.PreserveAspectCrop
                            visible: status === Image.Ready
                        }
                        Text { visible: npArt.status !== Image.Ready; anchors.centerIn: parent; text: Music.isLiveStream ? "◉" : "♪"; font.pixelSize: 20; color: "#FFFFFF" }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true; spacing: 2
                        Text {
                            Layout.fillWidth: true
                            text: Music.currentTrack.title || "Not Playing"
                            font.family: win.uiFont; font.pixelSize: 13; font.weight: Font.DemiBold
                            color: win.textPrimary; elide: Text.ElideRight
                        }
                        Text {
                            Layout.fillWidth: true
                            text: Music.buffering ? "Buffering stream..." : (Music.currentTrack.artist || "Select a track or station")
                            font.family: win.uiFont; font.pixelSize: 11
                            color: Music.buffering ? win.accent : win.textSecondary; elide: Text.ElideRight
                        }
                    }
                }

                // Center: Playback Controls + Seek Slider
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4

                    RowLayout {
                        Layout.alignment: Qt.AlignHCenter
                        spacing: 14

                        // Shuffle
                        Rectangle {
                            Layout.preferredWidth: 30; Layout.preferredHeight: 30; radius: 15
                            color: Music.shuffle ? win.accentSoft : (shMa.containsMouse ? win.hoverBg : "transparent")
                            Text { anchors.centerIn: parent; text: "⇄"; font.pixelSize: 14; color: Music.shuffle ? win.accent : win.textSecondary }
                            MouseArea { id: shMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Music.shuffle = !Music.shuffle }
                        }

                        // Previous
                        Rectangle {
                            Layout.preferredWidth: 32; Layout.preferredHeight: 32; radius: 16
                            color: prvMa.containsMouse ? win.hoverBg : "transparent"
                            Text { anchors.centerIn: parent; text: "⏮"; font.pixelSize: 15; color: win.textPrimary }
                            MouseArea { id: prvMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Music.previous() }
                        }

                        // Prominent Cerulean Play / Pause
                        Rectangle {
                            Layout.preferredWidth: 42; Layout.preferredHeight: 42; radius: 21
                            color: ppMa.containsMouse ? Qt.lighter(win.accent, 1.08) : win.accent
                            scale: ppMa.pressed ? 0.93 : 1.0
                            Behavior on scale { NumberAnimation { duration: 90 } }

                            Text { anchors.centerIn: parent; text: Music.playing ? "⏸" : "▶"; font.pixelSize: 17; color: "#FFFFFF" }
                            MouseArea { id: ppMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Music.togglePlayPause() }
                        }

                        // Next
                        Rectangle {
                            Layout.preferredWidth: 32; Layout.preferredHeight: 32; radius: 16
                            color: nxtMa.containsMouse ? win.hoverBg : "transparent"
                            Text { anchors.centerIn: parent; text: "⏭"; font.pixelSize: 15; color: win.textPrimary }
                            MouseArea { id: nxtMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Music.next() }
                        }

                        // Repeat
                        Rectangle {
                            Layout.preferredWidth: 30; Layout.preferredHeight: 30; radius: 15
                            color: Music.repeatMode !== "off" ? win.accentSoft : (repMa.containsMouse ? win.hoverBg : "transparent")
                            Text {
                                anchors.centerIn: parent
                                text: Music.repeatMode === "one" ? "↻1" : "↻"
                                font.family: win.uiFont; font.pixelSize: 12; font.weight: Font.DemiBold
                                color: Music.repeatMode !== "off" ? win.accent : win.textSecondary
                            }
                            MouseArea { id: repMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Music.cycleRepeatMode() }
                        }
                    }

                    // Progress / Seek Bar
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Text { text: Music.positionText; font.family: win.uiFont; font.pixelSize: 10; color: win.textSecondary; Layout.preferredWidth: 38; horizontalAlignment: Text.AlignRight }

                        Slider {
                            id: seekSlider
                            Layout.fillWidth: true
                            from: 0
                            to: Math.max(1, Music.durationMs)
                            value: pressed ? value : Music.positionMs
                            enabled: !Music.isLiveStream && Music.durationMs > 0
                            onMoved: Music.seek(Math.round(value))

                            background: Rectangle {
                                x: seekSlider.leftPadding; y: seekSlider.topPadding + seekSlider.availableHeight / 2 - height / 2
                                width: seekSlider.availableWidth; height: 5; radius: 2.5; color: win.borderCol
                                Rectangle {
                                    width: Music.isLiveStream ? (Music.playing ? parent.width : 0) : (seekSlider.visualPosition * parent.width)
                                    height: parent.height; radius: 2.5
                                    color: Music.isLiveStream ? win.danger : win.accent
                                }
                            }

                            handle: Rectangle {
                                visible: !Music.isLiveStream && Music.durationMs > 0
                                x: seekSlider.leftPadding + seekSlider.visualPosition * (seekSlider.availableWidth - width)
                                y: seekSlider.topPadding + seekSlider.availableHeight / 2 - height / 2
                                width: 13; height: 13; radius: 6.5; color: "#FFFFFF"; border.width: 2; border.color: win.accent
                            }
                        }

                        Text {
                            text: Music.durationText
                            font.family: win.uiFont; font.pixelSize: 10
                            font.weight: Music.isLiveStream ? Font.Bold : Font.Normal
                            color: Music.isLiveStream ? win.danger : win.textSecondary
                            Layout.preferredWidth: 38
                        }
                    }
                }

                // Right: Volume Control
                RowLayout {
                    Layout.preferredWidth: 168
                    spacing: 8

                    Rectangle {
                        Layout.preferredWidth: 28; Layout.preferredHeight: 28; radius: 8
                        color: muteMa.containsMouse ? win.hoverBg : "transparent"

                        Text {
                            anchors.centerIn: parent
                            text: (Music.muted || Music.volume === 0) ? "✕" : (Music.volume > 50 ? ")))" : "))")
                            font.family: win.uiFont; font.pixelSize: 11; font.weight: Font.Bold
                            color: (Music.muted || Music.volume === 0) ? win.danger : win.textPrimary
                        }

                        MouseArea { id: muteMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Music.muted = !Music.muted }
                    }

                    Slider {
                        id: volSlider
                        Layout.fillWidth: true
                        from: 0; to: 100
                        value: Music.volume
                        onMoved: Music.volume = Math.round(value)

                        background: Rectangle {
                            x: volSlider.leftPadding; y: volSlider.topPadding + volSlider.availableHeight / 2 - height / 2
                            width: volSlider.availableWidth; height: 5; radius: 2.5; color: win.borderCol
                            Rectangle {
                                width: volSlider.visualPosition * parent.width
                                height: parent.height; radius: 2.5
                                color: Music.muted ? win.textSecondary : win.accent
                            }
                        }

                        handle: Rectangle {
                            x: volSlider.leftPadding + volSlider.visualPosition * (volSlider.availableWidth - width)
                            y: volSlider.topPadding + volSlider.availableHeight / 2 - height / 2
                            width: 13; height: 13; radius: 6.5; color: "#FFFFFF"; border.width: 2; border.color: win.accent
                        }
                    }

                    Text {
                        text: Music.muted ? "0%" : (Music.volume + "%")
                        font.family: win.uiFont; font.pixelSize: 10; color: win.textSecondary
                        Layout.preferredWidth: 28
                    }
                }
            }
        }
    }

    // Safe Built-In Music Folder Picker
    MusicFolderPicker {
        id: folderPicker
        darkMode: win.darkMode
        onFolderSelected: function(dirPath) { Music.addLibraryFolder(dirPath) }
    }

    // Bottom Toast Pill
    Rectangle {
        visible: win.toastMessage.length > 0
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 96
        height: 34
        width: tLbl.implicitWidth + 28
        radius: 17
        color: win.toastError ? win.danger : (win.darkMode ? "#E61E2940" : "#E6141B29")
        z: 98

        Text { id: tLbl; anchors.centerIn: parent; text: win.toastMessage; font.family: win.uiFont; font.pixelSize: 12; font.weight: Font.Medium; color: "#FFFFFF" }
    }

    // Shortcuts
    Shortcut { sequences: ["Ctrl+P", "Media Toggle Play Pause"]; onActivated: Music.togglePlayPause() }
    Shortcut { sequence: "Ctrl+Right"; onActivated: Music.next() }
    Shortcut { sequence: "Ctrl+Left"; onActivated: Music.previous() }
    Shortcut { sequence: "Ctrl+M"; onActivated: Music.muted = !Music.muted }
    Shortcut { sequence: "Ctrl+Q"; onActivated: Qt.quit() }
}
