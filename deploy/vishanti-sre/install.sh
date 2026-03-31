#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
VCD="$(cd "$SCRIPT_DIR/../../../vishanti_cloud_deploy" 2>/dev/null && pwd)" || VCD=""
if [[ -n "$VCD" && -f "$VCD/env_vars.sh" ]]; then
  set -a
  # shellcheck source=/dev/null
  source "$VCD/env_vars.sh"
  set +a
fi

kubectl apply -f "$SCRIPT_DIR/namespace.yaml"
kubectl apply -f "$SCRIPT_DIR/pv.yaml"
if ! kubectl get secret openderisk-env -n vishanti-sre >/dev/null 2>&1; then
  kubectl apply -f "$SCRIPT_DIR/secret.yaml"
  echo "Applied secret.yaml — edit OPENAI_API_KEY: kubectl edit secret openderisk-env -n vishanti-sre"
fi
kubectl apply -f "$SCRIPT_DIR/openderisk.yaml"
kubectl -n vishanti-sre rollout status deployment/openderisk --timeout=300s
echo ""
echo "OpenDeRisk UI → NodePort 30112 (root path; avoids broken /openderisk/ static assets)"
if [[ -n "${VSO_IP:-}" ]]; then
  echo "  http://${VSO_IP}:30112/"
else
  echo "  http://<your-node-ip>:30112/"
fi
echo "Set DERISK_WEB_URL in secret openderisk-env to that URL, then: kubectl rollout restart deployment/openderisk -n vishanti-sre"
echo "Path-based Traefik ingress is deferred (see ingress/README.md)."
