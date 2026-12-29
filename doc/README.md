# Building the documentation

Run these commands from the repository root in a Python virtual environment.

```sh
python -m pip install -r doc/sphinx/requirements.txt
sphinx-build -W -b html -d build/doctrees doc/sphinx build/html
sphinx-build -W -b man -d build/man-doctrees doc/sphinx build/man
```

Open `build/html/index.html` or run `man -l build/man/fjschema.1`.
The CMake option `BUILD_HTML` also enables
the `fjschema-doc` target. CI checks the Sphinx build on each pull request.

## Publishing

In the repository's **Settings → Pages**, select **GitHub Actions** as
the source. Under **Actions → Publish documentation**, choose **Run
workflow** and select the branch or tag to publish. Each deployment
replaces the site at <https://nncarlson.github.io/fjschema/>.
A push by itself only runs the checks.

Before publishing a release, check the list of tested compilers and dependency
versions in the [installation guide](sphinx/installation_guide.rst).
The site reads `VERSION` and uses the matching release tag for source
links when building that tag. Development builds link to `master`.
