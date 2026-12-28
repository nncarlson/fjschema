[![CI](https://github.com/nncarlson/fjschema/actions/workflows/ci.yml/badge.svg)](https://github.com/nncarlson/fjschema/actions/workflows/ci.yml)

# fJSchema

fJSchema is a Fortran library and command-line tool for checking JSON data
against a schema. Use it to catch missing inputs, misspelled options and
out-of-range values before an application starts work. Diagnostics identify
both the offending value and the schema rule it violated.

The `fjschema` command checks one or more files. A Fortran program can
compile a schema once and reuse it with the built-in JSON reader or with
data the application already holds.

## Documentation

The [documentation home](doc/sphinx/index.rst) introduces the guides.
To read them as a local website, follow the [HTML build instructions](doc/README.md).

- [Installation guide](doc/sphinx/installation_guide.rst) — prerequisites, CMake and fpm, including embedded builds.
- [Tutorial](doc/sphinx/tutorial.rst) — check a simulation input from the shell and from [Fortran](example/check_run.F90).
- [Command-line guide](doc/sphinx/cli.rst) — exit codes, local schema directories and explicit registrations.
- [User guide](doc/sphinx/user_guide.rst) — the library interface, diagnostics and adapters for application data.
- [Schema reference](doc/sphinx/schema_reference.rst) — supported keywords, examples and implementation limits.

## Scope

fJSchema implements a subset of JSON Schema Draft 2020-12. It supports
nested objects and arrays, numeric and string constraints, regular expressions,
conditional rules, schema composition and references across documents.
References are resolved offline. Applications control which documents are
available to the validator.

Unsupported keywords cause a compilation error. For example,
`patternProperties` and `unevaluatedProperties` are unsupported, and
`multipleOf` requires a positive integer-valued divisor. Patterns use
PCRE2 syntax. The supplied [meta-schema](meta-schema.json) checks the
structure of a schema against this subset.

## Try it

A simulation needs a positive time step. The [example schema](example/run.schema.json)
requires `dt` to be a number greater than zero. From the source directory,
use the installed command to check two inputs.

```sh
fjschema example/run.schema.json example/run.json example/invalid.json
```

The first file passes. The second has `"dt": 0`, so the command exits with
status 1 and reports

```text
example/invalid.json#/dt
invalid/exclusiveMinimum example/run.schema.json#/properties/dt/exclusiveMinimum Numeric bound violated
```

## Build from source

Use a Fortran 2018 compiler (GCC 15 or newer for GNU Fortran), a C compiler
and a POSIX system. Install the PCRE2 8-bit development library with
Unicode support. CMake and fpm can obtain the [fYAJL](https://github.com/nncarlson/fyajl)
JSON parser automatically.

With CMake 3.21 or newer and Python 3, build and test from the source directory.

```sh
cmake -S . -B build -DCMAKE_BUILD_TYPE=Release
cmake --build build --parallel
ctest --test-dir build --output-on-failure
build/fjschema example/run.schema.json example/run.json
```

For a Fortran application, link the CMake target `fJSchema::fjschema`
or declare `fjschema` as an fpm dependency. The [installation guide](doc/sphinx/installation_guide.rst)
covers both approaches.

## Support and license

Report problems or request features through [GitHub Issues](https://github.com/nncarlson/fjschema/issues).

fJSchema is distributed under the [MIT License](LICENSE). The JSON Schema
Test Suite fixtures retain their [own MIT notice](test/official/LICENSE).
