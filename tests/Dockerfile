# Test images for tests/in-container.sh, used by CI and local runs alike.
# Bases are pinned by digest (Dependabot bumps them). Build context: tests/npx-smoke.
# shortcut: apk package versions float within Alpine 3.24 (signed, not pinned);
# Alpine drops old builds, so pin them only if a rebuild ever breaks a check.

# tools: skill guard, shellcheck and the offline test suites.
FROM alpine:3.24@sha256:f59abe656b692d901e184be3445e084786602108599d2a51d229c0f5a48c71bf AS tools
# GNU userland so tests behave as on the Ubuntu runners, not busybox.
RUN apk add --no-cache bash coreutils findutils gawk git grep jq python3 sed shellcheck tar \
 && adduser -D -u 10001 tester
USER 10001

# npx: the pinned skills CLI for tests/npx-install-smoke.sh.
FROM node:22-alpine3.24@sha256:1314fb30ec37592d5845e5a160d522c0e680972aa534549940b8d73bde88481a AS npx
RUN apk add --no-cache bash git \
 && adduser -D -u 10001 tester
WORKDIR /opt/npx-smoke
COPY package.json package-lock.json ./
# npm ci checks only entries that carry an integrity hash: require a sha512
# and a registry URL on every one (no git or tarball specs), then install
# without lifecycle scripts.
RUN node -e ' \
      const l = require("./package-lock.json"); \
      const bad = Object.entries(l.packages).filter(([k, v]) => k && \
        !(/^sha512-/.test(v.integrity || "") && \
          (v.resolved || "").startsWith("https://registry.npmjs.org/"))); \
      if (Object.keys(l.packages).length < 2 || bad.length) { \
        console.error("unpinned lockfile entries:", bad.map(([k]) => k)); process.exit(1); \
      }' \
 && npm ci --ignore-scripts --no-audit --no-fund --no-update-notifier
ENV SKILLS_BIN=/opt/npx-smoke/node_modules/.bin/skills \
    DISABLE_TELEMETRY=1 DO_NOT_TRACK=1
USER 10001
