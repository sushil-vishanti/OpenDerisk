# OpenDeRisk ingress (Traefik) — **deferred**

## Use NodePort for now

The bundled web UI loads JS/CSS from **absolute paths** (`/_next/...`, etc.). Serving the app under **`/openderisk/`** with `stripPrefix` makes the browser request those assets from the **cluster root**, so Traefik returns HTML (often 404) instead of JS → console shows `Uncaught SyntaxError: Unexpected token '<'`.

**Recommended (same idea as AI Office / AgentScope):** use Service **`openderisk`** **NodePort `30112`**

- `http://<VSO_IP>:30112/`

Set **`DERISK_WEB_URL`** in secret **`openderisk-env`** to that URL and restart the deployment.

## Path ingress (later)

When OpenDeRisk / Next can be built or configured with a **base path** (e.g. `assetPrefix` / `basePath`), you can re-apply:

```bash
./apply-ingress.sh
```

Manifests: `middlewares.yaml`, `ingressroute-domain.yaml`, `ingressroute-ip.yaml` (routes `https://<VSO_DOMAIN>/openderisk/` and `https://<VSO_IP>/openderisk/`).

## Prerequisites

- Traefik installed (`vishanti_cloud_deploy/ingress/install-ingress.sh`).
- Namespace `vishanti-sre` and Service `openderisk` deployed.
