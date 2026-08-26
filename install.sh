#!/bin/zsh
set -euo pipefail
repo_dir="${0:A:h}"
user_home="${HOME}"
mkdir -p "$user_home/.codex/bin" "$user_home/.codex/auto-ultra-patch" "$user_home/Library/LaunchAgents"
cp "$repo_dir/patch.sh" "$user_home/.codex/bin/codex-auto-ultra-patch"
cp "$repo_dir/terminal-patch.command" "$user_home/.codex/bin/codex-auto-ultra-patch.command"
chmod 755 "$user_home/.codex/bin/codex-auto-ultra-patch" "$user_home/.codex/bin/codex-auto-ultra-patch.command"
cat > "$user_home/Library/LaunchAgents/com.v.codex-auto-ultra-patch.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>Label</key><string>com.v.codex-auto-ultra-patch</string>
<key>ProgramArguments</key><array><string>$user_home/.codex/bin/codex-auto-ultra-patch</string></array>
<key>RunAtLoad</key><true/><key>StartInterval</key><integer>60</integer>
<key>ProcessType</key><string>Background</string>
<key>StandardOutPath</key><string>$user_home/.codex/auto-ultra-patch/launchd.out.log</string>
<key>StandardErrorPath</key><string>$user_home/.codex/auto-ultra-patch/launchd.err.log</string>
</dict></plist>
EOF
"$user_home/.codex/bin/codex-auto-ultra-patch"
launchctl bootout "gui/$(id -u)" "$user_home/Library/LaunchAgents/com.v.codex-auto-ultra-patch.plist" 2>/dev/null || true
launchctl bootstrap "gui/$(id -u)" "$user_home/Library/LaunchAgents/com.v.codex-auto-ultra-patch.plist"
echo 'Installed. Restart Codex after an update.'
