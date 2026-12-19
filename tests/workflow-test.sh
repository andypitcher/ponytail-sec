#!/usr/bin/env bash
# Guards the security posture of the shipped agentic workflow
# (workflows/ponytail-sec-reviewer.md, docs/agentic-workflow.md). Each check
# fails on a change that would weaken it; run: bash tests/workflow-test.sh
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1
wf=workflows/ponytail-sec-reviewer.md
s=0
fail() { echo "FAIL $wf: $*"; s=1; }

[ -f "$wf" ] && [ ! -L "$wf" ] || { echo "FAIL $wf missing or a symlink"; exit 1; }
# The front matter is everything between the first two --- lines.
fm=$(awk 'NR == 1 && $0 != "---" { exit } NR > 1 && $0 == "---" { exit } NR > 1' "$wf")
[ -n "$fm" ] || { echo "FAIL $wf: no front matter"; exit 1; }
top() { printf '%s\n' "$fm" | awk -v k="$1" '
  $0 ~ "^" k ":" { on = 1; next } on && /^[^ #]/ { exit } on' ; }

# Installable, and only from trusted events.
printf '%s\n' "$fm" | grep -qE '^private:' && fail "private: blocks gh aw add"
printf '%s\n' "$fm" | grep -qE 'pull_request_target|workflow_run|issue_comment:|roles:|forks:|bots:' \
  && fail "trigger or authorization widened (keep gh-aw defaults: no forks, write roles)"

# Tokens: read-only, plus Copilot inference.
perms=$(top permissions | grep -vE '^\s*(#|$)')
printf '%s\n' "$perms" | grep -vqE '^\s+[a-z-]+: read$|^\s+copilot-requests: write$' \
  && fail "permissions beyond read + copilot-requests: write: $(printf '%s' "$perms" | tr '\n' ' ')"

# Tools: no shell, editor or write-capable tools for the agent.
keys=$(top tools | grep -E '^  [a-z]' | sed -E 's/^  ([a-z-]+):.*/\1/' | sort | tr '\n' ' ')
[ "$keys" = "cli-proxy github web-fetch " ] || fail "tools must be exactly cli-proxy, github, web-fetch (got: $keys)"
top tools | grep -qE '^\s+min-integrity: approved$' || fail "github tool must keep min-integrity: approved"
# Without this, gh-aw hands the agent GH_AW_GITHUB_MCP_SERVER_TOKEN or GH_AW_GITHUB_TOKEN when set.
# shellcheck disable=SC2016  # literal ${{ }}, not a shell expansion
top tools | grep -qxF '    github-token: ${{ secrets.GITHUB_TOKEN }}' || fail "github tool must use secrets.GITHUB_TOKEN"

# Network: exactly these hosts. Each is a metadata API, not a fetch-through
# proxy (proxy.golang.org relays to any host named in a module path).
hosts=$(top network | sed -nE 's/^\s+- //p' | sort | tr '\n' ' ')
[ "$hosts" = "api.deps.dev api.scorecard.dev api.securityscorecards.dev defaults deps.dev pypi.org registry.npmjs.org scorecard.dev securityscorecards.dev " ] \
  || fail "network hosts changed (got: $hosts)"

# Supply chain: skill from a ponytail-sec release tag, imports pinned by SHA.
ver=$(jq -r .version .claude-plugin/plugin.json)
[ "$(top skills | grep -cE '^\s+- ')" = 1 ] || fail "exactly one skill expected"
top skills | grep -qxF "  - andypitcher/ponytail-sec/skills/ponytail-sec@v$ver" \
  || fail "skill must pin andypitcher/ponytail-sec/skills/ponytail-sec@v$ver"
top imports | grep -E '^\s+- ' | grep -vqE '^\s+- (uses: )?github/gh-aw/[^@ ]+\.md@[0-9a-f]{40}$' \
  && fail "imports must be github/gh-aw files pinned to a 40-char commit SHA"

# Sandbox: never check out the PR, so it can't plant agent instructions
# (CLAUDE.md, GEMINI.md, nested AGENTS.md) that gh-aw doesn't restore from base.
printf '%s\n' "$fm" | grep -qx 'checkout: false' || fail "checkout: false is required"
# Model and cost caps fixed in the file, not by repository variables.
printf '%s\n' "$fm" | grep -qxE 'model: router/(balanced|robust)' || fail "model must be router/balanced or router/robust"
printf '%s\n' "$fm" | grep -qxE 'max-ai-credits: [0-9]+' || fail "max-ai-credits must be set"
printf '%s\n' "$fm" | grep -qxE 'max-daily-ai-credits: [0-9]+' || fail "max-daily-ai-credits must be set"

# Outputs: never approve, at most 3 comments + 1 review, detection fails closed.
so=$(top safe-outputs)
printf '%s\n' "$so" | grep -qiE 'APPROVE|create-issue|create-pull-request:|push-to|add-labels|update-|close-|merge' \
  && fail "safe-outputs widened beyond review comments"
printf '%s\n' "$so" | grep -qE '^\s+allowed-events: \[COMMENT, REQUEST_CHANGES\]$' || fail "allowed-events must be [COMMENT, REQUEST_CHANGES]"
printf '%s\n' "$so" | awk '/create-pull-request-review-comment:/ { c = 1 } c && /max:/ { print; exit }' \
  | grep -qE 'max: [1-3]$' || fail "inline comments must be capped at 3"
printf '%s\n' "$so" | awk '/threat-detection:/ { t = 1 } t && /continue-on-error:/ { print; exit }' \
  | grep -qE 'continue-on-error: false$' || fail "threat-detection must set continue-on-error: false"

# Coverage: the workflow's own awk must strip the TAB git appends to ---/+++
# paths that contain a space, or such a file blocks the whole review.
prog=$(awk "/^      awk -v OFS='\\\\t' '\$/ { on = 1; next } on && /pr-cov-patch.tsv/ { exit } on" "$wf")
got=$(printf '%s\n' 'diff --git a/x y.txt b/x y.txt' '--- a/x y.txt	' '+++ b/x y.txt	' '@@ -1 +1 @@' '-a' '+b' \
  'diff --git a/old z.txt b/old z.txt' '--- a/old z.txt	' '+++ /dev/null' '@@ -1 +0,0 @@' '-c' \
  | awk -v OFS='\t' "$prog")
[ "$got" = "$(printf 'x y.txt\t1\t1\nold z.txt\t0\t1')" ] || fail "coverage awk mis-parses paths with spaces: $(printf '%s' "$got" | od -c | head -3)"

# Dedup trusts identity, not text; no reopened re-rolls; Go proxy stays out.
grep -qF "\`user\` is \`github-actions[bot]\`" "$wf" || fail "dedup must check the comment author"
top on | grep -E '^\s+types:' | grep -q reopened && fail "reopened lets a PR author re-roll a review"

# The install guide and README pin the same release.
for doc in docs/agentic-workflow.md README.md; do
  grep -qF "andypitcher/ponytail-sec/ponytail-sec-reviewer@v$ver" "$doc" \
    || { echo "FAIL $doc must install andypitcher/ponytail-sec/ponytail-sec-reviewer@v$ver"; s=1; }
done

[ "$s" = 0 ] && echo "workflow-test: OK"
exit "$s"
