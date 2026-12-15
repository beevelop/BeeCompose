#!/usr/bin/env bash
# Resolve image names with Compose, including optional profiles and CI skips.
set -euo pipefail
cd "$(dirname "$0")/../.."
{
  for file in services/*/docker-compose.yml; do
    dir=${file%/*}
    docker compose -f "$file" --env-file "$dir/.env.example" --profile '*' config --images |
      jq -R --arg service "${dir##*/}" '{service: $service, image: .}'
  done
} | jq -s '
  group_by(.image) | map({image: .[0].image, services: (map(.service) | unique)}) |
  {images: ., total: length}
' | case "${1:-}" in
  --json) cat ;;
  --csv) jq -r '["image","services"], (.images[] | [.image, (.services | join("|"))]) | @csv' ;;
  *) jq -r '.images[] | "\(.image)  \(.services | join(", "))"' ;;
esac
