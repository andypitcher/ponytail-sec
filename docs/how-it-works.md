# How it works

Three passes, in order:

```
1. Code review    Does this code need to exist at all?
                  Apply the ponytail lens first: YAGNI, stdlib first,
                  remove over refactor. Fewer lines = smaller attack surface.

2. Dependency     Does this dependency need to exist?
                  Every dep is supply-chain surface. For each one, ask:
                    a. Does stdlib or the platform already do this?  → remove the dep
                    b. Is it maintained by a single person, or has a
                       low OpenSSF Scorecard / no recent commits?    → fork or vendor
                    c. Does it bring more than it costs?             → keep, pin immutably
                  Prefer: remove > stdlib > vendor > immutable pin > keep floating.

3. Security       Four stages, top-to-bottom. Stage 1 break voids all below.
   findings       Two classes, same table, ranked together:
                    · vulnerability — behaviour contradicts the documented
                      contract: privesc, auth bypass, injection, path
                      traversal, hardcoded secrets (tagged secret).
                      Rated by severity and a CVSS 4.0 score.
                    · hardening — behaviour matches the contract, but a control
                      is missing or too loose (ungated debug endpoint, RBAC
                      wildcard, missing TLS). Rated by efficacy (High/Medium/
                      Low: how much the fix takes from an attacker) and a CWE.
                  Rank within each stage by attacker leverage removed ÷ lines changed.
                  The smallest change that ruins an attacker's day wins.
                  Default output: up to 3 material findings total; no padding. More only on request.
```

Report only what breaks an attack path. Security theater goes unreported.

## Kill-chain stages

Every security finding lands in one stage, with a class: `vulnerability` or
`hardening`. The split is practical, not forensic — it's there so you can sort
"there's a way in" from "tighten this", not to be a taxonomy.

```
Stage 1 · Trust      Can the attacker forge or bypass identity?
                     · Trust-anchor material (JWKS, CA certs, OAuth) over verified TLS?
                     · Token validation complete — issuer, audience, algorithm, scope, expiry?
                     · Auth bypass modes guarded to non-production?

Stage 2 · Authz      If they're in, can they escalate?
                     · RBAC narrowed to minimum verbs/resources?
                     · Claims validated server-side, not just checked for presence?
                     · Write paths gated from read paths?

Stage 3 · Exec       If they execute, can they escape?
                     · Container: non-root, readOnlyRootFilesystem, capabilities.drop: [ALL]
                     · Supply chain: base images pinned to digest, deps verified
                     · Injection: no shell=True, no unsafe deserialization

Stage 4 · Data       If they're in, what do they reach?
                     · Secrets hardcoded, in env, in manifests?
                     · Unnecessary ports, debug endpoints?
                     · TLS on all in-transit paths?
```

## How each command ends

**`/ponytail-sec`** gives one verdict, nothing in between:
`Locked down. Ship.` or `Ship blocked on [dep|security]. Fix before merging.`
It blocks when a dependency should be removed, vendored or forked, on any
vulnerability or secret, on hardening rated Efficacy High or Medium, and on an
unpinned dependency that runs where signing keys, OIDC tokens or cluster-admin
are available.

**`/ponytail-sec-audit`** closes with two paragraphs. First the blast radius:
what the top findings let an attacker do, and which other controls already
blunt them. Then a frank priority that can differ from the scores, because it
weighs reachability and real-world leverage, not CVSS:

> If I were you I'd start with `S1` and `S2` — deleting the actor closes `S2`
> and shrinks the surface `S3` sits on.

It then offers to triage the open findings.

**`/ponytail-sec-triage`** is the final check. Run it from the audit's closing
question, as `/ponytail-sec-triage S1,S2`, or with a pasted finding. It asks up
to 5 questions about your project, or takes free text such as docs or a
previous advisory. It never sees the audit's narrative or its "If I were you"
ranking, so each finding is proved, disproved or rescored on evidence alone,
with one `<ID>.triage.md` report per finding.

## When a finding breaks something

Findings are static reads of the diff. When one isn't fully validated —
especially "drop this unused grant" — the agent tells you to prove it at
runtime first: build → run → confirm.

ponytail-sec optimises for lean + least-privilege, so a finding can
occasionally break something. When it does, don't just restore the broad
grant — ask ponytail-sec for a safer angle (mount the Secret as a file, scope
the grant to one resource name, use a projected token) that keeps the
functionality with far less standing privilege.
