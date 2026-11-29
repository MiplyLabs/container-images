# Job image for the MiplyLabs self-hosted GitHub Actions runners (infrastructure-hetzner,
# environments/shared/ci-runners). GitHub's runner image plus the tools our jobs expect to find.
# Jobs run with no capabilities and no-new-privileges, so sudo doesn't work in them: system
# packages go here. Jobs can still install user-level tools (pipx, cargo install) into their home.
#
# Every downloaded binary is pinned by version and sha256 per architecture. Bump a tool by changing
# its version and both checksums (from the project's checksums file, or GitHub's asset digest).
# The base is pinned by tag and digest; Dependabot opens a PR when actions-runner releases.

FROM ghcr.io/actions/actions-runner:2.338.2@sha256:6d0b2d80d80f143f77dcb676e50920100bbb547e39e883454d57f45ab8c31300

ARG TARGETARCH

ARG GITLEAKS_VERSION=8.30.1
ARG GITLEAKS_SHA256_AMD64=551f6fc83ea457d62a0d98237cbad105af8d557003051f41f3e7ca7b3f2470eb
ARG GITLEAKS_SHA256_ARM64=e4a487ee7ccd7d3a7f7ec08657610aa3606637dab924210b3aee62570fb4b080

ARG OSV_SCANNER_VERSION=2.7.1
ARG OSV_SCANNER_SHA256_AMD64=fb7dab19a8bd9bbe5c3189f09d4b7ee1820c9553a23bac202648a56efd2f6ee8
ARG OSV_SCANNER_SHA256_ARM64=983d22fbad9724514e3fcc6acc83b5fa64c5ffa6b0d9f510028f22c1b223ff81

ARG TRIVY_VERSION=0.75.0
ARG TRIVY_SHA256_AMD64=c6e65abddb348e25f10549df887045629cf28cc72453cd1c63acb717316b3f3f
ARG TRIVY_SHA256_ARM64=a1ee9f6ffb7d112b64ff726a2a0717c21175c1114361391f4a132956751a13b3

# zizmor publishes no checksums file: these are GitHub's sha256 digests of the release assets.
ARG ZIZMOR_VERSION=1.30.1
ARG ZIZMOR_SHA256_AMD64=e65324f4430c2717591937edcec90ccbefaf14c174f8ec9415e03ca875b46e1a
ARG ZIZMOR_SHA256_ARM64=7ff1dce33bdd18fd2a4affe63bdd47efcccca97b2cec1c1863ec26e9e2647540

ARG SEMGREP_VERSION=1.187.0

# PostgreSQL from postgresql.org's apt repo: CI jobs that need a database start one inside the job
# with start-postgres (no Docker, no privileges). The signing key is checked by fingerprint.
# Its ssl-cert dependency generates a snakeoil key pair at install: removed, since a private key
# must never ship in this public image (start-postgres doesn't use SSL; trivy's secret scan checks).
ARG POSTGRES_MAJOR=17
ARG PGDG_FINGERPRINT=B97B0AFCAA1A47F044F244A07FCC7D46ACCC4CF8

USER root
SHELL ["/bin/bash", "-euo", "pipefail", "-c"]

# CI passes the UTC date: the apt layer below is rebuilt at least daily (and on the weekly run)
# instead of being reused from the build cache with stale packages.
ARG APT_REFRESH=unset

