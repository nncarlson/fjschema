How to write an adapter
=======================

Use an adapter to validate an application's existing data without
converting it to JSON text. The procedure below uses the `vector adapter`_
as an example: it presents a rank-one ``real(real64)`` array as a JSON
array of numbers.

Start with a compiled schema as described in the :doc:`user_manual`.
The :doc:`application_data_views` specifies the type and binding contracts.
For a single scalar, use the supplied :ref:`scalar views <scalar-views>`
directly. For ParameterList data, use the :doc:`parameter_list_adapter`
instead of implementing another adapter.

Choose the JSON representation
------------------------------

Decide which data the schema should see. Use an object for named members
and an array for an ordered sequence. For the vector, expose each element
as a number in array order. The second element has JSON Pointer ``/1``
regardless of the original Fortran array's lower bound.

If some application fields are intentionally omitted, use the same
selection for iteration and object lookup. See the representation
contracts in the :doc:`application_data_views`.

Define the view and its iterator
--------------------------------

Extend ``array_view`` for the vector, or ``object_view`` for named
members. Store access to the data in the view and traversal state in an
extension of ``child_iterator``. Keep these concrete types private if
callers only need a function that constructs the view.

.. literalinclude:: ../../test/fjschema_vector_adapter.F90
   :language: fortran
   :start-at: module fjschema_vector_adapter
   :end-before: function vector_instance

Implement independent traversal
-------------------------------

Implement ``begin`` to allocate a new iterator starting at the first
element. Here default initialization sets each iterator's position to
one; an empty array is already at the end. This keeps repeated and
simultaneous traversals independent.

Implement ``at_end`` and ``next`` for that position, and ``value`` to
populate a reusable child view. Implement ``name`` as well, although the
validator does not call it for array elements.

.. literalinclude:: ../../test/fjschema_vector_adapter.F90
   :language: fortran
   :start-at: subroutine begin(this, it)
   :end-before: end module fjschema_vector_adapter

The ``current`` component belongs to the iterator, so the pointer returned
by ``value`` remains valid until that iterator advances or is destroyed.
Do not return a pointer to a procedure-local temporary. See
:ref:`view-repeated-traversals` and :ref:`view-storage-lifetimes` for
the requirements on independent iterators and borrowed storage.

Reject unrepresentable values
-----------------------------

Override the root's ``check`` if the exposed data can contain values that
cannot represent JSON. For the vector, inspect every element for NaNs and
infinities before evaluation. This check is needed even when the schema
leaves elements unconstrained or is simply ``true``.

.. literalinclude:: ../../test/fjschema_vector_adapter.F90
   :language: fortran
   :start-at: subroutine check(this, errmsg)
   :end-before: subroutine begin(this, it)

Leave ``errmsg`` unallocated on success. On failure, include the location
relative to the supplied root in the explanation. The subtraction here
converts the view's one-based index to a zero-based JSON position. See
the :ref:`check contract <view-check>` for root checking and error reporting.

Expose and use a constructor
----------------------------

Export a function that associates the view with the caller's storage.

.. literalinclude:: ../../test/fjschema_vector_adapter.F90
   :language: fortran
   :start-at: function vector_instance(data)
   :end-before: ! Check every element

For this adapter, declare the actual array with ``target`` and keep it
alive and unchanged throughout validation. Pass the constructed view
directly to ``validate`` in a caller that already has a compiled
``schema`` and a ``validation_result`` named ``result``.

.. code-block:: fortran

   use iso_fortran_env, only: real64
   use fjschema_vector_adapter, only: vector_instance

   real(real64), target :: data(3) = [1, 2, 3]

   call schema%validate(vector_instance(data), result)

Avoid array expressions that create temporary pointer targets. To reuse
this implementation, compile the module from
``test/fjschema_vector_adapter.F90`` with your application. The program
following ``end module`` is its test driver and should not be included
in your application.

Verify the adapter
------------------

Compare the same logical input through the adapter and the JSON reader.
Start with ``{"type":"array","items":{"type":"number","minimum":0}}``
and check outcomes and diagnostic locations.

* An empty vector and ``[1,2,3]`` should pass.
* Changing the second element to ``-1`` should produce an ordinary invalid
  result at ``/1``, with ``result%failed()`` false.

Exercise repeated traversal with ``allOf``. To exercise simultaneous
iterators, use ``{"uniqueItems":true}`` with ``[1,2,3]``, then change the
last element to ``2`` and validate again. The first call should succeed
and the second should report duplicate elements at indices 1 and 2.

Test the adapter's representation checks separately. JSON cannot
represent a NaN. Set the vector's second element to a NaN and validate
against ``true``. Expect ``result%failed()`` to be true and a
``runtime/instance`` diagnostic containing ``#/1``.

The linked vector source includes a test driver. After a standalone CMake
build, run its supplied tests with:

.. code-block:: sh

   ctest --test-dir build -R '^fjschema[.]vector$' --output-on-failure
