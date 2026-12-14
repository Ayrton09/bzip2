# bzip2 / libbz2
#
# Builds the library, the bzip2 and bzip2recover programs, the tests and a
# CMake package, so that other projects can use either
#
#     find_package(BZip2 CONFIG REQUIRED)
#     target_link_libraries(app PRIVATE BZip2::BZip2)   # or BZip2::bz2
#
# or add_subdirectory()/FetchContent with the same target names.

cmake_minimum_required(VERSION 3.22...4.3)

project(BZip2
        VERSION 1.1.0
        DESCRIPTION "Lossless, block-sorting data compression library and program"
        HOMEPAGE_URL "https://github.com/Ayrton09/bzip2"
        LANGUAGES C)

# See versioning rule:
#  http://www.gnu.org/software/libtool/manual/html_node/Updating-version-info.html
#
# KEEP THESE IN SYNC WITH meson.build OR STUFF WILL BREAK!
set(LT_CURRENT  1)
set(LT_REVISION 9)
set(LT_AGE      0)

list(PREPEND CMAKE_MODULE_PATH ${CMAKE_CURRENT_SOURCE_DIR}/cmake)

if(CMAKE_SOURCE_DIR STREQUAL CMAKE_CURRENT_SOURCE_DIR)
    set(BZIP2_IS_TOP_LEVEL ON)
else()
    set(BZIP2_IS_TOP_LEVEL OFF)
endif()

# Install rules, on by default only when bzip2 is the top-level project, so
# that add_subdirectory()/FetchContent does not add bzip2 to the parent's
# install.
option(BZIP2_INSTALL "Generate the install rules" ${BZIP2_IS_TOP_LEVEL})

if(NOT BZIP2_IS_TOP_LEVEL)
    # Inside another project, generic names such as ENABLE_TESTS may be the
    # parent's own options. Take bzip2's settings from BZIP2_-prefixed
    # variables instead (BZIP2_ENABLE_TESTS, ...), off unless given.
    foreach(_opt APP TESTS DOCS EXAMPLES DEBUG WERROR EXTRA_WARNINGS LIB_ONLY)
        if(DEFINED BZIP2_ENABLE_${_opt})
            set(ENABLE_${_opt} ${BZIP2_ENABLE_${_opt}})
        else()
            set(ENABLE_${_opt} OFF)
        endif()
    endforeach()
    if(DEFINED BZIP2_USE_OLD_SONAME)
        set(USE_OLD_SONAME ${BZIP2_USE_OLD_SONAME})
    else()
        set(USE_OLD_SONAME OFF)
    endif()
endif()

if(NOT DEFINED CMAKE_INSTALL_DOCDIR)
    set(CMAKE_INSTALL_DOCDIR "share/doc/bzip2" CACHE PATH "Documentation (share/doc/bzip2)")
endif()
include(Version)
include(SymLink)
include(GNUInstallDirs)
include(CMakePackageConfigHelpers)

set(BZ_VERSION ${PROJECT_VERSION})
configure_file(
    ${PROJECT_SOURCE_DIR}/bz_version.h.in
    ${PROJECT_BINARY_DIR}/bz_version.h
    @ONLY)

math(EXPR LT_SOVERSION "${LT_CURRENT} - ${LT_AGE}")
set(LT_VERSION "${LT_SOVERSION}.${LT_AGE}.${LT_REVISION}")
set(PACKAGE_VERSION ${PROJECT_VERSION})
HexVersion(PACKAGE_VERSION_NUM ${PROJECT_VERSION_MAJOR} ${PROJECT_VERSION_MINOR} ${PROJECT_VERSION_PATCH})

# Defaults. The standard BUILD_SHARED_LIBS switch, when given, decides which
# kind of library is built, so the usual "-DBUILD_SHARED_LIBS=OFF" works.
set(ENABLE_APP_DEFAULT ${BZIP2_IS_TOP_LEVEL})
set(ENABLE_TESTS_DEFAULT ${BZIP2_IS_TOP_LEVEL})
set(ENABLE_EXAMPLES_DEFAULT OFF)
set(ENABLE_DOCS_DEFAULT OFF)
if(DEFINED BUILD_SHARED_LIBS)
    if(BUILD_SHARED_LIBS)
        set(ENABLE_SHARED_LIB_DEFAULT ON)
        set(ENABLE_STATIC_LIB_DEFAULT OFF)
    else()
        set(ENABLE_SHARED_LIB_DEFAULT OFF)
        set(ENABLE_STATIC_LIB_DEFAULT ON)
    endif()
