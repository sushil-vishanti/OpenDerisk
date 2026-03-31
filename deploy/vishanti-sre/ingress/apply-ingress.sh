#!/usr/bin/env bash
#
# Traefik IngressRoute for OpenDeRisk (vishanti-sre) on /openderisk/
# WARNING: path ingress breaks the current web UI (absolute asset URLs). Prefer NodePort :30112.
# To apply anyway: ALLOW_OPENDERISK_PATH_INGRESS=1 ./apply-ingress.sh
#
# Usage:
#   ALLOW_OPENDERISK_PATH_INGRESS=1 ./apply-ingress.sh
#
# Env (or vishanti_cloud_deploy/env_vars.sh when sourced):
#   VSO_DOMAIN, VSO_IP   required
#   SANDBOX_ROOT         default: parent of OpenDerisk repo
#   SKIP_TLS_COPY=1      do not copy TLS from vishanti-orchestrator
#   OPENDERISK_TLS_SECRET  secret name in vishanti-sre (default: ingress-default-cert)
#
set -euo pipefail

if [[ "${ALLOW_OPENDERISK_PATH_INGRESS:-0}" != "1" ]]; then
  echo "Path /openderisk ingress is disabled by default (broken static assets)." >&2
  echo "Use NodePort: http://<node-ip>:30112/  — or set ALLOW_OPENDERISK_PATH_INGRESS=1 to apply Traefik routes." >&2
  exit 1
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DEPLOY_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
OPEN_DERISK_ROOT="$(cd "$DEPLOY_ROOT/../.." && pwd)"
SANDBOX_ROOT="$(cd "$OPEN_DERISK_ROOT/.." && pwd)"
VCD="${VISHANTI_CLOUD_DEPLOY:-$SANDBOX_ROOT/vishanti_cloud_deploy}"

ENV_VARS_SH="${VCD}/env_vars.sh"
if [[ "${SANDBOX_SKIP_ENV:-0}" != "1" && -f "$ENV_VARS_SH" ]]; then
  set -a
  # shellcheck source=/dev/null
  source "$ENV_VARS_SH"
  set +a
fi

: "${VSO_DOMAIN:?Set VSO_DOMAIN (export or vishanti_cloud_deploy/env_vars.sh)}"
: "${VSO_IP:?Set VSO_IP (export or vishanti_cloud_deploy/env_vars.sh)}"

WORKDIR="$(mktemp -d)"
cleanup() { rm -rf "$WORKDIR"; }
trap cleanup EXIT

copy_rendered() {
  local src="$1" dest="$2"
  sed -e "s/_VSO_DOMAIN_/${VSO_DOMAIN}/g" \
      -e "s/_VSO_IP_/${VSO_IP}/g" \
      "$src" > "$dest"
}

TLS_SECRET_NAME="${OPENDERISK_TLS_SECRET:-ingress-default-cert}"
TLS_BLOCK="secretName: ${TLS_SECRET_NAME}"
IP_RENDERED="$WORKDIR/ingressroute-ip-rendered.yaml"
copy_rendered "$SCRIPT_DIR/ingressroute-ip.yaml" "$IP_RENDERED.tmp"
sed -e "s|_TLS_CONFIG_|${TLS_BLOCK}|g" "$IP_RENDERED.tmp" > "$IP_RENDERED"

echo "=========================================="
echo "OpenDeRisk ingress (vishanti-sre)"
echo "  Domain: ${VSO_DOMAIN}"
echo "  IP:     ${VSO_IP}"
echo "  TLS:    ${TLS_SECRET_NAME}"
echo "=========================================="

copy_secret_as () {
  local src_ns="$1" src_name="$2" dest_ns="$3" dest_name="$4"
  kubectl get secret "$src_name" -n "$src_ns" -o yaml \
    | sed "/^  name:/s/.*/  name: ${dest_name}/" \
    | sed "/^  namespace:/s/.*/  namespace: ${dest_ns}/" \
    | sed '/^  resourceVersion:/d;/^  uid:/d' \
    | kubectl apply -f -
}

if [[ "${SKIP_TLS_COPY:-0}" != "1" ]]; then
  if kubectl get secret "$TLS_SECRET_NAME" -n vishanti-sre >/dev/null 2>&1; then
    echo "TLS secret ${TLS_SECRET_NAME} already exists in vishanti-sre"
  else
    copied=
    for cand in ingress-default-cert tls-cert; do
      if kubectl get secret "$cand" -n vishanti-orchestrator >/dev/null 2>&1; then
        echo "Copying vishanti-orchestrator/${cand} -> vishanti-sre/${TLS_SECRET_NAME} ..."
        copy_secret_as vishanti-orchestrator "$cand" vishanti-sre "$TLS_SECRET_NAME"
        copied=1
        break
      fi
    done
    if [[ -z "$copied" ]]; then
      echo "⚠️  No ingress-default-cert or tls-cert in vishanti-orchestrator."
      echo "    Create a TLS secret in vishanti-sre named ${TLS_SECRET_NAME}, or set SKIP_TLS_COPY=1."
    fi
  fi
fi

kubectl apply -f "$SCRIPT_DIR/middlewares.yaml"

DOMAIN_RENDERED="$WORKDIR/ingressroute-domain-rendered.yaml"
copy_rendered "$SCRIPT_DIR/ingressroute-domain.yaml" "$DOMAIN_RENDERED.tmp"
sed -e "s/secretName: ingress-default-cert/secretName: ${TLS_SECRET_NAME}/" \
  "$DOMAIN_RENDERED.tmp" > "$DOMAIN_RENDERED"
kubectl apply -f "$DOMAIN_RENDERED"
kubectl apply -f "$IP_RENDERED"

echo ""
echo "✅ Applied. OpenDeRisk URLs (set DERISK_WEB_URL / app public URL to match):"
echo "   https://${VSO_DOMAIN}/openderisk/"
echo "   https://${VSO_IP}/openderisk/"
echo ""
echo "NodePort (direct to cluster node): <NODE_IP>:30112 -> openderisk:7777"
echo ""
