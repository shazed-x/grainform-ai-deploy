import io
import os
import tempfile
import threading
from pathlib import Path
from functools import lru_cache

import numpy as np
import trimesh
from PIL import Image, ImageOps
from fastapi import FastAPI, File, Form, HTTPException, UploadFile
from fastapi.responses import HTMLResponse, FileResponse
from fastapi.concurrency import run_in_threadpool
from transformers import pipeline

import torch

INFERENCE_LOCK = threading.Lock()
app = FastAPI(title="Grainform AI - Relief CNC")
MODEL = os.environ.get("GRAINFORM_HF_MODEL", "depth-anything/Depth-Anything-V2-Small-hf")
OUTPUT = Path("/var/lib/grainform/outputs")
OUTPUT.mkdir(parents=True, exist_ok=True)

@lru_cache(maxsize=1)
def depth_pipe():
    if not torch.cuda.is_available():
        raise RuntimeError("Grainform AI requires an NVIDIA CUDA GPU")
    return pipeline("depth-estimation", model=MODEL, device=0)

@app.get("/health")
def health():
    return {"ok": True, "model": MODEL, "cuda": torch.cuda.is_available(), "pipelines": ["depth-relief"], "formats": ["stl", "glb"]}

@app.get("/", response_class=HTMLResponse)
def index():
    return """<!doctype html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Grainform AI</title><style>body{background:#10191a;color:#eee;font:16px system-ui;max-width:650px;margin:8vh auto;padding:24px}input,button{margin:12px 0;padding:12px}button{background:#c6a16a;border:0;cursor:pointer}small{color:#aaa}</style></head><body><h1>Grainform AI</h1><p>Image → depth-estimated CNC relief → flat-backed STL</p><form action="/generate" method="post" enctype="multipart/form-data"><p><input name="image" type="file" accept="image/*" required></p><p>Relief depth (mm): <input name="depth_mm" type="number" value="8" min="1" max="40" step=".5"></p><p>Width (mm): <input name="width_mm" type="number" value="200" min="30" max="1000"></p><p>Format: <select name="output_format"><option value="stl">STL (CNC)</option><option value="glb">GLB (3D preview)</option></select></p><p><label><input type="checkbox" name="invert_depth" value="true"> Invert depth</label></p><button type="submit">Generate 3D</button></form><small>CPU-compatible proof of concept. Depth estimation is not a faithful reconstruction of intricate carvings.</small></body></html>"""

@app.post("/generate")
async def generate(image: UploadFile = File(...), depth_mm: float = Form(8), width_mm: float = Form(200), output_format: str = Form("stl"), invert_depth: bool = Form(False)):
    if output_format not in ("stl", "glb"):
        raise HTTPException(400, "Unsupported output format")
    if not (1 <= depth_mm <= 40 and 30 <= width_mm <= 1000):
        raise HTTPException(400, "Invalid dimensions")
    data = await image.read(12 * 1024 * 1024 + 1)
    if len(data) > 12 * 1024 * 1024:
        raise HTTPException(413, "Image too large")
    try:
        im = ImageOps.exif_transpose(Image.open(io.BytesIO(data))).convert("RGB")
        im.thumbnail((256, 256))
        with INFERENCE_LOCK:
            depth = await run_in_threadpool(lambda: depth_pipe()(im)["depth"].resize(im.size))
        z = np.asarray(depth, dtype=np.float32)
    except Exception as exc:
        raise HTTPException(422, f"Image or model error: {type(exc).__name__}")
    z -= z.min()
    z /= max(float(z.max()), 1e-6)
    if invert_depth:
        z = 1.0 - z
    h, w = z.shape
    if min(w, h) < 2:
        raise HTTPException(422, "Image too small")
    # Closed grid with front and back and four perimeter walls.
    dx = width_mm / (w - 1)
    dy = dx
    yy, xx = np.mgrid[:h, :w]
    top = np.column_stack((xx.ravel()*dx, yy.ravel()*dy, 1.0 + z.ravel()*depth_mm))
    bottom = top.copy()
    bottom[:, 2] = 0
    vertices = np.vstack((top, bottom))
    faces = []
    n = w*h
    for y in range(h-1):
        for x in range(w-1):
            a = y*w+x
            b = a+1
            c = a+w
            d = c+1
            faces.extend(((a,c,b),(b,c,d),(n+a,n+b,n+c),(n+b,n+d,n+c)))
    boundary = (
        list(range(w)) +
        [y*w+(w-1) for y in range(1,h)] +
        [(h-1)*w+x for x in range(w-2,-1,-1)] +
        [y*w for y in range(h-2,0,-1)]
    )
    for i,a in enumerate(boundary):
        b = boundary[(i+1)%len(boundary)]
        faces.extend(((a,b,n+a),(b,n+b,n+a)))
    mesh = trimesh.Trimesh(vertices=vertices, faces=np.asarray(faces), process=True)
    if not mesh.is_watertight:
        raise HTTPException(500, "Mesh validation failed")
    fd, path = tempfile.mkstemp(suffix="." + output_format, dir=str(OUTPUT))
    os.close(fd)
    mesh.export(path)
    return FileResponse(path, media_type=("model/stl" if output_format == "stl" else "model/gltf-binary"), filename="grainform-relief." + output_format)
