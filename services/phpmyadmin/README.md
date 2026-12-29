# phpMyAdmin

> **OCI Artifact** - Deploy directly from GitHub Container Registry

phpMyAdmin is a free, open-source web-based database administration tool for MySQL and MariaDB. This stack provides a production-ready instance with Traefik integration and support for connecting to any MySQL/MariaDB server.

## What is an OCI Artifact?

This is a **Docker Compose OCI artifact**, not a traditional Docker image. It contains a complete docker-compose.yml configuration that you can deploy directly using Docker 25.0+.

## Configuration notes

Keep this administration interface behind a VPN or Traefik access controls. By default, `PMA_ARBITRARY=1` lets users enter any database server reachable from the container. To restrict logins to one trusted server, set `PMA_ARBITRARY=0`, `PMA_HOST` and `PMA_PORT`.

The default image now comes from LinuxServer. Remove any `PMA_IMAGE` override from your deployment to use it. Traefik still connects to port 80. The stack stores no database data and regenerates its local configuration on container recreation. Sign in again after switching images. If you added your own configuration mounts, review [LinuxServer's `/config` layout](https://docs.linuxserver.io/images/docker-phpmyadmin/) before upgrading.

## Quick Start

### Using bc CLI (Recommended)

```bash
# 1. Create environment file
cat > .env.phpmyadmin << 'EOF'
COMPOSE_PROJECT_NAME=phpmyadmin
SERVICE_DOMAIN=pma.example.com
EOF

# 2. Deploy
bc phpmyadmin up

# 3. Check status
bc phpmyadmin ps
```

> **Note:** Install the bc CLI with: `curl -fsSL https://raw.githubusercontent.com/beevelop/beecompose/main/scripts/install.sh | sudo bash`

### Manual Deployment

```bash
# 1. Create environment file
cat > .env.phpmyadmin << 'EOF'
COMPOSE_PROJECT_NAME=phpmyadmin
SERVICE_DOMAIN=pma.example.com
EOF

# 2. Deploy from GHCR
docker compose -f oci://ghcr.io/beevelop/phpmyadmin:latest --env-file .env.phpmyadmin up -d --pull always

# 3. Check status
docker compose -f oci://ghcr.io/beevelop/phpmyadmin:latest --env-file .env.phpmyadmin ps
```

## Prerequisites

- Docker 25.0+ (required for OCI artifact support)
- Docker Compose v2.34.0+
- Traefik reverse proxy (see [traefik](../traefik/))
- MySQL or MariaDB server to manage

## Architecture

| Container | Image | Purpose |
|-----------|-------|---------|
| phpmyadmin | linuxserver/phpmyadmin:5.2.3 | Web-based MySQL administration |

## Environment Variables

### Required

| Variable | Description | Example |
|----------|-------------|---------|
| `SERVICE_DOMAIN` | Domain for Traefik routing | `pma.example.com` |

### Optional

| Variable | Description | Default |
|----------|-------------|---------|
| `COMPOSE_PROJECT_NAME` | Docker Compose project name | `phpmyadmin` |
| `PMA_IMAGE` | phpMyAdmin image reference | `linuxserver/phpmyadmin:5.2.3` |
| `PMA_ARBITRARY` | Allow users to enter a server at login | `1` |
| `PMA_HOST` | Database hostname for fixed-server mode | `db` |
| `PMA_PORT` | Database port for fixed-server mode | `3306` |
| `UPLOAD_LIMIT` | PHP upload and POST size limits | `64M` |

Compose sets `PMA_ABSOLUTE_URI` to `https://${SERVICE_DOMAIN}` so phpMyAdmin generates HTTPS links behind Traefik.

## Post-Deployment

### Connecting to a Database

1. Navigate to `https://pma.example.com`
2. If the server field appears, enter the MySQL hostname (e.g., `mysql`, `db.example.com`, or IP address)
3. Enter your MySQL username and password
4. Click "Go" to connect

### Connecting to Docker MySQL Containers

If your MySQL container is on the same Docker network:
- Use the container name as the server (e.g., `mysql`)
- Ensure both containers share a network (add phpMyAdmin to your MySQL network)

### Network Configuration

To connect to MySQL containers in other stacks, add the target network:

```yaml
# Add to your docker-compose override
services:
  phpmyadmin:
    networks:
      - traefik
      - mysql

networks:
  mysql:
    external: true
    name: mysql_mysql
```

## Common Operations

### Using bc CLI

```bash
bc phpmyadmin logs -f     # View logs
bc phpmyadmin restart     # Restart
bc phpmyadmin down        # Stop
bc phpmyadmin update      # Pull and recreate
```

### Using docker compose directly

```bash
# Define alias for convenience
alias dc="docker compose -f oci://ghcr.io/beevelop/phpmyadmin:latest --env-file .env.phpmyadmin"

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

### Cannot connect to MySQL server
- Verify MySQL server is running and accessible
- Check if phpMyAdmin can reach the MySQL network
- For external servers, ensure firewalls allow the connection

### Login page redirects or shows errors
Verify `PMA_ABSOLUTE_URI` matches your actual domain with HTTPS.

### Session issues behind proxy
Ensure Traefik is correctly forwarding headers. The `PMA_ABSOLUTE_URI` setting helps resolve proxy-related issues.

### Container not healthy
Check logs with `dc logs phpmyadmin` and ensure all required environment variables are set.

## Links

- [Official Documentation](https://www.phpmyadmin.net/docs/)
- [Docker Hub](https://hub.docker.com/r/linuxserver/phpmyadmin)
- [GitHub](https://github.com/phpmyadmin/phpmyadmin)
