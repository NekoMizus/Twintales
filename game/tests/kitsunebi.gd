extends SceneTree
## godot --headless --path game --fixed-fps 60 --script tests/kitsunebi.gd

const PADS = preload("res://gamepads.gd")
const FIRE = preload("res://pip/kitsunebi.gd")
const RAT = preload("res://rat/Rat.tscn")
var failures := 0
var level
var pip
var rat
var high
var hits := []

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	if not ok:
		push_error("%d tails: %s" % [pip.tail_count, label])
		failures += 1

func step(ticks := 1) -> void:
	for i in ticks:
		await process_frame

func tap(action: StringName, ticks := 1) -> void:
	if action == &"transform_coat":
		Input.action_press("crouch")
	Input.action_press(action)
	await step(ticks)
	Input.action_release(action)
	if action == &"transform_coat":
		Input.action_release("crouch")

func fire():
	for child in pip.get_children():
		if child is FIRE:
			return child
	return null

func button(device: int, code: JoyButton, down: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = code
	event.device = device
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func run() -> void:
	PADS.bind_buttons({5: PADS.layout("DualSense", {}), 6: PADS.layout("Nintendo N64 Controller", {})})
	for count in [3, 4]:
		level = load("res://meadow/Meadow.tscn").instantiate()
		pip = level.get_node("Pip")
		pip.tail_count = count
		root.add_child(level)
		rat = level.rat
		pip.attack_hit.connect(func(body, move, damage): hits.append([body, move, damage]))
		await step(3)
		check(pip.black_form_duration == 60.0, "default duration")
		await tap("attack")
		check(not pip._cast_target, "normal coat")
		Input.action_press("crouch")
		Input.action_press("transform_coat")
		await step(7)
		check(pip.motion.face.spotted and not pip._spotted, "flash during entry")
		await tap("attack")
		check(not pip._cast_target, "flash gives no attack")
		Input.action_release("crouch")
		Input.action_release("transform_coat")
		await step(14)
		check(not pip._spotted and pip._black_left == 0, "canceled entry")
		level.restart()
		await step(3)
		await tap("transform_coat", 60)
		check(pip._spotted and pip._black_left == 60.0, "clock starts on switch")
		await step(26)
		await tap("transform_coat", 10)
		await step(12)
		check(is_equal_approx(pip._black_left, 59.2), "canceled return keeps ticking")
		await chase(count)
		await targeting()
		await expiry()
		level.free()
		hits.clear()
	print("Kitsunebi failures ", failures)
	quit(1 if failures else 0)

func chase(count: int) -> void:
	var device := 5 if count == 3 else 6
	var code := JOY_BUTTON_X if count == 3 else JOY_BUTTON_B
	if count == 3:
		for unused in [JOY_BUTTON_B, JOY_BUTTON_Y]:
			button(device, unused, true)
			await step()
			button(device, unused, false)
			check(not pip._cast_target and not pip.reaction.active, "Circle and Triangle unused")
	button(device, code, true)
	check(Input.is_action_pressed("attack"), "Square or N64 B")
	await step(8)
	check(fire() == null and pip._cast_target != null and pip.motion.clip == "idle", "windup without melee")
	await step()
	var shot = fire()
	if not shot:
		check(false, "release on tick nine")
		button(device, code, false)
		return
	var hand: Vector3 = pip._bone_point("Paw.R", Vector3.UP * 0.16)
	check(absf(hand.distance_to(shot.global_position) - 0.05) < 0.001, "release beyond paw")
	var start: Vector3 = shot.global_position
	var remaining: float = pip._black_left
	paused = true
	await step(19)
	check(remaining == pip._black_left and start == shot.global_position, "paused timer and flame")
	paused = false
	await step(9)
	check(shot.position.y > start.y + 0.25, "initial arc")
	await step(105)
	button(device, code, false)
	check(hits == [[rat, &"kitsunebi", 1]] and rat.health == 2 and not fire(), "one hit while held")
	check(is_equal_approx(pip._black_left, remaining - 1.9), "cast does not reset timer")
	hits.clear()

func targeting() -> void:
	rat.set_physics_process(false)
	rat.reset()
	rat.position = Vector3(0, 0, -4)
	high = RAT.instantiate()
	high.position = Vector3(0, 3.5, -3)
	level.add_child(high)
	high.set_physics_process(false)
	await step()
	pip.kitsunebi_range = 3.8
	await tap("attack")
	check(not pip._cast_target and pip._cast_time == 0, "both outside 3D range")
	pip.kitsunebi_range = 9.0
	await tap("attack")
	check(pip._cast_target and pip._cast_target.body == rat, "nearer ground rat in 3D")
	high.position = Vector3(0, 1, -2)
	await step(8)
	var low_hand: Vector3 = pip._bone_point("Paw.R")
	check(fire() and fire().target.body == rat, "lock across distance reversal")
	await step(6)
	# Cross the moving shot itself. Only the originally selected rat can take damage.
	if fire():
		high.position = fire().global_position - high.get_node("Body").position
	await step(64)
	check(hits == [[rat, &"kitsunebi", 1]] and high.health == 3, "pass through second hurtbox")
	hits.clear()
	high.position = Vector3(0, 1.6, -3)
	await tap("attack", 9)
	check(fire() and fire().target.body == high, "nearer elevated enemy")
	check(pip._bone_point("Paw.R").distance_to(low_hand) < 0.04, "same forward point")
	for i in 40:
		high.position += Vector3(0.03, 0.012, 0)
		await step()
	await step(40)
	check(hits == [[high, &"kitsunebi", 1]] and high.health == 2, "follow moving height")
	hits.clear()
	# Block the closer enemy only, then remove the visible one during windup.
	high.position = Vector3(3, 1, -1)
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(0.08, 4, 1.5)
	wall.position = Vector3(1.5, 1, -0.5)
	wall.add_child(shape)
	level.add_child(wall)
	await step()
	await tap("attack", 4)
	check(pip._cast_target and pip._cast_target.body == rat, "ignore occluded nearer enemy")
	rat.take_damage(10)
	await step(6)
	check(not fire() and pip._cast_time == 0, "death before release")
	await tap("attack")
	check(not pip._cast_target, "only dead and blocked enemies")
	wall.position.x = 9
	await step()
	await tap("attack", 10)
	check(fire() != null, "clear launch")
	wall.position.x = 1.5
	await step(35)
	check(not fire() and not hits, "thin solid stops released shot")
	# Put a thin barrier across the arm, clear of the sight line to the rat.
	wall.position = Vector3(0, 1, 0.26)
	shape.shape.size = Vector3(1.5, 4, 0.02)
	high.position = Vector3(3, 1, 0)
	await step()
	await tap("attack", 5)
	check(pip._cast_target != null, "open sight line beside wall")
	await step(21)
	check(not fire() and not hits, "no launch through the wall beside the hand")
	wall.free()
	await tap("attack", 11)
	check(fire() != null, "second launch")
	high.queue_free()
	await step(18)
	check(not fire() and not hits, "despawn in flight")
	rat.reset()
	pip.kitsunebi_lifetime = 0.05
	await tap("attack", 16)
	check(not fire() and not hits, "lifetime")
	pip.kitsunebi_lifetime = 2.5
	await step(12)
	Input.action_press("right")
	await step(21)
	var speed: float = pip.speed
	Input.action_press("pan_left")
	await tap("attack", 9)
	check(fire() and level.yaw > 0 and pip.speed >= speed - 0.01 and pip.motion.clip == "run",
			"live momentum, camera and steps")
	Input.action_release("pan_left")
	Input.action_release("right")
	rat.take_damage(10)
	await step(24)
	check(not fire() and not hits, "death in flight")
	level.restart()
	await step(2)

func expiry() -> void:
	pip.transform_hold_duration = 0.3
	await tap("transform_coat", 18)
	await step(26)
	check(not pip._spotted, "manual return")
	pip.black_form_duration = 9.0 / 60.0
	Input.action_press("crouch")
	Input.action_press("transform_coat")
	await step(18)
	await tap("attack", 9)
	check(not fire() and pip._black_left == 0 and pip._coat_elapsed > 0, "expiry wins release tick")
	await step(2)
	await tap("attack")
	check(not pip._cast_target, "no attack during forced return")
	await step(44)
	check(not pip._spotted and not pip.reaction.active, "held transform cannot reenter")
	Input.action_release("crouch")
	Input.action_release("transform_coat")
	await step()
	pip.black_form_duration = 11.0 / 60.0
	pip.kitsunebi_damage = 2
	await tap("transform_coat", 18)
	await tap("attack", 9)
	check(fire() != null, "release before timeout")
	await step(22)
	check(not pip._spotted and fire(), "flight outlives automatic return")
	await step(80)
	check(hits == [[rat, &"kitsunebi", 2]] and rat.health == 1, "post-return hit")
	pip.black_form_duration = 0.2
	await tap("transform_coat", 18)
	await step(6)
	await tap("transform_coat", 7)
	check(pip._black_left == 0 and is_equal_approx(pip._coat_elapsed, 7.0/60.0),
			"manual return continues through timeout")
	await step(11)
	check(not pip._spotted and pip._coat_elapsed == 0, "uncancelable after timeout")
	await step(35)
	check(not pip._spotted and not pip.reaction.active, "no second toggle")
