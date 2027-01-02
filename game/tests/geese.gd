extends SceneTree
## godot --headless --path game --fixed-fps 60 --script res://tests/geese.gd

const MEADOW = preload("res://meadow/Meadow.tscn")
const Police = preload("res://geese/police.gd")
const Player = preload("res://pip/player.gd")
const Pads = preload("res://gamepads.gd")

var failures := 0
var level
var squad: Police
var pip: Player

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		failures += 1

func step(frames := 1) -> void:
	for i in frames:
		await process_frame

func button(code: JoyButton, pressed: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.device = 6
	event.button_index = code
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func run() -> void:
	Pads.bind_buttons({6: Pads.N64})
	level = MEADOW.instantiate()
	if OS.get_cmdline_user_args().size():
		level.get_node("Pip").tail_count = int(OS.get_cmdline_user_args()[0])
	root.add_child(level)
	pip = level.pip
	squad = level.get_node("Police")
	var will := squad.will
	var bill := squad.bills[0]
	var other := squad.bills[1]
	var prompt: CanvasLayer = squad.get_node("Escape")
	var meter: ProgressBar = prompt.get_node("Meter")
	await step(345)
	check(squad.state == Police.State.PATROL and will.position.x > 2.5 and will.position.z < 1.0,
			"Will walks the beat and turns")
	for bird in squad.bills:
		check(bird.global_position == bird.home.origin and bird.animation.current_animation == &"sit",
				"Bills sit at their posts")
	check(not prompt.visible and not pip.pinned, "Spawn is safe")

	# Only Bill2 can see this position. The whole patrol should respond.
	level.restart()
	pip.reset_at(other.global_position + Vector3.RIGHT * 4.5)
	await step(4)
	check(not will.sees(pip.position, will.detection_radius) and not bill.sees(pip.position, bill.detection_radius)
			and squad.state == Police.State.ALERT, "A single Bill raises the alarm")
	await step(32)
	check(squad.state == Police.State.CHASE and not pip.pinned, "Chase outside the whistle radius")
	for bird in [will, bill, other]:
		check(bird.global_position.x > bird.home.origin.x + 0.5, "All three chase")
	pip.reset_at(Vector3.ZERO)
	await step(100)
	check(squad.state == Police.State.PATROL and bill.animation.current_animation == &"sit",
			"Leave pursuit and settle back down")

	# A wall between Pip and the birds blocks even a point-blank whistle.
	level.restart()
	var wall := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(12, 3, 0.2)
	collider.shape = shape
	wall.position = will.home.origin + Vector3(0, 1.5, 0.9)
	wall.add_child(collider)
	level.add_child(wall)
	pip.reset_at(will.home.origin + Vector3.BACK * 1.8)
	await step(12)
	check(not pip.pinned and squad.state == Police.State.PATROL, "No alarm through a wall")
	wall.free()

	# Approach a Bill while Will is out of whistle range.
	level.restart()
	pip.reset_at(other.home.origin + Vector3.RIGHT * 0.92)
	await step(44)
	check(not pip.pinned and pip.health == pip.max_health - 1, "Bill can strike during a chase")

	# Exercise an actual approach and a diagonal turn into baton range.
	level.restart()
	Input.action_press("forward")
	Input.action_press("right")
	for i in 200:
		if pip.pinned:
			break
		await step()
	var spot := pip.position
	check(pip.pinned and prompt.visible and meter.value == 0, "Whistle stops a running player")
	button(JOY_BUTTON_A, true)
	await step(32)
	check(pip.escape_presses == 1 and meter.value == 1, "Holding A counts just once")
	check(will.animation.current_animation == &"whistle" and will.global_basis.z.dot(
			will.global_position.direction_to(spot)) > 0.98, "Will points at Pip")
	check(pip.is_on_floor() and pip._bone_point("Pelvis").y < 0.27, "Pip collapses to the turf")
	button(JOY_BUTTON_A, false)
	await step(114)
	check(pip.position.is_equal_approx(spot) and pip.velocity.is_zero_approx() and pip.pinned,
			"Neither walking nor knockback moves Pip")
	check(pip.health == pip.max_health - 1, "Baton flurry respects the existing damage cooldown")
	check((bill.global_position - spot).dot(other.global_position - spot) < -0.8,
			"Both Bills arrive on opposite sides")
	for bird in squad.bills:
		check(bird.animation.assigned_animation == &"swing" and level.camera.is_position_in_frustum(
				bird.global_position + Vector3.UP), "Baton visible in gameplay camera")
	for i in Player.ESCAPE_PRESSES - 1:
		var code := JOY_BUTTON_B if i % 2 == 0 else JOY_BUTTON_A
		button(code, true)
		await step()
		button(code, false)
		await step()
	check(not pip.pinned and not prompt.visible and pip.is_on_floor(), "A/B taps free Pip without a jump")
	await step(75)
	check(pip.position.distance_to(spot) > 5.0 and not pip.pinned and pip.health == pip.max_health - 1,
			"Enough grace to run through the patrol")
	Input.action_release("forward")
	Input.action_release("right")

	level.restart()
	spot = will.home.origin + Vector3.BACK
	pip.reset_at(spot + Vector3.UP * 1.6)
	await step(4)
	check(pip.pinned and not pip.is_on_floor() and pip.velocity.y < 0.0, "Whistle brings down airborne Pip")
	await step(58)
	check(pip.pinned and pip.is_on_floor() and pip.position.distance_to(spot) < 0.01, "Land in place")
	for i in Player.ESCAPE_PRESSES:
		Input.action_press("tail_whip")
		await step()
		Input.action_release("tail_whip")
		await step()
	check(not pip.pinned and not prompt.visible, "Keyboard attack alone also frees Pip")

	level.restart()
	pip.reset_at(spot)
	await step(12)
	level.restart()
	check(not pip.pinned and not prompt.visible and will.global_position == will.home.origin,
			"Restart clears the whistle and resets the patrol")
	pip.reset_at(spot)
	await step(410)
	check(not pip.pinned and not prompt.visible and pip.position.length() < 0.01
			and pip.health == pip.max_health and squad.state == Police.State.PATROL,
			"Without mashing, repeated hits eventually respawn Pip")
	level.free()
	# Fixed FPS can run much faster than the audio thread.
	for i in 8:
		OS.delay_msec(15)
		await step()
	print("Geese failures ", failures)
	quit(1 if failures else 0)
