# WASP Fortran Interfaces (WASPFortran)

WASPFortran provides a Fortran interface for utilizing WASP's parsing and validation functionality. The primary design
consideration is to enable access to data represented in the HIT or TOML format.

## Introduction
The WASPFortran package uses ISO_C_BINDINGS to provide derived types for ease of integration. However, because of C++ memory
model used for efficient parse-tree storage and traversal the derived type memory initialization and finalization must be
understood. The primary objects used are the `Interpreter` and `NodeView` objects that provide access to the parse-tree
representation of the document.

For example, using the `HIT` format a document with the following syntax and data:

```
[block]
   p=3.14159
   e=2.71828
   [subblock]
      do_x = True
   []
[]

```

produces the following parse-tree.

```mermaid
graph TD
    ROOT["document"]

    ROOT --> BLOCK["block"]
    BLOCK --> BLOCK_BRACKET_OPEN["([)"]
    BLOCK --> BLOCK_DECL["decl (block)"]
    BLOCK --> BLOCK_BRACKET_CLOSE["(])"]

    BLOCK --> P["p"]
    P --> P_DECL["decl (p)"]
    P --> P_EQ["="]
    P --> P_VAL["value (3.14159)"]

    BLOCK --> E["e"]
    E --> E_DECL["decl (e)"]
    E --> E_EQ["="]
    E --> E_VAL["value (2.71828)"]

    BLOCK --> SUB["subblock"]
    SUB --> SUB_BRACKET_OPEN["([)"]
    SUB --> SUB_DECL["decl (subblock)"]
    SUB --> SUB_BRACKET_CLOSE["(])"]

    SUB --> DOX["do_x"]
    DOX --> DOX_DECL["decl (do_x)"]
    DOX --> DOX_EQ["="]
    DOX --> DOX_VAL["value (True)"]

    SUB --> SUB_TERM["term ([])"]
    BLOCK --> BLOCK_TERM["term ([])"]

```

> Note: all input syntax is captured in the parse tree. This is important for diagnostic and language server operations.


Traversal of this document involves

1. Instantiating an Interpreter
2. parsing the document into a parse-tree
3. traversing the parse-tree
4. converting parse-tree data into program data structures
5. deallocate data

```Fortran
program ExampleProgram
    USE HITInterpreter_M, ONLY: DefaultHITInterpreter
    USE Diagnostic_M
    USE DiagnosticVector_M
    USE HITNodeView_M
    USE MyProgramData
    implicit none
    type(DefaultHITInterpreter) :: interp;
    type(HITNodeView) :: node, child
    type(HITNodeIterator) :: it
    type(Diagnostic) :: diag
    type(DiagnosticVector) :: diagnostics
    type(MyProgramData) :: data
    character(len=512) :: path, buffer
    integer(C_SIZE_T) :: index

    ! 1) Instantiate an interpreter
    call interp%initialize();
    call get_command_argument(1, path)
    print *, "Processing "//trim(path)
    ! 2) Parse the input file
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

    ! 3) traverse parse tree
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
        ! 4) convert parse-tree data to program data structures
        ! ... e.g., data%process_input(child)
        call it%next()
    end do


    ! 5) deallocate working memory
    call node%destroy()
    call child%destroy()
    call it%destroy()
    call interp%destroy()
```

Let's look at the memory model and patterns.

### Memory Model and Patterns
All derived types only contain an `ISO_C_BINDING` `C_PTR`, `instance_ptr` to the C++ memory backing the derived type. This means the Fortran program is responsible for managing this memory using the the creation (`initialization()`) and destruction (`destroy()`) type-bound procedure subrountines. Note, this is similar to Fortran `POINTER` or `ALLOCATABLE`, but managed through type-bound procedure calls.

```Fortran
myData%initialize() ! allocate C++ memory and associate instance_ptr backing myData
...
myData%destroy() ! deallocate C++ memory
```

Testing that the derived type is associated with C++ memory can be conducted using the `ISO_C_BINDING` `C_ASSOCIATED` function.

```Fortran
IF (.NOT.C_ASSOCIATED(myData%instance_ptr)) THEN
! Conduct logic for likely error scenario, etc.
ENDIF
```

> Note: This pattern of memory management is applicable for `Interpreter`, `NodeView`, and `NodeIterator`, but not for `Diagnostic` and `DiagnosticVector` derived types. This is because diagnostic memory is managed by the `Interpreter` not the Fortran program. I.e., the Diagnostic instance_ptr is already associated.


### Interpreter
The Interpreter derived type manages memory pools and provides functions and subroutines for parsing data and traversing the resulting parse-tree.

* **parseFile(filename)** -> logical: conduct tokenization (lexical analysis) and construct parse-tree, capturing syntax error diagnostics if any. Returns true iff no errors were encountered.
* **parseString(string)** -> logical: same as parseFile but uses a string buffer instead
* **root(NodeView)**: populate the given NodeView with the parse-tree root information.
* **error_diagnostics(DiagnosticVector)**: obtain access to the error DiagnosticVector. Note: this memory is managed by the interpreter and does not require the vector be initialized prior to use.
* **initialize**: allocate an instance of the C++ class backing the derived type.
* **destroy**: deallocate the instance of the C++ class backing this derived type.


### NodeView
The NodeView derived type represents a lightweight view into the Interpreter and a single node in the parse-tree. type-bound procedures are the following:

