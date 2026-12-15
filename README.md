# Grainform AI — Fresh Server Installer

**Status: functional new CPU-based image-to-relief MVP; NOT the original Hunyuan3D/Hi3D production application.** This repo now contains the actual FastAPI web application, mesh exporter, dependency list, and installer. It can deploy without any old VPS backup.

## Documentation

- [Architecture and full product roadmap](docs/ARCHITECTURE.md)
- [Prior Hostinger / Runpod / Codex deployment history](docs/DEPLOYMENT_HISTORY.md)
- [Model comparison, licensing, CPU / GPU / VRAM planning](docs/MODELS_AND_HARDWARE.md)
- [Operations runbook and outstanding implementation checklist](docs/RUNBOOK.md)

## Install on a fresh Ubuntu server

```bash
git clone https://github.com/shazed-x/grainform-ai-deploy.git
cd grainform-ai-deploy
sudo bash install.sh
```

The installer downloads packages and the selected Hugging Face model **directly on the destination server**. The repository currently does not install the historical Hunyuan/Hi3D backends; those require model-specific verified implementations. It sets up a dedicated `grainform` system user, a systemd service, and optionally a Cloudflare Tunnel service.

### Model selection

1. **Depth Anything V2 Small** — `depth-anything/Depth-Anything-V2-Small-hf`, Apache-2.0.
2. **Depth Anything V2 Base** — `depth-anything/Depth-Anything-V2-Base-hf`, CC BY-NC 4.0 **noncommercial**.

Both are monocular depth estimation models, **not full image-to-3D generative models**. The MVP generates a closed flat-backed relief STL by mapping depth to a heightfield. No GPU is required, but CPU inference can be slow. The app now attempts CUDA if the installed PyTorch build and driver support it; GPU capability is not guaranteed by the installer. GPU acceleration, Hunyuan3D-2 Mini Turbo, Hunyuan3D-2.1, Hi3D v1.0, text-to-3D, and the professional browser editor are **not implemented** here.

### Cloudflare

For optional public access, create a remotely-managed tunnel and public hostname in Cloudflare Zero Trust. Route your hostname to `http://localhost:6868` (or the selected port). The installer prompts privately for the tunnel token and stores it in a root-only file. A tunnel token alone cannot automatically create or approve a DNS hostname.

### Check

```bash
systemctl status grainform
curl http://127.0.0.1:6868/health
journalctl -u grainform -n 100 --no-pager
systemctl status grainform-cloudflared
```

Open the configured Cloudflare hostname and upload a carving image. The app returns a watertight STL or GLB with a flat back. This is a basic relief approximation; always inspect geometry and toolpaths before CNC machining.

### Security and limitations

- The GitHub repository is currently **public**. Never commit secrets, passwords, or SSH keys.
- No old backup is required. It does **not** restore the original Grainform source code.
- Model packages are not pinned to exact lockfile hashes; validate the stack before production.
- The app has no authentication or rate limiting; restrict Cloudflare access before exposing it publicly.
- Generated STL files accumulate under `/var/lib/grainform/outputs` until cleaned up.
- Uploaded image size is limited to 12 MiB; image dimensions are reduced for inference.
