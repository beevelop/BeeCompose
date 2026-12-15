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
  timeout 300 docker pull --quiet "$image"
  output=$(timeout 90 docker run --rm --network none --entrypoint "$binary" "$image" "$arg")
  [[ -n $output ]]
  printf '%s\n' "$output"
  exit 0
fi

if [[ $service != traefik && $service != traefik-tunnel ]]; then
  docker network create traefik_default
fi
model=$("${compose[@]}" config --format json)
timeout 300 "${compose[@]}" pull --quiet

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
