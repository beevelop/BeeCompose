#!/usr/bin/env bash
# Resolve a published OCI artifact with the corresponding example environment.
set -euo pipefail
cd "$(dirname "$0")/.."
service=${1:?Usage: test-oci.sh SERVICE [VERSION] [--compare]}
version=${2:-latest}
[[ $service =~ ^[a-z0-9][a-z0-9-]*$ && $version =~ ^[a-zA-Z0-9_][a-zA-Z0-9_.-]{0,127}$ ]]
dir=services/$service
artifact="oci://ghcr.io/beevelop/$service:$version"
args=(--env-file "$dir/.env.example" --profile '*')
if [[ ${3:-} != --compare ]]; then
  exec docker compose -f "$artifact" "${args[@]}" config --images
fi

# Compare the effective deployment settings without printing credentials.
# Generated paths and project names can differ between a checkout and OCI.
model() {
  docker compose -f "$1" "${args[@]}" config --format json |
    jq -ceS '.services | map_values({image,environment,labels,healthcheck,depends_on,command,ports})'
}
local_model=$(model "$dir/docker-compose.yml")
published_model=$(model "$artifact")
if [[ "$local_model" != "$published_model" ]]; then
  echo "Published settings differ for $service:$version" >&2
  exit 1
fi
echo "Verified $service:$version"