else()
    set(ENABLE_SHARED_LIB_DEFAULT ON)
    set(ENABLE_STATIC_LIB_DEFAULT OFF)
endif()
include(CMakeOptions.txt)

if(NOT ENABLE_SHARED_LIB AND NOT ENABLE_STATIC_LIB)
    message(FATAL_ERROR "Nothing to build: turn on ENABLE_SHARED_LIB or ENABLE_STATIC_LIB.")
endif()

if(ENABLE_LIB_ONLY AND (ENABLE_APP OR ENABLE_EXAMPLES))
    # Remember when disabled options are disabled for later diagnostics.
    set(ENABLE_LIB_ONLY_DISABLED_OTHERS 1)
else()
    set(ENABLE_LIB_ONLY_DISABLED_OTHERS 0)
endif()
if(ENABLE_LIB_ONLY)
    set(ENABLE_APP      OFF)
    set(ENABLE_EXAMPLES OFF)
endif()

# Do not disable assertions based on CMAKE_BUILD_TYPE.
foreach(_build_type Release MinSizeRel RelWithDebInfo)
    string(TOUPPER CMAKE_C_FLAGS_${_build_type} _var)
    string(REGEX REPLACE "(^| )[/-]D *NDEBUG($| )" " " ${_var} "${${_var}}")
endforeach()

include(ExtractValidFlags)

if(NOT CMAKE_BUILD_TYPE AND NOT CMAKE_CONFIGURATION_TYPES AND BZIP2_IS_TOP_LEVEL)
    set(CMAKE_BUILD_TYPE RelWithDebInfo CACHE STRING "Choose the build type" FORCE)
    set_property(CACHE CMAKE_BUILD_TYPE PROPERTY STRINGS
        None Debug Release MinSizeRel RelWithDebInfo)
endif()

#
# Warnings
#
set(BZIP2_WARNING_FLAGS)
if(MSVC)
    list(APPEND BZIP2_WARNING_FLAGS /W3)
    if(ENABLE_WERROR)
        list(APPEND BZIP2_WARNING_FLAGS /WX)
    endif()
else()
    set(_werror "")
    if(ENABLE_WERROR)
        extract_valid_c_flags(_werror -Werror)
    endif()
    # Default warnings: the ones the 1996 code base is clean with, so that
    # ENABLE_WERROR can be used (CI does). Please keep in sync with meson.build.
    # The fall-throughs in decompress.c are the decoder's state machine, on
    # purpose, so that warning is off.
    extract_valid_c_flags(_warnings
        -Wall
        -Wextra
        -Wno-implicit-fallthrough
        -Wformat=2
        -Wno-format-nonliteral
        -Wformat-security
        -Wstrict-prototypes
        -Wmissing-prototypes
        -Wpointer-arith
        -Wwrite-strings
        -Wshadow
        -Wvla
        -Wundef
        -Wdeclaration-after-statement
        -Wnested-externs
        -Wredundant-decls
        -Wempty-body
    )
    if(ENABLE_EXTRA_WARNINGS)
        # Upstream's full list. The old code base triggers hundreds of these
        # (mostly integer conversions), so they are opt-in and never -Werror.
        extract_valid_c_flags(_extra
            -Wmissing-declarations
            -Winline
            -Wfloat-equal
            -Wendif-labels
            -Wcast-align
            -Wclobbered
            -Wpragmas
            -Wunreachable-code
            -Waddress
            -Wattributes
            -Wdiv-by-zero
            -Wshorten-64-to-32
            -Wconversion
            -Wextended-offsetof
            -Wlanguage-extension-token
            -Wmissing-field-initializers
            -Wmissing-noreturn
            -Wmissing-variable-declarations
            -Wsign-conversion
            -Wunreachable-code-break
            -Wunused-macros
            -Wheader-guard
        )
        set(_warnings "${_warnings} ${_extra}")
        if(ENABLE_WERROR)
            message(WARNING "ENABLE_EXTRA_WARNINGS with ENABLE_WERROR will not build: "
                            "the extra warnings are informational.")
        endif()
    endif()
    separate_arguments(_warnings UNIX_COMMAND "${_warnings}")
    separate_arguments(_werror UNIX_COMMAND "${_werror}")
    list(APPEND BZIP2_WARNING_FLAGS ${_warnings} ${_werror})
endif()

