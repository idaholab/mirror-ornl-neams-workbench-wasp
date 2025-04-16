module Salt_M
    USE HITInterpreter_M, ONLY: DefaultHITInterpreter
    USE HITNodeView_M
    implicit none
    type LinearModel
        real m_a
        real m_b
        real m_c
        real m_maxT
        real m_minT
        contains
        procedure, pass(this) :: init => LinearModel_init
        procedure, pass(this) :: get_y => LinearModel_get_y
    end type

    type Salt
        character (len=12) m_name
        real m_molew
        real m_meltT
        real m_boilT
        type(LinearModel) :: m_density
        contains
        procedure, pass(this) :: init => Salt_init
        procedure, pass(this) :: density => Salt_density
    end type
contains
    subroutine LinearModel_init (this, node)
        implicit none
        class(LinearModel) :: this
        type(HITNodeView) :: node, child
        type(HITNodeIterator) :: it

        ! Allocate iterator and child node working memory
        call it%initialize()
        call child%initialize()
        call node%begin(it)

        this%m_a = 0.0
        this%m_b = 1.0
        this%m_c = 1.0
        this%m_minT =  9999999.0
        this%m_maxT = -9999999.0

        do while(it%valid())
            call it%get(child)
            if (child%is_named("MinTemp")) then
                this%m_maxT = child%to_double()
            else if (child%is_named("MaxTemp")) then
                this%m_minT = child%to_double()
            else if (child%is_named("A")) then
                this%m_a = child%to_double()
            else if (child%is_named("B")) then
                this%m_b = child%to_double()
            else if (child%is_named("C")) then
                this%m_c = child%to_double()
            end if
            call it%next()
        end do

        ! deallocate working space for iterator and child node
        call it%destroy()
        call child%destroy()
    end subroutine

    function LinearModel_get_y(this, x) result(result2return)
        implicit none
        class(LinearModel) :: this
        real x
        real result2return

        if (this%m_c == 0.0) then
            result2return = 999999  ! inf
        else
            result2return = (this%m_a - (this%m_b * x)) / this%m_c
        end if
    end function

    subroutine Salt_init(this, node)
        implicit none
        class(Salt) :: this
        type(HITNodeView) :: node, child
        type(HITNodeIterator) :: it
        this%m_name = ""
        this%m_molew = 0.0
        this%m_meltT = 0.0
        this%m_boilT = 0.0

        ! Allocate iterator and child node working memory
        call it%initialize()
        call child%initialize()
        call node%begin(it)

        ! Loop over salt parameters
        do while(it%valid())
            call it%get(child)
            if (child%is_named("id")) then
                call child%to_string(this%m_name)
            else if (child%is_named("MolecularWeight")) then
                this%m_molew = child%to_double()
            else if (child%is_named("MeltTemp")) then
                this%m_meltT = child%to_double()
            else if (child%is_named("BoilTemp")) then
                this%m_boilT = child%to_double()
            else if (child%is_named("Density")) then
                call this%m_density%init(child)
            end if
            call it%next()
        end do
        ! deallocate working space for iterator and child node
        call it%destroy()
        call child%destroy()
    end subroutine

    function Salt_density(this,T) result(result2return)
        implicit none
        class(Salt) :: this
        real T, result2return
        result2return = this%m_density%get_y(T)
    end function
end module Salt_M
program ExampleProgram
    !
    USE HITInterpreter_M, ONLY: DefaultHITInterpreter
    USE Diagnostic_M
    USE DiagnosticVector_M
    USE HITNodeView_M
    USE Salt_M
    implicit none
    type(DefaultHITInterpreter) :: interp;
    type(HITNodeView) :: node, child
    type(HITNodeIterator) :: it
    type(Diagnostic) :: diag
    type(DiagnosticVector) :: diagnostics
    type(Salt) :: aSalt
    character(len=512) :: path, buffer
    integer(C_SIZE_T) :: index

    call interp%initialize();
    call get_command_argument(1, path)
    print *, "Processing "//trim(path)
    if( .not.interp%parseFile(trim(path)) ) then
        print *, "Failed to parse file "//trim(path)

        call interp%error_diagnostics(diagnostics)

        do index = 1, diagnostics%size()
            call diagnostics%at(diag,index)
            call diag%str(buffer)
            print *, trim(buffer)
        end do
        stop 0
    end if

    ! Allocated working memory for node and child iteration
    call node%initialize()
    call child%initialize()
    call it%initialize()

    ! Obtains node and iterator
    call interp%root(node)
    call node%begin(it)

    ! Iterate over Salts inputs and create object and query properties
    do while(it%valid())
        call it%get(child)
        if ( .not. child%is_named("salt")) then
            call it%next()
            cycle
        end if
        call aSalt%init(child)
        print *, "Salt "//trim(aSalt%m_name)//" has density of ", aSalt%density(1200.0), "at t=1200"
        call it%next()
    end do

    ! deallocate working memory
    call node%destroy()
    call child%destroy()
    call it%destroy()
    call interp%destroy()
end program

