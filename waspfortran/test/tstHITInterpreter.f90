
!
program hitinterpreter
    USE HITInterpreter_M, ONLY: DefaultHITInterpreter
    USE Diagnostic_M
    USE DiagnosticVector_M
    USE HITNodeView_M
    USE Utils_M
    implicit none
    call testInterpreter()
    call testDiagnostic()
    call testEmptyFile()
    call testNodeView()
    call testNodeIterator()
    call testFileIncludeBasic()
    ! call exampleProgramInputProcessor()
    ! call statsbenchmark()
    contains

recursive subroutine calculateParseTreeStatistics(node, stats, currentDepth)
    implicit none
    type(HITNodeView) :: node, child
    type(ParseTreeStats) :: stats
    integer(C_INT) :: currentDepth
    integer(C_SIZE_T) :: i, length
    logical(C_BOOL) :: isDecorative
    character(len=100) :: buffer

    call stats%incrementTotalNodeCount()
    call stats%updateMaxDepth(currentDepth)

    isDecorative = node%is_decorative()
    if (isDecorative) call stats%incrementDecorativeNodeCount()

    if (node%is_leaf()) then
        call stats%incrementLeafNodeCount()

        if (isDecorative) call stats%incrementDecorativeLeafNodeCount()
        call node%data(buffer)
        length = len(trim(buffer))
        call stats%updateLeafDataLengths(length)
    else
        if (isDecorative) call stats%incrementDecorativeNonLeafNodeCount()
        call child%initialize()
        do i = 1, node%child_count()
            call node%child_at(child, i)
            call calculateParseTreeStatistics(child, stats, currentDepth+1)
        enddo
        call child%destroy()
    endif
end subroutine
subroutine statsbenchmark()
    implicit none
    type(DefaultHITInterpreter) :: interp;
    type(HITNodeView) :: node, child
    type(ParseTreeStats) :: stats
    character(len=256) :: path

    print *, " -- statsbenchmark"
    call interp%initialize();
    call get_command_argument(1, path)
    print *, "Benchmarking "//trim(path)
    if( .not.interp%parseFile(trim(path)) ) then
        print *,"***Error : Failed  array!"
        stop 1
    end if

    ! Allocate node, stats memory
    call node%initialize()
    call stats%initialize()
    call interp%root(node)
    call calculateParseTreeStatistics(node, stats, 0)
    call stats%print()

    call stats%destroy()
    call node%destroy()
    call interp%destroy()
end subroutine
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

recursive subroutine traverseNodeIterator(node)
    implicit none
    type(HITNodeView) :: node, child
    type(HITNodeIterator) :: iterator
    integer(C_SIZE_T) :: i
    character(len=256) :: buffer, data
    ! Allocate iterator and child node memory
    call iterator%initialize()
    call child%initialize()
    call node%begin(iterator)
    do while(iterator%valid())
        call iterator%get(child)
        call child%name(buffer)
        if (child%is_leaf()) then
            ! Obtain the data of this node
            call child%data(data)
            print *, "Iteratored LeafNode name : ", trim(buffer), " with data of '"//trim(data)//"'"
        else
            print *, "Iteratored Node name : ", trim(buffer)
        end if
        ! Recurse
        call traverseNodeIterator(child)
        ! Iterate to next child of node
        call iterator%next()
    end do
    call child%destroy()
    call iterator%destroy()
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
        print *,"***Error : Failed parsing input with various constructs!"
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
    call traverseNodeIterator(node)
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
        print *,"***Error : Failed parsing key-array!"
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
        print *,"***Error : Failed parsing key-array!"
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

    ! Test name
    if (.not.node%is_named("key")) then
        print *, "Error! Node should be named 'key'!"
        stop 1
    end if
    ! Test different length - short
    if (node%is_named("k")) then
        print *, "Error! Node should not be named 'k'!"
        stop 1
    end if
    if (node%is_named("not-key")) then
        print *, "Error! node should not be named 'not-key'!"
        stop 1
    end if
    if (.not.node%is_named_ignore_case("KEY")) then
        print *, "Error! node should be named 'KEY' case insensitive!"
        stop 1
    end if
    if (node%is_named_ignore_case("K")) then
        print *, "Error! node should not be named 'K' case insensitive!"
        stop 1
    end if

    if (.not.node%name_starts_with_ignore_case("K")) then
        print *, "Error! node should start with 'K' case insensitive!"
        stop 1
    end if

    if (node%name_starts_with("K")) then
        print *, "Error! node should start with 'K' case sensitive!"
        stop 1
    end if

    if (node%is_named_ignore_case("NOT-KEY")) then
        print *, "Error! Node should not be named 'NOT-KEY' cas insentitive!"
        stop 1
    end if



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
        print *, "Error! Declarator should be decorative type!"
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

