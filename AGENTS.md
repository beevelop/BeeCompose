# Working on BeeCompose

BeeCompose distributes independent Docker Compose stacks from `services/<name>/`
through GHCR. Read the affected stack's README and Compose file together.

## Working agreement

Use normal development tools, edit code and workflows, run tests, and create
branches, commits and pull requests as needed for the requested work. Routine
validation needs no separate approval. Preserve existing local edits.

Use disposable resources for startup tests. Several stacks declare fixed
container names, named volumes, public ports or the Docker socket. A different
project name alone cannot isolate them. Clean up only resources you created.
Confirm before changing live deployments, removing user data or publishing a
release unless the user already requested that action.

## Stack conventions

- Keep image defaults in `docker-compose.yml`, with overrides such as
  `${POSTGRES_IMAGE:-postgres:17-alpine}`. Dependabot skips tag-only
  variables. Prefer stable version tags. Explain
  rolling tags and review upstream migration notes before changing data stores.
- Use a project `name`, named volumes, explicit port bindings, bounded JSON
  logs and `restart: unless-stopped` for daemons. One-shot jobs use `"no"`.
- Check health probes inside the actual image. Use `service_healthy` for
  dependencies with reliable readiness checks. Escape runtime variables with
  `$$` when a shell inside the container should expand them.
- Route public HTTP services through `traefik_default` and `websecure`.
  The entrypoint handles TLS. Keep data stores on private networks.
- Put examples in `.env.example`. Keep actual credentials and keys out of Git.
  Treat files referenced by `env_file` as part of the published artifact.
- Document both `bc` and manual Compose usage. For new stacks update the root
  README, `docs/DEPENDENCIES.md`, `scripts/bc` list and `.github/dependabot.yml`. Explain any runtime
  exclusion in a service-local `.ci-skip` file and add an offline check in
  `.github/scripts/test-service.sh`.

## Verification

Run the checks relevant to the change from the repository root.

```bash
./scripts/publish-dry-run.sh metabase
./scripts/validate-all-oci.sh
./.github/scripts/check-service-coverage.sh
./.github/scripts/test-bc-cli.sh
dclint services -r -c .dclintrc.yaml
actionlint
npm ci --ignore-scripts
npm test
```

See [testing](docs/TESTING.md) and [CI](.github/CI-CD.md) for what each check
covers. Report runtime tests separately from configuration renders. Use
Conventional Commits for PR titles and explain any migration steps.
