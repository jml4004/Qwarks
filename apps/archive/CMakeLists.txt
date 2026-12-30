cmake_minimum_required(VERSION 3.21)
project(qwarks-archive VERSION 0.1.0 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)

find_package(Qt6 REQUIRED COMPONENTS
    Core
    Gui
    Qml
    Quick
    QuickControls2
)

qt_standard_project_setup(REQUIRES 6.5)

qt_add_executable(qwarks-archive
    src/main.cpp
    src/ArchiveBackend.h
    src/ArchiveBackend.cpp
)

qt_add_qml_module(qwarks-archive
    URI QwarksArchive
    VERSION 1.0
    QML_FILES
        qml/Main.qml
        qml/ArchiveFilePicker.qml
)

target_link_libraries(qwarks-archive PRIVATE
    Qt6::Core
    Qt6::Gui
    Qt6::Qml
    Qt6::Quick
    Qt6::QuickControls2
)

install(TARGETS qwarks-archive RUNTIME DESTINATION bin)
install(FILES data/qwarks-archive.desktop DESTINATION share/applications)
