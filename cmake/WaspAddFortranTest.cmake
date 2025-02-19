#----------------------------------*-CMake-*----------------------------------#
# Copyright 2025 UT-Battelle, LLC and WASP developers.
# See the top-level COPYRIGHT file for details.
#[=======================================================================[.rst:

WaspAddFortranTest
------------------

Build and add FORTRAN unit tests for WASP.

Commands
^^^^^^^^

.. command:: wasp_add_fortran_test

  Add a test:

    wasp_add_fortran_test(
      <filename>
      [DISABLE]
      )

    ``<filename>``
      Test source file name.

      ``DISABLE``
      Omit this test from the list of tests to run through CTest, but still
      build it to reduce the chance of code rot.

#]=======================================================================]

include_guard(GLOBAL)
INCLUDE(CMakeParseArguments)

#-----------------------------------------------------------------------------#
# wasp_add_fortran_test
#-----------------------------------------------------------------------------#

function(wasp_add_fortran_test SOURCE_FILE)

  cmake_parse_arguments(PARSE "DISABLE;" "TIMEOUT" "DEPLIBS" ${ARGN})
  if(PARSE_UNPARSED_ARGUMENTS)
    message(AUTHOR_WARNING "Unknown keywords given to wasp_add_fortran_test(): "
            "\"${PARSE_UNPARSED_ARGUMENTS}\"")
  endif()


  # Construct test and target name

  get_filename_component(_BASENAME "${SOURCE_FILE}" NAME_WE)
  set(_TARGET "${_BASENAME}")

  # Set up C++ test
  set(_EXE_NAME "$<TARGET_FILE:${_TARGET}>")
  set(_EXE_ARGS ${PARSE_ARGS})

  # Create the executable
  add_executable(${_TARGET} "${SOURCE_FILE}" ${PARSE_SOURCES})
  # Set its name to the one before prefix/extension
  set_property(TARGET "${_TARGET}" PROPERTY OUTPUT_NAME "${_BASENAME}")


  if("${SOURCE_FILE}" MATCHES "\\.[fF]90$")
    # On linux intel 2013, linking some fortran tests without specifying the
    # linker language gives a link error:
    # /usr/lib/../lib64/crt1.o: In function `_start':
    # (.text+0x20): undefined reference to `main'
    set_property(TARGET "${_TARGET}" PROPERTY LINKER_LANGUAGE "Fortran")
  endif()
  # If the test is disabled, omit it from CTest.
  set(_COMMON_PROPS)

  if(PARSE_DISABLE)
    list(APPEND _COMMON_PROPS DISABLED True)
  endif()

  if(_COMMON_PROPS AND _ADDED_TESTS)
    # Set common properties
    set_tests_properties(${_ADDED_TESTS} PROPERTIES ${_COMMON_PROPS})
  endif()

endfunction()

#-----------------------------------------------------------------------------#
