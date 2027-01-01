"""Export art/Pip-v8.blend or a variant built with tails.py, sampling in memory."""
from pathlib import Path
from tempfile import TemporaryDirectory
import json
import struct

import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

BASE = Path(bpy.data.filepath).parent
GAME = Path(__file__).resolve().parents[1] / "game"
OUT = GAME / "pip"
SCENE = bpy.context.scene
RIG = SCENE.objects["Pip_Rig"]
TURNS = ("crouch_turn_left", "crouch_turn_right")
SWEEPS = ("tail_sweep", "tail_sweep_walk", "tail_sweep_run")
MOVING_WHIPS = ("tail_whip_walk", "tail_whip_run")
COAT = ("coat_struggle", "coat_release")
LOOPS = dict(idle=60, walk=24, run=16, fall=24, crouch=48, crawl=20, flight=24,
             **dict.fromkeys(TURNS, 12))
PERIOD = dict(LOOPS, talisman_dance=75, kitsunebi=12, coat_struggle=42, coat_release=42,
              idle_fidget=54, skid=26, jump=12, land=18, hurt=23, celebrate=48,
              ground_pound=16, ground_pound_land=18, tail_whip=20, dive=18, roll=22, air_kick=16,
              crouch_down=9, somersault=42, somersault_land=20, **dict.fromkeys(SWEEPS + MOVING_WHIPS, 20))
FULL_CLEARANCE = {"talisman_dance", "kitsunebi", "dive", "roll", "crouch_down", "crouch", "somersault", "somersault_land", "air_kick",
                  "flight", "crawl", *SWEEPS, *MOVING_WHIPS, *TURNS, *COAT}
BRUSH_CLEARANCE = FULL_CLEARANCE | {"tail_whip"}
Y_UP = Matrix.Rotation(-1.5707963267948966, 4, 'X')


def check(condition, message):
    if not condition:
        raise ValueError(message)


def reset():
    RIG.animation_data.action = None
    for p in RIG.pose.bones:
        p.matrix_basis = Matrix.Identity(4)
    SCENE.frame_set(1)


def geometry(name):
    obj = SCENE.objects[name].evaluated_get(bpy.context.evaluated_depsgraph_get())
    points = [obj.matrix_world @ v.co for v in obj.data.vertices]
    triangles = [tuple(t.vertices) for t in obj.data.loop_triangles]
    return BVHTree.FromPolygons(points, triangles, all_triangles=True), triangles, points


