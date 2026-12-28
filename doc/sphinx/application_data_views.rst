.. _adapter-interface:

Application data view reference
===============================

The ``fjschema_instance`` module defines the interface between the
validator and an application's data representation. An adapter implements
this interface to present existing data as JSON values. It does not need
to construct a ``json_document`` or serialize the data.

This reference describes the public types, bindings and storage contracts.
The :doc:`adapters` document gives the implementation sequence for a
complete adapter. The :doc:`parameter_list_adapter` document describes
the supplied ParameterList integration. Schema compilation and validation
results are described in the :doc:`user_manual`.

Public types
------------

All types in the following table are exported by ``fjschema_instance``.
The view category is determined by dynamic type, including extensions of
the listed category types.

.. list-table::
   :header-rows: 1
   :widths: 24 13 25 38

   * - Type
     - Abstract
     - Parent
     - Purpose
   * - ``instance_view``
     - Yes
     - None
     - Base for all instance views; supplies ``check``.
   * - ``null_view``
     - No
     - ``instance_view``
     - JSON null.
   * - ``boolean_view``
     - No
     - ``instance_view``
     - JSON boolean.
   * - ``number_view``
     - No
     - ``instance_view``
     - JSON number, including integers.
   * - ``string_view``
     - No
     - ``instance_view``
     - JSON string.
   * - ``container_view``
     - Yes
     - ``instance_view``
     - Base for containers; requires ``begin``.
   * - ``object_view``
     - Yes
     - ``container_view``
     - JSON object; supplies ``mapped``.
   * - ``array_view``
     - Yes
     - ``container_view``
     - JSON array.
   * - ``child_iterator``
     - Yes
     - None
     - Traversal of one container's children.
   * - ``number``
     - No
     - None
     - Numeric value stored in a ``number_view``.

The scalar types can be used directly. An adapter for a container extends
``object_view`` or ``array_view`` and implements ``begin``. Its iterator
extends ``child_iterator`` and implements all four deferred bindings:
``at_end``, ``next``, ``name`` and ``value``.

``check`` and ``mapped`` have default implementations and may be
overridden. The remaining bindings are deferred. In the binding
descriptions below, the passed-object dummy is shown with its base type.
An override uses the adapter's extending type for that dummy and preserves
the other dummy names, types, intents and attributes.

Instance model and validation
-----------------------------

A view presents one JSON value. Scalars use the corresponding scalar
view type. An object supplies uniquely named children; an array supplies
an ordered sequence of children. Children can themselves be containers.
The presented representation must be a finite JSON tree, even if the
application's own structures contain links or cycles.

There is no separate integer view. ``number_view`` supplies both integer
and real storage, and the validator determines whether the value satisfies
a schema's ``integer`` type. Extending ``instance_view`` alone does not
define a new JSON category. A valid view must belong to one of the six
category families: null, boolean, number, string, object or array.

The ``fjschema`` module supplies this validation overload:

.. method-doc::

   call schema%validate(value, result)

   Validate an application view against an already compiled schema.

Here ``value`` is ``class(instance_view), intent(in)`` and ``result`` is
``type(validation_result), intent(out)``. For a compiled schema, the
validator calls ``value%check`` once on the root before evaluating any
rules. Child views' ``check`` bindings are not called automatically.
An uncompiled schema is reported before the root check runs.

The application data must remain alive and unchanged throughout the call.
Validation does not retain views, iterators or pointers to the instance
after return. The result is independent of the instance. The ownership
and traversal requirements are specified below.

.. _view-check:

Type instance_view and binding check
------------------------------------

``instance_view`` is abstract. It has one public, nondeferred binding,
``check``, inherited by every view.

.. method-doc::

   call view%check(errmsg)

   Check that the presented instance is representable before schema
   evaluation begins.

.. list-table::
   :header-rows: 1
   :widths: 18 42 40

   * - Argument
     - Declaration
     - Meaning
   * - ``this``
     - ``class(instance_view), intent(in)``
     - Passed-object dummy.
   * - ``errmsg``
     - ``character(:), allocatable, intent(out)``
     - Unallocated on success; explanation on failure.

Default behavior
~~~~~~~~~~~~~~~~

The default implementation recognizes the supported dynamic categories
and performs only the following local checks:

