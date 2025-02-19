
!
program hitinterpreter
    use HITInterpreter_M;
    implicit none
    call testInterpreter()
    contains

subroutine testInterpreter()
    type(SON) :: parser;
    type(SONNode) :: document;
    type(SONNode) :: aNode;
    type(SONNode) :: idNode;
    type(SONNodeList) :: children;
    integer :: nodeId
    call parser%initialize();

    if( .not.parser%parseString("key='value1 value2 value3'") ) then
        print *,"***Error : Failed parsing array!"
        stop 1
    end if
end subroutine
end program

