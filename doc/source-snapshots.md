# Source snapshots

- The internal JSON reader in `src/fjschema_json.F90` originated in fjson
  at 50f10e8c69a4cd727bb6796f25821e0b049576a0.
- test/official contains the boolean, type, numeric bound, multipleOf, string length, pattern, equality,
  object, array, composition, conditional, reference, id and anchor fixtures selected from
  json-schema-org/JSON-Schema-Test-Suite, validation/tests at
  b529d5fbf5e200f4723c3a7f895ca1e8aeb07572, with its license.
  The test driver skips groups limited to earlier drafts and reports
  groups requiring unsupported features. Two pattern groups use
  `\p{Letter}`, which PCRE2 10.47 rejects. Separate tests exercise the
  equivalent `\p{L}` spelling.
- [Simulation schemas](../test/schemas) are regression fixtures for offline
  reference resolution and validation. Their HTTPS identifiers use
  `example.org` and preserve the original paths for relative references.