# Settings shared by every target that compiles our sources.
add_library(bz2_settings INTERFACE)
target_compile_options(bz2_settings INTERFACE ${BZIP2_WARNING_FLAGS})
target_include_directories(bz2_settings INTERFACE
    ${PROJECT_SOURCE_DIR}
    ${PROJECT_BINARY_DIR})
if(WIN32)
    # The sources use the POSIX names (fileno, setmode, ...) and the classic
    # C library calls on purpose; do not let the Microsoft CRT nag about them.
    target_compile_definitions(bz2_settings INTERFACE
        _CRT_SECURE_NO_WARNINGS
        _CRT_NONSTDC_NO_DEPRECATE)
else()
    # Files over 2 GB on 32-bit systems, as the original Makefile did.
    target_compile_definitions(bz2_settings INTERFACE _FILE_OFFSET_BITS=64)
endif()
if(ENABLE_DEBUG)
    target_compile_definitions(bz2_settings INTERFACE BZ_DEBUG)
endif()

#
# pkg-config file: written at install time (see the install section), so that
# it holds the real, absolute install prefix also with cmake --install --prefix.
#
# The name to link: bz2, or bz2_static when only that one is installed and
# needs its own name (see the static library below).
set(PC_LIBNAME bz2)
if(NOT ENABLE_SHARED_LIB AND CMAKE_STATIC_LIBRARY_SUFFIX STREQUAL CMAKE_IMPORT_LIBRARY_SUFFIX)
    set(PC_LIBNAME bz2_static)
endif()

#
# The library
#
set(BZ2_SOURCES
    blocksort.c
    huffman.c
    crctable.c
    randtable.c
    compress.c
    decompress.c
    bzlib.c)

# Windows version resource; version.rc.in picks the right strings from
# LIBBZ2 / BZIP2 / BZIP2RECOVER.
function(bzip2_add_version_resource target define original_filename)
    if(WIN32)
        set(RC_ORIGINAL_FILENAME ${original_filename})
        configure_file(version.rc.in ${CMAKE_CURRENT_BINARY_DIR}/${target}.rc @ONLY)
        target_sources(${target} PRIVATE ${CMAKE_CURRENT_BINARY_DIR}/${target}.rc)
        target_compile_definitions(${target} PRIVATE ${define})
    endif()
endfunction()

# Shared libraries export only the public API (the BZ2_bz* functions), as
# the Windows DLL does through libbz2.def and as the Meson build does; the
# internal BZ2_* helpers stay private.
function(bzip2_export_api_only target)
    if(NOT WIN32 AND (CMAKE_C_COMPILER_ID MATCHES "GNU|Clang"))
        set_target_properties(${target} PROPERTIES C_VISIBILITY_PRESET hidden)
        target_compile_definitions(${target} PRIVATE
            "BZ_EXTERN=__attribute__((__visibility__(\"default\")))")
    endif()
endfunction()

set(BZ2_INSTALL_TARGETS)

if(ENABLE_SHARED_LIB)
    add_library(bz2 SHARED ${BZ2_SOURCES} libbz2.def)
    bzip2_add_version_resource(bz2 LIBBZ2
        "${CMAKE_SHARED_LIBRARY_PREFIX}bz2${CMAKE_SHARED_LIBRARY_SUFFIX}")
    target_link_libraries(bz2 PRIVATE $<BUILD_INTERFACE:bz2_settings>)
    target_include_directories(bz2 PUBLIC
        $<BUILD_INTERFACE:${PROJECT_SOURCE_DIR}>
        $<INSTALL_INTERFACE:${CMAKE_INSTALL_INCLUDEDIR}>)
    set_target_properties(bz2 PROPERTIES
        POSITION_INDEPENDENT_CODE ON
        VERSION ${LT_VERSION}
        SOVERSION ${LT_SOVERSION}
        EXPORT_NAME bz2)
    bzip2_export_api_only(bz2)
    if(MINGW AND CMAKE_SIZEOF_VOID_P EQUAL 4)
        # libbz2.def exports the undecorated names, as the official DLL does,
        # for __stdcall functions; tell GNU ld that this is intended.
        target_link_options(bz2 PRIVATE -Wl,--enable-stdcall-fixup)
    endif()
    list(APPEND BZ2_INSTALL_TARGETS bz2)

    if(USE_OLD_SONAME AND UNIX AND NOT APPLE)
        # Extra copy with the SONAME libbz2.so.1.0, for binary compatibility
        # with programs linked against the libbz2 of some older
        # distributions. Built in its own directory, and installed without
        # the libbz2.so development link, which belongs to the main library.
        add_library(bz2_old_soname SHARED ${BZ2_SOURCES})
        target_link_libraries(bz2_old_soname PRIVATE bz2_settings)
        set_target_properties(bz2_old_soname PROPERTIES
            POSITION_INDEPENDENT_CODE ON
            VERSION ${LT_SOVERSION}.${LT_AGE}
            SOVERSION ${LT_SOVERSION}.${LT_AGE}
            OUTPUT_NAME bz2
            LIBRARY_OUTPUT_DIRECTORY ${CMAKE_CURRENT_BINARY_DIR}/old_soname)
        bzip2_export_api_only(bz2_old_soname)
        if(BZIP2_INSTALL)
            install(TARGETS bz2_old_soname
                LIBRARY DESTINATION ${CMAKE_INSTALL_LIBDIR} NAMELINK_SKIP)
        endif()
    endif()
