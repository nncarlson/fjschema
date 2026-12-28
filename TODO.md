# To-do

## Correctness

- [x] Reject nonfinite numeric views before evaluating schema rules.
  The JSON reader enforces finiteness during parsing. The default check
  covers scalar roots. The [vector example](test/fjschema_vector_adapter.F90)
  and Parameter List adapter illustrate the container check.

- [x] Give the opaque `json_document` independent ownership on assignment.
  The [lifetime test](test/lifetime.F90) releases the original before
  validating the copy and exercises iterative cleanup of long arrays.
  Sourced allocation bypasses defined assignment and remains unsupported.

## Initial release scope and testing

- [x] Provide a [Draft 2020-12 meta-schema](meta-schema.json) for the
  supported subset. The [regression test](test/meta_schema.py) checks
  self-validation, compares structural acceptance with independent
  compilation and exercises the documented limits of the subset.

- [x] Support [`pattern`](doc/sphinx/schema_reference.rst#string-patterns) with required PCRE2.
  All 30 Truchas roots compile. The meta-schema checks anchor spelling.

- [x] Document [compiler compatibility](doc/sphinx/installation_guide.rst#prerequisites).
  GNU Fortran support starts at GCC 15. Release builds with GCC 15.1,
  15.2 and 15.3 passed the core tests and installed consumer with
  external fYAJL. Earlier GCC regressions are outside the release scope.

## Packaging and documentation

- [x] Set the initial version to 0.9.0 in [VERSION](VERSION) for CMake and fpm.
- [x] Add an [fpm build](fpm.toml) for the library, CLI and native tests.
- [x] Adopt the [MIT License](LICENSE) for fJSchema.
- [x] Install the `fjschema` executable, library and Fortran module files with CMake.
  The [consumer project](test/consumer) uses `fJSchema::fjschema` from an
  embedded build or an installation with either installed or fetched fYAJL.
- [x] Document the [CLI](doc/sphinx/cli.rst) with a directory tree, schema fragments and matching
  commands. Show how an HTTPS `$id` changes the resolution of a relative
  `$ref`, when neither option is needed, and how to register multiple
  dependencies. Explain why `--schema-dir` and `--register` are alternatives.
- [ ] Check README links in the release archive after excluding development
  documents such as `type-hierarchy.md`.

## Consolidation

- [x] Adopt fJSchema as the project name and `fjschema` for the main
  module, library and CLI. Bring the DOM into fJSchema and expose
  `json_document`, `json_from_file` and `json_from_string` through the main module.
- [x] Replace vendored fYAJL with the [CMake provider](cmake/FetchFYAJL.cmake).
  Verify `AUTO`, `SYSTEM` and `FETCH` and reuse an existing `fYAJL::fyajl`.
- [x] Replace the Petaca source build with an optional integration test
  against installed ParameterList. Both readers share one fYAJL implementation.
- [x] Supply the [adapter](adapters/parameter-list) through a CMake helper and
  a nested fpm package. Test both with an [independent consumer](test/adapter-consumer).

- [x] Compare cycle-detection strategies. Retain indexed flags with a
  compact logical kind. See the [measurements and benchmark](test/cycle_benchmark.md).

- [ ] Revisit `logical(logical8)` for cycle-detection flags in a few years.
  When the supported compiler versions provide `logical8` in
  `iso_fortran_env`, replace the `int8`-based `flag_kind` selection in
  [validate_view_impl](src/fjschema-validate_view_impl.F90). Verify
  one-byte storage and run the compiler test matrix before switching.

- [x] Replace the public instance tags with [typed views](type-hierarchy.md#instance-access).
  Iterators reuse storage for each supported child category.

- [x] Isolate Flang leaks and verify the workarounds on 22.1.5 and 23.1.7
  in Debug and Release. The JSON reader explicitly deallocates polymorphic
  values ([LLVM #237012](https://github.com/llvm/llvm-project/issues/237012)).
  Before Flang 24, composition rules use an allocatable array of branch
  groups ([LLVM PR #224345](https://github.com/llvm/llvm-project/pull/224345)).
  The original parameter list leak was tracked in
  [Petaca #43](https://github.com/nncarlson/petaca/issues/43).

- [ ] Verify the array component fix with Flang 24. Retest without each
  workaround as fixed runtimes become available.

- [x] Trace the NAG 7.2 invalid reads in the registry and vector tests.
  Builds 7245 and 7256 reproduce them with `-C=calls` or `-C=all`. The generated call
  check at entry to `json_object_delete` reads `__NAGf90_procref` data
  from the expired stack frame of `compile_node` after `it%at_end()`.
  Valgrind reports no errors with `-g` alone or `-g -O4`.

- [x] Follow up separately on the NAG procedure-check failure.

- [x] Confirm the Intel 2026.3 Valgrind warning during real-number conversion
  with external fYAJL. Leave any workaround to fYAJL.

## Deferred validation keywords

- [ ] Revisit `unevaluatedProperties` when an application needs to reject
  unknown properties across schemas combined with `allOf` or `$ref`.
- [ ] Revisit `unevaluatedItems` when an array schema needs to constrain
  positions left uncovered by other rules, including `contains`.

Neither keyword appears in the 30 Truchas reference schemas. Keep reporting
both as unsupported during compilation. The [design proposal](evaluated-locations.md)
covers result propagation, reference traversal and tests for both keywords.

## Possible features

- [ ] Consider allowing schema authors to supply custom validation messages
  for a schema node or individual keywords. See Ajv's
  [`errorMessage` extension](https://ajv.js.org/packages/ajv-errors.html)
  for an example.

  Fall back to generated messages and preserve the diagnostic code,
  schema location and instance location. Keep runtime errors unchanged.

- [ ] Consider using schema annotations to generate input panels and
  reference documentation. For example, a UI could use `title` for field
  labels, `description` for tooltips and `default` for suggested values.

  Compare reading the original schema DOM with retaining annotations in
  the compiled schema and exposing them through an introspection API.
