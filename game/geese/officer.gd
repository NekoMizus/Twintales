extends CharacterBody3D

const STUN_TIME := 0.8

@export_range(1.0, 12.0, 0.1, "suffix:m") var detection_radius := 5.0
@export_range(1.0, 8.0, 0.1, "suffix:m/s") var chase_speed := 3.65

@onready var home := global_transform
@onready var animation: AnimationPlayer = $Model/AnimationPlayer
@onready var cue: Label3D = $Cue
var stunned := 0.0

func _ready() -> void:
	animation.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL

func reset() -> void:
	global_transform = home
	velocity = Vector3.ZERO
	stunned = 0.0
	$Model.transform = Transform3D.IDENTITY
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
	# One stride is the distance between two plants of the same foot.
	var stride := 0.84 if clip == &"walk" else 1.12
	var step := get_position_delta()
	var cycles := Vector2(step.x, step.z).length() / stride
	play(clip, dt, cycles * animation.get_animation(clip).length / dt)
	return offset.length() < 0.055

func take_damage(amount: int) -> void:
	if amount > 0:
		stunned = STUN_TIME

func flinch(dt: float) -> bool:
	if stunned <= 0.0:
		return false
	stunned = maxf(0.0, stunned - dt)
	var bounce := sin(PI * stunned / STUN_TIME)
	$Model.position.y = 0.22 * bounce
	$Model.rotation.x = -0.54 * bounce
	cue.hide()
	return true
