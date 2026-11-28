#!/usr/bin/env bash
# Smoke-tests a built runner image: every tool runs at its pinned version, the runner is there,
# and sudo is blocked under the flags the runner host uses (--cap-drop ALL, no-new-privileges).
#
#   runner/test.sh <image>        e.g. runner/test.sh miply-runner:test
set -euo pipefail

image=${1:?usage: runner/test.sh <image>}
cd "$(dirname "$0")"

arg() { sed -n "s/^ARG $1=//p" Dockerfile; }

fails=0
pass() { printf 'ok   %s\n' "$1"; }
fail() {
  printf 'FAIL %s\n' "$1"
  fails=$((fails + 1))
}

in_image() {
  docker run --rm --cap-drop ALL --security-opt no-new-privileges --entrypoint bash "$image" -c "$1"
}

expect_version() {
  local name=$1 cmd=$2 want=$3 out
  if out=$(in_image "$cmd" 2>&1) && grep -qF -- "$want" <<<"$out"; then
    pass "$name $want"
  else
    fail "$name: want $want, got: $(head -1 <<<"$out")"
  fi
}

expect_version gitleaks 'gitleaks version' "$(arg GITLEAKS_VERSION)"
expect_version osv-scanner 'osv-scanner --version' "$(arg OSV_SCANNER_VERSION)"
expect_version trivy 'trivy --version' "$(arg TRIVY_VERSION)"
expect_version zizmor 'zizmor --version' "$(arg ZIZMOR_VERSION)"
expect_version semgrep 'semgrep --version' "$(arg SEMGREP_VERSION)"

for tool in gh jq gcc git curl unzip pkg-config; do
  if in_image "command -v $tool" >/dev/null 2>&1; then pass "$tool on PATH"; else fail "$tool on PATH"; fi
done

for bin in docker dockerd containerd runc docker-buildx; do
  if in_image "command -v $bin || test -e /usr/local/lib/docker/cli-plugins/$bin" >/dev/null 2>&1; then
    fail "no $bin (jobs have no Docker socket)"
  else
    pass "no $bin (jobs have no Docker socket)"
  fi
done

if [ "$(in_image 'id -un')" = runner ]; then pass "runs as runner"; else fail "runs as runner"; fi
if in_image 'test -x /home/runner/run.sh'; then pass "run.sh present"; else fail "run.sh present"; fi
if in_image 'sudo -n true' >/dev/null 2>&1; then
  fail "sudo is blocked under no-new-privileges"
else
  pass "sudo is blocked under no-new-privileges"
fi

if [ "$fails" -gt 0 ]; then
  printf '\n%d failed\n' "$fails"
  exit 1
fi
printf '\nall passed\n'
