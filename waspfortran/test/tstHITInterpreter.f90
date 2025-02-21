
!
program hitinterpreter
    USE HITInterpreter_M, ONLY: DefaultHITInterpreter
    USE Diagnostic_M
    USE DiagnosticVector_M
    implicit none
    call testInterpreter()
    call testDiagnostic()
    contains

subroutine testInterpreter()
    implicit none
    type(DefaultHITInterpreter) :: parser;

    call parser%initialize();

    if( .not.parser%parseString("key='value1 value2 value3'") ) then
        print *,"***Error : Failed parsing array!"
        stop 1
    end if
    call parser%destroy()
end subroutine

subroutine testDiagnostic()
    implicit none
    type(DefaultHITInterpreter) :: parser;
    type(DiagnosticVector) :: diagnostics
    type(Diagnostic) :: diag
    integer(C_SIZE_T) :: index
    character(len=256) :: buffer

    call parser%initialize();
    ! Parse data containing a syntax error (missing key)
    if (parser%parseString(C_NEW_LINE//"key=value1 =value2")) then
        print *,"Expected failure!"
        stop 1
    end if
    call parser%error_diagnostics(diagnostics)
    if (diagnostics%size() /= 1) then
        print *, "Expected 1 diagnostic, found",diagnostics%size()
        stop 1
    end if
    index = 1
    call diagnostics%at(diag,index)

    call diag%str(buffer)
    if ("stream input:2.12: syntax error, unexpected invalid token"//C_NEW_LINE /= trim(buffer)) then
        print *, "unexpected error produced!"
        print *, "'"//trim(buffer)//"'"
        stop 1
    end if
    if (diag%start_line() /= 2) then
        print *, "unexpected start line number, ", diag%start_line()
        stop 1
    end if
    if (diag%start_column() /= 12) then
        print *, "unexpected start column number, ", diag%start_column()
        stop 1
    end if
    if (diag%end_line() /= 2) then
        print *, "unexpected end line number, ", diag%end_line()
        stop 1
    end if
    if (diag%end_column() /= 13) then
        print *, "unexpected end column number, ", diag%end_column()
        stop 1
    end if
    call parser%destroy()
end subroutine
end program

