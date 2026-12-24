"""Cycles on the graphics card: `use_gpu(scene)`. Measured 2026-12-24, a whole town at 2560 x 1440 with 64 samples: 11 s, on the processor 80 s.

Needs the package hip-runtime-amd (AMD); without it, or with BLENDER_DEVICE=CPU, Cycles draws on the processor as before."""
import os

import bpy


def use_gpu(scene):
    p = bpy.context.preferences.addons["cycles"].preferences
    found = False
    if os.environ.get("BLENDER_DEVICE") != "CPU":
        p.compute_device_type = "HIP"
        p.refresh_devices()
        p.use_hiprt = False  # its start costs 20 s for each run of Blender
        for d in p.devices:
            d.use = d.type == "HIP" and "Radeon RX" in d.name  # not the small one inside the processor
            found = found or d.use
    scene.cycles.device = "GPU" if found else "CPU"
    scene.cycles.denoising_use_gpu = found
    print("CYCLES on", scene.cycles.device, flush=True)
