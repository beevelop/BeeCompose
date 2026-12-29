#!/usr/bin/env bash
# test-bc-cli.sh - Test the bc CLI helper
# Usage: ./scripts/test-bc-cli.sh

set -euo pipefail

# Find the repository root (parent of .github directory)
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
BC_CLI="${REPO_ROOT}/scripts/bc"

# Colors for output
if [[ -t 1 ]]; then
  readonly RED='\033[0;31m'
  readonly GREEN='\033[0;32m'
  readonly YELLOW='\033[0;33m'
  readonly CYAN='\033[0;36m'
  readonly NC='\033[0m'
else
  readonly RED='' GREEN='' YELLOW='' CYAN='' NC=''
fi

TESTS_PASSED=0
TESTS_FAILED=0

log() {
  echo -e "${CYAN}[test]${NC} $*"
}

pass() {
  echo -e "${GREEN}[PASS]${NC} $*"
  TESTS_PASSED=$((TESTS_PASSED + 1))
}

fail() {
  echo -e "${RED}[FAIL]${NC} $*"
  TESTS_FAILED=$((TESTS_FAILED + 1))
}

# Exercise the real CLI and installer with no network, Docker daemon or system install.
setup_fixture() {
  TEST_DIR=$(mktemp -d)
  TEST_DIR=$(cd "$TEST_DIR" && pwd)
  trap 'rm -rf -- "$TEST_DIR"' EXIT
  export TMPDIR="$TEST_DIR/temp files"
  mkdir -p "$TEST_DIR/bin" "$TMPDIR"
  cd "$TEST_DIR"
  unset BEECOMPOSE_VERSION BEECOMPOSE_REGISTRY BEECOMPOSE_DEBUG BC_VERSION
  unset TEST_COMPOSE_VERSION FAIL_BC_DOWNLOAD
  export PATH="$TEST_DIR/bin:$PATH" REPO_ROOT
  cat > bin/docker <<'EOF'
#!/usr/bin/env bash
case "$*" in
  'version --format '*) echo 25.0.0 ;;
  'compose version --short') echo "${TEST_COMPOSE_VERSION:-2.34.0}" ;;
  'compose -f '*) echo "$*" ;;
  *) exit 1 ;;
esac
EOF
  cat > bin/curl <<'EOF'
#!/usr/bin/env bash
case "$2" in
  */scripts/install.sh) cp "$REPO_ROOT/scripts/install.sh" "$4" ;;
  */scripts/bc)
    [[ -z ${FAIL_BC_DOWNLOAD:-} ]] || exit 1
    cp "$REPO_ROOT/scripts/bc" "$4" ;;
  *) exit 1 ;;
esac
EOF
  chmod +x bin/docker bin/curl
}

test_upgrade() {
  local output
  cp "$BC_CLI" bin/bc
  echo '# Before upgrade' >> bin/bc
  if output=$(bin/bc upgrade 2>&1) &&
     [[ $output == *"New version: bc (BeeCompose CLI) version "* && $output != *unknown* ]] &&
     cmp -s bin/bc "$BC_CLI" && [[ -z $(ls -A "$TMPDIR") ]]; then
    pass "Upgrade reports the installed version and removes temporary files"
  else
    fail "Upgrade failed or left temporary files: $output"
  fi
  if FAIL_BC_DOWNLOAD=1 bin/bc upgrade >/dev/null 2>&1 ||
     [[ -n $(ls -A "$TMPDIR") ]] || ! cmp -s bin/bc "$BC_CLI"; then
    fail "Failed download must preserve the CLI and clean up"
  else
    pass "Failed download preserves the CLI and cleans up"
  fi
  if output=$("$BC_CLI" upgrade 2>&1) ||
     [[ $output != *"Refusing to overwrite"* ]]; then
    fail "Upgrade must never overwrite a different bc in PATH"
  else
    pass "Upgrade refuses a different bc in PATH"
  fi
}

test_compose_compatibility() {
  local version output
  for version in 2.33.1 unknown; do
    if output=$(TEST_COMPOSE_VERSION="$version" "$BC_CLI" metabase up 2>&1) ||
       [[ $output != *"v2.34.0+ required"* ]]; then
      fail "Expected Compose $version to be rejected"
      return
    fi
  done
  for version in 2.34.0 v2.40.3-desktop.1 5.8.1; do
    if ! output=$(TEST_COMPOSE_VERSION="$version" "$BC_CLI" metabase up 2>&1) ||
       [[ $output != *"compose -f oci://ghcr.io/beevelop/metabase:latest up -d --pull always --yes"* ]]; then
      fail "Expected Compose $version to start the OCI stack"
      return
    fi
  done
  pass "Compose version checks match OCI and up --yes requirements"
}

# Test: bc exists and is executable
test_bc_exists() {
  log "Testing bc script exists and is executable..."
  if [[ -x "$BC_CLI" ]]; then
    pass "bc script is executable"
  else
    fail "bc script not found or not executable: $BC_CLI"
  fi
}

