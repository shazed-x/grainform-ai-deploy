# Fresh-server operations runbook

## Fresh Ubuntu installation — no backup
```bash
sudo apt-get update
sudo apt-get install -y git
git clone https://github.com/shazed-x/grainform-ai-deploy.git
cd grainform-ai-deploy
sudo bash install.sh
```
Prompts: depth model, local port (default 6868), whether to use Cloudflare Tunnel, public hostname, hidden tunnel token. The selected model is downloaded on the destination server from Hugging Face.

## Health and troubleshooting
```bash
sudo systemctl status grainform --no-pager
sudo journalctl -u grainform -n 100 --no-pager
curl -fsS http://127.0.0.1:6868/health
sudo systemctl status grainform-cloudflared --no-pager
sudo journalctl -u grainform-cloudflared -n 100 --no-pager
nvidia-smi
/opt/grainform/.venv/bin/python -c 'import torch; print(torch.__version__, torch.cuda.is_available())'
```
Cloudflare remotely managed tunnel: configure public hostname to `http://localhost:6868` in Zero Trust. The installer cannot create DNS routes using only a tunnel token.

## Direct transfer only, if manually moving historic files
From **Runpod**, never Kali:
```bash
tmux new -s transfer
rsync -a --partial --info=progress2 root@72.61.149.67:/root/grainform-backup/ /root/grainform/
```
Requires SSH authentication from Runpod to Hostinger. This command is **not** part of the fresh installer.

## Recovery
```bash
sudo systemctl restart grainform
sudo journalctl -u grainform -f
sudo systemctl restart grainform-cloudflared
```

## Security before production
- Restrict the Cloudflare hostname with Access authentication.
- Add API authentication, per-user quotas, file cleanup, job timeouts, rate limiting, upload validation and storage limits.
- Rotate exposed passwords and tunnel tokens.
- Avoid running arbitrary model code without reviewing the upstream repo/revision.
- Keep model caches, outputs, backups and credentials outside Git.
- Test outputs with CAM simulation and human review before machining.

## Missing features checklist
- [ ] Import original Grainform frontend/backend from source, review secrets
- [ ] Implement and test Hunyuan3D-2 Mini Turbo adapter
- [ ] Implement and test Hunyuan3D-2.1 adapter in isolated runtime
- [ ] Verify exact Hi3D source and integrate
- [ ] Add text-to-3D and multi-image pipelines
- [ ] Add background removal
- [ ] Add Three.js editor, depth sculpting and real-time preview
- [ ] Add GPU job queue and progress tracking
- [ ] Add production authentication, billing/credits, rate limits
- [ ] Add automated model-specific hardware checks and install tests
- [ ] Add CI smoke tests and CNC geometry validation
