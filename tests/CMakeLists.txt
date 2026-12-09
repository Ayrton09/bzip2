#
# The Tests
# ~~~~~~~~~
#
# Run all tests with: `ctest`
#                 or: `ctest -V` for verbose output
#
# Run a specific test with the `-R` option, like this:
#                     `ctest -V -R quick`
#
# - api_*      C test of the library API; needs nothing but a C compiler.
# - exact_*    bzip2 must produce byte-for-byte the reference .bz2 files and
#              restore the reference files from them (the original test).
# - cli_behaviour  the programs: exit codes, no overwriting, damaged input,
#                  control characters in names, the bzip2recover block limit.
# - scripts    bzgrep/bzdiff/bzmore with awkward file names (Unix only).
# - quick      upstream's Python suite (needs Python 3).
# - large      upstream's large suite, when the bzip2-testfiles submodule
#              is checked out (needs Python 3).
#

#
# C API test, linked against each library that is built.
#
if(ENABLE_SHARED_LIB)
    add_executable(api_test_shared api_test.c)
    target_link_libraries(api_test_shared PRIVATE bz2 bz2_settings)
    # Each test gets its own scratch directory, so they can run in parallel.
    file(MAKE_DIRECTORY ${CMAKE_CURRENT_BINARY_DIR}/api_shared)
    add_test(NAME api_shared COMMAND api_test_shared ${CMAKE_CURRENT_BINARY_DIR}/api_shared)
    if(WIN32)
        # Let the test find bz2.dll without installing it.
        set_property(TEST api_shared PROPERTY ENVIRONMENT_MODIFICATION
            "PATH=path_list_prepend:$<TARGET_FILE_DIR:bz2>")
    endif()
endif()
if(ENABLE_STATIC_LIB)
    add_executable(api_test_static api_test.c)
    target_link_libraries(api_test_static PRIVATE bz2_static bz2_settings)
    file(MAKE_DIRECTORY ${CMAKE_CURRENT_BINARY_DIR}/api_static)
    add_test(NAME api_static COMMAND api_test_static ${CMAKE_CURRENT_BINARY_DIR}/api_static)
endif()

if(NOT ENABLE_APP)
    return()
endif()

#
# Exact output tests, as in the original Makefile's "make test".
#
set(_quick ${CMAKE_CURRENT_SOURCE_DIR}/input/quick)
foreach(n 1 2 3)
    add_test(NAME exact_compress_${n}
        COMMAND ${CMAKE_COMMAND}
            -DPROGRAM=$<TARGET_FILE:bzip2>
            -DARGS=-${n}
            -DINPUT=${_quick}/sample${n}.ref
            -DEXPECTED=${_quick}/sample${n}.bz2
            -DOUTPUT=${CMAKE_CURRENT_BINARY_DIR}/sample${n}.rb2
            -P ${CMAKE_CURRENT_SOURCE_DIR}/compare_output.cmake)
    add_test(NAME exact_decompress_${n}
        COMMAND ${CMAKE_COMMAND}
            -DPROGRAM=$<TARGET_FILE:bzip2>
            -DARGS=-d
            -DINPUT=${_quick}/sample${n}.bz2
            -DEXPECTED=${_quick}/sample${n}.ref
            -DOUTPUT=${CMAKE_CURRENT_BINARY_DIR}/sample${n}.tst
            -P ${CMAKE_CURRENT_SOURCE_DIR}/compare_output.cmake)
endforeach()
# The --small decompressor too.
add_test(NAME exact_decompress_small_3
    COMMAND ${CMAKE_COMMAND}
        -DPROGRAM=$<TARGET_FILE:bzip2>
        -DARGS=-ds
        -DINPUT=${_quick}/sample3.bz2
        -DEXPECTED=${_quick}/sample3.ref
        -DOUTPUT=${CMAKE_CURRENT_BINARY_DIR}/sample3.small.tst
        -P ${CMAKE_CURRENT_SOURCE_DIR}/compare_output.cmake)

#
# Program behaviour.
#
add_executable(corrupt_copy corrupt_copy.c)
target_link_libraries(corrupt_copy PRIVATE bz2_settings)
add_test(NAME cli_behaviour
    COMMAND ${CMAKE_COMMAND}
        -DBZIP2=$<TARGET_FILE:bzip2>
        -DBZIP2RECOVER=$<TARGET_FILE:bzip2recover>
        -DCORRUPT=$<TARGET_FILE:corrupt_copy>
        -DSAMPLE=${_quick}/sample1.ref
        -DWORKDIR=${CMAKE_CURRENT_BINARY_DIR}/cli
        -DVERSION=${PROJECT_VERSION}
        -P ${CMAKE_CURRENT_SOURCE_DIR}/cli_test.cmake)

