#!/bin/bash
# Runs as agent. Installs missing coding CLIs where their own updaters can
# replace them; an installed tool is left to its updater.
set -euo pipefail
export PATH="$HOME/.local/bin:$HOME/.grok/bin:$PATH"
npm config set prefix "$HOME/.local"
# Migrate legacy OpenCode v1 (opencode-ai) to v2 (@opencode/cli) without EEXIST conflicts.
if [ -d "$HOME/.local/lib/node_modules/opencode-ai" ]; then
  echo 'Migrating OpenCode v1 (opencode-ai) to v2 (@opencode/cli)…'
  npm uninstall -g opencode-ai
  rm -f "$HOME/.local/bin/opencode"
fi
missing=()
t3_installed=false
for entry in t3:t3 opencode:@opencode/cli; do
  if [ ! -x "$HOME/.local/bin/${entry%%:*}" ]; then
    missing+=("${entry#*:}@latest")
    [ "${entry%%:*}" != t3 ] || t3_installed=true
  fi
done
if [ "${#missing[@]}" -gt 0 ]; then
  echo "Installing ${missing[*]}…"
  # NodeSource includes matching headers, so native addons need no extra download.
  npm_package_config_node_gyp_nodedir=/usr npm install -g "${missing[@]}"
  if [ "$t3_installed" = true ]; then
    # Warm T3's self-contained runtime archive before health checks enforce a short timeout.
    "$HOME/.local/bin/t3" --version >/dev/null
  fi
fi
vendor_install() {
  local name="$1" command="$2" url="$3" script
  [ -x "$command" ] && return 0
  echo "Installing $name with its official installer…"
  script="$(mktemp)"
  # Download completely before running so a truncated script never executes.
  if ! curl --proto '=https' --tlsv1.2 --fail --silent --show-error --location --retry 3 --connect-timeout 15 --max-time 300 "$url" -o "$script"; then
    rm -f "$script"
    echo "$name installer download failed." >&2
    return 1
  fi
  bash "$script" </dev/null || { rm -f "$script"; echo "$name installer failed." >&2; return 1; }
  rm -f "$script"
  [ -x "$command" ] || { echo "$name installer finished without $command." >&2; return 1; }
}
CODEX_NON_INTERACTIVE=1 vendor_install 'Codex CLI' "$HOME/.local/bin/codex" https://chatgpt.com/codex/install.sh
vendor_install 'Claude Code' "$HOME/.local/bin/claude" https://claude.ai/install.sh
vendor_install 'Antigravity CLI' "$HOME/.local/bin/agy" https://antigravity.google/cli/install.sh
vendor_install 'Cursor CLI' "$HOME/.local/bin/cursor-agent" https://cursor.com/install
vendor_install 'Grok Build' "$HOME/.grok/bin/grok" https://x.ai/cli/unified/install.sh
