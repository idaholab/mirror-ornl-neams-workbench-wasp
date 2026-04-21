!
program tomlinterpreter
   USE TOMLInterpreter_M, ONLY: DefaultTOMLInterpreter
   USE Diagnostic_M
   USE DiagnosticVector_M
   USE DataObject_M
   USE TOMLNodeView_M, ONLY: TOMLNodeView

   implicit none
   call testComplex()
   call testSpecFileProvenance()
contains
   subroutine dumpDiagnostic(interp)
      implicit none
      type(DefaultTOMLInterpreter) :: interp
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

      call interp%initialize()

      ! Ensure parsing was successful
      if (.not. interp%parseString( &
          "# Simple input with an x"//C_NEW_LINE// &
          "[x] "//C_NEW_LINE// &
          "    pi = 3.14159"//C_NEW_LINE// &
          "    e = 2.78 int=37"//C_NEW_LINE// &
          "    str='text'"//C_NEW_LINE// &
          "    array=[1, 2,"//C_NEW_LINE// &
          "           3, 4,"//C_NEW_LINE// &
          "           5, 6]"//C_NEW_LINE// &
          "[x.nested] ip=95141.3 tni=73 rts='txet'"//C_NEW_LINE// &
          "" &
          )) then
         print *, "***Error : Failed parsing input with various constructs!"
         stop 1
      end if

      ! Ensure object generation is successful
      if (.not. interp%generate_object()) then
         print *, "Object generation failed!"
         call dumpDiagnostic(interp)
         stop 1
      end if
      call interp%object(object)
      if (.not. object%has_object("x")) then
         print *, "x should exist!"
         stop 1
      end if
      if (object%has_primitive("x")) then
         print *, "x should not exist as a primitive!"
         stop 1
      end if
      ! Get x table/object
      call object%get_object(object, "x")
      if (.not. object%has_double("pi")) then
         print *, "x.pi should exist!"
         stop 1
      end if
      if (.not. object%has_double("e")) then
         print *, "x.e should exist as a double!"
         stop 1
      end if
      if (.not. object%has_primitive("e")) then
         print *, "x.e should exist as a primitive!"
         stop 1
      end if
      if (.not. object%has_number("e")) then
         print *, "x.e should exist as a number!"
         stop 1
      end if
      if (ABS(object%to_double("e") - 2.78) < 1e-8) then
         print *, "x.e should be 2.78 not ", object%to_double("e")
         stop 1
      end if
      if (.not. object%has_int("int")) then
         print *, "x.int should exist as an integer!"
         stop 1
      end if
      if (object%to_int("int") /= 37) then
         print *, "x.int should be 37 not ", object%to_int("int")
         stop 1
      end if

      if (.not. object%has_array("array")) then
         print *, "x.array should exist!"
         stop 1
      end if
      call object%get_array(array, "array")
      if (array%size() /= 6) then
         print *, "x.array should have a size of 6, not ", array%size()
         stop 1
      end if
      do i = 1, array%size()
         if (array%is_array(i)) then
            print *, "x.array entry at ", i, " should not be an array!"
            stop 1
         end if
         if (array%is_object(i)) then
            print *, "x.array entry at ", i, " should not be an object!"
            stop 1
         end if
         if (array%is_double(i)) then
            print *, "x.array entry at ", i, " should not be a double!"
            stop 1
         end if
         if (array%is_bool(i)) then
            print *, "x.array entry at ", i, " should not be a bool!"
            stop 1
         end if
         if (.not. array%is_number(i)) then
            print *, "x.array entry at ", i, " should be a number!"
            stop 1
         end if
         if (.not. array%is_int(i)) then
            print *, "x.array entry at ", i, " should be an integer!"
            stop 1
         end if
         if (array%to_int(i) /= i) then
            print *, "x.array entry at ", i, " should be ", i, "but is ", array%to_int(i)
            stop 1
         end if
      end do

      ! Check for x.nested
      if (.not. object%has_object("nested")) then
         print *, "x.nested should exist!"
         stop 1
      end if

      call object%get_object(object, "nested")

      if (object%contains("pi")) then
         print *, "x.nested.pi should not exist!"
         stop 1
      end if
      if (.not. object%has_double("ip")) then
         print *, "x.nested.ip should exist as a double!"
         stop 1
      end if
      if (.not. object%has_int("tni")) then
         print *, "x.nested.tni should exist as an integer!"
         stop 1
      end if
      if (.not. object%has_string("rts")) then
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
   recursive subroutine traverseNodeViaIndex(interp, node_index)
      implicit none
      type(DefaultTOMLInterpreter) :: interp; 
      integer(C_SIZE_T) :: node_index, child_index, i
      character(len=256) :: buffer, data

      do i = 1, interp%child_count(node_index)
         child_index = interp%child_at(node_index, i)
         call interp%name(buffer, child_index)
         if (.not. interp%is_decorative(child_index)) then
            if (interp%is_leaf(child_index)) then
               ! Obtain the data of this node
               call interp%data(data, child_index)
               print *, "Index traversal LeafNode ", i, "name : ", trim(buffer), " with index of ", child_index, "from line : ", interp%line(child_index), " and col : ", interp%column(child_index)
            else
               print *, "Index traversal Node ", i, "name : ", trim(buffer), " with index of ", child_index
            end if
         end if
         call traverseNodeViaIndex(interp, child_index)
      end do
   end subroutine

   subroutine testSpecFileProvenance()
      implicit none
      type(DefaultTOMLInterpreter) :: interp
      type(Diagnostic) :: diag
      type(DataObject) :: root_object, outer_object, inner_object
      type(DataArray) :: prodcuts_object
      type(Value) :: v
      integer(c_size_t) :: pi_pid, ans_pid, ena_pid, add_pid
      integer(c_int) :: tst_int, ref_int
      real(c_double) :: tst_double, ref_double
      logical(c_bool) :: tst_bool, ref_bool
      character(len=18) :: tst_str, ref_str 
      character(len=128) :: diag_str
      type(TOMLNodeView) :: node

      ! Wrapped types need to be initialized to allocate space for the pointers under the covers
      call interp%initialize()
      call node%initialize()

      ! Ensure parsing was successful
      if (.not. interp%parseString( &
          "# Basic key/value pairs"//C_NEW_LINE// &
          "pi = 3.14159"//C_NEW_LINE// &
          "title = 'TOML Example'"//C_NEW_LINE// &
          "enabled = true"//C_NEW_LINE// &
          "answer = 42"//C_NEW_LINE// &
          "neg_int = -100"//C_NEW_LINE// &
          "small_float = -0.01"//C_NEW_LINE// &
          "exp_float = 5e+22"//C_NEW_LINE// &
          ""//C_NEW_LINE// &
          "# Strings"//C_NEW_LINE// &
          "basic_string = 'Hello, world'"//C_NEW_LINE// &
          "literal_string = 'C:\Users\Name'"//C_NEW_LINE// &
          ""//C_NEW_LINE// &
          "# Arrays"//C_NEW_LINE// &
          "numbers = [1, 2, 3]"//C_NEW_LINE// &
          "mixed_array = [1, 2.0, 'three']"//C_NEW_LINE// &
          "nested_array = [[1, 2], [3, 4, 5]]"//C_NEW_LINE// &
          ""//C_NEW_LINE// &
          "# Inline table"//C_NEW_LINE// &
          "inline_table = { name = 'Tom', age = 30 }"//C_NEW_LINE// &
          ""//C_NEW_LINE// &
          "# Standard table"//C_NEW_LINE// &
          "[database]"//C_NEW_LINE// &
          "server = '192.168.1.1'"//C_NEW_LINE// &
          "ports = [ 8000, 8001, 8002 ]"//C_NEW_LINE// &
          "connection_max = 5000"//C_NEW_LINE// &
          "enabled = true"//C_NEW_LINE// &
          ""//C_NEW_LINE// &
          "# Nested tables"//C_NEW_LINE// &
          "[servers]"//C_NEW_LINE// &
          ""//C_NEW_LINE// &
          "  [servers.alpha]"//C_NEW_LINE// &
          "  ip = '10.0.0.1'"//C_NEW_LINE// &
          "  role = 'frontend'"//C_NEW_LINE// &
          ""//C_NEW_LINE// &
          "  [servers.beta]"//C_NEW_LINE// &
          "  ip = '10.0.0.2'"//C_NEW_LINE// &
          "  role = 'backend'"//C_NEW_LINE// &
          ""//C_NEW_LINE// &
          "# Array of tables"//C_NEW_LINE// &
          "[[products]]"//C_NEW_LINE// &
          "name = 'Hammer'"//C_NEW_LINE// &
          "sku = 738594937"//C_NEW_LINE// &
          ""//C_NEW_LINE// &
          "[[products]]"//C_NEW_LINE// &
          "name = 'Nail'"//C_NEW_LINE// &
          "sku = 284758393"//C_NEW_LINE// &
          "color = 'gray'"//C_NEW_LINE// &
          "" &
          )) then
         print *, "***Error : Failed parsing input with various constructs!"
         stop 1
         ! ## TODO these don't parse
         ! #big_int = 9223372036854775807
         ! # Datetime
         ! #datetime_local = 1979-05-27T07:32:00
         ! #datetime_offset = 1979-05-27T07:32:00Z
         ! #date_only = 1979-05-27
         ! #time_only = 07:32:00
         ! #multiline_string = """
         ! #This is a
         ! #multiline string with "quotes"
         ! #and unicode: ☃
         ! #"""
         ! #multiline_literal = '''
         ! #The first newline is preserved.
         ! #This line has a # character, not a comment.
         ! #'''

      else
         print *, "Success! Parsed TOML string"
      end if
      ! Ensure object generation is successful
      if (.not. interp%generate_object()) then
         print *, "Object generation failed!"
         call dumpDiagnostic(interp)
         stop 1
      else
         print *, "Success! Generated obects"
      end if
      ! Retrieve the root object
      call interp%object(root_object)

      ! Getting the value first isn't strictly necessary. Its just expected that the user will get the value, do some kind
      ! of sanity check, then iff it fails print a diagnostic that includes where the values occurs at.

      ! double
      tst_double = root_object%to_double("pi")
      call root_object%get_value(v, "pi")
      call interp%get_node(v, node)
      if (node%line() /= 2 .or. node%column() /= 6) then
         print *, "Incorrect provenance information for object 'pi' line:column ", node%line(), " should be : 2:6!"
         stop 1
      else
         print *, "Success! Correctly identified real value data provenance"
      end if

      call interp%error_diagnostic(diag, v, "the value is too correct!")
      if (.not.C_ASSOCIATED(diag%instance_ptr)) then
         print *, "Failed to produce and associate a new error diagnostic!"
         stop 1
      else
         print *, "Successfully produced and associated an error diagnostic"
      end if
      call diag%message(diag_str)
      
      if ("the value is too correct!" /= trim(diag_str)) then
         print *, "Failed to produce expected error diagnostic! Found the following instead "//trim(diag_str)
         stop 1
      endif
      

      ! int
      tst_int = root_object%to_int("answer")
      call root_object%get_value(v, "answer")
      call interp%get_node(v, node)
      if (node%line() /= 5 .or. node%column() /= 10) then
         print *, "Incorrect provenance information for object 'answer' line:column ", node%line(), " should be : 2:6!"
         stop 1
      else
         print *, "Success! Correctly identified int value data provenance"
      end if

      ! str
      call root_object%get_string(tst_str, "title")
      call root_object%get_value(v, "title")
      call interp%get_node(v, node)
      if (node%line() /= 3 .or. node%column() /= 9) then
         print *, "Incorrect provenance information for object 'title' line:column ", node%line(), " should be : 2:6!"
         stop 1
      else
         print *, "Success! Correctly identified string value data provenance"
      end if

      ! Nested table
      call root_object%get_object(outer_object, "servers")
      call outer_object%get_object(inner_object, "alpha")
      call inner_object%get_value(v, "ip") !<--- this is a string
      call interp%get_node(v, node)
      if (node%line() /= 33 .or. node%column() /= 8) then
         print *, "Incorrect provenance information for object 'servers.alpha.ip' line:column ", node%line(), " should be : 2:6!"
         stop 1
      else
         print *, "Success! Correctly identified provenance for nested tables"
      end if

      ! Array of table
      call root_object%get_array(prodcuts_object, "products")
      call prodcuts_object%get_object(inner_object, 2)
      call inner_object%get_value(v, "sku") !<--- this is an int
      call interp%get_node(v, node)
      if (node%line() /= 47 .or. node%column() /= 7) then
      print *, "Incorrect provenance information for object '[[products]][2]['sku']' line:column ", node%line(), " should be : 2:6!"
         stop 1
      else
         print *, "Success! Correctly identified provenance for nested tables"
      end if
      ! Wrapped types should be destroyed before going out of scope to avoid memory leaks
      call node%destroy()
      call interp%destroy()
   end subroutine testSpecFileProvenance

end program
