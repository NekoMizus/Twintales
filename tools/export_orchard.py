"""Export either editable source with blender -b art/{Windmill,Orchard}.blend -P tools/export_orchard.py."""
from pathlib import Path

import bpy

out = Path(__file__).resolve().parents[1] / "game/orchard"
name = Path(bpy.data.filepath).stem
if name not in {"Windmill", "Orchard"}:
    raise ValueError("Open Windmill.blend or Orchard.blend first")
scene = bpy.context.scene
scene.frame_set(1)
if name == "Windmill":
    if not {"Mill door", "Sails", "Plaque"} <= set(scene.objects.keys()):
        raise ValueError("Missing windmill interaction meshes")
elif "Downs-col" not in scene.objects:
    raise ValueError("The terrain needs static collision")
atlas = bpy.data.images["Harvest.png" if name == "Windmill" else "Crops.png"]
(out / atlas.name).write_bytes(atlas.packed_file.data)

# The game binds materials by name. Leave packed textures in the source.
for obj in scene.objects:
    if obj.type == "MESH" and "Paint" not in obj.data.color_attributes:
        raise ValueError(f"Missing Paint on {obj.name}")
for material in bpy.data.materials:
    if material.node_tree:
        material.node_tree.nodes.clear()

bpy.ops.export_scene.gltf(
    filepath=str(out / f"{name}.glb"),
    export_format="GLB",
    use_active_scene=True,
    export_apply=True,
    export_cameras=False,
    export_lights=False,
    export_animations=name == "Windmill",
    export_animation_mode="ACTIONS",
    export_anim_slide_to_zero=True,
    export_vertex_color="NAME",
    export_vertex_color_name="Paint",
)
