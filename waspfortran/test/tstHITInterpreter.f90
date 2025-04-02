
!
program hitinterpreter
    USE HITInterpreter_M, ONLY: DefaultHITInterpreter
    USE Diagnostic_M
    USE DiagnosticVector_M
    USE HITNodeView_M
    implicit none
    call testInterpreter()
    call testDiagnostic()
    call testEmptyFile()
    call testNodeView
    ! call exampleProgramInputProcessor()
    contains

recursive subroutine traverseNode(node)
    implicit none
    type(HITNodeView) :: node, child
    integer(C_SIZE_T) :: i
    character(len=256) :: buffer, data
    call child%initialize()
    do i=1, node%child_count()
        call node%child_at(child, i)
        call child%name(buffer)
        if (child%is_leaf()) then
            ! Obtain the data of this node
            call child%data(data)
            print *, "LeafNode ",i, "name : ", trim(buffer), " with data of '"//trim(data)//"'"
        else
            print *, "Node ",i, "name : ", trim(buffer)
        end if
        call traverseNode(child)
    end do
    call child%destroy()
end subroutine

recursive subroutine traverseNodeViaIndex(interp, node_index)
    implicit none
    type(DefaultHITInterpreter) :: interp;
    integer(C_SIZE_T) :: node_index, child_index, i
    character(len=256) :: buffer, data

    do i=1, interp%child_count(node_index)
        child_index = interp%child_at(node_index, i)
        call interp%name(buffer, child_index)
        if (interp%is_leaf(child_index)) then
            ! Obtain the data of this node
            call interp%data(data, child_index)
            print *, "Index traversal LeafNode ",i, "name : ", trim(buffer), " with data of '"//trim(data)//"'"
        else
            print *, "Index traversal Node ",i, "name : ", trim(buffer)
        end if
        call traverseNodeViaIndex(interp, child_index)
    end do
end subroutine
subroutine exampleProgramInputProcessor()
    implicit none
    type(DefaultHITInterpreter) :: interp
    type(HITNodeView) :: node
    integer(C_SIZE_T) :: node_index

    call interp%initialize();

    ! Ensure parsing was successful
    if( .not.interp%parseString("# Simple input with an object"//C_NEW_LINE// &
"[object] "//C_NEW_LINE// &
"    pi = 3.14159"//C_NEW_LINE// &
"    e = 2.78 int=37"//C_NEW_LINE// &
"    str=text"//C_NEW_LINE// &
"    array='1 2"//C_NEW_LINE// &
"           3 4"//C_NEW_LINE// &
"           5 6'"//C_NEW_LINE// &
"    [nested] ip=95141.3 tni=73 rts=txet[]"//C_NEW_LINE// &
"[]") ) then
        print *,"***Error : Failed parsing array!"
        stop 1
    end if
    ! Root node, containing children comment and object
    node_index = interp%root_index()

   ! Go do something with the valid parse tree
    call traverseNodeViaIndex(interp, node_index)
    ! Create memory for node
    call node%initialize()
    call interp%root(node)
    call traverseNode(node)
    call node%destroy()
    call interp%destroy()
end subroutine

subroutine testInterpreter()
    implicit none
    type(DefaultHITInterpreter) :: interp;
    integer(C_SIZE_T) :: node_index, decl_index, value_index
    integer(C_INT) :: value
    real(C_DOUBLE) :: rvalue
    character(len=256) :: data
    logical(C_BOOL) :: ok
    print *, " -- testInterpreter"
    call interp%initialize();
    ! Interpret the given document into a parse tree
    ! key = ' 1 2 3.14159 ' becomes the tree
    ! (Output from hitlist)
    ! /
    ! /key
    ! /key/decl (key)
    ! /key/= (=)
    ! /key/' (')
    ! /key/value (1)
    ! /key/value (2)
    ! /key/value (3.14159)
    ! /key/' (')

    if( .not.interp%parseString("key='1 2 3.14159'") ) then
        print *,"***Error : Failed parsing array!"
        stop 1
    end if
    node_index = interp%root_index()
    ! Test valid root is not null
    if (interp%is_null(node_index)) then
        print *, "ROOT SHOULD NOT BE NULL with index of", node_index
        stop 1
    end if

    ! Test reconstruction of parse tree into original document
    call interp%data(data, node_index)
    if (trim(data) /= "key='1 2 3.14159'") then
        print *, "Input data reconstruction is not as expected! '"//trim(data)//"'"
        stop 1
    end if
    if (interp%child_count(node_index) /= 1) then
        print *, "Unexpected child count, ", interp%child_count(node_index)
        stop 1
    end if
    node_index = interp%root_index()

    node_index = interp%child_at(node_index, 1_8)
    ! Key should have 7 children [decl, assign, quote, v1, v2, v3 quote]
    if (interp%child_count(node_index) /= 7) then
        print *, "Unexpected key child count, ", interp%child_count(node_index)
        stop 1
    end if
    ! First child is the declarator and should be decorative
    decl_index = interp%child_at(node_index, 1_8)
    if (.not.interp%is_decorative(decl_index)) then
        print *, "Error! Declarator should be decorative type"
        stop 1
    end if

    ! Child 5 is an integer (2), lets check its value
    value_index = interp%child_at(node_index, 5_8)
    ! Ensure integer is not decorative
    if (interp%is_decorative(value_index)) then
        print *, "Error! Integer should not be decorative!"
        stop 1
    end if

    ! Ensure integer is value 2
    if (interp%to_int(value_index) /= 2) then
        print *, "Error! Integer value should be 2 not ",interp%to_int(value_index)
        stop 1
    end if
    ! Ensure declarator (a string) fails to convert to an integer
    value = interp%to_checked_int(decl_index, ok)
    if (ok) then
        print *, "Error! Declarator should have failed to convert to an integer! Converted value is ", value
        stop 1
    end if

    ! Ensure declarator (a string) fails to convert to a double
    rvalue = interp%to_checked_double(decl_index, ok)
    if (ok) then
        print *, "Error! Declarator should have failed to convert to an double! Converted value is ", rvalue
        stop 1
    end if

    ! Child 6 is double (3.14159), lets check its value
    value_index = interp%child_at(node_index, 6_8)
    ! Ensure double is expected value, within 1e-8 tolerance
    if (ABS(interp%to_double(value_index)-3.14599999999) < 1e-8 ) then
        print *, "Error! Double value should be 3.149 not ",interp%to_double(value_index)
        stop 1
    end if

    call interp%destroy()
    print *, "--- completed"
