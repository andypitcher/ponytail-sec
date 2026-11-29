#!/usr/bin/env bash
# Run the test suites, or one CI step, inside a pinned container: no network,
# read-only root, no capabilities, non-root. The host runs only git, tar and
# docker (docker build fetches packages); the tree, with .git for git ls-files,
# is streamed in, never mounted. Only CI_STEP and HOME reach the container: a
# step's env: and GITHUB_* files do not. In CI this isolates test code, but a
# fork PR can edit this script; the boundary there is the read-only token.
#   bash tests/in-container.sh               tests/run-all.sh (tools image)
#   bash tests/in-container.sh --npx         npx install smoke test (npx image)
#   bash tests/in-container.sh [--npx] FILE  run FILE as a bash script in there;
#                                            CI uses this as `shell: ... {0}`
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
cd "$ROOT"
# A worktree or submodule .git is a file pointing at a host path.
[ -d .git ] || { echo "Error: run from a regular clone (.git must be a directory)" >&2; exit 1; }
target=tools
if [ "${1-}" = --npx ]; then target=npx; shift; fi

if [ $# -gt 0 ]; then
  CI_STEP=$(cat "$1")
elif [ "$target" = npx ]; then
  CI_STEP='bash tests/npx-install-smoke.sh'
else
  CI_STEP='bash tests/run-all.sh'
fi
export CI_STEP

img=$(docker build -q --target "$target" -f tests/Dockerfile tests/npx-smoke)

# $CI_STEP expands inside the container, not here.
# shellcheck disable=SC2016
# Tracked files deleted but not yet committed are skipped: tar can't read them.
{ git ls-files -co --exclude-standard -z \
    | while IFS= read -r -d '' f; do
        if [ -e "$f" ] || [ -L "$f" ]; then printf '%s\0' "$f"; fi
      done
  printf '.git\0'; } \
  | COPYFILE_DISABLE=1 tar --no-xattrs --null -cf - -T - \
  | docker run --rm -i --network none --read-only --cap-drop ALL \
      --security-opt no-new-privileges --pids-limit 512 --memory 2g \
      --tmpfs /src:rw,exec,nosuid,mode=1777,size=1g \
      --tmpfs /tmp:rw,exec,nosuid,mode=1777,size=1g \
      -e CI_STEP -e HOME=/tmp -w /src "$img" \
      bash -c 'mkdir w && cd w && tar -xf - && exec bash --noprofile --norc -eo pipefail -c "$CI_STEP"'