subroutine testNodeIterator()
    implicit none
    type(DefaultHITInterpreter) :: interp;
    type(HITNodeView) :: node, child, decl
    type(HITNodeIterator) :: iterator
    integer :: i
    ! Is key-node's children at associated index decorative or data
    !                                                         'decl' '='     '\''   '1.0'    '2.0'   '3.141592' '\''
    logical(C_BOOL), dimension(7) :: expected_decorative = (/.TRUE., .TRUE., .TRUE.,.FALSE., .FALSE., .FALSE.,       .TRUE./)
    real(C_DOUBLE), dimension(7) :: expected_values =      (/ 0.0_8,   0.0_8,    0.0_8,    1.0_8,     2.0_8,    3.141592_8, 0.0_8/)
    real(C_DOUBLE) :: rvalue
    character(len=256) :: data
    logical(C_BOOL) :: ok

    print *, " -- testNodeIterator"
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

    if( .not.interp%parseString("key='1 2 3.141592'") ) then
        print *,"***Error : Failed parsing key-array!"
        stop 1
    end if
    ! Allocate node and iterator memory
    call iterator%initialize()
    call node%initialize()
    call interp%root(node)

    ! Test valid root is not null
    if (node%is_null()) then
        print *, "ROOT SHOULD NOT BE NULL"
        stop 1
    end if
    ! Test unassigned iterator is not valid
    if (iterator%valid()) then
        print *, "UNASSIGNED ITERATOR SHOULD BE INVALID!"
        stop 1
    end if

    ! Assign iterator to beginning of document root (node)'s children
    call node%begin(iterator)
    if (.NOT.iterator%valid()) then
        print *, "ASSIGNED ITERATOR SHOULD BE VALID!"
        stop 1
    end if

    ! Allocate working node memory for child nodes
    call child%initialize()
    call iterator%get(child)
    if (child%is_null()) then
        print *, "CHILD NODE (key) SHOULD NOT BE NULL!"
        stop 1
    end if

    ! Check key node's child count
    if (child%child_count() /= 7) then
        print *, "Unexpected child count, ", node%child_count()
        stop 1
    end if

    ! Reassign iterator to key-node's children
    call child%begin(iterator)
    if (.NOT.iterator%valid()) then
        print *, "ASSIGNED ITERATOR SHOULD BE VALID!"
        stop 1
    end if

    i = 1
    do while(iterator%valid())
        call iterator%get(child)
        ! Test node is never null
        if (child%is_null()) then
            print *, "Error! Iterated child node at index",i, "should not be null!"
            stop 1
        end if
        if (child%is_decorative() .neqv. expected_decorative(i)) then
            print *, "Error! Iterated child node at index",i, " decoration should be", expected_decorative(i), "but is ",child%is_decorative()
            stop 1
        endif
        if (ABS(child%to_double()-expected_values(i)) > 1e-8) then
            print *, "Error! Double value should be",expected_values(i)," not ",child%to_double(), "delta of ", child%to_double()-expected_values(i)
            stop 1
        end if
        call iterator%next()
        i = i + 1
    end do
    ! Iterate 7 times but 8 increments
    if (i /= 8) then
        print *, "Error! Failed to iterator over all child nodes of 'key'. Iterated ",i
        stop 1
    end if


    call child%destroy()
    call node%destroy()
    call iterator%destroy()
    call interp%destroy()
    print *, "--- completed"
