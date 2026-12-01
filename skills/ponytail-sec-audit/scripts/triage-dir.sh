#!/usr/bin/env bash
# Print the scripts/ directory of the ponytail-sec-triage skill installed next
# to this skill, or fail if there is none the audit may trust: missing, either
# validator absent, or resolving (symlinks followed) inside the repo under
# audit, which could have planted it. Never looks anywhere else.
# Read-only. Usage: triage-dir.sh (from inside the repo under audit)
set -euo pipefail

die() { echo "Error: $*" >&2; exit 1; }

root=$(git rev-parse --show-toplevel 2>/dev/null) || die "run from inside a git repository"
root=$(cd "$root" && pwd -P)
here=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)
dir=$(cd "$here/../ponytail-sec-triage/scripts" 2>/dev/null && pwd -P) \
  || die "ponytail-sec-triage not installed next to $here (same agent and scope)"
case "$dir/" in
  "$root"/*) die "$dir is inside the repo under audit; refusing repo-supplied validators" ;;
esac
for f in find-scan.sh check-triage.sh; do
  [ -f "$dir/$f" ] && [ ! -L "$dir/$f" ] || die "$dir/$f missing or a symlink"
done
printf '%s\n' "$dir"
