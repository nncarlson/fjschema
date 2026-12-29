fJSchema
========

fJSchema is a Fortran library for validating JSON data against a schema.
A schema describes the inputs an application accepts. For example, a
simulation can require a positive time step, restrict the choice of
solver and reject misspelled options before starting a run.

Compile the schema once and use it to check each new input. Read JSON
from a file or a character string, or supply a view of data your program
already holds. When a check fails, the diagnostic identifies both the
input value and the rule it violated.

fJSchema supports a subset of JSON Schema Draft 2020-12. It diagnoses
unsupported keywords during compilation and resolves references offline.

Documentation
-------------

* The :doc:`installation_guide` covers prerequisites and using the library
  with CMake or fpm.
* The Examples_ show how to validate a file, reuse a compiled schema
  and resolve references between schemas held in memory.
* The :doc:`user_manual` describes the Fortran interface and diagnostics.
* The :doc:`schema_reference` describes supported keywords and their limits.
* The :doc:`command-line reference <cli>` describes the accompanying
  ``fjschema`` utility for checking files from a shell.
* The :doc:`parameter_list_adapter` lets you validate an existing
  parameter list.
* :doc:`adapters` explains how to validate an application's own data
  structures directly.
* The :doc:`application_data_views` describes the types and binding
  contracts an adapter implements.

The source code is available in the GitHub repository_.
Report problems on the `issue tracker`_.

.. toctree::
   :hidden:
   :maxdepth: 1
   :caption: Contents

   Installation Guide <installation_guide>
   User Manual <user_manual>
   Schema Reference <schema_reference>
   Command-Line Reference <cli>
   ParameterList Adapter <parameter_list_adapter>
   How to Write an Adapter <adapters>
   Application Data View Reference <application_data_views>
