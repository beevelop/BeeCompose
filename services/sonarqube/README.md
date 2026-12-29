# SonarQube

> **OCI Artifact** - Deploy directly from GitHub Container Registry

Continuous code quality inspection platform for detecting bugs, vulnerabilities, and code smells across 30+ programming languages.

## What is an OCI Artifact?

This is a **Docker Compose OCI artifact**, not a traditional Docker image. It contains a complete docker-compose.yml configuration that you can deploy directly using Docker 25.0+.

## Check the active database before upgrading

The stack now passes `SONAR_JDBC_*` to SonarQube. Older configurations used
`SONARQUBE_JDBC_*`, which can leave the application on embedded H2 even
with a healthy PostgreSQL container. **Back up both volumes before updating.**
Check the database type under Administration → System and inspect the startup
logs for the JDBC URL. Check PostgreSQL for application tables with
`docker exec sonarqube-db psql -U sonar -d sonar -c '\dt'` using your actual
credentials.

If you used H2, switching to PostgreSQL starts a separate instance. It does
not import H2 data. Keep the previous stack and volumes until you have a
tested migration or reanalysis plan. If already using PostgreSQL, keep the
same login, password and database. Review the [PostgreSQL upgrade guide](../../docs/POSTGRES_UPGRADE.md)
before changing major versions. Verify existing projects and permissions
before reopening access. An application awaiting a schema migration reports
unhealthy until an administrator completes the upgrade at `/setup`.
Traefik can omit unhealthy containers. For maintenance, forward the internal
port 9000 over a private connection and visit the setup path directly.

## Quick Start

**New installations only.** Keep the existing private file and database
credentials on upgrades. In a private directory, use Bash and OpenSSL to
create `.env.sonarqube`. This refuses to overwrite an existing regular file.

```bash
(
  set +x
  set -eC
  umask 077
  db_pass=$(openssl rand -hex 32)
  cat > .env.sonarqube <<EOF
COMPOSE_PROJECT_NAME=sonarqube
SERVICE_DOMAIN=sonarqube.example.com
DB_PASS=$db_pass
EOF
)
```

Set `SERVICE_DOMAIN` to your hostname. Restrict access until you finish the
initial account setup. Check the host limits below before starting. Back up the file and choose one method.

### Using bc CLI

```bash
bc sonarqube up
bc sonarqube ps
```

### Manual Deployment

```bash
docker compose -f oci://ghcr.io/beevelop/sonarqube:latest --env-file .env.sonarqube up -d --pull always
docker compose -f oci://ghcr.io/beevelop/sonarqube:latest --env-file .env.sonarqube ps
```

## Prerequisites

- Docker 25.0+ (required for OCI artifact support)
- Docker Compose v2.34.0+
- Traefik reverse proxy (see [traefik](../traefik/))
- Minimum 4GB RAM
- System configuration:
  ```bash
  # Minimum values. Keep higher existing limits.
  vm.max_map_count=524288
  fs.file-max=131072
  ```

## Dependencies

This service includes all required backing stores:

| Dependency | Container | Purpose |
|------------|-----------|---------|
| PostgreSQL | sonarqube-db | Analysis data storage |

The application and PostgreSQL use the same `DB_USER` and `DB_PASS` values.

See [Service Dependency Graph](../../docs/DEPENDENCIES.md) for details.

## Architecture

| Container | Image | Purpose |
|-----------|-------|---------|
| sonarqube | sonarqube:26.12.0.136340-community | SonarQube analysis server |
| sonarqube-db | postgres | PostgreSQL database |

## Environment Variables

### Required

| Variable | Description | Example |
|----------|-------------|---------|
| `SERVICE_DOMAIN` | Domain for SonarQube | `sonarqube.example.com` |
| `DB_PASS` | PostgreSQL password shared with SonarQube | Generate with `openssl rand -hex 32` |

### Optional

