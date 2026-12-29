# Deploying BeeCompose

Start with the [service catalog](../README.md#select-a-service-to-deploy).
Each stack has its own environment settings, storage and initialization steps.
For an existing deployment, read the [upgrade notes](../README.md#upgrade-notes)
before pulling a new definition or generating credentials.

## Prerequisites

Use Docker Engine 25 or newer and Docker Compose 2.34.0 or newer for the
commands below. The `bc` CLI uses Compose's OCI support and `up --yes`.
Check both the server and the Compose plugin.

```bash
docker version --format '{{.Server.Version}}'
docker compose version
```

## First-time setup

Create a private deployment directory. Use a distinct hostname per routed
service. Restrict access during initial account creation.

```bash
mkdir -p "$HOME/beecompose"
cd "$HOME/beecompose"
umask 077
```

For [stacks using Traefik](DEPENDENCIES.md), choose **one** proxy.

- [Exposed Traefik](../services/traefik/) publishes ports 80 and 443 by
  default. Configure DNS, a scoped Cloudflare token and dashboard credentials.
  The dashboard listens on loopback by default.
- [Traefik Tunnel](../services/traefik-tunnel/) publishes no host ports.
  Start it before [cloudflared](../services/cloudflared/). Configure
  Cloudflare Access for private hostnames and point tunnel routes to
  `http://traefik:80`.

The proxy creates `traefik_default`. Other stacks consume it as an external
network. If it is missing, check the selected proxy and project first.
Review host ports published by each application independently of the proxy.

## Environment configuration

Use the service's **new installation** instructions to create a private
`.env.<service>` file. For an existing installation, preserve its original
credentials, signing keys, volume names and project name. Store backups
of credentials separately from the server.

- Example values are public. Replace every test password or token.
- A Compose env file contains assignments. Run secret generators in a shell.
  A literal `$(openssl rand -hex 32)` in a file will not generate a password.
- Shell variables can override an explicit env file. Unset conflicting
  exports before deployment. Review [image overrides](IMAGE_OVERRIDES.md)
  when switching revisions.
- Use `config --quiet` or `config --images` for checks. Full configuration
  and logs may contain credentials. Keep them out of tickets and chat.

## Deployment methods

The following alternatives assume you have followed the
[Metabase setup](../services/metabase/) and created `.env.metabase`.
Use the same file and Compose project for subsequent operations.

### Method 1. Deploy from the registry

Inspect the [selected tag](OCI_NAMING.md), then start the stack. For a
production pin, replace `latest` with a tested BeeCompose release.

```bash
metabase_stack() {
  docker compose -f oci://ghcr.io/beevelop/metabase:latest --env-file .env.metabase "$@"
}
metabase_stack config --quiet
metabase_stack config --images
metabase_stack up -d --wait --pull always
metabase_stack ps --all
```

The [optional CLI](../README.md#bc-cli-installation) reads `.env.metabase`
from the current directory. With the same artifact tag, the equivalent
commands are

```bash
bc metabase config --images
bc metabase up --wait
bc metabase ps --all
```

### Method 2. Clone and customize

Use an explicit checkout when you need to modify the stack. From the
deployment directory, select the desired Git revision before starting.

```bash
git clone https://github.com/beevelop/BeeCompose.git
docker compose -f BeeCompose/services/metabase/docker-compose.yml \
  --env-file .env.metabase config --images
docker compose -f BeeCompose/services/metabase/docker-compose.yml \
  --env-file .env.metabase up -d --wait
```

## Multi-service deployments

Use separate project names and private files. For example, `bc metabase ps`
and `bc n8n ps` use `.env.metabase` and `.env.n8n` respectively. Project
names alone cannot isolate stacks with fixed container names or published
ports. Test upgrades on an isolated host. Stop dependent applications before
removing a shared proxy network.

## Override files

Pass the same ordered list of Compose files to every operation. This example
limits Metabase memory using a local `limits.yml`.

```yaml
services:
  metabase:
    deploy:
      resources:
        limits:
          memory: 4G
```

```bash
limited_metabase() {
  docker compose -f BeeCompose/services/metabase/docker-compose.yml -f limits.yml \
    --env-file .env.metabase "$@"
}
limited_metabase config --quiet
limited_metabase up -d --wait
```

## Production checklist

- Check the release tag, [database upgrade path](../README.md#upgrade-notes),
  named volumes and a tested [restore procedure](BACKUP.md).
- Restrict host ports, administrative endpoints and first-run registration.
  Verify DNS, HTTPS and the intended public or private access policy.
- Confirm that one-shot jobs exited successfully and long-running containers
  stay up. Check application login, background jobs, integrations and data
  after a restart. A passing container probe covers only its configured test.
- Back up the private env file with restricted permissions and arrange
  monitoring, log retention and regular restore tests.

## Troubleshooting

| Symptom | Check |
|---|---|
| Missing `traefik_default` | Run `docker network inspect traefik_default` and check the selected proxy stack. |
| Router unavailable | Check the public hostname, proxy network membership and HTTP origin in tunnel mode. Verify DNS and ACME credentials in exposed mode. |
| Missing artifact | Check the service directory and [BeeCompose release tag](OCI_NAMING.md). |
| Occupied port | Check host bindings with `docker ps` and adjust the documented port settings. |
| Unhealthy application | Run `bc metabase ps --all` and inspect `bc metabase logs --tail 100` privately. Substitute the affected service. |
| Data appears missing | Stop writes. Compare the actual mounts with your old project and backup records before starting any migrations. |

For a reproducible issue, include the BeeCompose revision, component versions
and redacted errors in a [GitHub issue](https://github.com/beevelop/BeeCompose/issues).
