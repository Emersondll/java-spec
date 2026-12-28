#!/usr/bin/env bash
# Prints an identifier of the working tree: <HEAD>+<tree hash>.
# It covers uncommitted and untracked files, skips ignored ones,
# and does not touch the index or the object store of the repository.
#
#   code-version.sh [project-dir]
set -euo pipefail

cd "${1:-.}"
root="$(git rev-parse --show-toplevel 2>/dev/null)" || { echo "code-version.sh: not a git repository" >&2; exit 1; }
cd "$root"

objects="$(cd "$(git rev-parse --git-path objects)" && pwd)"
head="$(git rev-parse --short HEAD 2>/dev/null)" || head="no-commit"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
mkdir "$tmp/objects"

export GIT_INDEX_FILE="$tmp/index"
export GIT_OBJECT_DIRECTORY="$tmp/objects"
export GIT_ALTERNATE_OBJECT_DIRECTORIES="$objects"
git add -A 2>/dev/null
tree="$(git write-tree)"
echo "$head+${tree:0:12}"
