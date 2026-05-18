#!/usr/bin/env bash
# Install / uninstall the PITLINE live orchestrator as a per-user LaunchAgent.
#
# Reads:  Scripts/launchd/com.xc.pitline.live.plist
# Writes: ~/Library/LaunchAgents/com.xc.pitline.live.plist
# Loads:  via launchctl bootstrap gui/<uid>
#
# Subcommands:
#   install     copy plist + bootstrap (auto-start at login)
#   uninstall   bootout + remove plist
#   reload      bootout + bootstrap (pick up plist edits)
#   status      print launchctl print + last 20 log lines
#
# Idempotent. Safe to re-run.

set -euo pipefail

LABEL="com.xc.pitline.live"
SOURCE_PLIST="$(cd "$(dirname "$0")" && pwd)/${LABEL}.plist"
TARGET_DIR="${HOME}/Library/LaunchAgents"
TARGET_PLIST="${TARGET_DIR}/${LABEL}.plist"
LOG_DIR="$(cd "$(dirname "$0")/../.." && pwd)/DataSeeds/openf1/live/runtime"
UID_NUMBER="$(id -u)"
DOMAIN="gui/${UID_NUMBER}"

wait_until_unloaded() {
    # launchd can continue removing a service briefly after bootout returns.
    sleep 1
    local attempts=0
    while launchctl print "${DOMAIN}/${LABEL}" >/dev/null 2>&1; do
        attempts=$((attempts + 1))
        if [[ "$attempts" -ge 20 ]]; then
            echo "timed out waiting for ${DOMAIN}/${LABEL} to unload" >&2
            return 1
        fi
        sleep 0.25
    done
}

bootstrap_agent() {
    local attempt=1
    local max_attempts=3
    while true; do
        if launchctl bootstrap "$DOMAIN" "$TARGET_PLIST"; then
            return 0
        fi
        if [[ "$attempt" -ge "$max_attempts" ]]; then
            return 1
        fi
        echo "bootstrap failed; retrying after launchd settles (attempt ${attempt}/${max_attempts})" >&2
        sleep "$attempt"
        attempt=$((attempt + 1))
    done
}

cmd="${1:-status}"

case "$cmd" in
    install)
        if [[ ! -f "$SOURCE_PLIST" ]]; then
            echo "source plist missing: $SOURCE_PLIST" >&2
            exit 1
        fi
        mkdir -p "$TARGET_DIR" "$LOG_DIR"
        cp "$SOURCE_PLIST" "$TARGET_PLIST"
        if launchctl print "${DOMAIN}/${LABEL}" >/dev/null 2>&1; then
            launchctl bootout "${DOMAIN}/${LABEL}" || true
            wait_until_unloaded
        fi
        bootstrap_agent
        echo "installed: $TARGET_PLIST"
        echo "loaded into ${DOMAIN}/${LABEL}"
        ;;
    uninstall)
        if launchctl print "${DOMAIN}/${LABEL}" >/dev/null 2>&1; then
            launchctl bootout "${DOMAIN}/${LABEL}" || true
            wait_until_unloaded
        fi
        rm -f "$TARGET_PLIST"
        echo "uninstalled"
        ;;
    reload)
        if [[ ! -f "$SOURCE_PLIST" ]]; then
            echo "source plist missing: $SOURCE_PLIST" >&2
            exit 1
        fi
        cp "$SOURCE_PLIST" "$TARGET_PLIST"
        if launchctl print "${DOMAIN}/${LABEL}" >/dev/null 2>&1; then
            launchctl bootout "${DOMAIN}/${LABEL}" || true
            wait_until_unloaded
        fi
        bootstrap_agent
        echo "reloaded ${DOMAIN}/${LABEL}"
        ;;
    status)
        echo "=== launchctl print ${DOMAIN}/${LABEL} ==="
        launchctl print "${DOMAIN}/${LABEL}" 2>&1 | head -30 || echo "not loaded"
        echo
        echo "=== last 20 stdout lines ==="
        tail -20 "${LOG_DIR}/launchd.stdout.log" 2>/dev/null || echo "no stdout log yet"
        echo
        echo "=== last 10 stderr lines ==="
        tail -10 "${LOG_DIR}/launchd.stderr.log" 2>/dev/null || echo "no stderr log yet"
        ;;
    *)
        echo "usage: $0 {install|uninstall|reload|status}" >&2
        exit 2
        ;;
esac
