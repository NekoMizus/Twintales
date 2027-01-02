extends AnimationTree

# Moving clips share the base attack's face, damage and hit events.
const MOVING_ATTACKS := {
	&"tail_sweep_walk": &"tail_sweep", &"tail_sweep_run": &"tail_sweep",
	&"tail_whip_walk": &"tail_whip", &"tail_whip_run": &"tail_whip",
}
const CROUCH_TURNS := [&"crouch_turn_left", &"crouch_turn_right"]
const LOOPS := [&"idle", &"walk", &"run", &"fall", &"crouch", &"crawl", &"flight"] + CROUCH_TURNS
const LAG_WEIGHTS := [0.46, 0.28, 0.16, 0.06, 0.04]
var face := preload("res://pip/face.gd").new()
@onready var skeleton: Skeleton3D = $"../Model/Pip_Rig/Skeleton3D"
var brushes := ["L", "R"]
var clip: StringName = &"idle"
var seconds := 0.0
var blend := 1.0
var _source_time := 0.0
var _fade := 0.0
var _lag := 0.0
var _hips_track: int
var _point_tracks: Dictionary[int, int] = {}

func _ready() -> void:
	if get_parent().tail_count == 1:
		brushes.clear()  # L and R are only attack sockets on the solo rig.
	for side in ["C", "InnerL", "InnerR"]:
		if skeleton.find_bone("Tail01." + side) >= 0:
			brushes.append(side)
	face.dress(skeleton)
	callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	tree_root = tree_root.duplicate_deep(Resource.DEEP_DUPLICATE_ALL)
	active = true
	seek_clip(&"idle", 0.0)

func duration(which: StringName) -> float:
	# Keep the rational tick count through the wrap, avoiding float32 length drift.
	return roundf(get_animation(which).length * 30.0) / 30.0

func finished() -> bool:
	return clip == &"" or seconds >= duration(clip) - 0.000001

func seek_clip(which: StringName, time: float) -> void:
	clip = which
	blend = 1.0
	_lag = 0.0
	if clip == &"":
		seconds = 0.0
		skeleton.reset_bone_poses()
		face.sample(clip, seconds)
		return
	tree_root.get_node("Live").animation = clip
	_sample(time)

func tick(which: StringName, dt: float, rate: float, turn: float, fade: float, start := 0.0) -> void:
	if clip == &"" or which == &"":
		seek_clip(which, start)
		return
	var time := seconds + dt * rate
	if clip != which:
		# Resume a crawl after a flick through neutral. Turn reversals keep
		# advancing the same foot even when the blend changes direction.
		var turning := clip in CROUCH_TURNS and which in CROUCH_TURNS
		var reverse: bool = blend < 1.0 and tree_root.get_node("Previous").animation == which and (
				clip == &"crawl" or which == &"crawl" or turning)
		time = _source_time if reverse and not turning else start
		blend = 1.0 - blend if reverse else 0.0
		tree_root.get_node("Previous").animation = clip
		_source_time = seconds
		clip = which
		tree_root.get_node("Live").animation = clip
		_fade = fade
	if blend < 1.0:
		blend = minf(1.0, blend + dt / _fade) if _fade > 0.0 else 1.0
		# Reversing the upper body must not rewind or hold the stepping foot.
		if clip in CROUCH_TURNS and tree_root.get_node("Previous").animation in CROUCH_TURNS:
			_source_time = fposmod(time, duration(clip))
	_lag = clampf(_lag * exp(-dt * 14.0) - turn * 0.52, -0.45, 0.45)
	_sample(time)
	if clip == &"flight" or clip in MOVING_ATTACKS:
		# Keep authored brush arcs intact even in sharp turns.
		_lag = 0.0
	elif absf(_lag) > 0.0001:
		_drag_tails()

func _sample(time: float) -> void:
	var end := duration(clip)
	seconds = maxf(0.0, time)
	if clip in LOOPS:
		seconds = fposmod(seconds + 1e-8, end)
		seconds = maxf(0.0, seconds - 1e-8)
	else:
		seconds = minf(seconds, end)
	set("parameters/From/seek_request", _source_time)
	set("parameters/To/seek_request", seconds)
	set("parameters/Cross/blend_amount", smoothstep(0.0, 1.0, blend))
	advance(0.0)
	# The incoming pose owns all nine channels from its first tick.
	face.sample(MOVING_ATTACKS.get(clip, clip), seconds)

# The command owns only the upper body. Keep the current gait, planted
# shoes, brush motion and attack clocks advancing underneath it.
func point(time: float, expression: bool) -> void:
	var action := get_animation(&"kitsunebi")
	var spine := skeleton.find_bone("Spine")
	var hips := skeleton.get_bone_parent(spine)
	if _point_tracks.is_empty():
		for track in action.get_track_count():
			if action.track_get_type(track) != Animation.TYPE_ROTATION_3D:
				continue
			var bone := skeleton.find_bone(action.track_get_path(track).get_subname(0))
			if bone == hips:
				_hips_track = track
			var parent := bone
			while parent >= 0 and parent != spine:
				parent = skeleton.get_bone_parent(parent)
			if parent == spine:
				_point_tracks[bone] = track
	var amount := smoothstep(0.0, 0.06, time) * (1.0 - smoothstep(0.27, 0.40, time))
	for bone in _point_tracks:
		var rotation := action.rotation_track_interpolate(_point_tracks[bone], time)
		if bone == spine:
			# Transfer the authored hip twist into the spine so a stride
			# can't swing the arm off line. Leave the pelvis on its step.
			var twist := action.rotation_track_interpolate(_hips_track, time)
			rotation = skeleton.get_bone_pose_rotation(hips).inverse() * twist * rotation
		var base := skeleton.get_bone_pose_rotation(bone)
		skeleton.set_bone_pose_rotation(bone, base.slerp(rotation, amount))
	if expression:
		face.sample(&"kitsunebi", time)

