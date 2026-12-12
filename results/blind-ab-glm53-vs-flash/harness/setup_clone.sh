#!/usr/bin/env bash
# setup_clone.sh <src-repo-path> <start-commit> <dest> [ref-commit-that-must-be-absent]
# Isolated copy at <start>: `git clone --bare --no-hardlinks` into <dest>.git, then a
# worktree <dest> on a fresh branch `main` at <start>. No remote, no other refs, and
# unreachable objects pruned, so later commits (e.g. the accepted reference) are not readable.
set -euo pipefail
src="$1" start="$2" dest="$3" ref="${4:-}"
bare="$dest.git"
rm -rf "$dest" "$bare"
git clone -q --bare --no-hardlinks "$src" "$bare"
if ! git -C "$bare" cat-file -e "$start^{commit}" 2>/dev/null; then
    git -C "$bare" fetch -q "$src" 'refs/remotes/origin/*:refs/src/*'
fi
start="$(git -C "$bare" rev-parse "$start^{commit}")"
git -C "$bare" remote remove origin
git -C "$bare" for-each-ref --format='%(refname)' | while read -r r; do git -C "$bare" update-ref -d "$r"; done
git -C "$bare" worktree add -q -b main "$dest" "$start"
git -C "$bare" reflog expire --expire=now --all
git -C "$bare" gc -q --prune=now
if [ -n "$ref" ] && git -C "$bare" cat-file -e "$ref^{commit}" 2>/dev/null; then
    echo "setup_clone: reference $ref still reachable in $bare" >&2; exit 3
fi
[ -z "$(git -C "$dest" remote)" ] || { echo "setup_clone: remote left in $dest" >&2; exit 3; }
