"""Build one editable derivative from the shared Pip-v8 actions, before GLB sampling."""
import sys
from math import atan2, sin, pi, radians
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
import export as pip

rig = pip.RIG
scene = pip.SCENE
count = int(sys.argv[sys.argv.index("--")+1])
inners = {1: {"C": 0}, 3: {"C": 0}, 4: {"InnerL": 1, "InnerR": -1}}[count]


def rot(axis, degrees):
    return Matrix.Rotation(radians(degrees), 4, axis)


def chain(side):
    return [f"Tail0{i}.{side}" for i in range(1, 6)]


def add_brush(side, sign):
    # Rotate the complete bind (including roll, custom normals and weights).
    origin = rig.data.bones["Tail01.L"].head_local
    pivot = Vector((sign*.036, .124, .502))
    bind = (Matrix.Translation(pivot) @ rot('Z', -sign*22) @ rot('X', 44)
            @ rot('Z', 55) @ Matrix.Translation(-origin))
    source = scene.objects["Brush.L"]
    obj = source.copy()
    obj.data = source.data.copy()
    obj.name = "Brush." + side
    source.users_collection[0].objects.link(obj)
    obj.data.transform(bind @ source.matrix_world)
    obj.matrix_world = Matrix.Identity(4)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode='EDIT')
    bones = rig.data.edit_bones
    parent = bones["Pelvis"]
    for old, new in zip(chain("L"), chain(side)):
        obj.vertex_groups[old].name = new
        b = bones.new(new)
        b.parent = parent
        b.head, b.tail = bind @ bones[old].head, bind @ bones[old].tail
        b.align_roll(bind.to_3x3() @ bones[old].z_axis)
        b.use_connect = old != "Tail01.L"
        parent = b
    bpy.ops.object.mode_set(mode='OBJECT')


def smooth(t):
    u = min(1, max(0, t))
    return u*u*(3-2*u)


def bristle(name, tick):
    # Inner brushes snap open between the outer two. Uncurl earlier on the exhale.
    keys = [(0, 0), (5, -.36), (9, -.12), (14, -.6), (18, 1), (21, .68)]
    if name == "coat_struggle":
        keys += [(25, .25), (30, .96), (33, .67), (37, -.1)]
    else:
        keys += [(25, .39), (30, -.3), (35, .1)]
    keys.append((42, 0))
    for (start, a), (end, b) in zip(keys, keys[1:]):
        if tick <= end:
            return a + (b-a)*smooth((tick-start)/(end-start))
    return 0