endif()

if(ENABLE_STATIC_LIB)
    add_library(bz2_static STATIC ${BZ2_SOURCES})
    target_link_libraries(bz2_static PRIVATE $<BUILD_INTERFACE:bz2_settings>)
    target_include_directories(bz2_static PUBLIC
        $<BUILD_INTERFACE:${PROJECT_SOURCE_DIR}>
        $<INSTALL_INTERFACE:${CMAKE_INSTALL_INCLUDEDIR}>)
    if(ENABLE_STATIC_LIB_IS_PIC)
        set_property(TARGET bz2_static PROPERTY POSITION_INDEPENDENT_CODE ON)
    endif()
    # With MSVC, bz2.lib is the import library of bz2.dll, so the static
    # library needs another name. Elsewhere (MinGW included, whose import
    # library is libbz2.dll.a) it is the usual libbz2.a.
    if(CMAKE_STATIC_LIBRARY_SUFFIX STREQUAL CMAKE_IMPORT_LIBRARY_SUFFIX)
        set_target_properties(bz2_static PROPERTIES OUTPUT_NAME bz2_static)
    else()
        set_target_properties(bz2_static PROPERTIES OUTPUT_NAME bz2)
    endif()
    set_target_properties(bz2_static PROPERTIES EXPORT_NAME bz2_static)
    list(APPEND BZ2_INSTALL_TARGETS bz2_static)
endif()

# The library behind BZip2::BZip2 (and BZip2::bz2 when only static is built).
if(ENABLE_SHARED_LIB)
    set(BZ2_MAIN_TARGET bz2)
else()
    set(BZ2_MAIN_TARGET bz2_static)
endif()

# Same names as the installed package, for add_subdirectory()/FetchContent.
if(ENABLE_SHARED_LIB)
    add_library(BZip2::bz2 ALIAS bz2)
endif()
if(ENABLE_STATIC_LIB)
    add_library(BZip2::bz2_static ALIAS bz2_static)
    if(NOT ENABLE_SHARED_LIB)
        add_library(BZip2::bz2 ALIAS bz2_static)
    endif()
endif()
add_library(BZip2::BZip2 ALIAS ${BZ2_MAIN_TARGET})

#
# The programs
#
set(BZ2_PROGRAM_TARGETS)
if(ENABLE_APP)
    # The programs are built from the library sources directly, so they work
    # the same whatever kind of library is built.
    add_library(bz2_ObjLib OBJECT ${BZ2_SOURCES})
    target_link_libraries(bz2_ObjLib PUBLIC bz2_settings)
    if(WIN32)
        set(BZ2_PLATFORM_DEFINES BZ_LCCWIN32=1 BZ_UNIX=0)
    else()
        set(BZ2_PLATFORM_DEFINES BZ_LCCWIN32=0 BZ_UNIX=1)
    endif()

    foreach(prog bzip2 bzip2recover)
        add_executable(${prog} ${prog}.c)
        target_link_libraries(${prog} PRIVATE bz2_ObjLib)
        target_compile_definitions(${prog} PRIVATE ${BZ2_PLATFORM_DEFINES})
        string(TOUPPER ${prog} _prog_define)
        bzip2_add_version_resource(${prog} ${_prog_define}
            "${prog}${CMAKE_EXECUTABLE_SUFFIX}")
        list(APPEND BZ2_PROGRAM_TARGETS ${prog})
    endforeach()
    # Exported under the names the cpp-pm/Hunter package used.
    set_target_properties(bzip2 PROPERTIES EXPORT_NAME bzip2_bin)
    if(MSVC)
        # The programs are self-contained (static C runtime), so they run
        # without the Visual C++ redistributable. The libraries keep the DLL
        # runtime: the libbz2 API passes FILE* between the library and its
        # users, which only works when both use the same C runtime.
        set_target_properties(bz2_ObjLib bzip2 bzip2recover PROPERTIES
            MSVC_RUNTIME_LIBRARY "MultiThreaded$<$<CONFIG:Debug>:Debug>")
    endif()

    # bzcat and bunzip2 are the same program; bzip2.c looks at its own name.
    install_target_symlink(bzip2 bzcat)
    install_target_symlink(bzip2 bunzip2)

    if(ENABLE_EXAMPLES AND ENABLE_SHARED_LIB)
        # An old example, built but not installed, and without the project's
        # warning flags (it predates them).
        add_executable(dlltest dlltest.c)
        target_link_libraries(dlltest PRIVATE bz2)
    endif()

    if(NOT WIN32 AND BZIP2_INSTALL)
        install(PROGRAMS bzdiff bzgrep bzmore
            DESTINATION ${CMAKE_INSTALL_BINDIR})
    endif()
    if(NOT WIN32)
        install_script_symlink(bzdiff bzcmp)
        install_script_symlink(bzgrep bzegrep)
        install_script_symlink(bzgrep bzfgrep)
        install_script_symlink(bzmore bzless)
    endif()
