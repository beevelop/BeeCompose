"""Submit one error to the disposable CI stack and verify actual Relay processing."""
import json
import time
import uuid
from http.client import HTTPConnection

from confluent_kafka import Consumer
from sentry.runner.settings import configure, discover_configs

_, py, yaml = discover_configs()
configure(None, py, yaml, skip_service_validation=True)

from django.conf import settings
from sentry import options
from sentry.models.projectkey import ProjectKey

assert not settings.SENTRY_RELAY_OPEN_REGISTRATION and not options.get("relay.allow_internal_ip_auth")
assert any(identity["internal"] for identity in settings.SENTRY_RELAY_STATIC_AUTH.values())

# Sentry creates an internal project and DSN during the initial upgrade.
project, key = ProjectKey.objects.values_list("project_id", "public_key").get(project__slug="internal")
event_id = uuid.uuid4().hex
envelope = [
    {"event_id": event_id},
    {"type": "event"},
    {"event_id": event_id, "message": "BeeCompose CI", "timestamp": time.time()},
]
conn = HTTPConnection("relay", 3000, timeout=15)
conn.request(
    "POST",
    f"/api/{project}/envelope/",
    "".join(json.dumps(item) + "\n" for item in envelope),
    {
        "Content-Type": "application/x-sentry-envelope",
        "X-Sentry-Auth": f"Sentry sentry_key={key}, sentry_version=7",
    },
)
response = conn.getresponse()
assert response.status == 200 and json.load(response)["id"] == event_id, response.status
conn.close()

# Proxy mode acknowledges envelopes but never produces to the local ingest topic.
# Use an independent consumer group so the application keeps its own offsets.
consumer = Consumer({
    "bootstrap.servers": "kafka:9092",
    "group.id": f"beecompose-{event_id}",
    "auto.offset.reset": "earliest",
    "enable.auto.commit": False,
})
try:
    consumer.subscribe(["ingest-events"])
    deadline = time.monotonic() + 90
    while time.monotonic() < deadline:
        record = consumer.poll(1)
        if record and not record.error() and event_id.encode() in (record.value() or b""):
            print("Relay delivered the test error to ingest-events")
            break
    else:
        raise TimeoutError("Relay accepted the envelope but it never reached ingest-events")
finally:
    consumer.close()
