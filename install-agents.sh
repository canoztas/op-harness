#!/usr/bin/env bash
# Run once as the recording user. Installs the two agents from their official
# installers if they are missing. Signing in to Claude is done by you afterwards.
set -euo pipefail
export PATH="$HOME/.local/bin:$HOME/.opencode/bin:$PATH"

if command -v claude >/dev/null; then
  echo "Claude Code: already installed ($(claude --version 2>/dev/null | head -1))"
else
  echo "==> Installing Claude Code"
  curl -fsSL https://claude.ai/install.sh | bash
fi

if command -v opencode >/dev/null; then
  echo "OpenCode: already installed ($(opencode --version 2>/dev/null | head -1))"
else
  echo "==> Installing OpenCode"
  curl -fsSL https://opencode.ai/v2/install | bash
fi

grep -q 'opencode/bin' ~/.zshrc || echo 'export PATH="$HOME/.local/bin:$HOME/.opencode/bin:$PATH"' >> ~/.zshrc
echo
echo "Next: run 'claude' once in ~/lab/operator and sign in."
