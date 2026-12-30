extends RefCounted

const TRACK = preload("res://pip/face.json")
const COAT = preload("res://pip/coat.tres")
# Mask offsets in Coat texels. Center and InnerL never share a fan.
const SPOT_OFFSETS := {
	&"Head": Vector2.ZERO, &"Sleeve and paw_L": Vector2(40, 18),
	&"Brush_L": Vector2.ZERO, &"Brush_R": Vector2(64, 0),
	&"Brush_C": Vector2(128, 0), &"Brush_InnerL": Vector2(128, 0),
	&"Brush_InnerR": Vector2(192, 0),
}
var _fur: Array[MeshInstance3D] = []
var spotted := false
var material: ShaderMaterial = COAT.duplicate()
var channels: Array
var dialogue: Dictionary = {}
var _curl := 0.0

func dress(skeleton: Skeleton3D) -> void:
	_fur.clear()
	material.set_shader_parameter("head", true)
	for part in skeleton.get_children():
		if part is MeshInstance3D:
			part.material_override = material if part.name == &"Head" else COAT
			if part.name in SPOT_OFFSETS:
				_fur.append(part)
	sample("", 0)

func set_spotted(enabled: bool) -> void:
	if spotted == enabled:
		return
	spotted = enabled
	for part in _fur:
		var offset: Vector2 = SPOT_OFFSETS[part.name] if enabled else Vector2(-1, -1)
		part.set_instance_shader_parameter(&"spot_offset", offset)

# One row per instance. Overrides use the original socket names, e.g. {"Mouth": 9}.
func set_dialogue(values: Dictionary) -> void:
	dialogue = values.duplicate()
	_apply()

func sample(clip: StringName, seconds: float) -> void:
	var track: Dictionary = TRACK.data
	var cue: Dictionary = track.clips.get(clip, {})
	_curl = 0.0
	if cue.is_empty():
		channels = track.neutral.duplicate()
	else:
		var frame: float = 1.0 + seconds * track.fps
		if absf(frame - roundf(frame)) < 0.00001:
			frame = roundf(frame)
		var sprites: Array = cue.sprites[0]
		for row in cue.sprites:
			if row[0] > frame:
				break
			sprites = row
		var a: Array = cue.gaze[0]
		var b: Array = a
		for row in cue.gaze:
			b = row
			if row[0] > frame:
				break
			a = row
		channels = sprites.slice(1)
		# Lift the fang side of the same mouth cell further on the final snarl.
		if channels[4] == 6 and clip in [&"coat_struggle", &"coat_release"]:
			_curl = 1.0 if seconds >= 1.0 else 0.55
		var weight := 0.0 if a == b else inverse_lerp(a[0], b[0], frame)
		for i in range(1, 5):
			channels.append(lerpf(a[i], b[i], weight))
	_apply()

func _apply() -> void:
	var row := channels.duplicate()
	if not dialogue.is_empty():
		var names: Array = TRACK.data.sprites.slice(1) + TRACK.data.gaze.slice(1)
		for i in 9:
			row[i] = dialogue.get(names[i], row[i])
	for i in 5:
		row[i] = clampi(roundi(row[i]), 0, 10 if i == 4 else 7)
	material.set_shader_parameter("lids_brows", Vector4(row[0], row[1], row[2], row[3]))
	material.set_shader_parameter("mouth", float(row[4]))
	material.set_shader_parameter("lip_curl", 0.0 if dialogue.has("Mouth") else _curl)
	material.set_shader_parameter("gaze", Vector4(row[5], row[6], row[7], row[8]).clampf(-1, 1))
