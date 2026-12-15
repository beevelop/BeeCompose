#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

check() {
  local actual
  actual=$(jq -n \
    'def container($name; $status):
      {Config:{Labels:{"com.docker.compose.service":$name}},
       State:{Status:$status,ExitCode:0},RestartCount:0};
    [container("app";"running"), container("init";"exited")] | '"$1" |
    jq --argjson expected '{"app":"unless-stopped","init":"no"}' -f container-status.jq)
  [[ $actual == "$2" ]] || { echo "Unexpected result for $1" >&2; exit 1; }
}

check '.' true
check '.[0].State.Health.Status = "healthy"' true
check '.[0].State.Health.Status = "starting"' false
check '.[0].State.Health.Status = "unhealthy"' false
check '.[0].RestartCount = 1' false
check '.[0].State.Status = "exited"' false
check '.[1].State.ExitCode = 1' false
check 'del(.[0])' false
check '[]' false
check '. + [container("app";"restarting")]' false
check '. + [container("other";"running")]' false
