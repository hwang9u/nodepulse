#!/bin/bash

set -euo pipefail

if [ "$#" -lt 2 ] || [ "$#" -gt 3 ]; then
  printf 'Usage: %s <host> <user> [port]\n' "$0" >&2
  printf 'Example: %s my-server.example.com monitor 22\n' "$0" >&2
  exit 2
fi

REMOTE_HOST="$1"
REMOTE_USER="$2"
REMOTE_PORT="${3:-22}"

if ! [[ "$REMOTE_PORT" =~ ^[0-9]+$ ]]; then
  printf 'Port must be numeric: %s\n' "$REMOTE_PORT" >&2
  exit 2
fi

SCRIPT_DIR="$(cd -- "$(dirname -- "$0")" && pwd)"
PLUGIN_DIR="${SWIFTBAR_PLUGIN_DIR:-$HOME/Documents/SwiftBarPlugins}"
LAUNCH_AGENT_DIR="$HOME/Library/LaunchAgents"
LAUNCH_AGENT_LABEL="com.codex.swiftbar-groundx"
LAUNCH_AGENT_PATH="$LAUNCH_AGENT_DIR/$LAUNCH_AGENT_LABEL.plist"

mkdir -p "$PLUGIN_DIR" "$LAUNCH_AGENT_DIR"
install -m 755 "$SCRIPT_DIR/remote-resources.30s.sh" "$PLUGIN_DIR/remote-resources.30s.sh"

umask 077
{
  printf 'GROUNDX_MONITOR_HOST=%q\n' "$REMOTE_HOST"
  printf 'GROUNDX_MONITOR_USER=%q\n' "$REMOTE_USER"
  printf 'GROUNDX_MONITOR_PORT=%q\n' "$REMOTE_PORT"
} > "$PLUGIN_DIR/groundx-monitor.env"

defaults write com.ameba.SwiftBar PluginDirectory -string "$PLUGIN_DIR"
install -m 644 "$SCRIPT_DIR/$LAUNCH_AGENT_LABEL.plist" "$LAUNCH_AGENT_PATH"

launchctl bootout "gui/$(id -u)/$LAUNCH_AGENT_LABEL" 2>/dev/null || true
launchctl bootstrap "gui/$(id -u)" "$LAUNCH_AGENT_PATH"

if [ -d /Applications/SwiftBar.app ]; then
  launchctl kickstart -k "gui/$(id -u)/$LAUNCH_AGENT_LABEL" >/dev/null
else
  printf 'SwiftBar is not installed. Run: brew install --cask swiftbar\n'
fi

printf 'Installed remote monitor for %s@%s:%s\n' "$REMOTE_USER" "$REMOTE_HOST" "$REMOTE_PORT"
printf 'Plugin directory: %s\n' "$PLUGIN_DIR"
printf 'Test SSH with: ssh -p %s %s@%s\n' "$REMOTE_PORT" "$REMOTE_USER" "$REMOTE_HOST"
