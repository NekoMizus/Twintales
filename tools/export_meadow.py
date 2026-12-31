"""Rebuild the Godot landscape from the project root.

blender -b art/Meadow.blend --python-exit-code 1 -P tools/export_meadow.py
"""
from pathlib import Path

import bpy

root = Path(__file__).resolve().parents[1]
scene = bpy.context.scene
# Godot derives concave shoreline collision from the suffix and binds materials by name.
turf = scene.objects.get("Turf-col")
if turf is None or turf.type != "MESH":
    raise ValueError("Keep the playable grass mesh named Turf-col")
material = turf.data.materials[0] if turf.data.materials else None
if material is None or material.name != "Clover":
    raise ValueError("Keep Clover on the first surface for Pip's landing effects")
if "Paint" not in turf.data.color_attributes or not turf.data.uv_layers:
    raise ValueError("The grass needs the Paint color attribute and tiled UVs")

bpy.ops.export_scene.gltf(
    filepath=str(root / "game/meadow/Meadow.glb"),
    export_format="GLB",
    use_active_scene=True,
    export_apply=True,
    export_animations=False,
    export_vertex_color="NAME",
    export_vertex_color_name="Paint",
)
