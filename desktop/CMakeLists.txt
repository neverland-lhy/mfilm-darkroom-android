cmake_minimum_required(VERSION 3.22)
project(mfilm-darkroom-desktop LANGUAGES C CXX)

set(CMAKE_C_STANDARD 99)
set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)

find_package(Qt6 6.5 REQUIRED COMPONENTS Core Gui Widgets Quick Qml Concurrent)
if(WIN32)
    find_package(Qt6 6.5 REQUIRED COMPONENTS WebEngineWidgets)
else()
    find_package(Qt6 6.5 COMPONENTS WebEngineWidgets QUIET)
endif()
if(WIN32 AND NOT Qt6WebEngineWidgets_FOUND)
    message(FATAL_ERROR "Qt WebEngineWidgets was not found; install the qtwebengine and qtwebchannel modules")
endif()
qt_standard_project_setup(REQUIRES 6.5)

file(STRINGS "${CMAKE_CURRENT_SOURCE_DIR}/../VERSION" MFILM_VERSION LIMIT_COUNT 1)
string(STRIP "${MFILM_VERSION}" MFILM_VERSION)

set(MFILM_ENGINE_DIR "${CMAKE_CURRENT_SOURCE_DIR}/../android/app/src/main/cpp/mfilm")
set(MFILM_ASSETS_DIR "${CMAKE_CURRENT_SOURCE_DIR}/../android/app/src/main/assets/mfilm")

add_library(mfilm_engine STATIC
    src/port_desktop.c
    ${MFILM_ENGINE_DIR}/fos_dev.c
    ${MFILM_ENGINE_DIR}/fos_print.c
    ${MFILM_ENGINE_DIR}/fos_looks.c
    ${MFILM_ENGINE_DIR}/fos_film.c
    ${MFILM_ENGINE_DIR}/fos_gfx.c
    ${MFILM_ENGINE_DIR}/fos_jpeg.c
    ${MFILM_ENGINE_DIR}/fos_png.c
)
target_include_directories(mfilm_engine PUBLIC "${MFILM_ENGINE_DIR}")
if(MSVC)
    target_compile_options(mfilm_engine PRIVATE "/FI${MFILM_ENGINE_DIR}/fos_msvc.h")
endif()
if(MSVC)
    target_compile_options(mfilm_engine PRIVATE /O2 /W3)
else()
    target_compile_options(mfilm_engine PRIVATE -O3 -Wall -Wno-unused-parameter)
endif()
option(MFILM_SMP "Finish a big print's rows on several cores" ON)
if(MSVC)
    # fos_dev.c's SMP path is pthreads; the MSVC build uses the single-row path.
    set(MFILM_SMP OFF CACHE BOOL "" FORCE)
endif()
target_compile_definitions(mfilm_engine PRIVATE
    MFILM_VERSION="${MFILM_VERSION}"
)
if(MFILM_SMP)
    target_compile_definitions(mfilm_engine PRIVATE MFILM_SMP=1)
endif()

find_package(Threads REQUIRED)
find_package(ZLIB REQUIRED)
target_link_libraries(mfilm_engine PUBLIC Threads::Threads)
if(UNIX AND NOT APPLE)
    target_link_libraries(mfilm_engine PUBLIC m)
endif()


