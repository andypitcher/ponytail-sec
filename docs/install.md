# Install

Pick the most secure path your agent supports. Native and manual installs run no
third-party installer; `npx` is offered last, as a convenience with a trade-off.

## Claude Code

Latest:
```
/plugin marketplace add andypitcher/ponytail-sec
/plugin install ponytail-sec@ponytail-sec
```

Pinned to a version:
```
/plugin marketplace add andypitcher/ponytail-sec@v0.2.9
/plugin install ponytail-sec@ponytail-sec
```

## Antigravity CLI

Latest:
```bash
agy plugin install https://github.com/andypitcher/ponytail-sec
```

For development/local testing:
```bash
agy plugin install .
```

## Cursor, Codex CLI, Gemini CLI, GitHub Copilot — manual (recommended)

The skills are small, CI-guarded text files. Clone to a scratch directory (not
inside the repo you're auditing), pin to a release, verify its commit, review the
files, then copy them into your **per-user** skills directory — nothing runs on
your machine and the skills never live inside an untrusted repo:

<!-- smoke: commit OK -->
```bash
# clone the release tag into a fresh scratch dir, then check it is the v0.2.9 commit
d=$(mktemp -d)   # or $(mktemp -d "$PWD/ponytail-sec.XXXXXX"), never inside the repo you audit
git clone --depth 1 --branch v0.2.9 https://github.com/andypitcher/ponytail-sec "$d"
[ "$(git -C "$d" rev-parse HEAD)" = 95c968d62791a93f65110f4ab7444b00f74889db ] \
  && echo "commit OK" || echo "COMMIT MISMATCH: do not install"
```

Continue only if it printed `commit OK`. Then replace (never merge into) any
existing copy in your per-user skills directory:

<!-- smoke -->
```bash
dest=~/.cursor/skills   # Codex CLI: ~/.agents/skills · Gemini CLI: ~/.gemini/skills · GitHub Copilot: ~/.copilot/skills
mkdir -p "$dest"
for s in ponytail-sec ponytail-sec-audit ponytail-sec-triage; do
  rm -rf "${dest:?}/$s" && cp -r "$d/skills/$s" "$dest/"
done
```

Then [verify the release](verify.md).

### Per-project installs

A per-project `.agents/skills/` directory is read by all these agents too — but
**a hostile repo under audit can ship its own `.agents/skills/ponytail-sec/`**.
If you use the project directory, create it fresh (`rm -rf
.agents/skills/ponytail-sec` first) and never merge into an existing one. The
audit won't reuse earlier triage decisions from a project-directory install.
For untrusted code, prefer the per-user path above.

## Pull request reviews (GitHub Agentic Workflows)

To review every pull request in CI with GitHub Copilot, install the
`ponytail-sec-reviewer` workflow: see [agentic-workflow.md](agentic-workflow.md).

## Quick install with npx (any agent)

> ⚠️ **Trade-off:** `npx` downloads and runs the third-party
> [`skills`](https://skills.sh) CLI **and its dependencies with your full
> privileges, outside any sandbox, before any ponytail-sec check applies.**
> Pinning the CLI version aids reproducibility but is **not** an integrity
> guarantee, and `@ponytail-sec` selects the *skill*, not a version — `npx`
> installs the skill from the repo's default branch (HEAD), so the install is
> **not pinned**; only the manual path above pins a release. On a machine holding
> real credentials, prefer the manual or native path; use `npx` in a
> container/throwaway environment, or only if you trust and have reviewed the
> CLI. Needs Node ≥ 22.20.

```bash
# companion, into Cursor
npx skills@1.9.1 add andypitcher/ponytail-sec@ponytail-sec -g -a cursor
# audit and its triage gate belong together — install both
npx skills@1.9.1 add andypitcher/ponytail-sec@ponytail-sec-audit  -g -a codex -a gemini-cli -a github-copilot
npx skills@1.9.1 add andypitcher/ponytail-sec@ponytail-sec-triage -g -a codex -a gemini-cli -a github-copilot
```

Available skills: `ponytail-sec`, `ponytail-sec-audit`, `ponytail-sec-triage`.
Install `ponytail-sec-triage` wherever you install `ponytail-sec-audit` — the
audit hands findings to triage and uses its validators to carry earlier triage
decisions across re-scans. Without it the audit still runs, but re-scores every
recurring security finding from scratch.

Slash commands and the read-only triage subagent are Claude Code and Antigravity
features. On other agents, invoke a skill by asking — "security review", "audit
the project", "triage these findings" — and triage runs inline.
