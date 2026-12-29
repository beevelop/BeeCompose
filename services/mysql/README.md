# MySQL

> **OCI Artifact** - Deploy directly from GitHub Container Registry

MySQL is a widely-used open-source relational database management system. This stack provides a production-ready MySQL 26.10 instance with UTF-8 support and health checks.

## What is an OCI Artifact?

This is a **Docker Compose OCI artifact**, not a traditional Docker image. It contains a complete docker-compose.yml configuration that you can deploy directly using Docker 25.0+.

## Configuration notes

**Existing MySQL 8.4 volumes** require a staged upgrade through 9.7 LTS.
Set `MYSQL_IMAGE=mysql:8.4` until you complete the
[MySQL migration checks](../../docs/MYSQL_UPGRADE.md).

The host mapping defaults to `127.0.0.1:3306`. Set `MYSQL_BIND_ADDRESS` and `MYSQL_PORT` to change it. Use a private interface and restrict inbound traffic. Changing the root password in the env file only affects an empty data directory.

## Quick Start

**New installations only.** Keep the existing private file and database
credentials on upgrades. In a private directory, use Bash and OpenSSL to
create `.env.mysql`. This refuses to overwrite an existing regular file.

```bash
(
  set +x
  set -eC
  umask 077
  mysql_root_password=$(openssl rand -hex 32)
  cat > .env.mysql <<EOF
COMPOSE_PROJECT_NAME=mysql
MYSQL_ROOT_PASSWORD=$mysql_root_password
EOF
)
```

Keep the loopback binding unless you need remote access. Back up the file and choose one method.

### Using bc CLI

```bash
bc mysql up
bc mysql ps
```

### Manual Deployment

```bash
docker compose -f oci://ghcr.io/beevelop/mysql:latest --env-file .env.mysql up -d --pull always
docker compose -f oci://ghcr.io/beevelop/mysql:latest --env-file .env.mysql ps
```

## Prerequisites

- Docker 25.0+ (required for OCI artifact support)
- Docker Compose v2.34.0+

## Architecture

| Container | Image | Purpose |
|-----------|-------|---------|
| mysql | mysql:26.10 | MySQL database server |

## Environment Variables

### Required

| Variable | Description | Example |
|----------|-------------|---------|
| `MYSQL_ROOT_PASSWORD` | Root user password | Generate with `openssl rand -hex 32` |

### Optional

| Variable | Description | Default |
|----------|-------------|---------|
| `COMPOSE_PROJECT_NAME` | Docker Compose project name | `mysql` |
| `MYSQL_IMAGE` | MySQL image reference | `mysql:26.10` |

## Volumes

| Volume | Purpose |
|--------|---------|
| `mysql_data` | MySQL database files (`/var/lib/mysql`) |
| `mysql_config` | Custom MySQL configuration (`/etc/mysql/conf.d`) |

## Ports

| Port | Protocol | Purpose |
|------|----------|---------|
| 3306 | TCP | MySQL server |

## Post-Deployment

### Connect to MySQL

```bash
# Using mysql client
mysql -h localhost -P 3306 -u root -p

# Or via docker exec
docker exec -it mysql mysql -u root -p
```

### Create a Database and User

```sql
CREATE DATABASE myapp;
CREATE USER 'myuser'@'%' IDENTIFIED BY 'mypassword';
GRANT ALL PRIVILEGES ON myapp.* TO 'myuser'@'%';
FLUSH PRIVILEGES;
```

### Custom Configuration

Place custom `.cnf` files in the `mysql_config` volume to customize MySQL settings.

## Common Operations

### Using bc CLI

```bash
bc mysql logs -f     # View logs
bc mysql restart     # Restart
bc mysql down        # Stop
bc mysql update      # Pull and recreate
```

### Using docker compose directly

```bash
# Define alias for convenience
alias dc="docker compose -f oci://ghcr.io/beevelop/mysql:latest --env-file .env.mysql"

# View logs
dc logs -f

# Restart
dc restart

# Stop
dc down

# Update
dc pull && dc up -d
```

## Backup and restore

Use the [MySQL backup procedure](../../docs/BACKUP.md#mysql) to dump an
application database with an interactive password prompt. Save accounts,
grants and the `mysql_config` volume separately. Test the restore on an
isolated server with a fresh volume before changing the original database.

## Troubleshooting

### Connection refused
Ensure the container is running and healthy. MySQL may take up to 30 seconds to initialize on first start.

### Authentication errors
Verify `MYSQL_ROOT_PASSWORD` matches what was set during initial deployment. The password is only set on first container creation.

### Container not healthy
Check logs with `dc logs mysql` and ensure all required environment variables are set.

## Links

- [Official Documentation](https://dev.mysql.com/doc/)
- [Docker Hub](https://hub.docker.com/_/mysql)
- [GitHub](https://github.com/mysql/mysql-server)