# ---------------------------------------------------------------- spectral
# SpektraLab's engine, linked in (personal build). Point SPEKTRALAB_ROOT at a
# checkout whose engine/ has been configured once; the host helper sources
# supply the LibRaw decode and the sRGB output transform.
set(SPEKTRALAB_ROOT "${CMAKE_CURRENT_SOURCE_DIR}/../spektralab" CACHE PATH "SpektraLab source checkout")
set(HAVE_SPECTRAL OFF)
if(EXISTS "${SPEKTRALAB_ROOT}/engine/CMakeLists.txt")
    set(HAVE_SPECTRAL ON)
    set(SPEKTRALAB_DEPS_DIR "${SPEKTRALAB_ROOT}/build/deps" CACHE PATH "" FORCE)
    if(NOT DEFINED SPEKTRALAB_INPUT_CODEC_PREFIX)
        if(MSVC)
            set(SPEKTRALAB_INPUT_CODEC_PREFIX "${SPEKTRALAB_ROOT}/build/deps/input-codecs/install" CACHE PATH "")
        else()
            set(SPEKTRALAB_INPUT_CODEC_PREFIX "${SPEKTRALAB_ROOT}/build/deps/input-codecs/install-linux" CACHE PATH "")
        endif()
    endif()
    set(SPEKTRALAB_BUILD_NATIVE_RAW ON CACHE BOOL "" FORCE)
    set(SPEKTRALAB_BUILD_HOST OFF CACHE BOOL "" FORCE)
    set(SPEKTRALAB_BUILD_DESKTOP OFF CACHE BOOL "" FORCE)
    set(SPEKTRALAB_REQUIRE_VULKAN ON CACHE BOOL "" FORCE)
    if(MSVC)
        set(SPEKTRALAB_STATIC_RUNTIME OFF CACHE BOOL "" FORCE)
    else()
        set(SPEKTRALAB_STATIC_RUNTIME ON CACHE BOOL "" FORCE)
    endif()
    set(BUILD_TESTING OFF CACHE BOOL "" FORCE)
    add_subdirectory("${SPEKTRALAB_ROOT}/engine" "${CMAKE_BINARY_DIR}/spektralab-engine")
    include("${SPEKTRALAB_ROOT}/engine/cmake/Codecs.cmake")
    include("${SPEKTRALAB_ROOT}/engine/cmake/InputCodecs.cmake")

    add_library(mfilm_spectral STATIC
        src/spectral.cpp
        "${SPEKTRALAB_ROOT}/engine/host/image_io.cpp"
        "${SPEKTRALAB_ROOT}/engine/host/output.cpp"
        "${SPEKTRALAB_ROOT}/engine/host/output_codecs.cpp"
        "${SPEKTRALAB_ROOT}/engine/host/white_balance.cpp"
        "${SPEKTRALAB_ROOT}/engine/host/tiff_ifd.cpp"
        "${SPEKTRALAB_ROOT}/engine/host/platform.cpp"
        "${SPEKTRALAB_ROOT}/engine/host/stb_impl.cpp"
        "${SPEKTRALAB_ROOT}/engine/host/input_formats.cpp"
        "${SPEKTRALAB_ROOT}/engine/host/lens_stub.cpp"
    )
    target_compile_features(mfilm_spectral PUBLIC cxx_std_20)
    target_include_directories(mfilm_spectral PUBLIC
        src
        "${SPEKTRALAB_ROOT}/engine/host"
        "${SPEKTRALAB_ROOT}/engine/src"
        "${SPEKTRALAB_ROOT}/engine/include"
        "${SPEKTRALAB_ROOT}/engine/third_party/stb"
    )
    target_link_libraries(mfilm_spectral PUBLIC
        spk_image_io spk_input_codecs spk_codec_jpeg spk_codec_png
        spektralab_engine spektralab_core spk_libraw
        Qt6::Core Qt6::Gui
    )
    if(WIN32)
        target_link_libraries(mfilm_spectral PUBLIC propsys ole32 shell32)
    endif()
    target_compile_definitions(mfilm_spectral PUBLIC MFILM_SPECTRAL=1)
endif()

if(HAVE_SPECTRAL AND WIN32)
    # The spectral codecs already build zlib-ng; linking vcpkg's zlib as well
    # duplicates deflate/inflate in the final executable.
    target_link_libraries(mfilm_engine PUBLIC spk_codec_zlib)
else()
    target_link_libraries(mfilm_engine PUBLIC ZLIB::ZLIB)
endif()

