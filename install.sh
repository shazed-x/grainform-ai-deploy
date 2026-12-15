#!/usr/bin/env bash
set -Eeuo pipefail
umask 077
fail(){ echo "ERROR: $*" >&2; exit 1; }
log(){ echo "==> $*"; }
[[ "${EUID}" == 0 ]] || fail "Use sudo bash install.sh"
. /etc/os-release
[[ "$ID" == ubuntu ]] || fail "Ubuntu is required (24.04 recommended)"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
[[ -f "$ROOT/app/main.py" && -f "$ROOT/requirements.txt" ]] || fail "Clone the complete GitHub repository first"
echo 'Grainform AI — fresh-server installer (no backups)'
echo 'GPU-only deployment: NVIDIA CUDA GPU is required.'
command -v nvidia-smi >/dev/null 2>&1 || fail 'NVIDIA driver not detected. Install compatible driver and reboot first.'
nvidia-smi --query-gpu=name,memory.total,driver_version --format=csv,noheader || fail 'NVIDIA GPU is not available'
nvidia-smi --query-gpu=compute_cap --format=csv,noheader || true
cat <<'MENU'
Choose a VERIFIED depth-estimation model:
  1) Depth Anything V2 Small (Apache-2.0; default)
  2) Depth Anything V2 Base (CC BY-NC 4.0; NONCOMMERCIAL)
Hunyuan3D and Hi3D are not offered until their inference integrations are implemented and tested.
MENU
read -r -p 'Model [1]: ' choice
case "${choice:-1}" in
  1) model='depth-anything/Depth-Anything-V2-Small-hf';;
  2) model='depth-anything/Depth-Anything-V2-Base-hf'
     read -r -p 'This model has NONCOMMERCIAL licensing. Continue? [y/N] ' confirm
     [[ "$confirm" =~ ^[Yy]$ ]] || fail "Cancelled";;
  *) fail 'Unknown model';;
