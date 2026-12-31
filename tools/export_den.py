"""Run blender -b art/Pip-Snoozing-Den-v4.blend -P tools/export_den.py from the root."""
from pathlib import Path

import bpy

out = Path(__file__).resolve().parents[1] / "game/den"
scene = bpy.context.scene
scene.frame_set(1)
atlas = bpy.data.images["Den-Paint.png"]
if not atlas.packed_file or atlas.size[:] != (256, 256):
    raise ValueError("Pack the original 256 x 256 Den-Paint.png")
(out / atlas.name).write_bytes(atlas.packed_file.data)

# Godot cannot extract rotation from a zero basis. Give hidden puffs a
# subpixel rest size without changing their timing or visible poses.
sleep = bpy.data.actions["den_sleep"]
for bag in sleep.layers[0].strips[0].channelbags:
    for curve in bag.fcurves:
        if curve.data_path == "scale":
            for key in curve.keyframe_points:
                key.co.y = max(0.0001, key.co.y)
            curve.update()

# Expose the detached actions to glTF through strips starting at frame one.
# Merge by action, since merging by NLA track loses the spiral's shape curve.
spiral = next(obj for obj in scene.objects if obj.type == "MESH" and obj.data.shape_keys)
for action in bpy.data.actions:
    for slot in action.slots:
        owner = (spiral.data.shape_keys if slot.target_id_type == "KEY"
                 else scene.objects[slot.name_display])
        data = owner.animation_data_create()
        data.action = None
        track = data.nla_tracks.new()
        track.name = action.name
        strip = track.strips.new(action.name, 1, action)
        strip.action_slot = slot
        track.mute = action.name != "den_sleep"

scene.frame_set(1)
for obj in scene.objects:
    if obj.parent is None:
        obj.name = "House"
    if obj.type != "MESH":
        continue
    mesh = obj.data
    mat = mesh.materials[0]
    if obj.name.startswith("Puff"):
        obj.name = "Snore" if "01" in obj.name else "Echo"
        mat.name = "Steam"
        ramp = next(n for n in mat.node_tree.nodes if n.type == "VALTORGB").color_ramp
        colors = mesh.color_attributes.new("DenShade", "FLOAT_COLOR", "POINT")
        bottom = min(v.co.z for v in mesh.vertices)
        height = max(v.co.z for v in mesh.vertices) - bottom
        for v in mesh.vertices:
            colors.data[v.index].color = ramp.evaluate((v.co.z - bottom) / height)
    else:
        obj.name = obj.name.replace("   •   ", " ")
        mat.name = "Cedar"
        # Keep the overbright highlights in Godot's normalized vertex colors.
        for point in mesh.color_attributes["DenShade"].data:
            r, g, b, mask = point.color
            point.color = (r / 2.2, g / 2.2, b / 2.2, mask)

# Only material names are needed for the shader bindings on import.
for material in bpy.data.materials:
    material.node_tree.nodes.clear()
bpy.ops.export_scene.gltf(
    filepath=str(out / "Den.glb"), export_format="GLB", use_active_scene=True,
    export_animation_mode="ACTIONS", export_merge_animation="ACTION", export_anim_slide_to_zero=True,
    export_frame_range=False, export_materials="EXPORT",
    export_vertex_color="NAME", export_vertex_color_name="DenShade",
)
