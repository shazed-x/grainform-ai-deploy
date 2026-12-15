#!/usr/bin/env bash
set -Eeuo pipefail
umask 077

fail() { printf 'ERROR: %s\n' "$*" >&2; exit 1; }
log() { printf '\n==> %s\n' "$*"; }
[[ "${EUID}" -eq 0 ]] || fail "Run as root: sudo bash install.sh"
[[ -r /etc/os-release ]] || fail "Cannot identify OS"
. /etc/os-release
[[ "${ID:-}" == "ubuntu" ]] || fail "This installer currently supports Ubuntu only"
[[ "${VERSION_ID:-}" == "24.04" ]] || printf 'Warning: Ubuntu %s is not the validated target (24.04).\n' "${VERSION_ID:-unknown}"

echo 'Grainform AI — GPU Deployment Setup'
if command -v nvidia-smi >/dev/null 2>&1; then
  nvidia-smi --query-gpu=name,memory.total,driver_version --format=csv,noheader || true
else
  printf 'WARNING: NVIDIA driver / nvidia-smi not detected. GPU inference will not work until drivers are installed.\n'
fi

cat <<'MENU'
Choose model profile:
  1) Hunyuan3D-2 Mini Turbo
  2) Hunyuan3D-2
  3) Hunyuan3D-2.1
  4) Hi3D v1.0 (experimental)
MENU
read -r -p 'Model [1]: ' choice
case "${choice:-1}" in
  1) model="hunyuan3d-2-mini-turbo" ;;
  2) model="hunyuan3d-2" ;;
  3) model="hunyuan3d-2.1" ;;
  4) model="hi3d-v1.0" ;;
  *) fail "Invalid model selection" ;;
esac

read -r -p 'Public domain (e.g. demo.example.com): ' domain
[[ "$domain" =~ ^[A-Za-z0-9]([A-Za-z0-9.-]*[A-Za-z0-9])?$ && "$domain" == *.* && "$domain" != *..* ]] || fail "Invalid domain"
read -r -p 'Local app port [6868]: ' port
port="${port:-6868}"
[[ "$port" =~ ^[0-9]+$ ]] && ((10#$port >= 1 && 10#$port <= 65535)) || fail "Invalid port"

printf 'Cloudflare remotely-managed Tunnel token (hidden input): '
IFS= read -r -s token
printf '\n'
[[ -n "$token" ]] || fail "Cloudflare Tunnel token is required"
[[ "$token" != *$'\n'* && "$token" != *$'\r'* ]] || fail "Invalid token"

log "Installing base packages"
export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y ca-certificates curl gnupg git rsync tmux python3 python3-venv python3-pip jq

log "Installing Cloudflare cloudflared from official apt repository"
install -d -m 0755 /usr/share/keyrings
curl -fsSL https://pkg.cloudflare.com/cloudflare-main.gpg | gpg --dearmor --yes -o /usr/share/keyrings/cloudflare-main.gpg
printf 'deb [signed-by=/usr/share/keyrings/cloudflare-main.gpg] https://pkg.cloudflare.com/cloudflared %s main\n' "$VERSION_CODENAME" > /etc/apt/sources.list.d/cloudflared.list
apt-get update
apt-get install -y cloudflared

log "Writing protected configuration"
install -d -m 0700 /etc/grainform
printf '%s' "$token" > /etc/grainform/cloudflared.token
chmod 0600 /etc/grainform/cloudflared.token
unset token
{
  printf 'GRAINFORM_MODEL=%q\n' "$model"
  printf 'GRAINFORM_DOMAIN=%q\n' "$domain"
  printf 'GRAINFORM_PORT=%q\n' "$port"
} > /etc/grainform/deploy.conf
chmod 0600 /etc/grainform/deploy.conf

log "Configuring Cloudflare Tunnel service"
cat > /etc/systemd/system/grainform-cloudflared.service <<'UNIT'
[Unit]
Description=Grainform AI Cloudflare Tunnel
Wants=network-online.target
After=network-online.target

[Service]
Type=simple
User=root
ExecStart=/usr/bin/cloudflared tunnel --no-autoupdate run --token-file /etc/grainform/cloudflared.token
Restart=on-failure
RestartSec=5
NoNewPrivileges=true
ProtectHome=true
ProtectSystem=strict
ReadOnlyPaths=/etc/grainform/cloudflared.token

[Install]
WantedBy=multi-user.target
UNIT
systemctl daemon-reload
systemctl enable --now grainform-cloudflared.service

printf '\nSetup scaffold complete.\nModel profile: %s\nDomain: %s\nApp port: %s\n' "$model" "$domain" "$port"
printf '\nIMPORTANT: No application or AI model has been installed yet.\n'
printf 'Import the existing Grainform AI source and validated model setup before starting inference.\n'
printf 'In Cloudflare Zero Trust, route %s to http://localhost:%s.\n' "$domain" "$port"
printf 'Tunnel status: systemctl status grainform-cloudflared --no-pager\n'
