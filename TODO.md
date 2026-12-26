# To-do

## Correctness

- [ ] Handle nonfinite numbers consistently across input representations.
  A quiet NaN supplied through `json_real` or `number_view` passes
  `{"const":1.5}`. Check for representation errors before evaluating
  alternatives. Use the Parameter List adapter's `runtime/instance`
  diagnostic as a reference. Test scalars and nested values, including
  unconstrained members.

- [ ] Resolve ownership on assignment of an opaque `json_value`. Intrinsic
  assignment of a DOM array or object copies the pointers to its elements,
  and both finalizers then own the same list. Test copying a populated
  container, releasing the original and validating the copy.

## Initial release scope and testing

- [ ] Write a Draft 2020-12 meta-schema for the supported subset. Verify
  that the library can compile it and that it validates itself. Compare
  its results with the compiler's structural checks on valid and malformed
  schemas. Keep compilation independent of a meta-schema validation pass.

  Document exclusions explicitly alongside the meta-schema. List unsupported
  keywords, restrictions such as integer-valued `multipleOf` divisors,
  numeric and URI limitations, and the rejection of unknown keywords.
  Identify checks that require compilation, such as resolving references
  and detecting conflicting resource identities.

- [ ] Decide whether to include `pattern` in the initial release. It is the
  only unsupported validation keyword in the [Truchas samples](README.md#truchas-integration-tests).
  It blocks nine of the 30 roots, directly or through dependencies.
  Assess regex semantics and dependency costs before choosing a backend.

- [ ] Establish and document supported compiler versions. Before the
  fYAJL migration, GCC 12.3 lacked the IEEE modes interfaces, GCC 14.2
  failed all seven core tests in Release, and GCC 15.3 passed them.
  Recheck with external fYAJL and isolate the GCC 14.2 failure.

## Packaging and documentation

- [x] Set the initial version to 0.9.0 in [VERSION](VERSION) for CMake and fpm.
- [x] Add an [fpm build](fpm.toml) for the library, CLI and native tests.
- [ ] Choose a project license.
- [ ] Install the `fjschema` executable, library and Fortran module files with CMake.
  Export a CMake package that resolves fYAJL. Test a separate application
  against the installation with both installed and fetched fYAJL builds.
- [ ] Document the CLI with a directory tree, schema fragments and matching
  commands. Show how an HTTPS `$id` changes the resolution of a relative
  `$ref`, when neither option is needed, and how to register multiple
  dependencies. Explain why `--schema-dir` and `--register` are alternatives.
- [ ] Check README links in the release archive after excluding development
  documents such as `type-hierarchy.md`.

## Consolidation

- [x] Adopt fJSchema as the project name and `fjschema` for the main
  module, library and CLI. Bring the DOM into fJSchema and expose
  `json_value` and `json_from_file` through the main module.
- [x] Replace vendored fYAJL with the [CMake provider](cmake/FetchFYAJL.cmake).
  Verify `AUTO`, `SYSTEM` and `FETCH` and reuse an existing `fYAJL::fyajl`.
- [x] Replace the Petaca source build with an optional integration test
  against installed Parameter List. Build the [adapter](adapters/parameter_list_schema_adapter.F90)
  only for that test. Verify both readers share one fYAJL implementation.
  All eight tests passed with GCC, NAG, Intel and LLVM Flang.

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

- [ ] Reduce the NAG procedure-check failure to a standalone compiler test.

- [ ] Recheck Intel 2026.3 uninitialized reads during real-number conversion
  under Valgrind with external fYAJL (`lifetime` and `parameters` tests).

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
