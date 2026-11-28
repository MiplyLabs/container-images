# Testing strategy

| Layer | Tool | What it proves | Where |
|---|---|---|---|
| Lint | hadolint (pinned image), shellcheck, actionlint, zizmor auditor | Dockerfile, script and workflow mistakes; unpinned actions; dangerous triggers | `scripts/check.sh lint`, CI `checks` |
| Secrets | gitleaks over the whole history | nothing secret lands in a public repo | `check.sh lint`, G3 on staged changes |
| Image build | `docker build` for amd64 and arm64 | every pinned download verifies (sha256) and installs | CI `image (amd64)`, `image (arm64)` |
| Image smoke test | `<image>/test.sh` | each tool runs at its pinned version, the runner is present, sudo is blocked under `--cap-drop ALL` and `no-new-privileges` | CI and `check.sh image` |
| Vulnerabilities | `trivy image`, fixable HIGH/CRITICAL | no known fixable issues ship, or each is listed in `.trivyignore` with a reason | CI `image` jobs |
| Release | provenance attestation | which workflow and commit built each pushed image | CI `merge` |
