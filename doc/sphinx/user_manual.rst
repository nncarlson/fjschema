fJSchema user manual
====================

This manual describes the public Fortran interface in the ``fjschema``
module. It assumes familiarity with Fortran and JSON. The
:doc:`installation_guide` covers building the library and linking it to
an application. The :doc:`schema_reference` defines the supported subset
of JSON Schema Draft 2020-12 and its implementation limits.

Part I introduces the principal types and illustrates the basic validation
workflow with a complete example. Part II describes the core interface
for reading JSON, compiling schemas and validating instances. Part III
describes the advanced facilities for supplying collections of schemas
and controlling reference resolution.

The Examples_ provide complete programs and longer walkthroughs. The
:doc:`command-line reference <cli>` describes the accompanying utility.

Part I: Overview
----------------

1. Introduction and basic workflow
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~

Schemas and instances
^^^^^^^^^^^^^^^^^^^^^

A *schema* describes the constraints an input must satisfy. The value
being checked is the *instance*. A :ref:`json_document <manual-document>`
owns one parsed JSON value, which may be a scalar, an array or an object.
It can hold either a schema or an instance.

A :ref:`compiled_schema <manual-compiled-schema>` holds the rules obtained
by compiling a schema. Compilation checks the schema, prepares its rules
and resolves references. The compiled schema can then validate any number
of instances without retaining the original schema document.

Validation can fail to complete. If it completes, the instance is
either invalid or valid. A
:ref:`validation_result <manual-result>` distinguishes these outcomes
and supplies a diagnostic message. Validation does not modify the instance
or insert values from a schema's ``default`` keywords. An application
must still check relationships and external data that its schema does not
describe.

Public interface
^^^^^^^^^^^^^^^^

All names in the following table are exported by the ``fjschema`` module.
The types have private components. Their public operations are listed below.

.. list-table::
   :header-rows: 1
   :widths: 30 45 25

   * - Name
     - Purpose
     - Reference
   * - ``json_document``
     - Own a parsed JSON value.
     - :ref:`manual-document`
   * - ``json_from_file``
     - Read a document from a file.
     - :ref:`manual-read-file`
   * - ``json_from_string``
     - Read a document from a character string.
     - :ref:`manual-read-string`
   * - ``JSON_ALLOW_*`` flags
     - Enable selected JSON syntax extensions.
     - :ref:`manual-reader-options`
   * - ``compiled_schema``
     - Compile rules and validate instances.
     - :ref:`manual-compiled-schema`
   * - ``validation_result``
     - Report the outcome of validation.
     - :ref:`manual-result`
   * - ``schema_registry``
     - Hold an explicitly supplied collection of schemas.
     - :ref:`manual-registry-type` (advanced)

``compiled_schema`` has the bindings :ref:`load <manual-load>`,
:ref:`compile <manual-compile>`, :ref:`validate <manual-validate>` and
:ref:`from_registry <manual-from-registry>`. ``validation_result`` has
:ref:`failed <manual-failed>`, :ref:`valid <manual-valid>` and
:ref:`message <manual-message>`. ``schema_registry`` has the overloaded
binding :ref:`register <manual-register>`. ``json_document`` supports assignment.

A ``json_document`` is an opaque container used for validation. It provides
no means of extracting individual values. An application reads its settings
into its own data structures using its usual input procedures. Alternatively,
it can validate those data structures directly through an
:doc:`adapter <adapters>`, such as the one supplied for
:doc:`ParameterList <parameter_list_adapter>`.

A complete example
^^^^^^^^^^^^^^^^^^

With the following schema in ``settings.schema.json``, both input members
are required and unknown members are rejected.

.. code-block:: json

   {
     "type": "object",
     "required": ["steps", "dt"],
     "properties": {
       "steps": {"type": "integer", "minimum": 1},
       "dt": {"type": "number", "exclusiveMinimum": 0}
     },
     "additionalProperties": false
   }

The file ``settings.json`` contains the instance.

.. code-block:: json

   {"steps": 100, "dt": 0.01}

The program compiles the schema once, reads the instance and checks it.
Its file names are relative to the working directory.

