include(WaspAddFortranTest)


# wasp_add_fortran_test(tstHITInterpreter.f90)
tribits_add_executable_and_test(tstHITInterpreter
                       SOURCES tstHITInterpreter.f90
                       LINKER_LANGUAGE Fortran)
