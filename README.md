# fzf-clipboard

Zsh plugin: fzf-powered clipboard history for Linux (X11/Wayland) and macOS.

## Installation

**Plugin Managers**

```zsh
# zap
plug "dorukozerr/fzf-clipboard"

# zinit
zinit light dorukozerr/fzf-clipboard

# oh-my-zsh
# Clone into oh-my-zsh custom plugins directory
git clone https://github.com/dorukozerr/fzf-clipboard ${ZSH_CUSTOM:-~/.oh-my-zsh/custom}/plugins/fzf-clipboard
# Then add to plugins array in .zshrc
plugins=(... fzf-clipboard)
```

**Manual**

```zsh
git clone https://github.com/dorukozerr/fzf-clipboard ~/.local/share/fzf-clipboard-plugin
echo 'source ~/.local/share/fzf-clipboard-plugin/fzf-clipboard.plugin.zsh' >> ~/.zshrc
```

## Usage

Press **Ctrl+Y** to open the clipboard history picker. The selected item is copied back to your clipboard.

### Clipboard watcher

The history is recorded by a background watcher. It is **off by default**; enable it by setting `FZF_CB_WATCHER=1` before sourcing the plugin:

```zsh
export FZF_CB_WATCHER=1
source /path/to/fzf-clipboard/fzf-clipboard.plugin.zsh
```

With the flag set, the plugin installs the watcher as a background service on the next shell start:

| Platform | Runs as | Manage it with |
| --- | --- | --- |
| Linux with systemd | user service `fzf-clipboard-watch.service`, tied to your graphical session | `systemctl --user status\|restart\|stop fzf-clipboard-watch`, logs: `journalctl --user -u fzf-clipboard-watch` |
| macOS | launchd agent `com.fzf-clipboard.watch` (`~/Library/LaunchAgents/com.fzf-clipboard.watch.plist`) | `launchctl print gui/$UID/com.fzf-clipboard.watch`, `launchctl kickstart -k gui/$UID/com.fzf-clipboard.watch` |
| Anything else | a detached process started by the shell | `pkill -f fzf-clipboard-watch` |

Either way it starts at login, restarts if it crashes, runs at the lowest CPU and disk priority, and a lock ensures only one copy runs. The service file is generated from your settings and is only rewritten when they change.

To turn it off, remove the flag (or set `FZF_CB_WATCHER=0`): the next shell start stops and removes the service. Existing history is kept.

### tmux

To open the picker in a full-screen tmux popup with **Alt+Shift+Y**, add this to your `tmux.conf`, adjusting the path to where the plugin is installed:

```tmux
bind-key -n M-Y run-shell "tmux display-popup -E -w 100% -h 100% -b none 'TMUX_PANE=#{pane_id} \"$HOME/.config/zsh/plugins/fzf-clipboard/bin/fzf-clipboard-select\"' >&/dev/null &"
```

## Configuration

Set these in your `.zshrc` before sourcing the plugin if you want to customize defaults. The watcher settings are written into the service, which restarts when they change.

```zsh
export FZF_CB_WATCHER=1                                 # run the clipboard watcher (default: off)
export FZF_CB_KEY='^Y'                                  # keybind (default: ^Y)
export FZF_CB_HISTORY_LIMIT=100                         # max entries to keep (default: 100)
export FZF_CB_DAEMON_POLL_INTERVAL=1                    # poll interval in seconds (default: 1)
export FZF_CB_HISTORY_DIR=~/.local/share/fzf-clipboard  # history location
```

## Dependencies

- [fzf](https://github.com/junegunn/fzf)
- Linux: `xclip` (used through XWayland on Wayland too, since `wl-paste` steals focus on GNOME); `wl-clipboard` as a fallback without XWayland
- macOS: nothing extra (`pbcopy` / `pbpaste` and `launchctl` are built in)