# Test: bc help command
test_help() {
  log "Testing bc help command..."
  local output
  if output=$("$BC_CLI" help 2>&1); then
    if echo "$output" | grep -q "BeeCompose CLI Helper"; then
      pass "bc help works"
    else
      fail "bc help missing expected content"
    fi
  else
    fail "bc help failed"
  fi
}

# Test: bc --help flag
test_help_flag() {
  log "Testing bc --help flag..."
  local output
  if output=$("$BC_CLI" --help 2>&1); then
    if echo "$output" | grep -q "USAGE:"; then
      pass "bc --help flag works"
    else
      fail "bc --help missing expected content"
    fi
  else
    fail "bc --help failed"
  fi
}

# Test: bc version command
test_version() {
  log "Testing bc version command..."
  local output
  if output=$("$BC_CLI" version 2>&1); then
    if echo "$output" | grep -q "bc (BeeCompose CLI) version"; then
      pass "bc version works"
    else
      fail "bc version missing expected content"
    fi
  else
    fail "bc version failed"
  fi
}

# Test: bc list command
test_list() {
  log "Testing bc list command..."
  local output expected listed
  if ! output=$("$BC_CLI" list); then
    fail "bc list failed"
    return
  fi
  # Detect stale entries as well as missing or duplicate stacks after a rename.
  expected=$(for file in "$REPO_ROOT"/services/*/docker-compose.yml; do
    basename "$(dirname "$file")"
  done | sort)
  listed=$(awk '$2 == "-" {print $1}' <<< "$output" | sort)
  if diff -u <(echo "$expected") <(echo "$listed"); then
    pass "bc list matches all Compose stacks"
  else
    fail "bc list differs from the services directory"
  fi
}

# Verify the resolved tag on the actual Docker arguments.
test_versions() {
  local output
  if "$BC_CLI" init v26.12.1 && grep -Fxq 'BEECOMPOSE_VERSION=v26.12.1' .beecompose; then
    pass "bc init creates a pinned config"
  else
    fail "bc init did not pin the expected version"
  fi
  if output=$("$BC_CLI" metabase config) &&
     [[ $output == "compose -f oci://ghcr.io/beevelop/metabase:v26.12.1 config" ]]; then
    pass "Version from .beecompose and clean config output"
  else
    fail "Version from .beecompose missing"
  fi
  if output=$(BEECOMPOSE_VERSION=v88.8.8 "$BC_CLI" metabase config) &&
     [[ $output == *"metabase:v88.8.8 config" ]]; then
    pass "Environment overrides .beecompose"
  else
    fail "Environment override missing"
  fi
  if output=$(BEECOMPOSE_VERSION=v88.8.8 "$BC_CLI" -v v99.9.9 metabase config) &&
     [[ $output == *"metabase:v99.9.9 config" ]]; then
    pass "Command line overrides environment and .beecompose"
  else
    fail "Command line override missing"
  fi
}

# Test: Missing service error
test_missing_service() {
  log "Testing error handling for missing command..."
  local output
  if output=$("$BC_CLI" metabase 2>&1); then
    fail "Should have failed with missing command"
  else
    if echo "$output" | grep -qi "missing command\|usage"; then
      pass "Missing command error handled correctly"
    else
      fail "Missing command error not helpful"
    fi
  fi
}

# Test: Bash syntax check
test_syntax() {
  log "Testing bash syntax..."
  if bash -n "$BC_CLI" 2>&1; then
    pass "bc script has valid bash syntax"
  else
    fail "bc script has syntax errors"
  fi
}

# Test: Shellcheck (if available)
test_shellcheck() {
  log "Testing with shellcheck..."
  if command -v shellcheck &> /dev/null; then
    if shellcheck -x "$BC_CLI" 2>&1; then
      pass "shellcheck passed"
    else
      fail "shellcheck found issues"
    fi
  else
    echo -e "${YELLOW}[SKIP]${NC} shellcheck not installed"
  fi
}

# Run all tests
main() {
  echo ""
  echo "==================================="
  echo "  BeeCompose CLI Tests"
  echo "==================================="
  echo ""
  
  setup_fixture
  test_bc_exists
  test_syntax
  test_help
  test_help_flag
  test_version
  test_list
  test_compose_compatibility
  test_versions
  test_upgrade
  test_missing_service
  test_shellcheck
  
  echo ""
  echo "==================================="
  echo "  Results"
  echo "==================================="
  echo ""
  echo -e "Passed: ${GREEN}${TESTS_PASSED}${NC}"
  echo -e "Failed: ${RED}${TESTS_FAILED}${NC}"
  echo ""
  
  if [[ $TESTS_FAILED -gt 0 ]]; then
    exit 1
  fi
  
  echo -e "${GREEN}All tests passed!${NC}"
}

main "$@"
