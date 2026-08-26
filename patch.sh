#!/bin/zsh
set -u

app='/Applications/ChatGPT.app'
asar="$app/Contents/Resources/app.asar"
script_path="${0:A}"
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
request_marker="$state_dir/${version}-${hash}.terminal-requested"
[[ -f "$marker" ]] && exit 0
count() { LC_ALL=C "$rg_bin" -a -F -o "$1" "$asar" 2>/dev/null | wc -l | tr -d ' '; }

gate_old=$(count 'ultraEffortEnabled===!0')
gate_new=$(count 'ultraEffortEnabled!==!1')
popup_old=$(LC_ALL=C "$rg_bin" -a -o 'if\(![A-Za-z_$][A-Za-z0-9_$]*\|\|t!==`ultra`\|\|[A-Za-z_$][A-Za-z0-9_$]*\.reasoningEffort===`ultra`\)' "$asar" 2>/dev/null | wc -l | tr -d ' ')
popup_new=$(LC_ALL=C "$rg_bin" -a -o 'if\(![A-Za-z_$][A-Za-z0-9_$]*\|\|t==t       \|\|[A-Za-z_$][A-Za-z0-9_$]*\.reasoningEffort===`ultra`\)' "$asar" 2>/dev/null | wc -l | tr -d ' ')
label_old=$(count '"composer.mode.local.reasoning.ultra.label":`极高`')
label_new=$(count '"composer.mode.local.reasoning.ultra.label":`Ultra `')
label_current=$(count '"composer.mode.local.reasoning.ultra.label":`Ultra`')

if [[ "$gate_new" == 3 && "$popup_new" == 1 && ( "$label_new" == 1 || "$label_current" != 0 ) ]]; then
  : > "$marker"; log "already patched: version=$version hash=$hash"; exit 0
fi
if [[ "$gate_old" != 3 || "$popup_old" != 1 || ( "$label_old" != 1 && "$label_current" == 0 ) ]]; then
  log "skip: unsupported layout version=$version gate_old=$gate_old popup_old=$popup_old label_old=$label_old label_current=$label_current"; exit 0
fi

patch_label=0
[[ "$label_old" == 1 ]] && patch_label=1

if [[ "${CODEX_AUTO_ULTRA_INTERACTIVE:-0}" != 1 && ! -t 1 ]]; then
  if [[ -f "$request_marker" ]]; then
    exit 0
  fi
  terminal_command_file="$user_home/.codex/bin/codex-auto-ultra-patch.command"
  if [[ ! -x "$terminal_command_file" ]]; then
    log "abort: Terminal command wrapper not found path=$terminal_command_file version=$version"
    exit 1
  fi
  : > "$request_marker"
  if ! /usr/bin/open -a Terminal "$terminal_command_file" >>"$log_file" 2>&1; then
    unlink "$request_marker" 2>/dev/null || true
    log "abort: unable to delegate patch to Terminal version=$version"
    exit 1
  fi
  log "delegated: Terminal patch requested version=$version hash=$hash"
  exit 0
fi

backup_dir="$state_dir/$version-$hash"
mkdir -p "$backup_dir"
if ! cp -p "$asar" "$backup_dir/app.asar.before" >>"$log_file" 2>&1; then
  log "abort: backup failed target=app.asar version=$version"
  exit 1
fi
if [[ -f "$user_home/.codex/config.toml" ]] && ! cp -p "$user_home/.codex/config.toml" "$backup_dir/config.toml.before" >>"$log_file" 2>&1; then
  log "abort: backup failed target=config.toml version=$version"
  exit 1
fi

restore_asar() {
  if ! cp -p "$backup_dir/app.asar.before" "$asar" >>"$log_file" 2>&1; then
    log "restore failed target=app.asar version=$version"
  fi
}

abort_write() {
  local step="$1"
  restore_asar
  log "abort: write failed step=$step version=$version"
  exit 1
}

before_size=$(stat -f %z "$asar")
if ! perl -0pi -e 's/ultraEffortEnabled===!0/ultraEffortEnabled!==!1/g' "$asar" >>"$log_file" 2>&1; then
  abort_write 'gate'
fi
if ! perl -0pi -e 's/if\(!([A-Za-z_\$][A-Za-z0-9_\$]*)\|\|t!==`ultra`\|\|([A-Za-z_\$][A-Za-z0-9_\$]*)\.reasoningEffort===`ultra`\)/if(!$1||t==t       ||$2.reasoningEffort===`ultra`)/g' "$asar" >>"$log_file" 2>&1; then
  abort_write 'popup'
fi
if [[ "$patch_label" == 1 ]] && ! perl -0pi -e 's/"composer\.mode\.local\.reasoning\.ultra\.label":`极高`/"composer.mode.local.reasoning.ultra.label":`Ultra `/g' "$asar" >>"$log_file" 2>&1; then
  abort_write 'label'
fi
after_size=$(stat -f %z "$asar")
patched_popup=$(LC_ALL=C "$rg_bin" -a -o 'if\(![A-Za-z_$][A-Za-z0-9_$]*\|\|t==t       \|\|[A-Za-z_$][A-Za-z0-9_$]*\.reasoningEffort===`ultra`\)' "$asar" 2>/dev/null | wc -l | tr -d ' ')
label_after=$(count '"composer.mode.local.reasoning.ultra.label":`Ultra`')
label_after_spaced=$(count '"composer.mode.local.reasoning.ultra.label":`Ultra `')
if [[ "$before_size" != "$after_size" || "$(count 'ultraEffortEnabled!==!1')" != 3 || "$patched_popup" != 1 || ( "$label_after" == 0 && "$label_after_spaced" == 0 ) ]]; then
  restore_asar
  log "abort: validation failed version=$version gate=$(count 'ultraEffortEnabled!==!1') popup=$patched_popup label=$label_after/$label_after_spaced"
  exit 1
fi

if "$rg_bin" -q '^model_provider\s*=\s*"(OpenAI|custom)"' "$user_home/.codex/config.toml" && "$rg_bin" -q '^model\s*=\s*"gpt-5\.6-sol"' "$user_home/.codex/config.toml"; then
  if ! perl -pi -e 's/^model_reasoning_effort\s*=.*$/model_reasoning_effort = "ultra"/' "$user_home/.codex/config.toml" >>"$log_file" 2>&1; then
    restore_asar
    cp -p "$backup_dir/config.toml.before" "$user_home/.codex/config.toml" >>"$log_file" 2>&1 || true
    log "abort: write failed step=config version=$version"
    exit 1
  fi
  if ! "$rg_bin" -q '^model_reasoning_effort\s*=\s*"ultra"' "$user_home/.codex/config.toml"; then
    restore_asar
    cp -p "$backup_dir/config.toml.before" "$user_home/.codex/config.toml" >>"$log_file" 2>&1 || true
    log "abort: config validation failed version=$version"
    exit 1
  fi
fi
/usr/bin/codesign --force --deep --sign - "$app" >> "$log_file" 2>&1 || {
  cp -p "$backup_dir/app.asar.before" "$asar"; cp -p "$backup_dir/config.toml.before" "$user_home/.codex/config.toml" 2>/dev/null || true
  log "abort: codesign failed version=$version"; exit 1
}
/usr/bin/codesign --verify --deep --strict "$app" >> "$log_file" 2>&1 || { log "warning: codesign verification failed version=$version"; exit 1; }
: > "$marker"
unlink "$request_marker" 2>/dev/null || true
log "patched: version=$version hash=$hash backup=$backup_dir"
