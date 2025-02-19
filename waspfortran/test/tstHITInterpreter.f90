
!
program hitinterpreter
    USE HITInterpreter_M, ONLY: DefaultHITInterpreter
    implicit none
    call testInterpreter()
    contains

subroutine testInterpreter()
    type(DefaultHITInterpreter) :: parser;

    integer :: nodeId
    call parser%initialize();

    if( .not.parser%parseString("key='value1 value2 value3'") ) then
        print *,"***Error : Failed parsing array!"
        stop 1
    end if
end subroutine
end program

