# Consumer project used by CI: checks that an installed BZip2 package can be
# found with find_package() and that both target names link and run.
#
#   cmake -S tests/package -B build-consumer -DCMAKE_PREFIX_PATH=<install dir>
cmake_minimum_required(VERSION 3.22...4.3)
project(bzip2_package_test LANGUAGES C)

find_package(BZip2 1.1 CONFIG REQUIRED)
message(STATUS "Found BZip2 ${BZip2_VERSION} (BZIP2_VERSION_STRING=${BZIP2_VERSION_STRING})")

foreach(target BZip2::BZip2 BZip2::bz2)
    if(NOT TARGET ${target})
        message(FATAL_ERROR "${target} is missing")
    endif()
endforeach()

enable_testing()
add_executable(consumer_BZip2 main.c)
target_link_libraries(consumer_BZip2 PRIVATE BZip2::BZip2)
add_executable(consumer_bz2 main.c)
target_link_libraries(consumer_bz2 PRIVATE BZip2::bz2)
add_executable(consumer_legacy_vars main.c)
target_include_directories(consumer_legacy_vars PRIVATE ${BZIP2_INCLUDE_DIRS})
target_link_libraries(consumer_legacy_vars PRIVATE ${BZIP2_LIBRARIES})

foreach(t consumer_BZip2 consumer_bz2 consumer_legacy_vars)
    add_test(NAME ${t} COMMAND ${t})
endforeach()
