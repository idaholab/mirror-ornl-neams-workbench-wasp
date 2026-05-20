!
program vector

   USE IntVector_M

   implicit none
   call test()
contains
   subroutine test()
      type(IntVector) :: vector
      integer :: i

      call vector%initialize()
      if (vector%size() /= 0) then
        print *, "New vector should be size zero!"
        stop 1
      end if 

      call vector%resize(3)
      if (vector%size() /= 3) then
        print *, "Resized vector should be size 3, not ", vector%size()
        stop 1
      end if 

      call vector%resize_wdefault(4, 10)
      if (vector%size() /= 4) then
        print *, "Resized vector should be size 4, not ", vector%size()
        stop 1
      end if

      if (vector%at(4) /= 10) then
        print *, "vector value at index 4 should be size 10, not ", vector%at(10)
        stop 1
      end if
      call vector%destroy()
   end subroutine
   
end program