.. code-block:: fortran

   program check_settings
     use iso_fortran_env, only: error_unit
     use fjschema, only: compiled_schema, json_document, &
                        json_from_file, validation_result
     implicit none
     type(compiled_schema) :: schema
     type(json_document) :: input
     type(validation_result) :: result
     character(:), allocatable :: errmsg

     call schema%load('settings.schema.json', errmsg)
     if (allocated(errmsg)) error stop errmsg

     call json_from_file('settings.json', input, errmsg)
     if (allocated(errmsg)) error stop errmsg

     call schema%validate(input, result)
     if (result%failed()) then
       write(error_unit, '(a)') result%message('settings.json')
       error stop 2
     else if (.not. result%valid()) then
       write(error_unit, '(a)') result%message('settings.json')
       error stop 1
     end if
     print '(a)', 'Settings accepted'
   end program check_settings

For the supplied instance, the program prints ``Settings accepted``.
Setting ``dt`` to zero produces the diagnostic illustrated in
:ref:`manual-diagnostics`.

The :ref:`load <manual-load>` binding combines reading and compilation.
Alternatively, a schema can be read into a ``json_document`` and passed
to :ref:`compile <manual-compile>`. Neither operation must be repeated
when only the instance changes.

Interface conventions
^^^^^^^^^^^^^^^^^^^^^

Square brackets in signatures enclose optional arguments. They are
notation, not Fortran syntax. Argument tables give the declared type,
intent, optionality and default where applicable. All character arguments
use the default character kind.

The readers, compilation procedures and registration procedures return
an allocatable character argument named ``errmsg``. It is unallocated on
success and allocated with an explanation on failure. Each call replaces
its previous state; the caller need not deallocate it before another call.

``validate`` reports its outcome through ``validation_result`` instead.
An invalid instance is an ordinary validation outcome. It is distinct
from failure to read a document, compile a schema or complete evaluation.
The library returns these conditions to the caller; it does not stop the
program. The example above chooses to stop.

Part II: Core interface
-----------------------

2. JSON documents and readers
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~

.. _manual-document:

Type json_document
^^^^^^^^^^^^^^^^^^

.. code-block:: fortran

   use fjschema, only: json_document, json_from_file, json_from_string

   type(json_document) :: document

A document owns its parsed value, including nested objects and arrays.
A newly declared document is empty. An empty document is distinct from
one containing JSON ``null``. Reading ``'null'`` constructs a nonempty
document containing that JSON value.

Both readers replace the document's previous contents. A failed read
leaves it empty. Compilation and registration reject an empty document
through ``errmsg``; validation reports an evaluation failure.

After a successful read, the document is independent of the source string
or file. Its storage is released when the object is finalized, including
when an allocatable document is deallocated. Passing a document to
compilation, registration or validation does not consume it.

Ordinary assignment makes an independent deep copy, including for
self-assignment. Reusing the original document does not change the copy.
For an allocatable destination, allocate it before assignment.

.. code-block:: fortran

   type(json_document), allocatable :: copy

   allocate(copy)
   copy = document

.. warning::

   Do not use ``allocate(copy, source=document)``. Sourced allocation
   bypasses defined assignment and leaves both documents owning the same
   storage.

Numeric input
^^^^^^^^^^^^^

Both readers store integer literals as signed 64-bit integers. A literal
with a decimal point or exponent is converted to ``real(real64)``. For
example, ``2`` is stored as an integer and ``2.0`` and ``2e0`` as reals.
An integer outside the signed 64-bit range or a real that overflows
causes a read error. Rounding during conversion to real can affect
:ref:`numeric comparisons <numeric-comparisons>`.

.. _manual-reader-options:

Reader options
^^^^^^^^^^^^^^

Both readers require strict JSON syntax by default. To accept extensions
in hand-edited input, pass one of the following integer constants from
``fjschema`` as ``options``, or combine flags with ``ior`` or ``iany``.

``JSON_ALLOW_COMMENTS``
   Allow ``//`` line comments and non-nested ``/* ... */`` block comments.

``JSON_ALLOW_BANG_COMMENTS``
   Allow ``!`` line comments.

``JSON_ALLOW_TRAILING_COMMAS``
   Allow a single final comma in a nonempty array or object.

``JSON_ALLOW_LEADING_DECIMAL_POINT``
   Allow numbers such as ``.5``, ``-.5`` and ``.5e-3``.

For example, to accept C-style comments and trailing commas in a file,
use the following declarations and call.

