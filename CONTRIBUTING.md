# Contributing

## Running the tests

Needs git and Docker. The checks run in a digest-pinned container with no
network, a read-only root, no capabilities and a non-root user. Your host runs
only git (to list files), tar and docker; building the image fetches Alpine and
npm packages. The Skill guard and npx CI jobs run exactly these commands; the
Lint workflow runs its own steps in the same image.

```bash
bash tests/in-container.sh        # skill guard, shellcheck, all offline suites
bash tests/in-container.sh --npx  # npx skills install smoke test
```

The tree is streamed into the container, so untracked files you haven't
git-ignored are tested too.

## Pull requests

- Commits must be signed; the `main` branch rejects unsigned ones.
- Every guard bypass or hostile layout found in review gets a regression case in
  `tests/skill-guard-test.sh` or `tests/scripts-test.sh`.
- Security issues go through [SECURITY.md](SECURITY.md), not a public issue.
