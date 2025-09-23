#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
LOG_DIR="$REPO_ROOT/logs"

stop_proc() {
  local name="$1"
  local pid_file="$LOG_DIR/$name.pid"
  if [ -f "$pid_file" ]; then
    local pid
    pid=$(cat "$pid_file")
    if kill -0 "$pid" 2>/dev/null; then
      echo "Stopping $name (PID $pid)"
      kill "$pid" || true
      sleep 1
      if kill -0 "$pid" 2>/dev/null; then
        echo "Force killing $name (PID $pid)"
        kill -9 "$pid" || true
      fi
    else
      echo "$name already stopped"
    fi
    rm -f "$pid_file"
  else
    echo "No PID file for $name"
  fi
}

stop_proc backend || true
stop_proc storefront || true

echo "Stopped backend and storefront."
