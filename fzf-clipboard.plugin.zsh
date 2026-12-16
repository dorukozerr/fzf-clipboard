#!/usr/bin/env zsh

SCRIPT_DIR="${0:A:h}"

# Clipboard watcher (opt-in): set FZF_CB_WATCHER=1 before sourcing the plugin.
#
# - Linux with systemd: a user service (fzf-clipboard-watch.service) tied to the graphical
#   session: starts at login, restarts on failure, logs to the journal.
# - macOS: a launchd agent (com.fzf-clipboard.watch) that starts at login and is kept alive.
# - Anything else: the watcher is launched detached; it holds a lock, so extra copies exit.
#
# The service file is generated here so it points at wherever the plugin is installed and
# carries the FZF_CB_* settings. It is only rewritten when that content changes, so a normal
# shell start costs one file read. With the flag off, an installed service is removed.

_fzf_cb_systemd_unit="${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user/fzf-clipboard-watch.service"
_fzf_cb_launchd_label="com.fzf-clipboard.watch"
_fzf_cb_launchd_plist="$HOME/Library/LaunchAgents/$_fzf_cb_launchd_label.plist"
_fzf_cb_env_vars=(FZF_CB_HISTORY_DIR FZF_CB_HISTORY_LIMIT FZF_CB_DAEMON_POLL_INTERVAL)

_fzf_cb_has_systemd() {
  (( $+commands[systemctl] )) && systemctl --user show-environment &>/dev/null
}

_fzf_cb_systemd_enable() {
  local watch="$SCRIPT_DIR/bin/fzf-clipboard-watch" env_lines="" var
  for var in $_fzf_cb_env_vars; do
    [[ -n "${(P)var}" ]] && env_lines+="Environment=\"$var=${(P)var}\""$'\n'
  done

  local unit="[Unit]
Description=fzf-clipboard history watcher
PartOf=graphical-session.target
After=graphical-session.target

[Service]
Type=simple
ExecStart=$watch
${env_lines}Restart=on-failure
RestartSec=2
Nice=19
IOSchedulingClass=idle

[Install]
WantedBy=graphical-session.target"

  if [[ ! -f "$_fzf_cb_systemd_unit" || "$(<"$_fzf_cb_systemd_unit")" != "$unit" ]]; then
    mkdir -p "${_fzf_cb_systemd_unit:h}"
    print -r -- "$unit" > "$_fzf_cb_systemd_unit"
    systemctl --user daemon-reload
    systemctl --user enable fzf-clipboard-watch.service &>/dev/null
    systemctl --user restart fzf-clipboard-watch.service &>/dev/null
  fi
}

_fzf_cb_systemd_disable() {
  [[ -f "$_fzf_cb_systemd_unit" ]] || return 0
  systemctl --user disable --now fzf-clipboard-watch.service &>/dev/null
  rm -f "$_fzf_cb_systemd_unit"
  systemctl --user daemon-reload
}

_fzf_cb_xml_escape() {
  local s="${1//&/&amp;}"
  s="${s//</&lt;}"
  print -r -- "${s//>/&gt;}"
}

_fzf_cb_launchd_enable() {
  local watch="$SCRIPT_DIR/bin/fzf-clipboard-watch" env_xml="" var
  for var in $_fzf_cb_env_vars; do
    [[ -n "${(P)var}" ]] && env_xml+="
    <key>$var</key><string>$(_fzf_cb_xml_escape "${(P)var}")</string>"
  done

  local plist="<?xml version=\"1.0\" encoding=\"UTF-8\"?>
<!DOCTYPE plist PUBLIC \"-//Apple//DTD PLIST 1.0//EN\" \"http://www.apple.com/DTDs/PropertyList-1.0.dtd\">
<plist version=\"1.0\">
<dict>
  <key>Label</key><string>$_fzf_cb_launchd_label</string>
  <key>ProgramArguments</key>
  <array><string>$(_fzf_cb_xml_escape "$watch")</string></array>
  <key>EnvironmentVariables</key>
  <dict>
    <key>PATH</key><string>/usr/local/bin:/opt/homebrew/bin:/usr/bin:/bin:/usr/sbin:/sbin</string>$env_xml
  </dict>
  <key>RunAtLoad</key><true/>
  <key>KeepAlive</key><dict><key>SuccessfulExit</key><false/></dict>
  <key>ThrottleInterval</key><integer>5</integer>
  <key>ProcessType</key><string>Background</string>
  <key>Nice</key><integer>19</integer>
  <key>LowPriorityIO</key><true/>
</dict>
</plist>"

  if [[ ! -f "$_fzf_cb_launchd_plist" || "$(<"$_fzf_cb_launchd_plist")" != "$plist" ]]; then
    mkdir -p "${_fzf_cb_launchd_plist:h}"
    launchctl bootout "gui/$UID/$_fzf_cb_launchd_label" &>/dev/null
    print -r -- "$plist" > "$_fzf_cb_launchd_plist"
    # bootout is asynchronous; retry until launchd has finished tearing down the old job.
    local i
    for i in {1..10}; do
      launchctl bootstrap "gui/$UID" "$_fzf_cb_launchd_plist" &>/dev/null && break
      sleep 0.5
    done
  fi
}

_fzf_cb_launchd_disable() {
  [[ -f "$_fzf_cb_launchd_plist" ]] || return 0
  launchctl bootout "gui/$UID/$_fzf_cb_launchd_label" &>/dev/null
  rm -f "$_fzf_cb_launchd_plist"
}

_fzf_cb_setup_watcher() {
  local enabled=0
  [[ "${FZF_CB_WATCHER:-0}" == (1|true|yes|on) ]] && enabled=1

  if [[ "$OSTYPE" == darwin* ]]; then
    if (( enabled )); then _fzf_cb_launchd_enable; else _fzf_cb_launchd_disable; fi
  elif _fzf_cb_has_systemd; then
    if (( enabled )); then _fzf_cb_systemd_enable; else _fzf_cb_systemd_disable; fi
  elif (( enabled )); then
    local watch="$SCRIPT_DIR/bin/fzf-clipboard-watch"
    if (( $+commands[setsid] )); then
      ( setsid nice -n 19 "$watch" </dev/null >/dev/null 2>&1 & ) 2>/dev/null
    else
      ( nice -n 19 "$watch" </dev/null >/dev/null 2>&1 & ) 2>/dev/null
    fi
  fi
}

_fzf_cb_setup_watcher
unfunction _fzf_cb_has_systemd _fzf_cb_systemd_enable _fzf_cb_systemd_disable \
  _fzf_cb_xml_escape _fzf_cb_launchd_enable _fzf_cb_launchd_disable _fzf_cb_setup_watcher
unset _fzf_cb_systemd_unit _fzf_cb_launchd_label _fzf_cb_launchd_plist _fzf_cb_env_vars

fzf_clipboard_widget() {
  zle -I
  "$SCRIPT_DIR/bin/fzf-clipboard-select"
  zle reset-prompt
}

zle -N fzf_clipboard_widget
bindkey "${FZF_CB_KEY:-^Y}" fzf_clipboard_widget
