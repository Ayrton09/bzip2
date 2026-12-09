# Checks how bzip2 and bzip2recover behave: exit codes, version output, damaged
# input, and that neither program overwrites a file that already exists.
#
#   cmake -DBZIP2=... -DBZIP2RECOVER=... -DCORRUPT=... -DSAMPLE=...
#         -DWORKDIR=... -DVERSION=... -P cli_test.cmake

foreach(var BZIP2 BZIP2RECOVER CORRUPT SAMPLE WORKDIR VERSION)
    if(NOT DEFINED ${var})
        message(FATAL_ERROR "${var} is not set")
    endif()
endforeach()

# bzip2 reads extra options from these; keep them out of the test.
unset(ENV{BZIP})
unset(ENV{BZIP2})

set(FAILED FALSE)
function(check description)
    if(${ARGN})
        message(STATUS "ok:     ${description}")
    else()
        message(STATUS "FAILED: ${description}")
        set(FAILED TRUE PARENT_SCOPE)
    endif()
endfunction()

# Programs read an empty stdin, and are stopped after a minute, so that a
# regression that makes one read stdin fails the check instead of hanging.
# (A function, not a macro: a macro would parse "\" in the arguments again.)
function(run)
    execute_process(
        COMMAND ${ARGN}
        WORKING_DIRECTORY "${WORKDIR}"
        INPUT_FILE "${WORKDIR}/empty-stdin"
        TIMEOUT 60
        RESULT_VARIABLE _r
        OUTPUT_VARIABLE _out
        ERROR_VARIABLE _err)
    set(r "${_r}" PARENT_SCOPE)
    set(out "${_out}" PARENT_SCOPE)
    set(err "${_err}" PARENT_SCOPE)
endfunction()

file(REMOVE_RECURSE "${WORKDIR}")
file(MAKE_DIRECTORY "${WORKDIR}")
file(WRITE "${WORKDIR}/empty-stdin" "")
configure_file("${SAMPLE}" "${WORKDIR}/data.txt" COPYONLY)

# --version and --license print to stdout and exit 0 without doing anything else.
run("${BZIP2}" --version)
check("--version exits 0" r EQUAL 0)
string(FIND "${out}" "Version ${VERSION}" pos)
check("--version prints 'Version ${VERSION}' on stdout" NOT pos EQUAL -1)
run("${BZIP2}" -L data.txt)
check("-L exits 0" r EQUAL 0)
check("-L stops after printing (data.txt not compressed)" NOT EXISTS "${WORKDIR}/data.txt.bz2")

# Compress, keeping the input.
run("${BZIP2}" -k data.txt)
check("compress -k exits 0" r EQUAL 0)
check("compress -k writes data.txt.bz2" EXISTS "${WORKDIR}/data.txt.bz2")
check("compress -k keeps data.txt" EXISTS "${WORKDIR}/data.txt")
file(SHA256 "${WORKDIR}/data.txt.bz2" first_hash)

# Without -f an existing output is never overwritten.
file(WRITE "${WORKDIR}/data.txt.bz2" "do not touch")
run("${BZIP2}" -k data.txt)
check("compress over an existing output fails" NOT r EQUAL 0)
file(READ "${WORKDIR}/data.txt.bz2" content)
check("the existing output is left untouched" content STREQUAL "do not touch")

# With -f it is replaced.
run("${BZIP2}" -kf data.txt)
check("compress -kf exits 0" r EQUAL 0)
file(SHA256 "${WORKDIR}/data.txt.bz2" forced_hash)
check("compress -kf replaces the output" forced_hash STREQUAL first_hash)

# Integrity test of a good file.
run("${BZIP2}" -t data.txt.bz2)
check("-t on a good file exits 0" r EQUAL 0)

# Damaged files: -t and -qt must report failure (exit 2), and decompressing
# one must fail without leaving a partial output behind.
run("${CORRUPT}" flip data.txt.bz2 flipped.bz2)
check("made a copy with a flipped byte" r EQUAL 0)
run("${CORRUPT}" truncate data.txt.bz2 truncated.bz2)
check("made a truncated copy" r EQUAL 0)
foreach(bad flipped truncated)
    run("${BZIP2}" -t ${bad}.bz2)
    check("-t on the ${bad} file exits 2" r EQUAL 2)
    run("${BZIP2}" -qt ${bad}.bz2)
    check("-qt on the ${bad} file exits 2" r EQUAL 2)
    run("${BZIP2}" -dk ${bad}.bz2)
    check("decompressing the ${bad} file exits 2" r EQUAL 2)
    check("decompressing the ${bad} file leaves no output" NOT EXISTS "${WORKDIR}/${bad}")
endforeach()

# bzip2recover writes one file per block, and refuses to overwrite them.
run("${BZIP2RECOVER}" data.txt.bz2)
check("bzip2recover exits 0" r EQUAL 0)
check("bzip2recover writes rec00001data.txt.bz2" EXISTS "${WORKDIR}/rec00001data.txt.bz2")
string(FIND "${err}" "bzip2recover ${VERSION}:" pos)
check("bzip2recover prints version ${VERSION}" NOT pos EQUAL -1)
run("${BZIP2}" -t rec00001data.txt.bz2)
check("the recovered block passes -t" r EQUAL 0)
file(WRITE "${WORKDIR}/rec00001data.txt.bz2" "do not touch")
run("${BZIP2RECOVER}" data.txt.bz2)
check("bzip2recover over an existing output fails" NOT r EQUAL 0)
file(READ "${WORKDIR}/rec00001data.txt.bz2" content)
check("bzip2recover leaves the existing output untouched" content STREQUAL "do not touch")

