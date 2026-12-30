import QtQuick

QtObject {
    id: root

    property bool darkMode: false

    // Deepin-inspired Qwarks palette
    readonly property color accent: darkMode ? "#2697FF" : "#0081FF"
    readonly property color accentSoft: darkMode ? "#362697FF" : "#1F0081FF"
    readonly property color accentSelected: darkMode ? "#4D2697FF" : "#2E0081FF"
    readonly property color danger: "#F04E4E"

    readonly property color windowBg: darkMode ? "#111726" : "#F5F7FB"
    readonly property color sidebarBg: darkMode ? "#161E31" : "#EBF0F8"
    readonly property color surfaceCard: darkMode ? "#1C263D" : "#FFFFFF"
    readonly property color surfaceElevated: darkMode ? "#222E48" : "#F9FBFF"
    readonly property color hoverBg: darkMode ? "#24FFFFFF" : "#120F172A"
    readonly property color border: darkMode ? "#26FFFFFF" : "#180F172A"
    readonly property color divider: darkMode ? "#1EFFFFFF" : "#120F172A"

    readonly property color textPrimary: darkMode ? "#F4F7FC" : "#141B29"
    readonly property color textSecondary: darkMode ? "#9BA8BE" : "#56637A"

    readonly property int radiusCard: 14
    readonly property int radiusPill: 18
    readonly property string fontFamily: "Inter"
}
