#!/usr/bin/env bash
# Runs the copy-paste blocks of docs/install.md and docs/verify.md the way a
# user would: in order, in one shell session, with a scratch HOME, against the
# published release. A block is the fenced block right after a
# `<!-- smoke: <line> -->` comment: it passes if it prints exactly <line>, or,
# for `<!-- smoke -->`, if it exits 0. A block still holding the vX.Y.Z
# placeholder is skipped, with the rest of its file.
# Needs network and an authenticated gh (GH_TOKEN). The shell under test is
# the first argument (default bash), so macOS can run the blocks in zsh:
#   bash tests/docs-smoke.sh [bash|zsh]
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
SH=${1:-bash}
work=$(mktemp -d) || exit 1
trap 'rm -rf "$work"' EXIT
mkdir "$work/home" "$work/cwd" "$work/b" || exit 1

# Extract: b/NN.sh (block), b/NN.want (expected line), b/NN.doc (file).
(cd "$ROOT" && awk -v dir="$work/b" '
  want && !/^```(bash)?$/ { print FILENAME ": smoke marker not followed by a code block" > "/dev/stderr"; bad=1; exit 1 }
  inblk && /^```$/ { inblk=0; close(f ".sh"); next }
  inblk { print > (f ".sh"); next }
  want { n++; f=sprintf("%s/%02d", dir, n); print line > (f ".want"); print FILENAME > (f ".doc")
         close(f ".want"); close(f ".doc"); want=0; inblk=1; next }
  /^<!-- smoke(: .*)? -->$/ { line=$0; sub(/^<!-- smoke:? ?/, "", line); sub(/ ?-->$/, "", line); want=1 }
  END { if (want || inblk) { print "unterminated smoke block" > "/dev/stderr"; exit 1 } }
' docs/install.md docs/verify.md) || exit 1
ls "$work"/b/*.sh >/dev/null 2>&1 || { echo "FAIL no smoke blocks found in docs/"; exit 1; }

# One runner script, sourced block by block so variables carry over ($d, $dest).
# Its $ variables expand when the shell under test runs it, not here.
skipdoc=
# shellcheck disable=SC2016
{
  echo 'cd "$SMOKE_CWD" || exit 1'
  for b in "$work"/b/*.sh; do
    i=${b%.sh} doc=$(cat "$i.doc")
    if [ "$doc" = "$skipdoc" ] || grep -q 'vX\.Y\.Z' "$b"; then
      skipdoc=$doc; : > "$i.skip"; continue
    fi
    printf '. %q > %q 2>&1; echo $? > %q\n' "$b" "$i.out" "$i.rc"
    # Negative check: a changed skill file must fail the skill check.
    if [ "$(cat "$i.want")" = "skill OK" ]; then
      printf 'printf x >> "$dest/ponytail-sec/SKILL.md"; . %q > %q 2>&1\n' "$b" "$i.neg"
    fi
  done
} > "$work/run.sh"
HOME="$work/home" SMOKE_CWD="$work/cwd" "$SH" "$work/run.sh"

pass=0 fail=0
report() {  # <ok> <message> [output file]
  if [ "$1" = 1 ]; then pass=$((pass + 1)); printf 'ok   %s\n' "$2"
  else fail=$((fail + 1)); printf 'FAIL %s\n' "$2"; [ -f "${3:-}" ] && sed 's/^/     /' "$3"; fi
}
for b in "$work"/b/*.sh; do
  i=${b%.sh} want=$(cat "$i.want")
  name="$(cat "$i.doc"): ${want:-$(head -n 1 "$b" | cut -c 1-40)}"
  if [ -e "$i.skip" ]; then printf 'skip %s (vX.Y.Z placeholder)\n' "$name"; continue; fi
  if [ -n "$want" ]; then grep -qxF -- "$want" "$i.out" && ok=1 || ok=0
  else [ "$(cat "$i.rc" 2>/dev/null)" = 0 ] && ok=1 || ok=0; fi
  report "$ok" "$name" "$i.out"
  if [ -e "$i.neg" ]; then
    grep -qxF "SKILL MODIFIED: do not use" "$i.neg" && ok=1 || ok=0
    report "$ok" "$(cat "$i.doc"): a changed skill file fails the check" "$i.neg"
  fi
done

echo
echo "docs-smoke ($SH): $pass passed, $fail failed"
[ "$fail" -eq 0 ] && [ "$pass" -gt 0 ]
