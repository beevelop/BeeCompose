#!/usr/bin/env bash
# Run after the tunnel proxy is healthy. Exercise Docker discovery without Cloudflare.
set -euo pipefail
compose=("$@")
model=$("${compose[@]}" config --format json)
network=$(jq -er '.networks.default.name' <<< "$model")
alpine=$(jq -er '.services["traefik-init"].image' <<< "$model")

# Reuse the init image to echo request headers on the private Docker network.
backend=$(docker run --rm -d --read-only --network "$network" \
  --label traefik.enable=true \
  --label 'traefik.http.routers.probe.rule=Host(`probe.invalid`)' \
  --label traefik.http.routers.probe.entrypoints=websecure \
  --label traefik.http.services.probe.loadbalancer.server.port=8080 \
  "$alpine" nc -lk -p 8080 -e sh -ec '
    printf "HTTP/1.1 200 OK\r\nConnection: close\r\n\r\n"
    cr=$(printf "\r")
    while read -r line && [ "$line" != "$cr" ]; do echo "${line%$cr}"; done
  ')
trap 'docker rm -f "$backend" >/dev/null' EXIT

# Allow time for Docker discovery. Only the original Host should be trusted.
for _ in {1..20}; do
  if headers=$("${compose[@]}" exec -T traefik wget -Y off -T 2 -t 1 -qO- \
    --header='Host: probe.invalid' --header='Forwarded: proto=http' \
    --header='X-Forwarded-Host: other.invalid' --header='X-Forwarded-For: 192.0.2.1' \
    --header='X-Forwarded-Proto: http' --header='X-Forwarded-Port: 8081' \
    http://127.0.0.1/); then
    for expected in 'X-Forwarded-Proto: https' 'X-Forwarded-Port: 443' 'X-Forwarded-Host: probe.invalid'; do
      if ! grep -Fixq "$expected" <<< "$headers"; then
        echo "Test backend did not receive $expected" >&2
        exit 1
      fi
    done
    if grep -Eiq '^Forwarded:|192\.0\.2\.1|other\.invalid' <<< "$headers"; then
      echo "Tunnel proxy preserved untrusted forwarding headers" >&2
      exit 1
    fi
    echo "Tunnel proxy reported public HTTPS and discarded untrusted forwarding headers"
    exit 0
  fi
  sleep 1
done
echo "Tunnel proxy did not route to the test backend" >&2
exit 1
