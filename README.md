[![CI](https://github.com/nncarlson/fjschema/actions/workflows/ci.yml/badge.svg)](https://github.com/nncarlson/fjschema/actions/workflows/ci.yml)

# fJSchema — Fortran JSON Schema validator

The validator accepts boolean schemas, empty objects and the following
Draft 2020-12 keywords. All applicable assertions must pass.

- `type` accepts one standard name or a nonempty array of distinct names.
  An integral real such as 2.0 satisfies `integer`.
- `minimum`, `maximum`, `exclusiveMinimum` and `exclusiveMaximum` take
  numeric bounds. They apply only to numbers. Include `"type":"number"`
  to reject other values.
- `multipleOf` supports positive integer-valued divisors, including
  `2.0` and `2e0`. Compilation rejects fractional divisors as unsupported.
  For example, `{"multipleOf":2}` accepts `0`, `-4` and `6.0`, rejects
  `3` and `4.5`, and has no effect on nonnumeric instances.
- `minLength` and `maxLength` count Unicode code points in decoded strings.
  For example, `"\u00e9"` counts as one and `"e\u0301"` counts as two.
  Trailing spaces count. Other JSON types pass these assertions.
- [`pattern`](#string-patterns) searches a string for a regular expression.
- `const` accepts any JSON value. Equality compares objects by member name
  and value, arrays in order and decoded strings exactly. Booleans are
  distinct from numbers.
- `enum` accepts an array of alternatives using the same equality rules.
  Repeated values are allowed. An empty array rejects every instance.
- For objects, `properties` validates named members when present.
  `propertyNames` validates each member name as a string.
  `required` lists mandatory names. `additionalProperties` applies a schema
  to all other members, with `false` rejecting them. `minProperties` and
  `maxProperties` count all members. `dependentRequired` and
  `dependentSchemas` impose rules when particular members are present.
- For arrays, `prefixItems` gives a schema for each initial position.
  `items` covers remaining positions, or every position when the prefix
  is absent. Use `minItems` and `maxItems` to constrain length.
  `contains` tests every element against a subschema. `minContains` and
  `maxContains` constrain the number of matches. Set `uniqueItems` to
  `true` to reject duplicate elements.

These object and array rules apply recursively. Use `type` to require the
corresponding container. Size bounds must be nonnegative integers.

Numeric comparisons preserve the distinction between adjacent int64 values
even beyond 2^53. They operate on the DOM's int64 and real64 values.
Integer divisibility is exact for the stored values, even for integral
reals outside the int64 range. Decimal rounding during parsing can affect
equality, bounds and divisibility.

## String patterns

`pattern` searches anywhere in a string. Use anchors to require a whole
string match. For example, this schema accepts `probe_1` and rejects
`1probe` and `probe 1`.

```json
{"type":"string","pattern":"^[A-Za-z_][A-Za-z0-9_-]*$"}
```

Omit `type` to leave nonstrings unconstrained. An empty pattern matches
every string. A pattern is a JSON string, so write `"\\d+"` to search for
one or more digits. To check object keys, put the pattern in a
`propertyNames` subschema.

fJSchema uses the 8-bit PCRE2 library in UTF-8 mode. The default newline
is LF, regardless of the library build. By default, a dot matches one
Unicode code point other than LF, including CR. In multiline mode the
CR of a CRLF pair is part of the preceding line. Outside multiline mode
`$` requires the end of the string, even after a final newline.

PCRE2 and ECMAScript differ in whitespace, line terminators and Unicode
property names. Use `\p{L}` for a Unicode letter. By default, `\d` and
`\w` use ASCII classes. Both four-digit and braced Unicode escapes are
supported. For example, the JSON patterns `"\\u0061"` and `"\\u{61}"`
both match `a`. The single-byte escape `\C` is disabled. PCRE2 extensions
such as `(?i)` for case-insensitive matching may be incompatible with
other validators. `patternProperties` remains unsupported.

Compilation checks syntax (`schema/pattern`) and limits the decoded pattern
to 65,536 UTF-8 bytes and 250 levels of parentheses (`unsupported/pattern`).
PCRE2 can also reject expressions whose compiled representation is too large.
Each search uses a match limit of 1,000,000, a backtracking depth limit
of 1,000 and up to 8 MiB of backtracking heap storage. These limits do
not set a wall-clock timeout. Exceeding a matching limit produces a
`runtime/pattern` failure, distinct from an ordinary `invalid/pattern`
mismatch, including inside `not` and other applicators.

## Array containment

This schema requires exactly one positive number in an array of numbers.

```json
{
  "type": "array",
  "items": { "type": "number" },
  "contains": { "exclusiveMinimum": 0 },
  "minContains": 1,
  "maxContains": 1
}
```

By default, `contains` requires at least one match with no upper bound.
Set both bounds to zero to forbid matches. Without `contains`, neither
bound affects validation. Elements covered by `prefixItems` count too.
Match-count failures point to the array as a whole.

## Array uniqueness

`uniqueItems` uses the same JSON equality rules as `const` and `enum`.
For example, `[1,1.0]` contains a duplicate, while `[1,true]` does not.
Object member order is immaterial. Nested arrays compare in order.
The diagnostic identifies the array and gives both zero-based indices.
Omitting `uniqueItems` or setting it to `false` skips the check.

## Property names

This schema reserves the name `VOID` and requires nonempty names. It
accepts `{"Cu":"VOID"}` and rejects `{"VOID":"Cu"}`.

```json
{
  "type": "object",
  "propertyNames": { "minLength": 1, "not": { "const": "VOID" } }
}
```

The name subschema applies to every key, including keys covered by
`additionalProperties`. A failed name check reports the member's JSON
Pointer and identifies the property name in the message. An empty object
satisfies the name check. Use `minProperties` to require at least one member.

## Object dependencies

In this example, supplying a start time requires an end time.
When both are present, the end time must be a positive number.

```json
{
  "dependentRequired": { "start": ["end"] },
  "dependentSchemas": {
    "start": { "properties": { "end": { "type": "number", "exclusiveMinimum": 0 } } }
  }
}
```

Each present property activates its own dependencies, even if its value
is `null`. The dependency is one-way. Each list in `dependentRequired`
contains distinct property names and may be empty. Each schema in
`dependentSchemas` applies to the entire object. Neither keyword declares
a property for the purposes of `additionalProperties`. Both ignore nonobjects.

## Composition

Composition applies each subschema to the same instance value. The first
three keywords accept a nonempty array of schemas. `not` accepts one schema.

| Keyword | Condition for success |
| --- | --- |
| `allOf` | Every branch matches |
| `anyOf` | At least one branch matches |
| `oneOf` | Exactly one branch matches |
| `not` | The subschema fails validation |

For example, `{"oneOf":[{"type":"number"},{"type":"integer"}]}` accepts
`1.5` and rejects `2` because both branches match the integer. Changing
`oneOf` to `anyOf` accepts both values.

On failure, `result%message()` identifies the composition keyword and
lists supporting diagnostics in branch order. An ambiguous `oneOf` lists the matching branches. A group with too
few matches lists the failed assertions, including nested failures. Successful
groups discard speculative failures. Runtime errors such as reference cycles
propagate through all four keywords.

## Conditional schemas

`if` tests the current instance. A match selects `then` and a mismatch
selects `else`. The selected schema applies to that same instance alongside
the other rules in the object. For example, a disk needs a center and radius.

```json
{
  "type": "object",
  "required": ["type"],
  "if": { "properties": { "type": { "const": "disk" } } },
  "then": { "required": ["center", "radius"] }
}
```

A missing branch imposes no constraint. Without an `if` in the same
schema object, `then` and `else` have no effect on validation. Compilation
checks every subschema and resolves its references even when it will never
be selected. A reference may also target any of the three subschemas.

Only the selected branch contributes assertion failures to the report.
A runtime failure while evaluating the condition stops validation.

## Local references

`$defs` holds named subschemas. Compilation checks every definition, including
unused ones. A `$ref` applies its target to the current instance alongside
the other rules on the referring node. For example, both properties below
accept positive numbers, and only `fraction` has an upper limit.

```json
{
  "type": "object",
  "properties": {
    "scale": { "$ref": "#/$defs/positive" },
    "fraction": { "$ref": "#/$defs/positive", "maximum": 1 }
  },
  "$defs": {
    "positive": { "type": "number", "exclusiveMinimum": 0 }
  }
}
```

The empty reference and `#` select the root. A JSON Pointer fragment can
select any compiled schema, including a property or prefix item. Use
`~0` for a tilde, `~1` for a slash within a name and URI percent escapes
for bytes such as spaces. A missing target or a pointer into ordinary
data fails compilation. A named fragment such as `#positive` selects a schema
with `"$anchor": "positive"` within the same resource. Anchor names start
with an ASCII letter or underscore. Subsequent characters may also be
digits, dots or hyphens.

Recursive references can descend into members and elements. A reference
loop at the same instance location produces a runtime diagnostic when
encountered. An assertion failure reports the location of the failing
keyword in the target or referring schema.

## Offline resources

A document's retrieval URI supplies its initial base. A root `$id` establishes
a canonical URI and the retrieval URI remains usable as an alias. A nested
`$id` starts an embedded resource. Relative references use the nearest
resource's base, and a fragment such as `#` refers to that resource's root.
An `$id` may have an empty fragment (`#`) but no nonempty fragment.
Duplicate resource identifiers and duplicate anchors in a resource are errors.

The validator never fetches URIs over the network. Register documents
explicitly or enable local file lookup. All references
are resolved during compilation. Validation performs no file access.

### In-memory registration

```fortran
use fjschema
implicit none
type(schema_registry) :: registry
type(compiled_schema) :: schema
character(:), allocatable :: errmsg

call registry%register('models/input.json', &
  '{"properties":{"scale":{"$ref":"../core/number.json#positive"}}}',errmsg)
if (allocated(errmsg)) error stop errmsg
call registry%register('core/number.json', &
  '{"$anchor":"positive","type":"number","exclusiveMinimum":0}',errmsg)
if (allocated(errmsg)) error stop errmsg
call schema%from_registry(registry,'models/input.json',errmsg)
if (allocated(errmsg)) error stop errmsg
```

`register` accepts JSON text or a `json_document`. Registration
checks schema structure and owns the translated nodes. A failed registration
leaves previous registrations intact. Relative registration names resolve
against `memory:/`. Absolute URIs, including HTTPS identifiers, also work.
The registry can therefore preserve the directory relationships of schemas
embedded in an application at build time.

`from_registry` copies the registry and links the entire collection,
including unused definitions. All references in that collection must resolve.
Registration order is immaterial. The compiled graph is independent of the
registry. Register the root as well as its dependencies. Compilation
from a registry never searches the filesystem.

### Local files

`schema%load('schemas/input.json',errmsg,directory='schemas')` permits
additional local files below `schemas`. Without `directory=`, only explicitly
supplied documents and embedded resources are available. The CLI equivalents
are illustrated below.

```sh
fjschema --schema-dir schemas schemas/input.json input.json
fjschema --register https://example.org/number.json schemas/number.json schemas/input.json input.json
```

Repeat `--register URI FILE` for multiple documents. In this mode the CLI
also registers the root under its file URI. The options `--register` and
`--schema-dir` are mutually exclusive. A root HTTPS `$id` makes relative
references resolve against that HTTPS base, even when loaded from disk.
Register the resolved URIs explicitly in that case.

The URI implementation handles relative paths, dot segments, queries,
percent escapes and fragments. It does not implement complete URI
equivalence or scheme-specific validation. Filesystem lookup accepts
query-free `file:///` URIs for regular files. It resolves symlinks before
checking directory containment. Use a trusted, stable directory since the
path check and Fortran OPEN are separate operations.

## Build and run

Both fpm and CMake build the Fortran library and the `fjschema` command.
Both require a C compiler, POSIX `realpath` and `stat`, and the development
headers and 8-bit library for PCRE2 10.33 or later with Unicode support.
CMake first uses an existing `PCRE2::8BIT` target, then looks for the
PCRE2 CMake package and finally tries `pkg-config` with `libpcre2-8`.
Compiling a pattern without Unicode support reports `runtime/pattern` even
when the pattern itself is valid.

### fpm

The fpm manifest supports `gfortran`, `nagfor`, `ifx` and `flang`.
It selects the PCRE2 link option by compiler because fpm 0.13 handles
NAG linker arguments differently. Make sure `pcre2.h` and `-lpcre2-8`
are on the compiler and linker search paths.

From the project root, run the following commands with fpm 0.13.0.
The first build fetches fYAJL v2.1.1 from GitHub.

```sh
fpm build
fpm test
fpm run -- rule.json input.json
```

`fpm test` runs the lifetime, registry and vector adapter tests. To run
the CLI tests with Python 3, use fpm to pass the executable to each driver.

```sh
fpm run --runner "python3 test/check.py"
fpm run --runner "python3 test/meta_schema.py"
fpm run --runner "python3 test/mesh.py"
fpm run --runner "python3 test/vof.py"
fpm run --runner "python3 test/sample_schemas.py"
```

Use `fpm install --prefix /path/to/prefix` to install the library, Fortran
modules and executable. To use a local checkout from another fpm project,
add a relative path to that project's `fpm.toml`.

```toml
[dependencies]
fjschema = { path = "../json-schema" }
```

Run `fpm run` in [test/fpm-consumer](test/fpm-consumer) to check that
a separate application can compile and match a pattern with only
fJSchema listed as a dependency.

### CMake

CMake 3.21 or newer also supports the optional Parameter List integration
test and the cycle benchmark. Tests require Python 3.
Use `-DBUILD_TESTING=OFF` to build without Python.

```sh
cmake -S . -B build/local
cmake --build build/local
ctest --test-dir build/local --output-on-failure
printf '%s\n' '{"type":"integer","minimum":1,"enum":[1,2,4]}' > build/local/rule.json
printf '%s\n' '2.0' > build/local/input.json
build/local/fjschema build/local/rule.json build/local/input.json
```

Pass additional input filenames to reuse the same schema. The command stops
at the first failure. Exit codes are 0 for success, 1 for an invalid instance
and 2 for a read, compilation or runtime error. The DOM stream reader accepts comments
and rejects duplicate keys.

### Installing with CMake

A standalone build produces a shared library by default. Configure with
`-DBUILD_SHARED_LIBS=OFF` for a static library. To install the build above,
run

```sh
cmake --install build/local --prefix "$HOME/local"
```

The installation includes the library and Fortran modules in `lib`, the
command in `bin`, the meta-schema in `share/fjschema` and the CMake package
in `lib/cmake/fJSchema`. Use the same Fortran compiler for the library and
your application. In the application's CMakeLists.txt, use

```cmake
find_package(fJSchema 0.9 CONFIG REQUIRED)
target_link_libraries(myapp PRIVATE fJSchema::fjschema)
```

Pass `-DCMAKE_PREFIX_PATH="$HOME/local"` when configuring the application.
If fJSchema fetched fYAJL, both packages are installed together. If you
used a separate fYAJL installation, include its prefix in the search path
as well. A static fJSchema package also locates PCRE2 for the final link.

### Embedding with CMake

Use the same target when including the source tree in a parent project.

```cmake
add_subdirectory(external/fjschema)
target_link_libraries(myapp PRIVATE fJSchema::fjschema)
```

This also works with `FetchContent_MakeAvailable`. The parent controls
`BUILD_SHARED_LIBS`. By default the embedded build adds the library to
the parent's installation and omits the CLI and tests. Use
`add_subdirectory(external/fjschema EXCLUDE_FROM_ALL)` to omit fJSchema
and its fetched dependencies from the parent's installation.

Set `FJSCHEMA_BUILD_CLI=ON` to build and install the command. To run
fJSchema's tests from the parent, call `enable_testing()` and set
`FJSCHEMA_BUILD_TESTING=ON` before adding fJSchema. Tests build the CLI
for their own use even when its installation is disabled. Run them with
`ctest -R '^fjschema[.]'` in the parent build directory.

The [consumer project](test/consumer) exercises both ways of linking.
From the fJSchema source directory, run

```sh
cmake -S test/consumer -B build/installed -DCMAKE_PREFIX_PATH="$HOME/local"
cmake --build build/installed
ctest --test-dir build/installed --output-on-failure
cmake -S test/consumer -B build/embedded -DEMBED_FJSCHEMA=ON
cmake --build build/embedded
ctest --test-dir build/embedded --output-on-failure
```

### Selecting fYAJL with CMake

Set `FJSCHEMA_FYAJL_PROVIDER` to choose how CMake obtains fYAJL.
An existing `fYAJL::fyajl` target takes precedence in all modes.

- `AUTO` (default) looks for an installed fYAJL 2.x package and falls back
  to fetching the pinned 2.1.1 release.
- `SYSTEM` requires an installed package. Set `CMAKE_PREFIX_PATH` to its
  installation prefix if necessary.
- `FETCH` builds the pinned release from source.

## Checking a schema

Use the supplied [meta-schema](meta-schema.json) to check whether a
schema uses the supported keywords and gives them values of the right
form. From the source directory, run

```sh
build/local/fjschema meta-schema.json build/local/rule.json
```

The second file is the schema you want to check. For example, the check
rejects `{"multipleOf":0.5}` because fJSchema supports only positive
integer divisors. It also rejects unknown keywords in nested schemas.
Property names and literal data remain unrestricted. For example,
`{"patternProperties":{}}` fails this check, while a property named
`patternProperties` is allowed. The meta-schema checks that `pattern`
is a string. The compiler checks its regular expression syntax.

This check is optional. The compiler checks schemas independently and
also verifies URI and anchor syntax, detects conflicting resource
identifiers and resolves references. For example,
`{"$ref":"#/$defs/missing"}` passes the structural check but fails
compilation because the target is missing.

## Library

See the [type hierarchy diagrams](type-hierarchy.md) for schema ownership,
DOM inheritance and the validation flow.

```fortran
use fjschema, only: compiled_schema, validation_result, json_document, json_from_file
implicit none
type(compiled_schema) :: schema
character(:), allocatable :: errmsg
type(validation_result) :: result
type(json_document) :: input

call schema%load('rule.json',errmsg)
if (allocated(errmsg)) error stop errmsg
call json_from_file('input.json',input,errmsg)
if (allocated(errmsg)) error stop errmsg
call schema%validate(input,result)
if (.not.result%valid()) print *, result%message('input.json')
end
```

`json_document` owns a parsed JSON value, including any nested objects and
arrays. Pass it directly to `schema%validate` for input data or to
`schema%compile` or `registry%register` for a schema. To parse JSON text
in memory, import `json_from_string` from `fjschema` and call
`json_from_string(text, input, errmsg)`.

Both readers replace the previous contents of `input`. A failed read
leaves the document empty, which is distinct from a document containing
JSON `null`. An empty document produces an error if used for compilation,
registration or validation.

Ordinary assignment (`copy = input`) makes an independent deep copy.
You can then reuse `input` without affecting `copy`. **Avoid
`allocate(copy, source=input)`**. Sourced allocation bypasses defined
assignment and leaves both documents owning the same storage. For an
allocatable destination, use `allocate(copy)` followed by `copy = input`.

Reading, registration and compilation all leave the allocatable
character string `errmsg` unallocated on success. On failure it contains a
printable explanation, including the source and schema location when known.

| Compilation entry point | Optional arguments in order |
| --- | --- |
| `schema%load(filename, errmsg)` | `directory` |
| `schema%compile(document, errmsg)` | `source`, `base_uri`, `directory` |
| `schema%from_registry(registry, uri, errmsg)` | None |

For an existing DOM, `source` labels diagnostics and defaults to `schema`.
The retrieval URI `base_uri` defaults to `memory:/`. Supply a file URI and
`directory` for relative filesystem references. `load` derives that URI
from the filename. Only `from_registry` uses registered resources.

Each entry point replaces the previous schema. Compilation builds a temporary
graph and transfers ownership on success. After a failure, calling `validate`
reports an uncompiled schema. No pointer to either DOM is retained.

Validation reads the compiled graph and returns an independent result.
The optional argument to `result%message(instance)` labels the input and
defaults to `instance`. The structured diagnostics are private.

| Outcome | `result%valid()` | `result%failed()` | `result%message()` |
| --- | --- | --- | --- |
| Valid | true | false | Empty string |
| Invalid | false | false | Violations and their locations |
| Evaluation failed | false | true | Explanation of the failure |

The empty JSON Pointer denotes the root. Missing properties point to their
containing object. Other child failures point to the offending member or
zero-based array position.

The dialect defaults to https://json-schema.org/draft/2020-12/schema and only
that exact declaration is accepted. Only a resource root may declare
`$schema`, so a nested schema that declares it must have its own `$id`.
The compiler checks the form of
metadata and comments, then discards them.

| Keywords | Accepted value |
|---|---|
| `title`, `description`, `$comment` | String |
| `deprecated`, `readOnly`, `writeOnly` | Boolean |
| `examples` | Array of arbitrary JSON values, possibly empty |
| `default` | Any JSON value |

These keywords do not affect validation. The evaluator never inserts
defaults or enforces access restrictions. Other keywords, including extensions,
produce an unsupported diagnostic. Schema checking
stops at the first error. This is a strict subset without annotation
collection or general meta-schema checking.

### Adapting another instance representation

The evaluator accepts a JSON DOM or an application view. The view's
dynamic type identifies its JSON category. An adapter needs only the
public interfaces in [fjschema_instance](src/fjschema_instance.F90).
See the [type hierarchy](type-hierarchy.md#instance-access) and the
[vector adapter](test/fjschema_vector_adapter.F90) for a complete example.

Scalar values use the same four types in every adapter.

| View | What to supply |
|---|---|
| `null_view` | No components |
| `boolean_view` | A logical `value` |
| `number_view` | A `value` of type `number`, using `number(integral_storage=.true., i=...)` for int64 or `number(r=...)` for finite real64 |
| `string_view` | A `value` pointer to the exact UTF-8 bytes, including trailing spaces |

A scalar can be validated directly. For example, with `string_view`
imported from `fjschema_instance` and a compiled schema, validate a borrowed string as follows.

```fortran
character(4), target :: label
type(string_view) :: text

label = 'mesh'
text%value => label
call schema%validate(text, result)
```

For containers, use the following adapter contract.

1. Extend `object_view` or `array_view`. Both inherit the deferred `begin`
   binding from `container_view`. Each call must allocate an independent
   extension of `child_iterator` positioned at the first child. Multiple
   schema branches can traverse the same container.
2. Implement `at_end`, `next`, `name` and `value`. Only objects are asked
   for names. Preserve their exact length. Return a `class(instance_view)`
   pointer from `value`. Keep the child valid until the iterator advances
   or is destroyed. A homogeneous vector can reuse one `number_view`.
   A mixed container can keep one slot per possible child type.
3. Keep borrowed input storage alive and unchanged throughout validation.
   The evaluator calls `check(this, errmsg)` once on the root before
   evaluating any schema rules. The default check verifies the root
   category, requires an associated string pointer for a string root
   and rejects NaN and either infinity for a numeric root.
   If your container can hold nonfinite numbers or other unsupported
   values, override `check` to inspect all descendants, including those
   the schema leaves unconstrained. Return an allocated error string on
   failure. The evaluator reports `runtime/instance` even for a `true` schema.
4. Object adapters can override `mapped` for indexed member lookup. The
   default implementation scans an independent iterator.

**Migrating an adapter.** Replace integer tags and the scalar fields on
`instance_view` with the types above. Pass a JSON DOM directly to
`schema%validate`. For a parameter list, import `parameter_list_instance`
from `parameter_list_schema_adapter` in place of the former `petaca_instance`.

### Validating a parameter list

The optional [adapter](adapters/parameter_list_schema_adapter.F90) is
built only for the integration test. To enable it, point CMake at an
installation of Parameter List and fYAJL built with the same Fortran compiler.

```sh
cmake -S . -B build/parameters -DFJSCHEMA_TEST_PARAMETER_LIST=ON \
  -DCMAKE_PREFIX_PATH=/path/to/prefix
cmake --build build/parameters
ctest --test-dir build/parameters --output-on-failure
```

The test links `ParameterList::parameter_list`. Both JSON readers use
the `fYAJL::fyajl` target supplied by the Parameter List package.

Compile a component schema once using any of the compilation interfaces.
Pass the component's existing sublist directly to the same evaluator used
for a JSON DOM. For example, an initializer can begin with this check.

```fortran
subroutine init(params, schema, result)
  use parameter_list_type, only: parameter_list
  use parameter_list_schema_adapter, only: parameter_list_instance
  use fjschema, only: compiled_schema, validation_result
  type(parameter_list), intent(inout) :: params
  type(compiled_schema), intent(in) :: schema
  type(validation_result), intent(out) :: result

  call schema%validate(parameter_list_instance(params), result)
  if (.not.result%valid()) return

  ! Extract parameters, supply defaults and check application-specific relationships.
end subroutine init
```

The supplied list is the root of the instance. For example, the path
`/y-axis/intervals/0` is relative to the mesh sublist. Validation neither
inserts defaults nor retains pointers to parameters. If the caller changes
the list, the next validation observes its current contents.

| Parameter List value | Interpretation |
| --- | --- |
| List or sublist | Object |
| int32 or int64 | Integer |
| Finite real32 or real64 | Number, also an integer when mathematically integral |
| Default logical or character | Boolean or UTF-8 string |
| Vector | Array of scalars |
| Matrix `a(m,n)` | Array of n arrays, each containing one column of m scalars |

Parameter List's reader enforces its JSON subset when it constructs the list.
Validation uses the stored values. Integer conversions already performed
by the reader cannot be undone. Fixed-length character elements include
all padding in equality and code-point counts. Put common element
constraints under `items`.

Programs can also construct lists containing values outside this mapping.
Before evaluating the schema, the adapter checks the supplied subtree for
unsupported types and nonfinite reals, including real array elements.
These yield a `runtime/instance` diagnostic at the offending location.
This check also applies to members the schema leaves unconstrained.

See [the parameter tests](test/parameters.F90) for examples comparing the
two readers and revalidating a modified mesh sublist.

## Truchas integration tests

The 30 reference schemas contain 271 type declarations, 91 properties maps,
84 required lists, 73 additionalProperties rules and 95 numeric bounds.
Of 159 references, 100 are local and 59 use relative document paths. The
sample directory is flat. The [compilation test](test/sample_schemas.py)
tries each sample as a root, registering its dependencies under the URIs
obtained by resolving references against the referring documents' `$id`
values. Matching a URI's filename to a sample file is specific to this test.
The library itself never searches by filename.

All 30 roots compile with the registrations above. The six regular
expressions in the collection constrain property names and preconditioner
methods. The compilation test uses a placeholder input and accepts either
validation outcome after successful compilation.

These samples were generated to document individual Truchas components.
The [VOF integration test](test/vof.py) validates a complete input
against seven documents using two offline workflows.

- Register the six dependencies of `vof_2d.schema.json` (including the
  indirect dependency `scalar_func.schema.json`) with the original files
  and their generated identifiers. A missing registration fails compilation.
- Load the root from a temporary installation tree with `--schema-dir`.
  Copies omit the generated `$id` declarations so relative references use
  the local file locations. All `$ref` values are unchanged.

Both workflows check diagnostic locations for an invalid time step and
an invalid scalar function inside a region. The original files are unchanged.

The [mesh integration test](test/mesh.py) loads the
original mesh schema and exercises both external and generated meshes.
It checks schema acceptance and diagnostic locations. Truchas still
needs to check file contents, coordinate ordering and the relationship
between breakpoint and interval counts.

## License

fJSchema is distributed under the [MIT License](LICENSE). The JSON Schema
Test Suite fixtures retain their [own MIT notice](test/official/LICENSE).

## Source snapshots

- The internal JSON reader in `src/fjschema_json.F90` originated in fjson
  at 50f10e8c69a4cd727bb6796f25821e0b049576a0.
- test/official contains the boolean, type, numeric bound, multipleOf, string length, pattern, equality,
  object, array, composition, conditional, reference, id and anchor fixtures selected from
  json-schema-org/JSON-Schema-Test-Suite, validation/tests at
  b529d5fbf5e200f4723c3a7f895ca1e8aeb07572, with its license.
  The test driver skips groups limited to earlier drafts and reports
  groups requiring unsupported features. Two pattern groups use
  `\p{Letter}`, which PCRE2 10.47 rejects. Separate tests exercise the
  equivalent `\p{L}` spelling. The driver also checks the Truchas
  output schedule, material regions and volume tracking schemas with their
  original `$id` values.
