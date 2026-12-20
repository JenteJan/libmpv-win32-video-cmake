#!/bin/bash
# Checks that every package source listed in packages/pins.txt is on its pin.
# A source may carry its recipe's own patch commits on top of the pin (packages that
# apply <package>-*.patch with git am): those commits get a new hash in every run, but
# their tree is the same, so build-*.json records both the commit and the tree.
#
#   scripts/check-pins.sh [pins file]
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
pins=${1:-$root/packages/pins.txt}
src=$root/src_packages
failed=0
while read -r package commit; do
    [[ -z "$package" || "$package" == \#* ]] && continue
    source=$src/$package
    [[ -d "$source/.git" ]] || continue
    head=$(git -C "$source" rev-parse HEAD)
    patches=0
    if grep -q 'git am' "$root/packages/$package.cmake" 2>/dev/null; then
        patches=$(find "$root/packages" -maxdepth 1 -name "$package-*.patch" | wc -l)
    fi
    if ! git -C "$source" merge-base --is-ancestor "$commit" "$head" 2>/dev/null; then
        echo "::error::$package is on ${head:0:10}, not on its pin ${commit:0:10}"
        failed=1
        continue
    fi
    ahead=$(git -C "$source" rev-list --count "$commit..$head")
    if (( ahead != 0 && ahead != patches )); then
        echo "::error::$package is $ahead commits past its pin ${commit:0:10} (recipe patches: $patches)"
        failed=1
        continue
    fi
    echo "pin ok $package ${commit:0:10} (+$ahead patch commits)"
done < "$pins"
exit $failed
