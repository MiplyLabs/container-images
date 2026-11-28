#!/usr/bin/env bash
# Checks runner/release, the digest the runner server pulls.
#
#   scripts/check_release.sh format   the file is empty (comments only) or one valid digest line
#   scripts/check_release.sh remote   format + the digest is a multi-arch image (linux/amd64 and
#                                     linux/arm64) with provenance from this repo's build workflow
#                                     (needs docker buildx and gh with a token: CI's checks job)
set -euo pipefail

cd "$(dirname "$0")/.."

FILE=${RELEASE_FILE:-runner/release}
# RELEASE_IMAGE is for tests only.
IMAGE=${RELEASE_IMAGE:-ghcr.io/miplylabs/runner}
WORKFLOW=MiplyLabs/container-images/.github/workflows/build.yml

mode=${1:-format}

# The server reads exactly this path: a missing or unreadable file is an error, not "no release".
if [ ! -r "$FILE" ]; then
  echo "release: $FILE is missing or unreadable" >&2
  exit 1
fi

lines=$(grep -vE '^[[:space:]]*(#|$)' "$FILE" || true)
count=$(printf '%s' "$lines" | grep -c . || true)

if [ "$count" -eq 0 ]; then
  echo "release: nothing released yet ($FILE has no digest)"
  exit 0
fi
if [ "$count" -ne 1 ]; then
  echo "release: $FILE must hold one digest line, found $count" >&2
  exit 1
fi
ref=$(printf '%s' "$lines" | tr -d '[:space:]')
if ! [[ $ref =~ ^${IMAGE//./\\.}@sha256:[0-9a-f]{64}$ ]]; then
  echo "release: '$ref' isn't $IMAGE@sha256:<64 hex> (tags aren't allowed: they can move)" >&2
  exit 1
fi
echo "release: $ref (format ok)"

[ "$mode" = format ] && exit 0
if [ "$mode" != remote ]; then
  echo "usage: $0 format|remote" >&2
  exit 2
fi

platforms=$(docker buildx imagetools inspect "$ref" --format '{{json .Manifest}}' |
  jq -r '[.manifests[]?.platform | select(.os != "unknown") | "\(.os)/\(.architecture)"] | sort | join(",")')
if [ "$platforms" != "linux/amd64,linux/arm64" ]; then
  echo "release: $ref must be a multi-arch index of linux/amd64 and linux/arm64, got '$platforms'" >&2
  exit 1
fi
echo "release: platforms $platforms"

gh attestation verify "oci://$ref" --owner MiplyLabs --signer-workflow "$WORKFLOW" --source-ref refs/heads/master >/dev/null
echo "release: provenance verified (built by $WORKFLOW on master)"
