extends Node3D

signal restarted
signal respawned

## Time to swing in front of Pip (L) or behind her (R). Zero snaps instantly.
@export_range(0.0, 1.0, 0.01, "suffix:s") var recenter_duration := 0.18

## One D-pad or C-button press rotates by this angle, even after release.
@export_range(5., 90., 1., "degrees") var turn_angle := 45.0
@export_range(0.05, 0.5, 0.01, "suffix:s") var turn_duration := 0.2

@export_range(4., 52., 1., "degrees") var starting_pitch := 17.0
@export var reset_height := -4.0
## A Blender floor with the landing shader replaces the movement test track.
@export var ground: MeshInstance3D

@onready var pitch := starting_pitch
@onready var rat := get_node_or_null("Rat") as Node3D
@onready var _police := get_node_or_null("Police")
@onready var pip := $Pip
@onready var camera: Camera3D = $Camera
var yaw := 0.0
var _recenter_from := 0.0
var _recenter_target := 0.0
var _stepping := false
var _looking := false
var _held_view := &""
var _recenter_progress := 1.0
var distant := false
var _anchor := 0.0
var _lift := 0.0
var _terrain_pitch := 0.0
var _boom := 0.0
var _sweep := PhysicsShapeQueryParameters3D.new()
var _combat := 0.0
var _goose_view := 0.0
var _whistle_view := 0.0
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
	_sweep.shape = _probe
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
	pip.reset_party()
	restarted.emit()

func arrive_at(marker: Marker3D) -> void:
	yaw = marker.global_rotation.y
	pip.reset_at(marker.global_position, yaw, true)
	pip.camera_yaw = yaw
	_anchor = pip.position.y
	_lift = 0.0
	_terrain_pitch = 0.0
	_boom = 0.0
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
	_goose_view = 0.0
	_whistle_view = 0.0
	pip.reset_at(Vector3.ZERO)
	pip.heal(pip.max_health)
	$Health.reset()
	yaw = 0.0
	_held_view = &""
	_recenter_progress = 1.0
	pitch = starting_pitch
	distant = false
	_lift = 0.0
	_terrain_pitch = 0.0
	_boom = 0.0
	_flip_zoom = 0.0
	_flight_zoom = 0.0
	_anchor = 0.0
	pip.camera_yaw = 0.0
	respawned.emit()

func _physics_process(dt: float) -> void:
	if Input.is_action_just_pressed("reset") or (_excursion and pip.is_defeated()):
		restart()
	elif _excursion and pip.position.y < reset_height:
		arrive_at(_excursion)
	elif pip.position.y < reset_height or pip.is_defeated():
		_respawn()
	if pip.first_person:
		_look_around(dt)
	else:
		_orbit(dt)
	if _looking != pip.first_person:
		_looking = pip.first_person
		camera.reset_physics_interpolation()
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

func _look_around(dt: float) -> void:
	if not _looking:
		_held_view = &""
		_recenter_progress = 1.0
		camera.rotation = Vector3(0.0, pip.model.rotation.y - PI, 0.0)
	camera.position = pip.position + Vector3.UP * 1.0
	var look := Input.get_vector("left", "right", "forward", "back")
	look.x += Input.get_axis("pan_left", "pan_right") + Input.get_axis("turn_left", "turn_right")
	if not Input.is_action_pressed("transform_coat"):
		look.y += Input.get_axis("tilt_up", "tilt_down")
	camera.rotation.y -= clampf(look.x, -1.0, 1.0) * 2.7 * dt
	camera.rotation.x = clampf(camera.rotation.x - clampf(look.y, -1.0, 1.0) * 1.8 * dt,
			deg_to_rad(-85.0), deg_to_rad(85.0))

