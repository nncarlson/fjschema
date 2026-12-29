ParameterList adapter
=====================

The optional ``parameter_list_schema_adapter`` module allows fJSchema to
validate an existing `ParameterList
<https://github.com/nncarlson/parameter-list>`_ object. It presents the
list as a JSON object without serializing it or reading JSON again.
The schema compiler, validation rules and result interface are the same
as for JSON documents.

This document describes using the supplied adapter. The
:doc:`user_manual` describes schema compilation and validation results;
the :doc:`schema_reference` describes the supported schema language.
Implementing an adapter for another representation is covered by
:doc:`adapters`.

Prerequisites
-------------

The adapter requires both fJSchema and ParameterList. It is supplied
separately from the core library; using fJSchema alone does not require
ParameterList.

.. _cmake-parameter-list:

CMake
~~~~~

Link your application to the adapter target. With installed packages, use

.. code-block:: cmake

   find_package(fJSchema CONFIG REQUIRED)
   fjschema_add_parameter_list_adapter()

   add_executable(my_app main.F90)
   target_link_libraries(my_app PRIVATE fJSchema::parameter_list_adapter)

The helper reuses an existing ``ParameterList::parameter_list`` target.
Otherwise it calls ``find_package(ParameterList CONFIG REQUIRED)``.
Include the ParameterList installation prefix in ``CMAKE_PREFIX_PATH``
if needed. The adapter target supplies both libraries and their Fortran
module search paths.

The same helper is available after ``add_subdirectory(external/fjschema)``.
If you embed both libraries, add both source directories before calling
the helper. Use a single fYAJL target for both readers.

The CMake installation includes the adapter source. The helper compiles
it once in your project as a static library with its own module directory.
Several executables can link to this target.

.. _fpm-parameter-list:

Fortran Package Manager
~~~~~~~~~~~~~~~~~~~~~~~

With fpm 0.13, use a local checkout or unpacked source archive of
fJSchema. A Git dependency cannot select a package in a subdirectory
of the repository. Keep the source tree intact and point your application's
``fpm.toml`` at the nested package.

.. code-block:: toml

   [dependencies]
   fjschema-parameter-list = { path = "external/fjschema/adapters/parameter-list" }

This single dependency supplies the adapter, fJSchema from the same
source tree and ParameterList v1.0.0 from GitHub.

.. _parameter-list:

Public interface
----------------

The module exports one function, ``parameter_list_instance``.

.. code-block:: fortran

   use parameter_list_schema_adapter, only: parameter_list_instance

.. method-doc::

   parameter_list_instance(list)

   Return a view of a parameter list for use as the instance argument
   of ``compiled_schema%validate``.

.. list-table::
   :header-rows: 1
   :widths: 18 42 40

   * - Argument
     - Declaration
     - Meaning
   * - ``list``
     - ``class(parameter_list), intent(in)``
     - List or sublist to present as the root object.

The result has a private concrete type extending ``object_view`` from
``fjschema_instance``. Callers do not need to declare that type or
implement any view operations. Pass the result directly to ``validate``.

The view borrows access to the existing list; it is not a snapshot.
Keep the list and its contents alive and unchanged throughout validation.
The list variable does not require the ``target`` attribute. Validation
does not retain the view or pointers to the list after it returns.

Constructing the view does not check the data and has no error-message
argument. Checks and schema violations are reported in the
``validation_result`` returned by ``validate``.

Validating a list or sublist
----------------------------

For an existing ``parameter_list`` named ``params`` and a compiled schema
named ``schema``, the call is:

.. code-block:: fortran

   call schema%validate(parameter_list_instance(params), result)

The supplied list is the root of the instance. An empty parameter list
is an empty object, not JSON ``null``. The adapter always supplies an
object at the root; it does not supply a scalar or array root.

An application component can receive its own sublist and validate it
without including unrelated settings from the enclosing list. For example,
this procedure accepts an already selected component list and its compiled
schema:

