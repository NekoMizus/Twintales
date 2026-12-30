"""Export the active RatRig gait from Rat.blend alongside Pip's test player."""
from pathlib import Path

import bpy

scene = bpy.context.scene
rig = scene.objects["RatRig"]
rat = scene.objects["Pepper"]
out = Path(bpy.data.filepath).parent / "game/rat/Rat.glb"
action = rig.animation_data.action
if action.name != "scurry" or action.frame_range[:] != (1, 17) or scene.render.fps != 30:
    raise ValueError("Expected the 16-frame scurry cycle at 30 fps")
for tick in range(65):
    scene.frame_set(1 + tick // 4, subframe=(tick % 4) / 4)
    mesh = rat.evaluated_get(bpy.context.evaluated_depsgraph_get()).data
    floor = min(v.co.z for v in mesh.vertices)
    area = min(t.area for t in mesh.loop_triangles)
    if abs(floor) > .0001 or area < 1e-8:
        raise ValueError(f"Tick {tick}: floor {floor}, minimum triangle area {area}")
print(len(mesh.loop_triangles), "triangles,", len(rig.pose.bones), "bones")
scene.frame_set(1)
for obj in scene.objects:
    obj.select_set(obj in (rat, rig))
bpy.ops.export_scene.gltf(
    filepath=str(out), use_selection=True, export_format="GLB", export_materials="NONE",
    export_vertex_color="NAME", export_vertex_color_name="Fur",
    export_rest_position_armature=True, export_animations=True, export_animation_mode="ACTIONS",
    export_force_sampling=True, export_anim_slide_to_zero=True,
)
