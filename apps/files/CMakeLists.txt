cmake_minimum_required(VERSION 3.22)

project(qwarks-files VERSION 0.1.0 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)

find_package(Qt6 REQUIRED COMPONENTS Core Gui Qml Quick QuickControls2 Svg)

qt_standard_project_setup(REQUIRES 6.5)
if(POLICY QTP0004)
    qt_policy(SET QTP0004 NEW)
endif()

qt_add_executable(qwarks-files
    src/main.cpp
    src/FileSystemModel.h
    src/FileSystemModel.cpp
    src/FileIconProvider.h
    src/FileIconProvider.cpp
)

qt_add_qml_module(qwarks-files
    URI Qwarks.Files
    VERSION 1.0
    QML_FILES
        qml/Main.qml
        qml/Theme.qml
        qml/Sidebar.qml
        qml/InspectorPane.qml
)

target_link_libraries(qwarks-files PRIVATE
    Qt6::Core
    Qt6::Gui
    Qt6::Qml
    Qt6::Quick
    Qt6::QuickControls2
    Qt6::Svg
)

include(GNUInstallDirs)

install(TARGETS qwarks-files
    RUNTIME DESTINATION ${CMAKE_INSTALL_BINDIR}
)

install(FILES data/qwarks-files.desktop
    DESTINATION ${CMAKE_INSTALL_DATADIR}/applications
)