endif()

#
# Installation and the CMake package
#
if(BZIP2_INSTALL)
    set(BZIP2_CONFIG_INSTALL_DIR ${CMAKE_INSTALL_LIBDIR}/cmake/BZip2)

    install(TARGETS ${BZ2_INSTALL_TARGETS} ${BZ2_PROGRAM_TARGETS}
        EXPORT BZip2Targets
        RUNTIME DESTINATION ${CMAKE_INSTALL_BINDIR}
        LIBRARY DESTINATION ${CMAKE_INSTALL_LIBDIR}
        ARCHIVE DESTINATION ${CMAKE_INSTALL_LIBDIR})
    install(FILES bzlib.h DESTINATION ${CMAKE_INSTALL_INCLUDEDIR})
    if(MSVC AND ENABLE_SHARED_LIB)
        install(FILES $<TARGET_PDB_FILE:bz2>
            DESTINATION ${CMAKE_INSTALL_BINDIR} OPTIONAL)
    endif()

    # A GNUInstallDirs directory with Windows backslashes, as CMake paths.
    # (file(TO_CMAKE_PATH) would also split a Unix name at ':'.)
    function(bzip2_cmake_path out dir)
        if(CMAKE_HOST_WIN32)
            string(REPLACE "\\" "/" dir "${dir}")
        endif()
        set(${out} "${dir}" PARENT_SCOPE)
    endfunction()

    # bzip2.pc, with the prefix actually used for this install: made absolute
    # (a relative --prefix is relative to where cmake --install runs), or,
    # with BZIP2_PKGCONFIG_RELOCATABLE, relative to the .pc file itself, for
    # packages that are unpacked anywhere (the release zips).
    #
    # The directories go into the install script as bracket arguments, so
    # spaces, ';' or other characters in them are kept as they are; Windows
    # paths are given forward slashes first. In the .pc file spaces are written as
    # "\ ", which pkg-config and pkgconf read as part of the path.
    bzip2_cmake_path(_pc_libdir_path "${CMAKE_INSTALL_LIBDIR}")
    if(BZIP2_PKGCONFIG_RELOCATABLE AND NOT IS_ABSOLUTE "${_pc_libdir_path}")
        string(REPLACE "/" ";" _pc_parts "${_pc_libdir_path}/pkgconfig")
        list(REMOVE_ITEM _pc_parts "" ".")
        set(_pc_prefix "\${pcfiledir}")
        foreach(_part IN LISTS _pc_parts)
            string(APPEND _pc_prefix "/..")
        endforeach()
        set(_pc_code "set(prefix [===[${_pc_prefix}]===])\n")
    else()
        string(CONCAT _pc_code
            "get_filename_component(prefix \"\${CMAKE_INSTALL_PREFIX}\" ABSOLUTE)\n"
            "string(REPLACE \" \" \"\\\\ \" prefix \"\${prefix}\")\n")
    endif()
    string(APPEND _pc_code "set(exec_prefix [===[\${prefix}]===])\n")
    foreach(_name IN ITEMS bindir libdir includedir)
        string(TOUPPER "${_name}" _var)
        bzip2_cmake_path(_dir "${CMAKE_INSTALL_${_var}}")
        set(_absolute "${_dir}")
        string(REPLACE " " "\\ " _dir "${_dir}")
        if(_dir MATCHES "]===]")
            message(FATAL_ERROR "CMAKE_INSTALL_${_var} cannot contain ]===]")
        endif()
        if(IS_ABSOLUTE "${_absolute}")
            string(APPEND _pc_code "set(${_name} [===[${_dir}]===])\n")
        else()
            string(APPEND _pc_code "set(${_name} [===[\${prefix}/${_dir}]===])\n")
        endif()
    endforeach()
    string(APPEND _pc_code
        "set(VERSION [===[${PACKAGE_VERSION}]===])\n"
        "set(PC_LIBNAME [===[${PC_LIBNAME}]===])\n"
        "configure_file([===[${CMAKE_CURRENT_SOURCE_DIR}/bzip2.pc.in]===]\n"
        "               [===[${CMAKE_CURRENT_BINARY_DIR}/pkgconfig/bzip2.pc]===] @ONLY)\n")
    install(CODE "${_pc_code}")
    install(FILES ${CMAKE_CURRENT_BINARY_DIR}/pkgconfig/bzip2.pc
        DESTINATION ${CMAKE_INSTALL_LIBDIR}/pkgconfig)

    install(EXPORT BZip2Targets
        NAMESPACE BZip2::
        DESTINATION ${BZIP2_CONFIG_INSTALL_DIR})

    # PATH_VARS turns the include directory, relative or absolute, into the
    # right path from the installed package.
    bzip2_cmake_path(BZIP2_INSTALL_INCLUDEDIR "${CMAKE_INSTALL_INCLUDEDIR}")
    configure_package_config_file(
        cmake/Config.cmake.in
        ${CMAKE_CURRENT_BINARY_DIR}/BZip2Config.cmake
        INSTALL_DESTINATION ${BZIP2_CONFIG_INSTALL_DIR}
        PATH_VARS BZIP2_INSTALL_INCLUDEDIR)
    write_basic_package_version_file(
        ${CMAKE_CURRENT_BINARY_DIR}/BZip2ConfigVersion.cmake
        VERSION ${PROJECT_VERSION}
        COMPATIBILITY SameMajorVersion)
    install(FILES
        ${CMAKE_CURRENT_BINARY_DIR}/BZip2Config.cmake
        ${CMAKE_CURRENT_BINARY_DIR}/BZip2ConfigVersion.cmake
        DESTINATION ${BZIP2_CONFIG_INSTALL_DIR})