.. list-table::
   :header-rows: 1

   * - Category
     - Default check
   * - ``null_view`` or ``boolean_view``
     - Accept.
   * - ``number_view``
     - Accept integer storage; require a finite value for real storage.
   * - ``string_view``
     - Require an associated ``value`` pointer.
   * - ``object_view`` or ``array_view``
     - Accept the category without traversing children.
   * - Other extensions of ``instance_view``
     - Report an invalid instance category.

The default does not check string encoding, object keys or descendants.
It does not verify an adapter's iterator and pointer contracts.

Override contract
~~~~~~~~~~~~~~~~~

An adapter must guarantee that every exposed child is representable, or
override the root's ``check`` to inspect the entire presented subtree.
This includes children that a particular schema may not visit. For
example, the schema ``true`` can accept without traversing any children,
but an exposed nonfinite number must still be rejected.

An override replaces the default check; the inherited implementation is
not called automatically. The override must preserve the relevant local
requirements as well as checking any additional representation constraints.
It must leave application data unchanged. A child type's override alone
does not arrange for that check to run when the child is reached through
another root.

Failure and locations
~~~~~~~~~~~~~~~~~~~~~

An allocated ``errmsg`` makes validation return ``valid()`` false and
``failed()`` true, with a ``runtime/instance`` diagnostic. This is an
evaluation failure, not an ordinary schema mismatch.

The binding receives no path argument and returns no structured location.
If the error concerns a descendant, its explanation should include the
location relative to the supplied root. For example:

.. code-block:: text

   Nonfinite numeric value at #/values/1

Object-name tokens in a JSON Pointer escape ``~`` as ``~0`` and ``/`` as
``~1``. Array positions are zero-based. The pointer supplied this way is
part of the explanatory text; it does not become a separate schema or
instance-location field in the diagnostic.

.. _scalar-views:

Scalar views
------------

Scalar view components are public. Boolean and numeric values are stored
in the view itself. Strings borrow their character storage through a
pointer. Scalar views inherit ``check`` and require no iterator.

Type null_view
~~~~~~~~~~~~~~

``null_view`` extends ``instance_view`` and requires no components. A
declared object or the constructor ``null_view()`` represents JSON null.
Neither a disassociated string pointer nor a disassociated child pointer
represents null.

Type boolean_view
~~~~~~~~~~~~~~~~~

``boolean_view`` extends ``instance_view`` and has one component:

.. code-block:: fortran

   logical :: value = .false.

It represents a JSON boolean. The default value is false. For example,
``boolean_view(value=.true.)`` represents JSON true. Booleans are distinct
from numeric zero and one.

.. _view-number:

Type number
~~~~~~~~~~~

``number`` is a numeric value descriptor, not an ``instance_view``. Its
public components are:

.. code-block:: fortran

   logical :: integral_storage = .false.
   integer(int64) :: i = 0
   real(real64) :: r = 0

The kind names are from ``iso_fortran_env``. When ``integral_storage`` is
true, ``i`` supplies the value and ``r`` is ignored. Otherwise ``r``
supplies the value and ``i`` is ignored. A default-initialized ``number``
therefore holds real zero.

For an ``integer(int64)`` named ``n``, construct the value with
``number(integral_storage=.true., i=n)``. For a finite ``real(real64)``
named ``x``, use ``number(r=x)``. ``int32`` and ``real32`` source values
can be converted to these storage kinds before assignment.

The flag identifies storage, not the complete JSON Schema type result.
A real value such as ``3.0`` also satisfies ``integer``. Integer storage
preserves exact ``int64`` values, including adjacent values beyond
``2**53``. Converting such an integer to real storage can lose information.
Numeric comparison semantics are described in the :doc:`schema_reference`.

Type number_view
~~~~~~~~~~~~~~~~

``number_view`` extends ``instance_view`` and has one component:

.. code-block:: fortran

   type(number) :: value

Its default represents real zero. Assigning ``value`` stores the numeric
descriptor in the view; it does not borrow a pointer to the original
scalar. Nonfinite values in active real storage are not valid instances.

Type string_view
~~~~~~~~~~~~~~~~

``string_view`` extends ``instance_view`` and has one component:

.. code-block:: fortran

   character(:), pointer :: value => null()

The pointer must be associated with the exact default-kind character
storage representing the string. An associated zero-length target is the
empty JSON string. The initially disassociated pointer is an invalid
instance, not an empty string or JSON null.

