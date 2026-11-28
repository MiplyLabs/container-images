#!/usr/bin/env bash
# Local and CI checks. Needs no credentials.
#
#   scripts/check.sh lint      hadolint (via its pinned image), shellcheck, actionlint, zizmor, gitleaks (history),
#                              runner/release format + its tests
#   scripts/check.sh image     lint + build runner/ for this machine's architecture + runner/test.sh
#   scripts/check.sh fast      lint + gitleaks on staged changes (the G3 check)
set -euo pipefail

cd "$(dirname "$0")/.."

HADOLINT=hadolint/hadolint:v2.14.0@sha256:27086352fd5e1907ea2b934eb1023f217c5ae087992eb59fde121dce9c9ff21e

step() { printf '\n== %s\n' "$*"; }

lint() {
  step "hadolint"
  for f in ./*/Dockerfile; do
    echo "$f"
    docker run --rm -i "$HADOLINT" hadolint --failure-threshold warning - <"$f"
  done
  step "shellcheck"
  shellcheck -- scripts/*.sh ./*/*.sh
  step "actionlint"
  actionlint
  step "zizmor"
  zizmor --persona auditor --quiet .github/workflows
  step "gitleaks (history)"
  gitleaks git --redact --no-banner .
  step "runner/release"
  scripts/test_check_release.sh
  scripts/check_release.sh format
}

image() {
  for d in */; do
    d=${d%/}
    [ -f "$d/Dockerfile" ] || continue
    step "build $d"
    docker build -t "$d:check" "$d"
    if [ -x "$d/test.sh" ]; then
      step "test $d"
      "$d/test.sh" "$d:check"
    fi
  done
}

case "${1:-}" in
  lint) lint ;;
  image) lint; image ;;
  fast)
    lint
    step "gitleaks (staged)"
    gitleaks git --staged --redact --no-banner .
    ;;
  *)
    echo "usage: $0 lint|image|fast" >&2
    exit 2
    ;;
esac

printf '\nOK: %s\n' "$1"