qt_add_executable(mfilm-darkroom
    src/main.cpp
    src/engine.cpp
    src/engine.h
    src/spectral.h
)
target_include_directories(mfilm-darkroom PRIVATE src)
target_compile_definitions(mfilm-darkroom PRIVATE MFILM_VERSION="${MFILM_VERSION}")
target_link_libraries(mfilm-darkroom PRIVATE
    mfilm_engine
    Qt6::Core Qt6::Gui Qt6::Qml Qt6::Quick Qt6::Concurrent
)
if(HAVE_SPECTRAL)
    target_link_libraries(mfilm-darkroom PRIVATE mfilm_spectral)
endif()

set_source_files_properties(qml/Theme.qml PROPERTIES QT_QML_SINGLETON_TYPE TRUE)

qt_add_qml_module(mfilm-darkroom
    URI Mfilm
    VERSION 1.0
    QML_FILES
        qml/Main.qml
        qml/Canister.qml
        qml/Shelf.qml
        qml/MfilmSlider.qml
        qml/MfilmButton.qml
        qml/Histogram.qml
        qml/MfilmSwitch.qml
        qml/MfilmComboBox.qml
        qml/DevelopSheet.qml
        qml/Theme.qml
        qml/Thumb.qml
        qml/FilmStrip.qml
        qml/RollCard.qml
        qml/Sidebar.qml
        qml/DarkroomsTopBar.qml
        qml/DevelopDrawer.qml
        qml/DevelopingView.qml
        qml/LightsOnView.qml
        qml/Icon.qml
)

# FOSFILMS.BIN and the LOOKnn.LUT tables, as the Android assets lay them out.
add_custom_command(TARGET mfilm-darkroom POST_BUILD
    COMMAND ${CMAKE_COMMAND} -E copy_directory
        "${MFILM_ASSETS_DIR}" "$<TARGET_FILE_DIR:mfilm-darkroom>/mfilm"
    COMMAND ${CMAKE_COMMAND} -E copy_directory
        "${CMAKE_CURRENT_SOURCE_DIR}/assets" "$<TARGET_FILE_DIR:mfilm-darkroom>/assets"
    COMMENT "Copying the film shelf and colour tables"
)

if(HAVE_SPECTRAL)
    add_dependencies(mfilm-darkroom spektralab_vulkan_resources)
    add_custom_command(TARGET mfilm-darkroom POST_BUILD
        COMMAND ${CMAKE_COMMAND} -E copy_directory
            "${CMAKE_BINARY_DIR}/spektralab-engine/resources"
            "$<TARGET_FILE_DIR:mfilm-darkroom>/spectral"
        COMMENT "Copying the spectral engine resources"
    )
endif()

install(TARGETS mfilm-darkroom RUNTIME DESTINATION bin)
install(DIRECTORY "${MFILM_ASSETS_DIR}/" DESTINATION share/mfilm-darkroom/mfilm)

# The original Darkrooms web UI, in a Qt WebEngine window, with a local
# Python API adapter that calls the M-Film / SpektraLab engine.
if(Qt6WebEngineWidgets_FOUND)
    qt_add_executable(mfilm-darkrooms src/webview.cpp)
    target_link_libraries(mfilm-darkrooms PRIVATE Qt6::Widgets Qt6::WebEngineWidgets)
    add_custom_command(TARGET mfilm-darkrooms POST_BUILD
        COMMAND ${CMAKE_COMMAND} -E copy_directory
            "${CMAKE_CURRENT_SOURCE_DIR}/webui" "$<TARGET_FILE_DIR:mfilm-darkrooms>/webui"
        COMMAND ${CMAKE_COMMAND} -E copy_if_different
            "${CMAKE_CURRENT_SOURCE_DIR}/webui_server.py" "$<TARGET_FILE_DIR:mfilm-darkrooms>/webui_server.py"
        COMMENT "Copying the Darkrooms web UI"
    )
    install(TARGETS mfilm-darkrooms RUNTIME DESTINATION bin)
    install(DIRECTORY "${CMAKE_CURRENT_SOURCE_DIR}/webui/" DESTINATION share/mfilm-darkroom/webui)
    install(PROGRAMS "${CMAKE_CURRENT_SOURCE_DIR}/webui_server.py" DESTINATION share/mfilm-darkroom)
endif()
