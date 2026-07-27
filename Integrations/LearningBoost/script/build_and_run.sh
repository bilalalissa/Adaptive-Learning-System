#!/usr/bin/env bash
set -euo pipefail

MODE="${1:-run}"
APP_PROCESS="LLMAgentLearningBoost"
BUNDLE_ID="local.llmagent.learningboost"
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_BUNDLE="$ROOT_DIR/build/macos/LLM Agent Learning Boost.app"
APP_BINARY="$APP_BUNDLE/Contents/MacOS/$APP_PROCESS"

pkill -x "$APP_PROCESS" >/dev/null 2>&1 || true
"$ROOT_DIR/scripts/build_macos_app.sh"

open_app() {
  /usr/bin/open -n "$APP_BUNDLE"
}

case "$MODE" in
  run)
    open_app
    ;;
  --debug|debug)
    lldb -- "$APP_BINARY"
    ;;
  --logs|logs)
    open_app
    /usr/bin/log stream --info --style compact --predicate "process == \"$APP_PROCESS\""
    ;;
  --telemetry|telemetry)
    open_app
    /usr/bin/log stream --info --style compact --predicate "subsystem == \"$BUNDLE_ID\""
    ;;
  --verify|verify)
    open_app
    for _ in {1..20}; do
      if pgrep -x "$APP_PROCESS" >/dev/null; then
        exit 0
      fi
      sleep 0.5
    done
    printf 'The %s process did not start within 10 seconds.\n' "$APP_PROCESS" >&2
    exit 1
    ;;
  *)
    printf 'usage: %s [run|--debug|--logs|--telemetry|--verify]\n' "$0" >&2
    exit 2
    ;;
esac