# A path with a directory: the recovered blocks go next to the input. On
# Windows '/' is a valid separator too.
file(MAKE_DIRECTORY "${WORKDIR}/sub")
configure_file("${WORKDIR}/data.txt.bz2" "${WORKDIR}/sub/data.txt.bz2" COPYONLY)
run("${BZIP2RECOVER}" sub/data.txt.bz2)
check("bzip2recover sub/data.txt.bz2 exits 0" r EQUAL 0)
check("bzip2recover writes sub/rec00001data.txt.bz2" EXISTS "${WORKDIR}/sub/rec00001data.txt.bz2")

# An input whose name does not end in .bz2 gets the suffix added.
configure_file("${WORKDIR}/data.txt.bz2" "${WORKDIR}/sub/plain" COPYONLY)
run("${BZIP2RECOVER}" sub/plain)
check("bzip2recover sub/plain exits 0" r EQUAL 0)
check("bzip2recover writes sub/rec00001plain.bz2" EXISTS "${WORKDIR}/sub/rec00001plain.bz2")
# An input named just ".bz2" already ends in the suffix.
configure_file("${WORKDIR}/data.txt.bz2" "${WORKDIR}/sub/.bz2" COPYONLY)
run("${BZIP2RECOVER}" sub/.bz2)
check("bzip2recover sub/.bz2 writes sub/rec00001.bz2" EXISTS "${WORKDIR}/sub/rec00001.bz2")
if(WIN32)
    # The native separator and a drive-relative path.
    file(MAKE_DIRECTORY "${WORKDIR}/sub2")
    configure_file("${WORKDIR}/data.txt.bz2" "${WORKDIR}/sub2/data.txt.bz2" COPYONLY)
    run("${BZIP2RECOVER}" "sub2\\data.txt.bz2")
    check("bzip2recover sub2\\data.txt.bz2 exits 0" r EQUAL 0)
    check("bzip2recover writes sub2\\rec00001data.txt.bz2" EXISTS "${WORKDIR}/sub2/rec00001data.txt.bz2")
    string(SUBSTRING "${WORKDIR}" 0 2 drive)
    file(MAKE_DIRECTORY "${WORKDIR}/sub3")
    configure_file("${WORKDIR}/data.txt.bz2" "${WORKDIR}/sub3/data.txt.bz2" COPYONLY)
    execute_process(
        COMMAND "${BZIP2RECOVER}" "${drive}data.txt.bz2"
        WORKING_DIRECTORY "${WORKDIR}/sub3"
        INPUT_FILE "${WORKDIR}/empty-stdin"
        TIMEOUT 60
        RESULT_VARIABLE r OUTPUT_QUIET ERROR_QUIET)
    check("bzip2recover ${drive}data.txt.bz2 exits 0" r EQUAL 0)
    check("bzip2recover writes rec00001data.txt.bz2 for ${drive}data.txt.bz2"
          EXISTS "${WORKDIR}/sub3/rec00001data.txt.bz2")
endif()

# Sourceware bug 33276: a file name with control characters (here an escape
# sequence) must not reach the terminal as it is; it is shown with '?'.
string(ASCII 27 esc)
set(badname "esc${esc}[31mname.bz2")
foreach(prog BZIP2 BZIP2RECOVER)
    if(prog STREQUAL "BZIP2")
        run("${BZIP2}" -d "${badname}")
    else()
        run("${BZIP2RECOVER}" "${badname}")
    endif()
    check("${prog} with a missing file fails" NOT r EQUAL 0)
    string(FIND "${err}" "${esc}" pos)
    check("${prog} prints no escape character" pos EQUAL -1)
    string(FIND "${err}" "esc?[31mname.bz2" pos)
    check("${prog} shows the name with '?' for the escape" NOT pos EQUAL -1)
endforeach()
if(NOT WIN32)
    # The same for an existing file, refused because it has another hard link
    # (control characters are not valid in Windows file names).
    set(linked "esc${esc}[31mlinked.txt")
    file(WRITE "${WORKDIR}/${linked}" "linked data\n")
    file(CREATE_LINK "${WORKDIR}/${linked}" "${WORKDIR}/other-link.txt" RESULT link_result)
    if(link_result EQUAL 0)
        run("${BZIP2}" "${linked}")
        check("bzip2 refuses a file with another hard link" r EQUAL 1)
        string(FIND "${err}" "${esc}" pos)
        check("bzip2 prints no escape character for a linked file" pos EQUAL -1)
        string(FIND "${err}" "esc?[31mlinked.txt has 1 other link" pos)
        check("bzip2 shows the linked file's name with '?'" NOT pos EQUAL -1)
    endif()
endif()

# CVE-2026-42250: with one block header more than bzip2recover handles
# (BZ_MAX_HANDLED_BLOCKS = 50000) it used to write one element past its
# block tables before giving up. It must stop cleanly; under AddressSanitizer
# the old code fails this check.
run("${CORRUPT}" blocks 50001 many.bz2)
check("made a file with 50001 block headers" r EQUAL 0)
run("${BZIP2RECOVER}" many.bz2)
check("bzip2recover refuses too many blocks with exit 1" r EQUAL 1)
string(FIND "${err}" "appears to contain more than 50000 blocks" pos)
check("bzip2recover says there are too many blocks" NOT pos EQUAL -1)

if(FAILED)
    message(FATAL_ERROR "Some checks failed.")
endif()
file(REMOVE_RECURSE "${WORKDIR}")