The bytes must contain valid UTF-8. The default ``check`` verifies pointer
association but does not validate encoding. An adapter is responsible for
guaranteeing valid encoding or rejecting it in its root check.

The characters are already decoded data, not JSON source text. Backslash
escapes are not decoded by the view. Trailing spaces and embedded NUL
characters are significant; a NUL does not terminate the string. Length
constraints count Unicode code points, not Fortran character-storage bytes.

For example, these declarations and statements associate a view with a
four-byte string:

.. code-block:: fortran

   character(4), target :: label = 'mesh'
   type(string_view) :: text

   text%value => label

The target must remain alive and the pointer association must remain valid
throughout use of the view. If an allocatable target is reallocated, a
previous pointer association cannot be assumed to remain valid. Replacing
the target's contents between validation calls changes the next result;
changing them during validation is outside the interface contract.

Container views
---------------

``container_view`` is an abstract extension of ``instance_view`` with the
deferred binding ``begin``. ``object_view`` and ``array_view`` are abstract
extensions of ``container_view``. A concrete container adapter must
implement ``begin``. An object inherits the nondeferred ``mapped`` binding
and may override it.

Objects and arrays have the same iterator interface. Their interpretation
differs: an object uses each child's name, while an array uses its position
in traversal order. An adapter defines how application storage maps to
these JSON structures, including the order of dimensions in a matrix.

.. _view-begin:

Binding container_view%begin
~~~~~~~~~~~~~~~~~~~~~~~~~~~~

.. method-doc::

   call view%begin(it)

   Allocate and initialize an independent iterator at the first child.

.. list-table::
   :header-rows: 1
   :widths: 18 42 40

   * - Argument
     - Declaration
     - Meaning
   * - ``this``
     - ``class(container_view), intent(in)``
     - Passed-object dummy; container being traversed.
   * - ``it``
     - ``class(child_iterator), allocatable, intent(out)``
     - Newly allocated iterator of the adapter's concrete iterator type.

The iterator must be allocated even for an empty container. For an empty
container, its initial ``at_end()`` must be true. Otherwise it initially
identifies the first child. Each call starts a new traversal, regardless
of earlier calls and their current positions.

The evaluator owns and deallocates the returned iterator. Its position
belongs to that iterator rather than to a shared cursor in the container.
Multiple iterators over the same container can coexist. Advancing or
destroying one must not invalidate another iterator or its current view.

The binding has no error-result argument. Representation errors that can
prevent traversal must be handled by the root's ``check`` rather than by
returning an unallocated iterator.

.. _view-mapped:

Binding object_view%mapped
~~~~~~~~~~~~~~~~~~~~~~~~~~

.. method-doc::

   view%mapped(key)

   Return a default logical indicating whether the presented object has
   a member with this exact name.

.. list-table::
   :header-rows: 1
   :widths: 18 42 40

   * - Argument
     - Declaration
     - Meaning
   * - ``this``
     - ``class(object_view), intent(in)``
     - Passed-object dummy.
   * - ``key``
     - ``character(*), intent(in)``
     - Exact member name, including its length.

The default implementation creates an independent iterator and scans
member names until it finds a match or reaches the end. It does not
retrieve child values. An adapter with indexed access can override it.

Names are case-sensitive, and both contents and length must match.
Fortran's blank-padded character equality alone is insufficient: ``'x'``
and ``'x '`` are distinct names. Lookup must agree with the names exposed
by iteration. It must not change any existing iterator's position.

The binding is used for presence checks such as ``required`` and
dependencies. It reports membership in the presented JSON object, which
need not include every field of the underlying application structure.

Child iterators
---------------

``child_iterator`` is abstract and has four deferred bindings. Every
concrete extension implements all four, including ``name`` for an array
iterator. There are no public data components in the base type.

The iterator's logical state is either a current child or the end of the
sequence. The evaluator can inspect a child more than once, skip reading
its value, stop a traversal early or start another traversal. An adapter
must not depend on a single fixed sequence of evaluator calls.

Binding at_end
~~~~~~~~~~~~~~

.. method-doc::

   it%at_end()

   Return a default logical that is true when there is no current child.

The passed-object dummy is
``class(child_iterator), intent(in) :: this``. The function does not
advance the iterator. An empty container is already at the end immediately
after ``begin``. For a nonempty container it becomes true after ``next``
advances past the last child.

Binding next
~~~~~~~~~~~~

.. method-doc::

   call it%next()

   Advance from the current child to the next position.