# The outstretched pose before the roll leaves room to kick and twist.
# Apply offsets to a freshly sampled pose so every tail rig follows the hips.
func struggle(dt: float, down: float, kick: float, hit: float) -> void:
	var time := seconds if clip == &"dive" else 0.0
	tick(&"dive", dt, clampf((0.4 - time) / dt, 0.0, 1.45), 0.0, 0.08)
	face.sample(&"hurt", 0.12)
	var hips := skeleton.find_bone("Pelvis")
	var pose := skeleton.get_bone_global_pose(hips)
	pose.origin.y -= down * (0.32 - 0.07 * absf(kick) - 0.11 * hit)
	pose.basis = Basis(Vector3.BACK, down * (0.17 * kick - 0.2 * hit)) * pose.basis
	skeleton.set_bone_global_pose(hips, pose)
	if not is_zero_approx(kick):
		var leg := skeleton.find_bone("Thigh.L" if kick > 0 else "Thigh.R")
		var thigh := skeleton.get_bone_global_pose(leg)
		thigh.basis = Basis(Vector3.RIGHT, down * 0.72 * absf(kick)) * thigh.basis
		skeleton.set_bone_global_pose(leg, thigh)

func _drag_tails() -> void:
	# Only deflect the animated chains. The body has already applied the yaw.
	for side in brushes:
		for i in 5:
			var index := skeleton.find_bone("Tail0%d.%s" % [i+1, side])
			var parent := skeleton.get_bone_parent(index)
			var axis := skeleton.get_bone_global_pose(parent).basis.inverse() * Vector3.UP
			var offset := Quaternion(axis.normalized(), _lag * LAG_WEIGHTS[i])
			skeleton.set_bone_pose_rotation(index, offset * skeleton.get_bone_pose_rotation(index))

# Seven sole and two toe vertices of the left sneaker, mirrored on R.
# A crossfade between pitched feet can cut underneath the support plane.
const SHOE := [Vector3(.078,0,.161), Vector3(.184,0,.132), Vector3(.207,0,.005),
	Vector3(.167,0,-.104), Vector3(.082,0,-.122), Vector3(.020,0,-.079), Vector3(.024,0,.068),
	Vector3(.076,.065,.166), Vector3(.080,.137,.126)]

# During a crawl blend, tuck the heels behind the knees before the toes
# turn over. The kneecap vertex is weighted to both segments of the leg.
func _fold_knee(side: String, angle: float) -> float:
	var knee := skeleton.find_bone("Shin." + side)
	var thigh := skeleton.get_bone_parent(knee)
	var upper := skeleton.get_bone_global_pose(thigh)
	var axis := upper.basis.inverse() * Vector3.RIGHT
	var fold := Quaternion(axis.normalized(), angle)
	skeleton.set_bone_pose_rotation(knee, fold * skeleton.get_bone_pose_rotation(knee))
	var point := Vector3(.066459 if side == "L" else -.066459, .303, .070966)
	var a := upper * skeleton.get_bone_global_rest(thigh).affine_inverse() * point
	var b := skeleton.get_bone_global_pose(knee) * skeleton.get_bone_global_rest(knee).affine_inverse() * point
	return lerpf(a.y, b.y, 0.55)

func clear_floor() -> void:
	if blend >= 1.0:
		return
	var lift := 0.0
	var previous: StringName = tree_root.get_node("Previous").animation
	var fold := 0.0
	if clip == &"crawl" or previous == &"crawl":
		var other := clip if previous == &"crawl" else previous
		var peak := 0.68 if other in [&"crouch", &"crouch_down"] or other in CROUCH_TURNS else 0.48
		fold = peak * sin(PI * smoothstep(0.0, 1.0, blend))
	for side in ["L", "R"]:
		if fold > 0.0:
			lift = maxf(lift, -_fold_knee(side, fold))
		var foot := skeleton.find_bone("Foot." + side)
		var skin := skeleton.get_bone_global_pose(foot) * skeleton.get_bone_global_rest(foot).affine_inverse()
		for point in SHOE:
			var sole: Vector3 = point if side == "L" else Vector3(-point.x, point.y, point.z)
			lift = maxf(lift, -(skin * sole).y)
	if lift > 0.0:
		var hips := skeleton.find_bone("Pelvis")
		skeleton.set_bone_pose_position(hips, skeleton.get_bone_pose_position(hips) + Vector3.UP * lift)
	# Blending the baked knee rotations can tip a flat sole off the deck.
	# Restore the authored support after correcting the swinging shoe.
	if clip in CROUCH_TURNS:
		var support := skeleton.find_bone("Foot.R" if seconds < duration(clip) * 0.5 else "Foot.L")
		skeleton.set_bone_global_pose(support, skeleton.get_bone_global_rest(support))
