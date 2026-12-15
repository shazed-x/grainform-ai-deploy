# Grainform AI — Reusable GPU Server Deployment

Interactive, reproducible deployment scaffold for the Grainform AI CNC wood-relief platform.

> **Status:** Installer scaffold. The private application source, its exact dependency lockfiles, and model-specific inference adapters have **not** been imported from the existing server. This repository does not yet constitute a complete working deployment.

## Quick start (Ubuntu 24.04, NVIDIA GPU recommended)

```bash
git clone https://github.com/shazed-x/grainform-ai-deploy.git
cd grainform-ai-deploy
sudo bash install.sh
```

The installer prompts for a model, domain, and Cloudflare Tunnel token. It checks NVIDIA drivers, installs common system packages, sets up the Cloudflare Tunnel service, and writes a protected local configuration file. **It does not install arbitrary model weights or start an absent application.** The selected model is recorded for the app integration stage.

### Supported selection profiles
- Hunyuan3D-2 Mini Turbo (previously tested)
- Hunyuan3D-2
- Hunyuan3D-2.1
- Hi3D v1.0 (experimental; requires verified inference integration)

These are configuration choices, not claims that each model has been tested on every GPU.

### Cloudflare
Create a **remotely managed tunnel** in Cloudflare Zero Trust, add a public hostname routing to `http://localhost:6868`, then paste the tunnel token when prompted. A hostname is *not* automatically created by this installer; configure its DNS/route in Cloudflare.

### Security
Never commit tunnel tokens, passwords, private keys, datasets, generated STL files, or model weights. The token is stored only on the target server in `/etc/grainform/cloudflared.token` (root-only permissions). The installer never asks for SSH passwords. Rotate any previously exposed credentials.

### Existing deployment
The prior Hostinger backup is not included. Import reviewed application source and lockfiles separately, excluding secrets, logs, virtual environments, cached weights and user-generated outputs. Model installation and service start must be implemented and tested against that source.

### Portability
Tested target **assumption**: Ubuntu 24.04. GPU drivers and CUDA/PyTorch versions must be selected for the actual GPU and verified against the model's dependency requirements. This installer intentionally does not replace working GPU drivers automatically.

### Laptop bandwidth
Run the installer on the destination server. Downloading models and packages then uses that server's network. For restoring the Hostinger backup, use direct server-to-server SSH/rsync, not a tunnel through your laptop.