.. code-block:: fortran

   use fjschema, only: json_document, json_from_file, &
       JSON_ALLOW_COMMENTS, JSON_ALLOW_TRAILING_COMMAS
   integer, parameter :: flags = ior(JSON_ALLOW_COMMENTS, JSON_ALLOW_TRAILING_COMMAS)
   type(json_document) :: input
   character(:), allocatable :: errmsg

   call json_from_file('settings.json', input, errmsg, options=flags)
   if (allocated(errmsg)) error stop errmsg

Options apply only to the current call. Omitting ``options`` or passing
zero disables all extensions. Unsupported bits produce a read error.
Both readers always validate UTF-8 in strings, reject duplicate object
keys and require exactly one complete JSON value. Enabled comments may
appear wherever whitespace is allowed.

Schema files read by the compiler and schema text passed to
``registry%register`` use strict JSON syntax. To use extensions in a
schema, read it explicitly and pass the resulting ``json_document`` to
``schema%compile`` or ``registry%register``.

.. _manual-read-file:

Procedure json_from_file
^^^^^^^^^^^^^^^^^^^^^^^^

.. method-doc::

   call json_from_file(filename, document, errmsg [,options])

   Read one complete JSON value from a file into a document.

.. list-table::
   :header-rows: 1
   :widths: 17 43 40

   * - Argument
     - Declaration
     - Meaning
   * - ``filename``
     - ``character(*), intent(in)``
     - File to read.
   * - ``document``
     - ``type(json_document), intent(out)``
     - Parsed value on success; empty on failure.
   * - ``errmsg``
     - ``character(:), allocatable, intent(out)``
     - Unallocated on success; explanation on failure.
   * - ``options``
     - ``integer, optional, intent(in)``
     - :ref:`Syntax extension flags <manual-reader-options>`. Default: zero.

The file is opened for reading and closed before return. Failure to open
or read it, invalid JSON and duplicate keys produce an allocated
``errmsg``. Reading does not check whether the value is a valid schema.

.. _manual-read-string:

Procedure json_from_string
^^^^^^^^^^^^^^^^^^^^^^^^^^

.. method-doc::

   call json_from_string(text, document, errmsg [,options])

   Read one complete JSON value from a character string into a document.

.. list-table::
   :header-rows: 1
   :widths: 17 43 40

   * - Argument
     - Declaration
     - Meaning
   * - ``text``
     - ``character(*), intent(in)``
     - JSON text to parse.
   * - ``document``
     - ``type(json_document), intent(out)``
     - Parsed value on success; empty on failure.
   * - ``errmsg``
     - ``character(:), allocatable, intent(out)``
     - Unallocated on success; explanation on failure.
   * - ``options``
     - ``integer, optional, intent(in)``
     - :ref:`Syntax extension flags <manual-reader-options>`. Default: zero.

The caller may modify or release ``text`` after the call returns. Invalid
JSON or duplicate keys produce an allocated ``errmsg`` and an empty
document. Reading does not compile a schema.

3. Compiled schemas and validation
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~

.. _manual-compiled-schema:

Type compiled_schema
^^^^^^^^^^^^^^^^^^^^

.. code-block:: fortran

   use fjschema, only: compiled_schema

   type(compiled_schema) :: schema

A compiled schema owns its validation rules. A newly declared object is
uncompiled. Its public bindings are:

.. list-table::
   :header-rows: 1

   * - Binding
     - Operation
   * - :ref:`load <manual-load>`
     - Read and compile a root schema file.
   * - :ref:`compile <manual-compile>`
     - Compile a parsed schema document.
   * - :ref:`validate <manual-validate>`
     - Check an instance against the compiled rules.
   * - :ref:`from_registry <manual-from-registry>`
     - Compile an explicitly supplied schema collection (advanced).

Each compilation entry point replaces the previous compiled schema.
After any compilation failure the object is uncompiled; its previous
rules are not retained. Calling ``validate`` on an uncompiled object
returns an evaluation failure.

Successful compilation retains no pointers to the original schema
documents. They may be replaced or released afterward. A compiled schema
may be reused for multiple instances. Validation neither changes its rules
nor retains instance data between calls. Assignment makes an independent
copy. Recompiling either object leaves the other unchanged.

.. _manual-load:

Binding load
^^^^^^^^^^^^

.. method-doc::

   call schema%load(filename, errmsg [,directory])

   Read a schema file and compile it as the root schema.

