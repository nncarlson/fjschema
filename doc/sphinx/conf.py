from pathlib import Path
import subprocess
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent / "_ext"))
extensions = ["method_doc"]
exclude_patterns = ["user_guide.rst"]

project = "fJSchema"
author = "Neil N. Carlson"
copyright = "2026, Neil N. Carlson"
html_theme = "furo"
html_static_path = ["_static"]
html_css_files = ["custom.css"]

man_pages = [("cli", "fjschema", "validate JSON files against a schema", [author], 1)]

root = Path(__file__).resolve().parents[2]
version = (root / "VERSION").read_text().strip()


def git(*args):
    try:
        return subprocess.check_output(
            ["git", *args], cwd=root, stderr=subprocess.DEVNULL, text=True
        ).strip()
    except (OSError, subprocess.CalledProcessError):
        return ""


# Archives use the numeric version. Only inspect Git in our own checkout.
release = version
if (root / ".git").exists():
    tag = f"v{version}"
    if git("tag", "--points-at", "HEAD", "--list", tag) != tag:
        revision = git("rev-parse", "--short", "HEAD")
        release = f"{version}-dev"
        if revision:
            release += f"+g{revision}"


source_ref = f"v{version}" if release == version else "master"
repo = "https://github.com/nncarlson/fjschema"
rst_epilog = f"""
.. _Repository: {repo}
.. _Examples: {repo}/tree/{source_ref}/example
.. _Issue tracker: {repo}/issues
.. _Sample schemas: {repo}/tree/{source_ref}/test/schemas
.. _meta-schema: {repo}/blob/{source_ref}/fjschema-meta-schema.json
.. _fjschema_instance: {repo}/blob/{source_ref}/src/fjschema_instance.F90
.. _vector adapter: {repo}/blob/{source_ref}/test/fjschema_vector_adapter.F90
.. _adapter: {repo}/blob/{source_ref}/adapters/parameter-list/src/parameter_list_schema_adapter.F90
.. _the parameter tests: {repo}/blob/{source_ref}/test/parameters.F90
.. _compilation test: {repo}/blob/{source_ref}/test/sample_schemas.py
.. _VOF integration test: {repo}/blob/{source_ref}/test/vof.py
.. _mesh integration test: {repo}/blob/{source_ref}/test/mesh.py
"""
