# Registry

> **OCI Artifact** - Deploy directly from GitHub Container Registry

A private Docker registry for storing and distributing container images within your infrastructure.

## What is an OCI Artifact?

This is a **Docker Compose OCI artifact**, not a traditional Docker image. It contains a complete docker-compose.yml configuration that you can deploy directly using Docker 25.0+.

## Configuration notes

Before first start, create a user in the named volume. The following
command prompts for a password and appends the user without truncating the
file. Adjust the volume prefix if you change the project name.

```bash
docker run --rm -it -v registry_auth:/auth httpd:2.4-alpine sh -ec 'touch /auth/htpasswd && htpasswd -B /auth/htpasswd myuser'
```

Set `REGISTRY_STORAGE_DELETE_ENABLED=false` to disable API deletion.

## Quick Start

### Using bc CLI (Recommended)

```bash
# 1. Create environment file
cat > .env.registry << 'EOF'
COMPOSE_PROJECT_NAME=registry
SERVICE_DOMAIN=registry.example.com
REGISTRY_IMAGE=registry:3.1.5
EOF

# 2. Deploy
bc registry up

# 3. Check status
bc registry ps
```

> **Note:** Install the bc CLI with: `curl -fsSL https://raw.githubusercontent.com/beevelop/beecompose/main/scripts/install.sh | sudo bash`

### Manual Deployment

```bash
# 1. Create environment file
cat > .env.registry << 'EOF'
COMPOSE_PROJECT_NAME=registry
SERVICE_DOMAIN=registry.example.com
REGISTRY_IMAGE=registry:3.1.5
EOF

# 2. Deploy from GHCR
docker compose -f oci://ghcr.io/beevelop/registry:latest --env-file .env.registry up -d --pull always

# 3. Check status
docker compose -f oci://ghcr.io/beevelop/registry:latest --env-file .env.registry ps
```

## Prerequisites

- Docker 25.0+ (required for OCI artifact support)
- Docker Compose v2.34.0+
- Traefik reverse proxy (see [traefik](../traefik/))

## Architecture

| Container | Image | Purpose |
|-----------|-------|---------|
| registry | registry:3.1.5 | Docker Registry v2 API server |

## Environment Variables

### Required

| Variable | Description | Example |
|----------|-------------|---------|
| `SERVICE_DOMAIN` | Domain for the registry | `registry.example.com` |

### Optional

| Variable | Description | Default |
|----------|-------------|---------|
| `COMPOSE_PROJECT_NAME` | Docker Compose project name | `registry` |
| `REGISTRY_IMAGE` | Registry image reference | `registry:3.1.5` |

## Volumes

| Volume | Purpose |
|--------|---------|
| `registry_data` | Container image layers and manifests |
| `registry_auth` | htpasswd authentication file |

## Upgrading to Distribution 3.1.5

The bundled filesystem storage, single htpasswd provider and loopback
health probe need no extra configuration. If you have custom overrides,
[review the 3.1.5 upgrade notes](https://github.com/distribution/distribution/releases/tag/v3.1.5).
Configure only one authentication provider and point webhooks at their final
URLs because redirects are no longer followed. If you previously ran garbage
collection with a Redis descriptor cache, clear only the registry's blob
descriptor cache before resuming service. Leave other Redis data intact.

## Post-Deployment

### Manage authentication

Use bcrypt hashes. The registry loads the file on startup, so restart it
after editing. The health probe uses a loopback-only debug endpoint. The
public `/v2/` endpoint should return HTTP 401 without credentials.

### Test the Registry

```bash
# Login to the registry
docker login registry.example.com -u myuser

# Tag and push an image
docker tag alpine:latest registry.example.com/alpine:latest
docker push registry.example.com/alpine:latest

# Pull the image
docker pull registry.example.com/alpine:latest
```

## Common Operations

### Using bc CLI

```bash
bc registry logs -f     # View logs
bc registry restart     # Restart
bc registry down        # Stop
bc registry update      # Pull and recreate
```

### Using docker compose directly

```bash
# Define alias for convenience
alias dc="docker compose -f oci://ghcr.io/beevelop/registry:latest --env-file .env.registry"

# View logs
dc logs -f

# Restart
dc restart

# Stop
dc down

# Update
dc pull && dc up -d
```

### Garbage Collection

Remove unreferenced blobs to reclaim disk space:

```bash
docker exec -it registry bin/registry garbage-collect /etc/docker/registry/config.yml
```

## Troubleshooting

### Authentication Failed

Ensure the htpasswd file exists and has correct permissions:

```bash
docker exec -it registry cat /auth/htpasswd
```

### Push Denied / Unauthorized

Verify you're logged in and the user exists in htpasswd:

```bash
docker login registry.example.com
```

### Container not healthy

Check logs with `dc logs registry` and ensure all required environment variables are set.

## Links

- [Official Documentation](https://docs.docker.com/registry/)
- [Docker Hub](https://hub.docker.com/_/registry)
- [GitHub](https://github.com/distribution/distribution)
