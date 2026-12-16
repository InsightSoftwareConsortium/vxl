#!/usr/bin/env bash
# Import this vxl commit into an ITK checkout with ITK's own
# Modules/ThirdParty/VNL/UpdateFromUpstream.sh, so the result is the subtree
# merge a maintainer would get.
#
# usage: itk-import.sh <itk-checkout> <vxl-checkout>
set -euo pipefail

itk_dir="$(cd "$1" && pwd)"
vxl_dir="$(cd "$2" && pwd)"
sha="$(git -C "$vxl_dir" rev-parse HEAD)"

# A named ref keeps a detached CI checkout reachable from the clone the script makes.
git -C "$vxl_dir" branch -f itk-import-ci "$sha"

vnl_dir="$itk_dir/Modules/ThirdParty/VNL"
ci_script="$vnl_dir/UpdateFromUpstream-ci.sh"
sed -e "s|^readonly repo=.*|readonly repo=\"$vxl_dir\"|" \
    -e "s|^readonly tag=.*|readonly tag=\"$sha\"|" \
    "$vnl_dir/UpdateFromUpstream.sh" > "$ci_script"
trap 'rm -f "$ci_script"' EXIT
grep -q "^readonly tag=\"$sha\"" "$ci_script" || { echo "failed to retarget UpdateFromUpstream.sh" >&2; exit 1; }

# ITK's development hooks refuse commits in a checkout not set up for ITK work.
n="${GIT_CONFIG_COUNT:-0}"
export GIT_CONFIG_COUNT=$((n + 1)) "GIT_CONFIG_KEY_$n=core.hooksPath" "GIT_CONFIG_VALUE_$n=/dev/null"

subtree="Modules/ThirdParty/VNL/src/vxl"
before="$(git -C "$itk_dir" rev-parse HEAD)"
if ! (cd "$itk_dir" && bash "$ci_script"); then
  conflicts="$(git -C "$itk_dir" diff --name-only --diff-filter=U)"
  [ -n "$conflicts" ] || { echo "::error::UpdateFromUpstream.sh failed without a merge conflict; see its log above" >&2; exit 1; }
  # A maintainer resolves these toward the import; build and test that result.
  echo "::warning::UpdateFromUpstream.sh merge conflicts (resolved toward vxl for this build): ${conflicts//$'\n'/ }"
  git -C "$itk_dir" merge --abort
  git -C "$itk_dir" merge --no-edit -s recursive "-Xsubtree=$subtree/" -Xtheirs upstream-VXL
  git -C "$itk_dir" branch -D upstream-VXL
fi

echo "Imported vxl $sha into ITK:"
git -C "$itk_dir" diff --stat "$before" HEAD -- "$subtree"
