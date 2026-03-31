#!/usr/bin/env bash
#
# Build openderisk:vishanti-sre from this repo and load into containerd (k8s.io namespace).
#
# Usage: ./build-load-image.sh
#
# Optional: operations/.env with SANDBOX_SUDO_PASSWORD when sudo is required for ctr import.
#
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
OPS_ENV="${REPO_ROOT}/../vishanti-agents/operations/.env"
if [[ "${SANDBOX_SKIP_ENV:-0}" != "1" && -f "$OPS_ENV" ]]; then
  set -a
  # shellcheck source=/dev/null
  source "$OPS_ENV"
  set +a
fi

sudo_pass="${SANDBOX_SUDO_PASSWORD:-${SUDO_PASSWORD:-${LOCAL_SUDO_PASSWORD:-${VSN_PASSWORD:-}}}}"
run_sudo () {
  if [[ -n "$sudo_pass" ]]; then
    printf '%s\n' "$sudo_pass" | sudo -S -p '' "$@"
  else
    sudo "$@"
  fi
}

DOCKER="${SANDBOX_DOCKER:-docker}"
IMAGE="${IMAGE:-openderisk:vishanti-sre}"
NS_CTR="${CONTAINERD_NAMESPACE:-k8s.io}"

if ! command -v "$DOCKER" >/dev/null 2>&1; then
  echo "Docker not found (tried: $DOCKER)." >&2
  exit 127
fi

echo "Building $IMAGE from $REPO_ROOT ..."
"$DOCKER" build -t "$IMAGE" -f "$SCRIPT_DIR/Dockerfile" "$REPO_ROOT"

TARFILE="/tmp/openderisk-vishanti-sre-$$.tar"
echo "Saving to $TARFILE ..."
"$DOCKER" save "$IMAGE" -o "$TARFILE"

echo "Importing into containerd namespace $NS_CTR ..."
run_sudo ctr -n "$NS_CTR" images import "$TARFILE"
rm -f "$TARFILE" 2>/dev/null || run_sudo rm -f "$TARFILE" 2>/dev/null || true

echo "Done. Restart if already deployed:"
echo "  kubectl rollout restart deployment/openderisk -n vishanti-sre"
