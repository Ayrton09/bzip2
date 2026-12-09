if(BZIP2_INSTALL AND ENABLE_APP)
    install(
        FILES bzip2.1
        DESTINATION ${CMAKE_INSTALL_MANDIR}/man1)
    if(NOT WIN32)
        install(
            FILES bzgrep.1 bzdiff.1 bzmore.1
            DESTINATION ${CMAKE_INSTALL_MANDIR}/man1)
    endif()
endif()
