#!/bin/bash
set -e

# Generate .env from runtime env vars so Medusa CLI (which expects .env) can read them
{
  [ -n "$STORE_CORS" ] && echo "STORE_CORS=$STORE_CORS"
  [ -n "$ADMIN_CORS" ] && echo "ADMIN_CORS=$ADMIN_CORS"
  [ -n "$AUTH_CORS" ] && echo "AUTH_CORS=$AUTH_CORS"
  [ -n "$REDIS_URL" ] && echo "REDIS_URL=$REDIS_URL"
  [ -n "$JWT_SECRET" ] && echo "JWT_SECRET=$JWT_SECRET"
  [ -n "$COOKIE_SECRET" ] && echo "COOKIE_SECRET=$COOKIE_SECRET"
  [ -n "$DATABASE_URL" ] && echo "DATABASE_URL=$DATABASE_URL"
  [ -n "$PGSSLMODE" ] && echo "PGSSLMODE=$PGSSLMODE"
  echo "DB_NAME=${DB_NAME:-medusa}"
} > .env

exec "/bin/bash" ./develop.sh "start"
