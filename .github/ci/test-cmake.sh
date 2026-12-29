#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Run from the source root with a Parameter List source directory as argument.
set -euo pipefail
params=${1:?Provide the Parameter List source directory}
work=$(mktemp -d "${RUNNER_TEMP:-/tmp}/fjschema.XXXXXXXX")
echo "Testing in $work"
export CMAKE_BUILD_TYPE="${BUILD_TYPE:-Debug}"
shared="-DBUILD_SHARED_LIBS=${BUILD_SHARED:-ON}"

build_and_test() {
    cmake --build "$1" --parallel
    ctest --test-dir "$1" --output-on-failure --no-tests=error "${@:2}"
}

check_install() {
    local prefix="$work/$1-install"
    cmake --install "$work/$1" --prefix "$work/$1-stage"
    mv "$work/$1-stage" "$prefix"
    if [[ $1 == embedded ]]; then
        test ! -e "$prefix/bin/fjschema"
    else
        "$prefix/bin/fjschema" "$prefix/share/fjschema/fjschema-meta-schema.json" fjschema-meta-schema.json
    fi
    cmake -S test/packaging -B "$work/$1-consumer" -DCMAKE_PREFIX_PATH="$prefix${2:+;$2}"
    build_and_test "$work/$1-consumer"
}

echo "::group::Standalone build with fetched fYAJL"
cmake -S . -B "$work/standalone" "$shared" -DFJSCHEMA_FYAJL_PROVIDER=FETCH
build_and_test "$work/standalone"
check_install standalone
echo "::endgroup::"

echo "::group::Standalone build with installed fYAJL"
cmake -S . -B "$work/system" "$shared" -DFJSCHEMA_FYAJL_PROVIDER=SYSTEM \
    -DCMAKE_PREFIX_PATH="$work/standalone-install"
build_and_test "$work/system"
check_install system "$work/standalone-install"
test ! -d "$work/system-install/lib/cmake/fYAJL"
echo "::endgroup::"

# Parameter List supplies its own fYAJL target, bypassing the provider above.
echo "::group::Parameter List adapter"
cmake -S "$params" -B "$work/params" "$shared" -DPARAMETER_LIST_FYAJL_PROVIDER=SYSTEM \
    -DCMAKE_PREFIX_PATH="$work/standalone-install"
cmake --build "$work/params" --target parameter_list --parallel
cmake --install "$work/params" --prefix "$work/params-install"
cmake -S . -B "$work/system" -DFJSCHEMA_TEST_PARAMETER_LIST=ON \
    -DCMAKE_PREFIX_PATH="$work/params-install;$work/standalone-install"
build_and_test "$work/system" -R '^fjschema[.]parameters$'
for embed in OFF ON; do
    cmake -S test/adapter-consumer -B "$work/adapter-$embed" "$shared" \
        -DEMBED_FJSCHEMA="$embed" \
        -DCMAKE_PREFIX_PATH="$work/params-install;$work/standalone-install"
    build_and_test "$work/adapter-$embed"
done
echo "::endgroup::"

embedded_options=(
    "$shared" -DEMBED_FJSCHEMA=ON -DFJSCHEMA_FYAJL_PROVIDER=FETCH
    "-DFETCHCONTENT_SOURCE_DIR_FYAJL=$work/standalone/_deps/fyajl-src"
)
echo "::group::Embedded build and optional tests"
cmake -S test/packaging -B "$work/embedded" "${embedded_options[@]}"
build_and_test "$work/embedded"
check_install embedded
cmake -S test/packaging -B "$work/embedded" -DFJSCHEMA_BUILD_TESTING=ON
build_and_test "$work/embedded" -R '^fjschema[.]'
echo "::endgroup::"

echo "::group::Embedded build with EXCLUDE_FROM_ALL"
cmake -S test/packaging -B "$work/excluded" "${embedded_options[@]}" -DEXCLUDE_FJSCHEMA=ON
build_and_test "$work/excluded"
cmake --install "$work/excluded" --prefix "$work/excluded-install"
test ! -s "$work/excluded/install_manifest.txt"
echo "::endgroup::"