.. list-table::
   :header-rows: 1
   :widths: 17 43 40

   * - Argument
     - Declaration
     - Meaning
   * - ``filename``
     - ``character(*), intent(in)``
     - Root schema file.
   * - ``errmsg``
     - ``character(:), allocatable, intent(out)``
     - Unallocated on success; explanation on failure.
   * - ``directory``
     - ``character(*), optional, intent(in)``
     - Directory permitting lookup of additional schema files.
       Omission disables that lookup.

The root and any referenced files must use strict JSON syntax.
The root must be a regular file whose canonical location can be
determined. Its absolute file URI supplies the initial retrieval URI;
``filename`` labels its diagnostics. An ``$id`` in the schema may establish
a different base for references.

Without ``directory``, compilation can resolve references within the
supplied document and its embedded resources, but does not read other
schema files. Specifying a directory permits the controlled lookup
described in :ref:`manual-local-files`. It does not change the base URI.

Read errors, invalid or unsupported schema constructs, conflicting
identifiers and unresolved references produce an allocated ``errmsg``.
The object is left uncompiled on failure, including a failure to read the
root file. All references are resolved before successful return.

.. _manual-compile:

Binding compile
^^^^^^^^^^^^^^^

.. method-doc::

   call schema%compile(document, errmsg [,source] [,base_uri] [,directory])

   Compile an already parsed schema document.

.. list-table::
   :header-rows: 1
   :widths: 17 43 40

   * - Argument
     - Declaration
     - Meaning
   * - ``document``
     - ``type(json_document), intent(in)``
     - Parsed schema; must not be empty.
   * - ``errmsg``
     - ``character(:), allocatable, intent(out)``
     - Unallocated on success; explanation on failure.
   * - ``source``
     - ``character(*), optional, intent(in)``
     - Schema label in diagnostics. Default: ``'schema'``.
   * - ``base_uri``
     - ``character(*), optional, intent(in)``
     - Fragment-free retrieval URI. Default: ``'memory:/'``.
   * - ``directory``
     - ``character(*), optional, intent(in)``
     - Directory permitting lookup of additional schema files.
       Omission disables that lookup.

The document must contain a schema supported by fJSchema. Syntax checking
by a JSON reader alone does not establish this. The compiler checks the
schema and resolves every reference, including those in unused definitions.
The document is unchanged and may be replaced or released after return.

``source`` affects diagnostic labeling. It does not locate the document
or establish a base URI. ``base_uri`` supplies the initial base for
reference resolution. It is resolved against ``memory:/`` and must omit
the fragment delimiter ``#`` even for an empty fragment. Neither argument
reads a file by itself. See
:ref:`manual-memory-schemas` for their use with schemas held in memory.

An empty document, an invalid retrieval URI, invalid or unsupported schema
constructs, conflicting identifiers or unresolved references produce an
allocated ``errmsg`` and leave the object uncompiled. Only
:ref:`from_registry <manual-from-registry>` uses registered schemas.

.. _manual-validate:

Binding validate
^^^^^^^^^^^^^^^^

.. method-doc::

   call schema%validate(value, result)

   Check an instance against the compiled schema.

.. list-table::
   :header-rows: 1
   :widths: 17 43 40

   * - Argument
     - Declaration
     - Meaning
   * - ``value``
     - ``type(json_document), intent(in)``
     - Parsed instance; must not be empty.
   * - ``result``
     - ``type(validation_result), intent(out)``
     - Outcome and diagnostics for this call.

The schema must have been compiled successfully. An uncompiled schema
produces a ``runtime/uncompiled`` failure. An empty document produces a
``runtime/instance`` failure. These are evaluation failures rather than
ordinary schema violations; ``result%failed()`` is true.

Validation leaves the schema and instance unchanged. It does not retain
pointers to the instance after return. Each call replaces ``result`` with
an independent result. Other result objects from earlier calls remain
usable, including after the schema or instance has been replaced.

An application can also validate its own data structures directly,
without converting them to JSON. For this purpose, the generic accepts
``class(instance_view), intent(in)`` for ``value``, where ``instance_view``
is exported by the ``fjschema_instance`` module. See :doc:`adapters` and
the :doc:`application_data_views`. The supplied :doc:`parameter_list_adapter`
is one example.

4. Validation results and diagnostics
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~

.. _manual-result:

Type validation_result
^^^^^^^^^^^^^^^^^^^^^^

.. code-block:: fortran

   use fjschema, only: validation_result

   type(validation_result) :: result

The result owns the outcome and diagnostics of one validation call.
Its public bindings are ``failed``, ``valid`` and ``message``. Its
components, including individual diagnostic records, are private.

