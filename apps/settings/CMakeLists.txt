cmake_minimum_required(VERSION 3.22)

project(qwarks-settings VERSION 0.1.0 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)

find_package(Qt6 REQUIRED COMPONENTS Core Gui Network Qml Quick QuickControls2)

qt_standard_project_setup(REQUIRES 6.5)
if(POLICY QTP0004)
    qt_policy(SET QTP0004 NEW)
endif()

qt_add_executable(qwarks-settings
    src/main.cpp
    src/SettingsBackend.h
    src/SettingsBackend.cpp
)

qt_add_qml_module(qwarks-settings
    URI Qwarks.Settings
    VERSION 1.0
    QML_FILES
        qml/Main.qml
)

target_link_libraries(qwarks-settings PRIVATE
    Qt6::Core
    Qt6::Gui
    Qt6::Network
    Qt6::Qml
    Qt6::Quick
    Qt6::QuickControls2
)

include(GNUInstallDirs)

install(TARGETS qwarks-settings
    RUNTIME DESTINATION ${CMAKE_INSTALL_BINDIR}
)

install(FILES data/qwarks-settings.desktop
    DESTINATION ${CMAKE_INSTALL_DATADIR}/applications
)
