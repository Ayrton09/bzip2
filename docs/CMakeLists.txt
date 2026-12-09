# The HTML manual, built from manual.xml with xsltproc and the DocBook XSL
# stylesheets (found through the system XML catalog, e.g. the docbook-xsl
# package). The PDF and PostScript manuals used PassiveTeX (pdfxmltex), which
# current distributions no longer ship, so they are not built.

find_program(XSLTPROC_EXECUTABLE xsltproc)
find_program(PERL_EXECUTABLE perl)
if(NOT XSLTPROC_EXECUTABLE OR NOT PERL_EXECUTABLE)
    message(FATAL_ERROR "ENABLE_DOCS needs xsltproc and perl.")
endif()

set(_docs_src
    ${CMAKE_CURRENT_SOURCE_DIR}/manual.xml
    ${CMAKE_CURRENT_SOURCE_DIR}/entities.xml
    ${CMAKE_CURRENT_SOURCE_DIR}/format.pl
    ${CMAKE_CURRENT_SOURCE_DIR}/bz-common.xsl
    ${CMAKE_CURRENT_SOURCE_DIR}/bz-html.xsl
    ${CMAKE_CURRENT_SOURCE_DIR}/bzip.css)
set(_work ${CMAKE_CURRENT_BINARY_DIR}/work)
file(MAKE_DIRECTORY ${_work})

add_custom_command(
    OUTPUT ${CMAKE_CURRENT_BINARY_DIR}/manual.html
    COMMAND ${CMAKE_COMMAND} -E make_directory ${_work}
    COMMAND ${CMAKE_COMMAND} -E copy_if_different ${_docs_src} ${_work}
    COMMAND ${PERL_EXECUTABLE} format.pl manual.xml manual.fmt
    COMMAND ${XSLTPROC_EXECUTABLE} --nonet --xinclude
            -o ${CMAKE_CURRENT_BINARY_DIR}/manual.html bz-html.xsl manual.fmt
    WORKING_DIRECTORY ${_work}
    DEPENDS ${_docs_src}
    COMMENT "Generating manual.html"
    VERBATIM)
add_custom_target(bzip2_docs ALL DEPENDS ${CMAKE_CURRENT_BINARY_DIR}/manual.html)

if(BZIP2_INSTALL)
    install(FILES
        ${CMAKE_CURRENT_BINARY_DIR}/manual.html
        ${CMAKE_CURRENT_SOURCE_DIR}/bzip.css
        DESTINATION ${CMAKE_INSTALL_DOCDIR})
endif()
