Fortran user guide
==================

Use the ``fjschema`` module to compile a schema, read input and check
the input against the compiled schema. The two documents have different
roles. A schema describes the rules. The input being checked is called
the *instance*. Both can come from files or strings.

Reading JSON
------------

This example reads a schema and an integer from strings. Once the schema
is compiled, the same document variable can hold the instance.

.. code-block:: fortran

   program check_count
     use fjschema
     implicit none
     type(compiled_schema) :: schema
     type(json_document) :: doc
     type(validation_result) :: result
     character(:), allocatable :: errmsg

     call json_from_string('{"type":"integer","minimum":1}', doc, errmsg)
     if (allocated(errmsg)) error stop errmsg
     call schema%compile(doc, errmsg)
     if (allocated(errmsg)) error stop errmsg
     call json_from_string('12', doc, errmsg)
     if (allocated(errmsg)) error stop errmsg
     call schema%validate(doc, result)
     if (.not. result%valid()) error stop result%message()
   end program

.. method-doc::

   call json_from_file(filename, document, errmsg)
   call json_from_string(text, document, errmsg)

   Read JSON from a file or a character string into a ``json_document``.
   The document owns the parsed value, including nested objects and arrays.
   Pass it to ``schema%validate`` for input data or to ``schema%compile``
   or ``registry%register`` for a schema.

Both readers replace the previous contents of the document. A failed
read leaves it empty, which is distinct from a document containing JSON
``null``. An empty document produces an error if used for compilation,
registration or validation. The Examples_ show both readers in use.

Ordinary assignment (``copy = input``) makes an independent deep copy. You can
then reuse ``input`` without affecting ``copy``. For an allocatable
destination, use ``allocate(copy)`` followed by ``copy = input``.

.. warning::

   Avoid ``allocate(copy, source=input)``. Sourced allocation bypasses
   defined assignment and leaves both documents owning the same storage.

Compiling a schema
------------------

Reading, registration and compilation all leave the allocatable character
string ``errmsg`` unallocated on success. On failure it contains a printable
explanation, including the source and schema location when known.

Square brackets indicate optional arguments.

.. method-doc::

   call schema%load(filename, errmsg [,directory])

   Read and compile a schema file. Its location supplies the initial
   base URI. Specify ``directory`` to allow references to additional
   files under that directory.

.. method-doc::

   call schema%compile(document, errmsg [,source] [,base_uri] [,directory])

   Compile a parsed ``json_document``. The diagnostic label ``source``
   defaults to ``schema``. The retrieval URI ``base_uri`` defaults to
   ``memory:/``. Supply a file URI and ``directory`` to resolve relative
   references on the filesystem.

.. method-doc::

   call schema%from_registry(registry, uri, errmsg)

   Compile the collection in ``registry`` with the document identified by
   ``uri`` as the root. Only this entry point uses registered resources.
   See :ref:`registry` for an example.

Each entry point replaces the previous schema. Compilation builds a temporary
graph and transfers ownership on success. After a failure, calling ``validate``
reports an uncompiled schema. The compiled schema retains no pointers
to the original documents.

Checking the result
-------------------

.. method-doc::

   call schema%validate(value, result)

   Check a ``json_document`` or an application view against the compiled
   schema. Each call returns an independent ``validation_result``.

.. method-doc::

   result%valid()
   result%failed()
   result%message([instance])

   The two logical functions distinguish an invalid input from a failure
   to complete validation. The optional character argument ``instance``
   labels the input in the message and defaults to ``instance``.

.. list-table::
   :header-rows: 1

   * - Outcome
     - ``result%valid()``
     - ``result%failed()``
     - ``result%message()``
   * - Valid
     - true
     - false
     - Empty string
   * - Invalid
     - false
     - false
     - Violations and their locations
   * - Evaluation failed
     - false
     - true
     - Explanation of the failure

The empty JSON Pointer denotes the root. Missing properties point to their
containing object. Other child failures point to the offending member or
zero-based array position.

.. _registry:

Loading referenced schemas
--------------------------

Use a registry to supply schemas explicitly or enable local file lookup.
See :doc:`schema_reference` for the rules governing resource identifiers,
anchors and relative references.

In-memory registration
~~~~~~~~~~~~~~~~~~~~~~

.. code-block:: fortran

   use fjschema
   implicit none
   type(schema_registry) :: registry
   type(compiled_schema) :: schema
   character(:), allocatable :: errmsg

   call registry%register('models/input.json', &
     '{"properties":{"scale":{"$ref":"../core/number.json#positive"}}}',errmsg)
   if (allocated(errmsg)) error stop errmsg
   call registry%register('core/number.json', &
     '{"$anchor":"positive","type":"number","exclusiveMinimum":0}',errmsg)
   if (allocated(errmsg)) error stop errmsg
   call schema%from_registry(registry,'models/input.json',errmsg)
   if (allocated(errmsg)) error stop errmsg

.. method-doc::

   call registry%register(uri, text, errmsg)
   call registry%register(uri, document, errmsg)

   Register JSON text or a ``json_document`` under the given URI.
   Registration checks schema structure and stores the translated nodes
   in the registry. A failed registration leaves previous entries intact.
   Relative names resolve against ``memory:/``. Absolute URIs, including
   HTTPS identifiers, also work.

Relative names let the registry preserve the directory relationships of
schemas embedded in an application at build time.

