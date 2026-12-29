Schema reference
================

fJSchema implements a subset of JSON Schema Draft 2020-12. A schema
can be an object or a boolean. The empty object and ``true`` accept any
JSON value. The schema ``false`` rejects every value. All rules in an
object must hold for the instance to pass.

Differences from Draft 2020-12
------------------------------

The table lists the keywords fJSchema omits from each vocabulary in the
`official Draft 2020-12 meta-schema`_. Compilation stops at the first
schema error. Any unrecognized keyword, including an extension keyword,
is an error.

.. list-table::
   :header-rows: 1
   :widths: 30 70

   * - Vocabulary
     - Unsupported keywords
   * - Core
     - ``$dynamicAnchor``, ``$dynamicRef``, ``$vocabulary``
   * - Applicator
     - ``patternProperties``
   * - Unevaluated
     - ``unevaluatedProperties``, ``unevaluatedItems``
   * - Validation
     - None
   * - Metadata
     - None
   * - Format annotation
     - ``format``
   * - Content
     - ``contentEncoding``, ``contentMediaType``, ``contentSchema``

The deprecated keywords ``definitions``, ``dependencies``, ``$recursiveAnchor``
and ``$recursiveRef`` are also unsupported.

Other limitations apply even when a schema uses only supported keywords.

* ``multipleOf`` requires a positive integer-valued divisor.
* The JSON readers store numbers as signed 64-bit integers or
  double-precision reals. Rounding can affect
  :ref:`numeric comparisons <numeric-comparisons>`.
* ``pattern`` uses PCRE2 syntax, which differs from ECMAScript in some
  respects. See `String patterns`_.
* Reference resolution is offline. URI normalization is limited.
  See `Offline resources`_.
* The evaluator does not collect annotations.

Dialect and metadata
--------------------

The dialect defaults to https://json-schema.org/draft/2020-12/schema and only
that exact declaration is accepted. Only a resource root may declare
``$schema``, so a nested schema that declares it must have its own ``$id``. The
compiler checks the form of metadata and comments, then discards them.

+--------------------------------------+--------------------------------------+
| Keywords                             | Accepted value                       |
+======================================+======================================+
| ``title``, ``description``,          | String                               |
| ``$comment``                         |                                      |
+--------------------------------------+--------------------------------------+
| ``deprecated``, ``readOnly``,        | Boolean                              |
| ``writeOnly``                        |                                      |
+--------------------------------------+--------------------------------------+
| ``examples``                         | Array of arbitrary JSON values,      |
|                                      | possibly empty                       |
+--------------------------------------+--------------------------------------+
| ``default``                          | Any JSON value                       |
+--------------------------------------+--------------------------------------+

These keywords do not affect validation. The evaluator never inserts defaults
or enforces access restrictions. The compiler checks schemas directly as
described in :ref:`check-schema`.

Validation keywords
-------------------

The standard types are ``null``, ``boolean``, ``integer``, ``number``,
``string``, ``array`` and ``object``.

- ``type`` accepts one standard name or a nonempty array of distinct names. An
  integral real such as 2.0 satisfies ``integer``.
- ``minimum``, ``maximum``, ``exclusiveMinimum`` and ``exclusiveMaximum`` take
  numeric bounds. They apply only to numbers. Include ``"type":"number"`` to
  reject other values.
- ``multipleOf`` supports positive integer-valued divisors, including ``2.0``
  and ``2e0``. Compilation rejects fractional divisors as unsupported. For
  example, ``{"multipleOf":2}`` accepts ``0``, ``-4`` and ``6.0``, rejects
  ``3`` and ``4.5``, and has no effect on nonnumeric instances.
- ``minLength`` and ``maxLength`` count Unicode code points in decoded strings.
  For example, ``"\u00e9"`` counts as one and ``"e\u0301"`` counts as two.
  Trailing spaces count. Other JSON types pass these assertions.
- ``pattern`` searches a string for a regular expression.
- ``const`` accepts any JSON value. Equality compares objects by member name
  and value, arrays in order and decoded strings exactly. Booleans are distinct
  from numbers.
- ``enum`` accepts an array of alternatives using the same equality rules.
  Repeated values are allowed. An empty array rejects every instance.
- For objects, ``properties`` validates named members when present.
  ``propertyNames`` validates each member name as a string. ``required`` lists
  mandatory names. ``additionalProperties`` applies a schema to all other
  members, with ``false`` rejecting them. ``minProperties`` and
  ``maxProperties`` count all members. ``dependentRequired`` and
  ``dependentSchemas`` impose rules when particular members are present.
