# Previous infrastructure and deployment history

This file summarizes reported previous work. **Not a live inspection** of either server or a transcript of Codex execution.

## Hostinger VPS (previous environment)
- Ubuntu 24.04 LTS, 8 vCPU, 32 GB RAM, 200 GB SSD (reported in earlier planning).
- SSH: root@72.61.149.67 (historical; may change).
- Backup path: /root/grainform-backup/; reported size ~16.4 GB.
- Prior CPU-only relief demo considered Python depth estimation, Blender/server-side mesh processing, and export.
- This repository's fresh-install path does NOT depend on Hostinger or the backup.

## Runpod GPU (previous environment)
- Earlier test: three GTX 1660 Ti GPUs running Hunyuan3D-2 Mini Turbo; reported successful watertight STL with flat-back workflow, ~489 seconds for one run; visual fine detail required improvement.
- Later selected GPU: NVIDIA RTX PRO 4500 Blackwell with 32 GB VRAM (reported).
- Historical access: SSH to root@107.203.190.7 port 40200, with HostKeyAlias used in previous sessions.
- Historical public demo: https://demo.winzed.cfd; local app port 6868; Cloudflare Tunnel.
- Prior application stack was described as React/Three.js frontend and FastAPI backend.
- A separate Runpod backup script was previously used to archive source/models/configuration, including potentially sensitive data.

## Codex and transfer history
- Earlier attempted rsync via Kali SSH forwarding/tunnel; reported slow throughput and laptop bandwidth consumption.
- Desired correction: direct server-to-server SSH/rsync, initiated on Runpod, without laptop relay.
- A direct SSH BatchMode probe to Hostinger failed authentication (does not prove password login is disabled).
- SSH key setup and tmux-based rsync were recommended. **No evidence here verifies a completed transfer or a finished restored deployment.**
- Historical credentials and passwords must never be copied into this repo.

## Important boundaries
- No credentials, private keys, Cloudflare tunnel tokens, or live backup archives are stored here.
- Fresh server setup must pull code/packages/model weights from their official hosts using **the server's own network**.
- The GitHub MVP is not the original full Runpod deployment; importing and reviewing original application source is a separate task.
