#!/bin/bash
set -e

echo "Using MEDUSA_CONFIG=${MEDUSA_CONFIG:-<default resolver>}"

# Wait for Postgres to be reachable
echo "Waiting for database to be ready..."
for i in {1..30}; do
	node -e "const { Client } = require('pg'); const c = new Client({ connectionString: process.env.DATABASE_URL, ssl: false }); c.connect().then(()=>{console.log('DB OK'); c.end().then(()=>process.exit(0))}).catch(()=>process.exit(1))" && break || sleep 1
	if [ "$i" -eq 30 ]; then echo "Database not reachable" >&2; exit 1; fi
done

# Run Medusa DB tasks (non-interactive)
echo "Running migrations..."
# Create is unnecessary as the DB is provisioned by Postgres service; avoid interactive prompts.
medusa db:migrate || true
medusa db:sync-links || true
medusa db:migrate:scripts || true

# Seed (idempotent)
echo "Seeding data (safe to re-run)..."
medusa exec ./src/scripts/seed.ts || true

# Optionally create an admin user if env is set (idempotent)
if [ "${MEDUSA_CREATE_ADMIN_USER}" = "true" ] && [ -n "${MEDUSA_ADMIN_EMAIL}" ] && [ -n "${MEDUSA_ADMIN_PASSWORD}" ]; then
	echo "Ensuring admin user exists..."
	medusa user -e "$MEDUSA_ADMIN_EMAIL" -p "$MEDUSA_ADMIN_PASSWORD" || true
fi

# Ensure build exists to avoid Vite dev server (build if missing)
BUILD_DIR=".medusa/server"
BUILD_INDEX="$BUILD_DIR/public/admin/index.html"

# In production we always build; in development, build if missing
if [ "${NODE_ENV}" = "production" ] || [ ! -f "$BUILD_INDEX" ]; then
	echo "Building project (admin + server)..."
	medusa build || yarn build || true
fi

# Start from build directory when available so Admin is served statically
if [ -d "$BUILD_DIR" ]; then
	echo "Starting from build directory: $BUILD_DIR"
	cd "$BUILD_DIR"
fi

# Forward all args to medusa, e.g., "start"
exec medusa "$@"
