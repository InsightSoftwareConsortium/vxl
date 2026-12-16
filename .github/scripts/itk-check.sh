#!/usr/bin/env bash
# Build two VNL-heavy ITK modules before and after importing this vxl commit,
# then fail on any compiler warning the import introduces.
#
# usage: itk-check.sh <itk-checkout> <vxl-checkout> <work-dir> [cmake args...]
# The work dir gets base/ and pr/ build trees and their build logs.
set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
itk_dir="$(cd "$1" && pwd)"
vxl_dir="$(cd "$2" && pwd)"
mkdir -p "$3"
work="$(cd "$3" && pwd)"
shift 3

configure_and_build () {
  local tree="$1"
  shift
  cmake -S "$itk_dir" -B "$work/$tree" -G Ninja \
    -DCMAKE_BUILD_TYPE:STRING=Release \
    -DBUILD_TESTING:BOOL=ON \
    -DBUILD_EXAMPLES:BOOL=OFF \
    -DITK_BUILD_DEFAULT_MODULES:BOOL=OFF \
    -DModule_ITKVNL:BOOL=ON \
    -DModule_ITKOptimizers:BOOL=ON \
    "$@"
  cmake --build "$work/$tree" 2>&1 | tee "$work/$tree.log"
}

echo "::group::Baseline build (ITK as checked out)"
configure_and_build base "$@" || { echo "::error::ITK fails to build before the import" >&2; exit 1; }
echo "::endgroup::"

echo "::group::Import vxl into ITK"
"$here/itk-import.sh" "$itk_dir" "$vxl_dir"
echo "::endgroup::"

echo "::group::Build with the import"
configure_and_build pr "$@"
echo "::endgroup::"

python3 "$here/new-warnings.py" "$work/base.log" "$work/pr.log"
