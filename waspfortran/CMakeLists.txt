##---------------------------------------------------------------------------##
## waspfortran/CMakeLists.txt
## Robert A. Lefebvre
## Wednesday February 19 2025
##---------------------------------------------------------------------------##
## Copyright (C) 2025 Oak Ridge National Laboratory, UT-Battelle, LLC.
##---------------------------------------------------------------------------##
## CMAKE for waspfortran
##---------------------------------------------------------------------------##
include(WaspAddCompilerFlags)

TRIBITS_SUBPACKAGE(fortran)
enable_language(Fortran)

##---------------------------------------------------------------------------##
## HEADER AND SOURCE FILES
##---------------------------------------------------------------------------##

# C headers
FILE(GLOB HEADERS *.h
    )

# Interface files
SET(SOURCES
  DiagnosticInterface.cpp
  DiagnosticVectorInterface.cpp
  HITInterpreterInterface.cpp
  HITNodeViewInterface.cpp
  IntVectorInterface.cpp
  RealVectorInterface.cpp
  TOMLInterpreterInterface.cpp
  TOMLNodeViewInterface.cpp
  DataObjectInterface.cpp
  UtilsInterface.cpp
)

install(FILES ${HEADERS}
  DESTINATION include/waspfortran
)

list(APPEND SOURCES ${SOURCES})
#
# Supplement compiler flags
#
WASP_ADD_Fortran_FLAGS(
  -ffree-line-length-none
  )
##---------------------------------------------------------------------------##
## PACKAGE TARGETS AND INSTALL
##---------------------------------------------------------------------------##

TRIBITS_ADD_LIBRARY(
  waspfortran_cbindings
  SOURCES ${SOURCES}
  NOINSTALLHEADERS ${HEADERS})


INCLUDE_DIRECTORIES(${CMAKE_CURRENT_BINARY_DIR})

SET(FSOURCE
  Diagnostic_I.f90
  Diagnostic_M.f90
  DiagnosticVector_I.f90
  DiagnosticVector_M.f90
  HITInterpreter_I.f90
  HITInterpreter_M.f90
  HITNodeView_I.f90
  HITNodeView_M.f90
  IntVector_I.f90
  IntVector_M.f90
  RealVector_I.f90
  RealVector_M.f90
  TOMLInterpreter_I.f90
  TOMLInterpreter_M.f90
  TOMLNodeView_I.f90
  TOMLNodeView_M.f90
  DataObject_I.f90
  DataObject_M.f90
  Utils_I.f90
  Utils_M.f90
)


TRIBITS_ADD_LIBRARY(waspfortran
      SOURCES ${FSOURCE}
      DEPLIBS waspfortran_cbindings)

SET_TARGET_PROPERTIES(waspfortran
     PROPERTIES  LINKER_LANGUAGE  Fortran )
#Assuming we use intel, I am not sure what the equivalent is for mingw
if (WIN32)
  target_compile_options(waspfortran PRIVATE "/Qexports")
endif()

# Module files are not present at the time of configuration
# so glob and copy them at the time of installation.
# However, the CMAKE_CURRENT_BINARY_DIR at the time of install
# is no longer this package's directory, so include waspfortan
INSTALL(CODE [[
     FILE(GLOB _mod_files "${CMAKE_CURRENT_BINARY_DIR}/waspfortran/*.mod")
     FILE(COPY ${_mod_files} DESTINATION "${CMAKE_INSTALL_PREFIX}/lib/")
     ]])

# Add test directory
TRIBITS_ADD_TEST_DIRECTORIES(test)

TRIBITS_SUBPACKAGE_POSTPROCESS()
