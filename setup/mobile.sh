#!/bin/bash
# Opt-in phone access. Tailnet authorization is deliberately user-owned.
set -euo pipefail
# Keep package/auth progress visible while the caller captures only pairing data.
exec 3>&1
exec 1>&2
if [ "$(id -u)" -ne 0 ]; then
  echo 'Run as root.' >&2
  exit 1
fi
if ! command -v tailscale >/dev/null; then
  # shellcheck disable=SC1091
  . /etc/os-release
  case "${VERSION_CODENAME:-}" in
    noble|resolute) codename="$VERSION_CODENAME" ;;
    *)
      echo "Unsupported Ubuntu codename for Tailscale: ${VERSION_CODENAME:-unknown}." >&2
      exit 1 ;;
  esac
  install -d -m 0755 /usr/share/keyrings
  curl --proto '=https' --tlsv1.2 -fsSL "https://pkgs.tailscale.com/stable/ubuntu/${codename}.noarmor.gpg" -o /usr/share/keyrings/tailscale-archive-keyring.gpg
  chmod 644 /usr/share/keyrings/tailscale-archive-keyring.gpg
  curl --proto '=https' --tlsv1.2 -fsSL "https://pkgs.tailscale.com/stable/ubuntu/${codename}.tailscale-keyring.list" -o /etc/apt/sources.list.d/tailscale.list
  apt-get -o DPkg::Lock::Timeout=120 update -qq
  DEBIAN_FRONTEND=noninteractive apt-get -o DPkg::Lock::Timeout=120 install -y tailscale
fi
systemctl enable --now tailscaled
if ! tailscale status --json | python3 -c 'import json,sys; sys.exit(json.load(sys.stdin).get("BackendState") != "Running")'; then
  echo 'Authorize this VM using the Tailscale link below, then rerun mobile if it times out.' >&2
  tailscale up --operator=agent --timeout=60s
fi
tailscale set --operator=agent
runuser -l agent -c 't3 pair --tailscale' >&3
