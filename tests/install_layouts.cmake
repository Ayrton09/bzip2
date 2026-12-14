# Installs bzip2 with unusual GNUInstallDirs layouts and checks that the
# installed CMake package and bzip2.pc still point to the right places.
#
#   cmake -DSRC=<source dir> -DWORK=<work dir> [-DGENERATOR_ARGS="-A;x64"]
#         -P tests/install_layouts.cmake
#
# Layouts: an absolute include directory, an include directory with a space,
# a prefix with a space, and on Windows an absolute include directory written
# with backslashes. Only the library is built, to keep it quick. The builds and
# installs go to <work dir>/bzip2-install-layouts, which is emptied first;
# nothing else in <work dir> is touched.

cmake_minimum_required(VERSION 3.22...4.3)

if(NOT SRC OR NOT WORK)
    message(FATAL_ERROR "usage: cmake -DSRC=<dir> -DWORK=<dir> -P install_layouts.cmake")
endif()
file(TO_CMAKE_PATH "${SRC}" SRC)
file(TO_CMAKE_PATH "${WORK}" WORK)
# Everything goes into a subdirectory of its own, the only thing removed.
set(WORK "${WORK}/bzip2-install-layouts")
file(REMOVE_RECURSE "${WORK}")
file(MAKE_DIRECTORY "${WORK}")
# bzip2.pc writes spaces in paths as "\ ".
string(REPLACE " " "\\ " WORK_PC "${WORK}")

function(run_step what)
    execute_process(COMMAND ${ARGN} RESULT_VARIABLE rc
                    OUTPUT_VARIABLE out ERROR_VARIABLE out)
    if(NOT rc EQUAL 0)
        message(FATAL_ERROR "${what} failed:\n${out}")
    endif()
endfunction()

# layout(<name> <prefix> <expected .pc prefix line> <expected .pc includedir line>
#        [extra cmake arguments...])
function(layout name prefix pc_prefix pc_includedir)
    message(STATUS "Layout ${name}")
    set(build "${WORK}/build-${name}")
    run_step("configure (${name})" "${CMAKE_COMMAND}" -S "${SRC}" -B "${build}"
        ${GENERATOR_ARGS} -DCMAKE_BUILD_TYPE=Release
        -DENABLE_APP=OFF -DENABLE_TESTS=OFF -DENABLE_DOCS=OFF
        "-DCMAKE_INSTALL_PREFIX=${prefix}" ${ARGN})
    run_step("build (${name})" "${CMAKE_COMMAND}" --build "${build}" --config Release)
    run_step("install (${name})" "${CMAKE_COMMAND}" --install "${build}" --config Release)

    file(GLOB_RECURSE headers "${prefix}/*/bzlib.h")
    file(GLOB_RECURSE pcs "${prefix}/*/bzip2.pc")
    if(NOT headers OR NOT pcs)
        message(FATAL_ERROR "${name}: bzlib.h or bzip2.pc was not installed")
    endif()
    file(STRINGS "${pcs}" pc_lines)
    foreach(expected IN ITEMS "${pc_prefix}" "${pc_includedir}")
        list(FIND pc_lines "${expected}" found)
        if(found EQUAL -1)
            string(REPLACE ";" "\n" shown "${pc_lines}")
            message(FATAL_ERROR "${name}: bzip2.pc has no line\n  ${expected}\n${shown}")
        endif()
    endforeach()

    # find_package() fails (set_and_check) if BZIP2_INCLUDE_DIR is wrong.
    run_step("find_package (${name})" "${CMAKE_COMMAND}" -S "${SRC}/tests/package"
        -B "${WORK}/consumer-${name}" ${GENERATOR_ARGS} -DCMAKE_BUILD_TYPE=Release
        "-DCMAKE_PREFIX_PATH=${prefix}")
    run_step("consumer build (${name})" "${CMAKE_COMMAND}"
        --build "${WORK}/consumer-${name}" --config Release)
endfunction()

layout(absolute_includedir "${WORK}/abs"
    "prefix=${WORK_PC}/abs" "includedir=${WORK_PC}/abs/headers"
    "-DCMAKE_INSTALL_INCLUDEDIR=${WORK}/abs/headers")

layout(includedir_with_space "${WORK}/sp"
    "prefix=${WORK_PC}/sp" "includedir=\${prefix}/include\\ files"
    "-DCMAKE_INSTALL_INCLUDEDIR=include files")

layout(prefix_with_space "${WORK}/with space"
    "prefix=${WORK_PC}/with\\ space" "includedir=\${prefix}/include")

if(CMAKE_HOST_WIN32)
    file(TO_NATIVE_PATH "${WORK}/bs/headers" native)
    layout(backslash_includedir "${WORK}/bs"
        "prefix=${WORK_PC}/bs" "includedir=${WORK_PC}/bs/headers"
        "-DCMAKE_INSTALL_INCLUDEDIR=${native}")
endif()

message(STATUS "All install layouts are fine")
