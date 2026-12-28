# Traceway

[Traceway](https://github.com/tracewayapp/traceway) collects OpenTelemetry traces,
metrics and logs and serves the dashboard and API from one hostname. This is
a single-host deployment for sustained ingest. Start with **4 vCPUs, 8 GB RAM
and SSD storage**. Allow more space for merges, backups and high-cardinality data.
See [hardware sizing](https://docs.tracewayapp.com/server/hardware-requirements).

The [minimal server](https://docs.tracewayapp.com/server/minimal) lets PostgreSQL
and ClickHouse start, upgrade and back up independently. The bundled image
manages both databases inside one container. SQLite and DuckDB are lighter
alternatives for smaller installations. These builds use different storage
engines and cannot be interchanged by changing a tag.

## Upgrade notes

Follow the [PostgreSQL major upgrade guide](../../docs/POSTGRES_UPGRADE.md)
before switching an existing database to PostgreSQL 19.
Back up ClickHouse independently. [ClickHouse 26.9](https://github.com/ClickHouse/ClickHouse/blob/master/docs/changelogs/v26.9.1.1629-stable.md)
changes default compression and removes experimental window views. Review
custom views and check CPU, disk use and ingestion latency after upgrading.
Send a test OTLP event and verify it appears in the expected project.

## Prepare a private environment file

Start [Traefik](../traefik/README.md) or [Traefik Tunnel](../traefik-tunnel/README.md)
and point your DNS record at it. In exposed mode, Traefik terminates TLS on
`websecure` (port 443). In tunnel mode, Cloudflare terminates TLS and
`cloudflared` sends plain HTTP to Traefik's `websecure` entrypoint on port 80.
Keep that hop on a trusted network.

In both modes, Traefik forwards HTTP to Traceway on port 8082. Only the
application joins `traefik_default`. This stack publishes no host ports.
Database connections stay on an internal Docker network without TLS.

```sh
cd services/traceway
umask 077
cp .env.example .env.traceway
openssl rand -hex 32  # Repeat separately for each secret
htpasswd -nBC 12 owner  # From apache2-utils, prompts for the owner password
```

Edit `.env.traceway`. Protect this file, backups, Docker access and rendered
Compose output. The example deliberately leaves credentials blank.

| Variable | What to set |
| --- | --- |
| `SERVICE_DOMAIN` | Hostname without a scheme, port or path. It sets both the Traefik rule and the public HTTPS URL for links, OAuth and SDK setup. |
| `TRUSTED_PROXIES` | Comma-separated IPs or CIDRs of the actual proxy hops. Include Traefik. Empty trusts loopback only, so clients share the proxy's rate limit. Avoid `*` and shared network ranges containing untrusted containers. |
| `POSTGRES_PASSWORD`, `CLICKHOUSE_PASSWORD` | Two distinct random hex strings. Both databases use the user `traceway`. |
| `JWT_SECRET` | Separate random signing key, at least 32 characters. Keep stable across restarts. Rotation invalidates sessions. |
| `TRACEWAY_OWNER_EMAIL` | Enter your address as written, for example `TRACEWAY_OWNER_EMAIL=o'connor@example.com`. |
| `TRACEWAY_OWNER_HASH` | Use the complete bcrypt hash after `owner:` from htpasswd. Enclose the hash in single quotes in the env file to preserve every `$`. |
| `TRACEWAY_ORGANIZATION`, `TRACEWAY_PROJECT` | First organization and OpenTelemetry project names. Use letters, numbers, spaces, underscores or hyphens. The timezone defaults to UTC. |
| `TRACEWAY_PROJECT_TOKEN` | A fourth independent random hex string for OTLP clients. Supplying it prevents Traceway from generating a token and printing it in the startup log. |

Find Traefik's current address with
`docker inspect -f '{{(index .NetworkSettings.Networks "traefik_default").IPAddress}}' traefik`.
Check it again whenever Traefik is recreated. If its address changes, replace
the old address in `TRUSTED_PROXIES` in `.env.traceway`, keeping any other
trusted hops. Rerun the startup command below to recreate Traceway with the
new setting. Until then, Traceway ignores forwarded IPs from the new address
and logs a warning.

## Start and verify

From the checkout, including before publication:

```sh
docker compose --env-file .env.traceway up -d --wait --wait-timeout 300
docker compose --env-file .env.traceway ps
```

After publication, run either the [bc CLI](../../README.md) or Compose
from the directory containing `.env.traceway`:

```sh
bc traceway up
bc traceway ps
bc traceway logs -f
```

```sh
docker compose -f oci://ghcr.io/beevelop/traceway:latest --env-file .env.traceway up -d --wait --wait-timeout 300
```

On an empty database, Traceway runs migrations and [seeds the owner and
project](https://docs.tracewayapp.com/server/preconfigure) before accepting
HTTP requests. Sign in at `https://traceway.example.com` using your hostname
and the password you entered into htpasswd. Registration should already be
closed. Once verified, clear the owner hash and project token from the
deployment file and recreate the app. Keep the token in your client secret
store. Traceway skips bootstrap once any organization or user exists.
Subsequent edits to the bootstrap settings cannot reset credentials.

Check the dashboard and send a test log. Set `TOKEN` in your shell to the
project token and replace the example hostname.

```sh
URL=https://traceway.example.com
curl -fsS "$URL/health"
curl -fsS "$URL/api/otel/v1/logs" \
  -H "Authorization: Bearer ${TOKEN:?Set the project token}" \
  -H 'Content-Type: application/json' -d @- <<JSON
{"resourceLogs":[{"scopeLogs":[{"logRecords":[{
  "timeUnixNano":"$(date +%s)000000000",
  "body":{"stringValue":"BeeCompose test"}
}]}]}]}
JSON
```

Look for **BeeCompose test** in the project's Logs view. Configure OTLP/HTTP
exporters with `OTEL_EXPORTER_OTLP_ENDPOINT=https://traceway.example.com/api/otel`
and `OTEL_EXPORTER_OTLP_HEADERS=Authorization=Bearer%20<project-token>`.
Use this HTTP endpoint for logs, traces and metrics. The stack has no gRPC listener.

## Operating choices

| Setting | Default and trade-off |
| --- | --- |
| `HEALTH_DEEP_TOKEN` | Empty disables operator diagnostics. Set a separate random bearer token to monitor `/api/health/deep` for ClickHouse connectivity, rejected requests and insert failures. Public `/health` only checks the HTTP process. |
| `CH_ASYNC_INSERT` | `1` batches small writes in ClickHouse to reduce part counts. Traceway waits for the flush before acknowledging. Set `0` for synchronous inserts if latency matters more. |
| `INGEST_MAX_CONCURRENT` | Eight concurrent ingest requests. Lower for memory pressure, raise only after checking CPU, memory and 503 responses. Decoding can use several times the payload size. |
| `REPORT_MAX_BODY_MB` | 64 MiB after decompression for SDK reports and profiles. Oversized SDK reports can return 200 with `X-Traceway-Discarded`. This is not a general OTLP limit. |
| `SESSION_RECORDING_RETENTION_DAYS` | 30 for local recordings. Zero disables cleanup. ClickHouse table TTLs are independent. |
| `SMTP_ENABLED` | `false` logs messages locally, potentially including sensitive links. Set `true` with `SMTP_HOST`, `SMTP_PORT` (587), `SMTP_FROM` and relay credentials `SMTP_USERNAME` / `SMTP_PASSWORD`. Use a STARTTLS relay and test an invitation. |
| [OIDC](https://docs.tracewayapp.com/server/sso) | Set `OIDC_DISCOVERY_URL`, `OIDC_CLIENT_ID`, `OIDC_CLIENT_SECRET`, optional `OIDC_DISPLAY_NAME` and an independent `OAUTH_SESSION_SECRET` (otherwise JWT key). Register `https://<host>/api/auth/callback/oidc`. Automatic user creation stays off. Verify the owner's matching email before setting `DISABLE_PASSWORD_LOGIN=true`. Revert it and recreate to recover password access. |
| [Blob storage](https://docs.tracewayapp.com/server/storage) | `STORAGE_TYPE=local` uses `/app/storage`. For `s3`, supply `S3_BUCKET`, `S3_REGION` and, for static credentials, both `S3_ACCESS_KEY` and `S3_SECRET_KEY`. A custom `S3_ENDPOINT` enables path-style access. Migrate existing objects first and configure bucket lifecycle rules for recordings. |

The minimal image supports HTTP monitors. Browser execution needs a separate
[runner](https://docs.tracewayapp.com/server/runner). Private notification
and monitor targets remain blocked by default. For provider-specific SSO,
Twilio, remote runners, self-monitoring or advanced admission and cache tuning,
consult the [server configuration](https://github.com/tracewayapp/traceway/blob/backend/v2.2.1/backend/app/config/config.go)
and add the desired settings to `services.traceway.environment` in a Compose
override. Only variables mapped in this stack pass through from the env file.

## Backups and upgrades

Keep `COMPOSE_PROJECT_NAME` stable. Pause senders and stop Traceway before
taking coordinated backups. Save the environment file securely alongside:

- PostgreSQL database `traceway` (`postgres_data`) for identity, projects and settings.
- ClickHouse database `default` (`clickhouse_data`) for telemetry. Use native
  backups or snapshot the stopped database. Monitor disk use and inspect
  `SHOW CREATE TABLE` for per-table TTLs. The seven-day limits in the Compose
  config apply to ClickHouse diagnostic logs only.
- The `storage` volume or private S3 bucket for source maps, recordings and other blobs.

Restore all three together with the original keys and image versions on an
isolated host. Verify login and historical data before reconnecting senders.
Changing `POSTGRES_PASSWORD` in the file alone cannot rotate an initialized role.

The image overrides are `TRACEWAY_IMAGE`, `POSTGRES_IMAGE` and
`CLICKHOUSE_IMAGE`. Use complete references such as `postgres:17-alpine`. Review migrations and
database upgrade paths before changing them. After backing up, use
`bc traceway update` or pull and rerun your Compose startup command.
Migrations run at startup. Roll back using the matching pre-upgrade backups.
