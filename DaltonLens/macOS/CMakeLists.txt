set(MACOS_CMAKE_SOURCES
    main.mm
)

# Create the .app bundle
add_executable(DaltonLens MACOSX_BUNDLE ${MACOS_CMAKE_SOURCES})

# Link to daltonGUI (which includes all the core functionality)
target_link_libraries(DaltonLens
    daltonGUI
    "-framework Cocoa"
    "-framework ServiceManagement"
)

# Enable ARC for Objective-C++
target_compile_options(DaltonLens PRIVATE -fobjc-arc)

# Configure Info.plist
set_target_properties(DaltonLens PROPERTIES
    MACOSX_BUNDLE_INFO_PLIST ${CMAKE_CURRENT_SOURCE_DIR}/Info.plist.in
    MACOSX_BUNDLE_BUNDLE_NAME "DaltonLens"
    MACOSX_BUNDLE_BUNDLE_VERSION "${PROJECT_VERSION_COMMIT}"
    MACOSX_BUNDLE_SHORT_VERSION_STRING "${PROJECT_VERSION}"
    MACOSX_BUNDLE_GUI_IDENTIFIER "org.daltonlens.DaltonLens"
    MACOSX_BUNDLE_ICON_FILE "DaltonLens"
)

# Copy icon to Resources
set(ICON_SOURCE "${CMAKE_CURRENT_SOURCE_DIR}/DaltonLens.icns")
if(EXISTS ${ICON_SOURCE})
    set_source_files_properties(${ICON_SOURCE} PROPERTIES
        MACOSX_PACKAGE_LOCATION "Resources"
    )
    target_sources(DaltonLens PRIVATE ${ICON_SOURCE})
endif()

# Copy menu bar icon as a resource
set(MENUBAR_ICON "${CMAKE_CURRENT_SOURCE_DIR}/DaltonLensIcon_32x32.png")
if(EXISTS ${MENUBAR_ICON})
    add_custom_command(TARGET DaltonLens POST_BUILD
        COMMAND ${CMAKE_COMMAND} -E make_directory "$<TARGET_BUNDLE_CONTENT_DIR:DaltonLens>/Resources"
        COMMAND ${CMAKE_COMMAND} -E copy "${MENUBAR_ICON}" "$<TARGET_BUNDLE_CONTENT_DIR:DaltonLens>/Resources/DaltonLensIcon_32x32.png"
        COMMENT "Copying menu bar icon"
    )
endif()

# The app is only signed after linking, so link again when something else changes in the
# bundle. Info.plist includes the commit, like DaltonGeneratedConfig.h.
set_property(TARGET DaltonLens APPEND PROPERTY LINK_DEPENDS
    ${CMAKE_CURRENT_SOURCE_DIR}/Info.plist.in
    ${PROJECT_BINARY_DIR}/DaltonGeneratedConfig.h
    ${ICON_SOURCE}
    ${MENUBAR_ICON}
)

# Sign the bundle. This has to remain the last POST_BUILD step since it seals the resources.
# macOS ties the Screen Recording permission to the signature. With an ad-hoc one ("-")
# every rebuild looks like a new app and loses the permission, so use a development
# certificate when there is one.
if(NOT DEFINED CACHE{DALTONLENS_CODESIGN_IDENTITY})
    execute_process(COMMAND security find-identity -v -p codesigning
        OUTPUT_VARIABLE CODESIGN_IDENTITIES
        ERROR_QUIET)
    if(CODESIGN_IDENTITIES MATCHES "([0-9A-F]+) \"Apple Development:")
        set(DEFAULT_CODESIGN_IDENTITY "${CMAKE_MATCH_1}")
    else()
        set(DEFAULT_CODESIGN_IDENTITY "-")
    endif()
    set(DALTONLENS_CODESIGN_IDENTITY "${DEFAULT_CODESIGN_IDENTITY}" CACHE STRING
        "Identity used to sign DaltonLens.app, - for an ad-hoc signature")
endif()
message(STATUS "DaltonLens.app signing identity: ${DALTONLENS_CODESIGN_IDENTITY}")
# The hardened runtime prevents other programs from loading code into the app, and thus from
# using its Screen Recording permission. It also blocks the debuggers, so only for Release.
add_custom_command(TARGET DaltonLens POST_BUILD
    COMMAND codesign --force "$<$<CONFIG:Release>:--options;runtime>" --sign "${DALTONLENS_CODESIGN_IDENTITY}" "$<TARGET_BUNDLE_DIR:DaltonLens>"
    COMMENT "Signing DaltonLens.app"
    COMMAND_EXPAND_LISTS
    VERBATIM
)

# Include directories
target_include_directories(DaltonLens PRIVATE
    ${CMAKE_SOURCE_DIR}
)

# Ensure dependencies are built first
add_dependencies(DaltonLens glfw-deps clip-deps)
