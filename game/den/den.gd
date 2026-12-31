extends Node3D

signal passage_view(direction: float, freedom: float)
signal arrived(marker: Marker3D)

enum State { CLOSED, OPENING, OPEN, CLOSING }

@export var player: CharacterBody3D
@export_range(0.0, 5.0, 0.05, "suffix:s") var close_delay := 0.65
## Room scenes provide an Arrival marker and an Exit area.
@export var destination: PackedScene = preload("res://den/Room.tscn")

@onready var sleep_loop: AnimationPlayer = $Model/AnimationPlayer
@onready var ears: AnimationPlayer = $Ears
@onready var door: AnimationPlayer = $Door
@onready var scare: AnimationPlayer = $Scare
@onready var mailbox: StaticBody3D = $Mailbox
@onready var leaf: Node3D = $"Model/House/Bilberry door"
@onready var gate: CollisionShape3D = $Shell/Gate
@onready var swing: ShapeCast3D = $Swing
@onready var threshold: Marker3D = $Threshold
@onready var fade: ColorRect = $Curtain/Fade
var state := State.CLOSED
var room: Node3D
var _transition: Tween
var _away := 0.0
var _previous_z := 0.0

func _ready() -> void:
	var clips := sleep_loop.get_animation_library(&"")
	ears.add_animation_library(&"", clips)
	door.add_animation_library(&"", clips)
	_setup_mailbox(clips.get_animation(&"den_mailbox_scare"))
	if player:
		player.attack_hit.connect(_on_attack_hit)
	sleep_loop.play(&"den_sleep")
	var stone: MeshInstance3D = $"Model/House/Skipping stones entry"
	stone.material_override = stone.get_active_material(0).duplicate()
	stone.material_override.set_shader_parameter("steps", true)
	$"Model/House/Hearthwood threshold and floor".material_override = stone.material_override
	stone.add_to_group(&"landing_surfaces")

func _setup_mailbox(reaction: Animation) -> void:
	# Pin the post at rest when Pip lands on top. Keep frame one so Godot
	# has the housing's original offset while its rotation is animated.
	var pinned: Animation = reaction.duplicate()
	var stretch := pinned.find_track(^"House/Mailbox pivot/Crooked post", Animation.TYPE_SCALE_3D)
	var lift := pinned.find_track(^"House/Mailbox pivot/Nap box housing", Animation.TYPE_POSITION_3D)
	for track in [stretch, lift]:
		for i in range(pinned.track_get_key_count(track) - 1, 0, -1):
			pinned.track_remove_key(track, i)
	var library := AnimationLibrary.new()
	library.add_animation(&"den_mailbox_scare", reaction)
	library.add_animation(&"underfoot", pinned)
	scare.add_animation_library(&"", library)

func _on_attack_hit(target: CollisionObject3D, _attack: StringName, _damage: int) -> void:
	# Pip reports one contact per move. Only damageable targets attract kitsunebi.
	if target == mailbox:
		scare.stop()
		var on_top := player.is_on_floor() and mailbox.to_local(player.global_position).y > 0.
		scare.play(&"underfoot" if on_top else &"den_mailbox_scare")

func _approaching(p: Vector3) -> bool:
	if absf(p.x) > 0.68 or p.z <= 0.0 or p.z > 3.05 or not player.is_on_floor():
		return false
	var inward := -global_basis.z
	var facing: Vector3 = player.model.global_basis.z
	return facing.dot(inward) > 0.75 and player.get_real_velocity().dot(inward) > 0.08

func _physics_process(dt: float) -> void:
	if not player:
		return
	var p := to_local(player.global_position)
	_update_door(p, dt)
	if room:
		if not _transition and room.get_node("Exit").overlaps_body(player):
			_travel()
	elif absf(p.x) < 0.9 and p.y < 1.5 and p.z > -2.9 and p.z < 3.1:
		passage_view.emit(global_rotation.y, smoothstep(.55, 3.1, p.z))
		if not _transition and gate.disabled and _previous_z >= threshold.position.z and p.z < threshold.position.z:
			_travel()
	_previous_z = p.z

func _occupied() -> bool:
	swing.force_shapecast_update()
	return swing.is_colliding()

func _update_door(p: Vector3, dt: float) -> void:
	var nearby := absf(p.x) < 1.05 and p.z > -2.9 and p.z < 3.25 and p.y < 2.0
	match state:
		State.CLOSED:
			if nearby and _approaching(p):
				state = State.OPENING
				ears.play(&"den_ear_twitch")
				door.play(&"den_door_open")
		State.OPENING:
			# The projecting knob must clear the lane as well as the leaf.
			if leaf.rotation_degrees.y >= 95.0:
				gate.disabled = true
			if not door.is_playing():
				state = State.OPEN
				_away = 0.0
		State.OPEN:
			if nearby or _occupied():
				_away = 0.0
			else:
				_away += dt
				if _away >= close_delay:
					state = State.CLOSING
					gate.disabled = false
					door.play(&"den_door_close")
		State.CLOSING:
			if nearby or _occupied():
				# Retrace the exact latch curve, including its final slow pull.
				state = State.OPENING
				door.play(&"den_door_close", -1.0, -1.0)
			elif not door.is_playing():
				state = State.CLOSED

func _travel() -> void:
	player.read_input = false
	_transition = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_transition.tween_property(fade, "color:a", 1., .18)
	_transition.tween_callback(_swap)
	_transition.tween_property(fade, "color:a", 0., .18)
	_transition.tween_callback(_resume)

func _swap() -> void:
	if room:
		room.queue_free()
		room = null
		arrived.emit($Outside)
	else:
		# Keep the live meadow, Pip and HUD intact. Isolate the temporary
		# room above the playfield, outside camera and combat range.
		room = destination.instantiate()
		room.position = Vector3.UP * 64.
		add_child(room)
		arrived.emit(room.get_node("Arrival"))

func _resume() -> void:
	_transition = null
	player.read_input = true

func reset() -> void:
	if _transition:
		_transition.kill()
		fade.color.a = 0.
		_resume()
	if room:
		room.queue_free()
		room = null
	ears.stop()
	door.stop()
	scare.stop()
	leaf.rotation.y = 0.
	gate.disabled = false
	state = State.CLOSED