func _orbit(dt: float) -> void:
	var down := Input.is_action_just_pressed("celebrate")
	if Input.is_action_just_pressed("distance") or (down and not Input.is_action_pressed("crouch")):
		distant = not distant
	var pan := Input.get_axis("pan_left", "pan_right")
	var turn := int(Input.is_action_just_pressed("turn_left")) - int(Input.is_action_just_pressed("turn_right"))
	var view: StringName = pip.shoulder_view
	if view != &"":
		_stepping = false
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
	elif turn != 0:
		# Rapid taps build on the requested angle, even midway through a turn.
		if not _stepping or _recenter_progress >= 1.0:
			_recenter_target = yaw
		_recenter_target += turn * deg_to_rad(turn_angle)
		_recenter_from = yaw
		_recenter_progress = 0.0
		_stepping = true
	_held_view = view
	if view != &"" or _recenter_progress < 1.0:
		var duration := turn_duration if _stepping else recenter_duration
		_recenter_progress = minf(1.0, _recenter_progress + dt / duration) if duration > 0.0 else 1.0
		yaw = lerpf(_recenter_from, _recenter_target, smoothstep(0.0, 1.0, _recenter_progress))
	# N64 adapters can report the vertical C buttons as right-stick tilt.
	if not Input.is_action_pressed("transform_coat") and not Input.is_action_pressed("celebrate"):
		pitch = clampf(pitch + Input.get_axis("tilt_up", "tilt_down") * dt * 64., 4., 52.)
	# The ordinary orbit can lift over an obstruction. Under an arch that
	# would put a roof between the camera and Pip, so look through the opening.
	if _passage_freedom < 1.0:
		var arc := lerpf(0.18, PI, _passage_freedom)
		var offset := angle_difference(_passage_yaw, yaw)
		if absf(offset) > arc:
			pip.hold_heading()
			if _stepping:
				_recenter_progress = 1.0
			yaw = _passage_yaw + clampf(offset, -arc, arc)
		_lift = minf(_lift, 85.0 * _passage_freedom)
	pip.camera_yaw = yaw
	_follow(dt)

func _follow(dt: float) -> void:
	var distance := 8.0 if distant else 4.4
	var base := pitch + (9.0 if distant else 0.0)
	base = minf(base, lerpf(13., 61., _passage_freedom))
	# Keep the takeoff reference on the way up, but never leave the camera
	# suspended above a drop. Short losses of floor contact occur at hill crests.
	if pip.is_on_floor():
		_anchor = pip.position.y
	_anchor = minf(_anchor, pip.position.y + .22)
	var height := lerpf(_anchor, pip.position.y, 0.65)
	if ground and _passage_freedom == 1.0:
		_terrain_pitch = lerpf(_terrain_pitch, _look_ahead(), 1.0 - exp(-dt * 10.0))
		base = clampf(base + _terrain_pitch, 4., 60.)
		distance += absf(_terrain_pitch) * .035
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
	var combat := _combat
	if not distant and pip.motion.clip == &"talisman_dance":
		# Ease in and out over the two hops. A nearby rat would otherwise
		# pitch the camera over Pip's head just as she turns to face it.
		var time: float = pip.motion.seconds
		var remaining: float = pip.motion.duration(&"talisman_dance") - time
		var focus := smoothstep(0.0, 0.5, minf(time, remaining))
		distance -= 1.15 * focus
		combat *= 1.0 - focus
	base = lerpf(base, maxf(base, 48.0), combat)
	# Leave headroom for Will's tumble and see the seated Bills over Pip.
	var framing := _goose_framing()
	_goose_view = move_toward(_goose_view, framing, dt * (2.8 if framing > _goose_view else 1.35))
	var geese := smoothstep(0.0, 1.0, _goose_view)
	base = lerpf(base, maxf(base, 37.0), geese)
	# Look over the officers on the camera side of a whistle stop.
	_whistle_view = move_toward(_whistle_view, 1.0 if pip.pinned else 0.0, dt * 2.6)
	base = lerpf(base, maxf(base, 50.0), _whistle_view)
	if not distant:
		distance += maxf(1.55 * _whistle_view, 1.85 * geese)
	var center := Vector3(pip.position.x, height + 0.90 - 0.28 * combat, pip.position.z)
	center.y += lerpf(0.51 * geese, -0.29, _whistle_view)
	_place_camera(center, distance, base, dt)

func _goose_framing() -> float:
	if not _police:
		return 0.0
	if _police.will.reacting and pip.global_position.distance_squared_to(_police.will.global_position) < 9.0:
		return 1.0
	# A side view already shows Bill's feet. Lift only for an overlap with Pip.
	var amount := 0.0
	for bill in _police.bills:
		if bill.reacting:
			var offset: Vector3 = (bill.global_position - pip.global_position).rotated(Vector3.UP, -yaw)
			var overlap := 1.0 - smoothstep(0.3, 1.0, absf(offset.x))
			amount = maxf(amount, overlap * (1.0 - smoothstep(1.5, 2.6, offset.length())))
	return amount

