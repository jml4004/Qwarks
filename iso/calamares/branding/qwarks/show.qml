import QtQuick 2.0;
import calamares.slideshow 1.0;

Presentation {
    id: presentation
    Timer {
        interval: 8000
        running: true
        repeat: true
        onTriggered: presentation.goToNextSlide()
    }

    Slide {
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0.0; color: "#0B193B" }
                GradientStop { position: 1.0; color: "#1B4B8F" }
            }
            Column {
                anchors.centerIn: parent
                spacing: 14
                Image {
                    anchors.horizontalCenter: parent.horizontalCenter
                    source: "logo.png"
                    width: 112; height: 112
                    fillMode: Image.PreserveAspectFit
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "Welcome to Qwarks 0.1.2 (Charm)"
                    color: "#FFFFFF"
                    font.pixelSize: 24
                    font.bold: true
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "Lightweight Wayland desktop with 15 native Qt 6 apps and Horizon Mail."
                    color: "#D8E8FF"
                    font.pixelSize: 14
                }
            }
        }
    }

    Slide {
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0.0; color: "#0D1B3E" }
                GradientStop { position: 1.0; color: "#0D5C75" }
            }
            Column {
                anchors.centerIn: parent
                spacing: 12
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "Effortless Updates via Qwarks Software Center"
                    color: "#FFFFFF"
                    font.pixelSize: 22
                    font.bold: true
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "Automatic updates directly from the signed Qwarks repository — no reinstalling."
                    color: "#D8E8FF"
                    font.pixelSize: 14
                }
            }
        }
    }
}
