cmake_minimum_required(VERSION 3.22)

project(qwarks-music VERSION 0.1.0 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)

find_package(Qt6 REQUIRED COMPONENTS Core DBus Gui Multimedia Network Qml Quick QuickControls2)

qt_standard_project_setup(REQUIRES 6.5)
if(POLICY QTP0004)
    qt_policy(SET QTP0004 NEW)
endif()

qt_add_executable(qwarks-music
    src/main.cpp
    src/MusicEngine.h
    src/MusicEngine.cpp
    src/MediaServerClients.h
    src/MediaServerClients.cpp
    src/ExternalServices.h
    src/ExternalServices.cpp
)

qt_add_qml_module(qwarks-music
    URI Qwarks.Music
    VERSION 1.0
    QML_FILES
        qml/Main.qml
        qml/MusicFolderPicker.qml
)

target_link_libraries(qwarks-music PRIVATE
    Qt6::Core
    Qt6::DBus
    Qt6::Gui
    Qt6::Multimedia
    Qt6::Network
    Qt6::Qml
    Qt6::Quick
    Qt6::QuickControls2
)

include(GNUInstallDirs)

install(TARGETS qwarks-music
    RUNTIME DESTINATION ${CMAKE_INSTALL_BINDIR}
)

install(FILES data/qwarks-music.desktop
    DESTINATION ${CMAKE_INSTALL_DATADIR}/applications
)
