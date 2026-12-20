#!/bin/bash
# Points every cached package source at the repository its recipe names now.
# A restored source cache keeps the remote it was cloned from, so a package whose
# repository moved (game-music-emu: bitbucket -> github.com/libgme) would keep
# fetching from the old place.
#
#   scripts/sync-remotes.sh [source dir]
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
src=${1:-$root/src_packages}
for recipe in "$root"/packages/*.cmake; do
    package=$(basename "$recipe" .cmake)
    source=$src/$package
    [[ -d "$source/.git" ]] || continue
    mapfile -t urls < <(awk '{sub(/\r$/, "")} $1 == "GIT_REPOSITORY" {print $2}' "$recipe")
    (( ${#urls[@]} == 1 )) || continue
    remote=$(awk '{sub(/\r$/, "")} $1 == "GIT_REMOTE_NAME" {print $2}' "$recipe")
    remote=${remote:-origin}
    current=$(git -C "$source" remote get-url "$remote" 2>/dev/null || true)
    if [[ -n "$current" && "$current" != "${urls[0]}" ]]; then
        git -C "$source" remote set-url "$remote" "${urls[0]}"
        echo "remote of $package: $current -> ${urls[0]}"
    fi
done
