# Grainform AI — architecture and scope

## Product goal
Web platform for CNC wood-carving relief generation: image-to-3D, text-to-3D, and multi-image-to-3D, with a browser viewer/editor, depth adjustments, background removal, front relief + flat back, and export suitable for CNC workflows. STL is geometry only: CAM software still generates machine-specific G-code and toolpaths.

## Two distinct output families
1. **2.5D CNC relief**: estimate a heightfield from a photo, produce a flat-backed closed mesh, scale in millimeters, export STL/GLB. This is the current GitHub MVP.
2. **Full 3D object**: Hunyuan3D family / other reconstruction backends generate object geometry; to make a CNC relief, the output must be oriented, projected/converted to a heightfield, backed, repaired, and validated. Full 3D does not automatically imply CNC-ready relief.

## Intended components
- Web frontend: upload, job queue, progress, gallery, Three.js viewer, parameter editor (planned).
- API: FastAPI endpoints for model catalog, upload, job status, downloads.
- Model adapters: isolated Python environments or containers per model family, version-pinned and tested.
- Geometry: mesh cleaning, watertightness, flat-back creation, physical sizing, optional relief inversion, STL/GLB export.
- Jobs: background queue and worker concurrency limited by GPU VRAM and memory.
- Deployment: Ubuntu server, GPU detection, model selection, optional Cloudflare Tunnel, systemd.
- Security: access control, upload limits, rate limiting, model licensing, token protection.

## Current repository reality
- Working code paths in repo: CPU/conditionally CUDA depth-estimation using Hugging Face Depth Anything V2, image-to-flat-backed relief, STL and GLB output, local FastAPI page, systemd installer.
- Not present: original React/Three.js professional editor, original Hunyuan inference source, production job queue, Hunyuan adapter, Hi3D adapter, text-to-3D, multi-photo reconstruction, background-removal module, CAM/toolpath generation.
- Existing server history is evidence of previous experiments, not proof that this GitHub repository contains those components.

## Recommended modular model interface (design only)
`prepare(image_or_images, options)` -> `infer(prepared, device)` -> `mesh_or_depth` -> `postprocess(target=relief|object)` -> `export(STL|GLB)`.
Each backend must declare its license, source commit/revision, GPU/CUDA requirements, RAM/VRAM estimate, output type, and readiness.

## Safety and quality gates
Verify STL watertightness, consistent normals, nonzero thickness, correct mm dimensions, flat back, geometry detail at CNC cutter scale, mesh self-intersections, and output preview. Never treat watertightness alone as CNC readiness.
