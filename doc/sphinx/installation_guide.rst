fJSchema installation guide
============================

fJSchema can be built as a standalone library or compiled as a
dependency of your application. Both CMake and the Fortran Package Manager
(fpm) are supported. A separate library installation is optional.

For instructions on using fJSchema with ParameterList, see the
:doc:`parameter_list_adapter`.

Prerequisites
-------------

Use a Fortran 2018 compiler and companion C compiler on a system with
POSIX ``realpath`` and ``stat``. CMake builds require CMake 3.21 or newer.
The fpm build has been tested with fpm 0.13.0.

fJSchema has been tested with GNU Fortran 15 and 16, NAG Fortran 7.2,
Intel oneAPI ifx 2026, LLVM Flang 21–23, and LFortran 0.71.

Standalone CMake builds require Python 3 for the command-line tests.
Embedded builds require Python only when testing is enabled.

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

To test the :ref:`ParameterList adapter <parameter-list>`, configure
with ``-DFJSCHEMA_TEST_PARAMETER_LIST=ON`` and include the ParameterList
and fYAJL installation prefixes in ``CMAKE_PREFIX_PATH``. The test uses
the same fYAJL target for both readers. This option is only for running
fJSchema's integration test.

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

To install fJSchema, replace ``/path/to/install`` with your installation
prefix and run

.. code-block:: sh

   cmake --install build --prefix /path/to/install

If CMake downloaded fYAJL, this command installs it under the same
prefix as fJSchema. If CMake found an existing fYAJL installation,
it leaves it unchanged.

The installation includes the :doc:`fjschema command <cli>` in
``bin`` and the meta-schema in ``share/fjschema``.

See Examples_ for instructions on running the programs built by CMake.

Verify the installation
~~~~~~~~~~~~~~~~~~~~~~~

A small CMake consumer is provided in ``test/packaging``. After installing
with CMake, run the following from the fJSchema source directory.

.. code-block:: sh

   cmake -S test/packaging -B build/consumer \
     -DCMAKE_PREFIX_PATH=/path/to/install
   cmake --build build/consumer
   ctest --test-dir build/consumer --output-on-failure

If fYAJL is installed separately and CMake cannot find it, include both
installation prefixes in ``CMAKE_PREFIX_PATH`` as shown in
`Use an installed library`_.

This exercises the installed package's module paths and link dependencies
by building and running a program that reads JSON, compiles a schema and
matches a Unicode string against a regular expression.

Using fJSchema in your CMake project
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~

Use an installed library
^^^^^^^^^^^^^^^^^^^^^^^^

Build your application with the same Fortran compiler used to build
fJSchema and fYAJL. Use compatible compiler options across all three
builds. With Intel Fortran, use the same module procedure naming
convention throughout.

Add the following to your application's ``CMakeLists.txt``.

.. code-block:: cmake

   cmake_minimum_required(VERSION 3.21)
   project(MyApp LANGUAGES Fortran)

   find_package(fJSchema CONFIG REQUIRED)
   add_executable(my_app main.F90)
   target_link_libraries(my_app PRIVATE fJSchema::fjschema)

Your application does not need to link explicitly against fYAJL or PCRE2.
``fJSchema::fjschema`` supplies the link dependencies and Fortran module
search paths.

When you configure the application, CMake must be able to find both
fJSchema and fYAJL. If you installed them under the same prefix, supply
that prefix once.

.. code-block:: sh

   cmake -S . -B build -DCMAKE_PREFIX_PATH=/path/to/install
   cmake --build build

If fYAJL is installed elsewhere and CMake cannot find it automatically,
include both installation prefixes in ``CMAKE_PREFIX_PATH``.

.. code-block:: sh

   cmake -S . -B build \
     '-DCMAKE_PREFIX_PATH=/path/to/install;/path/to/fyajl'

``find_package(fJSchema)`` never downloads fYAJL. If you installed fJSchema
as a static library, CMake must also find PCRE2 when configuring your
application.

.. _embed:

Build as part of an application
^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^

Place the fJSchema source tree in ``external/fjschema`` within your
application. You can use a Git submodule or unpack a release archive
there. Then add the directory to your application's ``CMakeLists.txt``.

.. code-block:: cmake

   cmake_minimum_required(VERSION 3.21)
   project(MyApp LANGUAGES Fortran)

   add_subdirectory(external/fjschema)
   add_executable(my_app main.F90)
   target_link_libraries(my_app PRIVATE fJSchema::fjschema)

This builds the library with the application's compiler and makes its
module search paths available through the same target as an installed
package. No separate installation is required. The same embedded-build
behavior applies when you add the source tree through CMake's
``FetchContent`` mechanism.

Embedded builds omit the command and tests by default. They always omit
examples and documentation. They inherit the parent project's
``BUILD_SHARED_LIBS`` and ``CMAKE_POSITION_INDEPENDENT_CODE`` settings.