- For arrays, ``prefixItems`` gives a schema for each initial position.
  ``items`` covers remaining positions, or every position when the prefix is
  absent. Use ``minItems`` and ``maxItems`` to constrain length. ``contains``
  tests every element against a subschema. ``minContains`` and ``maxContains``
  constrain the number of matches. Set ``uniqueItems`` to ``true`` to reject
  duplicate elements.

These object and array rules apply recursively. Use ``type`` to require the
corresponding container. Size bounds must be nonnegative integers.

.. _numeric-comparisons:

Numeric comparisons preserve the distinction between adjacent int64 values even
beyond 2^53. They operate on the reader's int64 and real64 values. Integer
divisibility is exact for the stored values, even for integral reals outside
the int64 range. Decimal rounding during parsing can affect equality, bounds
and divisibility.

String patterns
---------------

``pattern`` searches anywhere in a string. Use anchors to require a whole
string match. For example, this schema accepts ``probe_1`` and rejects
``1probe`` and ``probe 1``.

.. code-block:: json

   {"type":"string","pattern":"^[A-Za-z_][A-Za-z0-9_-]*$"}

Omit ``type`` to leave nonstrings unconstrained. An empty pattern matches every
string. A pattern is a JSON string, so write ``"\\d+"`` to search for one or
more digits. To check object keys, put the pattern in a ``propertyNames``
subschema.

fJSchema uses the 8-bit PCRE2 library in UTF-8 mode. The default newline is LF,
regardless of the library build. By default, a dot matches one Unicode code
point other than LF, including CR. In multiline mode the CR of a CRLF pair is
part of the preceding line. Outside multiline mode ``$`` requires the end of
the string, even after a final newline.

PCRE2 and ECMAScript differ in whitespace, line terminators and Unicode
property names. Use ``\p{L}`` for a Unicode letter. By default, ``\d`` and
``\w`` use ASCII classes. Both four-digit and braced Unicode escapes are
supported. For example, the JSON patterns ``"\\u0061"`` and ``"\\u{61}"`` both
match ``a``. The single-byte escape ``\C`` is disabled. PCRE2 extensions such
as ``(?i)`` for case-insensitive matching may be incompatible with other
validators. ``patternProperties`` remains unsupported.

Compilation checks syntax (``schema/pattern``) and limits the decoded pattern
to 65,536 UTF-8 bytes and 250 levels of parentheses (``unsupported/pattern``).
PCRE2 can also reject expressions whose compiled representation is too large.
Each search uses a match limit of 1,000,000, a backtracking depth limit of
1,000 and up to 8 MiB of backtracking heap storage. These limits do not set a
wall-clock timeout. Exceeding a matching limit produces a ``runtime/pattern``
failure, distinct from an ordinary ``invalid/pattern`` mismatch, including
inside ``not`` and other applicators.

Array containment
-----------------

This schema requires exactly one positive number in an array of numbers.

.. code-block:: json

   {
     "type": "array",
     "items": { "type": "number" },
     "contains": { "exclusiveMinimum": 0 },
     "minContains": 1,
     "maxContains": 1
   }

By default, ``contains`` requires at least one match with no upper bound. Set
both bounds to zero to forbid matches. Without ``contains``, neither bound
affects validation. Elements covered by ``prefixItems`` count too. Match-count
failures point to the array as a whole.

Array uniqueness
----------------

``uniqueItems`` uses the same JSON equality rules as ``const`` and ``enum``.
For example, ``[1,1.0]`` contains a duplicate, while ``[1,true]`` does not.
Object member order is immaterial. Nested arrays compare in order. The
diagnostic identifies the array and gives both zero-based indices. Omitting
``uniqueItems`` or setting it to ``false`` skips the check.

Property names
--------------

This schema reserves the name ``VOID`` and requires nonempty names. It accepts
``{"Cu":"VOID"}`` and rejects ``{"VOID":"Cu"}``.

.. code-block:: json

   {
     "type": "object",
     "propertyNames": { "minLength": 1, "not": { "const": "VOID" } }
   }

The name subschema applies to every key, including keys covered by
``additionalProperties``. A failed name check reports the member's JSON Pointer
and identifies the property name in the message. An empty object satisfies the
name check. Use ``minProperties`` to require at least one member.

Object dependencies
-------------------

In this example, supplying a start time requires an end time. When both are
present, the end time must be a positive number.

.. code-block:: json

   {
     "dependentRequired": { "start": ["end"] },
     "dependentSchemas": {
       "start": { "properties": { "end": { "type": "number", "exclusiveMinimum": 0 } } }
     }
   }

