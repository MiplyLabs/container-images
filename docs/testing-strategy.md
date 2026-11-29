# Testing strategy

| Layer | Tool | What it proves | Where |
|---|---|---|---|
| Lint | hadolint (pinned image), shellcheck, actionlint, zizmor auditor | Dockerfile, script and workflow mistakes; unpinned actions; dangerous triggers | `scripts/check.sh lint`, CI `checks` |
| Secrets | gitleaks over the whole history | nothing secret lands in a public repo | `check.sh lint`, G3 on staged changes |
| Image build | `docker build` for amd64 and arm64 | every pinned download verifies (sha256) and installs | CI `image (amd64)`, `image (arm64)` |
| Image smoke test | `<image>/test.sh` | each tool runs at its pinned version, no Docker binaries, the GTK/xkbcommon/wayland dev libraries resolve with pkg-config, `start-postgres` runs PostgreSQL 17 (UTF8) as `runner` and accepts the password but refuses a wrong one, a job can `pipx install` a tool as `runner` and run it from PATH, no private key files under `/etc/ssl/private` (checked as root; PostgreSQL's ssl-cert generates one), the runner is present, sudo is blocked under `--cap-drop ALL` and `no-new-privileges` | CI and `check.sh image` |
| Vulnerabilities | `trivy image`, fixable HIGH/CRITICAL | **OS packages block:** none ships unless listed in `.trivyignore` with a reason (a rebuild fixes them; the apt layer refreshes daily through `APT_REFRESH`). **Third-party binaries are reported only** (the runner's Node.js and .NET dependencies, Go-built tools): their fixes come from upstream releases and Dependabot bumps | CI `image` and `publish` jobs |
| Release integrity | `publish` builds, then runs `test.sh` and the OS scan on that build before pushing it by digest | every pushed image was tested in the job that pushed it | CI `publish` |
| Release pin | `scripts/check_release.sh` + `scripts/test_check_release.sh` (12 offline cases; 2 remote cases in CI) | `runner/release` is empty or one `ghcr.io/miplylabs/runner@sha256:` digest (tags, other images, extra lines, a missing file refused); in CI the digest must be a linux/amd64 + linux/arm64 index with provenance from `build.yml` on `master` | `check.sh lint`, CI `checks` |
| Release | provenance attestation | which workflow and commit built each pushed image | CI `merge` |
