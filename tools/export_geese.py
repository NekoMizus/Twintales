"""Export the two officers from art/Geese.blend, centered on their feet."""
import json
from pathlib import Path
from struct import unpack_from
from tempfile import TemporaryDirectory

import bpy
from mathutils import Matrix


OUT = Path(__file__).resolve().parents[1] / "game/geese"
SCENE = bpy.context.scene


def export(name):
    rig = SCENE.objects[name + "Rig"]
    model = SCENE.objects[name + " model"]
    rig.matrix_basis = Matrix.Identity(4)
    for obj in SCENE.objects:
        obj.select_set(obj in (model, rig))
    bpy.context.view_layer.objects.active = rig
    actions = {track.name: track.strips[0].action for track in rig.animation_data.nla_tracks}
    for clip, action in actions.items():
        rig.animation_data.action = action
        for frame in range(1, int(action.frame_range[1]) + 1):
            SCENE.frame_set(frame)
            mesh = model.evaluated_get(bpy.context.evaluated_depsgraph_get()).data
            floor = min(v.co.z for v in mesh.vertices)
            if floor < -.001 or min(t.area for t in mesh.loop_triangles) < 1e-8:
                raise ValueError(f"{clip} frame {frame}, floor {floor}")
    rig.animation_data.action = None
    for bone in rig.pose.bones:
        bone.matrix_basis = Matrix.Identity(4)
    SCENE.frame_set(1)
    with TemporaryDirectory() as temp:
        path = Path(temp) / (name + ".glb")
        bpy.ops.export_scene.gltf(
            filepath=str(path), export_format="GLB", use_selection=True,
            export_vertex_color="NAME", export_vertex_color_name="Light",
            export_rest_position_armature=True, export_animation_mode="ACTIONS", export_anim_single_armature=False,
            export_force_sampling=True, export_anim_slide_to_zero=True,
            export_optimize_animation_size=False)
        data = path.read_bytes()
        gltf = json.loads(data[20:20 + unpack_from("<I", data, 12)[0]])
        clips = {a["name"] for a in gltf["animations"]}
        if clips != actions.keys():
            raise ValueError(f"Unexpected animations for {name}: {clips}")
        (OUT / path.name).write_bytes(data)


for officer in ("Bills", "Wills"):
    export(officer)