esac
read -r -p 'Local port [6868]: ' port
port="${port:-6868}"
[[ "$port" =~ ^[0-9]+$ ]] && ((10#$port >= 1024 && 10#$port <= 65535)) || fail 'Invalid port'
read -r -p 'Configure Cloudflare Tunnel now? [y/N]: ' use_cf
domain='demo.winzed.cfd'
if [[ "$use_cf" =~ ^[Yy]$ ]]; then
  log "Using configured public domain: $domain"
  printf 'Cloudflare remotely managed tunnel token (hidden): '
  IFS= read -r -s cf_token
  printf '\n'
  [[ -n "$cf_token" ]] || fail 'Token required'
fi
log 'Installing dependencies'
export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get -o DPkg::Lock::Timeout=180 install -y ca-certificates curl gnupg git python3 python3-venv python3-pip
log 'Creating dedicated service account'
id -u grainform >/dev/null 2>&1 || useradd --system --home-dir /opt/grainform --shell /usr/sbin/nologin grainform
install -d -m 0755 /opt/grainform
install -d -o grainform -g grainform -m 0750 /var/lib/grainform/outputs /var/cache/grainform
cp "$ROOT/requirements.txt" /opt/grainform/requirements.txt
install -d -m 0755 /opt/grainform/app
cp "$ROOT/app/main.py" /opt/grainform/app/main.py
# Install a CUDA-enabled PyTorch wheel based on the detected GPU and driver.
# CUDA 13.x requires recent drivers; CUDA 12.6 supports older architectures.
gpu_cc="$(nvidia-smi --query-gpu=compute_cap --format=csv,noheader | head -n1 | tr -d '[:space:]')"
driver_major="$(nvidia-smi --query-gpu=driver_version --format=csv,noheader | head -n1 | cut -d. -f1)"
[[ "$driver_major" =~ ^[0-9]+$ ]] || fail 'Cannot determine NVIDIA driver version'
if [[ "$gpu_cc" == 12.* ]]; then
  (( driver_major >= 580 )) || fail 'Blackwell GPU requires NVIDIA driver 580+ for the CUDA 13 build. Upgrade the driver and reboot.'
  torch_index='https://download.pytorch.org/whl/cu130'
elif (( driver_major >= 580 )); then
  torch_index='https://download.pytorch.org/whl/cu130'
elif (( driver_major >= 560 )); then
  torch_index='https://download.pytorch.org/whl/cu126'
else
  fail 'NVIDIA driver too old for supported CUDA PyTorch wheels; upgrade NVIDIA driver and reboot.'
fi
log "Installing PyTorch from $torch_index"
python3 -m venv /opt/grainform/.venv
/opt/grainform/.venv/bin/python -m pip install --upgrade pip
/opt/grainform/.venv/bin/python -m pip install torch --index-url "$torch_index"
/opt/grainform/.venv/bin/python -m pip install -r /opt/grainform/requirements.txt
log 'Checking PyTorch accelerator support'
/opt/grainform/.venv/bin/python -c 'import torch; assert torch.cuda.is_available(), "CUDA-enabled PyTorch unavailable: install a compatible GPU wheel before continuing"; x=torch.zeros(1,device="cuda"); print("GPU:", torch.cuda.get_device_name(0), "CUDA:",torch.version.cuda)'
# The installer runs with umask 077, which makes virtualenv directories private to root.
# The unprivileged grainform service must be able to traverse and execute the venv.
# No secrets or credentials are stored under /opt/grainform.
chmod -R a+rX /opt/grainform
log 'Downloading selected model directly from Hugging Face to server'
# Downloads on the server; no laptop network relay.
runuser -u grainform -- env HF_HOME=/var/cache/grainform GRAINFORM_HF_MODEL="$model" /opt/grainform/.venv/bin/python -c 'from transformers import pipeline; import os; pipeline("depth-estimation", model=os.environ["GRAINFORM_HF_MODEL"], device=0); print("Model downloaded")'
install -d -m 0700 /etc/grainform
printf 'GRAINFORM_HF_MODEL=%s\nHF_HOME=/var/cache/grainform\n' "$model" > /etc/grainform/app.env
chmod 0640 /etc/grainform/app.env
chown root:grainform /etc/grainform/app.env
if [[ "$(ps -p 1 -o comm= | tr -d '[:space:]')" == systemd ]] && [[ -d /run/systemd/system ]]; then
  deployment_mode=systemd
else
  deployment_mode=container
  log 'No systemd PID 1 detected: using container process launcher'
fi
if [[ "$deployment_mode" == systemd ]]; then
cat > /etc/systemd/system/grainform.service <<UNIT
[Unit]
Description=Grainform AI relief application
Wants=network-online.target
After=network-online.target
[Service]
User=grainform
Group=grainform
WorkingDirectory=/opt/grainform
EnvironmentFile=/etc/grainform/app.env
ExecStart=/opt/grainform/.venv/bin/uvicorn app.main:app --host 127.0.0.1 --port $port
Restart=on-failure
RestartSec=5
NoNewPrivileges=true
ProtectSystem=strict
ReadWritePaths=/var/lib/grainform /var/cache/grainform
[Install]
WantedBy=multi-user.target
UNIT
systemctl daemon-reload
systemctl enable --now grainform.service
else
  # Runpod-style containers have no systemd. Use a persistent shell launcher.
  install -d -m 0750 -o grainform -g grainform /var/lib/grainform
  cat > /usr/local/bin/grainform-start <<'LAUNCH'
#!/usr/bin/env bash
set -Eeuo pipefail
set -a
source /etc/grainform/app.env
set +a
cd /opt/grainform
exec /opt/grainform/.venv/bin/uvicorn app.main:app --host 127.0.0.1 --port "${GRAINFORM_PORT:-6868}"
LAUNCH
  chmod 0755 /usr/local/bin/grainform-start
  printf 'GRAINFORM_PORT=%s\n' "$port" >> /etc/grainform/app.env
  runuser -u grainform -- bash -c 'nohup /usr/local/bin/grainform-start >/var/lib/grainform/grainform.log 2>&1 </dev/null &'
fi
log 'Checking application health'
for i in $(seq 1 30); do
  if curl -fsS "http://127.0.0.1:$port/health"; then echo; break; fi
  sleep 2
done
curl -fsS "http://127.0.0.1:$port/health" >/dev/null || fail 'Application did not start; check journalctl -u grainform -n 100'
if [[ "$use_cf" =~ ^[Yy]$ ]]; then
  log 'Installing Cloudflare Tunnel'
  install -d -m 0755 /usr/share/keyrings
  curl -fsSL https://pkg.cloudflare.com/cloudflare-main.gpg | gpg --dearmor --yes -o /usr/share/keyrings/cloudflare-main.gpg
  printf 'deb [signed-by=/usr/share/keyrings/cloudflare-main.gpg] https://pkg.cloudflare.com/cloudflared %s main\n' "$VERSION_CODENAME" > /etc/apt/sources.list.d/cloudflared.list
  apt-get update
  apt-get -o DPkg::Lock::Timeout=180 install -y cloudflared
  printf '%s' "$cf_token" > /etc/grainform/cloudflared.token
  chmod 0600 /etc/grainform/cloudflared.token
  unset cf_token
  if [[ "$deployment_mode" == systemd ]]; then
  cat > /etc/systemd/system/grainform-cloudflared.service <<'UNIT'
[Unit]
Description=Grainform AI Cloudflare Tunnel
Wants=network-online.target
After=network-online.target
[Service]
User=root
ExecStart=/usr/bin/cloudflared tunnel --no-autoupdate run --token-file /etc/grainform/cloudflared.token
Restart=on-failure
RestartSec=5
NoNewPrivileges=true
ProtectSystem=strict
ReadOnlyPaths=/etc/grainform/cloudflared.token
[Install]
WantedBy=multi-user.target
UNIT
  systemctl daemon-reload
  systemctl enable --now grainform-cloudflared.service
  else
    nohup /usr/bin/cloudflared tunnel --no-autoupdate run --token-file /etc/grainform/cloudflared.token >/var/log/grainform-cloudflared.log 2>&1 </dev/null &
  fi
  echo "Configure Cloudflare public hostname $domain -> http://localhost:$port in your tunnel dashboard."
fi
echo
echo "SUCCESS: App running at http://127.0.0.1:$port"
if [[ "$deployment_mode" == systemd ]]; then
  echo 'Systemd service enabled on boot. Logs: journalctl -u grainform -f'
else
  echo 'Container process started. Logs: tail -f /var/lib/grainform/grainform.log'
  echo 'Container restarts require re-running /usr/local/bin/grainform-start (configure Runpod start command for persistence).'
fi
echo 'NOTE: This is a depth-based relief app, not the original Hunyuan3D full-mesh pipeline.'