Installing the application also installs fJSchema and any fYAJL that
fJSchema fetched. To omit both from the installation, use the following
form of ``add_subdirectory``.

.. code-block:: cmake

   add_subdirectory(external/fjschema EXCLUDE_FROM_ALL)

``EXCLUDE_FROM_ALL`` also excludes fJSchema targets from the application's
default build. CMake still builds the library because the application
links to it.

If you build shared libraries, make sure the installed application can
locate them at runtime.

To build and install the ``fjschema`` command, set ``FJSCHEMA_BUILD_CLI``
to ``ON`` before adding the subdirectory and omit ``EXCLUDE_FROM_ALL``.

To include fJSchema's tests in the application's test suite, enable
testing at the top level and set the test option before adding the
subdirectory.

.. code-block:: cmake

   enable_testing()
   set(FJSCHEMA_BUILD_TESTING ON)
   add_subdirectory(external/fjschema)

Enabling tests also builds the command for their use. Only
``FJSCHEMA_BUILD_CLI`` enables its installation. If you use
``EXCLUDE_FROM_ALL``, build the test executables and the command
explicitly before running CTest.

The test names begin with ``fjschema.``. To run just these tests, use

.. code-block:: sh

   ctest --test-dir build -R '^fjschema[.]' --output-on-failure

Both options apply only to embedded builds. Standalone builds always
include the command, examples and core tests.

.. _fyajl-provider:

Choose how CMake obtains fYAJL
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~

If the parent project already defines ``fYAJL::fyajl``, fJSchema reuses
that target in every provider mode. The parent is responsible for
supplying a compatible fYAJL 2.x target and arranging for its
installation if needed.

Otherwise, set ``FJSCHEMA_FYAJL_PROVIDER`` when configuring.

.. list-table::
   :header-rows: 1
   :widths: 15 85

   * - Setting
     - Behavior
   * - ``AUTO``
     - Default. Search for an installed fYAJL 2.x package. Fetch and build
       v2.1.1 if no suitable package is found.
   * - ``SYSTEM``
     - Require an installed fYAJL 2.x package. Do not download it.
   * - ``FETCH``
     - Build fYAJL from source without searching for an installed package.

To reuse an existing installation, specify its prefix when configuring.

.. code-block:: sh

   cmake -S . -B build \
     -DFJSCHEMA_FYAJL_PROVIDER=SYSTEM \
     -DCMAKE_PREFIX_PATH=/path/to/fyajl \
     -DCMAKE_INSTALL_PREFIX=/path/to/install

For an offline CMake build, supply a local fYAJL v2.1.1 source tree.

.. code-block:: sh

   cmake -S . -B build \
     -DFJSCHEMA_FYAJL_PROVIDER=FETCH \
     -DFETCHCONTENT_SOURCE_DIR_FYAJL=/path/to/fyajl-source

The source-tree override avoids downloading fYAJL. The local tree must
already contain the required source.

Installing fJSchema also installs fetched fYAJL and can overwrite an
existing fYAJL installation in the destination prefix. To reuse it,
select ``SYSTEM`` and identify its prefix at configuration time.
Passing a new prefix only to ``cmake --install`` does not change the
dependency selected during configuration.

.. _fpm:

fpm
---

Use as an application dependency
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~

To use a release of fJSchema, add the following dependency to your
application's ``fpm.toml``.

.. code-block:: toml

   [dependencies]
   fjschema = { git = "https://github.com/nncarlson/fjschema.git", tag = "v0.9.0" }

Alternatively, specify a local source tree using a path relative to
the application's ``fpm.toml``.

.. code-block:: toml

   [dependencies]
   fjschema = { path = "external/fjschema" }

Your application can then ``use fjschema`` without a separate installation.

The fJSchema manifest declares fYAJL at Git tag ``v2.1.1``. The fpm build
fetches this dependency automatically, even when fJSchema itself is a
local path dependency. The manifest also selects the PCRE2 link option
for each of the compilers listed above.

fpm 0.13.0 uses the application's compiler flags when building dependencies.
For LFortran, add these settings to your application's ``fpm.toml``.
If you already have a default profile, append ``"compiler"`` to its feature list.

.. code-block:: toml

   [features]
   compiler.lfortran.flags = "--std=f23 --no-implicit-arg-casting"

   [profiles]
   default = ["compiler"]

Build and test fJSchema
~~~~~~~~~~~~~~~~~~~~~~~

From the fJSchema source directory, build the library and run its tests.

.. code-block:: sh

   fpm build
   fpm test

See Examples_ for instructions on running the programs with fpm.

Use ``fpm install --prefix /path/to/install`` to install the command, library
and modules. The meta-schema remains in the source tree. Use the CMake
installation if you need the CMake package.
