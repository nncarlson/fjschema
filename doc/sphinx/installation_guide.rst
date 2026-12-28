fJSchema installation guide
============================

To try fJSchema without installing it, follow :ref:`build-install`.
For a Fortran application, you can also :ref:`embed the library <embed>`
with CMake or :ref:`use fpm <fpm>` without installing fJSchema first.

Prerequisites
-------------

Use a Fortran 2018 compiler and its companion C compiler on a system with POSIX
``realpath`` and ``stat``. The fYAJL parser requires the Fortran 2018
IEEE floating-point mode interfaces.

.. list-table::
   :header-rows: 1

   * - Fortran compiler
     - Minimum supported version
   * - GNU Fortran (``gfortran``)
     - 15
   * - Intel Fortran (``ifx``)
     - 2026.0
   * - LLVM Flang (``flang``)
     - 21.1
   * - NAG Fortran (``nagfor``)
     - 7.2

Choose one of the following build systems.

* CMake 3.21 or newer
* Fortran Package Manager (fpm), tested with 0.13.0

Standalone CMake builds require Python 3 for the command-line tests.
Embedded builds and fpm need Python only if you include those tests.

fJSchema requires **PCRE2 10.33 or later** for regular expression matching.
Ensure that the PCRE2 development package for your system is installed.
It must provide the header ``pcre2.h`` and the 8-bit library with Unicode
support. CMake can locate PCRE2 using either a CMake package or
``pkg-config`` metadata for ``libpcre2-8``. With fpm, make sure the compiler
can find ``pcre2.h`` and the linker can find ``-lpcre2-8``.

fJSchema uses `fYAJL <https://github.com/nncarlson/fyajl>`_ to read
JSON. With CMake, you can use an existing fYAJL 2.x installation.
By default, CMake searches for one first. If it finds none, it downloads
and builds fYAJL for you. The fpm build fetches fYAJL from GitHub.

If you use an existing fYAJL installation, build fJSchema with the
same Fortran compiler used to build fYAJL. Fortran module files
are compiler-specific. For details on selecting an installation or
building offline, see :ref:`fyajl-provider`.

Getting the source
------------------

Obtain the fJSchema source by downloading a release tarball or cloning
the GitHub repository.

Download a release tarball
~~~~~~~~~~~~~~~~~~~~~~~~~~

Visit the
`fJSchema Releases page <https://github.com/nncarlson/fjschema/releases>`_
and select **Source code (tar.gz)** under **Assets** for the release you
want to build. For version 0.9.0, unpack the archive and enter the source
directory with the following commands.

.. code-block:: sh

   tar -xzf fjschema-0.9.0.tar.gz
   cd fjschema-0.9.0

Clone the repository
~~~~~~~~~~~~~~~~~~~~

.. code-block:: sh

   git clone https://github.com/nncarlson/fjschema.git
   cd fjschema

The default branch contains the development sources. To build from a
release tag, check out that tag before configuring.

CMake
-----

.. _build-install:

Build, test, and install
~~~~~~~~~~~~~~~~~~~~~~~~

Set ``FC`` to your Fortran compiler and ``CC`` to its companion C compiler
before the first configuration. Then configure, build, and test fJSchema
from the source directory.

.. code-block:: sh

   cmake -S . -B build
   cmake --build build --parallel
   ctest --test-dir build --output-on-failure

To see the result of each individual test case, run
``ctest --test-dir build -V``.

To use an existing fYAJL installation, add
``-DCMAKE_PREFIX_PATH=/path/to/fyajl`` to the first command, replacing
``/path/to/fyajl`` with the fYAJL installation prefix. To make configuration
fail if CMake cannot find fYAJL, also add
``-DFJSCHEMA_FYAJL_PROVIDER=SYSTEM``. See :ref:`fyajl-provider`
for other options.

A standalone build produces a shared library by default. For a static
library, configure with ``-DBUILD_SHARED_LIBS=OFF``. Static libraries
use position-independent code by default. To disable it, add
``-DCMAKE_POSITION_INDEPENDENT_CODE=OFF``. Use a separate build directory
when changing compilers.

You can run the command directly from the build directory. From the
source directory, try the two inputs from the :doc:`tutorial`.

.. code-block:: sh

   build/fjschema example/run.schema.json example/run.json
   build/fjschema example/run.schema.json example/invalid.json

