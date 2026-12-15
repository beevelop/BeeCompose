#!/usr/bin/env bash
# Resolve a published OCI artifact with the corresponding example environment.
set -euo pipefail
cd "$(dirname "$0")/.."
service=${1:?Usage: test-oci.sh SERVICE [VERSION]}
version=${2:-latest}
[[ $service =~ ^[a-z0-9][a-z0-9-]*$ && $version =~ ^[a-zA-Z0-9_][a-zA-Z0-9_.-]{0,127}$ ]]
docker compose -f "oci://ghcr.io/beevelop/$service:$version" \
  --env-file "services/$service/.env.example" --profile '*' config --images
