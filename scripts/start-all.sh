#!/usr/bin/env bash
set -euo pipefail

# Starts Medusa backend and Next.js storefront without Docker.
# - Installs deps with Yarn (via Corepack)
# - Ensures env files exist
# - Runs DB create/migrate + seed
# - Builds both apps
# - Starts both in background and writes PIDs/logs to ./logs

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
LOG_DIR="$REPO_ROOT/logs"
mkdir -p "$LOG_DIR"

require_cmd() {
  command -v "$1" >/dev/null 2>&1 || {
    echo "Error: required command '$1' not found in PATH" >&2
    exit 1
  }
}

header() { echo -e "\n===== $* =====\n"; }

header "Checking prerequisites"
require_cmd node
require_cmd corepack

header "Enabling Corepack (Yarn)"
corepack enable >/dev/null 2>&1 || true
corepack yarn --version || true

start_backend() {
  header "Setting up backend"
  pushd "$REPO_ROOT/backend" >/dev/null

  if [ ! -f .env ]; then
    echo "Creating backend/.env from template"
    cp .env.template .env
  fi

  header "Installing backend deps"
  yarn install --inline-builds || yarn install

  header "Preparing database (create/migrate)"
  # These commands are idempotent; ignore errors if DB already exists
  yarn medusa db:create || true
  yarn medusa db:migrate || true

  header "Ensuring admin user exists (admin@test.com / supersecret)"
  yarn medusa user -e admin@test.com -p supersecret -i admin || true

  header "Seeding data (safe to re-run)"
  yarn run seed || true

  # Ensure tax regions exist for common addresses (defaults to US). You can override
  # with e.g. COUNTRIES=us,gb,de when calling this script.
  header "Ensuring tax regions exist (may be a no-op)"
  (COUNTRIES=${COUNTRIES:-us} yarn tax:add) || true

  header "Assigning default tax provider (system) if missing"
  yarn tax:fix || true

  header "Building backend"
  yarn build

  header "Starting backend"
  # Stop previously running process if any
  if [ -f "$LOG_DIR/backend.pid" ] && kill -0 "$(cat "$LOG_DIR/backend.pid")" 2>/dev/null; then
    echo "Stopping previous backend (PID $(cat "$LOG_DIR/backend.pid"))"
    kill "$(cat "$LOG_DIR/backend.pid")" || true
    sleep 1
  fi

  nohup yarn start >"$LOG_DIR/backend.out" 2>&1 & echo $! >"$LOG_DIR/backend.pid"
  echo "Backend started (PID $(cat "$LOG_DIR/backend.pid")) on http://localhost:9000"

  popd >/dev/null
}

start_storefront() {
  header "Setting up storefront"
  pushd "$REPO_ROOT/storefront" >/dev/null

  if [ ! -f .env ]; then
    echo "Creating storefront/.env from template"
    cp .env.template .env
  fi

  header "Installing storefront deps"
  yarn install --inline-builds || yarn install

  header "Building storefront"
  yarn build

  header "Starting storefront"
  NEEDS_KEY_WARNING=0
  if [ -f .env ]; then
    KEY_LINE="$(grep -E '^NEXT_PUBLIC_MEDUSA_PUBLISHABLE_KEY=' .env || true)"
    KEY_VALUE="${KEY_LINE#NEXT_PUBLIC_MEDUSA_PUBLISHABLE_KEY=}"
    if [ -z "$KEY_VALUE" ] || [ "$KEY_VALUE" = "pk_test" ]; then
      NEEDS_KEY_WARNING=1
    fi
  fi
  if [ -f "$LOG_DIR/storefront.pid" ] && kill -0 "$(cat "$LOG_DIR/storefront.pid")" 2>/dev/null; then
    echo "Stopping previous storefront (PID $(cat "$LOG_DIR/storefront.pid"))"
    kill "$(cat "$LOG_DIR/storefront.pid")" || true
    sleep 1
  fi

  nohup yarn start >"$LOG_DIR/storefront.out" 2>&1 & echo $! >"$LOG_DIR/storefront.pid"
  echo "Storefront started (PID $(cat "$LOG_DIR/storefront.pid")) on http://localhost:8000"

  popd >/dev/null

  if [ "$NEEDS_KEY_WARNING" = "1" ]; then
    echo
    echo "NOTE: Your storefront publishable key is not set."
    echo "- Open http://localhost:9000/app/settings/publishable-api-keys"
    echo "- Login with email: admin@test.com password: supersecret"
    echo "- Copy the token for 'Webshop' and set NEXT_PUBLIC_MEDUSA_PUBLISHABLE_KEY in storefront/.env"
    echo "- Then rebuild/restart storefront"
    echo
  fi
}

start_backend
start_storefront

header "All set"
echo "Logs: $LOG_DIR"
echo "- Backend:   tail -f \"$LOG_DIR/backend.out\""
echo "- Storefront: tail -f \"$LOG_DIR/storefront.out\""
echo "Stop both with: scripts/stop-all.sh"