def fan(name, t, period, poses, side, sign):
    if name == "kitsunebi":
        # Keep the idle fan under the short upper-body command.
        name, t, period = "idle", 0, pip.PERIOD["idle"]
    dance = 0
    if name == "talisman_dance":
        # Six beats. The outer brushes carry the hip accents, with the
        # same fan as the first idle pose at both ends.
        dance = smooth(min(t, period-t)/4)
        name, period = "idle", period/3
    left, right = poses["L"], poses["R"]
    if name == "flight":
        # Rotate a whole blade around the moving hub in the original tilted plane.
        hub = (left[0].translation + right[0].translation)*.5
        angle = {1: {"C": 90}, 3: {"L": -30, "C": 90, "R": 210},
                 4: {"L": 0, "InnerL": 90, "R": 180, "InnerR": 270}}[count][side]
        if side == "R":
            left = right
            angle -= 180
        spin = rot(Vector((0, -.978, -.208)), angle)
        offset = (left[0].translation-hub)*.29 if count == 3 else Vector()
        return [Matrix.Translation(hub) @ spin @ Matrix.Translation(offset) @ Matrix.Translation(-hub) @ m for m in left]
    # Contact frames share the same fan as the adjoining action.
    if name == "roll" and t == 0:
        return fan("dive", 18, 18, poses, side, sign)
    if name == "somersault" and t == period:
        return fan("somersault_land", 0, 20, poses, side, sign)
    if name == "air_kick":
        if t == 0:
            return fan("jump", 12, 12, poses, side, sign)
        if t == period:
            return fan("fall", 0, 24, poses, side, sign)
    if name == "tail_sweep" and t in (0, period):
        name, t, period = "crouch", 0, 48
    if name == "crouch_down" and t == period:
        name, t, period = "crouch", 0, 48
    if side in ("L", "R"):
        # Leave the gameplay sockets and low inverted poses exactly as keyed.
        if name not in ("idle","idle_fidget","walk","run","skid","jump","land","fall","crawl",*pip.COAT):
            return poses[side]
        spread = {"run": 52, "walk": 23, "crawl": 22}.get(name, 17 if count == 4 else 8)
        widen = {"run": 0, "walk": 9, "crawl": 4}.get(name, 3)
        if dance and count == 4:
            # Tuck the outer pair behind the extended shoes on the kicks and hops.
            clearance = min(abs(t-beat) for beat in (11, 22, 32, 65))
            widen += dance * (22*smooth((clearance-1.5)/2.5) + (4 if side == "R" else 0))
        lift = 0
        if side == "R":
            if name == "run":
                lift = 9*max(0, 1-min(abs(t-15), t+1)/3)
            elif name == "jump":
                lift = 23*sin(pi*t/period)
            elif name == "skid":
                lift = 6*smooth(1-t/3)
        twists = (dance, dance, 1, .4, 0)
        if name == "run" and side == "L":
            widen = -10*smooth(1-abs(t-13)/3)
            twists = (0,.3,1,1,1)
        if name == "jump" and side == "R":
            widen = -10*smooth((t-1)/2)*smooth((9-t)/2)
            twists = (1,1,.6,.2,0)
        return [rot('Z', -sign*widen*z) @ rot('Y', sign*spread*w) @ rot('X', lift*u) @ m
                for m, w, z, u in zip(poses[side], (0,0,.75,1.2,1.35), twists, (1,.65,0,0,0))]

    # Pitch the five sections separately, with the tuft curling back last.
    rear = (left[3].translation + right[3].translation - left[0].translation - right[0].translation)
    yaw = atan2(rear.x, rear.y)*180/pi
    phase = 2*pi*t/period
    # Dip the inner fan clear of the ponytail during the hops.
    lift = dance * (-10 + 5*smooth((t-10)/6))
    tuck = 0
    if name == "air_kick":
        # Keep the inner brushes in the plane of the flipping hips, behind the tucked shoe.
        up = rig.pose.bones["Pelvis"].matrix.to_3x3() @ Vector((0, 1, 0))
        yaw = 0
        lift = atan2(-up.y, up.z)*180/pi
    if name in ("roll", "somersault", "ground_pound"):
        yaw = 0
        # Unwrap the arc through inversion. During the roll fan out along the deck.
        keys = {
            "roll": [(0,89),(2,105),(4,163),(5,176),(6,169),(7,152),(8,141),(9,55),(10,39),(11,38),(14,12),(18,40),(22,28)],
            "somersault": [(0,30),(6,-5),(10,-67),(14,-130),(18,-190),(22,-245),(26,-298),(32,-328),(42,-332)],
            "ground_pound": [(0,30),(3,63),(5,143),(6,206),(7,288),(9,363),(13,390),(16,390)]
        }[name]
        for (a,x),(b,y) in zip(keys, keys[1:]):
            if a <= t <= b:
                lift = x+(y-x)*(t-a)/(b-a)-28
                break
    if name == "roll":
        tuck = smooth((t-6)/2)*smooth((11-t)/2)
    attack = name.startswith("tail_")
    strike = smooth((t-3)/3)*smooth((16-t)/3) if attack else 0
    wave = phase*(2 if name in ("idle", "run", "crouch") else 1)
    if name in pip.COAT:
        wave = 0  # Both end poses match idle frame one.
    curl = 0
    if count == 1:
        if name in ("idle", "idle_fidget", "walk", "run", "fall"):
            curl = 1
        elif name in ("crouch", "crouch_down", *pip.TURNS):
            curl = .7
        elif name == "skid":
            curl = .5
        elif name in ("jump", "land"):
            curl = .8
        elif name == "air_kick":
            curl = .8*smooth(1-t/3) + smooth(1-(period-t)/4)
        elif attack:
            # Unwind for the strike and settle back into the starting stance.
            curl = (.7 if name == "tail_sweep" else 1)*smooth((abs(t-10)-5)/5)
        elif name == "roll":
            curl = smooth((t-15)/7)
        elif name == "dive":
            curl = smooth(1-t/5)
    result = []
    for i, (base, pitch, rest) in enumerate(zip(chain("L"), (16,22,32,58,91), (-21,-24,-2,51,123))):
        delay = wave - .31*i - .65*sign
        bend = pitch + lift + 5*sin(delay) + sign*3
        turn = lift
        if name == "run":
            bend += 13
        if name == "dive":
            turn = 61*smooth((t-3)/15)
            bend += turn
        if name in ("hurt","skid","celebrate","jump","land","somersault_land"):
            dip = {"hurt": 33, "jump": 17, "skid": 26}.get(name, 26)
            bend -= dip*abs(sin(pi*t/period))**.6
            if name == "hurt":
                bend -= 15*smooth(1-abs(t-2)/3)
        if name == "crawl":
            bend += 20
        if name in pip.COAT:
            pulse = bristle(name, t - (.5 - sign*.5 + .33*i)*smooth((period-t)/5))
            bend += 2 + pulse*(7, 13, 19, 10, -24)[i]
        elif name in ("idle","idle_fidget","somersault"):
            bend += 2 if name == "idle" else -2
        if attack:
            low = name.startswith("tail_sweep")
            bend += strike*(((-23,-23,-8,0,12) if low else (3,5,12,18,28))[i]-bend)
        angle = yaw + sign*(20-strike*3+4*dance) + 3*sin(delay+.8)
        if name in pip.COAT:
            angle += (sign*9 if sign else -6)*pulse
        if curl:
            # A relaxed lateral curl shows the orange flank from the chase camera.
            angle -= curl*((24, 36, 47, 56, 62)[i] + 12*sin(phase - .28*i + 1.1))
            bend += curl*(-4, -10, -11, 0, 15)[i]
        # The strike turns toward decreasing yaw. Let the tuft follow the base.
        angle += (6 + 2*i)*strike

        if name == "roll":
            angle += (sign or 1)*tuck*(65 if sign else 85)
            fold = smooth(1-abs(t-8)/2)
            mirror = wave - .31*i - .65
            angle += fold*((sign or 1)*(85 + 3*sin(mirror+.8))-angle)
            bend += fold*(5*(sin(mirror)-sin(delay)) + 3*(1-sign))
            bend -= 24*tuck
        basis = rot('X', turn) @ rot('Z', -angle) @ rot('X', bend-turn-rest) @ rot('Z', 55)
        if name == "roll":
            basis = rot('Y', -(sign or 1)*tuck*14) @ basis
            basis = rot("X", 12*tuck) @ basis
            if sign != 1:
                basis = rot("Y", (sign or 1)*(5,4,-12,-8,0)[i]*smooth(1-abs(t-8.5))) @ basis
                basis = rot("Z", (sign or 1)*(12,8,-7,0,0)[i]*smooth(1-abs(t-8.5))) @ basis
        result.append(basis @ rig.data.bones[base].matrix_local)
    return result