After a call to ``validate``, check ``failed()`` first. If it returns false,
use ``valid()`` to determine whether the instance satisfies the schema.

.. list-table::
   :header-rows: 1

   * - Outcome
     - ``failed()``
     - ``valid()``
     - ``message()``
   * - Evaluation failed
     - True
     - False
     - Explanation of the failure
   * - Invalid
     - False
     - False
     - Schema violation and locations
   * - Valid
     - False
     - True
     - Empty string

A newly declared result does not represent a completed validation.
Assigning a result to another result object copies its state and
diagnostics independently. Reusing one result object does not change
earlier copies.

.. _manual-failed:

Binding failed
^^^^^^^^^^^^^^

.. method-doc::

   result%failed()

   Return a default logical that is true if an evaluation failure
   prevented validation from completing.

An ordinary schema violation returns false. Evaluation failures include
an uncompiled schema, an empty or unusable instance, a schema cycle at
the same instance location, or a regular expression matching limit.
The :doc:`schema_reference` describes feature-specific runtime conditions.

.. _manual-valid:

Binding valid
^^^^^^^^^^^^^

.. method-doc::

   result%valid()

   Return a default logical that is true if the completed validation
   accepted the instance.

False means either an invalid instance or an evaluation failure.
Use ``failed`` to distinguish them.

.. _manual-message:

Binding message
^^^^^^^^^^^^^^^

.. method-doc::

   result%message([instance])

   Return the diagnostic as an allocatable default-character string.

.. list-table::
   :header-rows: 1
   :widths: 17 43 40

   * - Argument
     - Declaration
     - Meaning
   * - ``instance``
     - ``character(*), optional, intent(in)``
     - Instance label in the message. Default: ``'instance'``.

The returned string is empty after successful validation. Otherwise it
contains an explanation and available locations. Passing a filename
changes the instance label; it does not read that file. The schema label
is established during compilation or registration and is not changed by
this argument.

.. _manual-diagnostics:

Diagnostic locations and format
^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^

For the introductory example, changing ``dt`` to zero makes
``result%message('settings.json')`` return:

.. code-block:: text

   settings.json#/dt
   invalid/exclusiveMinimum settings.schema.json#/properties/dt/exclusiveMinimum Numeric bound violated

The first line identifies the instance value. The second contains the
diagnostic category and code, the schema location, and an explanation.
Here ``invalid`` denotes an ordinary violation and ``exclusiveMinimum``
identifies the assertion. A ``runtime`` category denotes an evaluation
failure.

Locations after ``#`` are JSON Pointers. The empty pointer denotes the
root. Object members use their names; array positions are zero-based.
Within a name, ``~0`` represents ``~`` and ``~1`` represents ``/``.
For example, ``/items/0`` identifies the first element of the member
``items``. A missing required member points to the containing object,
because the missing value has no location in the instance.

Validation reports one primary diagnostic for an invalid instance. It
does not enumerate every violation. A composition failure may include
additional, indented diagnostics for individual branches.

An error in a referenced schema identifies the
relevant schema location, which may be in another document. Some runtime
failures have no schema or instance location. The schema reference
describes reporting for composition and individual keywords.

The reporting interface supplies text through ``message``. The diagnostic
records are private. Use ``failed`` and ``valid`` for control flow. The
wording of a message may change.

Part III: Advanced interface
----------------------------

This part describes schema collections and reference resolution controls.
It is not needed for a self-contained schema. The entry point determines
how other schema documents can be supplied.

.. list-table::
   :header-rows: 1

   * - Entry point
     - Root schema
     - Additional documents
   * - ``load``
     - A file
     - Local lookup only when ``directory`` is supplied
   * - ``compile``
     - A parsed document
     - Local lookup only when ``directory`` is supplied
   * - ``from_registry``
     - A resource in a registry
     - Only the registered collection

Embedded resources within supplied documents are available in every case.
The library never retrieves schemas from the network. All reference
resolution is completed during compilation; validation performs no schema
file access.

5. Reference resolution controls
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~

Identifiers and document locations
^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^

Four names have distinct roles:

.. list-table::
   :header-rows: 1

   * - Name
     - Role
   * - Source label
     - Identifies a schema document in diagnostics.
   * - Retrieval URI
     - Supplies the initial base for references and remains a lookup alias.
   * - Resource identifier
     - An ``$id`` establishes a resource's canonical identifier and base.
   * - File location
     - A physical file that the caller supplies or permits the compiler to read.

