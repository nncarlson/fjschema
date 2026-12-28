How to write an adapter
=======================

Use an adapter to validate a Fortran data structure in place. The
adapter presents your data as a tree of JSON values. You supply the
mapping and the operations for traversing it. The existing schema
compiler and validator handle the rules and diagnostics.

If your data is already a parameter list, use the
:ref:`supplied adapter <parameter-list>`. For a new representation, start
with a compiled schema as described in the :doc:`user_guide`. The
`vector adapter`_ illustrates the steps below for a rank-one array of
``real(real64)``. Its implementation and tests are in
``test/fjschema_vector_adapter.F90``.

Choose the JSON representation
------------------------------

Decide what a schema author should see. Map a collection of named
fields to an object and an ordered sequence to an array. For a matrix,
choose whether the outer array contains rows or columns. This choice
affects both the schema and the indices in failure messages.

For a single scalar, use one of the :ref:`scalar views <scalar-views>`
directly. For example, to validate a string against ``schema``, import
``string_view`` from ``fjschema_instance`` and associate it with the
original storage.

.. code-block:: fortran

   character(4), target :: label
   type(string_view) :: text

   label = 'mesh'
   text%value => label
   call schema%validate(text, result)

For the vector, present each element as a JSON number in array order.
The second element of ``[10, 20, 30]`` has JSON Pointer ``/1`` regardless
of the lower bound of the Fortran array.

Define the view and its iterator
--------------------------------

Put the adapter in a module that uses ``fjschema_instance``. Extend
``array_view`` for the vector. For named fields extend ``object_view``
instead. Store access to the underlying data in the view and the
current position in a separate extension of ``child_iterator``.

.. literalinclude:: ../../test/fjschema_vector_adapter.F90
   :language: fortran
   :start-at: module fjschema_vector_adapter
   :end-before: function vector_instance

Give each traversal its own position
------------------------------------

Implement ``begin`` so every call starts at the first element. For
example, two branches of ``allOf`` can traverse the same vector. A
position shared by the two traversals could cause one branch to skip
values. For an empty vector the initial position must already satisfy
``at_end()``.

.. literalinclude:: ../../test/fjschema_vector_adapter.F90
   :language: fortran
   :start-at: subroutine begin(this, it)
   :end-before: end module fjschema_vector_adapter

The iterator lends a pointer to its ``current`` component. This lets it
reuse a single ``number_view`` for the entire vector. Returning a pointer
to a procedure-local temporary would leave the validator with a dangling
pointer.

For a heterogeneous object, select the child view from the member's
actual type. The ParameterList `adapter`_ keeps a slot
for each possible child type, including nested containers. Return the
exact key from ``name``. Implement this binding even for an array,
where the validator never calls it.

Check for unrepresentable values
--------------------------------

Decide which members your adapter exposes. For example, the ParameterList
adapter skips parameters of unsupported types during iteration, before
returning their names. This keeps property lookups and counts consistent
with the values the validator can inspect.

If an exposed member can hold an invalid value, override ``check`` and
inspect the entire subtree before validation. A schema may
leave a member unconstrained or accept the input without visiting any
children. In either case the adapter must still reject a nonfinite value.

.. literalinclude:: ../../test/fjschema_vector_adapter.F90
   :language: fortran
   :start-at: subroutine check(this, errmsg)
   :end-before: subroutine begin(this, it)

Include the location in the error message. Here the subtraction converts
the one-based index of the view's pointer to a zero-based JSON index.
For an object key, escape ``~`` as ``~0`` and ``/`` as ``~1`` in the
JSON Pointer.

Expose a constructor
--------------------

Keep the concrete types private if callers only need to pass the view
to ``validate``. Export a function that associates the view with the
caller's data.

.. literalinclude:: ../../test/fjschema_vector_adapter.F90
   :language: fortran
   :start-at: function vector_instance(data)
   :end-before: ! Check every element

Declare the actual array with the ``target`` attribute and keep it alive
and unchanged throughout validation. Avoid expressions that create temporary arrays.

.. code-block:: fortran

   real(real64), target :: data(3) = [1, 2, 3]

   call schema%validate(vector_instance(data), result)

To reuse the vector implementation, compile only the module from the
linked source file with your application. The program following
``end module`` is the test driver.

Verify the mapping
------------------

Test the same logical input through the adapter and through the JSON
reader. Compare the validation outcome and the reported locations.
See `the parameter tests`_ for an example of this comparison.
For the vector, start with ``{"items":{"minimum":0}}``.

* Check that an empty vector and ``[1,2,3]`` pass.
* Change the second element to ``-1``. Expect an invalid result at
  ``/1`` with ``result%failed()`` false.
* Replace that element with a NaN and use the schema ``true``. Expect
  ``result%failed()`` true and a ``runtime/instance`` diagnostic at ``/1``.
* Exercise repeated traversals with ``allOf`` and ``uniqueItems``.
  Check that modifying the input between calls changes the next result.

Run the supplied vector tests after a standalone CMake build with

.. code-block:: sh

   ctest --test-dir build -R '^fjschema[.]vector$' --output-on-failure

.. _adapter-interface:

Adapter interface reference
---------------------------

The `fjschema_instance`_ module defines the public types below. The
dynamic type of each ``instance_view`` identifies its JSON category.

.. _scalar-views:

Scalar views
~~~~~~~~~~~~

.. list-table::
   :header-rows: 1

   * - Type
     - Representation
   * - ``null_view``
     - JSON null. No components are required.
   * - ``boolean_view``
     - ``value`` is a default logical.
   * - ``number_view``
     - ``value`` is a ``number``. Use
       ``number(integral_storage=.true., i=n)`` for an ``integer(int64)``
       or ``number(r=x)`` for a finite ``real(real64)``. Preserve integer
       storage to avoid rounding large values.
   * - ``string_view``
     - ``value`` is a deferred-length character pointer to the exact
       UTF-8 bytes. Trailing spaces are significant.

Views and iterators
~~~~~~~~~~~~~~~~~~~

.. method-doc::

   call view%check(errmsg)

   The evaluator calls this binding once on the root before evaluating
   any rules. Leave the allocatable character argument unallocated on
   success. Allocate it with an explanation on failure. The default
   implementation checks the root category, string pointer association
   and numeric finiteness. It does not traverse containers.

.. method-doc::

   call view%begin(it)

   Required for extensions of ``container_view`` through ``array_view``
   or ``object_view``. Allocate a fresh iterator in
   ``class(child_iterator), allocatable, intent(out) :: it``. The
   evaluator owns the iterator.

.. method-doc::

   it%at_end()
   call it%next()

   The logical function returns true when there is no current child.
   The subroutine advances by one child. Both bindings are required.

.. method-doc::

   it%name()
   it%value()

   Both functions are required. For an object, ``name`` returns the
   current key as an allocatable character string. The result of
   ``value`` is a ``class(instance_view)`` pointer that remains valid
   until the iterator advances or is destroyed.

.. method-doc::

   view%mapped(key)

   This logical function on ``object_view`` reports whether a member
   exists. The default searches an independent iterator. Override it
   for indexed access, comparing both the contents and length of the key.
