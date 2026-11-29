#!/usr/bin/env bash
# Installs ponytail-sec-audit and ponytail-sec-triage from this checkout with
# the pinned skills CLI and checks where they land, and that triage-dir.sh
# trusts the per-user install but refuses one inside the repo. Offline: the
# source is a local path. HOME is a temp dir, so real per-user skills
# directories are never touched. Runs in the npx image (tests/Dockerfile):
#   bash tests/in-container.sh --npx
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
SKILLS=${SKILLS_BIN:?run via: bash tests/in-container.sh --npx}
[ -x "$SKILLS" ] || { echo "Error: $SKILLS is not executable" >&2; exit 1; }
export DISABLE_TELEMETRY=1 DO_NOT_TRACK=1  # the CLI otherwise reports installs to skills.sh
HOME=$(mktemp -d) || exit 1; export HOME
trap 'rm -rf "$HOME"' EXIT

pass=0 fail=0
check() {  # <message> <command...>
  local msg=$1; shift
  if "$@"; then pass=$((pass + 1)); printf 'ok   %s\n' "$msg"
  else fail=$((fail + 1)); printf 'FAIL %s\n' "$msg"; fi
}
skills_add() {  # <extra args...>: both skills, no prompts
  "$SKILLS" add "$ROOT" --skill ponytail-sec-audit --skill ponytail-sec-triage -y "$@"
}
# run_dir <audit skill dir>: its triage-dir.sh, run from repo $P; sets out, rc
run_dir() { out=$(cd "$P" && bash "$1/scripts/triage-dir.sh" 2>&1); rc=$?; }
# accepts <agent dir>: prints exactly that agent's per-user triage, not the checkout
accepts() {
  local want
  want=$(cd "$HOME/$1/skills/ponytail-sec-triage/scripts" && pwd -P) || return 1
  run_dir "$HOME/$1/skills/ponytail-sec-audit"
  case "$want/" in "$ROOT"/*) echo "     resolves into the checkout: $want"; return 1 ;; esac
  if [ "$rc" -eq 0 ] && [ "$out" = "$want" ]; then return 0; fi
  printf '     rc=%s: %s\n' "$rc" "$out"; return 1
}
refuses() {  # <audit skill dir>
  run_dir "$1"
  if [ "$rc" -eq 1 ] && grep -q "inside the repo" <<<"$out"; then return 0; fi
  printf '     rc=%s: %s\n' "$rc" "$out"; return 1
}

P="$HOME/project"; mkdir -p "$P" && git -C "$P" init -q || exit 1

echo "== per-user install (-g)"
# skills 1.9.1 installs all four into the shared ~/.agents/skills ("universal").
global_add() { skills_add -g -a codex -a cursor -a gemini-cli -a github-copilot | tee "$HOME/global.log"; }
check "skills CLI installs both skills globally" global_add
check "one universal install serves all four agents" \
  grep -q "universal: Codex, Cursor, Gemini CLI, GitHub Copilot" "$HOME/global.log"
a="$HOME/.agents/skills/ponytail-sec-audit"
t="$HOME/.agents/skills/ponytail-sec-triage"
check "audit installed in ~/.agents/skills" test -f "$a/SKILL.md"
check "triage installed in ~/.agents/skills" test -f "$t/SKILL.md"
check "audit copied, not symlinked to the source" test ! -L "$a"
check "triage copied, not symlinked to the source" test ! -L "$t"
check "audit scripts stay executable" test -x "$a/scripts/triage-dir.sh"
check "triage-dir.sh accepts the per-user triage" accepts .agents

echo "== per-project install (no -g)"
install_project() { (cd "$P" && skills_add -a codex); }
check "skills CLI installs both skills into the project" install_project
check "[project] triage-dir.sh refuses triage inside the repo" refuses "$P/.agents/skills/ponytail-sec-audit"

echo
echo "npx-install-smoke: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
