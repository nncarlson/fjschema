Tutorial
========

Suppose a program takes a fixed number of time steps. A run with a zero
time step would never advance the simulation. We'll catch that mistake
before calling the solver, first from the shell and then from Fortran.

Start with the :ref:`CMake installation <build-install>`. The files below
are in the `example directory`_. Run the commands from that directory.

.. code-block:: sh

   cd example

Describe the input
------------------

Here is a small input file, ``run.json``.

.. literalinclude:: ../../example/run.json
   :language: json

The number of steps must be a positive integer. The time step can be
fractional but must be greater than zero. Save the rules separately in
``run.schema.json``.

.. literalinclude:: ../../example/run.schema.json
   :language: json

The outer ``type`` requires an object. Each entry in ``properties``
constrains a value **if the member is present**. Without ``required``,
an empty object would pass. With ``additionalProperties`` set to
``false``, a misspelled name such as ``step`` also triggers an error.

Check two runs
--------------

.. code-block:: sh

   fjschema run.schema.json run.json

The command exits successfully with no output. Now look at ``invalid.json``.

.. literalinclude:: ../../example/invalid.json
   :language: json

Supply both files to check them against the same compiled schema.

.. code-block:: sh

   fjschema run.schema.json run.json invalid.json

The command accepts the first file and returns status 1 for the second.
The diagnostic begins with

.. code-block:: text

   invalid.json#/dt
   invalid/exclusiveMinimum run.schema.json#/properties/dt/exclusiveMinimum Numeric bound violated

The first line points to the input member. The second identifies the
rule and its location in the schema. Changing ``dt`` to ``0.01`` fixes
the input. Changing ``exclusiveMinimum`` to ``minimum`` would instead
change the rule to accept zero.

Check the same input in Fortran
-------------------------------

An application can use the library directly. In ``check_run.F90``,
``schema%load`` reads and compiles the schema once. Each call to ``check``
reads a new document and passes it to the same compiled schema.

.. literalinclude:: ../../example/check_run.F90
   :language: fortran
   :start-at: program check_run

The reader allocates its message only on error. After validation,
``result%failed()`` indicates that the validator could not complete the
check. If the check completed, ``result%valid()`` tells you whether the
input satisfied the schema. An application can report a violation and
ask for corrected input instead of stopping.

Build the example with the installed package, still in ``example``.

.. code-block:: sh

   cmake -S . -B ../build/tutorial -DCMAKE_PREFIX_PATH="$HOME/local"
   cmake --build ../build/tutorial
   ../build/tutorial/check_run

With the supplied files the program deliberately stops at the same
``dt`` violation. To try a successful run, change ``dt`` in
``invalid.json`` to a positive value and run the program again. No
recompilation is needed.

For a rule shared by several schemas, see :doc:`cli`. To validate data
already in memory, see :doc:`user_guide`.
