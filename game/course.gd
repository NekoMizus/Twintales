extends Node3D

signal restarted

## Time to swing in front of Pip (L) or behind her (R). Zero snaps instantly.
@export_range(0.0, 1.0, 0.01, "suffix:s") var recenter_duration := 0.18

@export_range(4., 52., 1., "degrees") var starting_pitch := 17.0
@export var reset_height := -4.0
## A Blender floor with the landing shader replaces the movement test track.
@export var ground: MeshInstance3D

@onready var pitch := starting_pitch
@onready var rat := get_node_or_null("Rat") as Node3D
@onready var pip := $Pip
@onready var camera: Camera3D = $Camera
var yaw := 0.0
var _recenter_from := 0.0
var _recenter_target := 0.0
var _held_view := &""
var _recenter_progress := 1.0
var distant := false
var _anchor := 0.0
var _lift := 0.0
var _combat := 0.0
var _flip_zoom := 0.0
var _flight_zoom := 0.0
var _mats: Array[ShaderMaterial] = []
var _probe := SphereShape3D.new()
var _passage_yaw := 0.0
var _passage_freedom := 1.0
var _excursion: Marker3D

func set_excursion(spawn: Marker3D) -> void:
	_excursion = spawn

func _ready() -> void:
	if ground:
		ground.material_override = ground.get_active_material(0).duplicate()
		_mats.append(ground.material_override)
	else:
		_build_track()
	_probe.radius = 0.115
	camera.fov = rad_to_deg(2.0 * atan(13.5 / 35.0))
	_follow(0.0)

func _build_track() -> void:
	# One box per playable surface. Painted marks share the exact visible lip.
	_box("Safety", Vector3(0,-1.38,-6), Vector3(17,.6,29))
	_box("Runway", Vector3(0,-.54,-2), Vector3(4,1.08,12))
	_box("Receiver", Vector3(0,-.54,-13.6), Vector3(4,1.08,8))
	_box("Wall", Vector3(1.85,.86,-2.9), Vector3(.30,1.72,4.6), 4)

func _box(label: String, center: Vector3, size: Vector3, layer := 1) -> void:
	var body := StaticBody3D.new()
	body.name = label
	body.collision_layer = layer
	body.position = center
	add_child(body)
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collider.shape = shape
	body.add_child(collider)
	var art := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	art.mesh = mesh
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://track.gdshader")
	mat.set_shader_parameter("section", _mats.size())
	_mats.append(mat)
	art.material_override = mat
	body.add_child(art)

func restart() -> void:
	get_tree().call_group(&"heart_drops", &"queue_free")
	_respawn()
	restarted.emit()

func arrive_at(marker: Marker3D) -> void:
	yaw = marker.global_rotation.y
	pip.reset_at(marker.global_position, yaw, true)
	pip.camera_yaw = yaw
	_anchor = pip.position.y
	_lift = 0.0
	_flip_zoom = 0.0
	_flight_zoom = 0.0
	_held_view = &""
	_recenter_progress = 1.0
	_passage_freedom = 1.0
	_follow(0.0)
	camera.reset_physics_interpolation()

func frame_passage(direction: float, freedom: float) -> void:
	_passage_yaw = direction
	_passage_freedom = freedom

func _respawn() -> void:
	if rat:
		rat.reset()
	_combat = 0.0
	pip.reset_at(Vector3.ZERO)
	pip.heal(pip.max_health)
	$Health.reset()
	yaw = 0.0
	_held_view = &""
	_recenter_progress = 1.0
	pitch = starting_pitch
	distant = false
	_lift = 0.0
	_flip_zoom = 0.0
	_flight_zoom = 0.0
	_anchor = 0.0
	pip.camera_yaw = 0.0

