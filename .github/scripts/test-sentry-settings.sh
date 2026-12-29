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

# Other projects also advertise "web" on the shared Traefik network.
# Keep login and the application API on web. Only ingest traffic goes to Relay.
if ! jq -e '
  .services.web.labels as $web | .services.relay.labels as $relay |
  $web["traefik.http.routers.sentry.rule"] as $host |
  ($host | test("^Host[(]`[^`]+`[)]$")) and
  ($web["traefik.http.routers.sentry.service"] == "sentry-web") and
  ($web["traefik.http.services.sentry-web.loadbalancer.server.port"] == "9000") and
  ($relay["traefik.http.routers.sentry-relay.rule"] ==
    ($host + " && PathRegexp(`^/api/(store|[1-9][0-9]*|0/relays)/`)")) and
  ($relay["traefik.http.routers.sentry-relay.service"] == "sentry-relay") and
  ($relay["traefik.http.services.sentry-relay.loadbalancer.server.port"] == "3000") and
  (all((.services.web, .services.relay); (.networks | has("sentry") and has("traefik")))) and
  (.services.web.networks.sentry.aliases | index("sentry-web-internal") != null) and
  any(.services.relay.configs[]; .source == "relay-config" and .target == "/work/.relay/config.yml")
' <<< "$model" >/dev/null; then
  echo "Sentry web and Relay must use separate routes and a private upstream" >&2
  exit 1
fi
relay_config=$(jq -er '.configs["relay-config"].content' <<< "$model")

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
    web python3 - "$3" "$4" "$relay_config" <<'PY'
import sys
from sentry.runner.settings import configure_settings, discover_configs
from yaml import safe_load

_, py, yaml = discover_configs()
configure_settings(None, py, yaml)
from django.conf import settings
from django.http import HttpRequest
from sentry.runner.initializer import apply_legacy_settings, bootstrap_options

bootstrap_options(settings, yaml)
# The fixture mount replaces the image's secret key loader.
settings.SENTRY_OPTIONS["system.secret-key"] = "fixture-only"
apply_legacy_settings(settings)
assert settings.EMAIL_HOST == sys.argv[1]
assert settings.SENTRY_SELF_HOSTED_ERRORS_ONLY == (sys.argv[2] == "errors-only")
assert settings.KAFKA_CLUSTERS["default"]["bootstrap.servers"] == "kafka:9092"

host = "sentry-web-internal:9000"
relay = safe_load(sys.argv[3])
assert relay["relay"]["upstream"] == f"http://{host}/"
assert relay["relay"]["mode"] == "managed" and relay["processing"]["enabled"] is True
request = HttpRequest()
for name in (host, "sentry.example.com"):
    request.META["HTTP_HOST"] = name
    assert request.get_host() == name
request.META["HTTP_X_FORWARDED_PROTO"] = "https"
assert request.is_secure() and settings.SESSION_COOKIE_SECURE and settings.CSRF_COOKIE_SECURE
PY
}

check python errors-only legacy.example.org errors-only
check yaml feature-complete smtp.example.org full
check both errors-only,feature-complete smtp.example.org full
