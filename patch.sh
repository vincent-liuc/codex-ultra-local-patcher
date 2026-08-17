#!/bin/zsh
set -u

app='/Applications/ChatGPT.app'
asar="$app/Contents/Resources/app.asar"
user_home="${HOME}"
state_dir="$user_home/.codex/auto-ultra-patch"
log_file="$state_dir/patch.log"
lock_dir="$state_dir/.lock"

mkdir -p "$state_dir"
if ! mkdir "$lock_dir" 2>/dev/null; then exit 0; fi
trap 'rmdir "$lock_dir" 2>/dev/null || true' EXIT
log() { print -r -- "$(date '+%Y-%m-%d %H:%M:%S') $*" >> "$log_file"; }

if [[ ! -f "$asar" ]]; then log 'skip: app.asar not found'; exit 0; fi
if [[ -x "$app/Contents/Resources/rg" ]]; then rg_bin="$app/Contents/Resources/rg"
elif [[ -x /opt/homebrew/bin/rg ]]; then rg_bin=/opt/homebrew/bin/rg
elif [[ -x /usr/local/bin/rg ]]; then rg_bin=/usr/local/bin/rg
else log 'skip: rg binary not found'; exit 0; fi

version=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$app/Contents/Info.plist" 2>/dev/null || print unknown)
hash=$(shasum -a 256 "$asar" | awk '{print $1}')
marker="$state_dir/${version}-${hash}.done"
[[ -f "$marker" ]] && exit 0
count() { LC_ALL=C "$rg_bin" -a -F -o "$1" "$asar" 2>/dev/null | wc -l | tr -d ' '; }

gate_old=$(count 'ultraEffortEnabled===!0')
gate_new=$(count 'ultraEffortEnabled!==!1')
popup_old=$(LC_ALL=C "$rg_bin" -a -o 'if\(![A-Za-z_$][A-Za-z0-9_$]*\|\|t!==`ultra`\|\|o\.reasoningEffort===`ultra`\)' "$asar" 2>/dev/null | wc -l | tr -d ' ')
popup_new=$(LC_ALL=C "$rg_bin" -a -o 'if\(![A-Za-z_$][A-Za-z0-9_$]*\|\|t==t       \|\|o\.reasoningEffort===`ultra`\)' "$asar" 2>/dev/null | wc -l | tr -d ' ')
label_old=$(count '"composer.mode.local.reasoning.ultra.label":`极高`')
label_new=$(count '"composer.mode.local.reasoning.ultra.label":`Ultra `')

if [[ "$gate_new" == 3 && "$popup_new" == 1 && "$label_new" == 1 ]]; then
  : > "$marker"; log "already patched: version=$version hash=$hash"; exit 0
fi
if [[ "$gate_old" != 3 || "$popup_old" != 1 || "$label_old" != 1 ]]; then
  log "skip: unsupported layout version=$version gate_old=$gate_old popup_old=$popup_old label_old=$label_old"; exit 0
fi

backup_dir="$state_dir/$version-$hash"
mkdir -p "$backup_dir"
cp -p "$asar" "$backup_dir/app.asar.before"
cp -p "$user_home/.codex/config.toml" "$backup_dir/config.toml.before" 2>/dev/null || true
before_size=$(stat -f %z "$asar")
perl -0pi -e 's/ultraEffortEnabled===!0/ultraEffortEnabled!==!1/g' "$asar"
perl -0pi -e 's/if\(!([A-Za-z_$][A-Za-z0-9_$]*)\|\|t!==`ultra`\|\|o\.reasoningEffort===`ultra`\)/if(!$1||t==t       ||o.reasoningEffort===`ultra`)/g' "$asar"
perl -0pi -e 's/"composer\.mode\.local\.reasoning\.ultra\.label":`极高`/"composer.mode.local.reasoning.ultra.label":`Ultra `/g' "$asar"
after_size=$(stat -f %z "$asar")
patched_popup=$(LC_ALL=C "$rg_bin" -a -o 'if\(![A-Za-z_$][A-Za-z0-9_$]*\|\|t==t       \|\|o\.reasoningEffort===`ultra`\)' "$asar" 2>/dev/null | wc -l | tr -d ' ')
patched_label=$(count '"composer.mode.local.reasoning.ultra.label":`Ultra `')
if [[ "$before_size" != "$after_size" || "$(count 'ultraEffortEnabled!==!1')" != 3 || "$patched_popup" != 1 || "$patched_label" != 1 ]]; then
  cp -p "$backup_dir/app.asar.before" "$asar"; log "abort: validation failed version=$version"; exit 1
fi

if "$rg_bin" -q '^model_provider\s*=\s*"OpenAI"' "$user_home/.codex/config.toml" && "$rg_bin" -q '^model\s*=\s*"gpt-5\.6-sol"' "$user_home/.codex/config.toml"; then
  perl -pi -e 's/^model_reasoning_effort\s*=.*$/model_reasoning_effort = "ultra"/' "$user_home/.codex/config.toml"
fi
/usr/bin/codesign --force --deep --sign - "$app" >> "$log_file" 2>&1 || {
  cp -p "$backup_dir/app.asar.before" "$asar"; cp -p "$backup_dir/config.toml.before" "$user_home/.codex/config.toml" 2>/dev/null || true
  log "abort: codesign failed version=$version"; exit 1
}
/usr/bin/codesign --verify --deep --strict "$app" >> "$log_file" 2>&1 || { log "warning: codesign verification failed version=$version"; exit 1; }
: > "$marker"
log "patched: version=$version hash=$hash backup=$backup_dir"