``from_registry`` copies the registry and links the entire collection,
including unused definitions. All references in that collection must resolve.
Registration order is immaterial. The compiled graph is independent of the
registry. Register the root as well as its dependencies. Compilation from a
registry never searches the filesystem.

Local files
~~~~~~~~~~~

``schema%load('schemas/input.json',errmsg,directory='schemas')`` permits
additional local files below ``schemas``. Without ``directory=``, only
explicitly supplied documents and embedded resources are available.

See the :doc:`command-line reference <cli>` for corresponding file layouts.

Validating application data
---------------------------

An *instance view* presents an existing value to the validator as a JSON
scalar, array or object. This lets an application check data it already
holds without writing and parsing a JSON document. Pass the view to
``schema%validate`` in place of a ``json_document``. Keep the underlying
data alive and unchanged until the call returns.

For a parameter list, use the supplied adapter below. For another
representation, see :doc:`adapters`.

.. _parameter-list:

Validating a parameter list
~~~~~~~~~~~~~~~~~~~~~~~~~~~

The optional `adapter`_ lets you validate a list from
`ParameterList <https://github.com/nncarlson/parameter-list>`_.
See the installation guide for :ref:`CMake <cmake-parameter-list>`
and :ref:`fpm <fpm-parameter-list>` instructions.

Compile a component schema once using any of the compilation interfaces. Pass
the component's existing sublist directly to the evaluator. For example, an initializer can begin with this check.

.. code-block:: fortran

   subroutine init(params, schema, result)
     use parameter_list_type, only: parameter_list
     use parameter_list_schema_adapter, only: parameter_list_instance
     use fjschema, only: compiled_schema, validation_result
     type(parameter_list), intent(inout) :: params
     type(compiled_schema), intent(in) :: schema
     type(validation_result), intent(out) :: result

     call schema%validate(parameter_list_instance(params), result)
     if (.not.result%valid()) return

     ! Extract parameters, supply defaults and check application-specific relationships.
   end subroutine init

The supplied list is the root of the instance. For example, the path
``/y-axis/intervals/0`` is relative to the mesh sublist. Validation neither
inserts defaults nor retains pointers to parameters. If the caller changes the
list, the next validation observes its current contents.

+------------------------------+----------------------------------------------+
| Parameter List value         | Interpretation                               |
+==============================+==============================================+
| List or sublist              | Object                                       |
+------------------------------+----------------------------------------------+
| int32 or int64               | Integer                                      |
+------------------------------+----------------------------------------------+
| Finite real32 or real64      | Number, also an integer when mathematically  |
|                              | integral                                     |
+------------------------------+----------------------------------------------+
| Default logical or character | Boolean or UTF-8 string                      |
+------------------------------+----------------------------------------------+
| Vector                       | Array of scalars                             |
+------------------------------+----------------------------------------------+
| Matrix ``a(m,n)``            | Array of n arrays, each containing one       |
|                              | column of m scalars                          |
+------------------------------+----------------------------------------------+

ParameterList's reader enforces its JSON subset when it constructs the list.
Validation uses the stored values. Integer conversions already performed by the
reader cannot be undone. Fixed-length character elements include all padding in
equality and code-point counts. Put common element constraints under ``items``.

A program can add parameters of other types, such as complex numbers or
application-defined types. The adapter omits these parameters from the
object it presents to the validator. For example, a complex parameter
named ``z`` cannot satisfy ``required: ["z"]`` and does not count as an
additional property. The same rule applies to entire vectors and matrices
of unsupported types. A sublist whose members are all omitted appears as
an empty object. Validation leaves the original list unchanged.

Successful validation applies only to the object the adapter presents.
It does not guarantee that a particular Fortran ``get`` call will succeed.
For example, a real value of ``3.0`` satisfies an integer schema, but an
integer getter requires a stored integer of the requested kind.

If an optional integer parameter ``steps`` holds a complex value, the
validator sees no ``steps`` property. ParameterList still finds the value,
so ``call params%get('steps', steps, default=100)`` reports a type mismatch.
The default applies only when the parameter is absent from the list.
Use distinct names for application-specific data or pass ``stat`` to
``get`` and check the result.

Nonfinite reals, including array elements, cause a ``runtime/instance``
diagnostic at the offending location. The adapter checks the supplied
subtree before evaluating the schema, even for unconstrained members.

See `the parameter tests`_
for examples comparing the two readers and revalidating a modified mesh
sublist.

Truchas integration tests
-------------------------

The `sample schemas`_ describe individual components of Truchas, a
simulation code. The `compilation test`_ tries each schema as a root,
registering its dependencies under the URIs obtained by resolving
references against the referring documents' ``$id`` values. Matching a
URI's filename to a sample file is specific to the test. The library
itself never searches by filename.

The `VOF integration test`_ validates a complete input against seven
documents using two offline workflows.

- Register the six dependencies of ``vof_2d.schema.json`` (including the
  indirect dependency ``scalar_func.schema.json``) with the original files and
  their generated identifiers. A missing registration fails compilation.
- Load the root from a temporary installation tree with ``--schema-dir``.
  Copies omit the generated ``$id`` declarations so relative references use the
  local file locations. All ``$ref`` values are unchanged.

Both workflows check diagnostic locations for an invalid time step and an
invalid scalar function inside a region. The original files are unchanged.

The `mesh integration test`_ loads
the original mesh schema and exercises both external and generated meshes. It
checks schema acceptance and diagnostic locations. Truchas still needs to check
file contents, coordinate ordering and the relationship between breakpoint and
interval counts.
