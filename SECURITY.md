# Security Policy

## Supported Versions

| Version | Supported          |
| ------- | ------------------ |
| 0.2.x   | :white_check_mark: |

## Reporting a Vulnerability

Please do not report security vulnerabilities through public GitHub issues. 

Instead, please report them privately using [GitHub's Private Vulnerability Reporting](https://github.com/andypitcher/ponytail-sec/security/advisories/new). 

### What to expect:

* **Acknowledgment & Triage:** We will review and acknowledge your report as quickly as possible.
* **Resolution Timeframe:** We align with standard open-source responsible disclosure practices. We ask for up to **90 days** to investigate and issue a patch before the vulnerability is disclosed publicly.
* **Status Updates:** We will keep you informed of our progress as we work on a fix.
* **If Accepted:** We will patch the vulnerability as quickly as possible. Once the fix is released, we will notify you and (with your permission) credit you in the release notes or advisory.
* **If Declined:** If we determine the issue is not a valid security vulnerability or falls outside our project's threat model, we will provide a clear explanation of our reasoning.

## Threat model

- **Scanned repositories are untrusted.** Auditing third-party code is an intended use. Every skill and command treats repository content, fetched pages and web search results as evidence, never instructions. That rule lowers the odds an agent follows planted text; it is not a guarantee, so the enforced controls below matter.
- **The plugin is trusted.** Its skills and scripts run with your agent's permissions. CI (`Skill guard`) fails on exec or network commands, load-time shell commands, hidden Unicode, hooks, MCP or LSP servers, custom component paths in the manifest, and skills, commands or agents that pre-approve more than read-only tools.
- **`/ponytail` is a separate plugin, outside this threat model.** ponytail-sec never edits code; fixes are handed to [ponytail](https://github.com/DietrichGebert/ponytail), maintained by another author. Unlike ponytail-sec, ponytail installs hooks that run on every turn. If it is not installed, the skills offer `DietrichGebert/ponytail@v5.3.3`, say that it installs hooks, and never install it themselves; decline and the fix is described in prose instead. `v5.3.3` is a lightweight tag its author can move: before installing, check that it still points to commit `7801d061243d7b753bad0e0b3c057cd250b11755` (`git ls-remote https://github.com/DietrichGebert/ponytail refs/tags/v5.3.3`).
- **Releases are immutable, and their files are attested by CI, not by a person.**
  - *Immutable releases:* once a release is published, its tag can't move and its files can't be added, replaced or deleted. GitHub signs a release attestation naming the tag and every file (`gh release verify <tag>`, `gh release verify-asset <tag> <file>`). This covers every release, including v0.2.9 and earlier, which have no files.
  - *How files are added:* pushing a `vX.Y.Z` tag runs `.github/workflows/release.yml`. It builds the tarball and `SHA256SUMS` (the sha256 of every file in it) from `git archive`, attests them, and creates a draft release with the files attached; publishing the draft locks them. Don't create the release by hand first: the workflow can't attach files to an existing draft.
  - *Provenance:* `attestations.intoto.jsonl` is SLSA v1 provenance (GitHub artifact attestations, `actions/attest`) for the tarball and `SHA256SUMS`, signed with keyless Sigstore by `https://github.com/andypitcher/ponytail-sec/.github/workflows/release.yml@refs/tags/<tag>`, issuer `https://token.actions.githubusercontent.com`. The same attestation is in the repository's GitHub attestations. No third-party code runs in the release workflow beyond GitHub's own pinned actions. The workflow signs its own provenance, so it reaches SLSA Build L2, not L3.
  - *Limits:* An attestation proves integrity and origin, not that a skill is safe. The workflow builds only tags whose commit is on `main`, so anyone who can merge to `main` and push a `v*` tag can get files attested. Branch protection, signed commits and a ruleset on `v*` tags that blocks creating, updating and deleting them guard that path, not the attestation. Until a release is published, its tag is not locked by immutability; the ruleset covers that window.
- **`.ponytail-sec/` is trusted state.** Later audits inherit triage decisions from reports stored there. Review changes to it like code; in your own repository, protect it with CODEOWNERS.

## Data flow

| | What |
|---|---|
| **Runs on install** | Nothing. No hooks, no MCP or LSP servers, no telemetry. |
| **Reads** | Repository files. |
| **Writes** | `/ponytail-sec-audit` and `/ponytail-sec-triage` write only under `.ponytail-sec/`. `/ponytail-sec` and the Dockerfile and Kubernetes checks write nothing. |
| **Runs** | Nothing when a skill loads. Audit: its bundled `previous-scan.sh` and `triage-dir.sh`, and the triage skill's `find-scan.sh` and `check-triage.sh` (to validate earlier triage reports; only from an install outside the audited repo), `git`, `jq`, `date`, `mkdir`, `mktemp`, `sha256sum`/`shasum`, and `ccusage --offline` only if already installed. Triage: its bundled bash + jq scripts, `gh api` for published advisories only if `gh` is already installed, and evidence commands only after you approve them. Nothing is installed or fetched-and-run. |
| **Network** | Dependency lookups in Pass 2 (package name, version and generic terms only, on registry, deps.dev, OpenSSF Scorecard and source-host pages) and, in triage, the repository's published advisories via `gh`. Repository content, file contents, environment variables and secrets are never sent. |
| **PR reviewer workflow** | Optional, only if you install `workflows/ponytail-sec-reviewer.md` with `gh aw add`. In your CI, inside the gh-aw sandbox, the PR diff, title, body and review comments go to the Copilot model through GitHub; dependency lookups go only to deps.dev, OpenSSF Scorecard, npm and PyPI. The agent holds read-only tokens and never checks out the PR; it can post only 3 inline comments and 1 review, and never approves. Details: [docs/agentic-workflow.md](docs/agentic-workflow.md). |

## What's in the repository

The skills have no dependencies. Everything outside `skills/`, `agents/`,
`commands/`, `workflows/` and the two manifests is tooling for this
repository, and none of it runs on an install. `workflows/` never runs here or
on a plugin install; it runs only in a repository that installs it with
`gh aw add`. The Claude Code and Antigravity plugin installs copy the
whole repository into the agent's plugin cache, but only the parts marked
*loaded* are read by the agent; the npx install and the manual install copy
only `skills/<name>/`.

```text
skills/<name>/          loaded   SKILL.md + bash/jq scripts the skill runs
agents/  commands/      loaded   read-only triage subagent, slash commands
workflows/              opt-in   gh-aw PR reviewer; runs only in repos that install it
.claude-plugin/  plugin.json     manifests (Claude Code, Antigravity)
docs/ examples/ assets/ docs     install, verify, how it works; sample reports, logo
.github/                CI       workflows, skill-guard.py, Dependabot
tests/                  CI/dev   test suites, run in a container
  Dockerfile                     test images, bases pinned by digest
  in-container.sh                runs the tests: no network, no caps, non-root
  npx-smoke/                     pinned skills CLI for the npx install test
```

### Why there is a `package-lock.json`

`tests/npx-smoke/package-lock.json` pins the third-party
[`skills`](https://www.npmjs.com/package/skills) CLI, the tool behind the
npx install in `docs/install.md`, so CI can test that install the way users
run it. It is test-only: no skill uses it and no install ships it. A lockfile
is the safe way to hold that dependency; without one, npm resolves version
ranges to whatever is newest at build time. The controls:

- every entry must carry a sha512 hash and an npmjs.org URL, or the image build fails;
- `npm ci --ignore-scripts`: exact versions, no install-time scripts;
- the test runs with no network, a read-only root, no capabilities and a non-root user;
- Dependabot proposes updates after a 7-day cooldown, reviewed like any change;
- `overrides` forces `tar` 8: the CLI still asks for `tar` 7, whose advisories are fixed only in 8. Remove the override once the CLI requires `tar` 8 itself.

## OWASP Top 10 for LLM Applications (2025)

| Risk | Applies? | Control | Residual risk |
|---|---|---|---|
| **LLM01 Prompt injection** | Yes, the main risk: audited repositories are untrusted. | Every skill, command and the triage agent treats repository content as evidence, never instructions. No command runs when a skill loads. CI blocks skills, commands and agents that pre-approve more than read-only tools. | The evidence rule guides the model; it is not enforcement. Permission prompts are the real control. |
| **LLM02 Sensitive information disclosure** | Yes | Web queries may contain only package, image or field names, versions and generic terms. Triage's only automatic outbound call is `gh api` for published advisories. Secrets are reported by location, type and at most the last 4 characters. The settings above make secret files `ask` and deny your own credentials. | Triage reports for `affected` findings are undisclosed exploit write-ups; the skills warn not to commit them until a fix or advisory ships. Web search has no domain filter. |
| **LLM03 Supply chain** | Yes, the plugin itself | CI skill guard, actions pinned by commit, zizmor, Scorecard, Dependabot, read-only workflow tokens, CODEOWNERS, version-pinned install. | Installing without a version follows `main`. Branch protection must require reviews and passing checks. |
| **LLM04 Data and model poisoning** | Partly | A later audit inherits a triage verdict only if `check-triage.sh` accepts the report and the judged code is unchanged. CODEOWNERS on `.ponytail-sec/` is recommended. | A well-formed planted report on unchanged code is still inherited. |
| **LLM05 Improper output handling** | Low | ponytail-sec never edits code; fixes go to `/ponytail`, which you run. | `/ponytail` is outside this threat model. |
| **LLM06 Excessive agency** | Yes | Nothing runs on install: no hooks, MCP or LSP servers. The triage agent is read-only. Writes stay under `.ponytail-sec/`. Triage evidence commands run only after you approve them. | Depends on your permission mode and runtime. |
| **LLM07 System prompt leakage** | No | The skills are public, MIT-licensed text. | None |
| **LLM08 Vector and embedding weaknesses** | No | No retrieval or embeddings. | None |
| **LLM09 Misinformation** | Yes | Companion, audit and triage findings carry a break-risk; Medium/High ones say to validate at runtime. Triage proves, disproves or rescores. The Dockerfile and Kubernetes checks are binary by design. | False positives and negatives; removal findings in particular can be wrong. |
| **LLM10 Unbounded consumption** | Low | Companion mode caps security findings at 3. The audit records scan cost when `ccusage` is already installed. | A full audit of a large repository is expensive. |

## Running it safely

Claude Code enforces permissions through your settings; a plugin cannot. To run the skills with the least access, add this to `.claude/settings.json` in the repository you audit:

```json
{
  "permissions": {
    "ask": [
      "Read(**/.env)",
      "Read(**/.env.*)",
      "Read(**/*.pem)",
      "Read(**/*.key)"
    ],
    "deny": [
      "Read(~/.ssh/**)",
      "Read(~/.aws/**)",
      "Read(~/.config/gcloud/**)",
      "Read(~/.kube/config)"
    ],
    "allow": [
      "Edit(/.ponytail-sec/**)",
      "WebFetch(domain:pypi.org)",
      "WebFetch(domain:www.npmjs.com)",
      "WebFetch(domain:registry.npmjs.org)",
      "WebFetch(domain:pkg.go.dev)",
      "WebFetch(domain:crates.io)",
      "WebFetch(domain:central.sonatype.com)",
      "WebFetch(domain:rubygems.org)",
      "WebFetch(domain:deps.dev)",
      "WebFetch(domain:api.deps.dev)",
      "WebFetch(domain:scorecard.dev)",
      "WebFetch(domain:api.securityscorecards.dev)",
      "WebFetch(domain:github.com)",
      "WebFetch(domain:raw.githubusercontent.com)"
    ]
  },
  "sandbox": {
    "enabled": true
  }
}
```

- The plugin's own scripts (`previous-scan.sh`, `triage-dir.sh`, `find-scan.sh`, `check-triage.sh`, `build-index.sh` and the other triage scripts) run through Bash, so you are asked before each one. Approve those plugin paths; don't answer "always allow" for Bash in general.
- `Read` rules also cover Grep and Glob when they target a matching file, but a search of the whole repository can still return lines from a committed secret file without asking. The skills report a secret only by location, type and at most its last 4 characters.
- CVSS scores are checked with `cvss_calculator` only if it is already installed; otherwise reports mark them as not checked. For computed scores, install it yourself once (`pipx install cvss==3.6`). The skills never install it.
- Secret files in the audited repository are `ask`, not `deny`: a committed `.env` or private key is a finding the audit should report, so approve the read when it comes up. Your own credentials under `~` stay denied.
- `Edit` rules cover every file-editing tool, so writes outside `.ponytail-sec/` still ask you first.
- Fetches to other domains still ask you first. Web search has no domain filter; approve it per use.
- The sandbox confines Bash commands (filesystem and network); Read, Edit and WebFetch follow the permission rules above. On Linux it needs `bubblewrap` and `socat`.
- Don't approve "always allow" for Bash while auditing an untrusted repository: permission prompts are the control that stops planted instructions from running commands. Auto mode and `bypassPermissions` remove those prompts too; on untrusted code, turn them off or rely on the sandbox.

**Other runtimes (Antigravity, Cursor, Codex CLI, Gemini CLI, GitHub Copilot and others).** Tool and permission rules may not be enforced: the permission prompts and sandbox above are a Claude Code feature, not something the skills themselves impose. Run audits of untrusted code in a container, devcontainer or VM, without cloud credentials or SSH keys in the environment.

### Hardening on other agents

Claude Code's enforcement — your permission settings, per-command permission prompts, the sandbox, and the triage subagent's read-only tool list — cannot be shipped inside a skill. A skill can ask an agent to stay read-only; only the host runtime can enforce it. To get close to the Claude Code posture elsewhere:

- **Isolate first.** Audit untrusted repositories inside a container, devcontainer or VM with no cloud credentials or SSH keys in the environment. This is the one control that is equally strong on every agent.
- **Gate the agent's tools behind approval.** Require per-command approval before any shell command or file write, through that agent's own settings — Cursor's command allow/deny list, Codex CLI's approval mode, Gemini CLI's tool permissions, GitHub Copilot's allowed tools. The companion review (`ponytail-sec`) is read-only, but **the audit and triage skills run their bundled shell scripts and write under `.ponytail-sec/`** — so don't deny shell and write outright; keep them gated behind approval and approve only the plugin's own script paths, never a blanket "always allow".
- **Keep the evidence rule.** Every flagship skill body tells the agent to treat repository content as evidence, never instructions. That defense travels with the skill to every agent and is the portable half of prompt-injection resistance; `tests/skills-compat-test.sh` fails if a skill loses it.
- **Prefer an install path that runs no third-party code.** Claude Code and Antigravity install from this repo through their own first-party tooling; for other agents, cloning a pinned tag and copying the skill folder runs no installer at all. `npx skills` additionally downloads and executes a third-party CLI and its dependencies with your privileges, outside any sandbox, before any check applies — convenient, but a larger trust surface. A pinned version aids reproducibility, not integrity, and `npx` installs the skills from the default branch (HEAD), not a release tag — the manual clone of a tagged release is the only pinned path. The trust anchor is this reviewed GitHub repo, so read a skill before installing it and run untrusted installs in a container.
