# container-images
Public container images for MiplyLabs, one folder per image, built by CI for amd64 and arm64 and pushed to GHCR (`ghcr.io/miplylabs/<image>`).

## Commands
- `scripts/check.sh lint` — hadolint (pinned image), shellcheck, actionlint, zizmor (auditor), gitleaks (the G2 check)
- `scripts/check.sh image` — lint + build every `*/Dockerfile` for this machine + its `test.sh`
- `scripts/check.sh fast` — lint + gitleaks on staged changes (the G3 check)
- `runner/test.sh <image>` — smoke-test a built runner image (tool versions, sudo blocked)
- `scripts/check_release.sh format|remote` — check `runner/release` (remote: multi-arch and provenance; needs gh and a token)

## Layout
- `runner/` — the self-hosted runner's job image: `Dockerfile`, `test.sh`, `start-postgres.sh` (copied in as `start-postgres`), `.trivyignore`, `release` (the digest the server runs)
- `.github/workflows/build.yml` — PRs build and test both architectures; `master` and the weekly schedule push by digest, merge the manifest and attest provenance
- `.github/dependabot.yml` — bumps the pinned base image and the workflow's actions
- `scripts/check.sh` — gate and local checks

## Conventions and gotchas
- **This repo is public.** Never add secrets, internal hostnames or private package sources. Fork PRs run the build: PR jobs have a read-only token and push nothing. Only `publish` and `merge` get `packages: write`, and only on `master`. Never use `pull_request_target`.
- Nothing here runs on the self-hosted runners: the `miply-linux` group refuses public repos, and the workflow uses GitHub-hosted runners (free for public repos, native arm64 on `ubuntu-24.04-arm`).
- Every downloaded binary is pinned by version and sha256 per architecture (`ARG <TOOL>_SHA256_AMD64/ARM64`), picked by `TARGETARCH`; `fetch-verified` fails the build on a mismatch. zizmor has no checksums file: its pins are GitHub's asset digests.
- The runner base is pinned by tag and digest; Dependabot bumps it. Merge those PRs within days: GitHub refuses runners more than 30 days behind.
- Job containers run with `--cap-drop ALL` and `no-new-privileges`, so `sudo` fails in jobs. Tools a job needs go in the image, or the job installs them itself into its home (`pipx install`, `cargo install`; `~/.local/bin` and `~/.cargo/bin` are on PATH; never set `PIPX_HOME` as an ENV) (it has the GTK/xkbcommon/wayland dev libraries for pedallion and PostgreSQL 17); `runner/test.sh` checks that sudo stays blocked.
- No Docker in jobs, so no `services:` containers. A job that needs Postgres runs `start-postgres USER PASSWORD DB [PORT]`: PostgreSQL 17, UTF8, localhost only, as the job's own user. PostgreSQL comes from postgresql.org's apt repo, its key checked by fingerprint (`PGDG_FINGERPRINT`; don't name ARGs `*KEY*`, trivy reads them as secrets).
- `build` is the single required check: it passes only when `checks` and both `image` jobs passed. Renaming it breaks the ruleset (terraform-github `repos.yaml`).
- No `:latest`. `master` pushes `:<sha>`; the runner server pulls only the digest in `runner/release` (daily, from `master`, no token). A release is a reviewed PR to that file; rollback is a revert. Never put a tag there: `check_release.sh` refuses it.
- Workflow actions are pinned by commit SHA with the version in a comment; zizmor checks them.

## Docs
- Tests: `docs/testing-strategy.md` · Plan: the 2026-11-28 container-images-repo plan in the infrastructure-hetzner repo (docs/plans)