Each present property activates its own dependencies, even if its value is
``null``. The dependency is one-way. Each list in ``dependentRequired``
contains distinct property names and may be empty. Each schema in
``dependentSchemas`` applies to the entire object. Neither keyword declares a
property for the purposes of ``additionalProperties``. Both ignore nonobjects.

Composition
-----------

Composition applies each subschema to the same instance value. The first three
keywords accept a nonempty array of schemas. ``not`` accepts one schema.

========= ==============================
Keyword   Condition for success
========= ==============================
``allOf`` Every branch matches
``anyOf`` At least one branch matches
``oneOf`` Exactly one branch matches
``not``   The subschema fails validation
========= ==============================

For example, ``{"oneOf":[{"type":"number"},{"type":"integer"}]}`` accepts
``1.5`` and rejects ``2`` because both branches match the integer. Changing
``oneOf`` to ``anyOf`` accepts both values.

On failure, ``result%message()`` identifies the composition keyword and lists
supporting diagnostics in branch order. An ambiguous ``oneOf`` lists the
matching branches. A group with too few matches lists the failed assertions,
including nested failures. Successful groups discard speculative failures.
Runtime errors such as reference cycles propagate through all four keywords.

Conditional schemas
-------------------

``if`` tests the current instance. A match selects ``then`` and a mismatch
selects ``else``. The selected schema applies to that same instance alongside
the other rules in the object. For example, a disk needs a center and radius.

.. code-block:: json

   {
     "type": "object",
     "required": ["type"],
     "if": { "properties": { "type": { "const": "disk" } } },
     "then": { "required": ["center", "radius"] }
   }

A missing branch imposes no constraint. Without an ``if`` in the same schema
object, ``then`` and ``else`` have no effect on validation. Compilation checks
every subschema and resolves its references even when it will never be
selected. A reference may also target any of the three subschemas.

Only the selected branch contributes assertion failures to the report. A
runtime failure while evaluating the condition stops validation.

Local references
----------------

``$defs`` holds named subschemas. Compilation checks every definition,
including unused ones. A ``$ref`` applies its target to the current instance
alongside the other rules on the referring node. For example, both properties
below accept positive numbers, and only ``fraction`` has an upper limit.

.. code-block:: json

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

The empty reference and ``#`` select the root. A JSON Pointer fragment can
select any compiled schema, including a property or prefix item. Use ``~0`` for
a tilde, ``~1`` for a slash within a name and URI percent escapes for bytes
such as spaces. A missing target or a pointer into ordinary data fails
compilation. A named fragment such as ``#positive`` selects a schema with
``"$anchor": "positive"`` within the same resource. Anchor names start with an
ASCII letter or underscore. Subsequent characters may also be digits, dots or
hyphens.

Recursive references can descend into members and elements. A reference loop at
the same instance location produces a runtime diagnostic when encountered. An
assertion failure reports the location of the failing keyword in the target or
referring schema.

Offline resources
-----------------

A document's retrieval URI supplies its initial base. A root ``$id``
establishes a canonical URI and the retrieval URI remains usable as an alias. A
nested ``$id`` starts an embedded resource. Relative references use the nearest
resource's base, and a fragment such as ``#`` refers to that resource's root.
An ``$id`` may have an empty fragment (``#``) but no nonempty fragment.
Duplicate resource identifiers and duplicate anchors in a resource are errors.

The validator never fetches URIs over the network. Register documents
explicitly or enable local file lookup. All references are resolved during
compilation. Validation performs no file access. See the :doc:`cli` for examples
and :ref:`registry` for the Fortran interface.

The URI implementation handles relative paths, dot segments, queries,
percent escapes and fragments. It does not implement complete URI
equivalence or scheme-specific validation.

.. _check-schema:

Checking a schema
-----------------

The `official Draft 2020-12 meta-schema
<https://json-schema.org/draft/2020-12/schema>`_ describes the full
dialect. Use the `meta-schema`_ supplied with fJSchema to check whether
a schema uses only supported keywords and gives them values of the
right form. From the source directory, run

.. code-block:: sh

   fjschema fjschema-meta-schema.json example/run.schema.json

The second file is the schema you want to check. For example, the check rejects
``{"multipleOf":0.5}`` because fJSchema supports only positive integer
divisors. It also rejects unknown keywords in nested schemas. Property names
and literal data remain unrestricted. For example, ``{"patternProperties":{}}``
fails this check, while a property named ``patternProperties`` is allowed. The
meta-schema checks that ``pattern`` is a string. The compiler checks its
regular expression syntax.

This check is optional. The compiler checks schemas independently and also
verifies URI and anchor syntax, detects conflicting resource identifiers and
resolves references. For example, ``{"$ref":"#/$defs/missing"}`` passes the
structural check but fails compilation because the target is missing.
