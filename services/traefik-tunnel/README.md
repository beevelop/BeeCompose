# Traefik Tunnel

Traefik listens for HTTP from [cloudflared](../cloudflared/) on the shared
Docker network. Cloudflare terminates public TLS. The proxy publishes no host
ports. Deploy it from GitHub Container Registry with Compose or `bc`.

**Require public HTTPS on port 443 before publishing or upgrading.**
Enable [Always Use HTTPS](https://developers.cloudflare.com/ssl/edge-certificates/additional-options/always-use-https/)
at Cloudflare or enforce an equivalent redirect for each tunnel hostname.
Keep the internal origin at `http://traefik:80`. Traefik sets
`X-Forwarded-Proto: https` and `X-Forwarded-Port: 443` for applications and
removes the incoming `Forwarded` header. Keep the Docker network private.

## Upgrading to Traefik 3.8

Both modes enable [strict HTTP backend transport checks](https://doc.traefik.io/traefik/v3.8/migrate/v3/#strict-http-servers-transport).
Review custom TLS options before deployment. An invalid transport now puts
its routers in error instead of silently using the default TLS settings.
Recreate the init container and proxy together to regenerate the static
configuration. Use Traefik 3.8.2 or newer with this configuration.

## Quick Start

Use Docker Compose with OCI artifact support. The optional
[`bc` CLI](../../README.md#using-bc-cli-helper-recommended) and manual
commands below read the same private env files. Choose one method.

This stack creates `traefik_default` and listens on `traefik:80` inside
Docker. It shares the default Compose project and container names with
[exposed Traefik](../traefik/). For an existing installation, use the
[migration steps](../cloudflared/README.md#switching-from-exposed-traefik).

### Prepare the dashboard credentials

In a private deployment directory, replace `traefik.example.com` with
your dashboard hostname. Run the following in Bash with `htpasswd`
installed. It prompts for a password and creates a new file without
overwriting an existing regular file. The single quotes in the generated
env file preserve dollar signs in the bcrypt hash.

```bash
(
  set +x
  set -eC
  umask 077
  auth=$(htpasswd -nB admin)
  printf "TRAEFIK_DOMAIN=%s\nTRAEFIK_AUTH='%s'\n" 'traefik.example.com' "$auth" > .env.traefik-tunnel
)
```

### Using bc

```bash
bc traefik-tunnel up --wait --wait-timeout 120
bc traefik-tunnel ps
```

### Using Docker Compose

```bash
docker compose -f oci://ghcr.io/beevelop/traefik-tunnel:latest --env-file .env.traefik-tunnel up -d --pull always --wait --wait-timeout 120
docker compose -f oci://ghcr.io/beevelop/traefik-tunnel:latest --env-file .env.traefik-tunnel ps
```

### Connect Cloudflare

After `traefik-init` exits successfully and `traefik` is healthy, follow the
[cloudflared instructions](../cloudflared/) to create a tunnel, protect
private hostnames with Access, store the token in `.env.cloudflared` and
start the connector. Use HTTP to `traefik:80` and preserve the original
Host header. Only publish the dashboard hostname if you need it.

The proxy and connector publish no host ports. Review host ports on
other application stacks separately.

## Environment Variables

| Variable | Default | Description |
|----------|---------|-------------|
| `COMPOSE_PROJECT_NAME` | `traefik` | Docker Compose project name |
| `TRAEFIK_IMAGE` | `traefik:v3.8.3` | Traefik image reference |
| `TRAEFIK_DOMAIN` | `traefik.example.com` | Domain for dashboard (via tunnel) |
| `TRAEFIK_AUTH` | Replace the placeholder | Full htpasswd entry for dashboard Basic Auth |

## Volumes and logs

The `traefik_config` volume holds the generated static configuration and
the header middleware.
The tunnel proxy writes logs to the container output. Run
`bc traefik-tunnel logs -f` to follow them.

## Service Labels

Keep application routers on `websecure` in both modes. Exposed Traefik
enables TLS at that entrypoint. In tunnel mode the same entrypoint listens
on HTTP port 80. Omit router-level TLS and certificate resolver labels.

```yaml
labels:
  - "traefik.enable=true"
  - "traefik.http.routers.myapp.rule=Host(`app.example.com`)"
  - "traefik.http.routers.myapp.entrypoints=websecure"
  - "traefik.http.services.myapp.loadbalancer.server.port=8080"
  - "traefik.docker.network=traefik_default"
```

## Common operations

Use `bc traefik-tunnel ps` to check the proxy. Use `bc traefik-tunnel update`
to pull and recreate both the proxy and its configuration job. The same
operation with Compose is

```bash
docker compose -f oci://ghcr.io/beevelop/traefik-tunnel:latest --env-file .env.traefik-tunnel up -d --pull always --force-recreate --wait
```

For a full teardown, stop and remove the connector and other attached
containers first. `bc traefik-tunnel down` also tries to remove the shared
network.

## Troubleshooting

### cloudflared can't reach Traefik

Ensure both services are on the same Docker network (`traefik_default`):

```bash
docker network inspect traefik_default
```

### Services not discovered

Ensure services have `traefik.enable=true` label and are connected to `traefik_default` network.

### Dashboard not accessible

1. Add a public hostname in Cloudflare Tunnel for the dashboard domain
2. Visit `https://<your-dashboard-host>/dashboard/` including the trailing slash.
3. Verify Access permissions and the single-quoted htpasswd entry in the env file.

## Links

- [Traefik Documentation](https://doc.traefik.io/traefik/)
- [Cloudflare Tunnel Docs](https://developers.cloudflare.com/cloudflare-one/networks/connectors/cloudflare-tunnel/)
- [traefik (exposed mode)](../traefik/)
