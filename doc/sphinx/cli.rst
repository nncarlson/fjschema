Command-line guide
==================

Run ``fjschema`` with a schema followed by one or more JSON input files.

.. code-block:: text

   fjschema [--] SCHEMA INPUT [INPUT ...]
   fjschema --schema-dir DIR [--] SCHEMA INPUT [INPUT ...]
   fjschema --register URI FILE [--register URI FILE ...] [--] SCHEMA INPUT [INPUT ...]

Put options before the schema filename. Use ``--`` to end option parsing.
The command compiles the schema once, processes inputs in order and
stops at the first failure. The reader accepts comments and rejects
duplicate object keys.

Exit status
-----------

.. list-table::
   :header-rows: 1

   * - Status
     - Meaning
   * - 0
     - All inputs passed. The command prints nothing.
   * - 1
     - An input violated the schema.
   * - 2
     - Incorrect usage, a read or parse error, a schema compilation error
       or a failure during evaluation.

Diagnostics go to standard error. See the :doc:`tutorial` for an example.
To check the structure of a schema itself, use it as the input to the
:ref:`meta-schema <check-schema>`.

Choosing a source for references
--------------------------------

The command never downloads a schema. First resolve each ``$ref``
against the nearest enclosing ``$id`` or, by default, the location of
the referring document. Then choose how to supply the resulting resources.

* **Neither option** is needed if every target is in the root document.
  For example, ``{"$ref":"#/$defs/step"}`` can use a definition in the
  same document.
* **Use** ``--schema-dir`` when all additional resources resolve to
  local files under one directory.
* **Use** ``--register`` when you need to associate resource identifiers
  with particular files. Register every external dependency, including
  those referenced indirectly.

The two options are mutually exclusive. You can mix local fragments,
relative paths and absolute URIs in a schema. What matters is whether
the chosen method can supply every resolved target.

Local files with ``--schema-dir``
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~

Consider this directory tree. Run the commands from the directory
containing ``input.json``.

.. code-block:: text

   input.json
   schemas/
       run.json
       rules/
           count.json
           step.json

Use ``{"steps":100,"dt":0.01}`` for ``input.json``. Put the following
schema in ``schemas/run.json``.

.. code-block:: json

   {
     "type": "object",
     "required": ["steps", "dt"],
     "properties": {
       "steps": {"$ref": "rules/count.json"},
       "dt": {"$ref": "rules/step.json#positive"}
     }
   }

The file ``schemas/rules/count.json`` contains

.. code-block:: json

   {"type":"integer","minimum":1}

The file ``schemas/rules/step.json`` defines the anchor ``positive``.

.. code-block:: json

   {"$anchor":"positive","type":"number","exclusiveMinimum":0}

.. code-block:: sh

   fjschema --schema-dir schemas schemas/run.json input.json

The location of ``schemas/run.json`` supplies the base for both relative
references. The directory option sets the boundary for file access.
It does not change that base or search for matching filenames. Only
regular files reached by query-free local file URIs are eligible.
Symlinks are resolved before the containment check. Use a trusted,
stable tree because checking the path and opening the file are separate
operations.

Identifiers with ``--register``
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~

Keep the files where they are. Add a root ``$id`` to ``schemas/run.json``,
leaving the two references unchanged.

.. code-block:: json

   {
     "$id": "https://example.org/models/run.json",
     "type": "object",
     "required": ["steps", "dt"],
     "properties": {
       "steps": {"$ref": "rules/count.json"},
       "dt": {"$ref": "rules/step.json#positive"}
     }
   }

The relative path ``rules/step.json`` now resolves to
``https://example.org/models/rules/step.json``. Allowing directory access
cannot supply this HTTPS resource. Give the command two explicit mappings.

.. code-block:: sh

   fjschema \
     --register https://example.org/models/rules/count.json schemas/rules/count.json \
     --register https://example.org/models/rules/step.json schemas/rules/step.json \
     schemas/run.json input.json

In each pair, ``URI`` identifies the document and ``FILE`` is the local
file to read. Leave ``#positive`` on the reference. It selects an anchor
inside the registered document. You could move the file to a different
directory and change only the ``FILE`` argument.

The final two arguments are still the root schema and the input. The
command registers the root automatically under its file URI. All
registered documents must compile, even those the input never uses.
For the equivalent Fortran calls see :ref:`registry`.