The first command succeeds silently. The second reports that ``dt`` must
be greater than zero and exits with status 1.

If you want to install fJSchema, replace ``$HOME/local`` with your installation prefix
in the following command.

.. code-block:: sh

   cmake --install build --prefix "$HOME/local"

If CMake downloaded fYAJL, this command installs it under the same
prefix as fJSchema. If CMake found an existing fYAJL installation,
it leaves it unchanged.

Verify the installed command
~~~~~~~~~~~~~~~~~~~~~~~~~~~~

Add the installation's ``bin`` directory to your search path. The supplied
meta-schema describes the subset of JSON Schema supported by fJSchema.
Use it to check a small schema.

.. code-block:: sh

   export PATH="$HOME/local/bin:$PATH"
   printf '%s\n' '{"type":"integer","minimum":1}' > build/count.schema.json
   fjschema "$HOME/local/share/fjschema/meta-schema.json" build/count.schema.json

Success is silent. Continue with the :doc:`tutorial` to validate an input
file or see the :doc:`command reference <cli>` for options and exit codes.

Using fJSchema in your CMake project
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~

Use the installed library
^^^^^^^^^^^^^^^^^^^^^^^^^

The library and Fortran modules are installed in ``lib`` and the CMake
package in ``lib/cmake/fJSchema``. For an application in ``main.F90``, use
the following ``CMakeLists.txt``.

.. code-block:: cmake

   cmake_minimum_required(VERSION 3.21)
   project(MyApp LANGUAGES Fortran)
   find_package(fJSchema CONFIG REQUIRED)
   add_executable(my_app main.F90)
   target_link_libraries(my_app PRIVATE fJSchema::fjschema)

The target supplies the module search paths and link dependencies.
Configure from the application source directory.

.. code-block:: sh

   cmake -S . -B build -DCMAKE_PREFIX_PATH="$HOME/local"
   cmake --build build

If fYAJL is installed separately, list both prefixes, for example
``-DCMAKE_PREFIX_PATH="$HOME/local;/opt/fyajl"``. Package discovery never
downloads fYAJL. A static fJSchema installation also needs PCRE2 at
application link time.

To verify the package independently, build the supplied consumer from
the **fJSchema source directory**. It reads JSON, compiles a schema and
matches a Unicode string against a regular expression.

.. code-block:: sh

   cmake -S test/consumer -B build/consumer -DCMAKE_PREFIX_PATH="$HOME/local"
   cmake --build build/consumer
   ctest --test-dir build/consumer --output-on-failure

.. _embed:

Build as part of an application
^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^

Place the source tree in ``external/fjschema`` in your application.
Replace the ``find_package`` call above with

.. code-block:: cmake

   add_subdirectory(external/fjschema)

The same ``fJSchema::fjschema`` target is available when adding the source
through ``FetchContent``. The parent controls ``BUILD_SHARED_LIBS`` and
``CMAKE_POSITION_INDEPENDENT_CODE``. Installing the parent also installs
fJSchema and any fYAJL it fetched. To omit them from the installation,
use ``add_subdirectory(external/fjschema EXCLUDE_FROM_ALL)``. Linking to
the target still builds the library. If you distribute a shared build,
make sure the libraries are available at runtime.

Embedded builds omit the command and tests by default. Set
``FJSCHEMA_BUILD_CLI`` to ``ON`` before adding the directory to build and
install the command. To include the tests, use

.. code-block:: cmake

   enable_testing()
   set(FJSCHEMA_BUILD_TESTING ON)
   add_subdirectory(external/fjschema)

Tests build the command for their own use. Run them with
``ctest --test-dir build -R '^fjschema[.]' --output-on-failure``.
Both options apply only to embedded builds. Standalone builds always
include the command and the core tests.

.. _cmake-parameter-list:

Use the ParameterList adapter
^^^^^^^^^^^^^^^^^^^^^^^^^^^^^

To :ref:`validate a parameter list <parameter-list>`, link your application
to the adapter target. With installed packages, use

.. code-block:: cmake

   find_package(fJSchema CONFIG REQUIRED)
   fjschema_add_parameter_list_adapter()

   add_executable(my_app main.F90)
   target_link_libraries(my_app PRIVATE fJSchema::parameter_list_adapter)

The helper reuses an existing ``ParameterList::parameter_list`` target.
Otherwise it calls ``find_package(ParameterList CONFIG REQUIRED)``.
Include the ParameterList installation prefix in ``CMAKE_PREFIX_PATH``
if needed. The adapter target supplies both libraries and their Fortran
module search paths.

