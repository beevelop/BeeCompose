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
if [[ $service != traefik && $service != traefik-tunnel ]]; then
  docker network create traefik_default
fi
model=$("${compose[@]}" config --format json)
timeout 300 "${compose[@]}" pull --quiet
timeout 240 "${compose[@]}" up -d --quiet-pull
sleep 15
"${compose[@]}" ps --all
# Include stopped containers. Only declared one-shot jobs may exit cleanly.
ids=$("${compose[@]}" ps --all -q)
[[ -n $ids ]]
mapfile -t containers <<< "$ids"
docker inspect "${containers[@]}" | jq -e --argjson expected "$(jq '.services | map_values(.restart)' <<< "$model")" '
  map({key: .Config.Labels["com.docker.compose.service"],
       value: {state: .State.Status, exit: .State.ExitCode,
               health: (.State.Health.Status // "none"), restarts: .RestartCount}})
  | from_entries
  | . as $actual
  | (keys == ($expected | keys)) and all($expected | keys[];
      . as $key | $actual[$key] |
      if $expected[$key] == "no" then .state == "exited" and .exit == 0
      else .state == "running" and .health != "unhealthy" and .restarts == 0 end)'
