
tribits_add_executable_and_test(tstHITInterpreter
                       SOURCES tstHITInterpreter.f90
                       LINKER_LANGUAGE Fortran)
tribits_add_executable_and_test(tstTOMLInterpreter
                       SOURCES tstTOMLInterpreter.f90
                       LINKER_LANGUAGE Fortran)
tribits_add_executable_and_test(tstObject
                       SOURCES tstObject.f90
                       LINKER_LANGUAGE Fortran)
tribits_add_executable_and_test(tstVectors
                       SOURCES tstVectors.f90
                       LINKER_LANGUAGE Fortran)                       
tribits_add_executable_and_test(tstExampleProgram
                       SOURCES tstExampleProgram.f90
                       LINKER_LANGUAGE Fortran)
