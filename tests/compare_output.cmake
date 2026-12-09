# Runs PROGRAM ARGS < INPUT > OUTPUT and checks that OUTPUT equals EXPECTED.
#
#   cmake -DPROGRAM=... -DARGS=... -DINPUT=... -DEXPECTED=... -DOUTPUT=...
#         -P compare_output.cmake

foreach(var PROGRAM ARGS INPUT EXPECTED OUTPUT)
    if(NOT DEFINED ${var})
        message(FATAL_ERROR "${var} is not set")
    endif()
endforeach()

file(REMOVE "${OUTPUT}")
separate_arguments(_args NATIVE_COMMAND "${ARGS}")

execute_process(
    COMMAND "${PROGRAM}" ${_args}
    INPUT_FILE "${INPUT}"
    OUTPUT_FILE "${OUTPUT}"
    RESULT_VARIABLE _result)
if(NOT _result EQUAL 0)
    message(FATAL_ERROR "${PROGRAM} ${ARGS} exited with ${_result}")
endif()

execute_process(
    COMMAND "${CMAKE_COMMAND}" -E compare_files "${OUTPUT}" "${EXPECTED}"
    RESULT_VARIABLE _different)
if(_different)
    message(FATAL_ERROR "${OUTPUT} differs from ${EXPECTED}")
endif()

file(REMOVE "${OUTPUT}")
