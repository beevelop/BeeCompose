#!/usr/bin/env bash
# Validate one stack using the exact same checks as CI and release publishing.
set -euo pipefail
exec "$(dirname "$0")/validate-all-oci.sh" "${1:?Usage: publish-dry-run.sh SERVICE}"
