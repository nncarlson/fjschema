# fJSchema examples

A simulation advances a fixed number of time steps. Its input
[run.json](run.json) specifies the count and the step size.

```json
{"steps": 100, "dt": 0.01}
```

The three programs check these settings in different ways. Run the
commands from the top of the fJSchema source tree.

## Running the examples

A standalone CMake build compiles all three programs and registers them
with CTest. If your build directory is `build`, run

```sh
build/example/validate_file
build/example/validate_string
build/example/schema_registry
```

With fpm, run

```sh
fpm run --example validate_file
fpm run --example validate_string
fpm run --example schema_registry
```

## 1. Check a file before starting a run

[validate_file.F90](validate_file.F90) loads [run.schema.json](run.schema.json)
with `schema%load`. This reads the schema and compiles its rules. The program
then reads the input with `json_from_file` and hands the resulting
`json_document` to `schema%validate`.

The schema requires a positive integer for `steps` and a positive number
for `dt`. The `properties` entries constrain values when present.
`required` makes both settings mandatory. Setting `additionalProperties`
to `false` catches misspelled options.

With the supplied file the program prints `Run settings accepted.`
Try changing `dt` to zero in `example/run.json` and run it again.
The diagnostic includes

```text
example/run.json#/dt
invalid/exclusiveMinimum example/run.schema.json#/properties/dt/exclusiveMinimum Numeric bound violated
```

The first line identifies the input member. The second points to the rule
that rejected it. Restore `dt` to `0.01` before running the third example.

## 2. Reuse a schema for several values

[validate_string.F90](validate_string.F90) checks the time step by itself.
The program reads the rule from a string with `json_from_string` and
passes the resulting document to `schema%compile`. It then checks three
JSON numbers against that one compiled schema.

```text
Accepted time step 0.01
dt = 0#
invalid/exclusiveMinimum schema#/exclusiveMinimum Numeric bound violated
Accepted time step 0.02
```

An invalid value is an expected outcome here. The program prints the
diagnostic and tries the next value. If `result%failed()` is true,
validation could not finish and the program stops. The empty path after
`#` means the number itself is the entire input.

## 3. Share a rule between schemas

[schema_registry.F90](schema_registry.F90) checks the same file as the first
program. This time both schemas are strings in the program. The registry
assigns each one a name so that the run schema can refer to a time step
rule that other models can also use.

| Registered name | Contents |
| --- | --- |
| `models/run.json` | The run settings, with `"dt": {"$ref":"../rules/step.json"}` |
| `rules/step.json` | The positive time step rule from the second example |

The names need no corresponding files. The reference resolves relative
to `models/run.json`. Registering the root first works because
`schema%from_registry` resolves references after both documents are in the
registry. The program prints `Run settings accepted.`

Try changing the reference to `rules/step.json` and rebuilding. It now
resolves to `models/rules/step.json`, which the registry does not contain.
Compilation fails before the program reads the input.
