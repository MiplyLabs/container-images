# container-images

Public container images for MiplyLabs, one folder per image, built by GitHub Actions for
amd64 and arm64 and pushed to GHCR. Images hold only public tools: no secrets, no internal
hostnames.

| Image | Folder | Used by |
|---|---|---|
| `ghcr.io/miplylabs/runner` | `runner/` | job containers of the self-hosted GitHub Actions runners (infrastructure-hetzner, `environments/shared/ci-runners`) |

## Requirements

- Docker with buildx
- shellcheck, actionlint, zizmor and gitleaks for `scripts/check.sh lint` (hadolint runs from its pinned image)

## Installation

```sh
git clone git@github.com:MiplyLabs/container-images.git
```

Pull an image by its digest (public, no login). There is no `:latest`; each `master` build is
tagged with its commit sha:

```sh
docker pull "$(grep -v '^#' runner/release)"
```

## Usage

- **Change an image:** edit its Dockerfile in a PR. CI builds and tests both architectures;
  nothing is pushed from a PR. After the merge, `master` pushes `:<commit sha>` with build
  provenance, and the run summary shows its digest.
- **Release the runner image:** a PR that puts that digest in `runner/release`. CI checks it's a
  multi-arch image built by this repo's workflow. The runner server reads the file daily and
  pulls exactly that digest. **Rollback:** revert the PR.
- **Bump a tool:** change its `ARG <TOOL>_VERSION` and both `_SHA256_` values, from the
  project's checksums file or GitHub's asset digest. A wrong checksum fails the build.
- **Add an image:** a new folder with a `Dockerfile` and, ideally, a `test.sh <image>`;
  `scripts/check.sh` picks it up. Add it to the build workflow's jobs and to the table above.
- **What the runner image adds** to GitHub's runner: gitleaks, osv-scanner, trivy, zizmor,
  semgrep, gh, build tools, the GTK/xkbcommon/wayland dev libraries (pedallion's desktop
  build) and PostgreSQL 17. Jobs can't use sudo, so system packages go here. Tools a job can
  install into its own home (`pipx install`, `cargo install`) work too: `~/.local/bin` and
  `~/.cargo/bin` are on PATH.
- **A database in CI:** jobs on the self-hosted runners have no Docker, so `services:` doesn't
  work there. Start one inside the job instead:

  ```yaml
  - run: start-postgres myuser mypassword mydb 5432   # UTF8, localhost only, as the job's user
  ```
- The runner image's base (`actions-runner`) is bumped by Dependabot PRs. Merge them
  promptly and **release** the result: GitHub refuses runners more than 30 days behind a
  release. A weekly rebuild picks up Ubuntu security updates; it reaches the server only once
  its digest is released.

## Testing

```sh
scripts/check.sh lint    # hadolint, shellcheck, actionlint, zizmor, gitleaks
scripts/check.sh image   # lint + build each image for this machine + its test.sh
```

See [docs/testing-strategy.md](docs/testing-strategy.md).
