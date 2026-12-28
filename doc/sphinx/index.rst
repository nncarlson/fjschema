fJSchema
========

fJSchema checks JSON data against a schema, a set of rules describing
the values an application accepts. For example, a simulation can require a
positive time step, restrict the choice of solver and reject misspelled
options before starting a run.

Use the ``fjschema`` command to check files from a shell or a script.
In a Fortran application, compile the schema once and validate each new
input against it. You can also supply a view of data your application
already holds, such as a parameter list.

fJSchema supports a subset of JSON Schema Draft 2020-12. It diagnoses
unsupported keywords when compiling a schema. All references are resolved
offline.

Documentation
-------------

* The :doc:`installation_guide` covers prerequisites, installing the command
  and using the library with CMake or fpm.
* The :doc:`tutorial` walks through a simulation input, a failed check
  and a Fortran program that performs the same check.
* The :doc:`cli` explains exit codes and how to supply referenced schemas.
* The :doc:`user_guide` describes the Fortran interface, schema registries
  and adapters for application data.
* The :doc:`schema_reference` lists supported keywords, their behavior
  and limits, and how to check a schema.

The repository_ includes `sample schemas`_ for simulation components.
Report problems on the `issue tracker`_.

.. toctree::
   :hidden:
   :maxdepth: 1
   :caption: Contents

   Installation Guide <installation_guide>
   Tutorial <tutorial>
   Command-Line Guide <cli>
   User Guide <user_guide>
   Schema Reference <schema_reference>
