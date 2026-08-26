#!/bin/zsh
set -euo pipefail
user_home="${HOME}"
plist="$user_home/Library/LaunchAgents/com.v.codex-auto-ultra-patch.plist"
launchctl bootout "gui/$(id -u)" "$plist" 2>/dev/null || true
rm -f "$plist" "$user_home/.codex/bin/codex-auto-ultra-patch" "$user_home/.codex/bin/codex-auto-ultra-patch.command"
echo 'Watcher removed. Existing app backups were preserved.'
