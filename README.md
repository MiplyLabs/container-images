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

Pull an image (public, no login):

```sh
docker pull ghcr.io/miplylabs/runner:latest
```

## Usage

- **Change an image:** edit its Dockerfile in a PR. CI builds and tests both architectures;
  nothing is pushed from a PR. After the merge, `master` pushes `:latest` and `:<commit sha>`
  with build provenance (`gh attestation verify oci://ghcr.io/miplylabs/runner:latest --owner MiplyLabs`).
- **Bump a tool:** change its `ARG <TOOL>_VERSION` and both `_SHA256_` values, from the
  project's checksums file or GitHub's asset digest. A wrong checksum fails the build.
- **Add an image:** a new folder with a `Dockerfile` and, ideally, a `test.sh <image>`;
  `scripts/check.sh` picks it up. Add it to the build workflow's jobs and to the table above.
- The runner image's base (`actions-runner`) is bumped by Dependabot PRs. Merge them
  promptly: GitHub refuses runners more than 30 days behind a release. A weekly rebuild picks
  up Ubuntu security updates.

## Testing

```sh
scripts/check.sh lint    # hadolint, shellcheck, actionlint, zizmor, gitleaks
scripts/check.sh image   # lint + build each image for this machine + its test.sh
```

See [docs/testing-strategy.md](docs/testing-strategy.md).
