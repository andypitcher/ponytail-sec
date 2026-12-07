# Verify a release

Every release is immutable: once published, its tag and files can't change, and
GitHub signs a release attestation. To check that a clone (`$d` in
[install.md](install.md)) is that release, check that the tag the attestation
names is the tag in the clone:

<!-- smoke: tag OK -->
```bash
tag=v0.2.9
gh release verify "$tag" -R andypitcher/ponytail-sec |
  grep -x "Resolved tag $tag to sha1:$(git -C "$d" rev-parse "refs/tags/$tag")" &&
  echo "tag OK" || echo "TAG MISMATCH: do not use"
```

Releases published after v0.2.9 also carry files built and attested by this
repository's `release.yml`: the tarball, `SHA256SUMS` (every file of the
release) and SLSA provenance. This proves the files are the ones CI built from
that tag; it does **not** prove a skill is safe: still review it.

<!-- smoke: release OK -->
```bash
tag=vX.Y.Z; base=https://github.com/andypitcher/ponytail-sec/releases/download/$tag
curl -fsSLO "$base/SHA256SUMS" &&
gh release verify-asset "$tag" SHA256SUMS -R andypitcher/ponytail-sec &&
gh attestation verify SHA256SUMS -R andypitcher/ponytail-sec \
  --cert-identity "https://github.com/andypitcher/ponytail-sec/.github/workflows/release.yml@refs/tags/$tag" \
  && echo "release OK" || echo "RELEASE VERIFICATION FAILED: do not use"
```

Continue only if the previous block printed `release OK`; otherwise stop and do
not use `SHA256SUMS` or the installed skills. Then check a copied skill, at install
or any time later: every file matches, none is missing, and nothing was added
(symlinks included).

<!-- smoke: skill OK -->
```bash
dest=~/.cursor/skills   # the skills dir you copied into
s=ponytail-sec sums=$PWD/SHA256SUMS
(cd "$dest/$s" && sed -n "s#  skills/$s/#  #p" "$sums" | sha256sum -c --quiet) &&
  [ -z "$(find "$dest/$s" ! -type d ! -type f -print -quit)" ] &&
  [ "$(find "$dest/$s" -type f | wc -l)" -eq "$(grep -c "  skills/$s/" "$sums")" ] &&
  echo "skill OK" || echo "SKILL MODIFIED: do not use"
```

On macOS, use `shasum -a 256 -c --quiet` for `sha256sum -c --quiet`. The
tarball checks the same way:
`gh release verify-asset "$tag" "ponytail-sec-$tag.tar.gz" -R andypitcher/ponytail-sec`.
