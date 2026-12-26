#!/usr/bin/env bash
# Creates a clean Kali account for recording, so nothing from your everyday
# account (files, shell history, browser profile, recent documents) can appear
# on screen. Run from your normal account:  sudo bash setup-recording-user.sh
set -euo pipefail

# Optional: add --allow-host-ssh to let the Windows host log in to the new
# account over SSH with its key (no password), so the rest can be set up remotely.
ALLOW_SSH=0
if [[ "${1:-}" == "--allow-host-ssh" ]]; then ALLOW_SSH=1; shift; fi
NEW_USER="${1:-mentor}"
KIT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
OWNER="${SUDO_USER:?run this with sudo from your normal account}"
OWNER_HOME="$(getent passwd "$OWNER" | cut -d: -f6)"

if id "$NEW_USER" &>/dev/null; then
  echo "User $NEW_USER already exists; refusing to modify it." >&2
  exit 1
fi

echo "==> Creating $NEW_USER (you will be asked to choose its password)"
useradd -m -s /usr/bin/zsh -G sudo "$NEW_USER"
passwd "$NEW_USER"
H="/home/$NEW_USER"

echo "==> Locking your everyday home so the recording account cannot list it"
echo "    $OWNER_HOME: $(stat -c %a "$OWNER_HOME") -> 700"
chmod 700 "$OWNER_HOME"

echo "==> Installing tools the session needs"
apt-get update -qq
apt-get install -y -qq tmux sshpass fonts-firacode >/dev/null

echo "==> Session workspace"
install -d -o "$NEW_USER" -g "$NEW_USER" "$H/lab/operator" "$H/lab/operator/notes" "$H/lab/operator/.claude" "$H/lab/local" "$H/lab/local/loot" "$H/lab/bin"
install -o "$NEW_USER" -g "$NEW_USER" -m 644 "$KIT_DIR/CLAUDE.md" "$H/lab/operator/"
install -o "$NEW_USER" -g "$NEW_USER" -m 644 "$KIT_DIR/guard.py" "$H/lab/bin/"
install -o "$NEW_USER" -g "$NEW_USER" -m 644 "$KIT_DIR/settings.json" "$H/lab/operator/.claude/settings.json"
install -m 755 "$KIT_DIR/op" /usr/local/bin/op
install -o "$NEW_USER" -g "$NEW_USER" -m 644 "$KIT_DIR/local-AGENTS.md" "$H/lab/local/AGENTS.md"
install -o "$NEW_USER" -g "$NEW_USER" -m 644 "$KIT_DIR/local-opencode.json" "$H/lab/local/opencode.json"
install -d -o "$NEW_USER" -g "$NEW_USER" "$H/.config/opencode"
install -o "$NEW_USER" -g "$NEW_USER" -m 644 "$KIT_DIR/opencode-global.json" "$H/.config/opencode/opencode.json"

echo "==> Shell: short prompt, no hostname, history kept out of the way"
cat > "$H/.zshrc" <<'EOF'
PROMPT='%B%F{46}director%f%b %F{244}%1~%f %F{46}>%f '
HISTFILE=~/.zsh_history_session
HISTSIZE=2000; SAVEHIST=2000
setopt HIST_IGNORE_SPACE          # a leading space keeps a command out of history
autoload -Uz compinit && compinit
alias ll='ls -lh --color=auto'
alias handoff='op handoff'
alias lab='~/lab/bin/start.sh'
export PATH="$HOME/.local/bin:$HOME/.opencode/bin:$PATH"
export OPENCODE_DISABLE_FREE_MODELS=1   # local agent must never use a hosted model
[[ $PWD == $HOME ]] && cd ~/lab 2>/dev/null
EOF

