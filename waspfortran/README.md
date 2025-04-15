# Wasp Fortran Interfaces (WaspFortran)

WaspFortran provides a Fortran interface for utilizing WASP's parsing and validation functionality. The primary design consideration is to enable access to data represented in the HIT format.


## Example
WASP support interpreting user input into accessible structures. The follow example illustrates how to bring input data into a program using structured input.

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
