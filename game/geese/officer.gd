extends CharacterBody3D

# Distance between successive plants of the same foot in Blender.
const STRIDE := {&"walk": 0.84, &"chase": 1.12, &"charge": 0.80}

@export_range(1.0, 12.0, 0.1, "suffix:m") var detection_radius := 5.0
@export_range(1.0, 8.0, 0.1, "suffix:m/s") var chase_speed := 3.65

@onready var home := global_transform
@onready var animation: AnimationPlayer = $Model/AnimationPlayer
@onready var cue: Label3D = $Cue
var health := 1
var reacting := false
var _knockback := Vector3.ZERO

func _ready() -> void:
	animation.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL

func reset() -> void:
	global_transform = home
	velocity = Vector3.ZERO
	health = 1
	reacting = false
	collision_layer = 8
	show()
	$Bonk.stop()
	cue.hide()
	animation.stop()
	reset_physics_interpolation()

func sees(point: Vector3, radius: float) -> bool:
	if global_position.distance_squared_to(point) > radius * radius:
		return false
	var ray := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.94,
			point + Vector3.UP * 0.5, collision_mask)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func face(direction: Vector3, dt: float) -> void:
	if not direction.is_zero_approx():
		global_rotation.y = rotate_toward(global_rotation.y, atan2(direction.x, direction.z), 12.0 * dt)

func play(clip: StringName, dt: float, rate := 1.0) -> void:
	if animation.assigned_animation != clip or not animation.is_playing():
		animation.play(clip, 0.09)
	animation.advance(dt * rate)

func travel(goal: Vector3, dt: float, clip: StringName, speed: float) -> bool:
	var offset := goal - global_position
	offset.y = 0.0
	face(offset, dt)
	velocity = offset.limit_length(speed * dt) / dt
	velocity.y = 0.0 if is_on_floor() else -1.0
	move_and_slide()
	var step := get_position_delta()
	var cycles: float = Vector2(step.x, step.z).length() / STRIDE[clip]
	play(clip, dt, cycles * animation.get_animation(clip).length / dt)
	return offset.length() < 0.055

func active() -> bool:
	return health > 0 and not reacting

func take_damage(amount: int) -> void:
	if amount <= 0 or health == 0:
		return
	# Count distinct strikes, including a heavy dive or pound as one hit.
	health -= 1
	if health == 0:
		collision_layer = 0
	reacting = true
	velocity = Vector3.ZERO
	cue.hide()
	$Bonk.play()
	_react()

func _react() -> void:
	animation.play(&"flop", 0.05)

func advance_reaction(dt: float, player: Node3D) -> void:
	if not reacting:
		return
	# Carry the capsule and shadow with the launch. Stop before the seat lands.
	var time := animation.current_animation_position
	if time == 0.0:
		var away := global_position - player.global_position if player else -global_basis.z
		away.y = 0.0
		_knockback = away.normalized() if not away.is_zero_approx() else -global_basis.z
	if time < 0.35:
		var step := smoothstep(0.03, 0.35, time + dt) - smoothstep(0.03, 0.35, time)
		velocity = _knockback * (0.65 * step / dt)
		move_and_slide()
	animation.advance(dt)
	if not animation.is_playing():
		reacting = false
		if health == 0:
			hide()