def animate(action):
    pip.reset()
    rig.animation_data.action = action
    period = pip.PERIOD[action.name]
    sides = inners if count == 1 else {"L": 1, "R": -1, **inners}
    poses = []
    step = 2
    for tick in range(period*step+1):
        t = tick/step
        scene.frame_set(1+int(t), subframe=t%1)
        poses.append({s: [rig.pose.bones[n].matrix.copy() for n in chain(s)] for s in ("L","R")})
    previous = {}
    for tick, pose in enumerate(poses):
        t = tick/step
        scene.frame_set(1+int(t), subframe=t%1)
        for side, sign in sides.items():
            matrices = fan(action.name, t, period, pose, side, sign)
            if matrices is pose.get(side):
                continue
            parent = rig.pose.bones["Pelvis"].matrix
            for i, (key, target) in enumerate(zip(chain(side), matrices)):
                bone = rig.pose.bones[key]
                rest = bone.parent.bone.matrix_local.inverted() @ bone.bone.matrix_local
                local = (parent @ rest).inverted() @ target
                q = local.to_quaternion()
                if key in previous:
                    q.make_compatible(previous[key])
                previous[key] = q
                bone.rotation_quaternion = q
                bone.keyframe_insert("rotation_quaternion", frame=t+1, group=key)
                if action.name == "flight" and i == 0:
                    bone.location = local.translation
                    bone.keyframe_insert("location", frame=t+1, group=key)
                parent = target
    # Discard old subframe keys between samples on regenerated channels. Keep
    # quaternion components between adjacent samples on the short arc.
    curves = action.layers[0].strips[0].channelbag(action.slots[0]).fcurves
    paths = {rig.pose.bones[b].path_from_id("rotation_quaternion") for b in previous}
    for curve in curves:
        if curve.data_path in paths:
            points = curve.keyframe_points
            for j in reversed(range(len(points))):
                if abs(points[j].co.x*step - round(points[j].co.x*step)) > .0001:
                    points.remove(points[j], fast=True)
            for key in points:
                key.interpolation = 'LINEAR'
            curve.update()


pip.reset()
for side, sign in inners.items():
    add_brush(side, sign)
for action in bpy.data.actions:
    animate(action)
pip.reset()
if count == 1:
    # Both Tail04 sockets still define the original attack volume.
    for side in ("L", "R"):
        bpy.data.objects.remove(scene.objects["Brush." + side], do_unlink=True)
scene["tail_count"] = count
bpy.context.preferences.filepaths.save_version = 0
bpy.ops.wm.save_as_mainfile(filepath=str(pip.BASE / f"Pip-{count}T.blend"))
