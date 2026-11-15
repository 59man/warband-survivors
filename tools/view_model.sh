#!/bin/sh
# Opens a model in Blender to look at it from all sides.  Usage: tools/view_model.sh [name]   (default: spearman; city pieces as city/wall, city/keep, ...)
f="$(cd "$(dirname "$0")/.." && pwd)/assets/models/${1:-spearman}.glb"
[ -f "$f" ] || { echo "No such model: $f"; ls "$(dirname "$f")"/*.glb; exit 1; }
exec blender --python-expr "
import bpy
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath='$f')
for a in bpy.context.screen.areas if bpy.context.screen else []:
    if a.type == 'VIEW_3D':
        a.spaces[0].shading.type = 'MATERIAL'
"
