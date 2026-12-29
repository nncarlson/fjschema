[![CI](https://github.com/nncarlson/fjschema/actions/workflows/ci.yml/badge.svg)](https://github.com/nncarlson/fjschema/actions/workflows/ci.yml)
[![Docs on GitHub Pages](https://img.shields.io/badge/docs-GitHub%20Pages-0069a8)](https://nncarlson.github.io/fjschema/)
[![Latest release](https://img.shields.io/github/v/release/nncarlson/fjschema)](https://github.com/nncarlson/fjschema/releases/latest)

# fJSchema

fJSchema is a Fortran library for validating JSON data against a schema.
Use it to catch missing inputs, misspelled options and out-of-range values
before an application starts work. Diagnostics identify the offending
value and the rule it violated.

Compile a schema once and reuse it with inputs read from files or strings.
You can also validate data your program already holds, such as a parameter
list, without converting it to JSON.

## Documentation

- [Installation guide](https://nncarlson.github.io/fjschema/installation_guide.html) — prerequisites, CMake and fpm, including embedded builds.
- [Examples](example/) — three Fortran programs with a walkthrough.
- [User manual](https://nncarlson.github.io/fjschema/user_manual.html) — the library interface and diagnostics.
- [Schema reference](https://nncarlson.github.io/fjschema/schema_reference.html) — supported keywords and implementation limits.
- [ParameterList adapter](https://nncarlson.github.io/fjschema/parameter_list_adapter.html) — validate an existing parameter list.
- [How to write an adapter](https://nncarlson.github.io/fjschema/adapters.html) — validate application data in place.
- [Application data view reference](https://nncarlson.github.io/fjschema/application_data_views.html) — types and binding contracts for adapter authors.
- [Command-line reference](https://nncarlson.github.io/fjschema/cli.html) — check files with the accompanying `fjschema` utility.

See the [HTML build instructions](https://nncarlson.github.io/fjschema/installation_guide.html#optional-builds) to read the guides as a local website.

## Scope

fJSchema implements a subset of JSON Schema Draft 2020-12. It supports
nested objects and arrays, numeric and string constraints, regular expressions,
conditional rules, schema composition and references across documents.
References are resolved offline. Applications control which documents are
available to the validator.

Unsupported keywords cause a compilation error. For example,
`patternProperties` and `unevaluatedProperties` are unsupported, and
`multipleOf` requires a positive integer-valued divisor. Patterns use
PCRE2 syntax. The supplied [meta-schema](fjschema-meta-schema.json) checks the
structure of a schema against this subset.

## Validate a simulation input

The [example schema](example/run.schema.json) requires `steps` to be a
positive integer and `dt` to be greater than zero. This
[program](example/validate_file.F90) checks the settings in
[run.json](example/run.json) before a run.

```fortran
program validate_file
  use fjschema, only: compiled_schema, json_document, json_from_file, validation_result
  implicit none
  type(compiled_schema) :: schema
  type(json_document) :: input
  type(validation_result) :: result
  character(:), allocatable :: error
  character(*), parameter :: filename = 'example/run.json'

  call schema%load('example/run.schema.json', error)
  if (allocated(error)) error stop error

  call json_from_file(filename, input, error)
  if (allocated(error)) error stop error

  call schema%validate(input, result)
  if (.not. result%valid()) error stop result%message(filename)
  print '(a)', 'Run settings accepted.'
end program
```

Run the program from the source directory. If you set `dt` to zero, the
diagnostic points to `/dt` in the input and `/properties/dt/exclusiveMinimum`
in the schema.

## Build from source

Use a Fortran 2018 compiler (GCC 15 or newer for GNU Fortran), its companion
C compiler and a POSIX system. Install the PCRE2 8-bit development library with
Unicode support. CMake and fpm can obtain the [fYAJL](https://github.com/nncarlson/fyajl)
JSON parser automatically.

With CMake 3.21 or newer and Python 3, build and test from the source directory.

```sh
cmake -S . -B build -DCMAKE_BUILD_TYPE=Release
cmake --build build --parallel
ctest --test-dir build --output-on-failure
build/example/validate_file
```

For a Fortran application, link the CMake target `fJSchema::fjschema`
or declare `fjschema` as an fpm dependency. The [installation guide](https://nncarlson.github.io/fjschema/installation_guide.html)
covers both approaches.

## Support and license

Report problems or request features through [GitHub Issues](https://github.com/nncarlson/fjschema/issues).

fJSchema is distributed under the [MIT License](LICENSE). The JSON Schema
Test Suite fixtures retain their [own MIT notice](test/official/LICENSE).
