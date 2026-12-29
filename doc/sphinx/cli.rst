fjschema(1)
===========

Synopsis
--------

.. code-block:: text

   fjschema [OPTIONS] [--] SCHEMA INPUT [INPUT ...]

Description
-----------

``fjschema`` validates JSON files against the subset of JSON Schema
Draft 2020-12 supported by fJSchema. It compiles SCHEMA once and checks
each INPUT in order, stopping at the first failure. All schema files
require strict JSON syntax. Input files use strict JSON by default.
The reader rejects duplicate object keys. Diagnostics go to standard error.

The command resolves references offline. Relative references use the
nearest enclosing ``$id`` or, by default, the location of the referring
document. Omit ``--schema-dir`` and ``--register`` when the root document
contains all targets.

Options
-------

The following syntax extensions can be combined and apply to every INPUT.

``--allow-comments``
   Accept ``//`` line comments and non-nested ``/* ... */`` block comments.

``--allow-bang-comments``
   Accept ``!`` line comments.

``--allow-trailing-commas``
   Accept one final comma in a nonempty array or object.

``--allow-leading-decimal-point``
   Accept numbers such as ``.5``, ``-.5`` and ``.5e-3``.

The following options control schema lookup.

``--schema-dir DIR``
   Allow the validator to read additional schema files under DIR. The
   directory limits file access and does not change the base URI.
   Only regular files reached by query-free local file URIs are eligible.
   Symlinks are resolved before checking containment. Use a trusted,
   stable directory because the path check and file open are separate.

``--register URI FILE``
   Read a schema from FILE and register it under the document identifier
   URI. Repeat this option for each external dependency, including
   indirect ones. The command registers the root under its file URI.
   All registered documents must compile. No other files are searched.

``--``
   End option processing. Place all options before SCHEMA.

``--schema-dir`` and ``--register`` are mutually exclusive. A schema may
mix fragments, relative references and absolute URIs as long as the chosen
method supplies all resolved targets.

Exit status
-----------

**0**
   All inputs passed. The command prints nothing.

**1**
   An input violated the schema.

**2**
   Incorrect usage, a read or parse error, a schema compilation error
   or a failure during evaluation.

Examples
--------

Check two inputs against a self-contained schema
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~

.. code-block:: sh

   fjschema example/run.schema.json example/run.json \
     example/invalid.json

With the supplied files the second input fails at ``/dt`` and the command
exits with status 1. To check a schema's structure, use it as input to
the supplied meta-schema.

.. code-block:: sh

   fjschema fjschema-meta-schema.json example/run.schema.json

Allow extensions in hand-edited input
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~

To accept ``//`` comments and trailing commas in both input files, run

.. code-block:: sh

   fjschema --allow-comments --allow-trailing-commas \
     settings.schema.json first.json second.json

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

Both references resolve relative to ``schemas/run.json``. The files
are under ``schemas``, so the directory option permits access.

Identifiers with ``--register``
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~

Keep the same files and add the following member to the root object
in ``schemas/run.json``, leaving both references unchanged.

.. code-block:: text

   "$id": "https://example.org/m/run.json"

The relative path ``rules/step.json`` now resolves to
``https://example.org/m/rules/step.json``. Allowing directory access
cannot supply this HTTPS resource. Give the command two explicit mappings.

.. code-block:: sh

   fjschema \
     --register https://example.org/m/rules/count.json \
       schemas/rules/count.json \
     --register https://example.org/m/rules/step.json \
       schemas/rules/step.json \
     schemas/run.json input.json

In each pair, ``URI`` identifies the document and ``FILE`` is the local
file to read. Leave ``#positive`` on the reference. It selects an anchor
inside the registered document. You could move the file to a different
directory and change only the ``FILE`` argument.
