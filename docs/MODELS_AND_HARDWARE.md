# AI models, compute requirements, and licensing

**Planning reference, not benchmark data.** Exact VRAM/RAM requirements depend on revision, precision, resolution, attention kernels, CPU offloading, and batch size. Do not represent these estimates as official minimums. Verify upstream requirements and licenses before installation.

| Backend | Purpose | CPU only | Practical GPU planning | Status in this repo |
|---|---|---|---|---|
| Depth Anything V2 Small (HF) | Monocular depth → 2.5D relief | Yes, slow | GPU optional; ~4–8 GB VRAM planning | Implemented |
| Depth Anything V2 Base (HF) | Depth → relief | Yes, slower | GPU optional; ~6–10 GB VRAM planning | Implemented; noncommercial license |
| Hunyuan3D-2 Mini Turbo | Full image-to-3D geometry | Not recommended for practical use | ~16–24+ GB VRAM planning; version dependent | Previously used on Runpod, NOT integrated here |
| Hunyuan3D-2 | Full image-to-3D | Not recommended | ~24+ GB VRAM planning, backend dependent | Not integrated |
| Hunyuan3D-2.1 | Full image-to-3D / textured assets | Not recommended | ~24–32+ GB VRAM planning; verify exact pipeline | Not integrated |
| Hi3D v1.0 | Image-to-3D research backend | Unknown/unverified | Requirements need validation from exact upstream repo | Not integrated |
| Background removal (e.g., rembg) | Object mask | Often yes | Optional | Planned |
| Text-to-3D | Text prompt → geometry | Depends on selected model | Backend-specific | Planned |
| Multi-view 3D | Several photos → object | Depends on selected model | Backend-specific | Planned |

## Official upstream starting points
- Depth Anything V2 Small: https://huggingface.co/depth-anything/Depth-Anything-V2-Small-hf
- Depth Anything V2 Base: https://huggingface.co/depth-anything/Depth-Anything-V2-Base-hf
- Hunyuan3D-2: https://github.com/Tencent-Hunyuan/Hunyuan3D-2
- Hunyuan3D-2.1: https://github.com/Tencent-Hunyuan/Hunyuan3D-2.1
- Hi3D v1.0: **exact upstream repository and model revision must be verified before automating installation**.

## Licensing
- Depth Anything V2 Small HF is identified as Apache-2.0.
- Depth Anything V2 Base HF is identified as CC BY-NC 4.0: do not use commercially without permission.
- Hunyuan/Hi3D terms must be checked for each exact release and weight artifact. Open weights are not automatically unrestricted commercial licenses.

## CPU and GPU deployment
- Ubuntu 24.04, x86_64, Python 3.12 system baseline; individual GPU models may need isolated Python/CUDA versions.
- CPU relief: start with 8–16 GB RAM, 4+ vCPU, 20+ GB free disk; larger images/jobs require more.
- GPU model server: start with 32+ GB RAM, 8+ vCPU, 100+ GB disk and an NVIDIA GPU with model-appropriate VRAM. These are sizing targets, not guarantees.
- Blackwell support: use a compatible NVIDIA driver and PyTorch/CUDA wheel combination validated for the actual card. Do not blindly pin older CUDA/PyTorch from model README examples.
- The current requirements.txt installs PyTorch through pip; CUDA support is **not guaranteed** by detecting nvidia-smi. Verify `python -c 'import torch; print(torch.cuda.is_available())'` after install.
- Reserve extra storage for downloaded weights, Python wheels, Hugging Face cache, temporary meshes and outputs.

## Performance benchmarking checklist
Record GPU name/VRAM/driver, CPU/RAM, CUDA and torch versions, model revision, inference resolution, image preprocessing, wall time, peak VRAM, peak RAM, output STL size, watertight status, and detail quality. Do not generalize the reported ~489-second prior Mini Turbo run to other hardware.
