# OpenDeRisk web server for Kubernetes (binds 0.0.0.0:7777 via config / quickstart).
# Build: docker build -f deploy/vishanti-sre/Dockerfile -t openderisk:vishanti-sre .
FROM ghcr.io/astral-sh/uv:python3.11-bookworm-slim

WORKDIR /app

ENV UV_COMPILE_BYTECODE=1 \
    UV_LINK_MODE=copy \
    PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    HOME=/data

COPY pyproject.toml uv.lock ./
COPY packages ./packages

RUN apt-get update && apt-get install -y --no-install-recommends \
    build-essential \
    curl \
    git \
    && rm -rf /var/lib/apt/lists/*

RUN uv sync --all-packages --frozen --no-dev

ENV PATH="/app/.venv/bin:${PATH}"

# App expects repo assets (configs, pilot templates, web static paths).
COPY . /app

RUN mkdir -p /data/logs /data/files /data/sandbox-work /data/skills /data/.derisk

EXPOSE 7777

# Config baked at /app/deploy/vishanti-sre/derisk-k8s.toml; can override with args.
ENTRYPOINT ["derisk", "quickstart", "-c", "deploy/vishanti-sre/derisk-k8s.toml", "-h", "0.0.0.0", "-p", "7777"]
