"""Optional Blender overlay. Run this file once from the Text Editor to toggle."""
import json
from pathlib import Path

import bpy

BASE = Path(bpy.data.filepath).parent
if BASE.name == "art":
    BASE = BASE.parent
TRACK = json.loads((BASE / "game" / "pip" / "face.json").read_text(encoding="utf-8"))
NAMES = TRACK["sprites"][1:] + TRACK["gaze"][1:]


def state(name, frame):
    if name in ("tail_sweep_walk", "tail_sweep_run"):
        name = "tail_sweep"
    elif name in ("tail_whip_walk", "tail_whip_run"):
        name = "tail_whip"
    if name not in TRACK["clips"]:
        return TRACK["neutral"]
    data = TRACK["clips"][name]
    sprites = data["sprites"][0][1:]
    for key, *values in data["sprites"]:
        if key > frame:
            break
        sprites = values
    gaze = data["gaze"][0][1:]
    for i, (key, *values) in enumerate(data["gaze"]):
        if key > frame:
            if i:
                prev = data["gaze"][i - 1][0]
                t = (frame - prev) / (key - prev)
                gaze = [a + t * (b - a) for a, b in zip(gaze, values)]
            break
        gaze = values
    return sprites + gaze


def apply(name=None, frame=1):
    material = bpy.data.objects["Head"].data.materials[0]
    sockets = material.node_tree.nodes["Act"].inputs
    for key, value in zip(NAMES, state(name, frame), strict=True):
        socket = sockets[key]
        socket.default_value = int(value) if socket.type == 'INT' else value
    material.node_tree.update_tag()
    material.update_tag()


def pip_v8_face_overlay(scene, *_):
    rig = scene.objects.get("Pip_Rig")
    if not rig:
        return
    action = rig.animation_data and rig.animation_data.action
    if not action:
        apply()
        return
    length = action.frame_end - 1
    t = max(0, scene.frame_current_final - 1)
    apply(action.name, 1 + (t % length if action.use_cyclic else min(t, length)))


if __name__ == "__main__":
    handlers = bpy.app.handlers.frame_change_pre
    old = [h for h in handlers if h.__name__ == pip_v8_face_overlay.__name__]
    for h in old:
        handlers.remove(h)
    if old:
        apply()
    else:
        handlers.append(pip_v8_face_overlay)
        pip_v8_face_overlay(bpy.context.scene)
