# Cloudflare Tunnel (cloudflared)

This connector opens an outbound tunnel from Docker to Cloudflare. In the
[Traefik Tunnel](../traefik-tunnel/) setup, Cloudflare terminates public TLS
and `cloudflared` forwards HTTP to `traefik:80` on `traefik_default`. Traefik
uses the original hostname to choose the application.

Neither of these two stacks publishes a host port. **Check other stacks
separately.** For example, GitLab SSH, Confluence Synchrony, Graylog inputs
and the Zabbix server publish their own ports. Restrict those listeners with
appropriate bindings and firewall rules. Cloudflare Access only protects
traffic that passes through it.

## Before deployment

Use Docker Compose with OCI artifact support. Run all commands from a
private directory containing the deployment env files. The optional
[`bc` CLI](../../README.md#using-bc-cli-helper-recommended) reads them by name.

1. In [Cloudflare Zero Trust](https://one.dash.cloudflare.com/), create a
   remotely managed Cloudflared tunnel under **Networks → Connectors**.
   Copy only the tunnel token from the connector setup instructions.
2. For each private hostname, create a self-hosted **Access** application
   before adding a published route. Allow the intended identities and
   require device posture checks where appropriate. A published route
   without an Access policy may be reachable by anyone.
3. Enforce HTTPS on port 443 for each tunnel hostname with Cloudflare’s
   **Always Use HTTPS** or an equivalent redirect. The tunnel proxy reports
   HTTPS to applications even though the connector uses HTTP internally.
4. Start [Traefik Tunnel](../traefik-tunnel/README.md#quick-start) first.
   It creates the external network this connector needs. If you already
   run exposed Traefik, follow the [migration steps](#switching-from-exposed-traefik).

## Store the connector token

Run this in Bash to create a private `.env.cloudflared`. The prompt hides
the pasted token. The command refuses to overwrite an existing regular file.

```bash
(
  set +x
  set -eC
  umask 077
  IFS= read -rsp 'Cloudflare tunnel token: ' token
  printf '\n'
  test -n "$token"
  printf 'CF_TUNNEL_TOKEN=%s\n' "$token" > .env.cloudflared
)
```

| Variable | Purpose | Default |
|---|---|---|
| `CF_TUNNEL_TOKEN` | Credential for this tunnel, passed as `TUNNEL_TOKEN` | Required |
| `COMPOSE_PROJECT_NAME` | Compose project | `cloudflared` |
| `CLOUDFLARED_IMAGE` | Full image reference | [Compose default](docker-compose.yml) |

Treat the token as a secret. Keep it out of Git, logs and shell history.
Use `config --quiet` to validate the configuration without printing credentials.
To rotate the token, update the private file and recreate the connector.

## Start the connector

Use one of these methods after Traefik is running.

### Using bc

```bash
bc cloudflared up --wait --wait-timeout 120
bc cloudflared ps
```

### Using Docker Compose

```bash
cloudflared_stack() {
  docker compose -f oci://ghcr.io/beevelop/cloudflared:latest --env-file .env.cloudflared "$@"
}
cloudflared_stack up -d --pull always --wait --wait-timeout 120
cloudflared_stack ps
```

## Publish and verify an application

Start the target application using its own deployment instructions. In
Cloudflare, add a **Published application route** for its exact hostname.
For a domain managed by Cloudflare, the dashboard can create the DNS record.
Resolve conflicting records before switching traffic.

| Public hostname | Service type | Origin |
|---|---|---|
| Your application's `SERVICE_DOMAIN` | HTTP | `traefik:80` |
| `TRAEFIK_DOMAIN` if you need the protected dashboard | HTTP | `traefik:80` |

Preserve the public Host header. Test the HTTPS URL as an authorized user
and verify that an unauthorized session cannot reach a private application.
A healthy connector confirms tunnel connectivity only. Check the origin,
Access policy and application login separately.

## Operations and troubleshooting

```bash
docker inspect cloudflared --format='{{.State.Health.Status}}'
docker network inspect traefik_default --format='{{range .Containers}}{{println .Name}}{{end}}'
```

- **Unhealthy connector.** Verify token ownership in Cloudflare, check
  outbound connectivity and review `bc cloudflared logs --tail 50` privately.
  The container's readiness probe uses `127.0.0.1:20241` inside the container.
- **Origin unreachable.** Check that `traefik`, `cloudflared` and the target
  application's routed container share `traefik_default`. Ensure the origin
  uses HTTP on port 80 with the tunnel stack.
- **Redirect loop.** Exposed [Traefik](../traefik/) redirects port 80 to
  HTTPS. The HTTP origin above requires the tunnel variant.
- **Access denied.** Review Access audit logs, user identity and device
  posture. Test with an account included in the policy.
- **Update or stop.** Use `bc cloudflared update` or `bc cloudflared down`.
  With the function above, use `cloudflared_stack up -d --pull always --wait`
  or `cloudflared_stack down`.

## Switching from exposed Traefik

The two Traefik definitions share the default project, container names,
configuration volume and Docker network. Plan a maintenance window. Keep
the original env file, pinned artifact, certificates and backups. Match
the existing Compose project name in `.env.traefik-tunnel`.

1. Prepare the tunnel and Access policies. Keep direct access restricted
   during the transition. Start the connector on the existing network.
2. Follow the [Traefik Tunnel setup](../traefik-tunnel/README.md#quick-start)
   and recreate the proxy and its configuration job together with
   `bc traefik-tunnel up --force-recreate --wait`. Keep the shared network
   in place for attached applications.
3. Configure and verify the routes above. Review public DNS and firewall
   rules for any remaining direct routes.

For rollback, restore the original deployment settings, recreate the exposed
stack using its original version and env file, and revert DNS and origin
settings together. Verify HTTPS and access controls before resuming traffic.

## Links

- [Cloudflare Tunnel documentation](https://developers.cloudflare.com/cloudflare-one/networks/connectors/cloudflare-tunnel/)
- [Cloudflare Access applications](https://developers.cloudflare.com/cloudflare-one/access-controls/applications/)
- [Cloudflared container](https://hub.docker.com/r/cloudflare/cloudflared)
