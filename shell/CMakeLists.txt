cmake_minimum_required(VERSION 3.22)

project(qwarks-shell VERSION 0.1.0 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)

find_package(Qt6 REQUIRED COMPONENTS Core DBus Gui Qml Quick QuickControls2 Svg)
find_package(LayerShellQt QUIET)

qt_standard_project_setup(REQUIRES 6.5)
if(POLICY QTP0004)
    qt_policy(SET QTP0004 NEW)
endif()

qt_add_executable(qwarks-shell
    src/main.cpp
    src/AppModel.h
    src/AppModel.cpp
    src/SystemBackend.h
    src/SystemBackend.cpp
    src/ThemeIconProvider.h
    src/ThemeIconProvider.cpp
    src/LayerHelper.h
    src/LayerHelper.cpp
    src/LoginPreviewContext.h
    src/LoginPreviewContext.cpp
    src/NotificationManager.h
    src/NotificationManager.cpp
    src/OsdManager.h
    src/OsdManager.cpp
)

qt_add_qml_module(qwarks-shell
    URI Qwarks.Shell
    VERSION 1.0
    QML_FILES
        qml/PreviewMain.qml
        qml/LoginPreviewMain.qml
        qml/LiveMain.qml
        qml/Theme.qml
        qml/Dock.qml
        qml/Launcher.qml
        qml/ControlCenter.qml
        qml/NotificationStack.qml
        qml/OsdPopup.qml
        qml/components/GlassPanel.qml
        qml/components/QuickToggleTile.qml
        qml/components/GlassSlider.qml
    RESOURCES
        resources/wallpaper.svg
        sddm-theme/Main.qml
)

target_link_libraries(qwarks-shell PRIVATE
    Qt6::Core
    Qt6::DBus
    Qt6::Gui
    Qt6::Qml
    Qt6::Quick
    Qt6::QuickControls2
    Qt6::Svg
)

if(LayerShellQt_FOUND)
    message(STATUS "LayerShellQt found: enabling native Wayland wlr-layer-shell support")
    target_link_libraries(qwarks-shell PRIVATE LayerShellQt::Interface)
    target_compile_definitions(qwarks-shell PRIVATE HAVE_LAYERSHELL_QT=1)
else()
    message(WARNING "LayerShellQt not found: building with preview/windowed mode only")
endif()

include(GNUInstallDirs)

install(TARGETS qwarks-shell
    RUNTIME DESTINATION ${CMAKE_INSTALL_BINDIR}
)

install(PROGRAMS session/qwarks-session
    DESTINATION ${CMAKE_INSTALL_BINDIR}
)

install(FILES session/qwarks-wayland.desktop
    DESTINATION ${CMAKE_INSTALL_DATADIR}/wayland-sessions
)

install(FILES session/wayfire.ini
    DESTINATION ${CMAKE_INSTALL_DATADIR}/qwarks
)

install(FILES
    resources/wallpaper.svg
    resources/wallpaper.png
    DESTINATION ${CMAKE_INSTALL_DATADIR}/backgrounds/qwarks
)

install(FILES
    sddm-theme/Main.qml
    sddm-theme/metadata.desktop
    sddm-theme/theme.conf
    DESTINATION ${CMAKE_INSTALL_DATADIR}/sddm/themes/qwarks
)