The passed-object dummy is
``class(child_iterator), intent(inout) :: this``. After the last child,
the iterator is at the end. Advancing may reuse or replace storage for
the previous current view, whose pointer lifetime ends at this point.
It must not modify the underlying application data or other iterators.

Binding name
~~~~~~~~~~~~

.. method-doc::

   it%name()

   Return the current object's member name as an allocatable
   default-character string.

The passed-object dummy is
``class(child_iterator), intent(in) :: this``. The function result has
declaration ``character(:), allocatable :: key``.

For an object, the result must be allocated and contain the exact decoded
UTF-8 name. An allocated zero-length string is a valid empty name.
Names must be unique within the presented object, and trailing spaces
are significant. Do not return a JSON-escaped or JSON-Pointer-escaped
version of the name; the validator performs pointer escaping when
constructing diagnostic paths.

The function does not advance the iterator. The evaluator calls it only
for object children, although array iterators must still implement the
binding. An array implementation may return an empty string.

Binding value
~~~~~~~~~~~~~

.. method-doc::

   it%value()

   Return a pointer to the view of the current child.

The declarations are:

.. code-block:: fortran

   class(child_iterator), target, intent(inout) :: this
   class(instance_view), pointer :: view

``view`` is the function result. In an override, ``this`` has the
adapter's iterator type and retains both ``target`` and ``intent(inout)``.
These permit the result to point to a reusable component of that iterator.

The returned pointer must be associated and have a recognized dynamic
category. It must remain valid until this iterator advances or is
destroyed. The evaluator borrows the pointer; it does not deallocate its
target. An adapter that allocates separate child storage is responsible
for its lifetime and cleanup.

The binding can update iterator-local caches but must not advance the
logical position or change application data. Repeated access at the same
position must present the same logical value without prematurely
invalidating a previously returned pointer. Storage in a procedure-local
temporary that ceases to exist on return cannot satisfy this contract.

``name`` and ``value`` are defined only when ``at_end()`` is false.
The evaluator does not call them for an exhausted iterator. Its own
iterator objects have the ``target`` attribute needed when borrowing
pointers into iterator components.

Traversal and representation contracts
--------------------------------------

.. _view-repeated-traversals:

Repeated traversals
~~~~~~~~~~~~~~~~~~~

For unchanged application data, repeated traversals must describe the
same logical JSON value. Array order is significant. Object member order
is not significant for JSON equality, but membership, names and values
must agree across traversals.

Independent cursors are required even when validation appears to visit
each child once. Composition can evaluate the same container through
several branches. Equality and uniqueness checks can traverse containers
again and keep more than one iterator active at the same time. Traversal
must not consume or mutate the source representation.

Presented members
~~~~~~~~~~~~~~~~~

An adapter may present only a defined subset of its application's fields.
All operations must use that same projection. A member omitted from
iteration must also be absent from ``mapped`` and therefore from property
counts, required-member checks and whole-object comparisons.

Omitting a field from the representation is different from exposing an
unrepresentable value. An exposed child must satisfy the view contracts
even when the current schema does not constrain it. Such errors require
a root check or a representation that guarantees valid children.

.. _view-storage-lifetimes:

Storage lifetimes
~~~~~~~~~~~~~~~~~

The root view, its borrowed data and every pointer target needed for a
traversal must remain valid while validation uses them. A root supplied
as a function result can live for the duration of the call, but this does
not extend the lifetime of separate targets borrowed by its components.
In particular, a constructor's ``target`` dummy does not by itself extend
the lifetime of a temporary actual argument.

A returned child view can contain pointers into application storage or
into its parent iterator's storage. For a container child, that storage
must also support all descendant traversals completed before the parent
iterator advances. Keeping reusable child slots inside each iterator is
permitted; sharing one mutable slot across independent iterators is not.

Protocol requirements
~~~~~~~~~~~~~~~~~~~~~

The evaluator assumes the adapter satisfies these contracts. The root
check does not automatically detect an unallocated iterator, an invalid
child pointer, duplicate keys, a shared cursor or expired storage. The
iteration bindings have no general error-return channel. Representation
errors must be excluded by construction or diagnosed in ``check`` before
schema evaluation.

An adapter's implementation does not need to reproduce schema logic.
Bounds, types, composition, references and diagnostics remain the
validator's responsibility. The adapter supplies the JSON representation
and reliable access to it.