The same helper is available after ``add_subdirectory(external/fjschema)``.
If you embed both libraries, add both source directories before calling
the helper. Use a single fYAJL target for both readers.

The CMake installation includes the adapter source. The helper compiles
it once in your project as a static library with its own module directory.
Several executables can link to this target. Projects that do not call
the helper have no dependency on ParameterList.

.. _fyajl-provider:

Choose how CMake obtains fYAJL
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~

If a parent project provides ``fYAJL::fyajl``, fJSchema always reuses it.
The parent is then responsible for providing a compatible 2.x library
and arranging its installation. Otherwise ``FJSCHEMA_FYAJL_PROVIDER``
selects one of three modes.

``AUTO`` (default)
   Look for an installed fYAJL 2.x package. If none is found, fetch and
   build v2.1.1.

``SYSTEM``
   Require an installed package. For example, to use a local installation
   without downloading anything, configure with

   .. code-block:: sh

      cmake -S . -B build -DFJSCHEMA_FYAJL_PROVIDER=SYSTEM \
        -DCMAKE_PREFIX_PATH=/path/to/fyajl-install

``FETCH``
   Build the pinned release from source. For an offline build, point
   CMake to an unpacked fYAJL v2.1.1 source tree.

   .. code-block:: sh

      cmake -S . -B build -DFJSCHEMA_FYAJL_PROVIDER=FETCH \
        -DFETCHCONTENT_SOURCE_DIR_FYAJL=/path/to/fyajl-source

Optional builds
~~~~~~~~~~~~~~~

To test the :ref:`Parameter List adapter <parameter-list>`, configure
with ``-DFJSCHEMA_TEST_PARAMETER_LIST=ON`` and include the ParameterList
and fYAJL installation prefixes in ``CMAKE_PREFIX_PATH``. The test uses
the same fYAJL target for both readers. This option is only for running
fJSchema's integration test.

To build this documentation locally, install the Python requirements
in a virtual environment and run

.. code-block:: sh

   python -m pip install -r doc/sphinx/requirements.txt
   cmake -S . -B build -DBUILD_HTML=ON
   cmake --build build --target fjschema-doc

Open ``build/html/index.html``. You can also run ``sphinx-build -W -b html
doc/sphinx build/html`` directly.

.. _fpm:

Fortran Package Manager
-----------------------

Use as an application dependency
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~

For a local checkout, add the following to your application's ``fpm.toml``.
The path is relative to that manifest.

.. code-block:: toml

   [dependencies]
   fjschema = { path = "external/fjschema" }

To track the development branch instead, use

.. code-block:: toml

   [dependencies]
   fjschema = { git = "https://github.com/nncarlson/fjschema.git", branch = "master" }

Your application can now ``use fjschema``. Even with a local fJSchema
checkout, fpm fetches fYAJL v2.1.1 from GitHub. The manifest selects
the PCRE2 link option for each supported compiler.

.. _fpm-parameter-list:

Use the ParameterList adapter
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~

With fpm 0.13, use a local checkout or unpacked source archive of
fJSchema. A Git dependency cannot select a package in a subdirectory
of the repository. Keep the source tree intact and point your application's
``fpm.toml`` at the nested package.

.. code-block:: toml

   [dependencies]
   fjschema-parameter-list = { path = "external/fjschema/adapters/parameter-list" }

This single dependency supplies the :ref:`adapter <parameter-list>`,
fJSchema from the same source tree and ParameterList v1.0.0 from GitHub.

Build and test fJSchema
~~~~~~~~~~~~~~~~~~~~~~~

From the fJSchema source directory, run

.. code-block:: sh

   fpm build
   fpm test
   fpm run -- meta-schema.json meta-schema.json

The last command checks the meta-schema against itself. ``fpm test`` runs
the lifetime, registry and vector adapter tests. Run the command-line tests
and then a separate application that depends only on fJSchema with

.. code-block:: sh

   for suite in check meta_schema mesh vof sample_schemas; do
     fpm run --runner "python3 test/$suite.py"
   done
   (cd test/fpm-consumer && fpm run)

Use ``fpm install --prefix "$HOME/local"`` to install the command, library
and modules. The meta-schema remains in the source tree. Use the CMake
installation if you need the CMake package.
