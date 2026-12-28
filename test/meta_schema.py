# SPDX-License-Identifier: MIT

"""Compare structural validation with independent schema compilation."""
import json
from pathlib import Path
import subprocess
import sys
import tempfile


cli = sys.argv[1]
meta = Path(__file__).resolve().parents[1] / "fjschema-meta-schema.json"
dialect = "https://json-schema.org/draft/2020-12/schema"


def run(schema, instance, statuses, diagnostic=""):
    result = subprocess.run([cli, schema, instance], capture_output=True, text=True, timeout=10)
    if result.returncode not in statuses or diagnostic not in result.stderr:
        raise AssertionError((schema, instance.read_text(), result.returncode, result.stderr))


run(meta, meta, (0,))
with tempfile.TemporaryDirectory() as directory:
    candidate = Path(directory) / "candidate.json"
    dummy = Path(directory) / "dummy.json"
    dummy.write_text("null")

    def check(value, valid=True, compiler_error=""):
        candidate.write_text(json.dumps(value))
        run(meta, candidate, (0,) if valid else (1,), "" if valid else "invalid/")
        if compiler_error:
            run(candidate, dummy, (2,), compiler_error)
        elif valid:
            # Either verdict on the dummy instance implies successful compilation.
            run(candidate, dummy, (0, 1))
        else:
            run(candidate, dummy, (2,))

    # Exercise every keyword together, including arbitrary data that resembles a schema.
    example = {"type": "unknown"}
    complete = {
        "$schema": dialect, "$id": "root", "$anchor": "_root",
        "$defs": {"x": True}, "$ref": "#/$defs/x", "$comment": "",
        "title": "", "description": "", "examples": [example, example], "default": example,
        "deprecated": False, "readOnly": True, "writeOnly": False,
        "type": ["array", "boolean", "integer", "null", "number", "object", "string"],
        "enum": [], "const": example, "multipleOf": 2.0, "minimum": -1.5, "maximum": 1,
        "exclusiveMinimum": 0, "exclusiveMaximum": 1, "pattern": "x", "minLength": 0, "maxLength": 2.0,
        "properties": {"pattern": True}, "additionalProperties": False, "propertyNames": {},
        "required": ["", " "], "dependentRequired": {"x": []}, "dependentSchemas": {"x": {}},
        "minProperties": 0, "maxProperties": 1, "prefixItems": [True, True], "items": {},
        "minItems": 2, "maxItems": 1, "contains": False, "minContains": 0, "maxContains": 1,
        "uniqueItems": True, "allOf": [{}], "anyOf": [True], "oneOf": [False],
        "not": False, "if": True, "then": {}, "else": False,
    }
    keywords = json.loads(meta.read_text())["$defs"]["schema"]["properties"]
    if complete.keys() != keywords.keys():
        raise AssertionError(complete.keys() ^ keywords.keys())
    check(complete)
    for key in sorted(complete.keys() - {"const", "default"}):
        check({key: None}, valid=False)

    for value in (True, False, {}, {"type": "string"}, {"enum": [1, 1]}, {"required": []},
                  {"minContains": 2, "else": False}, {"items": {"$schema": dialect, "$id": "child"}}):
        check(value)

    for value in (None, [], 1, "object", {"patternProperties": {}}, {"type ": "null"}, {"type": "any"},
                  {"type": []}, {"type": ["number", "number"]}, {"type": ["string "]},
                  {"multipleOf": 0}, {"multipleOf": 0.5}, {"minItems": -1}, {"maxLength": 0.5},
                  {"required": ["x", "x"]}, {"dependentRequired": {"x": [1]}}, {"prefixItems": []},
                  {"allOf": []}, {"then": {"items": 42}}, {"properties": {"x": {"pattern": 2}}},
                  {"$anchor": ""}, {"$anchor": "1name"}, {"$anchor": "x\n"}, {"$schema": "other"}, {"items": {"$schema": dialect}},
                  {"$id": "root", "$defs": {"x": {"$schema": dialect}}},
                  {"anyOf": [True, {"$schema": dialect}]}):
        check(value, valid=False)

    # These pass the structural check. Only compilation checks names and links.
    check({"pattern": "["}, compiler_error="schema/pattern")
    check({"$id": "bad#fragment"}, compiler_error="schema/id")
    check({"$ref": "#/$defs/missing"}, compiler_error="reference/unresolved")
    check({"$defs": {"a": {"$id": "x"}, "b": {"$id": "x"}}}, compiler_error="reference/duplicate")