For ``load``, the retrieval URI is derived from the root file's canonical
location. For ``compile``, it comes from ``base_uri``. Registration assigns
one through its ``uri`` argument.

A relative ``$ref`` resolves against the nearest enclosing resource's
base URI. For example, in a resource identified by
``https://example.org/models/run.json``, the reference
``../rules/step.json#positive`` selects the anchor ``positive`` in
``https://example.org/rules/step.json``. This HTTPS identifier does not
cause a network request. The application must supply the resource,
normally through a registry.

A root ``$id`` can establish a canonical identifier different from the
retrieval URI; the retrieval URI remains usable as an alias. A nested
``$id`` starts an embedded resource. The :doc:`schema_reference` defines
resource, anchor and fragment behavior in detail.

.. _manual-memory-schemas:

Schemas supplied in memory
^^^^^^^^^^^^^^^^^^^^^^^^^^

Without ``base_uri``, ``compile`` uses ``memory:/``. A relative
``base_uri`` is itself resolved against ``memory:/``. Providing a source
label alone does not establish a document location.

For example, after reading a schema into ``document``, this call uses
``embedded settings`` in diagnostics and ``memory:/models/run.json`` as
its retrieval URI:

.. code-block:: fortran

   call schema%compile(document, errmsg, source='embedded settings', &
                       base_uri='models/run.json')

The base controls how references are interpreted; it does not make
other documents available. Use a registry to supply those documents
explicitly.

For relative references in a schema without an overriding ``$id``, set
``base_uri`` to the schema's absolute file URI and supply ``directory``.
An absolute file URI in ``$ref`` or an enclosing ``$id`` can also direct
references to local files. In every case, ``directory`` must permit the
lookup. A filename in ``source`` alone has no effect on resolution.

.. _manual-local-files:

Allowing local schema files
^^^^^^^^^^^^^^^^^^^^^^^^^^^

The optional ``directory`` argument to ``load`` or ``compile`` permits
additional local files to satisfy references. The directory limits access;
it does not act as a search path or change the base URI. Each reference
is first resolved to a resource URI, then checked for permitted lookup.

Only query-free local file URIs of the form ``file:///...`` are eligible.
The target must be a regular file under the permitted directory.
Symbolic links are resolved before containment is checked. An HTTPS URI
cannot be supplied by directory lookup, even if a file with a matching
basename exists there. The library does not search by basename.

The explicitly named root file is not restricted to the permitted
directory. The directory constraint applies to additional files read
while resolving references.

For example, ``schemas/run.json`` may contain this schema:

.. code-block:: json

   {
     "type": "object",
     "properties": {
       "dt": {"$ref": "rules/step.json"}
     }
   }

The file ``schemas/rules/step.json`` contains:

.. code-block:: json

   {"type": "number", "exclusiveMinimum": 0}

This call permits the referenced file to be read:

.. code-block:: fortran

   call schema%load('schemas/run.json', errmsg, directory='schemas')

With no ``$id`` changing the base, the reference resolves relative to
``schemas/run.json``. The target is under ``schemas``, so lookup is
permitted. Without ``directory``, the unresolved reference causes
compilation to fail.

Adding ``"$id":"https://example.org/models/run.json"`` to the root
changes the reference to an HTTPS resource. The same local directory
permission can no longer supply it. Register the documents explicitly
instead, using the resolved identifiers.

The directory and its contents must remain trusted and stable during
compilation: path checking and file opening are separate operations.
The :doc:`command-line reference <cli>` gives corresponding file layouts
and shell invocations.

6. Schema registries
~~~~~~~~~~~~~~~~~~~~

.. _registry:
.. _manual-registry-type:

Type schema_registry
^^^^^^^^^^^^^^^^^^^^

.. code-block:: fortran

   use fjschema, only: schema_registry

   type(schema_registry) :: registry

A registry holds schema documents supplied explicitly by the application.
It has one public binding, ``register``, with overloads for JSON text and
parsed documents. A newly declared registry is empty.

Registration checks schema structure and translates the document's rules.
References are linked later by ``compiled_schema%from_registry``, so
documents may be registered before their dependencies. Registration order
does not affect the completed collection's ability to resolve references.