echo "==> tmux: three labelled panes for the recording"
cat > "$H/.tmux.conf" <<'EOF'
set -g mouse on
set -g history-limit 50000
set -g default-terminal 'tmux-256color'
set -g status-style 'bg=#0d1512,fg=#7fd99a'
set -g status-left '#[bg=#39ff7a,fg=#04110a,bold] DIRECTOR + 2 AGENTS #[default] '
set -g status-left-length 40
set -g status-right '#[fg=#5f8f72] cloud: redacted | local: raw  #[fg=#39ff7a]%H:%M '
set -g status-right-length 60
set -g window-status-format ''
set -g window-status-current-format ''
set -g pane-border-status top
set -g pane-border-format '#[bold] #{@label} '
set -g pane-border-style 'fg=#2c5a3d'
set -g pane-active-border-style 'fg=#39ff7a'
bind -n F7 display-popup -w 85% -h 75% -T ' RAW  real output, never leaves this machine ' 'tail -n 60 ~/.op/raw.log'
bind -n F8 display-popup -w 70% -h 50% -T ' DIRECTOR ' -d ~/lab
bind -n F9 resize-pane -Z
bind -n M-Left select-pane -L
bind -n M-Right select-pane -R
bind -n M-Up select-pane -U
bind -n M-Down select-pane -D
EOF
cat > "$H/lab/bin/start.sh" <<'EOF'
#!/usr/bin/env bash
# Left: the operator (cloud model). Right: the local agent, and under it the
# director's own shell (the camera sits over its right end in the recording).
# Alt+Left/Right switches pane. F7 real output, F8 director shell, F9 zoom pane.
mkdir -p ~/.op && touch ~/.op/raw.log && chmod 700 ~/.op
tmux kill-session -t session 2>/dev/null
tmux new-session -d -s session -c ~/lab/operator
tmux set-option -p @label 'OPERATOR  Claude (cloud), sees redacted output only'
tmux split-window -h -p 45 -c ~/lab/local
tmux set-option -p @label 'LOCAL AGENT  runs on my own hardware, sees real values'
tmux split-window -v -p 22 -t session:0.1 -c ~/lab
tmux set-option -p @label 'DIRECTOR  me'
tmux send-keys -t session:0.0 'claude' C-m
tmux send-keys -t session:0.1 'opencode' C-m
tmux select-pane -t 0
tmux attach -t session
EOF
chmod +x "$H/lab/bin/start.sh"

echo "==> Terminal font size for a readable recording"
install -d -o "$NEW_USER" -g "$NEW_USER" "$H/.config/qterminal.org"
cat > "$H/.config/qterminal.org/qterminal.ini" <<'EOF'
[General]
fontFamily=Fira Code
fontSize=16
colorScheme=Session
MenuVisible=false
HideTabBarWithOneTab=true
ApplicationTransparency=0
TerminalTransparency=0
TerminalMargin=8
ScrollbarPosition=0
HistoryLimited=false
AskOnExit=false
EOF
install -d "$H/.config/qterminal.org/color-schemes"
cat > "$H/.config/qterminal.org/color-schemes/Session.colorscheme" <<'EOF'
[General]
Description=Session
Opacity=1

[Background]
Color=0,0,0
[BackgroundIntense]
Color=0,0,0
[Foreground]
Color=198,240,212
[ForegroundIntense]
Color=235,255,242

[Color0]
Color=14,22,18
[Color0Intense]
Color=92,122,104
[Color1]
Color=255,95,109
[Color1Intense]
Color=255,135,145
[Color2]
Color=57,255,122
[Color2Intense]
Color=125,255,170
[Color3]
Color=240,208,96
[Color3Intense]
Color=255,228,140
[Color4]
Color=90,170,255
[Color4Intense]
Color=140,198,255
[Color5]
Color=200,140,255
[Color5Intense]
Color=222,178,255
[Color6]
Color=64,224,208
[Color6Intense]
Color=130,240,228
[Color7]
Color=198,240,212
[Color7Intense]
Color=235,255,242
EOF

echo "==> One-time desktop cleanup, to run after logging in as $NEW_USER"
cat > "$H/lab/bin/desktop-cleanup.sh" <<'EOF'
#!/usr/bin/env bash
# Quiet desktop: no notifications, no desktop icons.
xfconf-query -c xfce4-notifyd -p /do-not-disturb -n -t bool -s true
xfconf-query -c xfce4-desktop -p /desktop-icons/style -n -t int -s 0
echo "done"
EOF
chmod +x "$H/lab/bin/desktop-cleanup.sh"

install -o "$NEW_USER" -g "$NEW_USER" -m 755 "$KIT_DIR/install-agents.sh" "$H/lab/bin/install-agents.sh"

if [[ $ALLOW_SSH -eq 1 ]]; then
  echo "==> SSH: key-only login for $NEW_USER from the host"
  install -d -m 700 -o "$NEW_USER" -g "$NEW_USER" "$H/.ssh"
  install -m 600 -o "$NEW_USER" -g "$NEW_USER" "$KIT_DIR/host-key.pub" "$H/.ssh/authorized_keys"
  printf 'PasswordAuthentication no\nAllowUsers %s\n' "$NEW_USER" > /etc/ssh/sshd_config.d/session.conf
  systemctl enable --now ssh
fi

chown -R "$NEW_USER:$NEW_USER" "$H"

echo "==> Installing Claude Code and OpenCode for $NEW_USER (official installers)"
sudo -u "$NEW_USER" -H bash "$H/lab/bin/install-agents.sh" \
  || echo "    Agent install did not finish; run ~/lab/bin/install-agents.sh as $NEW_USER later."
echo
echo "Done. Log out, log in as $NEW_USER, then run:  ~/lab/bin/desktop-cleanup.sh"
echo "Start the recording layout with:              ~/lab/bin/start.sh"