endif()

add_subdirectory(man)

#
# Tests
#
if(ENABLE_TESTS)
    enable_testing()
    add_subdirectory(tests)
endif()

#
# Documentation (the HTML manual; docs/CMakeLists.txt checks its tools)
#
if(ENABLE_DOCS)
    add_subdirectory(docs)
endif()

if(BZIP2_IS_TOP_LEVEL)
    if(CMAKE_CONFIGURATION_TYPES)
        set(_build_type_text "(chosen at build time)")
        set(_build_type_flags "")
    else()
        set(_build_type_text "${CMAKE_BUILD_TYPE}")
        string(TOUPPER "${CMAKE_BUILD_TYPE}" _build_type)
        set(_build_type_flags "${CMAKE_C_FLAGS_${_build_type}}")
    endif()
    message(STATUS "Summary of build options:

    Package version: ${PROJECT_VERSION}
    Library version: ${LT_CURRENT}:${LT_REVISION}:${LT_AGE}
    Install prefix:  ${CMAKE_INSTALL_PREFIX}
    Target system:   ${CMAKE_SYSTEM_NAME}
    Compiler:
        Build type:     ${_build_type_text}
        C compiler:     ${CMAKE_C_COMPILER}
        CFLAGS:         ${_build_type_flags} ${CMAKE_C_FLAGS}
        Warnings:       ${BZIP2_WARNING_FLAGS}
    Libraries:
        Shared:         ${ENABLE_SHARED_LIB}
        Static:         ${ENABLE_STATIC_LIB}
    Features:
        Applications:   ${ENABLE_APP}
        Tests:          ${ENABLE_TESTS}
        Examples:       ${ENABLE_EXAMPLES}
        Docs:           ${ENABLE_DOCS}
")
    if(ENABLE_LIB_ONLY_DISABLED_OTHERS)
        message("Only the library will be built. To build other components "
                "(such as applications and examples), set ENABLE_LIB_ONLY=OFF.")
    endif()
endif()
