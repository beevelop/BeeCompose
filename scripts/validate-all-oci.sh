#!/usr/bin/env bash
# Render each stack in isolation without pulling images or starting containers.
set -euo pipefail
cd "$(dirname "$0")/.."
stacks=(services/*/)
if (( $# )); then
  [[ $# == 1 && $1 =~ ^[a-z0-9][a-z0-9-]*$ ]] || exit 2
  stacks=("services/$1/")
fi

validate() {
  local dir=$1
  local compose=(docker compose -f "${dir}docker-compose.yml")
  [[ -s ${dir}README.md && -f ${dir}.env.example ]] || return 1
  # The publisher needs a valid model even without a deployment env file.
  "${compose[@]}" --env-file /dev/null config --quiet || return 1
  # Publishing parses the unexpanded YAML and can reject a valid rendered model.
  local output
  if ! output=$("${compose[@]}" --env-file /dev/null --dry-run publish --with-env -y 127.0.0.1/stack:check 2>&1); then
    printf '%s\n' "$output" >&2
    return 1
  fi
  compose+=(--env-file "${dir}.env.example")
  "${compose[@]}" config --quiet || return 1
  # Dependabot skips repo:${TAG:-version}. Inspect declarations before interpolation.
  local tagged='[a-z0-9._/-]+:[a-zA-Z0-9_][a-zA-Z0-9_.-]*'
  local image="($tagged|[$][{][A-Z_][A-Z0-9_]*_IMAGE:-${tagged}[}])"
  if grep -En '^[[:space:]]*image:' "${dir}docker-compose.yml" |
    grep -Ev "^[0-9]+:[[:space:]]*image:[[:space:]]+['\"]?${image}['\"]?([[:space:]]+#.*)?[[:space:]]*$" >&2; then
    # shellcheck disable=SC2016 # Show a literal Compose expression.
    echo 'Use repo:tag or ${NAME_IMAGE:-repo:tag} for Dependabot discovery.' >&2
    return 1
  fi
  "${compose[@]}" --profile '*' config --format json | jq -e '
    (.services | length > 0) and all(.services[];
      (.image | test(":[^/]+$")) and (.build == null) and
      all(.volumes[]?; .type != "bind" or
        (.source == "/var/run/docker.sock" and .read_only == true)) and
      (.restart == "unless-stopped" or .restart == "no") and
      .logging.driver == "json-file" and
      .logging.options == {"max-size":"500k","max-file":"50"} and
      all(.ports[]?; .host_ip != null)
    )' >/dev/null
}

failed=0
for dir in "${stacks[@]}"; do
  if validate "$dir"; then
    echo "PASS $dir"
  else
    echo "FAIL $dir (check required files, Compose, images, mounts, ports and logging)" >&2
    failed=$((failed+1))
  fi
done
echo "${#stacks[@]} stacks checked, $failed failed"
(( failed == 0 ))
