<p align="center">
  <img src="assets/logo.png" width="220" alt="ponytail-sec, the laser-focused security engineer">
</p>

<h1 align="center">ponytail-sec</h1>

<p align="center">
  <em>The smallest change that ruins an attacker's day.</em>
</p>

<p align="center">
  <a href="https://securityscorecards.dev/viewer/?uri=github.com/andypitcher/ponytail-sec">
    <img src="https://api.securityscorecards.dev/projects/github.com/andypitcher/ponytail-sec/badge" alt="OpenSSF Scorecard">
  </a>
  <a href="https://github.com/andypitcher/ponytail-sec/actions/workflows/skill-guard.yml">
    <img src="https://github.com/andypitcher/ponytail-sec/actions/workflows/skill-guard.yml/badge.svg" alt="Skill guard CI">
  </a>
  <a href="https://github.com/andypitcher/ponytail-sec/blob/main/LICENSE">
    <img src="https://img.shields.io/badge/license-MIT-blue.svg" alt="MIT license">
  </a>
</p>

<p align="center">
  <a href="https://ponytail-sec.dev">ponytail-sec.dev</a>
</p>

---

A laser-focused security engineer sitting next to you while you code. It keeps
your attack surface small: less code, fewer dependencies, tighter controls, and
the one fix that breaks the attack chain.

Instead of flooding you with findings, it hunts the one change that matters:
the dead endpoint, the dependency you don't need, the dropped capability that
kills a link in the attack chain. Hardening is ranked by efficacy, not by
checklist: a control earns its place only if it blocks a real attack path.
Butterfly effect for defense: tiny diffs, outsized reduction in attacker
leverage.

It reviews your current diff, audits the whole repo, and triages findings with
your project's context. It reports and proposes fixes; it never edits your code.

Works as a plugin for Claude Code and Antigravity CLI, and as skills for Cursor,
Codex CLI, Gemini CLI, GitHub Copilot and other agents.

## Every review asks three questions

Code that doesn't exist can't be attacked, so deleting comes first.

1. **Code: does this code need to exist?** Dead code and unused abstractions
   are attack surface.
2. **Dependencies: does this dependency need to exist?** Fewer dependencies,
   fewer ways in for a supply-chain attack.
3. **Security findings: which one change breaks the kill chain?** The smallest
   fix that closes an attack path wins. This pass walks the kill chain:
   trust → authz → exec → data.

Details in [How it works](docs/how-it-works.md).

## Before / After

```yaml
# before — process runs as root, can write anywhere, keeps default capabilities
containers:
  - name: controller
    image: ghcr.io/example/controller:latest
```

```yaml
# after — pin the image, remove root, confine runtime behavior
containers:
  - name: controller
    image: ghcr.io/example/controller:v1.2.3@sha256:3b7c4e9a1f2d8c6b5a0e9d4c3b2a1908f7e6d5c4b3a2918070605040302010aa
    securityContext:
      runAsNonRoot: true
      readOnlyRootFilesystem: true
      seccompProfile:
        type: RuntimeDefault
      seLinuxOptions:
        type: container_t
      capabilities:
        drop: ["ALL"]
```

One diff. One closed kill-chain link.

https://github.com/user-attachments/assets/940c767f-33fc-48c6-a126-395e084cc5d0

## Install

**Claude Code**
```
/plugin marketplace add andypitcher/ponytail-sec@v0.3.0
/plugin install ponytail-sec@ponytail-sec
```

**Antigravity CLI**
```bash
agy plugin install https://github.com/andypitcher/ponytail-sec
```

**Cursor, Codex CLI, Gemini CLI, GitHub Copilot:** clone a pinned release and
copy the skills into your per-user skills directory, as described in
[docs/install.md](docs/install.md). It also covers `npx` and its trade-off.
To check what you installed, see [docs/verify.md](docs/verify.md).

**Pull request reviews (GitHub Agentic Workflows + Copilot)**
```bash
gh aw add andypitcher/ponytail-sec/ponytail-sec-reviewer@v0.3.0
```
Posts one read-only security review per PR. Read
[docs/agentic-workflow.md](docs/agentic-workflow.md) and review the generated
files before you merge them.

## Usage

| Command | What it does | Examples |
|---|---|---|
| `/ponytail-sec` | Reviews your current diff: up to 3 material findings, ends with *Ship* or *Ship blocked*. | [new service](examples/companion-diagnostic-service.md) · [dependency](examples/companion-jexl-dep.md) |
| `/ponytail-sec-audit` | Scans the whole project, saves findings to `.ponytail-sec/`, and ends with an "If I were you, I'd start with…" priority. | [full audit](examples/audit-controller-scan.md) |
| `/ponytail-sec-triage` | Proves, disproves or rescores findings with your project's context; one report per finding. | [walkthrough](examples/triage-controller-scan.md) · [reclassification](examples/triage-reclassification.md) |

On agents without slash commands, ask: "security review", "harden this", "is
this dep safe", "audit the project", "triage these findings". Install `ponytail-sec-triage` wherever you install
`ponytail-sec-audit`.

## Safe by design

It lists findings and fixes nothing: no hooks, no MCP servers, no bundled
install-time code. The optional `npx` installer does run third-party code.
Findings are static reads, so when one isn't fully validated, it tells
you to prove it at runtime first. What it reads, writes, runs and fetches, and a
copy-paste least-privilege `.claude/settings.json`, are in
[SECURITY.md](SECURITY.md#data-flow).

## Docs

- [Install](docs/install.md): every agent, pinned and verified
- [Verify a release](docs/verify.md): attestations and checksums
- [PR reviewer workflow](docs/agentic-workflow.md): run ponytail-sec on every pull request with GitHub Agentic Workflows and Copilot
- [How it works](docs/how-it-works.md): the three passes, the kill-chain stages, how each command ends
- [Security](SECURITY.md): threat model, data flow, safe configuration

## Contributing

Issues and pull requests are welcome; see [CONTRIBUTING.md](CONTRIBUTING.md) and
the [Code of Conduct](CODE_OF_CONDUCT.md).
Report vulnerabilities privately, as described in [SECURITY.md](SECURITY.md).

Created and maintained by [Andy Pitcher](https://github.com/andypitcher).
Inspired by [Ponytail](https://github.com/DietrichGebert/ponytail): same voice,
security lens. ponytail-sec is an independent project, not made, maintained or
endorsed by Ponytail.

## License

[MIT](LICENSE)