# The upgrade picks up Ubuntu security fixes at every build (weekly, plus every merge).
# Docker in the base image goes, engine and CLI: job containers get no Docker socket, so it's
# dead weight, and its Go binaries carried most of the image's known vulnerabilities.
# hadolint ignore=DL3005,DL3008
RUN echo "apt refresh: ${APT_REFRESH}" \
 && rm -f /usr/bin/dockerd /usr/bin/containerd /usr/bin/containerd-shim-runc-v2 /usr/bin/ctr \
          /usr/bin/docker-proxy /usr/bin/runc /usr/bin/docker-init /usr/bin/docker \
 && rm -rf /usr/local/lib/docker \
 && apt-get update \
 && apt-get upgrade -y \
 && apt-get install -y --no-install-recommends \
      build-essential ca-certificates curl git gnupg jq libssl-dev pipx pkg-config python3-venv unzip xz-utils zip \
      libgtk-3-dev libwayland-dev libxkbcommon-dev \
 && install -d -m 0755 /etc/apt/keyrings \
 && curl -fsSL -o /etc/apt/keyrings/githubcli-archive-keyring.gpg \
      https://cli.github.com/packages/githubcli-archive-keyring.gpg \
 && echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/githubcli-archive-keyring.gpg] https://cli.github.com/packages stable main" \
      > /etc/apt/sources.list.d/github-cli.list \
 && curl -fsSL https://www.postgresql.org/media/keys/ACCC4CF8.asc | gpg --dearmor -o /etc/apt/keyrings/pgdg.gpg \
 && gpg --show-keys --with-colons /etc/apt/keyrings/pgdg.gpg | grep -q "^fpr:::::::::${PGDG_FINGERPRINT}:" \
 && echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/pgdg.gpg] https://apt.postgresql.org/pub/repos/apt $(. /etc/os-release && echo "$VERSION_CODENAME")-pgdg main" \
      > /etc/apt/sources.list.d/pgdg.list \
 && install -d /etc/postgresql-common \
 && echo "create_main_cluster = false" > /etc/postgresql-common/createcluster.conf \
 && apt-get update \
 && apt-get install -y --no-install-recommends gh "postgresql-${POSTGRES_MAJOR}" "postgresql-client-${POSTGRES_MAJOR}" \
 && rm -f /etc/ssl/private/ssl-cert-snakeoil.key /etc/ssl/certs/ssl-cert-snakeoil.pem \
 && rm -rf /var/lib/apt/lists/*

COPY --chmod=0755 start-postgres.sh /usr/local/bin/start-postgres
ENV POSTGRES_MAJOR=${POSTGRES_MAJOR}

# fetch URL SHA256 OUT: download and verify, or fail the build.
RUN cat > /usr/local/bin/fetch-verified <<'EOF' && chmod 0755 /usr/local/bin/fetch-verified
#!/usr/bin/env bash
set -euo pipefail
curl -fsSL --retry 3 -o "$3" "$1"
echo "$2  $3" | sha256sum -c -
EOF

WORKDIR /tmp/tools
RUN case "$TARGETARCH" in \
      amd64) arch_gl=x64;   arch_tv=64bit; arch_zz=x86_64;  sfx=AMD64 ;; \
      arm64) arch_gl=arm64; arch_tv=ARM64; arch_zz=aarch64; sfx=ARM64 ;; \
      *) echo "unsupported TARGETARCH: $TARGETARCH" >&2; exit 1 ;; \
    esac \
 && sha() { local v="$1_SHA256_$sfx"; printf '%s' "${!v}"; } \
 && fetch-verified "https://github.com/gitleaks/gitleaks/releases/download/v${GITLEAKS_VERSION}/gitleaks_${GITLEAKS_VERSION}_linux_${arch_gl}.tar.gz" \
      "$(sha GITLEAKS)" gitleaks.tgz \
 && tar -xzf gitleaks.tgz gitleaks && install -m 0755 gitleaks /usr/local/bin/gitleaks \
 && fetch-verified "https://github.com/google/osv-scanner/releases/download/v${OSV_SCANNER_VERSION}/osv-scanner_linux_${TARGETARCH}" \
      "$(sha OSV_SCANNER)" osv-scanner \
 && install -m 0755 osv-scanner /usr/local/bin/osv-scanner \
 && fetch-verified "https://github.com/aquasecurity/trivy/releases/download/v${TRIVY_VERSION}/trivy_${TRIVY_VERSION}_Linux-${arch_tv}.tar.gz" \
      "$(sha TRIVY)" trivy.tgz \
 && tar -xzf trivy.tgz trivy && install -m 0755 trivy /usr/local/bin/trivy \
 && fetch-verified "https://github.com/zizmorcore/zizmor/releases/download/v${ZIZMOR_VERSION}/zizmor-${arch_zz}-unknown-linux-gnu.tar.gz" \
      "$(sha ZIZMOR)" zizmor.tgz \
 && tar -xzf zizmor.tgz && install -m 0755 "$(find . -type f -name zizmor | head -1)" /usr/local/bin/zizmor \
 && rm -rf /tmp/tools/*

# semgrep in its own venv, on PATH for the runner user.
# PIPX_HOME is set for this install only: as an ENV it would point the job user's own
# `pipx install` at root-owned /opt/pipx and fail. Jobs get pipx's defaults (~/.local) instead.
RUN PIPX_HOME=/opt/pipx PIPX_BIN_DIR=/usr/local/bin pipx install "semgrep==${SEMGREP_VERSION}" \
 && rm -rf /root/.cache

# Tools a job installs for itself (pipx, pip --user, cargo install) land in the job user's home.
ENV PATH=/home/runner/.local/bin:/home/runner/.cargo/bin:${PATH}

# The slot runs ./run.sh relative to the working directory, as in the base image.
WORKDIR /home/runner
USER runner
