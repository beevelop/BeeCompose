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
# No live credentials, public DNS or pre-existing PKI on hosted runners.
if [[ -f $dir/.ci-skip ]]; then
  case $service in
    claude-code) binary=claude ;;
    cloudflared|openvpn|traefik) binary=$service ;;
    *) echo "Define an offline check for $service" >&2; exit 1 ;;
  esac
  arg=--version
  if [[ $service == traefik ]]; then arg=version; fi
  image=$("${compose[@]}" config --format json | jq -er --arg name "$service" '.services[$name].image')
  timeout 300 docker pull --quiet "$image"
  result=0
  output=$(timeout 90 docker run --rm --network none --entrypoint "$binary" "$image" "$arg") || result=$?
  printf '%s\n' "$output"
  # OpenVPN 2.4 prints the version successfully but returns 1 for --version.
  if [[ $service == openvpn && $result == 1 && $output == "OpenVPN "* ]]; then exit 0; fi
  [[ $result == 0 && -n $output ]]
  exit 0
fi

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
expected=$(jq '.services | map_values(.restart)' <<< "$model")
docker inspect "${containers[@]}" |
  jq -e --argjson expected "$expected" -f .github/scripts/container-status.jq
