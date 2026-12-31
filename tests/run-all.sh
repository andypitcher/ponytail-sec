#!/usr/bin/env bash
# The Skill guard CI job: guard, shellcheck and the offline suites (not the
# Lint workflow). Run it with: bash tests/in-container.sh. Reports every failure.
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1
s=0
run() { echo "== $*"; "$@" || { s=1; echo "FAILED: $*"; }; }
run python3 -I .github/scripts/skill-guard.py
run shellcheck skills/*/scripts/*.sh tests/*.sh
run bash tests/scripts-test.sh
run bash tests/skill-guard-test.sh
run bash tests/skills-compat-test.sh
run bash tests/workflow-test.sh
exit "$s"
