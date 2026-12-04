cmake_minimum_required(VERSION 3.21)
project(FlipperZeroEmuWindows VERSION 0.1.1 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)
set(CMAKE_AUTORCC ON)
find_package(Qt6 6.4 REQUIRED COMPONENTS Widgets)
if(WIN32)
    enable_language(RC)
    set(FZEMU_ICON_PATH "${CMAKE_CURRENT_SOURCE_DIR}/assets/icons/FlipperZeroEmu.ico")
    configure_file(windows/qt_launcher/app.rc.in
                   "${CMAKE_CURRENT_BINARY_DIR}/FlipperZeroEmu.rc" @ONLY)
endif()

qt_add_executable(FlipperZeroEmu WIN32
    windows/qt_launcher/main.cpp
    windows/qt_launcher/mainwindow.cpp
    windows/qt_launcher/mainwindow.h
    assets/firmware.qrc
)
if(WIN32)
    target_sources(FlipperZeroEmu PRIVATE "${CMAKE_CURRENT_BINARY_DIR}/FlipperZeroEmu.rc")
endif()
target_link_libraries(FlipperZeroEmu PRIVATE Qt6::Widgets)
target_compile_definitions(FlipperZeroEmu PRIVATE FZEMU_ROOT_DIR="${CMAKE_CURRENT_SOURCE_DIR}")
