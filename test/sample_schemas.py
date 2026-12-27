# SPDX-License-Identifier: MIT

"""Check offline compilation of each reference schema and its dependencies."""
import json
from pathlib import Path
import subprocess
import sys
import tempfile
from urllib.parse import urldefrag, urljoin

samples = Path(__file__).resolve().parents[1] / "sample-schemas"
documents = {path.name: json.loads(path.read_text()) for path in samples.glob("*.schema.json")}


def references(value):
    # In these particular samples every $ref occurs in a schema and there
    # are no nested $id declarations. This is a fixture-specific mapping.
    if isinstance(value, dict):
        if "$ref" in value and not value["$ref"].startswith("#"):
            yield value["$ref"]
        for child in value.values():
            yield from references(child)
    elif isinstance(value, list):
        for child in value:
            yield from references(child)


def dependencies(root):
    # Match the final path component to the flat sample directory. Give
    # each dependency the retrieval URI expected by the referring schema.
    registered = {}
    pending = [root]
    while pending:
        document = documents[pending.pop()]
        for ref in references(document):
            uri = urldefrag(urljoin(document["$id"], ref)).url
            name = uri.rsplit("/", 1)[-1]
            if name in registered:
                if uri not in (registered[name], documents[name].get("$id")):
                    raise AssertionError((root, name, uri, registered[name]))
                continue
            registered[name] = uri
            pending.append(name)
    return registered


with tempfile.TemporaryDirectory() as tmp:
    # Either validation outcome demonstrates successful compilation.
    instance = Path(tmp) / "input.json"
    instance.write_text("null")
    compiled = 0
    for root in sorted(documents):
        command = [sys.argv[1]]
        for name, uri in dependencies(root).items():
            command.extend(["--register", uri, samples / name])
        run = subprocess.run([*command, samples / root, instance], capture_output=True, text=True, timeout=15)
        if run.returncode not in (0, 1):
            raise AssertionError((root, run.stderr))
        compiled += 1
    print(f"{compiled} roots compiled")

    def validate(root, data, status, *markers):
        instance.write_text(json.dumps(data))
        run = subprocess.run([sys.argv[1], samples / root, instance], capture_output=True, text=True, timeout=15)
        if run.returncode != status or any(marker not in run.stderr for marker in markers):
            raise AssertionError((root, data, run.stderr))

    thermal = "thermal_preconditioner.schema.json"
    validate(thermal, {"method": "SSor", "params": {}}, 0)
    validate(thermal, {"method": "BoOmEr", "params": {}}, 1, "invalid/required", "num-cycles")
    probe = {"cell-id": 1, "fields": ["temperature"]}
    validate("probes.schema.json", {"a/b": probe}, 1, "invalid/pattern", "#/propertyNames/pattern ", "#/a~1b\n")
