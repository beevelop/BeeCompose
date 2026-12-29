#!/usr/bin/env bash
# Smoke test on a fresh GitHub-hosted runner. Stacks have fixed container,
# volume and network names, so a project name alone cannot isolate a host.
set -euo pipefail
cd "$(dirname "$0")/../.."
service=${1:?Usage: test-service.sh SERVICE}
[[ $service =~ ^[a-z0-9][a-z0-9-]*$ && -f services/$service/docker-compose.yml ]]
if [[ ${GITHUB_ACTIONS:-} != true || ${RUNNER_ENVIRONMENT:-} != github-hosted ]]; then
  echo "Requires a disposable GitHub-hosted runner. Use scripts/validate-all-oci.sh locally." >&2
  exit 1
fi

# Registry connections occasionally reset mid-layer. Retry only the download
# and keep the original five-minute budget across all attempts.
pull_images() {
  local deadline=$((SECONDS + 300)) attempt remaining status
  for attempt in 1 2 3; do
    remaining=$((deadline - SECONDS))
    if (( remaining <= 0 )); then return 124; fi
    if timeout "$remaining" "$@"; then
      return 0
    else
      status=$?
    fi
    if (( attempt == 3 || SECONDS + 5 >= deadline )); then return "$status"; fi
    echo "Image pull attempt $attempt failed ($status). Retrying in 5 seconds." >&2
    sleep 5
  done
}

dir=services/$service
compose=(docker compose -p "test-$service-$GITHUB_RUN_ID" -f "$dir/docker-compose.yml" --env-file "$dir/.env.example")
# No live credentials or public DNS on hosted runners.
if [[ -f $dir/.ci-skip ]]; then
  case $service in
    claude-code) binary=claude ;;
    cloudflared|traefik) binary=$service ;;
    *) echo "Define an offline check for $service" >&2; exit 1 ;;
  esac
  arg=--version
  if [[ $service == traefik ]]; then arg=version; fi
  image=$("${compose[@]}" config --format json | jq -er --arg name "$service" '.services[$name].image')
  pull_images docker pull --quiet "$image"
  output=$(timeout 90 docker run --rm --network none --entrypoint "$binary" "$image" "$arg")
  [[ -n $output ]]
  printf '%s\n' "$output"
  exit 0
fi

if [[ $service != traefik && $service != traefik-tunnel ]]; then
  docker network create traefik_default
fi
if [[ $service == silo ]]; then
  SILO_ROOT_PASSWORD=$(openssl rand -hex 32)
  export SILO_ROOT_PASSWORD
fi
if [[ $service == traceway ]]; then
  # The template deliberately has no usable credentials. The bcrypt fixture
  # below is for Swordfish on this disposable runner only.
  for name in POSTGRES_PASSWORD CLICKHOUSE_PASSWORD JWT_SECRET TRACEWAY_PROJECT_TOKEN; do
    value=$(openssl rand -hex 32)
    export "$name=$value"
  done
  # Exercise a valid address that would break a single-quoted YAML scalar.
  export TRACEWAY_OWNER_EMAIL="o'connor@example.com"
  # shellcheck disable=SC2016 # Literal bcrypt delimiters.
  export TRACEWAY_OWNER_HASH='$2y$12$EXAMPLEHASHFORTESTONLOv/7KJOeXwr9GP7E/goW8k4.NCjRdOi2'
fi
model=$("${compose[@]}" config --format json)
pull_images "${compose[@]}" pull --quiet

# Initialize empty databases only on this disposable CI runner.
case $service in
  redash)
    timeout 180 "${compose[@]}" run --rm server create_db
    ;;
  sentry)
    bash .github/scripts/test-sentry-settings.sh "${compose[@]}"
    timeout 300 "${compose[@]}" run --rm snuba-api bootstrap --force
    timeout 420 "${compose[@]}" run --rm web upgrade --noinput --create-kafka-topics
    ;;
esac

# Wait for Docker's probes and then check again after a short stability window.
if ! timeout 540 "${compose[@]}" up -d --quiet-pull --wait --wait-timeout 480; then
  "${compose[@]}" ps --all
  ids=$("${compose[@]}" ps --all -q)
  if [[ -n $ids ]]; then
    mapfile -t containers <<< "$ids"
    docker inspect "${containers[@]}" | jq -c '
      .[] | select(.State.Health.Status != "healthy") |
      {name: .Name, status: .State.Status, restarts: .RestartCount,
       health: .State.Health.Status, probe: .State.Health.Log[-1].Output[-400:]}'
  fi
  # Only example data on hosted runners. Limit logs to startup failures.
  for id in "${containers[@]}"; do
    if docker inspect "$id" | jq -e '.[0] | .RestartCount > 0 or .State.Health.Status == "unhealthy"' >/dev/null; then
      docker logs --tail 120 "$id" 2>&1 |
        grep -Ei 'error|exception|fatal|invalid|failed|denied|missing|aborted' |
        grep -Eiv 'password|secret|token|key|://[^/ ]+@' | cut -c1-300 | tail -15 || true
    fi
  done
  exit 1
fi
sleep 15
"${compose[@]}" ps --all
# Include stopped containers. Only declared one-shot jobs may exit cleanly.
ids=$("${compose[@]}" ps --all -q)
[[ -n $ids ]]
mapfile -t containers <<< "$ids"
expected=$(jq '.services | map_values(.restart)' <<< "$model")
docker inspect "${containers[@]}" |
  jq -e --argjson expected "$expected" -f .github/scripts/container-status.jq

if [[ $service == traefik-tunnel ]]; then
  bash .github/scripts/test-traefik-tunnel.sh "${compose[@]}"
fi

if [[ $service == traceway ]]; then
  # Exercise the seeded account and verify an OTLP write reached ClickHouse.
  http=("${compose[@]}" exec -T traceway wget -Y off -qO- --header "Content-Type: application/json")
  login=$(jq -cn --arg email "$TRACEWAY_OWNER_EMAIL" '{email: $email, password: "Swordfish"}')
  "${http[@]}" --post-data="$login" http://127.0.0.1:8082/api/login |
    jq -e --arg email "$TRACEWAY_OWNER_EMAIL" '
      .user.email == $email and .organizations[0].role == "owner" and (.projects | length == 1)'
  payload='{"resourceLogs":[{"scopeLogs":[{"logRecords":[{"timeUnixNano":"'$(date +%s%N)'","body":{"stringValue":"beecompose-ci"}}]}]}]}'
  "${http[@]}" --header "Authorization: Bearer $TRACEWAY_PROJECT_TOKEN" --post-data="$payload" \
    http://127.0.0.1:8082/api/otel/v1/logs
  count=$("${compose[@]}" exec -T clickhouse clickhouse-client --user traceway \
    --query "SELECT count() FROM log_records WHERE body = 'beecompose-ci'")
  [[ $count == 1 ]]
fi

if [[ $service == sonarqube ]]; then
  # The HTTP status can be UP even if the application silently selected H2.
  tables=$("${compose[@]}" exec -T database sh -ec \
    'psql -XAt -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB" -c "SELECT count(*) FROM pg_catalog.pg_tables WHERE schemaname = current_schema()"')
  [[ $tables -gt 0 ]] || { echo "SonarQube did not initialize PostgreSQL" >&2; exit 1; }
fi

if [[ $service == sentry ]]; then
  timeout 150 "${compose[@]}" exec -T web python3 - < .github/scripts/test-sentry-ingest.py
fi