end subroutine

subroutine testDiagnostic()
    implicit none
    type(DefaultHITInterpreter) :: interp;
    type(DiagnosticVector) :: diagnostics
    type(Diagnostic) :: diag
    integer(C_SIZE_T) :: index
    character(len=256) :: buffer
    print *, " -- testDiagnostic"
    call interp%initialize();
    ! Parse data containing a syntax error (missing key)
    if (interp%parseString(C_NEW_LINE//"key=value1 =value2")) then
        print *,"Expected failure!"
        stop 1
    end if

    ! test the root node is not null - parsed key data
    if (interp%is_null(interp%root_index())) then
        print *, "Failed parse should still have a valid root node with index of ", interp%root_index()
        stop 1
    end if

    call interp%error_diagnostics(diagnostics)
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
    call interp%destroy()
    print *, "--- completed"
end subroutine
subroutine testEmptyFile()
    implicit none
    type(DefaultHITInterpreter) :: interp;
    print *, " -- testEmptyFile"
    call interp%initialize();
    ! Parse data containing a syntax error (missing key)
    if (.not.interp%parseString("")) then
        print *,"unexpected failure!"
        stop 1
    end if
    ! test the root node is null
    if (.not.interp%is_null(interp%root_index())) then
        print *, "Failed parse should have a null root node with index of ", interp%root_index()
        stop 1
    end if
    call interp%destroy()
    print *, "--- completed"
end subroutine

subroutine testNodeView()
    implicit none
    type(DefaultHITInterpreter) :: interp;
    type(HITNodeView) :: node, child, decl
    integer(C_INT) :: value
    real(C_DOUBLE) :: rvalue
    character(len=256) :: data
    logical(C_BOOL) :: ok
    print *, " -- testNodeView"
    call interp%initialize();
    ! Interpret the given document into a parse tree
    ! key = ' 1 2 3.14159 ' becomes the tree
    ! (Output from hitlist)
    ! /
    ! /key
    ! /key/decl (key)
    ! /key/= (=)
    ! /key/' (')
    ! /key/value (1)
    ! /key/value (2)
    ! /key/value (3.14159)
    ! /key/' (')

    if( .not.interp%parseString("key='1 2 3.14159'") ) then
        print *,"***Error : Failed parsing array!"
        stop 1
    end if
    ! Allocate node memory
    call node%initialize()
    call interp%root(node)

    ! Test valid root is not null
    if (node%is_null()) then
        print *, "ROOT SHOULD NOT BE NULL"
        stop 1
    end if

    ! Test reconstruction of parse tree into original document
    call node%data(data)
    if (trim(data) /= "key='1 2 3.14159'") then
        print *, "Input data reconstruction is not as expected! '"//trim(data)//"'"
        stop 1
    end if
    if (node%child_count() /= 1) then
        print *, "Unexpected child count, ", node%child_count()
        stop 1
    end if

    ! Re-use current node memory for examining 'key' node
    call node%child_at(node, 1_8)
    ! Key should have 7 children [decl, assign, quote, v1, v2, v3 quote]
    if (node%child_count() /= 7) then
        print *, "Unexpected key child count, ", node%child_count()
        stop 1
    end if
    ! First child is the declarator and should be decorative
    ! Allocated declarator node memory
    call decl%initialize()
    call node%child_at(decl, 1_8)
    if (.not.decl%is_decorative()) then
        print *, "Error! Declarator should be decorative type"
        stop 1
    end if

    ! Child 5 is an integer (2), lets check its value
    ! Allocate value/child node
    call child%initialize()
    call node%child_at(child, 5_8)
    ! Ensure integer is not decorative
    if (child%is_decorative()) then
        print *, "Error! Integer should not be decorative!"
        stop 1
    end if

    ! Ensure integer is value 2
    if (child%to_int() /= 2) then
        print *, "Error! Integer value should be 2 not ",child%to_int()
        stop 1
    end if
    ! Ensure declarator (a string) fails to convert to an integer
    value = decl%to_checked_int(ok)
    if (ok) then
        print *, "Error! Declarator should have failed to convert to an integer! Converted value is ", value
        stop 1
    end if

    ! Ensure declarator (a string) fails to convert to a double
    rvalue = decl%to_checked_double(ok)
    if (ok) then
        print *, "Error! Declarator should have failed to convert to an double! Converted value is ", rvalue
        stop 1
    end if

    ! Child 6 is double (3.14159), lets check its value
    call node%child_at(child, 6_8)
    ! Ensure double is expected value, within 1e-8 tolerance
    if (ABS(child%to_double()-3.14599999999) < 1e-8 ) then
        print *, "Error! Double value should be 3.149 not ",child%to_double()
        stop 1
    end if
    call child%destroy()
    call node%destroy()
    call decl%destroy()
    call interp%destroy()
    print *, "--- completed"
end subroutine
end program