.. code-block:: fortran

   subroutine check_component(params, schema, result)
     use parameter_list_type, only: parameter_list
     use parameter_list_schema_adapter, only: parameter_list_instance
     use fjschema, only: compiled_schema, validation_result
     implicit none
     type(parameter_list), intent(in) :: params
     type(compiled_schema), intent(in) :: schema
     type(validation_result), intent(out) :: result

     call schema%validate(parameter_list_instance(params), result)
   end subroutine check_component

Diagnostic paths are relative to the supplied list. If the caller supplies
an application's ``settings`` sublist, a failure at ``dt`` is reported as
``/dt``, not ``/settings/dt``. The optional label passed to
``result%message`` labels this root; it does not add a path prefix.

A compiled schema may be reused. Changes made to the list between calls
are visible to the next validation. Validation does not insert, remove
or change parameters.

Data mapping
------------

The mapping applies recursively to the supplied list and its sublists.
Only the types listed below are supported.

.. list-table::
   :header-rows: 1
   :widths: 40 60

   * - ParameterList value
     - JSON interpretation
   * - List or sublist
     - Object.
   * - ``integer(int32)`` or ``integer(int64)``
     - Integer, retaining its exact integer value.
   * - Finite ``real(real32)`` or ``real(real64)``
     - Number; also satisfies ``integer`` when mathematically integral.
   * - Default logical
     - Boolean.
   * - Default-kind character
     - UTF-8 string, including trailing spaces.
   * - Vector of a supported scalar type
     - Array of scalar values in element order.
   * - Matrix of a supported scalar type
     - Array of columns, each represented as an array of scalars.

The kind names ``int32``, ``int64``, ``real32`` and ``real64`` are those
from ``iso_fortran_env``. Support for other kinds is not implied.
There is no supported parameter value representing JSON ``null``.

The adapter does not extend the JSON subset accepted by ParameterList's
own reader. It validates the resulting stored representation, whether
constructed by that reader or by application code.

Numbers
~~~~~~~

Integer storage is preserved rather than converted through a real value.
Adjacent ``int64`` values remain distinguishable beyond ``2**53``.
``real32`` values are widened to ``real64`` for evaluation. This preserves
their stored values, including rounding already incurred when they were
constructed. It does not recover the original decimal text.

JSON Schema's ``integer`` type concerns mathematical value, not Fortran
storage. A stored real value of ``3.0`` satisfies an integer schema.
This does not make it suitable for an integer-valued ParameterList getter.

Characters
~~~~~~~~~~

Character values are interpreted as UTF-8 strings. They are not parsed as
JSON text: backslash sequences in an already stored character value are
not decoded by the adapter.

All stored characters are significant. The adapter does not trim trailing
spaces. For example, the first element of
``[character(3) :: 'a', 'abc']`` is the three-character string ``'a  '``.
Those spaces affect equality, string length constraints and patterns.

Vectors and matrices
~~~~~~~~~~~~~~~~~~~~

A vector maps to a JSON array. Element positions in diagnostics are
zero-based, regardless of Fortran's indexing conventions. Apply a common
element schema with ``items``.

A matrix ``a(m,n)`` maps to an outer array of length ``n``. Each outer
element represents one column and has length ``m``. For example:

.. code-block:: fortran

   reshape([1, 2, 3, 4, 5, 6], [2, 3])

is interpreted as:

.. code-block:: json

   [[1, 2], [3, 4], [5, 6]]

For a one-based matrix stored under ``a``, element ``a(i,j)`` has instance
path ``/a/(j-1)/(i-1)``, with the two expressions replaced by their
decimal values. For example, ``a(2,3)`` is at ``/a/2/1``. A schema for
all matrix elements therefore nests the element constraints under
``items`` twice.

Zero-sized arrays retain this mapping. A supported vector of length zero
is ``[]``. A supported matrix of shape ``(0,n)`` is an array of ``n``
empty arrays; shape ``(m,0)`` is an empty outer array.