end subroutine

subroutine testFileIncludeBasic()
    implicit none
    type(DefaultHITInterpreter) :: interp;
    type(HITNodeView) :: node, child, decl
    type(HITNodeIterator) :: iterator
    integer :: i, io

    ! Is key-node's children at associated index decorative or data
    !                                                         'decl' '='     '\''   '1.0'    '2.0'   '3.141592' '\''
    logical(C_BOOL), dimension(7) :: expected_decorative = (/.TRUE., .TRUE., .TRUE.,.FALSE., .FALSE., .FALSE.,       .TRUE./)
    real(C_DOUBLE), dimension(7) :: expected_values =      (/ 0.0_8,   0.0_8,    0.0_8,    1.0_8,     2.0_8,    3.141592_8, 0.0_8/)
    real(C_DOUBLE) :: rvalue
    character(len=256) :: data
    logical(C_BOOL) :: ok

    print *, " -- testFileIncludeBasic"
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

    ! Create the included file
    open(newunit=io, file="key-value.i", status="replace", action="write")
    write(io, *) "key='1 2 3.141592'"
    close(io)

    if( .not.interp%parseString("!include key-value.i") ) then
        print *,"***Error : Failed parsing include of key-array!"
        stop 1
    end if

    ! Everything that follows should be identical to regular test
    ! Allocate node and iterator memory
    call iterator%initialize()
    call node%initialize()
    call interp%root(node)

    ! Test valid root is not null
    if (node%is_null()) then
        print *, "ROOT SHOULD NOT BE NULL"
        stop 1
    end if
    ! Test unassigned iterator is not valid
    if (iterator%valid()) then
        print *, "UNASSIGNED ITERATOR SHOULD BE INVALID!"
        stop 1
    end if

    ! Assign iterator to beginning of document root (node)'s children
    call node%begin(iterator)
    if (.NOT.iterator%valid()) then
        print *, "ASSIGNED ITERATOR SHOULD BE VALID!"
        stop 1
    end if

    ! Allocate working node memory for child nodes
    call child%initialize()
    call iterator%get(child)
    if (child%is_null()) then
        print *, "CHILD NODE (key) SHOULD NOT BE NULL!"
        stop 1
    end if

    ! Check key node's child count
    if (child%child_count() /= 7) then
        print *, "Unexpected child count, ", node%child_count()
        stop 1
    end if

    ! Reassign iterator to key-node's children
    call child%begin(iterator)
    if (.NOT.iterator%valid()) then
        print *, "ASSIGNED ITERATOR SHOULD BE VALID!"
        stop 1
    end if

    i = 1
    do while(iterator%valid())
        call iterator%get(child)
        ! Test node is never null
        if (child%is_null()) then
            print *, "Error! Iterated child node at index",i, "should not be null!"
            stop 1
        end if
        if (child%is_decorative() .neqv. expected_decorative(i)) then
            print *, "Error! Iterated child node at index",i, " decoration should be", expected_decorative(i), "but is ",child%is_decorative()
            stop 1
        endif
        if (ABS(child%to_double()-expected_values(i)) > 1e-8) then
            print *, "Error! Double value should be",expected_values(i)," not ",child%to_double(), "delta of ", child%to_double()-expected_values(i)
            stop 1
        end if
        call iterator%next()
        i = i + 1
    end do
    ! Iterate 7 times but 8 increments
    if (i /= 8) then
        print *, "Error! Failed to iterator over all child nodes of 'key'. Iterated ",i
        stop 1
    end if


    call child%destroy()
    call node%destroy()
    call iterator%destroy()
    call interp%destroy()
    print *, "--- completed"
end subroutine

end program

