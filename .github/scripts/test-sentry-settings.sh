#!/usr/bin/env bash
# Run the pinned Sentry loader with read-only fixtures and no backing services.
set -euo pipefail
compose=("$@")
model=$("${compose[@]}" config --format json)

# Dependabot tracks both Kafka roles as one dependency and needs a single default.
if ! jq -e '.services.kafka.image == .services["kafka-init"].image' <<< "$model" >/dev/null; then
  echo "Kafka broker and initialization image defaults must match" >&2
  exit 1
fi

# KRaft UUIDs encode 16 bytes as 22 unpadded base64url characters.
# The final character must have zero padding bits for a canonical round trip.
if ! jq -e '.services.kafka.environment.CLUSTER_ID | test("^[A-Za-z0-9_-]{21}[AQgw]$")' <<< "$model" >/dev/null; then
  echo "Use a canonical KRaft cluster ID for fresh installations" >&2
  exit 1
fi

fixtures=$(mktemp -d)
trap 'rm -rf "$fixtures"' EXIT
mkdir "$fixtures"/{python,yaml,both}
echo 'EMAIL_HOST = "legacy.example.org"' > "$fixtures/python/sentry.conf.py"
echo 'mail.host: smtp.example.org' > "$fixtures/yaml/config.yml"
cp "$fixtures/python/sentry.conf.py" "$fixtures/yaml/config.yml" "$fixtures/both/"
chmod -R a+rX "$fixtures"

check() {
  timeout 90 "${compose[@]}" run --rm --no-deps -T \
    -v "$fixtures/$1:/etc/sentry:ro" -e "COMPOSE_PROFILES=$2" \
    web python3 - "$3" "$4" <<'PY'
import sys
from sentry.runner.settings import configure_settings, discover_configs

_, py, yaml = discover_configs()
configure_settings(None, py, yaml)
from django.conf import settings
from sentry.runner.initializer import bootstrap_options

bootstrap_options(settings, yaml)
assert settings.EMAIL_HOST == sys.argv[1]
assert settings.SENTRY_SELF_HOSTED_ERRORS_ONLY == (sys.argv[2] == "errors-only")
assert settings.KAFKA_CLUSTERS["default"]["bootstrap.servers"] == "kafka:9092"
PY
}

check python errors-only legacy.example.org errors-only
check yaml feature-complete smtp.example.org full
check both errors-only,feature-complete smtp.example.org full