func _look_ahead() -> float:
	# Do not chase the floor under a normal jump, a flying arc or an overpass.
	if not pip.is_on_floor():
		return 26.0 * smoothstep(3.5, 9., -pip.velocity.y)
	var travel: Vector3 = pip.get_real_velocity()
	travel.y = 0.0
	var ahead := travel.limit_length(6.) * .4
	if ahead.length_squared() < .04:
		return 0.
	var point: Vector3 = pip.position + ahead
	var ray := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 1.8, point + Vector3.DOWN * 8., 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty() or (hit.collider.get_parent() != ground
			and not hit.collider.is_in_group(&"slide_terrain")):
		return 0.
	# Look farther down the hill when travelling away from the lens.
	var forward := ahead.dot(Vector3.FORWARD.rotated(Vector3.UP, yaw))
	return clampf((point.y - hit.position.y) * forward * 6., -8., 26.)

func _camera_eye(foot: Vector3, center: Vector3, offset: Vector3) -> Vector3:
	# A sweep from just above the shoes keeps ridges out of the sightline.
	var space := get_world_3d().direct_space_state
	_sweep.collision_mask = 1
	_sweep.transform.origin = foot
	_sweep.motion = center + offset - foot
	var reach := space.cast_motion(_sweep)[0]
	# Low branches can hide Pip's face while the line to her shoes stays clear.
	if _excursion:
		_sweep.transform.origin = foot + Vector3.UP * .9
		_sweep.motion = center + offset - _sweep.transform.origin
		reach = minf(reach, maxf(3. / offset.length(), space.cast_motion(_sweep)[0]))
	var eye := center + offset * reach
	# The sightline starts below the pivot. Recheck the shortened arm.
	if reach < 1.:
		_sweep.transform.origin = foot
		_sweep.motion = eye - foot
		eye = foot + _sweep.motion * space.cast_motion(_sweep)[0]
	# In the Orchard, mask bit 4 covers the hedge cutaway and its invisible fence.
	_sweep.collision_mask = 1 if _excursion else 5
	_sweep.transform.origin = eye
	_sweep.motion = Vector3.ZERO
	return eye if space.intersect_shape(_sweep, 1).is_empty() else Vector3.INF

func _place_camera(center: Vector3, distance: float, base: float, dt: float) -> void:
	var foot: Vector3 = pip.position + Vector3.UP * .16
	var preferred := clampf(base + move_toward(_lift, 0., dt * 75.), 4., 89.)
	var best := -INF
	var eye := center + _offset(.06, base)
	var best_angle := base
	# Search both ways. The nearest clear view may be over a ridge, or
	# underneath a tree or the bridge. Keep the player's heading in either case.
	var delta := 0.
	while delta < 86.:
		for angle: float in [preferred + delta, preferred - delta]:
			if angle < 4. or angle > 89.:
				continue
			var candidate := _camera_eye(foot, center, _offset(distance, angle))
			if candidate.is_finite():
				var reach := candidate.distance_to(center)
				var score := reach - delta * .045 - maxf(0., 2.4 - reach) * 3.
				if score > best:
					best = score
					eye = candidate
					best_angle = angle
			if delta == 0. or best >= distance - delta * .045 - .01:
				break
		# Limit tilt changes unless the obstacle would crowd Pip out of frame.
		if best >= distance - delta * .045 - .01 or (
				dt > 0. and delta >= dt * 180. and eye.distance_to(center) > 2.6):
			break
		delta += 1.5
	_lift = best_angle - base
	var length := eye.distance_to(foot)
	if _boom > 0. and dt > 0.:
		# A branch crossing the middle of a long arm can cut several metres
		# off it in a single tick. Ease in before Pip flies under that branch.
		if _excursion and length > 3. and pip.motion.clip == &"flight":
			_sweep.collision_mask = 1
			_sweep.transform.origin = foot + pip.get_real_velocity() * .25 + Vector3.UP * .9
			_sweep.motion = eye - foot - Vector3.UP * .9
			var clearance := maxf(3., get_world_3d().direct_space_state.cast_motion(_sweep)[0] * length)
			if clearance < length:
				length = minf(length, maxf(clearance, _boom - dt * 30.))
		length = minf(length, _boom + dt * 10.)
	_boom = length
	camera.position = foot.move_toward(eye, length)
	# A shortened arm can no longer fit both a flight and its landing spot.
	# Reserve the middle of the frame for Pip from head to shoes at close range.
	var room := maxf(0., length * .31 - .72)
	center.y = pip.position.y + .72 + clampf(center.y - pip.position.y - .72, -room, room)
	camera.look_at(center)

func _offset(distance: float, degrees: float) -> Vector3:
	return Vector3.BACK.rotated(Vector3.RIGHT, -deg_to_rad(degrees)).rotated(Vector3.UP, yaw) * distance
