
!
program tomlinterpreter
    USE TOMLInterpreter_M, ONLY: DefaultTOMLInterpreter
    USE Diagnostic_M
    USE DiagnosticVector_M
    USE DataObject_M

    implicit none
    call testComplex()
    contains
subroutine dumpDiagnostic(interp)
    implicit none
    type(DefaultTOMLInterpreter) :: interp;
    type(DiagnosticVector) :: diagnostics
    type(Diagnostic) :: diag
    integer(C_SIZE_T) :: index
    character(len=256) :: buffer
    call interp%error_diagnostics(diagnostics)
    do index = 1, diagnostics%size()
        call diagnostics%at(diag, index)        
        call diag%str(buffer)
        print *, trim(buffer)
    end do
end subroutine

subroutine testComplex()
    implicit none
    type(DefaultTOMLInterpreter) :: interp
    type(DataObject) :: object
    type(DataArray) :: array
    character(len=12) :: buffer
    integer :: i

    call interp%initialize();

    ! Ensure parsing was successful
    if( .not.interp%parseString("# Simple input with an x"//C_NEW_LINE// &
"[x] "//C_NEW_LINE// &
"    pi = 3.14159"//C_NEW_LINE// &
"    e = 2.78 int=37"//C_NEW_LINE// &
"    str='text'"//C_NEW_LINE// &
"    array=[1, 2,"//C_NEW_LINE// &
"           3, 4,"//C_NEW_LINE// &
"           5, 6]"//C_NEW_LINE// &
"[x.nested] ip=95141.3 tni=73 rts='txet'"//C_NEW_LINE// &
"") ) then
        print *,"***Error : Failed parsing input with various constructs!"
        stop 1
    end if
    
    ! Ensure object generation is successful 
    if (.not.interp%generate_object()) then
        print *, "Object generation failed!"
        call dumpDiagnostic(interp)
        stop 1
    end if
    call interp%object(object)
    if(.not.object%has_object("x")) then
        print *, "x should exist!"
        stop 1
    end if
    if(object%has_primitive("x")) then
        print *, "x should not exist as a primitive!"
        stop 1
    end if
    ! Get x table/object
    call object%get_object(object, "x")
    if(.not.object%has_double("pi")) then
        print *, "x.pi should exist!"
        stop 1
    end if
    if(.not.object%has_double("e")) then
        print *, "x.e should exist as a double!"
        stop 1
    end if
    if(.not.object%has_primitive("e")) then
        print *, "x.e should exist as a primitive!"
        stop 1
    end if
    if(.not.object%has_number("e")) then
        print *, "x.e should exist as a number!"
        stop 1
    end if
    if(ABS(object%to_double("e")-2.78) < 1e-8) then
        print *, "x.e should be 2.78 not ",object%to_double("e")
        stop 1
    end if
    if(.not.object%has_int("int")) then
        print *, "x.int should exist as an integer!"
        stop 1
    end if
    if(object%to_int("int") /= 37) then
        print *, "x.int should be 37 not ",object%to_int("int")
        stop 1
    end if

    if (.not.object%has_array("array")) then
        print *, "x.array should exist!"
        stop 1
    end if
    call object%get_array(array, "array")
    if (array%size() /= 6) then
        print *, "x.array should have a size of 6, not ",array%size()
        stop 1
    end if
    do i = 1, array%size()
        if (array%is_array(i)) then
            print *, "x.array entry at ",i," should not be an array!"
            stop 1
        end if
        if (array%is_object(i)) then
            print *, "x.array entry at ",i," should not be an object!"
            stop 1
        end if
        if (array%is_double(i)) then
            print *, "x.array entry at ",i," should not be a double!"
            stop 1
        end if
        if (array%is_bool(i)) then
            print *, "x.array entry at ",i," should not be a bool!"
            stop 1
        end if
        if (.not.array%is_number(i)) then
            print *, "x.array entry at ",i," should be a number!"
            stop 1
        end if
        if (.not.array%is_int(i)) then
            print *, "x.array entry at ",i," should be an integer!"
            stop 1
        end if
        if (array%to_int(i) /= i) then
            print *, "x.array entry at ",i," should be ",i, "but is ",array%to_int(i)
            stop 1
        end if 
    end do

    ! Check for x.nested
    if(.not.object%has_object("nested")) then
        print *, "x.nested should exist!"
        stop 1
    end if
    
    call object%get_object(object, "nested")

    if(object%contains("pi")) then
        print *, "x.nested.pi should not exist!"
        stop 1
    end if
    if(.not.object%has_double("ip")) then
        print *, "x.nested.ip should exist as a double!"
        stop 1
    end if
    if(.not.object%has_int("tni")) then
        print *, "x.nested.tni should exist as an integer!"
        stop 1
    end if
    if(.not.object%has_string("rts")) then
        print *, "x.nested.rts should exist as a string!"
        stop 1
    end if
    call object%get_string(buffer, "rts")
    if ("txet" /= trim(buffer)) then
        print *, "x.nested.rts should exist as a string!"
        stop 1
    end if
    call interp%destroy()
end subroutine

end program

