include(WaspAddFortranTest)


# wasp_add_fortran_test(tstHITInterpreter.f90)
tribits_add_executable(tstHITInterpreter
                       SOURCES tstHITInterpreter.f90
                       LINKER_LANGUAGE Fortran)
