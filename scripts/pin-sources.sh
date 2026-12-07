#!/bin/bash
# Puts every package source listed in packages/pins.txt ("<package> <commit>") on that
# commit, so a build uses fixed revisions instead of each upstream branch head.
# Run after `ninja update` (which moves sources to their heads) and before building.
#
#   scripts/pin-sources.sh <build dir> [pins file]
#
# The commit becomes the source's upstream (local branch ci-pin-ref, checked out as
# ci-pin), because the recipes' reset_head.sh scripts reset to @{u}. reset_head.sh then
# drops a package's stamps when its revision changed, so it is patched and built again.
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
build=$(cd "$1" && pwd)
pins=${2:-$root/packages/pins.txt}
src=$root/src_packages
while read -r package commit; do
    [[ -z "$package" || "$package" == \#* ]] && continue
    source=$src/$package
    # not every package is part of every architecture's build (davs2, uavs3d: x86_64)
    [[ -d "$source/.git" ]] || { echo "pin: no source for $package, skipped"; continue; }
    git -C "$source" am --abort 2>/dev/null || true
    if ! git -C "$source" cat-file -e "$commit^{commit}" 2>/dev/null; then
        git -C "$source" fetch -q --filter=tree:0 --no-recurse-submodules origin "$commit"
    fi
    git -C "$source" branch -f ci-pin-ref "$commit" >/dev/null
    git -C "$source" -c advice.detachedHead=false checkout -q --force -B ci-pin "$commit"
    git -C "$source" branch -q --set-upstream-to=ci-pin-ref
    git -C "$source" clean -qdf
    test "$(git -C "$source" rev-parse HEAD)" = "$commit"
    reset=$build/packages/$package-prefix/src/$package-stamp/reset_head.sh
    if [[ -f "$reset" ]]; then
        bash "$reset"
    fi
    echo "pinned $package ${commit:0:10}"
done < "$pins"