| Variable | Description | Default |
|----------|-------------|---------|
| `COMPOSE_PROJECT_NAME` | Docker Compose project name | `sonarqube` |
| `SONARQUBE_IMAGE` | SonarQube image reference | `sonarqube:26.12.0.136340-community` |
| `POSTGRES_IMAGE` | PostgreSQL image reference | See `docker-compose.yml` |
| `DB_NAME` | PostgreSQL database | `sonar` |
| `DB_USER` | PostgreSQL user | `sonar` |

### Internal (Pre-configured)

| Variable | Value | Purpose |
|----------|-------|---------|
| `SONAR_JDBC_URL` | `jdbc:postgresql://database:5432/sonar` | Database connection |
| `SONAR_JDBC_USERNAME` | `sonar` | Database user |
| `SONAR_JDBC_PASSWORD` | From `DB_PASS` | Database password |

## Volumes

| Volume | Purpose |
|--------|---------|
| `postgres_data` | PostgreSQL database files |
| `sonarqube_data` | Search indexes and possible legacy H2 data |
| `sonarqube_extensions` | Plugins and custom rules |
| `sonarqube_logs` | Application logs |

## Post-Deployment

### Initial Login

1. Navigate to `https://sonarqube.example.com`
2. Login with default credentials:
   - Username: `admin`
   - Password: `admin`
3. **Change the password immediately** when prompted

### Generate Project Token

1. Go to User > My Account > Security
2. Generate a new token for scanner authentication
3. Save the token securely

### Analyze Your First Project

Using SonarScanner CLI:

```bash
sonar-scanner \
  -Dsonar.projectKey=my-project \
  -Dsonar.sources=. \
  -Dsonar.host.url=https://sonarqube.example.com \
  -Dsonar.token=your-token-here
```

Using Maven:

```bash
mvn sonar:sonar \
  -Dsonar.host.url=https://sonarqube.example.com \
  -Dsonar.token=your-token-here
```

### Install Plugins

1. Go to Administration > Marketplace
2. Search for plugins (e.g., "Python", "TypeScript")
3. Install and restart SonarQube

## Common Operations

### Using bc CLI

```bash
bc sonarqube logs -f       # View logs
bc sonarqube logs -f sonarqube  # View specific service logs
bc sonarqube restart       # Restart
bc sonarqube down          # Stop
bc sonarqube update        # Pull and recreate
```

### Using docker compose directly

```bash
# Define alias for convenience
alias dc="docker compose -f oci://ghcr.io/beevelop/sonarqube:latest --env-file .env.sonarqube"

# View logs
dc logs -f

# View specific service logs
dc logs -f sonarqube
dc logs -f database

# Restart
dc restart

# Stop
dc down

# Update
dc pull && dc up -d
```

### Backup Database

```bash
docker exec sonarqube-db pg_dump -U sonar sonar > sonarqube-backup.sql
```

### Restore Database

```bash
cat sonarqube-backup.sql | docker exec -i sonarqube-db psql -U sonar sonar
```

## Troubleshooting

### Elasticsearch Bootstrap Error

If SonarQube fails to start with Elasticsearch errors:

```bash
# Check current value
sysctl vm.max_map_count

# Set required value
sudo sysctl -w vm.max_map_count=524288

# Make persistent
echo "vm.max_map_count=524288" | sudo tee -a /etc/sysctl.conf
```

### Out of Memory

SonarQube requires significant memory. Ensure the host has at least 4GB RAM available. Check memory usage:

```bash
docker stats sonarqube
```

### Slow Startup

SonarQube has a long startup time (up to 2 minutes). The healthcheck is configured with `start_period: 120s` to accommodate this.

### Database Connection Failed

Verify PostgreSQL is running and healthy:

```bash
docker exec sonarqube-db pg_isready -U sonar
```

### Container not healthy

Check logs with `dc logs sonarqube` and ensure all required environment variables are set.

## Links

- [Official Documentation](https://docs.sonarqube.org/)
- [Docker Hub](https://hub.docker.com/_/sonarqube)
- [GitHub](https://github.com/SonarSource/sonarqube)
- [Supported Languages](https://docs.sonarqube.org/latest/analysis/languages/overview/)
