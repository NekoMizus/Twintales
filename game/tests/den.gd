extends SceneTree
## godot --headless --path game --fixed-fps 60 --script res://tests/den.gd

const MEADOW = preload("res://meadow/Meadow.tscn")
var level
var pip
var den
var failures := 0
var knocks := 0
var arrivals: Array[StringName] = []

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)

func step(n: int) -> void:
	for i in n:
		await process_frame

func local() -> Vector3:
	return den.to_local(pip.global_position)

func place(at: Vector3) -> void:
	for key in ["forward", "back", "walk", "right"]:
		Input.action_release(key)
	pip.reset_at(den.to_global(at), den.global_rotation.y)
	level.yaw = den.global_rotation.y
	await step(4)

func run() -> void:
	for action in InputMap.get_actions():
		InputMap.action_erase_events(action)
	level = MEADOW.instantiate()
	pip = level.get_node("Pip")
	pip.tail_count = 2
	root.add_child(level)
	den = level.get_node("Den")
	den.ears.animation_started.connect(func(_clip): knocks += 1)
	den.arrived.connect(func(marker): arrivals.append(marker.name))
	await step(3)
	check_import()

	# Crossing in front of the post or approaching the back cannot knock.
	await place(Vector3(-3, 0, 2.98))
	Input.action_press("right")
	await step(74)
	check(local().x > 2.5 and knocks == 0, "Passing by the mailbox")
	await place(Vector3(0, 0, -5.8))
	Input.action_press("back")
	await step(25)
	check(local().z < -5.0 and knocks == 0, "Solid rear wall")

	# Exercise the real capsule against the latched gate without accepting a knock.
	den.set_physics_process(false)
	await place(Vector3(0, 0, 4))
	Input.action_press("forward")
	await step(68)
	check(local().z > .38 and local().z < .46 and pip.is_on_wall(), "Closed door blocks Pip")
	await place(Vector3(0, 0, 4))
	den.set_physics_process(true)
	var phase: float = den.sleep_loop.current_animation_position
	Input.action_press("walk")
	Input.action_press("forward")
	for i in 236:
		await process_frame
		check(pip.is_on_floor(), "Walk up the stones without jumping")
		if den.leaf.rotation_degrees.y < 94.0:
			check(not den.gate.disabled, "Wait for the knob to clear")
	Input.action_release("forward")
	await step(70)
	check(absf(local().z) < .3 and absf(local().y - .3582) < .002, "Rest on the sill")
	check(den.gate.disabled and is_equal_approx(den.leaf.rotation_degrees.y, 98.5), "Hold open")
	var expected := fposmod(phase + 306.0 / 60.0, 5.0)
	check(absf(den.sleep_loop.current_animation_position - expected) < .001, "Continuous sleep")
	for i in 4:
		Input.action_press("forward")
		await step(2)
		Input.action_release("forward")
		await step(2)
	check(knocks == 1 and not den.ears.is_playing(), "One ear twitch")
	check(arrivals.is_empty(), "Stopping and tapping on the sill cannot enter")
	Input.action_press("back")
	Input.action_release("walk")
	for i in 90:
		if local().z > 2.65:
			break
		await process_frame
	Input.action_release("back")
	await step(37)
	check(den.state == den.State.OPEN, "Grace period after backing out")
	await step(11)
	Input.action_press("forward")
	var angle := 98.5
	var minimum := 98.5
	for i in 33:
		await process_frame
		var current: float = den.leaf.rotation_degrees.y
		minimum = minf(minimum, current)
		check(absf(angle - current) < 7., "No snap during reversal")
		angle = current
	Input.action_release("forward")
	await step(40)
	check(minimum < 80. and den.leaf.rotation_degrees.y > minimum and knocks == 1
			and den.gate.disabled, "Reopen in place")
	# Occupy the far end of the sweep even though Pip has retreated.
	var obstacle := StaticBody3D.new()
	obstacle.collision_layer = 8
	obstacle.position = Vector3(-.79, 1, -1.52)
	var shape := CollisionShape3D.new()
	shape.shape = SphereShape3D.new()
	shape.shape.radius = .12
	obstacle.add_child(shape)
	den.add_child(obstacle)
	await place(Vector3(0, 0, 5))
	await step(80)
	check(den.gate.disabled, "Keep the whole swing clear")
	obstacle.queue_free()
	await step(88)
	check(is_zero_approx(den.leaf.rotation.y) and not den.gate.disabled, "Latch after retreat")
	pip.health = 3
	await trip(true)
	await trip(false)
	check(arrivals == [&"Arrival", &"Outside", &"Arrival", &"Outside"], "Two paired trips")
	check(knocks == 3, "No extra knocks on return")

	# Repeat at a different heading and verify restart from the temporary room.
	den.rotation.y = .65
	await place(Vector3(-.28, 0, 4.))
	Input.action_press("forward")
	await step(110)
	check(den.room != null and pip.is_on_floor(), "Rotated entrance")
	Input.action_release("forward")
	level.restart()
	await step(4)
	check(den.room == null and pip.read_input and pip.position.length() < .002, "Restart outside")
	print("Den failures ", failures)
	quit(1 if failures else 0)

func trip(walking: bool) -> void:
	if walking:
		Input.action_press("walk")
	# On the second trip the return camera looks out across the meadow.
	var inward := "forward" if walking else "back"
	Input.action_press(inward)
	for i in 430:
		await process_frame
		if den.room:
			break
		if local().z < .35:
			check(level._lift < 5. and absf(local().x) < .05, "Clear sightline into recess")
	await step(65)
	check(den.room != null and pip.is_on_floor() and pip.read_input, "Stay inside with input held")
	Input.action_release(inward)
	Input.action_release("walk")
	await step(4)
	Input.action_press("forward")
	await step(168)
	check(den.room == null and pip.is_on_floor() and pip.read_input, "Restore movement outside")
	check(pip.global_position.distance_to(den.get_node("Outside").global_position) < .01,
			"Return on clear ground and ignore held stick")
	check(pip.model.global_basis.z.dot(den.global_basis.z) > .99 and level.camera.current
			and level.camera.global_basis.z.dot(den.global_basis.z) < -.9, "Face away, camera behind")
	check(pip.health == 3 and pip.tail_count == 2, "Keep player state")
	Input.action_release("forward")
	await step(4)

func check_import() -> void:
	var tracks := {"den_sleep":10, "den_ear_twitch":2, "den_door_open":1, "den_door_close":1}
	var frames := {"den_sleep":120, "den_ear_twitch":24, "den_door_open":12, "den_door_close":14}
	check(den.sleep_loop.get_animation_list().size() == 4, "No demonstration clip")
	for clip in tracks:
		var anim: Animation = den.sleep_loop.get_animation(clip)
		check(anim.get_track_count() == tracks[clip], clip + " independent channels")
		check(is_equal_approx(anim.length, frames[clip] / 24.0), clip + " timing")
		check((anim.loop_mode == Animation.LOOP_LINEAR) == (clip == "den_sleep"), clip + " loop")
		for i in anim.get_track_count():
			check(anim.track_get_key_count(i) == frames[clip]+1, clip + " samples")
			if clip == "den_sleep":
				var first = anim.track_get_key_value(i, 0)
				var last = anim.track_get_key_value(i, 120)
				if anim.track_get_type(i) == Animation.TYPE_BLEND_SHAPE:
					check(is_equal_approx(first, last), "Chimney seam")
					check(anim.track_get_key_value(i, 60) < -.4, "Chimney curls inward")
				else:
					check(first.is_equal_approx(last), "Seamless sleep")