#
# The bzgrep/bzdiff/bzmore scripts (Unix only, where they are installed).
#
if(NOT WIN32)
    find_program(BZIP2_TEST_SH sh)
    if(BZIP2_TEST_SH)
        add_test(NAME scripts
            COMMAND ${BZIP2_TEST_SH} ${CMAKE_CURRENT_SOURCE_DIR}/scripts_test.sh
                    ${PROJECT_SOURCE_DIR} $<TARGET_FILE_DIR:bzip2>
                    ${CMAKE_CURRENT_BINARY_DIR}/scripts)
    endif()
endif()

#
# Upstream's Python suites.
#
find_package(Python3 COMPONENTS Interpreter)
if(NOT Python3_Interpreter_FOUND)
    message(STATUS "Python 3 not found: the quick and large Python test suites are skipped.")
    return()
endif()

execute_process(
    COMMAND ${Python3_EXECUTABLE} -m pytest --version
    RESULT_VARIABLE _pytest_exit_code
    ERROR_QUIET OUTPUT_QUIET)
if(_pytest_exit_code EQUAL 0)
    set(PythonTest_COMMAND ${Python3_EXECUTABLE} -m pytest -v -p no:cacheprovider)
else()
    message(STATUS "pytest is not installed for ${Python3_EXECUTABLE}; using unittest. "
                   "Failed tests are easier to read with pytest (python3 -m pip install pytest).")
    set(PythonTest_COMMAND ${Python3_EXECUTABLE} -m unittest --verbose)
endif()

# Check for valgrind. If it exists, the quick suite runs bzip2 under it.
# Not with sanitizers: those binaries cannot run under valgrind.
string(TOUPPER "${CMAKE_BUILD_TYPE}" _bt)
set(_all_flags "${CMAKE_C_FLAGS} ${CMAKE_C_FLAGS_${_bt}} ${CMAKE_EXE_LINKER_FLAGS} ${CMAKE_SHARED_LINKER_FLAGS}")
if(CMAKE_SYSTEM_NAME STREQUAL "Linux" AND NOT _all_flags MATCHES "-fsanitize")
    find_package(Valgrind)
endif()

if(ENABLE_SHARED_LIB)
    set(_libbz2 $<TARGET_FILE:bz2>)
    set(_libdir $<TARGET_FILE_DIR:bz2>)
else()
    set(_libbz2 $<TARGET_FILE:bz2_static>)
    set(_libdir $<TARGET_FILE_DIR:bz2_static>)
endif()

set(_environment
    PYTHONTRACEMALLOC=1
    PYTHONDONTWRITEBYTECODE=1
    VERSION=${PROJECT_VERSION}
    PATH_SOURCE=${PROJECT_SOURCE_DIR}
    PATH_BUILD=${PROJECT_BINARY_DIR}
    TMP=${CMAKE_CURRENT_BINARY_DIR}
    PATH_LIBBZ2=${_libbz2}
    PATH_BZIP2=$<TARGET_FILE:bzip2>)

if(WIN32)
    set(_env_modification "PATH=path_list_prepend:${_libdir}")
else()
    set(_env_modification
        "LD_LIBRARY_PATH=path_list_prepend:${_libdir}"
        "DYLD_LIBRARY_PATH=path_list_prepend:${_libdir}")
endif()

add_test(NAME quick COMMAND ${PythonTest_COMMAND} quick_test.py
         WORKING_DIRECTORY ${CMAKE_CURRENT_SOURCE_DIR})
if(Valgrind_FOUND)
    set_tests_properties(quick PROPERTIES
        ENVIRONMENT "${_environment};VALGRIND=${Valgrind_EXECUTABLE}")
else()
    set_tests_properties(quick PROPERTIES ENVIRONMENT "${_environment}")
endif()
set_tests_properties(quick PROPERTIES ENVIRONMENT_MODIFICATION "${_env_modification}")

if(EXISTS ${CMAKE_CURRENT_SOURCE_DIR}/input/bzip2-testfiles/README.md)
    # Valgrind is not used here: with it the large suite takes over half an hour.
    add_test(NAME large COMMAND ${PythonTest_COMMAND} large_test.py
             WORKING_DIRECTORY ${CMAKE_CURRENT_SOURCE_DIR})
    set_tests_properties(large PROPERTIES
        ENVIRONMENT "${_environment}"
        ENVIRONMENT_MODIFICATION "${_env_modification}")
endif()
