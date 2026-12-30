import QtQuick

QtObject {
    id: root

    property bool darkMode: false

    // Deepin signature cerulean blue accent
    readonly property color accent: darkMode ? "#2697FF" : "#0081FF"
    readonly property color accentSoft: darkMode ? "#402697FF" : "#260081FF"
    readonly property color danger: "#F04E4E"

    // Translucent frosted glass palette paired with live Kawase/MultiEffect backdrop blur
    readonly property color glassSurface: darkMode ? "#7A121826" : "#7DF4F8FF"
    readonly property color glassWindow: darkMode ? "#85131A29" : "#88F7FAFF"
    readonly property color glassCard: darkMode ? "#5E232D42" : "#6BFFFFFF"
    readonly property color glassHover: darkMode ? "#38FFFFFF" : "#24000000"
    readonly property color glassBorder: darkMode ? "#40FFFFFF" : "#B8FFFFFF"
    readonly property color glassDivider: darkMode ? "#28FFFFFF" : "#1F000000"

    // Typography
    readonly property color textPrimary: darkMode ? "#F4F7FC" : "#141B29"
    readonly property color textSecondary: darkMode ? "#B0BCD0" : "#445066"
    readonly property color textOnAccent: "#FFFFFF"

    // Deepin-inspired generous geometry
    readonly property int radiusDock: 24
    readonly property int radiusPanel: 22
    readonly property int radiusCard: 14
    readonly property int radiusPill: 999
    readonly property string fontFamily: "Inter"
}
