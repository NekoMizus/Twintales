extends RefCounted

# Both one-shots begin and end at idle frame one. The switch is frame 31,
# followed by twelve frames of recovery at the original 30 fps.
const CANCEL_SECONDS := 0.14
const STILL := [&"idle", &"idle_fidget"]
const TRAVEL := [&"walk", &"run", &"jump", &"fall", &"land", &"skid"]

var active := false
var _motion: AnimationTree
var _rig: Skeleton3D
var _action: StringName
var _anim: Animation
var _canceling := false
var _relax_face := false
var _recovery := 0.0
var _tracks := {}
var _offsets: Dictionary[int, Transform3D] = {}
var _previous: Dictionary[int, Transform3D] = {}

func _init(motion: AnimationTree) -> void:
	_motion = motion
	_rig = motion.skeleton

func reset() -> void:
	active = false
	_offsets.clear()
	_previous.clear()

func begin(returning: bool) -> void:
	active = true
	_canceling = false
	_recovery = 0.0
	_previous = _offsets.duplicate()
	_action = &"coat_release" if returning else &"coat_struggle"
	_anim = _motion.get_animation(_action)
	if not _tracks.has(_action):
		_tracks[_action] = _bone_tracks()

func hold(progress: float) -> void:
	_pose(progress)

func cancel(elapsed: float, duration: float) -> void:
	_canceling = true
	_relax_face = elapsed >= 0.10 * duration
	_recovery = 0.0
	_previous = _offsets.duplicate()

func recover(dt: float) -> void:
	if not active:
		return
	_recovery += dt
	if _canceling:
		if _recovery < CANCEL_SECONDS:
			_pose(0.0)
			return
	elif 1.0 + _recovery < _anim.length:
		_pose(1.0 + _recovery)
		return
	reset()

# Cache indices separately for each imported clip and tail rig. Ignore scale
# and the stationary Root. No tracks are edited on the shared animations.
func _bone_tracks() -> Array:
	var result := []
	for rotation in _anim.get_track_count():
		if _anim.track_get_type(rotation) != Animation.TYPE_ROTATION_3D:
			continue
		var path := _anim.track_get_path(rotation)
		var bone := path.get_subname(0)
		if bone == &"Root":
			continue
		var position := _anim.find_track(path, Animation.TYPE_POSITION_3D)
		var origin := _sample(position, rotation, 0.0)
		result.append([_rig.find_bone(bone), bone.get_slice(".", 0), position, rotation, origin])
	return result

func _sample(position: int, rotation: int, time: float) -> Transform3D:
	return Transform3D(Basis(_anim.rotation_track_interpolate(rotation, time)),
			_anim.position_track_interpolate(position, time))

func _weight(part: String, clip: StringName) -> float:
	if clip in STILL:
		return 1.0
	if part == "Ear" or part == "Quiff":
		return 1.0
	if clip == &"hurt":
		return 0.0
	if clip in [&"crawl", &"roll", &"dive", &"somersault", &"ground_pound"]:
		return 0.0 # These poses use the hands or head for contact.
	if part == "Curl":
		return 1.0
	if part in ["Head_2", "Neck"]:
		return 0.62 if clip in TRAVEL else 0.18
	if part == "Clavicle":
		return 0.74 if clip in TRAVEL else 0.25
	if clip in TRAVEL:
		if part.begins_with("Tail"):
			return 0.34
		if part in ["Spine", "Chest", "UpperArm", "Forearm", "Paw"]:
			return 0.31
	# Keep the legs, flight rotor, contact poses and attack arcs intact.
	return 0.0

func _pose(time: float) -> void:
	var clip: StringName = _motion.clip
	var entry := smoothstep(0.0, 0.10, time)
	var exit := 1.0 - smoothstep(1.20, _anim.length, time)
	var prior := 1.0 - smoothstep(0.0, CANCEL_SECONDS, _recovery) if _canceling else 1.0 - entry
	var blend := smoothstep(0.0, 1.0, _motion.blend)
	var from: StringName = _motion.tree_root.get_node("Previous").animation
	for track in _tracks[_action]:
		var id: int = track[0]
		var part: String = track[1]
		var weight := _weight(part, clip)
		if weight == 0.0:
			_offsets.erase(id)
			continue
		var base := _rig.get_bone_pose(id)
		var offset := Transform3D.IDENTITY
		if not _canceling:
			var sample := _sample(track[2], track[3], time)
			var reference: Transform3D = track[4]
			# At rest take the whole IK-baked pose. Over a moving clip add
			# only the rotation and translation relative to the first key.
			var rest := entry if clip in STILL else 0.0
			if blend < 1.0:
				rest *= blend
				weight = lerpf(_weight(part, from), weight, blend)
			var source := reference.interpolate_with(base, rest)
			offset = Transform3D.IDENTITY.interpolate_with(source.affine_inverse() * sample, weight * exit)
		# Keep the previous offset only for a smooth cancellation or re-press.
		# The base underneath it continues to advance every tick.
		if prior > 0.0:
			offset = offset.interpolate_with(_previous.get(id, Transform3D.IDENTITY), prior)
		_offsets[id] = offset
		_rig.set_bone_pose(id, base * offset)
	# Local rotation blends between two planted IK poses can move the sole
	# a few millimeters. Pin only while fully at rest, never over a step.
	if clip in STILL and blend == 1.0:
		for foot in [&"Foot.L", &"Foot.R"]:
			var index := _rig.find_bone(foot)
			_rig.set_bone_global_pose(index, _rig.get_bone_global_rest(index))
	if clip == &"hurt":
		return
	if not _canceling:
		_motion.face.sample(_action, time)
	elif _relax_face:
		# Borrow only the closed and half-lidded release, never the snarl.
		_motion.face.sample(&"coat_release", 1.0 + 0.27 * _recovery / CANCEL_SECONDS)