.. _parameter-list-omitted-types:

Unsupported parameter types
---------------------------

ParameterList can hold values outside this mapping, including complex
numbers and application-defined types. The adapter omits these parameters
from the object presented to the validator. Unsupported types do not
cause an evaluation failure merely because they occur in the list.

Omission applies to the entire parameter, including a vector or matrix
of an unsupported scalar type. Even a zero-sized unsupported array is
omitted. A sublist is still an object; if all its members are omitted,
it appears as an empty object.

Omitted parameters are absent for all schema operations:

- They cannot satisfy ``required``.
- They do not count toward ``minProperties`` or ``maxProperties``.
- They are not checked by ``properties``, ``propertyNames`` or
  ``additionalProperties``.
- They do not activate ``dependentRequired`` or ``dependentSchemas``.
- They are absent from whole-object comparisons using ``const`` or ``enum``.

For example, if ``z`` is a complex parameter, the schema
``{"required":["z"]}`` rejects the presented object. In contrast,
``{"additionalProperties":false}`` does not reject ``z``, because ``z``
is absent from that object. If ``z`` is the only stored parameter, the
presented object is ``{}``.

Validation leaves these stored parameters unchanged. Successful validation
therefore applies to the presented object, not to every value the original
list can contain.

Nonfinite values
----------------

NaNs and infinities in supported real scalars, vectors or matrices cause
an evaluation failure. They are not omitted as unsupported types and do
not produce an ordinary schema violation.

Before evaluating schema rules, the adapter checks supported real values
throughout the supplied subtree, including nested sublists and array
elements. This check runs even when the schema is ``true`` or leaves
some members unconstrained. Values elsewhere in the enclosing application
list are outside the supplied subtree and are not checked.

On failure, ``result%valid()`` is false and ``result%failed()`` is true.
The diagnostic has code ``runtime/instance`` and its explanation includes
the offending location. For example, a nonfinite value at the first row
of the second column of ``a`` produces:

.. code-block:: text

   runtime/instance Nonfinite number at #/a/1/0

Here the pointer is part of the explanation; this prevalidation failure
has no schema-rule location. Object-name tokens escape ``~`` as ``~0``
and ``/`` as ``~1``, as in ordinary JSON Pointers.

Validation and parameter extraction
-----------------------------------

The result interface is the same as for JSON documents. An ordinary
schema violation has ``valid()`` false and ``failed()`` false. A failure
to complete evaluation has ``failed()`` true. See the
:doc:`user_manual` for result handling and diagnostic format.

Schema acceptance does not guarantee that a particular ParameterList
``get`` call will succeed. The schema checks the JSON interpretation;
the getter checks the stored Fortran type, kind and rank. In particular,
a real value can satisfy an integer schema without being stored as an
integer of the kind requested by the getter.

The adapter validates stored values. If ParameterList's JSON reader
already converted values while constructing a list, the adapter cannot
undo that conversion. Direct JSON validation and ParameterList validation
need not agree when the two representations contain different values.

Defaults
~~~~~~~~

Validation neither inserts schema defaults nor calls ParameterList getters.
The getter's ``default=`` argument remains an application operation and
applies only when a parameter is absent from the original list.

An omitted parameter is still present in that original list. For example,
an optional ``steps`` parameter holding a complex value is absent from the
adapter's object and may pass its schema. Nevertheless,

.. code-block:: fortran

   call params%get('steps', steps, default=100)

encounters a stored value of the wrong type rather than a missing
parameter. It does not substitute ``100``. Pass ``stat`` and check it
when a getter can encounter such a mismatch, or keep application-specific
values under distinct names.

Validation can precede extraction and insertion of defaults. Whether a
member is required must agree with that policy: a schema requiring a
missing member rejects the input before a later getter can supply it.
Checks of external data and application-specific relationships remain
the application's responsibility.
