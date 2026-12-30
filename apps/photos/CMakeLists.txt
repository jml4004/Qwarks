cmake_minimum_required(VERSION 3.22)

project(qwarks-photos VERSION 0.1.0 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)

find_package(Qt6 REQUIRED COMPONENTS Core Gui Qml Quick QuickControls2 Svg)

qt_standard_project_setup(REQUIRES 6.5)
if(POLICY QTP0004)
    qt_policy(SET QTP0004 NEW)
endif()

qt_add_executable(qwarks-photos
    src/main.cpp
    src/PhotoDocument.h
    src/PhotoDocument.cpp
)

qt_add_qml_module(qwarks-photos
    URI Qwarks.Photos
    VERSION 1.0
    QML_FILES
        qml/Main.qml
        qml/PhotoFilePicker.qml
)

target_link_libraries(qwarks-photos PRIVATE
    Qt6::Core
    Qt6::Gui
    Qt6::Qml
    Qt6::Quick
    Qt6::QuickControls2
    Qt6::Svg
)

include(GNUInstallDirs)

install(TARGETS qwarks-photos
    RUNTIME DESTINATION ${CMAKE_INSTALL_BINDIR}
)

install(FILES data/qwarks-photos.desktop
    DESTINATION ${CMAKE_INSTALL_DATADIR}/applications
)