def check_clearance(name, ticks):
    """Check floor clearance and limb separation between the authored keys."""
    contacts = {
        "ground_pound_land": (0,), "tail_whip": (0, 14, ticks),
        "tail_whip_walk": (0, 4, 14, ticks), "tail_whip_run": (0, 3, 14, 16),
        "tail_sweep_run": (0, 3, 14, 16), "somersault": (0, ticks), "dive": (0,), "roll": (12,),
    }
    paw_contact = {"dive": ticks, "roll": 0}.get(name)
    for i in range(ticks*8+1):
        SCENE.frame_set(i//8+1, subframe=i%8/8)
        label = f"{name} frame {1+i/8}"
        body, triangles, points = geometry("Varsity • shorts • legs")
        bottom = min(v.z for v in points)
        check(bottom >= -0.0001, f"Body below floor at {label}")
        if name == "talisman_dance":
            # Only turn toward the camera and back while both shoes are clear.
            t = i / 8
            if 5 < t < 15 or 60 < t < 71:
                check(bottom > 0, f"Grounded during turn at {label}")
            else:
                start = 148 if 17 < t < 26 or 45 < t < 57 else 105
                check(all(abs(v.z) < 0.002 for v in points[start:start+7]), f"Lost support at {label}")
        elif name == "tail_sweep":
            check(all(abs(v.z) < 0.002 for v in points[148:155]), f"Pivot lifted at {label}")
        elif name == "tail_sweep_walk":
            check(bottom < 0.002, f"Lost walking support at {label}")
        elif name in ("crouch_down", "crouch", "somersault_land", "kitsunebi", *TURNS, *COAT):
            half_cycle = ticks * 8 // 2
            for side, start in enumerate((105, 148)):
                phase = i - half_cycle * side
                if name in TURNS and 0 < phase < half_cycle:
                    if phase == half_cycle // 2:
                        check(min(v.z for v in points[start:start+7]) > 0.03,
                              f"Missing step at {label}")
                    continue
                check(all(abs(v.z) < 0.002 for v in points[start:start+7]),
                      f"Unplanted sole at {label}")
        elif i/8 in contacts.get(name, ()):
            check(bottom < 0.002, f"Missing contact at {label}")
        if name == "crawl":
            # Diagonal support pairs exchange at frames 1, 11 and 21.
            knee = 117 if i < 80 else 74
            check(abs(points[knee].z) < 0.002, f"Unplanted knee at {label}")
        brushes = []
        paws = []
        for side in ("L", "R"):
            for part, meshes in (("Brush.", brushes), ("Sleeve and paw.", paws)):
                if part == "Brush." and SCENE.get("tail_count") == 1:
                    continue  # The center brush is checked by check_fan.
                mesh, _, vertices = geometry(part + side)
                meshes.append(mesh)
                height = min(v.z for v in vertices)
                check(height >= -0.0001, f"{part}{side} below floor at {label}")
                if name in SWEEPS and part == "Brush." and 6*8 <= i <= 13*8:
                    check(height < 0.01, f"High brush at {label}")
                supporting = name == "crawl" and side == ("L" if i < 80 else "R")
                if part == "Sleeve and paw." and (i/8 == paw_contact or supporting):
                    check(height < 0.002, f"Missing paw contact at {label}")
                # The legs and sneakers start at vertex 69, below the shorts.
                check(all(max(triangles[j]) < 69 for _, j in mesh.overlap(body)),
                      f"{part}{side} intersects legs at {label}")
        if name in FULL_CLEARANCE:
            # Hair and ears also pass close to the floor during the inversion.
            for obj in SCENE.objects:
                if obj.type == "MESH" and not obj.name.startswith(("Varsity", "Brush.", "Sleeve")):
                    mesh, _, vertices = geometry(obj.name)
                    check(min(v.z for v in vertices) >= -0.0001, f"{obj.name} below floor at {label}")
                    if name in ("flight", "crawl", "air_kick", "talisman_dance", *SWEEPS, *MOVING_WHIPS, *COAT):
                        check(not any(tail.overlap(mesh) for tail in brushes),
                              f"Brush in {obj.name} at {label}")
                    if obj.name == "Head":
                        check(not any(paw.overlap(mesh) for paw in paws), f"Paw in head at {label}")
        if name in BRUSH_CLEARANCE:
            check(not any(tail.overlap(paw) for tail in brushes for paw in paws),
                  f"Paw in brush at {label}")
            if brushes:
                check(not brushes[0].overlap(brushes[1]), f"Brushes intersect at {label}")


def check_fan(name, ticks):
    """Catch floor, shoe and tip contacts at 240 Hz in the derived rigs."""
    brushes = [obj.name for obj in SCENE.objects if obj.name.startswith("Brush.")]
    for i in range(8*ticks + 1):
        SCENE.frame_set(1 + i//8, subframe=i%8/8)
        body, legs, _ = geometry("Varsity • shorts • legs")
        hair = [geometry(n)[0] for n in ("Head", "S curl.L")]
        for part in brushes:
            label = f"{part}, {name} frame {1+i/8}"
            mesh, rings, points = geometry(part)
            check(min(v.z for v in points) >= -0.0001, "Brush below floor: " + label)
            check(not any(mesh.overlap(obj) for obj in hair), "Hair or head: " + label)
            # The base nestles against the hips during the tuck. Check
            # the full brush against both shoes, and the belly and tip against legs.
            for j, k in mesh.overlap(body):
                if max(legs[k]) >= 69:
                    shoe = any(95 <= v < 112 or v >= 138 for v in legs[k])
                    check(not shoe and min(rings[j]) < 18, "Brush in leg: " + label)


def probes():
    """Independent armature-space landmarks for the Godot round trip."""
    reset()
    _, _, body = geometry("Varsity • shorts • legs")
    soles = [[list(Y_UP @ v) for v in body[i:i+7]] for i in (105, 148)]
    result = {"soles": soles, "clips": {}}
    for name, ticks in PERIOD.items():
        action = bpy.data.actions[name]
        check(action.frame_range[:] == (1, ticks+1) and action.use_cyclic == (name in LOOPS), name)
        RIG.animation_data.action = action
        if SCENE.get("tail_count", 2) != 2:
            check_fan(name, ticks)
        if name == "run" and SCENE.get("tail_count") != 1:
            for i in range(ticks*8+1):
                SCENE.frame_set(i//8+1, subframe=i%8/8)
                tail, _, _ = geometry("Brush.L")
                legs, triangles, _ = geometry("Varsity • shorts • legs")
                check(all(max(triangles[j]) < 74 for _, j in tail.overlap(legs)),
                      f"Left ankle contact, run {1+i/8}")
        if name in BRUSH_CLEARANCE or name in ("ground_pound", "ground_pound_land"):
            check_clearance(name, ticks)
        poses = {}
        samples = {0, ticks//2, ticks}
        if name == "talisman_dance":
            samples.update((5, 10, 15, 21, 31, 41, 52, 60, 65, 71))
        elif name in COAT:
            samples.update((3, 5, 6, 15, 18, 23, 28, 30, 34))
        elif name == "kitsunebi":
            samples.update((2, 4, 4.5, 8, 10))  # Draw, elbow, release, hold and recover
        elif name in TURNS:
            samples.update((1, 3, 5, 7, 9, 11))  # Push, pass and catch on each side
        elif name == "crawl":
            samples.update((2, 5, 8, 12, 15, 18))  # Lift, pass and reach on each side
        elif name == "flight":
            samples.update((3, 6, 9, 15, 18, 21))  # Quarter turns of both revolutions
        elif name == "air_kick":
            samples.update((2, 3, 6, 9, 11, 13))  # Chamber, snap, overhead, hook and recovery
        elif name == "somersault":
            samples.update((5, 14, 19, 26, 30))  # Arch, tuck, inversion, unfold, reach
        elif name == "somersault_land":
            samples.update((3, 5, 13))  # Compression, plant, tail flick
        elif name == "crouch_down":
            samples.update((2, 6))  # Halfway down, ear follow-through
        elif name == "ground_pound":
            samples.update((5, 12))  # Inverted, drop
        elif name == "ground_pound_land":
            samples.update((2, 7))  # Compression, plant
        elif name in SWEEPS + MOVING_WHIPS:
            samples.update((3, 6, 8, 13, 14, 17))  # Coil, arc, shoe plant and recovery
        elif name == "tail_whip":
            samples.update((3, 8, 14))  # Wind-up, first brush, plant
        elif name == "dive":
            samples.update((2, 16))  # Push, brace
        elif name == "roll":
            samples.update((3, 5, 12))  # Tuck, inversion, plant
        for tick in sorted(samples):
            SCENE.frame_set(int(tick)+1, subframe=tick%1)
            poses[str(tick)] = {
                b.name: [round(x, 7) for row in (Y_UP @ b.matrix)[:3] for x in row]
                for b in RIG.pose.bones if b.bone.use_deform
            }
        result["clips"][name] = poses
        reset()
    return result


def sample_half_frames():
    # Double key times and fps together. This keeps authored seconds and the
    # closing pose, with evaluated IK on every 60 Hz physics tick.
    SCENE.render.fps = 60
    for a in bpy.data.actions:
        curves = a.layers[0].strips[0].channelbag(a.slots[0]).fcurves
        for curve in curves:
            for key in curve.keyframe_points:
                key.handle_left.x *= 2
                key.co.x *= 2
                key.handle_right.x *= 2
            curve.update()
        if a.use_frame_range:
            a.frame_end = 2*(PERIOD[a.name]+1)
            a.frame_start = 2
        check(a.frame_range[:] == (2, 2*(PERIOD[a.name]+1)), a.name)
    reset()



def verify_skin(data, gltf, joints):
    """Compare each split GLB vertex with its source in the neutral mesh."""
    start = 28 + struct.unpack_from("<I", data, 12)[0]
    names = [gltf["nodes"][j]["name"] for j in joints]

    def rows(index, fmt):
        acc = gltf["accessors"][index]
        view = gltf["bufferViews"][acc["bufferView"]]
        offset = start + view.get("byteOffset", 0) + acc.get("byteOffset", 0)
        unpack = struct.Struct("<" + fmt)
        stride = view.get("byteStride", unpack.size)
        return [unpack.unpack_from(data, offset+i*stride) for i in range(acc["count"])]

    count = 0
    for node in gltf["nodes"]:
        if "mesh" not in node:
            continue
        obj = SCENE.objects[node["name"]]
        mesh = obj.data
        pos = [Y_UP @ (obj.matrix_world @ v.co) for v in mesh.vertices]
        shade = mesh.color_attributes["PipShade"].data
        attrs = gltf["meshes"][node["mesh"]]["primitives"][0]["attributes"]
        points = rows(attrs["POSITION"], "3f")
        colors = rows(attrs["COLOR_0"], "4H")
        bones = rows(attrs["JOINTS_0"], "4B")
        weights = rows(attrs["WEIGHTS_0"], "4f")
        for point, color, ids, values in zip(points, colors, bones, weights, strict=True):
            p = Vector(point)
            index = min(range(len(pos)), key=lambda j: (pos[j]-p).length_squared)
            check((pos[index]-p).length < 0.00001, obj.name + " rest")
            check(all(abs(c / 65535 - v) < 0.00002 for c, v in zip(color, shade[index].color)),
                  obj.name + " PipShade")
            groups = {obj.vertex_groups[g.group].name: g.weight for g in mesh.vertices[index].groups}
            decoded = {names[j]: w for j, w in zip(ids, values) if w > 0}
            check(all(abs(groups.get(n, 0) - decoded.get(n, 0)) < 0.0001 for n in names),
                  f"{obj.name} vertex {index} weights")
            count += 1
    print(f"Matched {count} split positions, colors and influences")


def export():
    check(SCENE.render.fps == 30 and SCENE.render.fps_base == 1, "Expected 30 fps")
    check(set(bpy.data.actions.keys()) == set(PERIOD), "Unexpected action set")
    extra = SCENE.get("tail_count", 2) - 2
    chains = abs(extra)  # One new center chain for either 1T or 3T.
    check(extra in (-1, 0, 1, 2), "Unsupported tail count")
    reference = probes()
    sample_half_frames()
    for obj in SCENE.objects:
        obj.select_set(obj.type in {"MESH", "ARMATURE"})
    with TemporaryDirectory() as folder:
        path = Path(folder) / (f"Pip-{extra+2}T.glb" if extra else "Pip-v8.glb")
        bpy.ops.export_scene.gltf(
            filepath=str(path), export_format="GLB", use_selection=True,
            export_materials="NONE", export_vertex_color="NAME", export_vertex_color_name="PipShade",
            export_texcoords=True, export_normals=True, export_def_bones=True,
            export_rest_position_armature=True, export_force_sampling=True,
            export_anim_slide_to_zero=True, export_optimize_animation_size=False,
            export_animations=True, export_animation_mode="ACTIONS")
        data = path.read_bytes()
        gltf = json.loads(data[20:20+struct.unpack_from("<I", data, 12)[0]])
        joints = gltf["skins"][0]["joints"]
        check(len(joints) == 38 + 5*chains and len(gltf["nodes"]) == 54 + 5*chains + extra, "Unexpected helper or missing bone")
        verify_skin(data, gltf, joints)
        parts = [mesh["primitives"][0] for mesh in gltf["meshes"]]
        check(len(parts) == 15 + extra and sum(gltf["accessors"][p["indices"]]["count"] for p in parts)
              == 2997 + 234*extra, "Unexpected geometry")
        for part in parts:
            check({"NORMAL","TEXCOORD_0","COLOR_0","WEIGHTS_0","JOINTS_0"} <=
                  part["attributes"].keys(), "Missing attribute")
        check(sum("TEXCOORD_1" in p["attributes"] for p in parts) == 1, "Features UV")
        check({a["name"] for a in gltf["animations"]} == set(PERIOD), "Animation names")
        for anim in gltf["animations"]:
            name = anim["name"]
            clock = gltf["accessors"][anim["samplers"][0]["input"]]
            print(name, clock["count"], "samples", len(anim["channels"]), "tracks")
            check(clock["min"] == [0] and abs(clock["max"][0] - PERIOD[name]/30) < 1e-6, name)
            check({c["target"]["node"] for c in anim["channels"]} == set(joints), name)
        (OUT/path.name).write_bytes(data)
    if extra:  # The shared textures and test reference belong to the master.
        return
    for name in ("Coat.png", "Features.png"):
        (OUT/name).write_bytes(bpy.data.images[name].packed_file.data)
    (GAME/"tests/poses.json").write_text(json.dumps(reference, separators=(",", ":"))+"\n", encoding="utf-8")


if __name__ == "__main__":
    export()
