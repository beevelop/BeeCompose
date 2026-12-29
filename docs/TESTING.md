# Testing BeeCompose

Use a clean checkout, Docker Compose with JSON output, Bash, jq and DCLint
3.1.0. Use Node 24.15 or newer in the 24.x line for the release tools.

## Without starting services

```bash
./scripts/publish-dry-run.sh metabase
./scripts/validate-all-oci.sh
./.github/scripts/extract-images.sh --json
./.github/scripts/check-service-coverage.sh
./.github/scripts/test-bc-cli.sh
dclint services -r -c .dclintrc.yaml
actionlint
npm ci --ignore-scripts
npm test
```

The same validator runs locally and before publication. It renders defaults,
the example file and all profiles. It also runs `docker compose --dry-run
publish --with-env` to catch errors when the publisher parses the original
YAML before variable expansion. It checks tagged images, restart and
logging policies, host bindings and volume portability. Only a read-only
Docker socket bind is accepted. These checks do not pull images or publish
artifacts. Avoid exporting real deployment variables in the testing shell.
Shell variables can override an explicit env file.

To check a published tag, run `./scripts/test-oci.sh metabase latest`.
Add `--compare` after the tag to compare service names, images, environment,
labels, health checks, dependencies, commands and ports with the checkout.
This requires network access to GHCR.

## Runtime verification

Hosted jobs retry image downloads up to twice within a shared five-minute
budget. Database initialization, migrations, health probes and application
checks still run once. A persistent pull error fails the job.

Use a disposable Docker host. Never point tests at a deployed stack. Fixed
container names, explicit volumes, ports and networks can collide across
Compose projects. Set up the prerequisites in the service README first.

```bash
cd services/metabase
cp .env.example .env.test
# Replace example credentials and set a test domain.
docker network inspect traefik_default >/dev/null || docker network create traefik_default
docker compose --env-file .env.test up -d --wait --wait-timeout 300
docker compose --env-file .env.test ps --all
docker compose --env-file .env.test exec -T metabase curl -fsS http://localhost:3000/api/health
docker compose --env-file .env.test down
```

Check the actual domain and TLS through Traefik separately. Verify persistence
by restarting and reading test data. Follow the service's setup procedure for
migrations, OAuth, mail, licenses and first-user creation. Back up
databases and encryption keys before testing an upgrade. Never publish logs or
rendered configs containing secrets.

The GitHub runner initializes fresh Redash and Sentry databases, then waits
up to eight minutes for Compose readiness. It checks every container again
after 15 seconds. Services without a probe must be running.

The Sentry job sends one synthetic error to Relay and checks for its event
ID on the local Kafka ingest topic using a separate consumer group. Run
this check only on a disposable stack. It creates a real test event. Confirm
that an event appears in the intended project separately after deployment.
Hosted checks do not cover public DNS, external sign-in, long-running
workloads or recovery.

Services marked
`.ci-skip` run an offline image version check instead of starting the stack.
Claude Code and cloudflared need credentials and
exposed Traefik needs ACME credentials. The results distinguish binary checks
from startup tests. Nexus uses a Docker-managed data volume and participates
in the normal startup matrix.
See [CI and publishing](../.github/CI-CD.md) for triggers and scope.
