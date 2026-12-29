# Shields

> **OCI Artifact** - Deploy directly from GitHub Container Registry

Self-hosted Shields.io badge service for generating dynamic status badges for your projects and documentation.

## What is an OCI Artifact?

This is a **Docker Compose OCI artifact**, not a traditional Docker image. It contains a complete docker-compose.yml configuration that you can deploy directly using Docker 25.0+.

## Quick Start

The [Compose file](docker-compose.yml) supplies both image versions. If you copied an older example, remove the `SHIELDS_IMAGE` and `VARNISH_IMAGE` pins to follow the stack defaults, or update each pin explicitly.

### Using bc CLI (Recommended)

```bash
# 1. Create environment file
cat > .env.shields << 'EOF'
COMPOSE_PROJECT_NAME=shields
SERVICE_DOMAIN=shields.example.com
GH_CLIENT_ID=
GH_CLIENT_SECRET=
EOF

# 2. Deploy
bc shields up

# 3. Check status
bc shields ps
```

> **Note:** Install the bc CLI with: `curl -fsSL https://raw.githubusercontent.com/beevelop/beecompose/main/scripts/install.sh | sudo bash`

### Manual Deployment

```bash
# 1. Create environment file
cat > .env.shields << 'EOF'
COMPOSE_PROJECT_NAME=shields
SERVICE_DOMAIN=shields.example.com
GH_CLIENT_ID=
GH_CLIENT_SECRET=
EOF

# 2. Deploy from GHCR
docker compose -f oci://ghcr.io/beevelop/shields:latest --env-file .env.shields up -d --pull always

# 3. Check status
docker compose -f oci://ghcr.io/beevelop/shields:latest --env-file .env.shields ps
```

## Prerequisites

- Docker 25.0+ (required for OCI artifact support)
- Docker Compose v2.34.0+
- Traefik reverse proxy (see [traefik](../traefik/))
- GitHub OAuth App (optional, for higher API rate limits)

## Architecture

| Container | Image | Purpose |
|-----------|-------|---------|
| shields | `beevelop/shields` | Shields.io badge generator |
| shields-varnish | `beevelop/varnish` | Caching proxy for performance |

## Environment Variables

### Required

| Variable | Description | Example |
|----------|-------------|---------|
| `SERVICE_DOMAIN` | Domain for Shields | `shields.example.com` |

### Optional

| Variable | Description | Default |
|----------|-------------|---------|
| `COMPOSE_PROJECT_NAME` | Docker Compose project name | `shields` |
| `SHIELDS_IMAGE` | Shields image reference | [Compose default](docker-compose.yml) |
| `VARNISH_IMAGE` | Varnish image reference | [Compose default](docker-compose.yml) |
| `GH_CLIENT_ID` | GitHub OAuth App client ID | (empty) |
| `GH_CLIENT_SECRET` | GitHub OAuth App client secret | (empty) |

## Post-Deployment

### Test Badge Generation

The root URL redirects to a local SVG badge over HTTPS. This server provides SVG badges by default. PNG output requires a separate rasterizer.

```bash
curl -IL "https://shields.example.com/"
```

### Configure GitHub OAuth (Recommended)

To increase GitHub API rate limits (from 60 to 5000 requests/hour):

1. Create a GitHub OAuth App:
   - Go to GitHub Settings > Developer settings > OAuth Apps
   - Create new OAuth App
   - Set Homepage URL to `https://shields.example.com`
   - Set Authorization callback URL to `https://shields.example.com/callback`

2. Update your `.env` with the credentials:
   ```bash
   GH_CLIENT_ID=your_client_id
   GH_CLIENT_SECRET=your_client_secret
   ```

3. Restart the stack:
   ```bash
   dc down && dc up -d
   ```

### Example Badges

```markdown
<!-- Static badge -->
![Custom Badge](https://shields.example.com/badge/custom-badge-blue)

<!-- GitHub stars -->
![GitHub Stars](https://shields.example.com/github/stars/user/repo)

<!-- npm version -->
![npm Version](https://shields.example.com/npm/v/package-name)

<!-- Build status -->
![Build](https://shields.example.com/github/actions/workflow/status/user/repo/ci.yml)
```

## Common Operations

### Using bc CLI

```bash
bc shields logs -f     # View logs
bc shields restart     # Restart
bc shields down        # Stop
bc shields update      # Pull and recreate
```

### Using docker compose directly

```bash
# Define alias for convenience
alias dc="docker compose -f oci://ghcr.io/beevelop/shields:latest --env-file .env.shields"

# View logs
dc logs -f

# View Varnish cache stats
docker exec shields-varnish varnishstat

# Restart
dc restart

# Stop
dc down

# Update
dc pull && dc up -d
```

### Clear Varnish Cache

```bash
docker exec shields-varnish varnishadm "ban req.url ~ ."
```

## Troubleshooting

### Badges Not Loading

1. Check if Varnish is healthy:
   ```bash
   dc logs varnish
   ```

2. Test the backend directly (bypassing cache):
   ```bash
   docker exec shields node -e "fetch('http://127.0.0.1/badge/test-ok-green.svg').then(r => { console.log(r.status); process.exit(r.ok ? 0 : 1) })"
   ```

### GitHub API Rate Limited

If you see rate limit errors, configure GitHub OAuth (see above). Verify credentials are set:

```bash
docker exec shields node -e "for (const key of ['GH_CLIENT_ID','GH_CLIENT_SECRET']) console.log(key, process.env[key] ? 'set' : 'missing')"
```

### Slow Badge Generation

[Varnish 7.7.3](https://github.com/beevelop/docker-varnish/releases/tag/v2026.12.1) uses a 128 MB in-memory cache with a one-hour default TTL and grace period. Compose waits for a healthy badge server before starting Varnish and restarts the proxy when it updates the backend. Restarting the proxy clears the cache. The first request for a badge goes to Shields.

### Container not healthy

Check logs with `dc logs shields` and ensure all required environment variables are set.

## Links

- [Official Shields.io](https://shields.io/)
- [Shields.io GitHub](https://github.com/badges/shields)
- [Badge Examples](https://shields.io/badges)