* **begin(NodeIterator)**: populate the given NodeIterator with information representing the first child of NodeView (across file include boundaries).
* **name(buffer)**: populate the given character buffer with the name of the represented node.
* **is_decorative** -> logical: determine if the represented node is data (value, name, etc.) or syntax (comment, comma, assign, terminator, etc.)
* **is_leaf** -> logical: determine if the represented node has no children. I.e., it is a leaf of the parse-tree.
* **is_null** -> logical: determine if the represented node is null. I.e., don't exist. For example the parse-tree root parent is null.
* **line**-> integer: obtain the line number (1-base) of the document on which this node resides.
* **column**-> integer: obtain the column number (1-base) of the line on which this node resides.
* **last_line**-> integer: obtain the last line number (1-base) of the document on which this node resides.
* **last_column**-> integer: obtain the column number (1-base) of the last line on which this node resides.
* **child_count**-> c_size_t: obtain the number of children for the given node.
* **non_decorative_children_count** -> c_size_t: obtain the number of non-decorative children for the given node.
* **parent(NodeView)**: populate the given NodeView with information for the represented node's parent node.
* **to_int**->integer: obtain the data of this node as an integer.
* **to_checked_int(logical)**->integer: obtain the data of this node as an integer and populate the given logical with true or
* **to_double**->real(8): obtain the data of this node as a double.
* **to_checked_double(logical)**->real(8): obtain the data of this node as a double and populate the given logical with true or
* **to_bool**->logical: obtain the data of this node as a logical.
* **to_checked_bool(logical)**->logical: obtain the data of this node as a logical and populate the given logical with true or false if conversion was successful or not.
* **to_string(buffer)**: populate the character buffer with the data of this node as a string.
* **initialize**: allocate an instance of the C++ class backing the derived type. Given this is working memory, it only needs to be called once per function/subroutine
* **destroy**: deallocate the instance of the C++ class backing this derived type. Given this is working memory, it only needs to be called prior to exit of the allocating function/subroutune/module.

### NodeIterator
The NodeIterator derived type represents a lightweight view of a NodeView iterator. The NodeIterator enables seemless traversal of a parse-tree and avoids the user having to manually navigating file include syntax (external file sub-trees).

* **get(NodeView)**: populate the given NodeView with the information for the node currently represented by the iterator.
* **next**: update the iterator to reference the next valid NodeView. A call to `valid` will indicate if a next node exists.
* **valid**-> logical: determine if the iterator is valid. Iterator becomes invalid upon exhausting available nodes to iterate.
* **initialize**: allocate an instance of the C++ class backing the derived type.
* **destroy**: deallocate the instance of the C++ class backing this derived type.

### Diagnostic
The Diagnostic derived type represents an interpreter diagnostic composted of the complete diagnostic message, and individual associated parts such as the string, filename, an context (start and end line and column).

For example, the diagnostic message pattern is:

```
SOURCE:STARTLINE.STARTCOLUMN-ENDLINE.ENDCOLUMN: STRING
```
with an example of a syntax error being:
```
path/to/input:2.12: syntax error, unexpected invalid token
```


* **message(buffer)**: populate the given buffer with the complete diagnostic message
* **str(buffer)**: populate the given buffer with the specific diagnostic string
* **filename(buffer)**: populate the given buffer with the filename in which the interpretation diagnostic references,
* **start_line**-> integer: obtain the first line of the diagnostic context in the source file.
* **start_column**-> integer: obtain the column of first line of the diagnostic context in the source file.
* **end_line**-> integer: obtain the last line of the diagnostic context in the source file.
* **end_column**-> integer: obtain the column of last line of the diagnostic context in the source file.

### DiagnosticVector
The DiagnosticVector derived type represents a list/vector of Diagnostics and allows traversal of diagnostics generated while interpreting a given file.

* **size**-> integer: obtain the number of diagnostics contained in the vector
* **empty**-> logical: determine if the diagnostic vector is empty
* **at(Diagnostic, index)**: populate the given Diagnostic with diagnostic information at the given index (1-based)


## Example
WASP supports interpreting user input into accessible structures. The follow example illustrates how to bring input data into a program using structured input.

### Problem description
The following fictional application is a general chemistry code describing salts and property interpolation. Specifically, the input is composed of a collection of salt objects where the program will build derived types for each salt, calculate salt density at 1200K, and print the result.

```
::include{file=test/salt.hit}
```


#### Fortran program

```fortran
::include{file=test/tstExampleProgram.f90}
```

When executing the above program and providing the given input you can expect the following output:

```
 Processing salt.hit
 Salt LaF has density of    1.71999979     at t=1200
 Salt NaF has density of    1.93320000     at t=1200
```

If there is a syntax error, a diagnostic message is emitted with provedence of the issue.
```
salt.hit:4.14: syntax error, unexpected invalid token, expecting = or :=
```

### Accessor
The Fortran interface is defined in HITInterpreter, HITNodeView, and HITNodeIterator module interfaces.

#### Interpreter Module
Interpreter module provides the ability to parse an input efficiently in both time and memory and allow access to the Nodes via NodeView or index.

```fortran
::include {file=HITInterpreter_M.f90}
```

#### NodeView Module
NodeView is a wrapper on an interpeter (which can be nested) and a node index into the interpreted input.
```fortran
::include {file=HITNodeView_M.f90}
```

#### NodeIterator Module
The NodeIterator module allows convenient traversal over the data in the interpreted input while skipping syntax (comments, declarators, include).
```fortran
::include {file=HITNodeIterator_M.f90}
```
