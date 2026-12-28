# Traefik

> **OCI Artifact** - Deploy directly from GitHub Container Registry

Cloud-native reverse proxy and load balancer with automatic HTTPS via Let's Encrypt and CloudFlare DNS-01 challenge.

**For Cloudflare Tunnel deployments, use [traefik-tunnel](../traefik-tunnel/) instead.**

## Upgrading to Traefik 3.8

Both modes enable [strict HTTP backend transport checks](https://doc.traefik.io/traefik/v3.8/migrate/v3/#strict-http-servers-transport).
Review custom TLS options before deployment. An invalid transport now puts
its routers in error instead of silently using the default TLS settings.
Recreate the init container and proxy together to regenerate the static
configuration. Use Traefik 3.8.2 or newer with this configuration.

## Quick Start

### Using bc CLI (Recommended)

```bash
# 1. Create environment file
cat > .env.traefik << 'EOF'
COMPOSE_PROJECT_NAME=traefik
TRAEFIK_DOMAIN=traefik.example.com
TRAEFIK_EMAIL=admin@example.com
TRAEFIK_AUTH='admin:$apr1$your_hashed_password'
CF_DNS_API_TOKEN=your_zone_scoped_token
EOF

# 2. Deploy
bc traefik up

# 3. Check status
bc traefik ps
```

> **Note:** Install the bc CLI with: `curl -fsSL https://raw.githubusercontent.com/beevelop/beecompose/main/scripts/install.sh | sudo bash`

### Manual Deployment

```bash
# 1. Create environment file
cat > .env.traefik << 'EOF'
COMPOSE_PROJECT_NAME=traefik
TRAEFIK_DOMAIN=traefik.example.com
TRAEFIK_EMAIL=admin@example.com
TRAEFIK_AUTH='admin:$apr1$your_hashed_password'
CF_DNS_API_TOKEN=your_zone_scoped_token
EOF

# 2. Deploy from GHCR
docker compose -f oci://ghcr.io/beevelop/traefik:latest --env-file .env.traefik up -d --pull always

# 3. Check status
docker compose -f oci://ghcr.io/beevelop/traefik:latest --env-file .env.traefik ps
```

## Prerequisites

- Docker 25.0+ (required for OCI artifact support)
- Docker Compose v2.24+
- CloudFlare account with API access for DNS-01 challenge
- Domain with DNS managed by CloudFlare

## Architecture

| Container | Image | Purpose |
|-----------|-------|---------|
| traefik | traefik:v3.8.3 | Reverse proxy and load balancer |
| traefik-init | alpine:3.25 | Configuration generator (runs once) |

## Environment Variables

### Cloudflare credentials

Prefer `CF_DNS_API_TOKEN` scoped to DNS edit and zone read for the served
zones. Set `TRAEFIK_EMAIL` for ACME notices. Existing global-key deployments
can use `CLOUDFLARE_EMAIL` and `CLOUDFLARE_API_KEY` instead.

### Optional

| Variable | Default | Description |
|----------|---------|-------------|
| `COMPOSE_PROJECT_NAME` | `traefik` | Docker Compose project name |
| `TRAEFIK_IMAGE` | `traefik:v3.8.3` | Traefik image reference |
| `TRAEFIK_DOMAIN` | `traefik.example.com` | Domain for Traefik dashboard |
| `TRAEFIK_EMAIL` | Uses `CLOUDFLARE_EMAIL` | Email for Let's Encrypt notifications |
| `TRAEFIK_AUTH` | `admin:$$apr1$$changeme` | Basic auth for dashboard (htpasswd format) |

### Port Configuration

| Variable | Default | Description |
|----------|---------|-------------|
| `TRAEFIK_HTTP_PORT` | `80` | HTTP port |
| `TRAEFIK_HTTPS_PORT` | `443` | HTTPS port |
| `TRAEFIK_DASHBOARD_BIND` | `127.0.0.1` | Dashboard host interface |
| `TRAEFIK_DASHBOARD_PORT` | `8080` | Dashboard port |

### Generating Dashboard Credentials

Run `htpasswd -nB admin` and paste the full output between single quotes in
the private env file, for example `TRAEFIK_AUTH='admin:...'`. Single quotes
keep dollar signs literal.

## Volumes

| Volume | Purpose |
|--------|---------|
| `traefik_config` | Traefik configuration files |
| `traefik_acme_data` | Let's Encrypt certificates |
| `traefik_logs_data` | Access and error logs |

## Ports

| Port | Purpose |
|------|---------|
| 80 | HTTP (redirects to HTTPS) |
| 443 | HTTPS |
| 8080 | Traefik dashboard |

## Common Operations

### Using bc CLI

```bash
bc traefik logs -f     # View logs
bc traefik restart     # Restart
bc traefik down        # Stop
bc traefik update      # Pull and recreate
```

### Using docker compose directly

```bash
# Define alias for convenience
alias dc="docker compose -f oci://ghcr.io/beevelop/traefik:latest --env-file .env.traefik"

# View logs
dc logs -f

# Restart
dc restart

# Stop
dc down

# Update
dc pull && dc up -d
```

## Troubleshooting

### Certificate not issuing

Check CloudFlare API credentials and ensure the domain's DNS is managed by CloudFlare:
```bash
dc logs traefik | grep -i acme
```

### Dashboard 401 Unauthorized

Verify the htpasswd value is single-quoted in the env file.

### Services not discovered

Ensure services have `traefik.enable=true` label and are connected to `traefik_default` network.

## Cloudflare Tunnel

For deployments behind Cloudflare Tunnel (no public port exposure), use [traefik-tunnel](../traefik-tunnel/) instead:

```bash
docker compose -f oci://ghcr.io/beevelop/traefik-tunnel:latest --env-file .env.traefik up -d
```

## Links

- [Official Documentation](https://doc.traefik.io/traefik/)
- [Docker Hub](https://hub.docker.com/_/traefik)
- [GitHub](https://github.com/traefik/traefik)