The registry owns the translated data. Original text or parsed documents
may be modified or released after registration. The registry itself is
unchanged by ``from_registry`` and can be reused to compile a collection
with a different root. Assignment makes an independent copy of the
registry. Registering another document in one copy leaves the other
unchanged.

.. _manual-register:

Binding register
^^^^^^^^^^^^^^^^

.. method-doc::

   call registry%register(uri, text, errmsg)
   call registry%register(uri, document, errmsg)

   Add a schema document under a retrieval URI.

.. list-table::
   :header-rows: 1
   :widths: 17 43 40

   * - Argument
     - Declaration
     - Meaning
   * - ``uri``
     - ``character(*), intent(in)``
     - Retrieval URI and diagnostic label for this document.
   * - ``text``
     - ``character(*), intent(in)``
     - Schema JSON text for the text overload.
   * - ``document``
     - ``type(json_document), intent(in)``
     - Parsed schema for the document overload; must not be empty.
   * - ``errmsg``
     - ``character(:), allocatable, intent(out)``
     - Unallocated on success; explanation on failure.

Exactly one of ``text`` and ``document`` is supplied, according to the
overload. The text overload requires strict JSON syntax. The document
overload uses the already parsed value, regardless of the reader options.

``uri`` is a fragment-free retrieval URI reference. Relative names are
resolved against ``memory:/``; for example, ``models/run.json`` denotes
``memory:/models/run.json``. Absolute identifiers, including HTTPS URIs,
are also accepted. These identifiers need not denote existing files.
An ``$id`` in the schema may establish a different canonical identifier.

Registration rejects invalid schema structure, unsupported constructs,
invalid identifiers and conflicts with existing resources. Registering
an existing retrieval URI is an error, not an update, even if the new
document has the same contents. Conflicting canonical resource identifiers
are also errors. Failure preserves every previously registered entry.

Registration does not require reference targets to have been registered
yet. Successful registration therefore does not guarantee that the
collection will compile. A malformed reference or unresolved target may
be diagnosed during ``from_registry``.

.. _manual-from-registry:

Binding compiled_schema%from_registry
^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^

.. method-doc::

   call schema%from_registry(registry, uri, errmsg)

   Compile the registered collection with the identified resource as root.

.. list-table::
   :header-rows: 1
   :widths: 17 43 40

   * - Argument
     - Declaration
     - Meaning
   * - ``registry``
     - ``type(schema_registry), intent(in)``
     - Collection supplying the root and all dependencies.
   * - ``uri``
     - ``character(*), intent(in)``
     - Fragment-free identifier of the root resource.
   * - ``errmsg``
     - ``character(:), allocatable, intent(out)``
     - Unallocated on success; explanation on failure.

Relative ``uri`` values are resolved against ``memory:/``, as in
registration. Root selection accepts a retrieval URI or a canonical
resource identifier present in the collection. The selected resource
can be a document root or an embedded resource.

The entire collection is linked, including unused definitions and
documents not reachable from the selected root. All its references must
resolve. An unknown root, malformed reference or missing target produces
an allocated ``errmsg`` and leaves ``schema`` uncompiled. This entry point
never supplements the registry through filesystem or network lookup.

On success, ``schema`` is independent of the registry. Subsequent
registrations do not change it. The registry may be released, or used
again to compile another schema.

A compact registry example
^^^^^^^^^^^^^^^^^^^^^^^^^^

This example splits the introductory settings schema into two documents.
It registers the root first and the rule for ``dt`` second. The fragment
assumes an appropriate ``use fjschema`` statement.

.. code-block:: fortran

   type(schema_registry) :: registry
   type(compiled_schema) :: schema
   character(:), allocatable :: errmsg

   call registry%register('models/run.json', &
     '{"type":"object","required":["steps","dt"],' // &
     '"properties":{"steps":{"type":"integer","minimum":1},' // &
     '"dt":{"$ref":"../rules/step.json"}},' // &
     '"additionalProperties":false}', errmsg)
   if (allocated(errmsg)) error stop errmsg

   call registry%register('rules/step.json', &
     '{"type":"number","exclusiveMinimum":0}', errmsg)
   if (allocated(errmsg)) error stop errmsg

   call schema%from_registry(registry, 'models/run.json', errmsg)
   if (allocated(errmsg)) error stop errmsg

The reference resolves from ``memory:/models/run.json`` to
``memory:/rules/step.json``. Neither name requires a corresponding file.
The compiled schema can now be passed instances using the core
``validate`` interface. The Examples_ include a complete registry program.