func _physics_process(dt: float) -> void:
	if Input.is_action_just_pressed("reset") or (_excursion and pip.is_defeated()):
		restart()
	elif _excursion and pip.position.y < reset_height:
		arrive_at(_excursion)
	elif pip.position.y < reset_height or pip.is_defeated():
		_respawn()
	if Input.is_action_just_pressed("distance"):
		distant = not distant
	var pan := Input.get_axis("pan_left", "pan_right")
	var view: StringName = pip.shoulder_view
	if view != &"":
		if view != _held_view:
			_recenter_from = yaw
			_recenter_target = yaw
			_recenter_progress = 0.0
		# Pip faces local +Z. Keep the arc continuous as she turns past 180°.
		var target: float = pip.model.rotation.y if view == &"camera_front" else pip.model.rotation.y - PI
		_recenter_target += angle_difference(_recenter_target, target)
	elif pan != 0.0:
		_recenter_progress = 1.0
		yaw -= pan * 2.7 * dt
	_held_view = view
	if view != &"" or _recenter_progress < 1.0:
		_recenter_progress = minf(1.0, _recenter_progress + dt / recenter_duration) if recenter_duration > 0.0 else 1.0
		yaw = lerpf(_recenter_from, _recenter_target, smoothstep(0.0, 1.0, _recenter_progress))
	pitch = clampf(pitch + Input.get_axis("tilt_up", "tilt_down") * dt * 64., 4., 52.)
	# The ordinary orbit can lift over an obstruction. Under an arch that
	# would put a roof between the camera and Pip, so look through the opening.
	if _passage_freedom < 1.0:
		var arc := lerpf(0.18, PI, _passage_freedom)
		var offset := angle_difference(_passage_yaw, yaw)
		if absf(offset) > arc:
			pip.hold_heading()
			yaw = _passage_yaw + clampf(offset, -arc, arc)
		_lift = minf(_lift, 85.0 * _passage_freedom)
	pip.camera_yaw = yaw
	_follow(dt)
	_passage_freedom = 1.0
	var impact := 1.0
	if pip.motion.clip == &"ground_pound_land":
		impact = minf(pip.motion.seconds / 0.20, 1.0)
	for mat in _mats:
		mat.set_shader_parameter("shadow_center", pip.position)
		mat.set_shader_parameter("impact", impact)
	for surface in get_tree().get_nodes_in_group(&"landing_surfaces"):
		surface.material_override.set_shader_parameter("shadow_center", pip.global_position)
		surface.material_override.set_shader_parameter("impact", impact)

func _follow(dt: float) -> void:
	var distance := 8.0 if distant else 4.4
	var base := pitch + (9.0 if distant else 0.0)
	base = minf(base, lerpf(13., 61., _passage_freedom))
	if pip.is_on_floor():
		_anchor = move_toward(_anchor, pip.position.y, dt * 5.0)
	var height := lerpf(_anchor, pip.position.y, 0.65)
	# Keep the landing shadow visible through a high kick and its descent.
	# Ordinary jumps have 1.2 m of headroom. Tail flight already pulls back.
	var altitude: float = pip.position.y - _anchor
	var rise := clampf(altitude / 2.25, 0., 1.) if pip.motion.clip == &"somersault" else 0.
	var falling_from_flip: bool = _flip_zoom > 0.0 and pip.motion.clip == &"fall"
	if _flight_zoom == 0.0 and (pip.motion.clip == &"air_kick" or falling_from_flip):
		rise = maxf(0.0, (altitude - 1.2) / (2.25 - 1.2))
	_flip_zoom = move_toward(_flip_zoom, rise, dt * 3.2)
	if not distant:
		distance += 1.7 * _flip_zoom
		height -= 0.35 * _flip_zoom
	# Frame the extra altitude through descent, keeping the landing shadow in view.
	if pip.motion.clip == &"flight" or _flight_zoom > 0.0:
		var extra := maxf(0.0, altitude - 0.9)
		_flight_zoom = maxf(extra, _flight_zoom - dt * 4.0)
		distance += 2.35 * _flight_zoom
		height -= 0.14 * _flight_zoom
		base += minf(18.0, 6.0 * _flight_zoom)
	# Ease above the tails when the rat would disappear behind Pip.
	var nearby := 0.0
	if rat and rat.visible and rat.state != rat.State.PATROL:
		var offset: Vector3 = (rat.position - pip.position).rotated(Vector3.UP, -yaw)
		nearby = (1.0 - smoothstep(1.0, 2.6, offset.length())) * (1.0 - smoothstep(0., 1., offset.z))
		nearby *= 1.0 - 0.55 * smoothstep(0.22, 0.85, absf(offset.x))
	_combat = move_toward(_combat, nearby, dt * 1.9)
	base = lerpf(base, maxf(base, 48.0), _combat)
	var center := Vector3(pip.position.x, height + 0.90 - 0.28 * _combat, pip.position.z)
	# Guard the near plane against all solids. Keep the full path to the shoes
	# clear of the deck when looking down into the gap. The tall wall has a
	# local cutaway so orbiting at contact never snaps to a vertical view.
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _probe
	var space := get_world_3d().direct_space_state
	var angle := base
	var foot: Vector3 = pip.position + Vector3.UP * .16
	while angle < 89.:
		var eye := center + _offset(distance, angle)
		query.transform.origin = foot
		query.motion = eye - foot
		query.collision_mask = 1
		if space.cast_motion(query)[0] >= 1.0:
			query.collision_mask = 4
			query.transform.origin = eye
			query.motion = Vector3.ZERO
			if space.intersect_shape(query,1).is_empty():
				break
		angle = minf(angle + 3., 89.)
	_lift = maxf(angle - base, _lift - dt * 95.)
	camera.position = center + _offset(distance, minf(89.,base+_lift))
	camera.look_at(center)

func _offset(distance: float, degrees: float) -> Vector3:
	return Vector3.BACK.rotated(Vector3.RIGHT, -deg_to_rad(degrees)).rotated(Vector3.UP, yaw) * distance
